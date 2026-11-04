# FOS product workflow — upload via Product → Workflows with stub: "fos-business-pan-verification"
# Product ID: c9b059a8-d47e-4935-90ff-e09719dd96ad (see ardent_ubl/fos.exs)
#
# Business PAN Verification (Company / Partnership Firm) — parent/child variant.
#
# ONE workflow, ONE step list. The DAG always contains both the child steps
# (form → api → validate → save) and the parent attempt_i steps; every step
# checks the "child_of" input in its OWN eligibility function, so only one
# half of the DAG is ever eligible for a given run:
#
#   PARENT (no "child_of" — what tasks/UDC trigger): a chain of attempt_i steps.
#   attempt_i spawns a CHILD run of THIS SAME workflow (workflow_stub from ctx)
#   with inputs + {"child_of" => parent run id, "notify_step_id" => "attempt_i"},
#   then parks on "message". Its step UI embeds the child run's full workflow UI
#   (DagExecutorComponent — child steps, PAN form, live polling). When the child
#   ends, the parent wakes and reads the child run status:
#     • completed          → attempt_i {:completed, …} — parent run completes.
#     • failed / cancelled → attempt_i finishes with "child_status" => "failed";
#                            the DAG regenerates with attempt_{i+1}, which spawns
#                            a FRESH child run in a new step. Repeats until a
#                            child completes.
#   Wakeups: the child notifies the parent on every terminal condition via a
#   scheduled message (deliver_at now+2s, so the child's terminal status is in
#   the DB before the parent reads it). A slow 300s self-poll is kept as a
#   dead-man's switch for child runs that crash without running any step code.
#
#   CHILD ("child_of" set — internal only, never set by callers): single pass
#   form → api → validate → save, no retries:
#     • form     — Company/Firm PAN KYC form (PAN number + optional attachment).
#                  Name comes from the company/firm record (Applicants form).
#                  Requires document_type == "PAN" and non-blank document_uid.
#     • api      — calls BusinessPanVerificationAPI, validates, then persists
#                  flat business_pan_* fields and encrypted provider artifacts
#                  to the KYC record before returning status-only state.
#     • validate — confirms the API step recorded a valid, persisted result.
#     • save     — emits the final status and KYC summary descriptor; it does
#                  not carry or re-persist provider data.
#   Any failure (api error, validation failure, save-retries exhausted) notifies
#   the parent and returns {:failed, …} — the child RUN fails; retrying is the
#   parent's job, in a new child run.
#
# API module: Dash.Integrations.Signzy.KYB.BusinessPanVerificationAPI
#   (POST {base_url}/api/v3/businessPan/verification, body {"name", "number",
#   "fuzzy" => "true", "panStatus" => "true"}; creds via
#   Signzy.Utils.default_signzy_creds/0 — SIGNZY_API_CONFIG stub DEFAULT,
#   fallback SIGNZY_EQUIFAX_LITE_CONFIG).
# Docs: https://portal.signzy.app/#/api-catalog/business-pan-verification/docs
#
# INPUT: create the run with ONE of:
#   %{"company_kyc_info_id" => id}
#   %{"partnership_firm_kyc_info_id" => id}
# ("child_of" / "notify_step_id" are reserved for the parent→child spawn.)
#
# NOTE: this is a SCRIPT (.exs). It binds `workflow_config` and `orchestrator` at
# the top level for the workflow uploader to capture.
# Workflow stub for upload: "fos-business-pan-verification"

