# FOS product workflow — upload via Product → Workflows with stub: "fos-gst-extraction"
# Product ID: 5560461f-6d69-48c3-b8b7-e2ef6df625ab (see FOS/fos.exs)
# Install: mix run "Demo Configs/demo-originator.mannjal/FOS/install_workflows.exs"
#
# GST extraction workflow (sole prop / company / partnership firm).
# Restored from Downloads final; company support is resolve-target only (no OOM changes).
#
# Cloned from the working Udyam extraction workflow structure, GST-specific parts
# swapped in. Dedicated workflow — does NOT share the combined KYB workflow.
#
# API calls go through Dash.Integrations.Signzy.KYB.Extraction.GstRcAPI:
# call_api/1 (creds, document URLs, HTTP; stores request/response as encrypted
# S3 attachments and returns {:ok, body, attachments}), parse/1 (flat gst_*
# fields), valid?/1 and to_kyc_info_attrs/2.
#
# ONE workflow, ONE step list — parent/child variant. The DAG always contains
# both the child steps (form → api → validate → save) and the parent attempt_i
# steps; every step checks the "child_of" input in its OWN eligibility function:
#
#   PARENT (no "child_of" — what tasks/UDC trigger): a chain of attempt_i steps,
#   CAPPED AT 5 ATTEMPTS (the old 5-round cap). attempt_i spawns a CHILD run of
#   THIS SAME workflow with inputs + {"child_of" => parent run id,
#   "notify_step_id" => "attempt_i"}, parks on "message" and embeds the child
#   run's full workflow UI in its step UI. Child completed → parent completes;
#   child failed/cancelled → the DAG regenerates with attempt_{i+1} (up to the
#   cap), which spawns a FRESH child run. The child notifies the parent on every
#   terminal condition via a scheduled message (now+2s); a 300s self-poll
#   remains as a dead-man's switch.
#
#   CHILD ("child_of" set — internal only): single pass, no retries:
#     • form     — show the existing KYC/KYB record in EDIT mode. On submit,
#                  require document_type in ["GST", "GST Certificate"] and at
#                  least one attachment (verified via DB reload).
#     • api      — GstRcAPI.call_api(attachments), then persist + autofill in
#                  the same step. Store only status, record references and
#                  aggregate autofill outcomes in workflow state; provider
#                  data lives on the KYC record and encrypted attachments.
#     • validate — confirms the API step recorded a valid, persisted result.
#     • save     — confirms the persist done during api (to_kyc_info_attrs/2
#                  flat gst_* udfd fields, document_uid = GSTIN,
#                  verification_status = "Yes") and returns status only;
#                  blank-only Business Info + GSTR autofill remains non-fatal.
#   Any failure notifies the parent and returns {:failed, …} — the child RUN
#   fails; retrying is the parent's job, in a new child run.
#
# render_component audit cards on all automated steps.
# All automated steps emit :logger.info lines tagged [gst-extraction].
#
# INPUT: create the run with ONE of:
#   %{"sole_prop_kyc_info_id" => kyc_info_id}
#   %{"company_kyc_info_id" => kyc_info_id}
#   %{"partnership_firm_kyc_info_id" => kyc_info_id}
#
# NOTE: this is a SCRIPT (.exs). It binds `workflow_config` and `orchestrator` at
# the top level for the workflow uploader to capture.
# Workflow stub for upload: "fos-gst-extraction"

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
            "sole_prop" ->
              [
                "application",
                ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]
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

              "sole_prop" ->
                kyc = Dash.SoleProprietorships.get_kyc_info!(kyc_info_id)
                {kyc,
                 Dash.SoleProprietorships.get_sole_proprietorship!(
                   kyc.sole_proprietorship_id
                 )}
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

