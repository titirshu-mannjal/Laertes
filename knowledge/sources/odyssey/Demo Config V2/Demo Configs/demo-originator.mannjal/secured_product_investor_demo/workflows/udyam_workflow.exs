# FOS product workflow — upload via Product → Workflows with stub: "secured-udyam-extraction"
# Product ID: 5560461f-6d69-48c3-b8b7-e2ef6df625ab (see FOS/fos.exs)
# Install: mix run "Demo Configs/demo-originator.mannjal/FOS/install_workflows.exs"
#
# Udyam extraction workflow (sole proprietorship) — parent/child variant.
#
# ONE workflow, ONE step list. The DAG always contains both the child steps
# (form → api → validate → save) and the parent attempt_i steps; every step
# checks the "child_of" input in its OWN eligibility function, so only one
# half of the DAG is ever eligible for a given run:
#
#   PARENT (no "child_of" — what tasks/UDC trigger): a chain of attempt_i steps.
#   attempt_i spawns a CHILD run of THIS SAME workflow with inputs +
#   {"child_of" => parent run id, "notify_step_id" => "attempt_i"}, parks on
#   "message" and embeds the child run's full workflow UI in its step UI.
#   Child completed → parent completes; child failed/cancelled → the DAG
#   regenerates with attempt_{i+1}, which spawns a FRESH child run. The child
#   notifies the parent on every terminal condition via a scheduled message
#   (now+2s); a 300s self-poll remains as a dead-man's switch.
#
#   CHILD ("child_of" set — internal only): single pass, no retries:
#     • form     — show the existing KYC/KYB record in EDIT mode. On submit,
#                  require document_type in ["Udyam", "Udhyam"] and at least
#                  one attachment. document_uid is NOT required.
#     • api      — UdyamAPI.call_api(attachments). API only — never writes
#                  to the DB; request/response land as S3 attachments
#                  carried through to save.
#     • validate — UdyamAPI.valid?/1: udyamRegistrationNumber present and
#                  not NA; enterpriseName missing is warning only.
#     • save     — gated on validate passing. to_kyc_info_attrs/2 writes
#                  FLAT parsed fields (udyam_*) into udfd, sets document_uid
#                  from extraction, verification_status = "Yes"; the API
#                  call's attachments are attached to the record. Then the
#                  blank-only Business Info autofill (non-fatal).
#   Any failure notifies the parent and returns {:failed, …} — the child RUN
#   fails; retrying is the parent's job, in a new child run.
#
# API module: Dash.Integrations.Signzy.KYB.Extraction.UdyamAPI —
# call_api/1 (creds, document URLs, HTTP; stores request/response as encrypted
# S3 attachments and returns {:ok, body, attachments}), parse/1 (flat udyam_*
# fields), valid?/1 and to_kyc_info_attrs/2.
#
# render_component audit cards on all automated steps.
# All automated steps emit :logger.info lines tagged [udyam-extraction].
#
# INPUT: create the run with the target record's id, e.g.
#   Orchestrator.create_workflow_run(%{
#     workflow_stub: "muthoot-hf-udyam-extraction",
#     application_id: application_id,
#     stub: "udyam-extr-" <> kyc_info_id,
#     inputs: %{"sole_prop_kyc_info_id" => kyc_info_id}
#   }, orchestrator: Dash.Automation.Workflows.Orchestrator)
#
# NOTE: this is a SCRIPT (.exs). It binds `workflow_config` and `orchestrator` at
# the top level for the workflow uploader to capture.
# Workflow stub for upload: "muthoot-hf-udyam-extraction"