# Persisted summary actions carry only identifiers and status. The click handler
# reauthorizes and reloads the owned record before presenting a locally masked ID.
kyc_summary_action_ast =
  quote do
    fn data, application, current_user ->
      try do
        application_id = Map.get(application || %{}, :id) || Map.get(application || %{}, "id")
        user_id = Map.get(current_user || %{}, :id) || Map.get(current_user || %{}, "id")
        kyc_info_id = Map.get(data || %{}, "kyc_info_id")
        entity_kind = Map.get(data || %{}, "entity_kind")

        policy =
          case entity_kind do
            "company" -> ["application", ["companies", "read", ["company_kyc_info", "read"]]]
            "partnership_firm" ->
              [
                "application",
                ["partnership_firms", "read", ["partnership_firm_kyc_info", "read"]]
              ]
            _ -> nil
          end

        with false <- is_nil(application_id) or is_nil(user_id) or is_nil(kyc_info_id),
             true <- is_list(policy),
             {:ok, _authorization} <-
               Dash.Authorization.Application.authorize(user_id, application_id, policy) do
          {kyc_info, parent} =
            case entity_kind do
              "company" ->
                kyc = Dash.Companies.get_kyc_info!(kyc_info_id)
                {kyc, Dash.Companies.get_company!(kyc.company_id)}

              "partnership_firm" ->
                kyc = Dash.PartnershipFirms.get_kyc_info!(kyc_info_id)
                {kyc, Dash.PartnershipFirms.get_partnership_firm!(kyc.partnership_firm_id)}
            end

          if to_string(Map.get(parent, :application_id)) == to_string(application_id) do
            normalized =
              kyc_info.document_uid
              |> to_string()
              |> String.trim()
              |> String.replace(~r/[^[:alnum:]]/u, "")

            masked =
              if String.length(normalized) < 8,
                do: "••••",
                else: "••••••" <> String.slice(normalized, -4, 4)

            {:ok,
             "#{kyc_info.document_type || "KYC"}: #{masked} · Verification: #{kyc_info.verification_status || "Not recorded"} · Workflow: #{Map.get(data, "status") || "completed"}"}
          else
            {:error, "KYC summary is unavailable"}
          end
        else
          _ -> {:error, "KYC summary is unavailable"}
        end
      rescue
        _ -> {:error, "KYC summary is unavailable"}
      end
    end
  end

kyc_summary_action_encoded =
  kyc_summary_action_ast |> :erlang.term_to_binary() |> Base.encode64()