# ── GST document form (5-arg form fn, evaluated by DagExecutorComponent) ───────
gst_form_ast =
  quote do
    fn workflow_inputs, _step_results, current_user, saved_item, ctx ->
      gst_aliases = ["GST", "GST Certificate"]
      gst_type? = fn dt -> to_string(dt || "") in gst_aliases end

      attachment_count_of = fn
        att when is_map(att) -> map_size(att)
        att when is_list(att) -> length(att)
        _ -> 0
      end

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
              form_module: DashWeb.PartnershipFirm.KycInfoLive.FormComponent,
              parent_id_key: :partnership_firm_id,
              parent_name_key: :partnership_firm_name,
              parent_id: kyc_info.partnership_firm_id
            }

          id = Map.get(inputs, "sole_prop_kyc_info_id") ->
            sp = Dash.SoleProprietorships.get_sole_proprietorship!(kyc_info.sole_proprietorship_id)

            %{
              kind: :sole_prop,
              kyc_info: kyc_info,
              kyc_info_id: id,
              entity: sp,
              entity_name: sp.name,
              form_module: DashWeb.SoleProprietorship.KycInfoLive.FormComponent,
              parent_id_key: :sole_proprietorship_id,
              parent_name_key: :sole_proprietorship_name,
              parent_id: kyc_info.sole_proprietorship_id
            }

          true ->
            raise "GST workflow requires sole_prop_kyc_info_id, company_kyc_info_id, or partnership_firm_kyc_info_id"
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
              id = Map.get(workflow_inputs, "sole_prop_kyc_info_id") -> {"sole_prop", id}
              true -> {nil, nil}
            end

          policy =
            case entity_kind do
              "company" -> ["application", ["companies", "read", ["company_kyc_info", "read"]]]
              "partnership_firm" ->
                ["application", ["partnership_firms", "read", ["partnership_firm_kyc_info", "read"]]]
              "sole_prop" ->
                ["application", ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]]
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
                "sole_prop" -> Dash.SoleProprietorships.get_kyc_info!(kyc_info_id)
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

      render_form = fn target, kyc_info, application ->
        application = Dash.Repo.preload(application, product: :application_requirements)

        assigns =
          %{
            module: target.form_module,
            id: kyc_info.id || :new,
            action: :edit,
            kyc_info: kyc_info,
            application_id: application.id,
            product_id: application.product_id,
            user_layout: [["attachments", "Document", "files"]],
            udf: []
          }
          |> Map.put(target.parent_id_key, target.parent_id)
          |> Map.put(target.parent_name_key, target.entity_name)

        ["live_component", assigns]
      end

      case load_authorized_target.() do
        {:ok, target, application, user_id} ->
          case saved_item do
            nil ->
              {:waiting, render_form.(target, target.kyc_info, application), %{}}

            %{} = _item ->
              db_kyc_info = target.kyc_info

              document_type = db_kyc_info.document_type

              db_attachments = db_kyc_info.attachments || %{}

              if gst_type?.(document_type) and attachment_count_of.(db_attachments) > 0 do
                {:completed,
                 %{
                   "kyc_info_id" => db_kyc_info.id,
                   "authorized_user_id" => user_id,
                   "gst_doc_kind" => "gst",
                   "entity_kind" => to_string(target.kind)
                 }}
              else
                {:waiting, render_form.(target, db_kyc_info, application), %{}}
              end
          end

        {:error, _reason} ->
          {:error, "KYC record is unavailable"}
      end
    end
  end

gst_form_encoded = gst_form_ast |> :erlang.term_to_binary() |> Base.encode64()