# ── Udyam document form (5-arg form fn, evaluated by DagExecutorComponent) ─────
udyam_form_ast =
  quote do
    fn workflow_inputs, _step_results, _current_user, saved_item, ctx ->
      kyc_info_id = Map.get(workflow_inputs, "sole_prop_kyc_info_id")

      udyam_type? = fn dt -> to_string(dt || "") in ["Udyam", "Udhyam"] end

      blank_name? = fn value ->
        case value do
          nil -> true
          "" -> true
          v when is_binary(v) -> String.trim(v) == ""
          _ -> false
        end
      end

      first_business_info = fn sole_prop ->
        case sole_prop.sole_proprietorship_business_info do
          [first | _] -> first
          [] -> nil
          other when is_map(other) -> other
          _ -> nil
        end
      end

      # form_i advances only when BOTH are ready (either save just parks + reloads).
      bi_ready? = fn sole_prop ->
        bi = first_business_info.(sole_prop)

        not is_nil(bi) and not is_nil(Map.get(bi, :id)) and
          not blank_name?.(Map.get(bi, :business_name) || Map.get(bi, "business_name"))
      end

      kyc_ready? = fn kyc_info ->
        document_type = kyc_info && kyc_info.document_type
        attachments = (kyc_info && (kyc_info.attachments || %{})) || %{}

        udyam_type?.(document_type) and is_map(attachments) and map_size(attachments) > 0
      end

      form_status_text = fn bi_ok?, doc_ok? ->
        cond do
          bi_ok? and doc_ok? ->
            "Ready — Business Name and Udyam document are saved. Extraction will continue."

          bi_ok? and not doc_ok? ->
            "Business Name saved. Still needed: upload/save the Udyam document below, then Save on the document form."

          not bi_ok? and doc_ok? ->
            "Udyam document saved. Still needed: enter Business Name above and Save on the Business Info form."

          true ->
            "Save both before continuing: (1) Business Name on Business Info, (2) Udyam document on the KYC form. Extraction starts only after both are done."
        end
      end

      render_form = fn kyc_info ->
        sole_prop =
          Dash.SoleProprietorships.get_sole_proprietorship!(kyc_info.sole_proprietorship_id)
          |> Dash.Repo.preload(:sole_proprietorship_business_info)

        application =
          case Map.get(ctx, :application) do
            app when is_struct(app) ->
              Dash.Repo.preload(app, product: :application_requirements)

            _ ->
              Dash.Applications.get_application!(sole_prop.application_id)
              |> Dash.Repo.preload(product: :application_requirements)
          end

        business_info = first_business_info.(sole_prop)
        bi_ok? = bi_ready?.(sole_prop)
        doc_ok? = kyc_ready?.(kyc_info)

        bi_layout = [["business_name", "Business Name", "string"]]

        bi_form =
          if is_nil(business_info) or is_nil(Map.get(business_info, :id)) do
            [
              "live_component",
              %{
                module: DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent,
                id: "udyam-bi-new-" <> to_string(sole_prop.id),
                action: :new,
                application_id: application.id,
                product_id: application.product_id,
                sole_proprietorship_id: sole_prop.id,
                sole_proprietorship_name: sole_prop.name,
                user_layout: bi_layout,
                udf: []
              }
            ]
          else
            [
              "live_component",
              %{
                module: DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent,
                id: Map.get(business_info, :id) || Map.get(business_info, "id"),
                action: :edit,
                business_info: business_info,
                application_id: application.id,
                product_id: application.product_id,
                sole_proprietorship_id: sole_prop.id,
                sole_proprietorship_name: sole_prop.name,
                user_layout: bi_layout,
                udf: []
              }
            ]
          end

        upload_layout = [["attachments", "Document", "files"]]

        kyc_form = [
          "live_component",
          %{
            module: DashWeb.SoleProprietorship.KycInfoLive.FormComponent,
            id: kyc_info.id || :new,
            action: :edit,
            kyc_info: kyc_info,
            application_id: application.id,
            product_id: application.product_id,
            sole_proprietorship_id: kyc_info.sole_proprietorship_id,
            sole_proprietorship_name: sole_prop.name,
            user_layout: upload_layout,
            udf: []
          }
        ]

        status_class =
          if bi_ok? and doc_ok?,
            do: "text-xs text-green-700 font-medium pb-2",
            else: "text-xs text-amber-700 font-medium pb-2"

        [
          "multi",
          [
            ["text", form_status_text.(bi_ok?, doc_ok?), [class: status_class]],
            bi_form,
            kyc_form
          ]
        ]
      end

      case saved_item do
        nil ->
          kyc_info = Dash.SoleProprietorships.get_kyc_info!(kyc_info_id)
          {:waiting, render_form.(kyc_info), %{}}

        %{} = _item ->
          # Always reload from DB — either form save only parks until BOTH gates pass.
          kyc_info = Dash.SoleProprietorships.get_kyc_info!(kyc_info_id)

          sole_prop =
            Dash.SoleProprietorships.get_sole_proprietorship!(kyc_info.sole_proprietorship_id)
            |> Dash.Repo.preload(:sole_proprietorship_business_info)

          bi_ok? = bi_ready?.(sole_prop)
          doc_ok? = kyc_ready?.(kyc_info)

          if bi_ok? and doc_ok? do
            {:completed,
             %{
               "kyc_info_id" => kyc_info.id,
               "document_type" => kyc_info.document_type,
               "business_info_id" =>
                 case first_business_info.(sole_prop) do
                   nil -> nil
                   bi -> Map.get(bi, :id) || Map.get(bi, "id")
                 end
             }}
          else
            {:waiting, render_form.(kyc_info), %{}}
          end
      end
    end
  end

udyam_form_encoded = udyam_form_ast |> :erlang.term_to_binary() |> Base.encode64()