# ── PAN KYC form (Company or Partnership Firm) ────────────────────────────────
pan_form_ast =
  quote do
    fn workflow_inputs, _step_results, current_user, saved_item, ctx ->
      resolve_target = fn inputs, kyc_info ->
        cond do
          id = Map.get(inputs, "company_kyc_info_id") ->
            company = Dash.Companies.get_company!(kyc_info.company_id)

            %{
              kind: :company,
              kyc_info: kyc_info,
              kyc_info_id: id,
              entity: company,
              entity_name: company.name,
              entity_key: "company_kyc_info",
              form_module: DashWeb.Company.KycInfoLive.FormComponent,
              parent_id_key: :company_id,
              parent_name_key: :company_name,
              parent_id: kyc_info.company_id
            }

          id = Map.get(inputs, "partnership_firm_kyc_info_id") ->
            firm = Dash.PartnershipFirms.get_partnership_firm!(kyc_info.partnership_firm_id)

            %{
              kind: :partnership_firm,
              kyc_info: kyc_info,
              kyc_info_id: id,
              entity: firm,
              entity_name: firm.name,
              entity_key: "partnership_firm_kyc_info",
              form_module: DashWeb.PartnershipFirm.KycInfoLive.FormComponent,
              parent_id_key: :partnership_firm_id,
              parent_name_key: :partnership_firm_name,
              parent_id: kyc_info.partnership_firm_id
            }

          true ->
            raise "Business PAN workflow requires company_kyc_info_id or partnership_firm_kyc_info_id"
        end
      end

      load_authorized_target = fn ->
        try do
          application = Map.get(ctx, :application) || Map.get(ctx, "application")
          application_id = Map.get(application || %{}, :id) || Map.get(application || %{}, "id")
          user_id = Map.get(current_user || %{}, :id) || Map.get(current_user || %{}, "id")

          {entity_kind, kyc_info_id} =
            cond do
              id = Map.get(workflow_inputs, "company_kyc_info_id") -> {"company", id}
              id = Map.get(workflow_inputs, "partnership_firm_kyc_info_id") ->
                {"partnership_firm", id}
              true -> {nil, nil}
            end

          policy =
            case entity_kind do
              "company" ->
                ["application", ["companies", "read", ["company_kyc_info", "read"]]]

              "partnership_firm" ->
                [
                  "application",
                  ["partnership_firms", "read", ["partnership_firm_kyc_info", "read"]]
                ]

              _ -> nil
            end

          with false <- is_nil(application_id) or is_nil(user_id) or is_nil(kyc_info_id),
               true <- is_list(policy),
               {:ok, _authorization} <-
                 Dash.Authorization.Application.authorize(user_id, application_id, policy) do
            kyc_info =
              case entity_kind do
                "company" -> Dash.Companies.get_kyc_info!(kyc_info_id)
                "partnership_firm" -> Dash.PartnershipFirms.get_kyc_info!(kyc_info_id)
              end

            target = resolve_target.(workflow_inputs, kyc_info)
            owner_application_id = Map.get(target.entity, :application_id)

            if to_string(owner_application_id) == to_string(application_id) do
              {:ok, target, application, user_id}
            else
              {:error, :unavailable}
            end
          else
            _ -> {:error, :unavailable}
          end
        rescue
          _ -> {:error, :unavailable}
        end
      end

      blank? = fn
        nil -> true
        "" -> true
        v when is_binary(v) -> String.trim(v) == ""
        _ -> false
      end

      render_form = fn target, kyc_info, application ->
        application = Dash.Repo.preload(application, product: :application_requirements)

        # PAN + document only. Name is taken from company/firm Applicants record.
        # Fuzzy Match / PAN Status are hardcoded to "true" on the API call.
        upload_layout = [
          ["document_uid", "PAN", "text"],
          ["attachments", "Document", "files"]
        ]

        assigns =
          %{
            module: target.form_module,
            id: kyc_info.id || :new,
            action: :edit,
            kyc_info: kyc_info,
            application_id: application.id,
            product_id: application.product_id,
            user_layout: upload_layout,
            udf: []
          }
          |> Map.put(target.parent_id_key, target.parent_id)
          |> Map.put(target.parent_name_key, target.entity_name)

        [
          "multi",
          [
            [
              "text",
              "Signzy will verify the saved company/firm name and PAN. Fuzzy Match and PAN Status default to true. Edit the applicant record if the saved name must change."
            ],
            ["live_component", assigns]
          ]
        ]
      end

      case load_authorized_target.() do
        {:ok, target, application, user_id} ->
          case saved_item do
            nil ->
              {:waiting, render_form.(target, target.kyc_info, application), %{}}

            %{} = _item ->
              db_kyc_info = target.kyc_info
              document_type = db_kyc_info.document_type
              document_uid = db_kyc_info.document_uid

              uid_ok? = not blank?.(document_uid)
              name_ok? = not blank?.(target.entity_name)

              if to_string(document_type || "") == "PAN" and uid_ok? and name_ok? do
                {:completed,
                 %{"kyc_info_id" => db_kyc_info.id, "authorized_user_id" => user_id}}
              else
                {:waiting, render_form.(target, db_kyc_info, application), %{}}
              end
          end

        {:error, _reason} ->
          {:error, "KYC record is unavailable"}
      end
    end
  end

pan_form_encoded = pan_form_ast |> :erlang.term_to_binary() |> Base.encode64()