# ── The DAG config function (re-resolved on every spawn from workflow_state) ────
dag_executor_config_fn_ast =
  quote do
    fn workflow_inputs, workflow_state, application ->
      parent_run_id = Map.get(workflow_inputs, "child_of")
      notify_step_id = Map.get(workflow_inputs, "notify_step_id")

      # Mode is decided per step by its eligibility fn, not by branching here.
      child_mode? = fn inputs -> not is_nil(Map.get(inputs, "child_of")) end
      parent_mode? = fn inputs -> is_nil(Map.get(inputs, "child_of")) end

      # ── Child → parent notification ────────────────────────────────────────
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

      gst_aliases = ["GST", "GST Certificate"]

      gst_type? = fn dt -> to_string(dt || "") in gst_aliases end

      # Minimal entity resolve — sole prop (default) / company / partnership firm.
      resolve_target = fn inputs, kyc_info ->
        company_input = Map.get(inputs, "company_kyc_info_id")
        firm_input = Map.get(inputs, "partnership_firm_kyc_info_id")
        sp_input = Map.get(inputs, "sole_prop_kyc_info_id")

        cond do
          is_binary(company_input) and company_input != "" ->
            company = Dash.Companies.get_company!(kyc_info.company_id)

            %{
              kind: :company,
              kyc_info: kyc_info,
              kyc_info_id: company_input,
              entity: company,
              entity_key: "company_kyc_info",
              bi_assoc: :company_business_info,
              bi_entity_key: "company_business_info",
              gstr_assoc: nil,
              gstr_entity_key: nil
            }

          is_binary(firm_input) and firm_input != "" ->
            firm = Dash.PartnershipFirms.get_partnership_firm!(kyc_info.partnership_firm_id)

            %{
              kind: :partnership_firm,
              kyc_info: kyc_info,
              kyc_info_id: firm_input,
              entity: firm,
              entity_key: "partnership_firm_kyc_info",
              bi_assoc: :partnership_firm_business_info,
              bi_entity_key: "partnership_firm_business_info",
              gstr_assoc: nil,
              gstr_entity_key: nil
            }

          is_binary(sp_input) and sp_input != "" ->
            sp = Dash.SoleProprietorships.get_sole_proprietorship!(kyc_info.sole_proprietorship_id)

            %{
              kind: :sole_prop,
              kyc_info: kyc_info,
              kyc_info_id: sp_input,
              entity: sp,
              entity_key: "sole_proprietorship_kyc_info",
              bi_assoc: :sole_proprietorship_business_info,
              bi_entity_key: "sole_proprietorship_business_info",
              gstr_assoc: :sole_proprietorship_gst_returns,
              gstr_entity_key: "sole_proprietorship_gst_returns"
            }

          true ->
            raise "GST workflow requires sole_prop_kyc_info_id, company_kyc_info_id, or partnership_firm_kyc_info_id"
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
              id = Map.get(inputs, "sole_prop_kyc_info_id") -> {"sole_prop", id}
              true -> {nil, nil}
            end

          same_reference? =
            not is_nil(input_kyc_info_id) and
              to_string(input_kyc_info_id) == to_string(requested_kyc_info_id)

          policy =
            case entity_kind do
              "company" -> ["application", ["companies", "read", ["company_kyc_info", "read"]]]
              "partnership_firm" ->
                ["application", ["partnership_firms", "read", ["partnership_firm_kyc_info", "read"]]]
              "sole_prop" ->
                ["application", ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]]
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
                "partnership_firm" -> Dash.PartnershipFirms.get_kyc_info!(input_kyc_info_id)
                "sole_prop" -> Dash.SoleProprietorships.get_kyc_info!(input_kyc_info_id)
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


      # ── Small shared helpers ───────────────────────────────────────────────
      norm_string = fn
        nil -> ""
        v when is_binary(v) -> String.trim(v)
        v -> v |> to_string() |> String.trim()
      end

      # ── Signzy GST extraction via the integration module ───────────────────
      # call_api/1 handles creds, document URLs, HTTP and the request/response
      # S3 attachments; parse/1 and valid?/1 do the extraction/acceptance.
      api_module = Dash.Integrations.Signzy.KYB.Extraction.GstRcAPI

      # Downstream steps (renders, BI/GSTR autofill) use the short field names —
      # map them from the module's flat parse/1 output.
      extract_gst_fields = fn response ->
        parsed = api_module.parse(response)

        %{
          "gstin" => Map.get(parsed, "gst_gstin"),
          "legalName" => Map.get(parsed, "gst_legal_name"),
          "tradeName" => Map.get(parsed, "gst_trade_name"),
          "constitutionOfBusiness" => Map.get(parsed, "gst_constitution_of_business"),
          "principalPlaceOfBusiness" => Map.get(parsed, "gst_principal_place_of_business"),
          "state" => Map.get(parsed, "gst_state"),
          "pincode" => Map.get(parsed, "gst_pincode"),
          "registrationDate" => Map.get(parsed, "gst_registration_date"),
          "taxpayerType" => Map.get(parsed, "gst_taxpayer_type"),
          "status" => Map.get(parsed, "gst_status"),
          "panNumber" => Map.get(parsed, "gst_pan_number")
        }
      end

      parse_gst_success? = fn response, _extracted_fields ->
        api_module.valid?(response)
      end

      # ── Step audit (UI cards + server logs) ────────────────────────────────
      workflow_log = fn step_id, event, details ->
        try do
          detail_str =
            (details || %{})
            |> Map.take([
              "status",
              "failure_type",
              "valid",
              "persisted",
              "bi_autofill_stored",
              "gstr_autofill_stored",
              "warning_count"
            ])
            |> Enum.map(fn {k, v} -> "#{k}=#{inspect(v)}" end)
            |> Enum.join(" ")

          :logger.info("[gst-extraction] #{step_id} #{event} #{detail_str}")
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
      # Request/response attachments were already uploaded by call_api (the raw
      # response lives there, encrypted — not in udfd or workflow state); udfd
      # gets the FLAT parsed fields (gst_*) from to_kyc_info_attrs/2.
      persist_gst_extraction = fn ctx, workflow_inputs, validate_result, user_id ->
        kyc_info_id = Map.get(validate_result, "kyc_info_id")
        document_uid = Map.get(validate_result, "document_uid")
        raw_response = Map.get(validate_result, "raw_response") || %{}
        attachments = Map.get(validate_result, "attachments") || %{}
        inputs = workflow_inputs || %{}

        with {:ok, target} <- authorize_target.(inputs, kyc_info_id, user_id) do
          kyc_info = target.kyc_info
          verified_attrs = api_module.to_kyc_info_attrs(raw_response, kyc_info.udfd)

          # The validated (normalized) GSTIN wins for document_uid.
          verified_attrs =
            if document_uid in [nil, ""] do
              verified_attrs
            else
              Map.put(verified_attrs, "document_uid", to_string(document_uid))
            end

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

      blank_field? = fn value ->
        case value do
          nil -> true
          "" -> true
          %Date{} -> false
          v when is_binary(v) -> String.trim(v) == ""
          _ -> false
        end
      end

      # Avoid crashing when an association is not defined on the schema.
      safe_preload = fn record, assoc ->
        try do
          schema = record.__struct__

          if function_exported?(schema, :__schema__, 1) and
               assoc in schema.__schema__(:associations) do
            Dash.Repo.preload(record, assoc)
          else
            record
          end
        rescue
          _ -> record
        catch
          _, _ -> record
        end
      end

      assoc_records = fn parent, assoc ->
        parent = safe_preload.(parent, assoc)

        case Map.get(parent, assoc) do
          list when is_list(list) -> list
          %{__struct__: Ecto.Association.NotLoaded} -> []
          nil -> []
          other when is_map(other) -> [other]
          _ -> []
        end
      end

      usable_extracted = fn value ->
        v = norm_string.(value)
        if v in ["", "NA", "N/A"], do: nil, else: v
      end

      parse_gst_date = fn value ->
        case value do
          %Date{} = d ->
            {:ok, d}

          v when is_binary(v) ->
            trimmed = String.trim(v)

            cond do
              trimmed == "" ->
                {:error, :invalid}

              match = Regex.run(~r/^(\d{1,2})\/(\d{1,2})\/(\d{4})$/, trimmed) ->
                [_, d, m, y] = match

                case Date.new(String.to_integer(y), String.to_integer(m), String.to_integer(d)) do
                  {:ok, date} -> {:ok, date}
                  _ -> {:error, :invalid}
                end

              match = Regex.run(~r/^(\d{4})-(\d{2})-(\d{2})$/, trimmed) ->
                [_, y, m, d] = match

                case Date.new(String.to_integer(y), String.to_integer(m), String.to_integer(d)) do
                  {:ok, date} -> {:ok, date}
                  _ -> {:error, :invalid}
                end

              true ->
                {:error, :invalid}
            end

          _ ->
            {:error, :invalid}
        end
      end

      # Blank-only Business Info autofill from GST certificate fields.
      # Never maps constitution/taxpayerType → nature_of_business.
      # Failures are non-fatal ({:ok, warning}).
      apply_gst_business_suggestions = fn ctx, workflow_inputs, validate_result, user_id ->
        try do
          extracted_fields = Map.get(validate_result, "extracted_fields") || %{}
          kyc_info_id = Map.get(validate_result, "kyc_info_id")

          trade_name = usable_extracted.(Map.get(extracted_fields, "tradeName"))
          legal_name = usable_extracted.(Map.get(extracted_fields, "legalName"))
          preferred_name = trade_name || legal_name
          registration_date = usable_extracted.(Map.get(extracted_fields, "registrationDate"))

          suggestions = %{
            "tradeName" => trade_name,
            "legalName" => legal_name,
            "preferredBusinessName" => preferred_name,
            "registrationDate" => registration_date,
            "gstin" => usable_extracted.(Map.get(extracted_fields, "gstin")),
            "constitutionOfBusiness" =>
              usable_extracted.(Map.get(extracted_fields, "constitutionOfBusiness")),
            "principalPlaceOfBusiness" =>
              usable_extracted.(Map.get(extracted_fields, "principalPlaceOfBusiness"))
          }

          base_result = %{
            "stored" => false,
            "business_name" => "No",
            "date_of_incorporation" => "No"
          }

          inputs = workflow_inputs || %{}
          {:ok, target} = authorize_target.(inputs, kyc_info_id, user_id)
          business_info = List.first(assoc_records.(target.entity, target.bi_assoc))

          # Workflow never creates BI — blank-only update when a UDC/form row exists.
          if is_nil(business_info) or is_nil(Map.get(business_info, :id)) do
            {:ok,
             Map.put(
               base_result,
               "warning",
               "No Business Info row yet — create it in UDC Business Details. Extraction is stored on KYC."
             )}
          else
            attrs = %{}
            autofill_notes = %{}

            field_status = %{
              "business_name" => "No",
              "date_of_incorporation" => "No"
            }

            {attrs, field_status} =
              case preferred_name do
                nil ->
                  {attrs, field_status}

                name ->
                  current = Map.get(business_info, :business_name)

                  if blank_field?.(current) do
                    {Map.put(attrs, "business_name", name),
                     Map.put(field_status, "business_name", "Yes")}
                  else
                    {attrs, Map.put(field_status, "business_name", "Skipped existing value")}
                  end
              end

            {attrs, field_status} =
              case registration_date do
                nil ->
                  {attrs, field_status}

                raw_date ->
                  current = Map.get(business_info, :date_of_incorporation)

                  cond do
                    not blank_field?.(current) ->
                      {attrs,
                       Map.put(field_status, "date_of_incorporation", "Skipped existing value")}

                    true ->
                      case parse_gst_date.(raw_date) do
                        {:ok, %Date{} = date} ->
                          {Map.put(attrs, "date_of_incorporation", Date.to_iso8601(date)),
                           Map.put(field_status, "date_of_incorporation", "Yes")}

                        {:error, _} ->
                          {attrs, Map.put(field_status, "date_of_incorporation", "Invalid date")}
                      end
                  end
              end

            existing_udfd =
              case Map.get(business_info, :udfd) do
                udfd when is_map(udfd) -> udfd
                _ -> %{}
              end

            existing_notes =
              case Map.get(existing_udfd, "gst_autofill_notes") do
                notes when is_map(notes) -> notes
                _ -> %{}
              end

            udfd_updates =
              %{"gst_autofill_suggestions" => suggestions}
              |> then(fn udfd ->
                if map_size(autofill_notes) > 0 do
                  Map.put(udfd, "gst_autofill_notes", Map.merge(existing_notes, autofill_notes))
                else
                  udfd
                end
              end)

            business_attrs =
              attrs
              |> Map.put("udfd", Map.merge(existing_udfd, udfd_updates))

            update_outcome =
              with {:ok, _fresh_target} <-
                     authorize_target.(inputs, kyc_info_id, user_id) do
                DashWeb.Automation.ExecutorUtils.update(
                  ctx,
                  target.bi_entity_key,
                  business_info,
                  business_attrs,
                  %{},
                  %{"new_files" => %{}, "delete_files" => []}
                )
              end

            case update_outcome do
              {:ok, _saved} ->
                {:ok,
                 %{
                   "stored" => true,
                   "business_name" => Map.get(field_status, "business_name"),
                   "date_of_incorporation" => Map.get(field_status, "date_of_incorporation")
                 }}

              other ->
                {:ok,
                 Map.merge(base_result, field_status)
                 |> Map.put(
                   "warning",
                   "Business Info suggestion update failed: update returned #{inspect(other)}"
                 )}
            end
          end
        rescue
          exception ->
            {:ok,
             %{
               "stored" => false,
               "business_name" => "No",
               "date_of_incorporation" => "No",
               "warning" => "Business Info suggestion update failed: #{Exception.message(exception)}"
             }}
        end
      end

      # Blank-only GSTIN on first existing gst_returns row (sole prop only).
      # Company/firm skip — no gstr_assoc. Non-fatal.
      apply_gst_returns_gstin = fn ctx, workflow_inputs, validate_result, user_id ->
        try do
          extracted_fields = Map.get(validate_result, "extracted_fields") || %{}
          kyc_info_id = Map.get(validate_result, "kyc_info_id")
          gstin = usable_extracted.(Map.get(extracted_fields, "gstin"))
          inputs = workflow_inputs || %{}

          base_result = %{"stored" => false, "gstin" => "No"}

          cond do
            is_nil(gstin) ->
              {:ok, Map.put(base_result, "gstin", "No usable value")}

            true ->
              {:ok, target} = authorize_target.(inputs, kyc_info_id, user_id)

              if is_nil(target.gstr_assoc) do
                {:ok,
                 Map.put(
                   base_result,
                   "gstin",
                   "Skipped — GST returns autofill not configured for #{target.kind}"
                 )}
              else
                gst_returns = List.first(assoc_records.(target.entity, target.gstr_assoc))

                if is_nil(gst_returns) or is_nil(Map.get(gst_returns, :id)) do
                  {:ok,
                   Map.put(
                     base_result,
                     "warning",
                     "GSTR gstin update skipped: no gst returns record found"
                   )}
                else
                  current = Map.get(gst_returns, :gstin) || Map.get(gst_returns, "gstin")

                  if not blank_field?.(current) do
                    {:ok, Map.put(base_result, "gstin", "Skipped existing value")}
                  else
                    update_outcome =
                      try do
                        with {:ok, _fresh_target} <-
                               authorize_target.(inputs, kyc_info_id, user_id) do
                          DashWeb.Automation.ExecutorUtils.update(
                            ctx,
                            target.gstr_entity_key,
                            gst_returns,
                            %{"gstin" => gstin},
                            %{},
                            %{"new_files" => %{}, "delete_files" => []}
                          )
                        end
                      rescue
                        e -> {:error, Exception.message(e)}
                      catch
                        kind, reason -> {:error, "#{kind}: #{inspect(reason)}"}
                      end

                    case update_outcome do
                      {:ok, _saved} ->
                        {:ok, %{"stored" => true, "gstin" => "Yes"}}

                      other ->
                        {:ok,
                         Map.put(
                           base_result,
                           "warning",
                           "GSTR gstin update failed: update returned #{inspect(other)}"
                         )}
                    end
                  end
                end
              end
          end
        rescue
          exception ->
            {:ok,
             %{
               "stored" => false,
               "gstin" => "No",
               "warning" => "GSTR gstin update failed: #{Exception.message(exception)}"
             }}
        catch
          kind, reason ->
            {:ok,
             %{
               "stored" => false,
               "gstin" => "No",
               "warning" => "GSTR gstin update failed: #{kind}: #{inspect(reason)}"
             }}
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

      invalid_gstin? = fn gstin ->
        gstin in [nil, "", "NA", "N/A"]
      end

      name_warning? = fn name ->
        name in [nil, "", "NA", "N/A"]
      end

      # ── Step builders ──────────────────────────────────────────────────────
      # ── Child steps (single pass, no retries — the parent respawns) ────────
      form_step = [
        "form",
        "Review GST Certificate",
        [[], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
        fn _wi, _sr, message, _ctx ->
          case message do
            nil -> {:waiting, ["form", unquote(gst_form_encoded)], %{}}
            msg ->
              {:ok,
               (msg["form_result"] || %{})
               |> Map.take(["kyc_info_id", "authorized_user_id", "gst_doc_kind", "entity_kind"])}
          end
        end
      ]

      gst_api_step =
        [
          "api",
          "Extract GST Certificate Data",
          [["form"], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
          fn inputs, step_results, _message, ctx ->
            form_result = Map.get(step_results, "form", %{})

            kyc_info_id =
              Map.get(form_result, "kyc_info_id") ||
                Map.get(form_result, "id") ||
                Map.get(inputs, "company_kyc_info_id") ||
                Map.get(inputs, "partnership_firm_kyc_info_id") ||
                Map.get(inputs, "sole_prop_kyc_info_id")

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
                 "render_component" => status_render.("GST Extraction", "Failed")
               }}
            end

            try do
              case authorize_target.(inputs, kyc_info_id, user_id) do
                {:ok, target} ->
                  kyc_info = target.kyc_info

                  unless gst_type?.(kyc_info.document_type) do
                    fail.("invalid_document_type", "user_fixable")
                  else
                    attachments = kyc_info.attachments || %{}

                    case api_module.call_api(attachments) do
                      {:ok, response_body, api_attachments} ->
                        extracted_fields = extract_gst_fields.(response_body)

                        gstin =
                          usable_extracted.(Map.get(extracted_fields, "gstin")) ||
                            norm_string.(Map.get(extracted_fields, "gstin"))

                        if gstin in [nil, "", "NA", "N/A"] or
                             not parse_gst_success?.(response_body, extracted_fields) do
                          case with_retries.(fn ->
                                 persist_provider_artifacts.(
                                   ctx,
                                   inputs,
                                   target.kyc_info_id,
                                   user_id,
                                   api_attachments
                                 )
                               end) do
                            {:ok, _} -> fail.("invalid_gstin", "user_fixable")
                            {:error, "kyc_access_denied"} ->
                              fail.("kyc_access_denied", "authorization_error")
                            {:error, _reason} ->
                              fail.("provider_artifact_storage_failed", "storage_error")
                          end
                        else
                          # Local only — never parked in workflow_state, so carrying
                          # the raw response and API attachments here is safe.
                          validate_like = %{
                            "kyc_info_id" => kyc_info_id,
                            "document_uid" => gstin,
                            "extracted_fields" => extracted_fields,
                            "raw_response" => response_body,
                            "attachments" => api_attachments,
                            "entity_kind" => to_string(target.kind)
                          }

                          case with_retries.(fn ->
                                 persist_gst_extraction.(ctx, inputs, validate_like, user_id)
                               end) do
                            {:ok, _attachment} ->
                              bi_result =
                                case apply_gst_business_suggestions.(
                                       ctx,
                                       inputs,
                                       validate_like,
                                       user_id
                                     ) do
                                  {:ok, map} when is_map(map) -> map
                                  _ -> %{"stored" => false}
                                end

                              gstr_result =
                                case apply_gst_returns_gstin.(ctx, inputs, validate_like, user_id) do
                                  {:ok, map} when is_map(map) -> map
                                  _ -> %{"stored" => false}
                                end

                          bi_stored = Map.get(bi_result, "stored") == true
                          gstr_stored = Map.get(gstr_result, "stored") == true

                          warning_count =
                            [Map.get(bi_result, "warning"), Map.get(gstr_result, "warning")]
                            |> Enum.count(&(&1 not in [nil, ""]))

                          entity_kind = to_string(target.kind)

                          workflow_log.("api", "verified", %{
                            "valid" => true,
                            "persisted" => true,
                            "bi_autofill_stored" => bi_stored,
                            "gstr_autofill_stored" => gstr_stored,
                            "warning_count" => warning_count
                          })

                          {:ok,
                           %{
                             "status" => "ok",
                             "persisted" => true,
                             "workflow_complete" => true,
                             "kyc_info_id" => kyc_info_id,
                             "entity_kind" => entity_kind,
                             "valid" => true,
                             "bi_autofill_stored" => bi_stored,
                             "gstr_autofill_stored" => gstr_stored,
                             "warning_count" => warning_count,
                             "render_component" =>
                               kyc_summary_render.(ctx, "api", kyc_info_id, entity_kind, "verified")
                           }}

                            {:error, "kyc_access_denied"} ->
                              fail.("kyc_access_denied", "authorization_error")

                            {:error, _reason} ->
                              fail.("kyc_update_failed", "provider_error")
                          end
                        end

                      {:error, _reason} ->
                        fail.("provider_call_failed", "provider_error")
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

      validate_step =
        [
          "validate",
          "Review Extracted GST Data",
          [
            ["api"],
            fn inputs, step_results, _ctx ->
              child_mode?.(inputs) and
                (get_in(step_results, ["api", "status"]) == "ok" or
                   get_in(step_results, ["api", "result", "status"]) == "ok")
            end
          ],
          fn _wi, step_results, _message, ctx ->
            raw = Map.get(step_results, "api") || %{}

            api_result =
              cond do
                is_map(raw) and is_map(Map.get(raw, "result")) ->
                  Map.get(raw, "result")

                is_map(raw) ->
                  raw

                true ->
                  %{}
              end

            kyc_info_id = Map.get(api_result, "kyc_info_id")
            entity_kind = Map.get(api_result, "entity_kind")

            try do
              if Map.get(api_result, "valid") == true and Map.get(api_result, "persisted") == true do
                workflow_log.("validate", "passed", %{"valid" => true, "persisted" => true})

                {:ok,
                 %{
                   "valid" => true,
                   "persisted" => true,
                   "kyc_info_id" => kyc_info_id,
                   "entity_kind" => entity_kind,
                   "bi_autofill_stored" => Map.get(api_result, "bi_autofill_stored") == true,
                   "gstr_autofill_stored" => Map.get(api_result, "gstr_autofill_stored") == true,
                   "warning_count" => Map.get(api_result, "warning_count") || 0,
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
                   "entity_kind" => entity_kind,
                   "reason" => "gst_validation_failed",
                   "render_component" => status_render.("GST Validation", "Failed")
                 }}
              end
            rescue
              _exception ->
                workflow_log.("validate", "failed", %{"status" => "errored"})
                notify_parent.(ctx)

                {:failed,
                 %{
                   "valid" => false,
                   "kyc_info_id" => kyc_info_id,
                   "reason" => "gst_validation_error",
                   "render_component" => status_render.("GST Validation", "Errored")
                 }}
            end
          end
        ]

      save_step =
        [
          "save",
          "Save Verified GST Details",
          [
            ["validate"],
            fn inputs, step_results, _ctx ->
              child_mode?.(inputs) and get_in(step_results, ["validate", "valid"]) == true
            end
          ],
          fn _wi, step_results, _message, ctx ->
            try do
              validate_result = Map.get(step_results, "validate", %{})
              kyc_info_id = Map.get(validate_result, "kyc_info_id")
              entity_kind = Map.get(validate_result, "entity_kind")

              if Map.get(validate_result, "persisted") == true do
                workflow_log.("save", "already_verified", %{
                  "status" => "completed",
                  "persisted" => true,
                  "bi_autofill_stored" => Map.get(validate_result, "bi_autofill_stored") == true,
                  "gstr_autofill_stored" => Map.get(validate_result, "gstr_autofill_stored") == true,
                  "warning_count" => Map.get(validate_result, "warning_count") || 0
                })

                notify_parent.(ctx)

                {:completed,
                 %{
                   "status" => "completed",
                   "kyc_info_id" => kyc_info_id,
                   "entity_kind" => entity_kind,
                   "verification_status" => "Yes",
                   "persisted" => true,
                   "bi_autofill_stored" => Map.get(validate_result, "bi_autofill_stored") == true,
                   "gstr_autofill_stored" => Map.get(validate_result, "gstr_autofill_stored") == true,
                   "warning_count" => Map.get(validate_result, "warning_count") || 0,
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
                   "reason" => "gst_save_failed",
                   "render_component" => status_render.("GST Save", "Failed")
                 }}
              end
            rescue
              _exception ->
                workflow_log.("save", "failed", %{"status" => "failed"})
                notify_parent.(ctx)

                {:failed,
                 %{
                   "status" => "failed",
                   "reason" => "gst_save_failed",
                   "render_component" => status_render.("GST Save", "Failed")
                 }}
            catch
              _kind, _reason ->
                workflow_log.("save", "failed", %{"status" => "failed"})
                notify_parent.(ctx)

                {:failed,
                 %{
                   "status" => "failed",
                   "reason" => "gst_save_failed",
                   "render_component" => status_render.("GST Save", "Failed")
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

      # Capped at 5 attempts (0..4) — was the old 5-round cap. Once all five
      # child runs have failed, no new attempt is generated and the parent run
      # ends failed (stalled).
      max_attempt = min(last_failed_attempt + 1, 4)

      child_embed = fn child_run_id, i ->
        [
          "live_component",
          %{
            module: DashWeb.WorkflowsLive.DagExecutorComponent,
            id: "gst-child-#{child_run_id}",
            workflow_run_id: child_run_id,
            orchestrator: Dash.Automation.Workflows.Orchestrator,
            workflow_name: "GST Extraction — attempt #{i + 1}",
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
          "Process GST Certificate — Attempt #{i + 1}",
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
                       "reason" => "Unable to start the extraction run",
                       "failure_code" => "child_start_failed",
                       "render_component" => [
                         "list",
                         [
                           "GST Extraction",
                           [
                             ["Status", "Failed"],
                             ["Reason", "Unable to start the extraction run"],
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
                    # Step finishes; the regenerated DAG adds attempt_{i+1}
                    # (up to the cap), which spawns a fresh child run.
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

      [[form_step, gst_api_step, validate_step, save_step] ++ attempt_steps, %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.Automation.Workflows.Orchestrator
