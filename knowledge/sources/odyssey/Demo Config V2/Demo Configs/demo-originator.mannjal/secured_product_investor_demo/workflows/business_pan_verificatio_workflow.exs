# FOS product workflow — upload via Product → Workflows with stub: "secured-business-pan-verification"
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
#     • api      — BusinessPanVerificationAPI.call_api(name, pan). API only —
#                  request/response land as S3 attachments carried to save.
#     • validate — BusinessPanVerificationAPI.valid?/1: verified == true AND
#                  panStatusCode == "E" (VALID). Display values come from
#                  BusinessPanVerificationAPI.parse/1 — no parsing here.
#     • save     — to_kyc_info_attrs/3: verification_status = "Yes", FLAT parsed
#                  fields into udfd (business_pan_*), API attachments attached.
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
# Workflow stub for upload: "secured-business-pan-verification"

# ── PAN KYC form (Company or Partnership Firm) ────────────────────────────────
pan_form_ast =
  quote do
    fn workflow_inputs, _step_results, _current_user, saved_item, ctx ->
      resolve_target = fn inputs ->
        cond do
          id = Map.get(inputs, "company_kyc_info_id") ->
            kyc_info = Dash.Companies.get_kyc_info!(id)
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
            kyc_info = Dash.PartnershipFirms.get_kyc_info!(id)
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

      reload_kyc = fn target, item_id ->
        case target.kind do
          :company -> Dash.Companies.get_kyc_info!(item_id)
          :partnership_firm -> Dash.PartnershipFirms.get_kyc_info!(item_id)
        end
      end

      blank? = fn
        nil -> true
        "" -> true
        v when is_binary(v) -> String.trim(v) == ""
        _ -> false
      end

      render_form = fn target, kyc_info ->
        application =
          case Map.get(ctx, :application) do
            app when is_struct(app) ->
              Dash.Repo.preload(app, product: :application_requirements)

            _ ->
              Dash.Applications.get_application!(target.entity.application_id)
              |> Dash.Repo.preload(product: :application_requirements)
          end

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

        name_preview =
          case target.entity_name do
            n when is_binary(n) and n != "" -> n
            _ -> "(missing — set Name under Applicants first)"
          end

        [
          "multi",
          [
            [
              "text",
              "Signzy will verify using company/firm Name + PAN. Name for this call: #{name_preview}. Fuzzy Match and PAN Status default to true. Edit Name under Applicants if it must match the registered PAN name."
            ],
            ["live_component", assigns]
          ]
        ]
      end

      target = resolve_target.(workflow_inputs)

      case saved_item do
        nil ->
          {:waiting, render_form.(target, target.kyc_info), %{}}

        %{} = item ->
          item_id =
            Map.get(item, :id) || Map.get(item, "id") ||
              Map.get(item, :kyc_info_id) || Map.get(item, "kyc_info_id") ||
              target.kyc_info_id

          db_kyc_info =
            try do
              reload_kyc.(target, item_id)
            rescue
              _ -> nil
            end

          document_type =
            (db_kyc_info && db_kyc_info.document_type) ||
              Map.get(item, :document_type) || Map.get(item, "document_type")

          document_uid =
            (db_kyc_info && db_kyc_info.document_uid) ||
              Map.get(item, :document_uid) || Map.get(item, "document_uid")

          uid_ok? = not blank?.(document_uid)
          name_ok? = not blank?.(target.entity_name)

          if to_string(document_type || "") == "PAN" and uid_ok? and name_ok? do
            {:completed,
             %{
               "kyc_info_id" => (db_kyc_info && db_kyc_info.id) || item_id,
               "document_uid" => String.trim(to_string(document_uid)),
               "request_name" => String.trim(to_string(target.entity_name))
             }}
          else
            {:waiting, render_form.(target, db_kyc_info || target.kyc_info), %{}}
          end
      end
    end
  end

pan_form_encoded = pan_form_ast |> :erlang.term_to_binary() |> Base.encode64()