# ── The DAG config function (re-resolved on every spawn from workflow_state) ────
dag_executor_config_fn_ast =
  quote do
    fn workflow_inputs, workflow_state, application ->
      parent_run_id = Map.get(workflow_inputs, "child_of")
      notify_step_id = Map.get(workflow_inputs, "notify_step_id")

      # Mode is decided per step by its eligibility fn, not by branching here.
      child_mode? = fn inputs -> not is_nil(Map.get(inputs, "child_of")) end
      parent_mode? = fn inputs -> is_nil(Map.get(inputs, "child_of")) end

      # ── Child → parent notification ─────────────────────────────────────────
      # Scheduled +2s so this run's terminal status is persisted before the
      # parent wakes and reads it (the Poller delivers once due). Only ever
      # called from child steps; guarded anyway.
      notify_parent = fn ctx ->
        if parent_run_id do
          try do
            Dash.Automation.Workflows.DAGExecutor.create_message(
              parent_run_id,
              %{"step_id" => notify_step_id, "child_run_id" => ctx.run_id},
              type: "scheduled_message",
              deliver_at: DateTime.add(DateTime.utc_now(), 2, :second),
              orchestrator: ctx.orchestrator
            )
          rescue
            _ -> :ok
          end
        end

        :ok
      end

      # ── Small shared helpers ───────────────────────────────────────────────
      norm_string = fn
        nil -> ""
        v when is_binary(v) -> String.trim(v)
        v -> v |> to_string() |> String.trim()
      end

      # Resolve Company vs Partnership Firm target from workflow inputs. Inputs
      # always carry exactly one of the two kyc-info ids (the parent passes its
      # inputs through to the child).
      resolve_target = fn inputs, kyc_info ->
        company_input = Map.get(inputs, "company_kyc_info_id")
        firm_input = Map.get(inputs, "partnership_firm_kyc_info_id")

        cond do
          is_binary(company_input) and company_input != "" ->
            company = Dash.Companies.get_company!(kyc_info.company_id)

            %{
              kind: :company,
              kyc_info: kyc_info,
              kyc_info_id: company_input,
              entity: company,
              entity_name: company.name || "",
              entity_key: "company_kyc_info"
            }

          is_binary(firm_input) and firm_input != "" ->
            firm = Dash.PartnershipFirms.get_partnership_firm!(kyc_info.partnership_firm_id)

            %{
              kind: :partnership_firm,
              kyc_info: kyc_info,
              kyc_info_id: firm_input,
              entity: firm,
              entity_name: firm.name || "",
              entity_key: "partnership_firm_kyc_info"
            }

          true ->
            raise "Business PAN workflow requires company_kyc_info_id or partnership_firm_kyc_info_id"
        end
      end

      authorize_target = fn inputs, requested_kyc_info_id, user_id ->
        try do
          application_id = Map.get(application || %{}, :id) || Map.get(application || %{}, "id")

          {entity_kind, input_kyc_info_id} =
            cond do
              id = Map.get(inputs, "company_kyc_info_id") -> {"company", id}
              id = Map.get(inputs, "partnership_firm_kyc_info_id") ->
                {"partnership_firm", id}
              true -> {nil, nil}
            end

          same_reference? =
            not is_nil(input_kyc_info_id) and
              to_string(input_kyc_info_id) == to_string(requested_kyc_info_id)

          policy =
            case entity_kind do
              "company" ->
                ["application", ["companies", "read", ["company_kyc_info", "read"]]]

              "partnership_firm" ->
                [
                  "application",
                  ["partnership_firms", "read", ["partnership_firm_kyc_info", "read"]]
                ]

              _ -> nil
            end

          with true <- same_reference?,
               false <- is_nil(application_id) or is_nil(user_id),
               true <- is_list(policy),
               {:ok, _authorization} <-
                 Dash.Authorization.Application.authorize(user_id, application_id, policy) do
            kyc_info =
              case entity_kind do
                "company" -> Dash.Companies.get_kyc_info!(input_kyc_info_id)
                "partnership_firm" ->
                  Dash.PartnershipFirms.get_kyc_info!(input_kyc_info_id)
              end

            target = resolve_target.(inputs, kyc_info)
            owner_application_id = Map.get(target.entity, :application_id)

            if to_string(owner_application_id) == to_string(application_id) do
              {:ok, target}
            else
              {:error, "kyc_access_denied"}
            end
          else
            _ -> {:error, "kyc_access_denied"}
          end
        rescue
          _ -> {:error, "kyc_access_denied"}
        end
      end

      # ── Signzy Business PAN via the integration module ─────────────────────
      # call_api/2 handles creds, HTTP and the request/response S3 attachments;
      # parse/1 supplies the flat display fields; valid?/1 is the acceptance
      # rule. No response parsing lives in this workflow.
      api_module = Dash.Integrations.Signzy.KYB.BusinessPanVerificationAPI

      workflow_log = fn step_id, event, details ->
        try do
          detail_str =
            (details || %{})
            |> Map.take(["status", "failure_type", "valid", "persisted", "autofill_stored"])
            |> Enum.map(fn {k, v} -> "#{k}=#{inspect(v)}" end)
            |> Enum.join(" ")

          :logger.info("[business-pan-verification] #{step_id} #{event} #{detail_str}")
        rescue
          _ -> :ok
        end
      end

      status_render = fn title, status ->
        ["list", [title, [["Status", status]]]]
      end

      kyc_summary_render = fn ctx, step, kyc_info_id, entity_kind, workflow_status ->
        [
          "action_button",
          "View verified KYC summary",
          %{
            "id" => "workflow-kyc-summary-#{ctx.run_id}-#{step}",
            "kyc_info_id" => kyc_info_id,
            "entity_kind" => entity_kind,
            "status" => workflow_status
          },
          unquote(kyc_summary_action_encoded)
        ]
      end

      # ── Save plumbing ──────────────────────────────────────────────────────
      # Persist provider artifacts and parsed fields before returning from the
      # API step so raw provider data never enters durable workflow state.
      persist_verification = fn ctx, validate_result, inputs, user_id ->
        kyc_info_id = Map.get(validate_result, "kyc_info_id")
        document_uid = Map.get(validate_result, "document_uid")
        response_body = Map.get(validate_result, "response") || %{}
        attachments = Map.get(validate_result, "attachments") || %{}

        with {:ok, target} <- authorize_target.(inputs, kyc_info_id, user_id) do
          kyc_info = target.kyc_info

          verified_attrs =
            api_module.to_kyc_info_attrs(response_body, kyc_info.udfd, document_uid)

          case DashWeb.Automation.ExecutorUtils.update(
                 ctx,
                 target.entity_key,
                 kyc_info,
                 verified_attrs,
                 %{},
                 %{"new_files" => attachments, "delete_files" => []}
               ) do
            {:ok, _saved} -> {:ok, true}
            _other -> {:error, "kyc_update_failed"}
          end
        end
      end

      persist_provider_artifacts = fn ctx, inputs, kyc_info_id, user_id, attachments ->
        attachments = if is_map(attachments), do: attachments, else: %{}

        if map_size(attachments) == 0 do
          {:ok, true}
        else
          with {:ok, target} <- authorize_target.(inputs, kyc_info_id, user_id) do
            case DashWeb.Automation.ExecutorUtils.update(
                   ctx,
                   target.entity_key,
                   target.kyc_info,
                   %{},
                   %{},
                   %{"new_files" => attachments, "delete_files" => []}
                 ) do
              {:ok, _saved} -> {:ok, true}
              _other -> {:error, "provider_artifact_storage_failed"}
            end
          end
        end
      end

      with_retries = fn fun ->
        Enum.reduce_while(0..2, {:error, "not attempted"}, fn attempt, _acc ->
          if attempt > 0, do: Process.sleep(attempt * 1000)

          outcome =
            try do
              fun.()
            rescue
              e -> {:error, Exception.message(e)}
            end

          case outcome do
            {:ok, _} = ok -> {:halt, ok}
            {:error, _} = err -> if attempt >= 2, do: {:halt, err}, else: {:cont, err}
          end
        end)
      end

      # ── Child steps (single pass, no retries — the parent respawns) ────────
      form_step = [
        "form",
        "Review Business PAN Details",
        [[], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
        fn _wi, _sr, message, _ctx ->
          case message do
            nil -> {:waiting, ["form", unquote(pan_form_encoded)], %{}}
            msg ->
              {:ok,
               (msg["form_result"] || %{})
               |> Map.take(["kyc_info_id", "authorized_user_id"])}
          end
        end
      ]

      api_step = [
        "api",
        "Verify Business PAN",
        [["form"], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
        fn inputs, step_results, _message, ctx ->
          form_result = Map.get(step_results, "form", %{})

          kyc_info_id =
            Map.get(form_result, "kyc_info_id") ||
              Map.get(inputs, "company_kyc_info_id") ||
              Map.get(inputs, "partnership_firm_kyc_info_id")

          user_id = Map.get(form_result, "authorized_user_id")

          fail = fn reason_code, failure_type ->
            failure_type = failure_type || "provider_error"
            workflow_log.("api", "failed", %{"failure_type" => failure_type})

            notify_parent.(ctx)

            {:failed,
             %{
               "status" => "failed",
               "kyc_info_id" => kyc_info_id,
               "reason" => reason_code,
               "failure_type" => failure_type,
               "render_component" => status_render.("Business PAN Verification", "Failed")
             }}
          end

          try do
            case authorize_target.(inputs, kyc_info_id, user_id) do
              {:ok, target} ->
                kyc_info = target.kyc_info

                unless to_string(kyc_info.document_type || "") == "PAN" do
                  fail.("invalid_document_type", "user_fixable")
                else
                  pan_number = norm_string.(kyc_info.document_uid)

                  # Name from company/firm Applicants record (already entered on create/edit).
                  request_name = norm_string.(target.entity_name)

                  cond do
                    pan_number == "" ->
                      fail.("missing_pan", "user_fixable")

                    request_name == "" ->
                      fail.("missing_entity_name", "user_fixable")

                    true ->
                      case api_module.call_api(request_name, pan_number) do
                        {:ok, response_body, api_attachments} ->
                          if api_module.valid?(response_body) do
                            persist_input = %{
                              "kyc_info_id" => target.kyc_info_id,
                              "document_uid" => pan_number,
                              "response" => response_body,
                              "attachments" => api_attachments
                            }

                            case with_retries.(fn ->
                                   persist_verification.(ctx, persist_input, inputs, user_id)
                                 end) do
                              {:ok, _} ->
                                entity_kind = Atom.to_string(target.kind)

                                workflow_log.("api", "ok", %{
                                  "valid" => true,
                                  "persisted" => true
                                })

                                {:ok,
                                 %{
                                   "status" => "ok",
                                   "kyc_info_id" => target.kyc_info_id,
                                   "entity_kind" => entity_kind,
                                   "valid" => true,
                                   "persisted" => true,
                                   "render_component" =>
                                     kyc_summary_render.(
                                       ctx,
                                       "api",
                                       target.kyc_info_id,
                                       entity_kind,
                                       "verified"
                                     )
                                 }}

                              {:error, "kyc_access_denied"} ->
                                fail.("kyc_access_denied", "authorization_error")

                              {:error, _reason} ->
                                fail.("kyc_update_failed", "provider_error")
                            end
                          else
                            case with_retries.(fn ->
                                   persist_provider_artifacts.(
                                     ctx,
                                     inputs,
                                     target.kyc_info_id,
                                     user_id,
                                     api_attachments
                                   )
                                 end) do
                              {:ok, _} ->
                                fail.("verification_not_accepted", "user_fixable")

                              {:error, "kyc_access_denied"} ->
                                fail.("kyc_access_denied", "authorization_error")

                              {:error, _reason} ->
                                fail.("provider_artifact_storage_failed", "storage_error")
                            end
                          end

                        {:error, _reason} ->
                          fail.("provider_call_failed", "provider_error")
                      end
                  end
                end

              {:error, _reason} ->
                fail.("kyc_access_denied", "authorization_error")
            end
          rescue
            _exception ->
              fail.("unexpected_error", "provider_error")
          end
        end
      ]

      validate_step = [
        "validate",
        "Review Business PAN Verification",
        [
          ["api"],
          fn inputs, step_results, _ctx ->
            child_mode?.(inputs) and get_in(step_results, ["api", "status"]) == "ok"
          end
        ],
        fn _wi, step_results, _message, ctx ->
          api_result = Map.get(step_results, "api", %{})
          kyc_info_id = Map.get(api_result, "kyc_info_id")
          try do
            if Map.get(api_result, "valid") == true and Map.get(api_result, "persisted") == true do
              entity_kind = Map.get(api_result, "entity_kind")
              workflow_log.("validate", "passed", %{"valid" => true, "persisted" => true})

              {:ok,
               %{
                 "valid" => true,
                 "persisted" => true,
                 "kyc_info_id" => kyc_info_id,
                 "entity_kind" => entity_kind,
                 "render_component" =>
                   kyc_summary_render.(ctx, "validate", kyc_info_id, entity_kind, "verified")
               }}
            else
              workflow_log.("validate", "failed", %{"valid" => false, "persisted" => false})
              notify_parent.(ctx)

              {:failed,
               %{
                 "valid" => false,
                 "kyc_info_id" => kyc_info_id,
                 "reason" => "business_pan_validation_failed",
                 "render_component" => status_render.("Business PAN Validation", "Failed")
               }}
            end
          rescue
            _exception ->
              notify_parent.(ctx)

              {:failed,
               %{
                 "valid" => false,
                 "kyc_info_id" => kyc_info_id,
                 "reason" => "business_pan_validation_error",
                 "render_component" => status_render.("Business PAN Validation", "Errored")
               }}
          end
        end
      ]

      save_step = [
        "save",
        "Save Verified Business PAN",
        [
          ["validate"],
          fn inputs, step_results, _ctx ->
            child_mode?.(inputs) and get_in(step_results, ["validate", "valid"]) == true
          end
        ],
        fn _inputs, step_results, _message, ctx ->
          try do
            validate_result = Map.get(step_results, "validate", %{})
            kyc_info_id = Map.get(validate_result, "kyc_info_id")
            entity_kind = Map.get(validate_result, "entity_kind")

            if Map.get(validate_result, "persisted") == true do
              workflow_log.("save", "verified", %{"status" => "completed", "persisted" => true})
              notify_parent.(ctx)

              {:completed,
               %{
                 "status" => "completed",
                 "kyc_info_id" => kyc_info_id,
                 "entity_kind" => entity_kind,
                 "verification_status" => "Yes",
                 "persisted" => true,
                 "render_component" =>
                   kyc_summary_render.(ctx, "save", kyc_info_id, entity_kind, "completed")
               }}
            else
              workflow_log.("save", "failed", %{"status" => "failed", "persisted" => false})
              notify_parent.(ctx)

              {:failed,
               %{
                 "status" => "failed",
                 "kyc_info_id" => kyc_info_id,
                 "reason" => "business_pan_save_failed",
                 "render_component" => status_render.("Business PAN Save", "Failed")
               }}
            end
          rescue
            _exception ->
              workflow_log.("save", "failed", %{"status" => "failed"})
              notify_parent.(ctx)

              {:failed,
               %{
                 "status" => "failed",
                 "reason" => "business_pan_save_failed",
                 "render_component" => status_render.("Business PAN Save", "Failed")
               }}
          catch
            _kind, _reason ->
              workflow_log.("save", "failed", %{"status" => "failed"})
              notify_parent.(ctx)

              {:failed,
               %{
                 "status" => "failed",
                 "reason" => "business_pan_save_failed",
                 "render_component" => status_render.("Business PAN Save", "Failed")
               }}
          end
        end
      ]

      # ── Parent steps: attempt_i spawns a child run and parks until it ends ──
      steps = Map.get(workflow_state, "steps", %{})

      attempt_index = fn id ->
        if is_binary(id) and String.starts_with?(id, "attempt_") do
          case Integer.parse(String.replace_prefix(id, "attempt_", "")) do
            {n, ""} -> n
            _ -> nil
          end
        end
      end

      last_failed_attempt =
        Enum.reduce(steps, -1, fn {id, entry}, acc ->
          n = attempt_index.(id)

          if n && get_in(entry, ["result", "child_status"]) == "failed",
            do: max(acc, n),
            else: acc
        end)

      max_attempt = last_failed_attempt + 1

      child_embed = fn child_run_id, i ->
        [
          "live_component",
          %{
            module: DashWeb.WorkflowsLive.DagExecutorComponent,
            id: "bpan-child-#{child_run_id}",
            workflow_run_id: child_run_id,
            orchestrator: Dash.Automation.Workflows.Orchestrator,
            workflow_name: "Business PAN Verification — attempt #{i + 1}",
            mobile: true,
            presentation: :timeline,
            show_workflow_title: false,
            hide_step_numbers: true
          }
        ]
      end

      schedule_wakeup = fn ctx, step_id, seconds ->
        Dash.Automation.Workflows.DAGExecutor.create_message(
          ctx.run_id,
          %{"step_id" => step_id},
          type: "scheduled_message",
          deliver_at: DateTime.add(DateTime.utc_now(), seconds, :second),
          orchestrator: ctx.orchestrator
        )
      end

      child_status = fn child_run_id, ctx ->
        case Dash.Automation.Workflows.Orchestrator.get_status(child_run_id, %{
               application: ctx.application,
               orchestrator: ctx.orchestrator
             }) do
          %{status: status} -> status
          _ -> nil
        end
      end

      attempt_step = fn i ->
        step_id = "attempt_#{i}"

        gate =
          if i == 0 do
            [[], fn inputs, _sr, _ctx -> parent_mode?.(inputs) end]
          else
            prev = "attempt_#{i - 1}"

            [
              [prev],
              fn inputs, step_results, _ctx ->
                parent_mode?.(inputs) and
                  get_in(step_results, [prev, "child_status"]) == "failed"
              end
            ]
          end

        [
          step_id,
          "Verify Business PAN — Attempt #{i + 1}",
          gate,
          fn inputs, step_results, _message, ctx ->
            prior = Map.get(step_results, step_id) || %{}

            case Map.get(prior, "child_run_id") do
              nil ->
                # First run of this attempt: spawn a child run of this same
                # workflow. "child_of" selects the child half of the DAG;
                # "notify_step_id" routes the child's terminal notification
                # back to this step.
                child_inputs =
                  inputs
                  |> Map.drop(["child_of", "notify_step_id"])
                  |> Map.merge(%{
                    "child_of" => ctx.run_id,
                    "notify_step_id" => step_id
                  })

                case Dash.Automation.Workflows.Orchestrator.create_workflow_run(
                       %{
                         workflow_stub: ctx.workflow_stub,
                         application_id: ctx.application && ctx.application.id,
                         stub: "#{ctx.run_stub || ctx.run_id}-attempt-#{i}",
                         instance: Dash.Automation.Workflows.Orchestrator.local_instance_id(),
                         inputs: child_inputs
                       },
                       orchestrator: ctx.orchestrator
                     ) do
                  {:ok, child_run} ->
                    # Dead-man's switch only — the child's own terminal
                    # notification (+2s) is the normal wakeup.
                    schedule_wakeup.(ctx, step_id, 300)

                    {:waiting, "message",
                     %{
                       "child_run_id" => child_run.id,
                       "child_status" => "running",
                       "render_component" => child_embed.(child_run.id, i)
                     }}

                  _other ->
                    {:failed,
                     %{
                       "reason" => "Unable to start the verification run",
                       "failure_code" => "child_start_failed",
                       "render_component" => [
                         "list",
                         [
                           "Business PAN Verification",
                           [
                             ["Status", "Failed"],
                             ["Reason", "Unable to start the verification run"],
                             ["Error Code", "child_start_failed"]
                           ]
                         ]
                       ]
                     }}
                end

              child_run_id ->
                # Woken by the child's terminal notification (or the fallback
                # poll) — the child status is authoritative either way.
                case child_status.(child_run_id, ctx) do
                  "completed" ->
                    {:completed,
                     %{
                       "child_run_id" => child_run_id,
                       "child_status" => "completed",
                       "render_component" => child_embed.(child_run_id, i)
                     }}

                  status when status in ["failed", "cancelled"] ->
                    # Step finishes; the regenerated DAG adds attempt_{i+1},
                    # which spawns a fresh child run in a new step.
                    {:ok,
                     %{
                       "child_run_id" => child_run_id,
                       "child_status" => "failed",
                       "child_run_status" => status,
                       "render_component" => child_embed.(child_run_id, i)
                     }}

                  _still_running ->
                    schedule_wakeup.(ctx, step_id, 300)
                    {:waiting, "message", prior}
                end
            end
          end
        ]
      end

      attempt_steps = Enum.map(0..max_attempt, attempt_step)

      [[form_step, api_step, validate_step, save_step] ++ attempt_steps, %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.Automation.Workflows.Orchestrator