# ── The DAG config function (re-resolved on every spawn from workflow_state) ────
dag_executor_config_fn_ast =
  quote do
    fn workflow_inputs, workflow_state, _application ->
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

      udyam_aliases = ["Udyam", "Udhyam"]

      udyam_type? = fn dt -> to_string(dt || "") in udyam_aliases end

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
            "The Udyam extraction service timed out — please try again."

          String.contains?(s, "TransportError") or String.contains?(s, "closed") or
              String.contains?(s, "econnrefused") or String.contains?(s, "Mint.TransportError") ->
            "Could not reach the Udyam extraction service (network error) — please try again."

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

      classify_udyam_failure = fn reason, response ->
        s = to_string(reason)
        response_key = if is_map(response), do: to_string(Map.get(response, "responseKey") || ""), else: ""

        cond do
          String.contains?(s, "timeout") or String.contains?(s, "TransportError") or
              String.contains?(s, "closed") or String.contains?(s, "econnrefused") or
              String.contains?(s, "non-JSON") or String.starts_with?(s, "HTTP 5") or
              String.contains?(s, "credentials") ->
            "provider_error"

          String.contains?(response_key, "error_invalid") or
              String.contains?(response_key, "error_empty") ->
            "user_fixable"

          String.contains?(s, "attachment") or String.contains?(s, "document") or
              String.contains?(s, "file") or String.contains?(s, "extract") ->
            "user_fixable"

          true ->
            "provider_error"
        end
      end

      # ── Signzy Udyam extraction via the integration module ─────────────────
      # call_api/1 handles creds, document URLs, HTTP and the request/response
      # S3 attachments; parse/1 and valid?/1 do the extraction/acceptance.
      api_module = Dash.Integrations.Signzy.KYB.Extraction.UdyamAPI

      # Downstream steps (renders, BI autofill suggestions) use the Signzy
      # camelCase field names — map them from the module's flat parse/1 output.
      extract_udyam_fields = fn response ->
        parsed = api_module.parse(response)

        %{
          "udyamRegistrationNumber" => Map.get(parsed, "udyam_registration_number"),
          "enterpriseName" => Map.get(parsed, "udyam_enterprise_name"),
          "ownerName" => Map.get(parsed, "udyam_owner_name"),
          "panNumber" => Map.get(parsed, "udyam_pan_number"),
          "gstinStatus" => Map.get(parsed, "udyam_gstin_status"),
          "mobileNumber" => Map.get(parsed, "udyam_mobile_number"),
          "emailId" => Map.get(parsed, "udyam_email_id"),
          "enterpriseType" => Map.get(parsed, "udyam_enterprise_type"),
          "majorActivity" => Map.get(parsed, "udyam_major_activity"),
          "officialAddress" => Map.get(parsed, "udyam_official_address"),
          "dateOfIncorporation" => Map.get(parsed, "udyam_date_of_incorporation"),
          "dateOfCommencement" => Map.get(parsed, "udyam_date_of_commencement"),
          "organizationType" => Map.get(parsed, "udyam_organization_type"),
          "bankName" => Map.get(parsed, "udyam_bank_name"),
          "bankAccountNumber" => Map.get(parsed, "udyam_bank_account_number"),
          "ifscCode" => Map.get(parsed, "udyam_ifsc_code")
        }
      end

      parse_udyam_success? = fn response, _extracted_fields ->
        api_module.valid?(response)
      end

      # ── Step audit (UI cards + server logs) ────────────────────────────────
      workflow_log = fn step_id, event, details ->
        try do
          detail_str =
            (details || %{})
            |> Enum.map(fn {k, v} -> "#{k}=#{inspect(v)}" end)
            |> Enum.join(" ")

          :logger.info("[udyam-extraction] #{step_id} #{event} #{detail_str}")
        rescue
          _ -> :ok
        end
      end

      step_audit_render = fn title, rows ->
        ["list", [title, rows]]
      end

      udyam_summary_fields = fn response, extracted_fields ->
        fields = extracted_fields || extract_udyam_fields.(response || %{})

        [
          ["HTTP", "Yes — POST /api/v3/extraction/udyam"],
          ["status", (is_map(response) && Map.get(response, "status")) || "—"],
          ["udyamRegistrationNumber", Map.get(fields, "udyamRegistrationNumber") || "—"],
          ["enterpriseName", Map.get(fields, "enterpriseName") || "—"],
          ["ownerName", Map.get(fields, "ownerName") || "—"],
          ["panNumber", Map.get(fields, "panNumber") || "—"],
          ["majorActivity", Map.get(fields, "majorActivity") || "—"],
          ["officialAddress", Map.get(fields, "officialAddress") || "—"],
          ["dateOfIncorporation", Map.get(fields, "dateOfIncorporation") || "—"],
          ["dateOfCommencement", Map.get(fields, "dateOfCommencement") || "—"],
          ["organizationType", Map.get(fields, "organizationType") || "—"],
          ["bankName", Map.get(fields, "bankName") || "—"],
          ["bankAccountNumber", Map.get(fields, "bankAccountNumber") || "—"],
          ["ifscCode", Map.get(fields, "ifscCode") || "—"]
        ]
      end

      udyam_api_failed_render = fn reason, failure_type ->
        [
          "list",
          [
            "Udyam Extraction Failed",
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

      verified_render = fn document_uid, autofill ->
        autofill = autofill || %{}

        autofill_rows =
          case Map.get(autofill, "warning") do
            w when is_binary(w) and w != "" ->
              [
                ["Business Info suggestions stored", if(Map.get(autofill, "stored") == true, do: "Yes", else: "No")],
                ["business_name filled", Map.get(autofill, "business_name") || "—"],
                ["nature_of_business filled", Map.get(autofill, "nature_of_business") || "—"],
                ["date_of_incorporation filled", Map.get(autofill, "date_of_incorporation") || "—"],
                ["Warning", w]
              ]

            _ ->
              [
                ["Business Info suggestions stored", if(Map.get(autofill, "stored") == true, do: "Yes", else: "No")],
                ["business_name filled", Map.get(autofill, "business_name") || "—"],
                ["nature_of_business filled", Map.get(autofill, "nature_of_business") || "—"],
                ["date_of_incorporation filled", Map.get(autofill, "date_of_incorporation") || "—"]
              ]
          end

        list_component = [
          "list",
          [
            "Udyam Verification",
            [
              ["Udyam record saved", "Yes"],
              ["Status", "Verified / Saved"],
              ["Document Type", "Udyam"],
              ["Document UID", (document_uid && to_string(document_uid)) || "—"],
              ["Response Stored", "Yes"]
            ] ++ autofill_rows
          ]
        ]

        case Map.get(autofill, "business_info_comparison") do
          %{"table" => comparison_table} when is_list(comparison_table) ->
            ["multi", [list_component, comparison_table]]

          _ ->
            list_component
        end
      end

      save_failed_render = fn reason ->
        [
          "list",
          [
            "Save Failed — restarting from the form",
            [
              ["Status", "Save failed after 3 attempts"],
              ["Reason", to_string(reason)]
            ]
          ]
        ]
      end

      # ── Save plumbing ──────────────────────────────────────────────────────
      # Request/response attachments were already uploaded by call_api and
      # travel through the api → validate step results; udfd gets the FLAT
      # parsed fields (udyam_*) from to_kyc_info_attrs/2, never the raw
      # response.
      persist_udyam_extraction = fn ctx, validate_result ->
        kyc_info_id = Map.get(validate_result, "kyc_info_id")
        document_uid = Map.get(validate_result, "document_uid")
        response_body = Map.get(validate_result, "response") || %{}
        attachments = Map.get(validate_result, "attachments") || %{}

        kyc_info = Dash.SoleProprietorships.get_kyc_info!(kyc_info_id)

        verified_attrs = api_module.to_kyc_info_attrs(response_body, kyc_info.udfd)

        # The validated (normalized) registration number wins for document_uid.
        verified_attrs =
          if document_uid in [nil, ""] do
            verified_attrs
          else
            Map.put(verified_attrs, "document_uid", to_string(document_uid))
          end

        case DashWeb.Automation.ExecutorUtils.update(
               ctx,
               "sole_proprietorship_kyc_info",
               kyc_info,
               verified_attrs,
               %{},
               %{"new_files" => attachments, "delete_files" => []}
             ) do
          {:ok, _saved} -> {:ok, attachments}
          other -> {:error, "update returned #{inspect(other)}"}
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

      usable_extracted = fn value ->
        v = norm_string.(value)
        if v in ["", "NA", "N/A"], do: nil, else: v
      end

      parse_udyam_date = fn value ->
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

      # Nature of Business is free text in FOS UDC — write Signzy majorActivity as-is.
      # Returns {:ok, text} or {:skip, :no_usable_value}.
      normalize_udyam_nature_of_business = fn major_activity ->
        trimmed =
          major_activity
          |> to_string()
          |> String.trim()

        key = String.upcase(trimmed)

        if key in ["", "NA", "N/A", "OTHERS", "OTHER"] do
          {:skip, :no_usable_value}
        else
          {:ok, trimmed}
        end
      end

      nature_of_business_status_label = fn
        "Yes" -> "Yes"
        "Skipped existing value" -> "Skipped existing value"
        "No usable value" -> "No usable value"
        _ -> "No"
      end

      build_udyam_business_comparison = fn business_info, suggestions ->
        suggestions = suggestions || %{}

        get_field = fn rec, key ->
          Map.get(rec, key) || Map.get(rec, to_string(key))
        end

        display_value = fn
          nil -> "—"
          "" -> "—"
          %Date{} = d -> Date.to_iso8601(d)
          v -> to_string(v)
        end

        to_stored_iso = fn value ->
          case value do
            %Date{} = d ->
              Date.to_iso8601(d)

            v when is_binary(v) ->
              case parse_udyam_date.(v) do
                {:ok, d} -> Date.to_iso8601(d)
                _ -> String.trim(v)
              end

            _ ->
              ""
          end
        end

        compare_business_name = fn stored, fetched ->
          stored_s = stored |> to_string() |> String.trim()
          fetched_s = fetched |> to_string() |> String.trim()

          stored_blank = stored in [nil, ""] or stored_s == ""
          fetched_blank = fetched in [nil, ""] or fetched_s == ""

          cond do
            stored_blank and fetched_blank -> "Not comparable"
            stored_blank -> "Missing stored value"
            fetched_blank -> "Missing fetched value"
            String.downcase(stored_s) == String.downcase(fetched_s) -> "Match"
            true -> "Mismatch"
          end
        end

        nature_fetched_display = fn raw ->
          case raw do
            nil ->
              "—"

            v ->
              trimmed = String.trim(to_string(v))

              if trimmed == "" do
                "—"
              else
                case normalize_udyam_nature_of_business.(trimmed) do
                  {:ok, label} -> label
                  {:skip, _} -> "—"
                end
              end
          end
        end

        compare_nature = fn stored, raw_fetched ->
          raw =
            case raw_fetched do
              nil -> ""
              v -> String.trim(to_string(v))
            end

          stored_s =
            case stored do
              nil -> ""
              v -> String.trim(to_string(v))
            end

          stored_blank = stored_s == ""
          fetched_blank = raw == "" or raw in ["NA", "N/A"]

          cond do
            stored_blank and fetched_blank ->
              "Not comparable"

            stored_blank ->
              "Missing stored value"

            fetched_blank ->
              "Missing fetched value"

            String.downcase(stored_s) == String.downcase(raw) ->
              "Match"

            true ->
              "Mismatch"
          end
        end

        compare_date = fn stored, raw_fetched ->
          stored_iso = to_stored_iso.(stored)
          stored_blank = stored_iso == ""

          raw =
            case raw_fetched do
              nil -> ""
              v -> String.trim(to_string(v))
            end

          fetched_blank = raw == "" or raw in ["NA", "N/A"]

          cond do
            stored_blank and fetched_blank ->
              "Not comparable"

            stored_blank ->
              "Missing stored value"

            fetched_blank ->
              "Missing fetched value"

            true ->
              case parse_udyam_date.(raw) do
                {:ok, fetched_date} ->
                  fetched_iso = Date.to_iso8601(fetched_date)

                  if stored_iso == fetched_iso do
                    stored_display = display_value.(stored)

                    if stored_display != "—" and raw != "" and to_string(stored_display) != raw do
                      "Match after normalization"
                    else
                      "Match"
                    end
                  else
                    "Mismatch"
                  end

                {:error, _} ->
                  "Not comparable"
              end
          end
        end

        stored_name = get_field.(business_info, :business_name)
        stored_nature = get_field.(business_info, :nature_of_business)
        stored_date = get_field.(business_info, :date_of_incorporation)

        fetched_name = Map.get(suggestions, "enterpriseName")
        fetched_nature = Map.get(suggestions, "majorActivity")
        fetched_date = Map.get(suggestions, "dateOfIncorporation")

        stored_date_display =
          case parse_udyam_date.(stored_date || "") do
            {:ok, d} ->
              stored_disp = display_value.(stored_date)
              iso = Date.to_iso8601(d)

              if stored_disp != "—" and stored_disp != iso,
                do: "#{stored_disp} → #{iso}",
                else: iso

            _ ->
              display_value.(stored_date)
          end

        fetched_date_display =
          case parse_udyam_date.(fetched_date || "") do
            {:ok, d} ->
              fetched_disp = display_value.(fetched_date)
              iso = Date.to_iso8601(d)

              if fetched_disp != "—" and fetched_disp != iso,
                do: "#{fetched_disp} → #{iso}",
                else: iso

            _ ->
              display_value.(fetched_date)
          end

        rows = [
          %{
            "field" => "Business Name",
            "stored" => display_value.(stored_name),
            "fetched" => display_value.(fetched_name),
            "result" => compare_business_name.(stored_name, fetched_name)
          },
          %{
            "field" => "Nature of Business",
            "stored" => display_value.(stored_nature),
            "fetched" => nature_fetched_display.(fetched_nature),
            "result" => compare_nature.(stored_nature, fetched_nature)
          },
          %{
            "field" => "Incorporation Date",
            "stored" => stored_date_display,
            "fetched" => fetched_date_display,
            "result" => compare_date.(stored_date, fetched_date)
          }
        ]

        table_rows = Enum.map(rows, fn row ->
          [row["field"], row["stored"], row["fetched"], row["result"]]
        end)

        %{
          "rows" => rows,
          "table" => [
            "table",
            [
              "Business Info Comparison — Stored vs Udyam",
              [["Field", "Stored Data", "Udyam Response", "Result"] | table_rows]
            ]
          ]
        }
      end

      apply_udyam_business_suggestions = fn ctx, validate_result ->
        try do
          extracted_fields = Map.get(validate_result, "extracted_fields") || %{}
          kyc_info_id = Map.get(validate_result, "kyc_info_id")

          suggestion_keys = [
            "enterpriseName",
            "majorActivity",
            "dateOfIncorporation",
            "dateOfCommencement",
            "officialAddress",
            "organizationType"
          ]

          suggestions =
            Map.new(suggestion_keys, fn key ->
              raw = Map.get(extracted_fields, key)
              {key, if(raw in [nil, ""], do: nil, else: to_string(raw))}
            end)

          base_result = %{
            "stored" => false,
            "business_name" => "No",
            "nature_of_business" => "No",
            "date_of_incorporation" => "No"
          }

          kyc_info = Dash.SoleProprietorships.get_kyc_info!(kyc_info_id)

          sole_prop =
            Dash.SoleProprietorships.get_sole_proprietorship!(kyc_info.sole_proprietorship_id)
            |> Dash.Repo.preload(:sole_proprietorship_business_info)

          business_info =
            case sole_prop.sole_proprietorship_business_info do
              [first | _] -> first
              [] -> nil
              other when is_map(other) -> other
              _ -> nil
            end

          # BI create is via form_i Business Info FormComponent / UDC — workflow only blank-fills.
          if is_nil(business_info) or is_nil(Map.get(business_info, :id)) do
            {:ok,
             Map.put(
               base_result,
               "warning",
               "No Business Info row yet — set Business Name on the Udyam form (or create BI in UDC). Extraction is stored on KYC."
             )}
          else
            attrs = %{}
            autofill_notes = %{}

            field_status = %{
              "business_name" => "No",
              "nature_of_business" => "No",
              "date_of_incorporation" => "No"
            }

            {attrs, field_status} =
              case usable_extracted.(Map.get(suggestions, "enterpriseName")) do
                nil ->
                  {attrs, field_status}

                enterprise_name ->
                  current = Map.get(business_info, :business_name)

                  if blank_field?.(current) do
                    {Map.put(attrs, "business_name", enterprise_name),
                     Map.put(field_status, "business_name", "Yes")}
                  else
                    {attrs, Map.put(field_status, "business_name", "Skipped existing value")}
                  end
              end

            {attrs, field_status, autofill_notes} =
              case Map.get(suggestions, "majorActivity") do
                nil ->
                  {attrs,
                   Map.put(field_status, "nature_of_business", "No usable value"), autofill_notes}

                raw_major_activity ->
                  current = Map.get(business_info, :nature_of_business)

                  if blank_field?.(current) do
                    case normalize_udyam_nature_of_business.(raw_major_activity) do
                      {:ok, nature_text} ->
                        {Map.put(attrs, "nature_of_business", nature_text),
                         Map.put(field_status, "nature_of_business", "Yes"), autofill_notes}

                      {:skip, :no_usable_value} ->
                        {attrs,
                         Map.put(field_status, "nature_of_business", "No usable value"),
                         autofill_notes}

                      {:skip, _} ->
                        {attrs,
                         Map.put(field_status, "nature_of_business", "No usable value"),
                         autofill_notes}
                    end
                  else
                    {attrs,
                     Map.put(field_status, "nature_of_business", "Skipped existing value"),
                     autofill_notes}
                  end
              end

            {attrs, field_status} =
              case usable_extracted.(Map.get(suggestions, "dateOfIncorporation")) do
                nil ->
                  {attrs, field_status}

                raw_date ->
                  current = Map.get(business_info, :date_of_incorporation)

                  cond do
                    not blank_field?.(current) ->
                      {attrs, Map.put(field_status, "date_of_incorporation", "Skipped existing value")}

                    true ->
                      case parse_udyam_date.(raw_date) do
                        {:ok, %Date{} = date} ->
                          {Map.put(attrs, "date_of_incorporation", Date.to_iso8601(date)),
                           Map.put(field_status, "date_of_incorporation", "Yes")}

                        {:error, _} ->
                          {attrs, Map.put(field_status, "date_of_incorporation", "Invalid date")}
                      end
                  end
              end

            existing_udfd = Map.get(business_info, :udfd) || %{}
            existing_notes = Map.get(existing_udfd, "udyam_autofill_notes") || %{}

            udfd_updates =
              %{"udyam_autofill_suggestions" => suggestions}
              |> then(fn udfd ->
                if map_size(autofill_notes) > 0 do
                  Map.put(udfd, "udyam_autofill_notes", Map.merge(existing_notes, autofill_notes))
                else
                  udfd
                end
              end)

            business_attrs =
              attrs
              |> Map.put("udfd", Map.merge(existing_udfd, udfd_updates))

            effective_business_info = %{
              business_name: Map.get(attrs, "business_name") || Map.get(business_info, :business_name),
              nature_of_business:
                Map.get(attrs, "nature_of_business") || Map.get(business_info, :nature_of_business),
              date_of_incorporation:
                Map.get(attrs, "date_of_incorporation") || Map.get(business_info, :date_of_incorporation)
            }

            business_info_comparison =
              build_udyam_business_comparison.(effective_business_info, suggestions)

            case DashWeb.Automation.ExecutorUtils.update(
                   ctx,
                   "sole_proprietorship_business_info",
                   business_info,
                   business_attrs,
                   %{},
                   %{"new_files" => %{}, "delete_files" => []}
                 ) do
              {:ok, _saved} ->
                {:ok,
                 %{
                   "stored" => true,
                   "business_name" => Map.get(field_status, "business_name"),
                   "nature_of_business" =>
                     nature_of_business_status_label.(Map.get(field_status, "nature_of_business")),
                   "date_of_incorporation" => Map.get(field_status, "date_of_incorporation"),
                   "business_info_comparison" => business_info_comparison
                 }}

              other ->
                {:ok,
                 Map.merge(base_result, field_status)
                 |> Map.update!("nature_of_business", &nature_of_business_status_label.(&1))
                 |> Map.put("business_info_comparison", business_info_comparison)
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
               "nature_of_business" => "No",
               "date_of_incorporation" => "No",
               "warning" => "Business Info suggestion update failed: #{Exception.message(exception)}"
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

      invalid_reg? = fn reg ->
        reg in [nil, "", "NA", "N/A"]
      end

      enterprise_name_warning? = fn name ->
        name in [nil, "", "NA", "N/A"]
      end

      # ── Child steps (single pass, no retries — the parent respawns) ────────
      form_step = [
        "form",
        "Review Udyam Certificate",
        [[], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
        fn _wi, _sr, message, _ctx ->
          case message do
            nil -> {:waiting, ["form", unquote(udyam_form_encoded)], %{}}
            msg -> {:ok, msg["form_result"]}
          end
        end
      ]

      udyam_api_step =
        [
          "api",
          "Extract Udyam Certificate Data",
          [["form"], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
          fn inputs, step_results, _message, ctx ->
            form_result = Map.get(step_results, "form", %{})

            kyc_info_id =
              Map.get(form_result, "kyc_info_id") ||
                Map.get(inputs, "sole_prop_kyc_info_id")

            fail = fn reason, failure_type, response ->
              reason = humanize.(to_string(reason))
              failure_type = failure_type || classify_udyam_failure.(reason, response)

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
                 "render_component" =>
                   udyam_api_failed_render.(reason, failure_type)
               }}
            end

            try do
              kyc_info = Dash.SoleProprietorships.get_kyc_info!(kyc_info_id)

              unless udyam_type?.(kyc_info.document_type) do
                fail.(
                  "Document type must be Udyam or Udhyam (got #{inspect(kyc_info.document_type)})",
                  "user_fixable",
                  nil
                )
              else
                attachments = kyc_info.attachments || %{}

                if map_size(attachments) == 0 do
                  fail.("No downloadable attachment found — please upload the Udyam certificate", "user_fixable", nil)
                else
                  case api_module.call_api(attachments) do
                    {:ok, response_body, api_attachments} ->
                      extracted_fields = extract_udyam_fields.(response_body)

                      if parse_udyam_success?.(response_body, extracted_fields) do
                        workflow_log.("api", "ok", %{
                          "udyamRegistrationNumber" =>
                            Map.get(extracted_fields, "udyamRegistrationNumber")
                        })

                        {:ok,
                         %{
                           "status" => "ok",
                           "kyc_info_id" => kyc_info_id,
                           "document_type" => kyc_info.document_type,
                           "response" => response_body,
                           "extracted_fields" => extracted_fields,
                           "attachments" => api_attachments,
                           "render_component" =>
                             step_audit_render.(
                               "Udyam Extraction — OK",
                               udyam_summary_fields.(response_body, extracted_fields)
                             )
                         }}
                      else
                        detail = signzy_detail.(response_body)

                        fail.(
                          "Udyam extraction did not return a valid registration number" <>
                            if(detail, do: " — #{detail}", else: ""),
                          "user_fixable",
                          response_body
                        )
                      end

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

      validate_step =
        [
          "validate",
          "Review Extracted Udyam Data",
          [
            ["api"],
            fn inputs, step_results, _ctx ->
              child_mode?.(inputs) and get_in(step_results, ["api", "status"]) == "ok"
            end
          ],
          fn _wi, step_results, _message, ctx ->
            api_result = Map.get(step_results, "api", %{})
            kyc_info_id = Map.get(api_result, "kyc_info_id")
            document_type = Map.get(api_result, "document_type")
            response = Map.get(api_result, "response") || %{}
            extracted_fields = Map.get(api_result, "extracted_fields") || extract_udyam_fields.(response)

            reg_no = norm_string.(Map.get(extracted_fields, "udyamRegistrationNumber"))
            enterprise_name = norm_string.(Map.get(extracted_fields, "enterpriseName"))

            name_warning = enterprise_name_warning?.(enterprise_name)

            warnings =
              if name_warning,
                do: ["enterpriseName missing or NA"],
                else: []

            try do
              cond do
                invalid_reg?.(reg_no) ->
                  workflow_log.("validate", "failed", %{"reason" => "missing_reg_no"})
                  notify_parent.(ctx)

                  {:failed,
                   %{
                     "valid" => false,
                     "kyc_info_id" => kyc_info_id,
                     "reason" =>
                       "Udyam registration number missing or invalid — re-upload document",
                     "render_component" =>
                       verdict_table.("Re-upload required", [
                         [
                           "Udyam Registration No.",
                           reg_no || "—",
                           "✗ Missing or invalid"
                         ]
                       ])
                   }}

                true ->
                  name_result =
                    if name_warning,
                      do: "⚠ Warning — not required for V1",
                      else: "✓ Present"

                  workflow_log.("validate", "passed", %{
                    "document_uid" => reg_no,
                    "warnings" => warnings
                  })

                  {:ok,
                   %{
                     "valid" => true,
                     "kyc_info_id" => kyc_info_id,
                     "document_type" => document_type,
                     "response" => response,
                     "extracted_fields" => extracted_fields,
                     "attachments" => Map.get(api_result, "attachments") || %{},
                     "document_uid" => reg_no,
                     "warnings" => warnings,
                     "render_component" =>
                       verdict_table.("Passed", [
                         ["Udyam Registration No.", reg_no, "✓ Present"],
                         ["Enterprise Name", enterprise_name || "—", name_result]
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

      save_step =
        [
          "save",
          "Save Verified Udyam Details",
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
              document_uid = Map.get(validate_result, "document_uid")

              case with_retries.(fn -> persist_udyam_extraction.(ctx, validate_result) end) do
                {:ok, attachment} ->
                  autofill_result =
                    try do
                      apply_udyam_business_suggestions.(ctx, validate_result)
                    rescue
                      e ->
                        {:ok,
                         %{
                           "stored" => false,
                           "warning" =>
                             "Business Info suggestion update failed: #{Exception.message(e)}"
                         }}
                    catch
                      kind, reason ->
                        {:ok,
                         %{
                           "stored" => false,
                           "warning" =>
                             "Business Info suggestion update failed: #{kind}: #{inspect(reason)}"
                         }}
                    end

                  autofill =
                    case autofill_result do
                      {:ok, map} when is_map(map) -> map
                      _ ->
                        %{
                          "stored" => false,
                          "warning" => "Business Info suggestion update failed: unexpected result"
                        }
                    end

                  workflow_log.("save", "verified", %{
                    "kyc_info_id" => kyc_info_id,
                    "document_uid" => document_uid,
                    "autofill_stored" => Map.get(autofill, "stored")
                  })

                  render_component =
                    try do
                      verified_render.(document_uid, autofill)
                    rescue
                      e ->
                        [
                          "list",
                          [
                            "Udyam Verification",
                            [
                              ["Udyam record saved", "Yes"],
                              ["Status", "Verified / Saved"],
                              ["Document UID", (document_uid && to_string(document_uid)) || "—"],
                              ["Warning", "Render failed: #{Exception.message(e)}"]
                            ]
                          ]
                        ]
                    end

                  notify_parent.(ctx)

                  {:completed,
                   %{
                     "kyc_info_id" => kyc_info_id,
                     "verification_status" => "Yes",
                     "document_uid" => document_uid,
                     "autofill" => Map.drop(autofill, ["business_info_comparison"]),
                     "render_component" => render_component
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
            id: "udyam-child-#{child_run_id}",
            workflow_run_id: child_run_id,
            orchestrator: Dash.Automation.Workflows.Orchestrator,
            workflow_name: "Udyam Extraction — attempt #{i + 1}",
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
          "Process Udyam Certificate — Attempt #{i + 1}",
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
                           "Udyam Extraction",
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

      [[form_step, udyam_api_step, validate_step, save_step] ++ attempt_steps, %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.Automation.Workflows.Orchestrator