# ── The DAG config function (re-resolved on every spawn from workflow_state) ────
dag_executor_config_fn_ast =
  quote do
    fn workflow_inputs, workflow_state, _application ->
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

      humanize = fn detail ->
        s = to_string(detail)

        cond do
          String.contains?(s, "timeout") ->
            "The Business PAN verification service timed out — please try again."

          String.contains?(s, "TransportError") or String.contains?(s, "closed") or
            String.contains?(s, "econnrefused") or String.contains?(s, "Mint.TransportError") ->
            "Could not reach the Business PAN verification service (network error) — please try again."

          true ->
            s
        end
      end

      sanitize_api_response = fn
        nil ->
          nil

        term when is_binary(term) or is_number(term) or is_boolean(term) ->
          term

        term when is_list(term) ->
          term

        term when is_map(term) and not is_struct(term) ->
          term

        _ ->
          nil
      end

      signzy_detail = fn body ->
        err = (is_map(body) && Map.get(body, "error")) || %{}

        msg =
          (is_map(err) && Map.get(err, "message")) ||
            (is_map(body) && Map.get(body, "message")) ||
            (is_map(body) && Map.get(body, "errorMessage")) ||
            (is_map(body) && Map.get(body, "responseKey"))

        code =
          (is_map(err) && Map.get(err, "responseCode")) ||
            (is_map(body) && Map.get(body, "responseCode")) ||
            (is_map(body) && Map.get(body, "statusCode"))

        cond do
          msg && code -> "#{msg} (#{code})"
          msg -> to_string(msg)
          true -> nil
        end
      end

      classify_failure = fn reason, _response ->
        s = to_string(reason)

        cond do
          String.contains?(s, "timeout") or String.contains?(s, "TransportError") or
            String.contains?(s, "closed") or String.contains?(s, "econnrefused") or
            String.contains?(s, "non-JSON") or String.starts_with?(s, "HTTP 5") or
            String.contains?(s, "credentials") or String.contains?(s, "API key") ->
            "provider_error"

          String.contains?(s, "PAN") or String.contains?(s, "name") or
              String.contains?(s, "document") ->
            "user_fixable"

          true ->
            "provider_error"
        end
      end

      # Resolve Company vs Partnership Firm target from workflow inputs. Inputs
      # always carry exactly one of the two kyc-info ids (the parent passes its
      # inputs through to the child).
      resolve_target = fn inputs, kyc_info_id_override ->
        company_input = Map.get(inputs, "company_kyc_info_id")
        firm_input = Map.get(inputs, "partnership_firm_kyc_info_id")

        cond do
          is_binary(company_input) and company_input != "" ->
            id = kyc_info_id_override || company_input
            kyc_info = Dash.Companies.get_kyc_info!(id)
            company = Dash.Companies.get_company!(kyc_info.company_id)

            %{
              kind: :company,
              kyc_info: kyc_info,
              kyc_info_id: id,
              entity: company,
              entity_name: company.name || "",
              entity_key: "company_kyc_info"
            }

          is_binary(firm_input) and firm_input != "" ->
            id = kyc_info_id_override || firm_input
            kyc_info = Dash.PartnershipFirms.get_kyc_info!(id)
            firm = Dash.PartnershipFirms.get_partnership_firm!(kyc_info.partnership_firm_id)

            %{
              kind: :partnership_firm,
              kyc_info: kyc_info,
              kyc_info_id: id,
              entity: firm,
              entity_name: firm.name || "",
              entity_key: "partnership_firm_kyc_info"
            }

          true ->
            raise "Business PAN workflow requires company_kyc_info_id or partnership_firm_kyc_info_id"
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
            |> Enum.map(fn {k, v} -> "#{k}=#{inspect(v)}" end)
            |> Enum.join(" ")

          :logger.info("[business-pan-verification] #{step_id} #{event} #{detail_str}")
        rescue
          _ -> :ok
        end
      end

      step_audit_render = fn title, rows ->
        ["list", [title, rows]]
      end

      pan_summary_fields = fn response ->
        parsed = api_module.parse(response || %{})

        [
          ["API", "Business Pan Verification"],
          ["verified", to_string(Map.get(parsed, "business_pan_verified"))],
          ["message", Map.get(parsed, "business_pan_message") || "—"],
          ["upstreamName", Map.get(parsed, "business_pan_upstream_name") || "—"],
          ["panStatus", Map.get(parsed, "business_pan_status") || "—"],
          ["panStatusCode", Map.get(parsed, "business_pan_status_code") || "—"]
        ]
      end

      api_failed_render = fn reason, failure_type ->
        [
          "list",
          [
            "Business PAN Verification Failed",
            [
              ["Status", "Failed"],
              ["Failure Type", failure_type],
              ["Reason", reason]
            ]
          ]
        ]
      end

      verdict_table = fn label, rows ->
        [
          "table",
          [
            "Validation — #{label}",
            [["Check", "Value", "Result"] | rows]
          ]
        ]
      end

      validation_error_render = fn reason ->
        [
          "list",
          [
            "Validation Error",
            [
              ["Status", "Errored — could not validate"],
              ["Reason", reason]
            ]
          ]
        ]
      end

      verified_render = fn document_uid, response ->
        parsed = api_module.parse(response || %{})

        [
          "list",
          [
            "Business PAN Verification",
            [
              ["Status", "Verified"],
              ["PAN Number", (document_uid && to_string(document_uid)) || "—"],
              ["upstreamName", Map.get(parsed, "business_pan_upstream_name") || "—"],
              ["panStatus", Map.get(parsed, "business_pan_status") || "—"],
              ["panStatusCode", Map.get(parsed, "business_pan_status_code") || "—"],
              ["Response Stored", "Yes"]
            ]
          ]
        ]
      end

      save_failed_render = fn reason ->
        [
          "list",
          [
            "Save Failed",
            [
              ["Status", "Save failed after 3 attempts"],
              ["Reason", to_string(reason)]
            ]
          ]
        ]
      end

      # ── Save plumbing ──────────────────────────────────────────────────────
      # The request/response attachments were already uploaded by call_api and
      # travel through the api → validate step results; udfd gets the FLAT
      # parsed fields from to_kyc_info_attrs/3, never the raw response.
      persist_verification = fn ctx, validate_result, inputs ->
        kyc_info_id = Map.get(validate_result, "kyc_info_id")
        document_uid = Map.get(validate_result, "document_uid")
        response_body = Map.get(validate_result, "response") || %{}
        attachments = Map.get(validate_result, "attachments") || %{}

        target = resolve_target.(inputs, kyc_info_id)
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
          {:ok, _saved} -> {:ok, attachments}
          other -> {:error, "update returned #{inspect(other)}"}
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
            msg -> {:ok, msg["form_result"]}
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

          fail = fn reason, failure_type, response ->
            reason = humanize.(to_string(reason))
            failure_type = failure_type || classify_failure.(reason, response)

            workflow_log.("api", "failed", %{
              "reason" => reason,
              "failure_type" => failure_type
            })

            notify_parent.(ctx)

            {:failed,
             %{
               "status" => "failed",
               "kyc_info_id" => kyc_info_id,
               "reason" => reason,
               "failure_type" => failure_type,
               "response" => sanitize_api_response.(response),
               "render_component" => api_failed_render.(reason, failure_type)
             }}
          end

          try do
            target = resolve_target.(inputs, kyc_info_id)
            kyc_info = target.kyc_info

            unless to_string(kyc_info.document_type || "") == "PAN" do
              fail.(
                "Document type must be PAN (got #{inspect(kyc_info.document_type)})",
                "user_fixable",
                nil
              )
            else
              pan_number =
                norm_string.(Map.get(form_result, "document_uid") || kyc_info.document_uid)

              # Name from company/firm Applicants record (already entered on create/edit).
              request_name =
                norm_string.(Map.get(form_result, "request_name") || target.entity_name)

              cond do
                pan_number == "" ->
                  fail.("PAN number is required", "user_fixable", nil)

                request_name == "" ->
                  fail.(
                    "Company/firm Name is required — set it under Applicants",
                    "user_fixable",
                    nil
                  )

                true ->
                  case api_module.call_api(request_name, pan_number) do
                    {:ok, response_body, api_attachments} ->
                      workflow_log.("api", "ok", %{
                        "request_name" => request_name,
                        "valid" => api_module.valid?(response_body)
                      })

                      {:ok,
                       %{
                         "status" => "ok",
                         "kyc_info_id" => target.kyc_info_id,
                         "document_uid" => pan_number,
                         "request_name" => request_name,
                         "response" => response_body,
                         "attachments" => api_attachments,
                         "render_component" =>
                           step_audit_render.(
                             "Business PAN Verification — OK",
                             [
                               ["request name", request_name],
                               ["request PAN", pan_number],
                               ["fuzzy", "true"],
                               ["panStatus", "true"]
                             ] ++ pan_summary_fields.(response_body)
                           )
                       }}

                    {:error, reason} when is_map(reason) ->
                      fail.(signzy_detail.(reason) || inspect(reason), nil, reason)

                    {:error, reason} ->
                      fail.(inspect(reason), nil, nil)
                  end
              end
            end
          rescue
            exception ->
              fail.(Exception.message(exception), "provider_error", nil)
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
          document_uid = Map.get(api_result, "document_uid")
          response = Map.get(api_result, "response") || %{}

          parsed = api_module.parse(response)
          verified? = Map.get(parsed, "business_pan_verified") == true
          status_code = Map.get(parsed, "business_pan_status_code")
          status_ok? = norm_string.(status_code) == "E"

          try do
            cond do
              not api_module.valid?(response) ->
                reason =
                  cond do
                    not verified? ->
                      Map.get(parsed, "business_pan_message") ||
                        "Verification completed with negative result"

                    true ->
                      pan_status = Map.get(parsed, "business_pan_status") || "—"

                      "PAN status not VALID (code #{status_code || "—"} / #{pan_status}); only E/VALID is accepted"
                  end

                workflow_log.("validate", "failed", %{
                  "verified" => verified?,
                  "panStatusCode" => status_code,
                  "reason" => reason
                })

                notify_parent.(ctx)

                {:failed,
                 %{
                   "valid" => false,
                   "kyc_info_id" => kyc_info_id,
                   "reason" => reason,
                   "response" => response,
                   "render_component" =>
                     verdict_table.("Failed", [
                       [
                         "verified",
                         to_string(verified?),
                         if(verified?, do: "✓ true", else: "✗ must be true")
                       ],
                       [
                         "panStatusCode",
                         status_code || "—",
                         if(status_ok?, do: "✓ E (VALID)", else: "✗ must be E (VALID)")
                       ],
                       ["message", Map.get(parsed, "business_pan_message") || "—", "—"],
                       [
                         "upstreamName",
                         Map.get(parsed, "business_pan_upstream_name") || "—",
                         "—"
                       ],
                       ["panStatus", Map.get(parsed, "business_pan_status") || "—", "—"]
                     ])
                 }}

              true ->
                workflow_log.("validate", "passed", %{
                  "document_uid" => document_uid,
                  "panStatusCode" => status_code
                })

                {:ok,
                 %{
                   "valid" => true,
                   "kyc_info_id" => kyc_info_id,
                   "document_uid" => document_uid,
                   "response" => response,
                   "attachments" => Map.get(api_result, "attachments") || %{},
                   "render_component" =>
                     verdict_table.("Passed", [
                       ["verified", "true", "✓ true"],
                       ["panStatusCode", "E", "✓ E (VALID)"],
                       ["message", Map.get(parsed, "business_pan_message") || "—", "—"],
                       [
                         "upstreamName",
                         Map.get(parsed, "business_pan_upstream_name") || "—",
                         "—"
                       ],
                       ["panStatus", Map.get(parsed, "business_pan_status") || "—", "—"]
                     ])
                 }}
            end
          rescue
            exception ->
              notify_parent.(ctx)

              {:failed,
               %{
                 "valid" => false,
                 "kyc_info_id" => kyc_info_id,
                 "render_component" => validation_error_render.(Exception.message(exception))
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
        fn inputs, step_results, _message, ctx ->
          try do
            validate_result = Map.get(step_results, "validate", %{})
            kyc_info_id = Map.get(validate_result, "kyc_info_id")
            document_uid = Map.get(validate_result, "document_uid")
            response = Map.get(validate_result, "response") || %{}

            case with_retries.(fn -> persist_verification.(ctx, validate_result, inputs) end) do
              {:ok, attachment} ->
                workflow_log.("save", "verified", %{
                  "kyc_info_id" => kyc_info_id,
                  "document_uid" => document_uid
                })

                notify_parent.(ctx)

                {:completed,
                 %{
                   "kyc_info_id" => kyc_info_id,
                   "verification_status" => "Yes",
                   "document_uid" => document_uid,
                   "render_component" => verified_render.(document_uid, response)
                 }, %{add: attachment}}

              {:error, reason} ->
                workflow_log.("save", "failed", %{"reason" => reason})
                notify_parent.(ctx)

                {:failed,
                 %{
                   "status" => "failed",
                   "kyc_info_id" => kyc_info_id,
                   "reason" => to_string(reason),
                   "render_component" => save_failed_render.(reason)
                 }}
            end
          rescue
            exception ->
              reason = Exception.message(exception)
              workflow_log.("save", "failed", %{"reason" => reason})
              notify_parent.(ctx)

              {:failed,
               %{
                 "status" => "failed",
                 "reason" => reason,
                 "render_component" => save_failed_render.(reason)
               }}
          catch
            kind, reason ->
              message = "#{kind}: #{inspect(reason)}"
              workflow_log.("save", "failed", %{"reason" => message})
              notify_parent.(ctx)

              {:failed,
               %{
                 "status" => "failed",
                 "reason" => message,
                 "render_component" => save_failed_render.(message)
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

                  other ->
                    {:failed,
                     %{
                       "reason" => "could not start child run: #{inspect(other)}",
                       "render_component" => [
                         "list",
                         [
                           "Business PAN Verification",
                           [
                             ["Status", "Failed"],
                             ["Reason", "could not start child run: #{inspect(other)}"]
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
