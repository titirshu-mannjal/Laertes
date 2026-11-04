# FOS product workflow — upload via Product → Workflows with stub: "fos-kyc-verification"
# Product ID: 5560461f-6d69-48c3-b8b7-e2ef6df625ab (see FOS/fos.exs)
# Install: mix run "Demo Configs/demo-originator.mannjal/FOS/install_workflows.exs"
#
# KYC verification workflow (sole proprietorship).
#
# API calls go through the Decentro integration modules:
#   Dash.Integrations.Decentro.KYC.IdExtractionAPI — call_api/2 (multipart POST
#     /kyc/scan_extract/ocr; stores request/response as encrypted S3 attachments
#     and returns {:ok, body, attachments}), parse/2 (flat kyc_* fields),
#     needs_registry_validate?/1 and to_kyc_info_attrs/3.
#   Dash.Integrations.Decentro.KYC.PublicRegistryValidationAPI — call_api/3
#     (POST /kyc/public_registry/validate, dob only for Driving License; same
#     3-tuple contract), parse/1 and valid?/1.
#
# ONE workflow, ONE step list — parent/child variant. The DAG always contains
# both the child steps (form → api → registry_validate → validate → save) and
# the parent attempt_i steps; every step checks the "child_of" input in its OWN
# eligibility function:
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
#     • form    — show the *existing* KYC record's form in EDIT mode. On submit,
#                 validate that `document_type` and at least one attachment file
#                 are present; re-show the same form (self-loop) until valid.
#     • api     — IdExtractionAPI.call_api(document_type, attachments). Raw
#                 request/response data is attached immediately to the owning
#                 KYC record; only the record id crosses step boundaries.
#     • registry_validate — PublicRegistryValidationAPI.call_api/3 (fallback
#                 when the scan is OCR-only). Failure is TERMINAL for the child.
#     • validate — cross-check the response before saving:
#                 · Document number — EXACT (normalized), ALL supported types.
#                 · Name (String.jaro_distance ≥ 0.7) and DOB (EXACT) — PAN ONLY.
#                 Each check → :ok / :edit (stored value wrong-or-missing, fixable) /
#                 :rescan (response-side, only a new scan can fix) / :skip. Routing:
#                   - any :rescan → {:failed, …} — the child run fails; the
#                     parent respawns a fresh child, which re-shows the KYC form;
#                   - else any :edit → park on the SOLE-PROP (Name + DOB) form
#                     WITHIN this child; the step RE-CHECKS on save and re-parks
#                     until the applicant details match the document;
#                   - else → validate "valid" => true, which lets save run.
#     • save    — gated on validation passing. Marks the record verified
#                 (verification_status = "Yes"), writes the extracted number into
#                 document_uid, FLAT parsed fields (kyc_*) into udfd, attaches
#                 the API request/response files, and completes the child run.
#                 Persistence retries with backoff; exhaustion is terminal.
#   Any terminal condition notifies the parent and (on failure) returns
#   {:failed, …} — retrying is the parent's job, in a new child run.
#
# render_component cards and logs contain status codes only. The final action
# reauthorizes, reloads the application-owned KYC row, and masks its document id.
#
# INPUT: create the run with the target record's id, e.g.
#   Orchestrator.create_workflow_run(%{
#     workflow_stub: "fos-kyc-verification",
#     application_id: application_id,
#     stub: "run-...",
#     inputs: %{"sole_prop_kyc_info_id" => kyc_info_id}
#   }, orchestrator: Dash.Automation.Workflows.Orchestrator)
#
# NOTE: this is a SCRIPT (.exs). It binds `workflow_config` and `orchestrator` at
# the top level for the workflow uploader to capture.

# ── The KYC form (5-arg form fn, evaluated by DagExecutorComponent) ────────────
# The action callback is persisted as encoded AST so the render descriptor stays
# JSON-safe. It deliberately performs its own authorization and ownership check;
# no runtime-only Dash web component is required to reveal the masked summary.
kyc_summary_action_ast =
  quote do
    fn data, application, current_user ->
      try do
        with true <- Map.get(data, "entity_kind") == "sole_proprietorship",
             kyc_info_id when is_binary(kyc_info_id) <- Map.get(data, "kyc_info_id"),
             %{id: application_id} <- application,
             %{id: user_id} <- current_user,
             {:ok, _authorization} <-
               Dash.Authorization.Application.authorize(
                 user_id,
                 application_id,
                 [
                   "application",
                   ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]
                 ]
               ),
             kyc_info <- Dash.SoleProprietorships.get_kyc_info!(kyc_info_id),
             sole_prop <-
               Dash.SoleProprietorships.get_sole_proprietorship!(
                 kyc_info.sole_proprietorship_id
               ),
             true <- sole_prop.application_id == application_id do
          document_uid =
            kyc_info
            |> Map.get(:document_uid)
            |> to_string()
            |> String.trim()

          masked_uid =
            case String.length(document_uid) do
              0 -> "not available"
              length when length <= 4 -> String.duplicate("*", length)
              length ->
                String.duplicate("*", length - 4) <>
                  String.slice(document_uid, length - 4, 4)
            end

          document_type =
            case Map.get(kyc_info, :document_type) do
              value when is_binary(value) and value != "" -> value
              _ -> "identity document"
            end

          "KYC verified - #{document_type}: #{masked_uid}"
        else
          _ -> "Unable to show KYC summary"
        end
      rescue
        _ -> "Unable to show KYC summary"
      end
    end
  end

kyc_summary_action_encoded =
  kyc_summary_action_ast |> :erlang.term_to_binary() |> Base.encode64()

kyc_form_ast =
  quote do
    fn workflow_inputs, _step_results, current_user, saved_item, ctx ->
      kyc_info_id = Map.get(workflow_inputs, "sole_prop_kyc_info_id")

      load_authorized = fn id ->
        try do
          with %{id: user_id} <- current_user,
               %{id: application_id} <- ctx.application,
               {:ok, _authorization} <-
                 Dash.Authorization.Application.authorize(
                   user_id,
                   application_id,
                   [
                     "application",
                     ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]
                   ]
                 ),
               kyc_info <- Dash.SoleProprietorships.get_kyc_info!(id),
               sole_prop <-
                 Dash.SoleProprietorships.get_sole_proprietorship!(
                   kyc_info.sole_proprietorship_id
                 ),
               true <- sole_prop.application_id == application_id do
            {:ok, kyc_info}
          else
            _ -> {:error, :unauthorized}
          end
        rescue
          _ -> {:error, :unauthorized}
        end
      end

      denied =
        {:waiting,
         ["list", ["KYC Verification", [["Status", "Access denied"], ["Error Code", "authorization_failed"]]]],
         %{}}

      render_form = fn kyc_info ->
        sole_prop =
          Dash.SoleProprietorships.get_sole_proprietorship!(kyc_info.sole_proprietorship_id)

        application =
          case Map.get(ctx, :application) do
            app when is_struct(app) ->
              Dash.Repo.preload(app, product: :application_requirements)

            _ ->
              Dash.Applications.get_application!(sole_prop.application_id)
              |> Dash.Repo.preload(product: :application_requirements)
          end

        # FOS: attachments + doc number only. Full UDL includes verification_status /
        # self_attested dropdowns that block save when left on "Select".
        # Do not set patch — DagExecutorComponent injects executor_form_save.
        upload_layout = [
          ["attachments", "Document", "files"],
          ["document_uid", "Document Number", "text"]
        ]

        [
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
      end

      case saved_item do
        nil ->
          case load_authorized.(kyc_info_id) do
            {:ok, kyc_info} -> {:waiting, render_form.(kyc_info), %{}}
            _ -> denied
          end

        %{} = item ->
          submitted_ids =
            [
              Map.get(item, :id),
              Map.get(item, "id"),
              Map.get(item, :kyc_info_id),
              Map.get(item, "kyc_info_id")
            ]
            |> Enum.reject(&(&1 in [nil, ""]))

          saved_item_matches_input? =
            kyc_info_id not in [nil, ""] and
              Enum.all?(submitted_ids, &(to_string(&1) == to_string(kyc_info_id)))

          if saved_item_matches_input? do
            case load_authorized.(kyc_info_id) do
              {:ok, db_kyc_info} ->
                document_type = db_kyc_info.document_type
                db_attachments = db_kyc_info.attachments || %{}

                if document_type not in [nil, ""] and is_map(db_attachments) and
                     map_size(db_attachments) > 0 do
                  {:completed,
                   %{
                     "kyc_info_id" => kyc_info_id,
                     "authorized_user_id" => Map.get(current_user, :id)
                   }}
                else
                  {:waiting, render_form.(db_kyc_info), %{}}
                end

              _ ->
                denied
            end
          else
            denied
          end
      end
    end
  end

kyc_form_encoded = kyc_form_ast |> :erlang.term_to_binary() |> Base.encode64()

# ── Sole-prop identity form (remediation when the PAN name or DOB don't match) ──
sole_prop_identity_form_ast =
  quote do
    fn workflow_inputs, _step_results, current_user, saved_item, ctx ->
      kyc_info_id = Map.get(workflow_inputs, "sole_prop_kyc_info_id")

      load_authorized = fn ->
        try do
          with %{id: user_id} <- current_user,
               %{id: application_id} <- ctx.application,
               {:ok, _authorization} <-
                 Dash.Authorization.Application.authorize(
                   user_id,
                   application_id,
                   [
                     "application",
                     ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]
                   ]
                 ),
               kyc_info <- Dash.SoleProprietorships.get_kyc_info!(kyc_info_id),
               sole_prop <-
                 Dash.SoleProprietorships.get_sole_proprietorship!(
                   kyc_info.sole_proprietorship_id
                 ),
               true <- sole_prop.application_id == application_id do
            {:ok, kyc_info, sole_prop}
          else
            _ -> {:error, :unauthorized}
          end
        rescue
          _ -> {:error, :unauthorized}
        end
      end

      case saved_item do
        nil ->
          with {:ok, kyc_info, sole_prop} <- load_authorized.() do

          # Preload the family-info assoc: the FormComponent unconditionally reads it
          # through the changeset (assign_assoc_udf_forms), and Ecto RAISES on a
          # NotLoaded association for a PERSISTED struct in edit mode.
          sole_prop = Dash.Repo.preload(sole_prop, :sole_proprietorship_family_info)

          application =
            case Map.get(ctx, :application) do
              app when is_struct(app) ->
                Dash.Repo.preload(app, product: :application_requirements)

              _ ->
                Dash.Applications.get_application!(sole_prop.application_id)
                |> Dash.Repo.preload(product: :application_requirements)
            end

          identity_layout =
            Enum.filter(Dash.SoleProprietorships.SoleProprietorship.default_layout(), fn
              [field | _] -> field in ["name", "dob"]
              _ -> false
            end)

          {:waiting,
           [
             "live_component",
             %{
               module: DashWeb.SoleProprietorship.SoleProprietorshipLive.FormComponent,
               id: sole_prop.id,
               action: :edit,
               sole_proprietorship: sole_prop,
               application_id: application.id,
               product_id: application.product_id,
               user_layout: identity_layout,
               udf: []
             }
           ], %{}}
          else
            _ ->
              {:waiting,
               ["list", ["KYC Verification", [["Status", "Access denied"], ["Error Code", "authorization_failed"]]]],
               %{}}
          end

        %{} = _item ->
          case load_authorized.() do
            {:ok, _kyc_info, _sole_prop} -> {:completed, %{"sole_prop_name_updated" => true}}
            _ -> {:waiting, ["list", ["KYC Verification", [["Status", "Access denied"], ["Error Code", "authorization_failed"]]]], %{}}
          end
      end
    end
  end

sole_prop_identity_form_encoded =
  sole_prop_identity_form_ast |> :erlang.term_to_binary() |> Base.encode64()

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

      # ── Small shared helpers ───────────────────────────────────────────────
      norm_id = fn v ->
        v |> to_string() |> String.upcase() |> String.replace(~r/[^A-Z0-9]/, "")
      end

      parse_dob_parts = fn d, m, y ->
        case Date.new(String.to_integer(y), String.to_integer(m), String.to_integer(d)) do
          {:ok, date} -> date
          _ -> nil
        end
      end

      parse_dob = fn
        %Date{} = d ->
          d

        v when is_binary(v) ->
          trimmed = String.trim(v)

          cond do
            match = Regex.run(~r/^(\d{1,2})-(\d{1,2})-(\d{4})$/, trimmed) ->
              [_, d, m, y] = match
              parse_dob_parts.(d, m, y)

            match = Regex.run(~r/^(\d{1,2})\/(\d{1,2})\/(\d{4})$/, trimmed) ->
              [_, d, m, y] = match
              parse_dob_parts.(d, m, y)

            true ->
              nil
          end

        _ ->
          nil
      end

      needs_registry_validate? = fn response ->
        Dash.Integrations.Decentro.KYC.IdExtractionAPI.needs_registry_validate?(response)
      end

      classify_registry_response = fn body when is_map(body) ->
        response_key = to_string(Map.get(body, "responseKey") || "")
        kyc_status = Map.get(body, "kycStatus")
        status = Map.get(body, "status")

        cond do
          String.contains?(response_key, "error_invalid") -> "user_fixable"
          String.contains?(response_key, "error_empty") -> "user_fixable"
          response_key in ["error_consent_false", "error_empty_purpose", "error_short_purpose_length"] ->
            "user_fixable"

          kyc_status == "FAILURE" or status == "FAILURE" -> "registry_failed"
          status == "SUCCESS" and kyc_status != "SUCCESS" -> "registry_failed"
          true -> "provider_error"
        end
      end

      classify_registry_error = fn reason ->
        s = to_string(reason)

        cond do
          String.contains?(s, "timeout") or String.contains?(s, "TransportError") or
              String.contains?(s, "closed") or String.contains?(s, "econnrefused") or
              String.contains?(s, "non-JSON") or String.starts_with?(s, "HTTP 5") ->
            "provider_error"

          true ->
            "provider_error"
        end
      end

      # ── Decentro APIs via the integration modules ──────────────────────────
      # call_api handles creds, document URLs, HTTP and the request/response S3
      # attachments; parse/needs_registry_validate?/to_kyc_info_attrs do the
      # response handling.
      id_extraction_api = Dash.Integrations.Decentro.KYC.IdExtractionAPI
      registry_api = Dash.Integrations.Decentro.KYC.PublicRegistryValidationAPI

      attachment_for_client = fn attachments, client_name ->
        Enum.reduce(attachments || %{}, nil, fn {_ref, metadata}, latest ->
          if Map.get(metadata, "client_name") == client_name and
               (is_nil(latest) or
                  Map.get(metadata, "client_last_modified", 0) >=
                    Map.get(latest, "client_last_modified", 0)),
            do: metadata,
            else: latest
        end)
      end

      load_attachment_json = fn kyc_info, client_name ->
        try do
          metadata = attachment_for_client.(kyc_info.attachments || %{}, client_name)

          with %{"s3_path" => s3_path, "iv" => iv} <- metadata,
               {:ok, body} <- JSON.decode(S3Writer.get_script(s3_path, iv)) do
            {:ok, body}
          else
            _ -> {:error, "secured_response_unavailable"}
          end
        rescue
          _ -> {:error, "secured_response_unavailable"}
        end
      end

      authorized_kyc = fn ctx, id, user_id ->
        try do
          with false <- is_nil(user_id),
               %{id: application_id} <- ctx.application,
               {:ok, _authorization} <-
                 Dash.Authorization.Application.authorize(
                   user_id,
                   application_id,
                   [
                     "application",
                     ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]
                   ]
                 ),
               kyc_info <- Dash.SoleProprietorships.get_kyc_info!(id),
               sole_prop <-
                 Dash.SoleProprietorships.get_sole_proprietorship!(
                   kyc_info.sole_proprietorship_id
                 ),
               true <- sole_prop.application_id == application_id do
            {:ok, kyc_info}
          else
            _ -> {:error, "authorization_failed"}
          end
        rescue
          _ -> {:error, "authorization_failed"}
        end
      end

      attach_to_kyc = fn ctx, kyc_info, attachments, user_id ->
        with {:ok, authorized} <- authorized_kyc.(ctx, kyc_info.id, user_id) do
          case DashWeb.Automation.ExecutorUtils.update(
                 ctx,
                 "sole_proprietorship_kyc_info",
                 authorized,
                 %{},
                 %{},
                 %{"new_files" => attachments || %{}, "delete_files" => []}
               ) do
            {:ok, _saved} -> :ok
            _ -> {:error, "attachment_save_failed"}
          end
        end
      end

      # ── Response-field extractors (delegate to IdExtractionAPI.parse/2) ────
      parse_results = fn kyc_result, ocr_result, document_type ->
        id_extraction_api.parse(
          %{"kycResult" => kyc_result || %{}, "ocrResult" => ocr_result || %{}},
          document_type
        )
      end

      extract_number = fn kyc_result, ocr_result, document_type ->
        Map.get(parse_results.(kyc_result, ocr_result, document_type), "kyc_extracted_number")
      end

      extract_pan_name = fn kyc_result, ocr_result, document_type ->
        Map.get(parse_results.(kyc_result, ocr_result, document_type), "kyc_extracted_name")
      end

      extract_pan_dob = fn kyc_result, ocr_result, document_type ->
        Map.get(parse_results.(kyc_result, ocr_result, document_type), "kyc_extracted_dob")
      end

      # ── Validation checks (each → :ok | :edit | :rescan | :skip) ───────────
      check_document_number = fn stored, resp ->
        stored_n = norm_id.(stored)
        resp_n = norm_id.(resp)

        cond do
          stored_n == "" or resp_n == "" -> :skip
          stored_n == resp_n -> :ok
          true -> :rescan
        end
      end

      check_pan_name = fn stored_name, resp_name ->
        cond do
          is_nil(resp_name) or to_string(resp_name) == "" -> :rescan
          is_nil(stored_name) or stored_name == "" -> :edit

          String.jaro_distance(
            String.upcase(stored_name),
            String.upcase(to_string(resp_name))
          ) >= 0.7 ->
            :ok

          true ->
            :edit
        end
      end

      check_pan_dob = fn stored_dob, resp_dob ->
        stored = parse_dob.(stored_dob)
        resp = parse_dob.(resp_dob)

        cond do
          is_nil(resp) -> :rescan
          is_nil(stored) -> :edit
          stored == resp -> :ok
          true -> :edit
        end
      end

      # ── Step audit (UI cards + server logs) ────────────────────────────────
      workflow_log = fn step_id, event, details ->
        # Logger is not in scope when this config is eval'd at runtime — use OTP :logger.
        try do
          safe_details =
            Map.take(details || %{}, [
              "error_code",
              "failure_type",
              "needs_registry",
              "id",
              "name",
              "dob",
              "registry",
              "kyc_info_id"
            ])

          detail_str =
            safe_details
            |> Enum.map(fn {k, v} -> "#{k}=#{inspect(v)}" end)
            |> Enum.join(" ")

          :logger.info("[kyc-verification] #{step_id} #{event} #{detail_str}")
        rescue
          _ -> :ok
        end
      end

      step_audit_render = fn title, rows ->
        ["list", [title, rows]]
      end

      scan_summary_fields = fn needs_registry ->
        [
          ["Status", "Extraction completed"],
          [
            "Registry fallback?",
            if(needs_registry, do: "Required", else: "Not required")
          ]
        ]
      end

      # ── Render-component builders ──────────────────────────────────────────
      mark = fn
        :ok -> "✓ Match"
        :edit -> "✗ Fix applicant details"
        :rescan -> "✗ Re-scan document"
        :skip -> "— (skipped)"
      end

      verdict_table = fn label, rows ->
        [
          "table",
          [
            "Validation — #{label}",
            [["Check", "Result"] | rows]
          ]
        ]
      end

      api_failed_render = fn error_code ->
        [
          "list",
          [
            "ID Extraction Failed",
            [
              ["Status", "Failed"],
              ["Error Code", error_code]
            ]
          ]
        ]
      end

      registry_validate_failed_render = fn error_code, failure_type ->
        [
          "list",
          [
            "Public Registry Validate Failed",
            [
              ["Status", "Failed"],
              ["Failure Type", failure_type],
              ["Error Code", error_code]
            ]
          ]
        ]
      end

      validation_error_render = fn ->
        [
          "list",
          [
            "Validation Error",
            [
              ["Status", "Errored — could not validate"],
              ["Error Code", "validation_failed"]
            ]
          ]
        ]
      end

      verified_render = fn ctx, kyc_info_id ->
        [
          "action_button",
          "View masked KYC summary",
          %{
            "id" => "workflow-kyc-summary-#{ctx.run_id}-save",
            "kyc_info_id" => kyc_info_id,
            "entity_kind" => "sole_proprietorship",
            "status" => "verified"
          },
          unquote(kyc_summary_action_encoded)
        ]
      end

      save_failed_render = fn ->
        [
          "list",
          [
            "Save Failed — restarting from the form",
            [
              ["Status", "Save failed after 3 attempts"],
              ["Error Code", "save_failed"]
            ]
          ]
        ]
      end

      # ── Save plumbing ──────────────────────────────────────────────────────
      # Raw API data is reloaded from encrypted attachments on the authorized
      # KYC record. It never enters workflow state or a persisted step result.
      persist_verification = fn ctx, validate_result, user_id ->
        kyc_info_id = Map.get(validate_result, "kyc_info_id")
        use_registry = Map.get(validate_result, "registry_status") == "ok"

        with {:ok, kyc_info} <- authorized_kyc.(ctx, kyc_info_id, user_id),
             {:ok, response_body} <-
               load_attachment_json.(kyc_info, "kyc_id_extraction_response.json"),
             {:ok, registry_response} <-
               if(use_registry,
                 do:
                   load_attachment_json.(
                     kyc_info,
                     "public_registry_validation_response.json"
                   ),
                 else: {:ok, nil}
               ) do
          document_type = kyc_info.document_type

          effective_response =
            if registry_response do
              response_body
              |> Map.put("kycStatus", Map.get(registry_response, "kycStatus"))
              |> Map.put("kycResult", Map.get(registry_response, "kycResult"))
              |> Map.put("publicRegistryValidateResponse", registry_response)
            else
              response_body
            end

          existing_udfd =
            if registry_response,
              do: Map.merge(kyc_info.udfd || %{}, registry_api.parse(registry_response)),
              else: kyc_info.udfd || %{}

          verified_attrs =
            id_extraction_api.to_kyc_info_attrs(
              effective_response,
              document_type,
              existing_udfd
            )

          case DashWeb.Automation.ExecutorUtils.update(
                 ctx,
                 "sole_proprietorship_kyc_info",
                 kyc_info,
                 verified_attrs,
                 %{},
                 %{"new_files" => %{}, "delete_files" => []}
               ) do
            {:ok, _saved} -> {:ok, kyc_info_id}
            _ -> {:error, "save_failed"}
          end
        else
          {:error, "authorization_failed"} -> {:error, "authorization_failed"}
          _ -> {:error, "secured_response_unavailable"}
        end
      end

      with_retries = fn fun ->
        Enum.reduce_while(0..2, {:error, "save_failed"}, fn attempt, _acc ->
          if attempt > 0, do: Process.sleep(attempt * 1000)

          outcome =
            try do
              fun.()
            rescue
              _ -> {:error, "save_failed"}
            end

          case outcome do
            {:ok, _} = ok -> {:halt, ok}
            {:error, _} = err -> if attempt >= 2, do: {:halt, err}, else: {:cont, err}
          end
        end)
      end

      # ── Step builders (one per round-step kind) ────────────────────────────
      # ── Child steps (single pass, no retries — the parent respawns) ────────
      form_step = [
        "form",
        "Review KYC Document",
        [[], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
        fn inputs, _sr, message, ctx ->
          case message do
            nil ->
              {:waiting, ["form", unquote(kyc_form_encoded)], %{}}

            msg ->
              form_result = Map.get(msg, "form_result", %{})
              input_kyc_info_id = Map.get(inputs, "sole_prop_kyc_info_id")
              returned_kyc_info_id = Map.get(form_result, "kyc_info_id")
              user_id = Map.get(form_result, "authorized_user_id")

              same_reference? =
                input_kyc_info_id not in [nil, ""] and
                  to_string(input_kyc_info_id) == to_string(returned_kyc_info_id)

              case authorized_kyc.(ctx, input_kyc_info_id, user_id) do
                {:ok, _kyc_info} when same_reference? ->
                  {:ok,
                   %{
                     "kyc_info_id" => input_kyc_info_id,
                     "authorized_user_id" => user_id
                   }}

                _ ->
                  notify_parent.(ctx)
                  {:failed, %{"status" => "failed", "error_code" => "authorization_failed"}}
              end
          end
        end
      ]

      api_step =
        [
          "api",
          "Extract Identity Document Data",
          [["form"], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
          fn inputs, step_results, _message, ctx ->
            form_result = Map.get(step_results, "form", %{})

            kyc_info_id =
              Map.get(form_result, "kyc_info_id") ||
                Map.get(inputs, "sole_prop_kyc_info_id")

            user_id = Map.get(form_result, "authorized_user_id")

            fail = fn error_code, attachments ->
              error_code =
                if map_size(attachments || %{}) > 0 do
                  case authorized_kyc.(ctx, kyc_info_id, user_id) do
                    {:ok, owner} ->
                      case attach_to_kyc.(ctx, owner, attachments, user_id) do
                        :ok -> error_code
                        _ -> "scan_attachment_save_failed"
                      end

                    _ ->
                      "authorization_failed"
                  end
                else
                  error_code
                end

              workflow_log.("api", "failed", %{"error_code" => error_code})
              notify_parent.(ctx)

              {:failed,
               %{
                 "status" => "failed",
                 "kyc_info_id" => kyc_info_id,
                 "error_code" => error_code,
                 "render_component" => api_failed_render.(error_code)
               }}
            end

            # call_api can RAISE (missing creds, unsynced file, config) — wrap
            # it so any raise still yields {:error, %{"status" => "failed"}}
            # with our discriminator key; a bare crash would stall the retry gate.
            case authorized_kyc.(ctx, kyc_info_id, user_id) do
              {:ok, kyc_info} ->
                try do

              source_attachments =
                Map.reject(kyc_info.attachments || %{}, fn {_ref, metadata} ->
                  Map.get(metadata, "client_name") in [
                    "kyc_id_extraction_request.json",
                    "kyc_id_extraction_response.json",
                    "public_registry_validation_request.json",
                    "public_registry_validation_response.json"
                  ]
                end)

              case id_extraction_api.call_api(
                     kyc_info.document_type,
                     source_attachments
                   ) do
                {:ok, response_body, api_attachments} ->
                  scan_status = is_map(response_body) && Map.get(response_body, "status")
                  ocr_status = is_map(response_body) && Map.get(response_body, "ocrStatus")
                  scan_attachment =
                    attachment_for_client.(
                      api_attachments,
                      "kyc_id_extraction_response.json"
                    )

                  if scan_status in [nil, "SUCCESS"] and ocr_status == "SUCCESS" and
                       scan_attachment do
                    needs_reg = needs_registry_validate?.(response_body)

                    case attach_to_kyc.(ctx, kyc_info, api_attachments, user_id) do
                      :ok ->
                        workflow_log.("api", "ok", %{"needs_registry" => needs_reg})

                        {:ok,
                         %{
                           "status" => "ok",
                           "needs_registry_validate" => needs_reg,
                           "kyc_info_id" => kyc_info_id,
                           "render_component" =>
                             step_audit_render.(
                               "ID Extraction — OK",
                               scan_summary_fields.(needs_reg)
                             )
                         }}

                      _ ->
                        fail.("scan_attachment_save_failed", %{})
                    end
                  else
                    fail.(
                      if(scan_attachment, do: "scan_unsuccessful", else: "scan_audit_missing"),
                      api_attachments
                    )
                  end

                {:error, _reason} ->
                  fail.("id_extraction_failed", %{})

                _other ->
                  fail.("id_extraction_failed", %{})
                end
                rescue
                  _ -> fail.("id_extraction_failed", %{})
                end

              _ ->
                fail.("authorization_failed", %{})
            end
          end
        ]

      registry_validate_step =
        [
          "registry_validate",
          "Check Public Registry Record",
          [["api"], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
          fn _inputs, step_results, _message, ctx ->
            api = Map.get(step_results, "api", %{})
            kyc_info_id = Map.get(api, "kyc_info_id")
            user_id = get_in(step_results, ["form", "authorized_user_id"])

            case authorized_kyc.(ctx, kyc_info_id, user_id) do
              {:ok, kyc_info} ->
            document_type = kyc_info.document_type

            scan_response =
              case load_attachment_json.(kyc_info, "kyc_id_extraction_response.json") do
                {:ok, body} -> body
                _ -> %{}
              end

            ocr = Map.get(scan_response, "ocrResult") || %{}

            fail = fn error_code, failure_type, attachments ->
              error_code =
                if map_size(attachments || %{}) > 0 do
                  case attach_to_kyc.(ctx, kyc_info, attachments, user_id) do
                    :ok -> error_code
                    _ -> "registry_attachment_save_failed"
                  end
                else
                  error_code
                end

              workflow_log.("registry_validate", "failed", %{
                "error_code" => error_code,
                "failure_type" => failure_type
              })

              notify_parent.(ctx)

              # Terminal: registry failure fails the child RUN — the parent
              # respawns a fresh child for the retry.
              {:failed,
               %{
                 "status" => "failed",
                 "kyc_info_id" => kyc_info_id,
                 "error_code" => error_code,
                 "failure_type" => failure_type,
                 "render_component" =>
                   registry_validate_failed_render.(error_code, failure_type)
               }}
            end

            skip = fn skip_reason, rows ->
              workflow_log.("registry_validate", "skipped", %{"reason" => skip_reason})

              {:ok,
               %{
                 "status" => "skipped",
                 "skip_reason" => skip_reason,
                 "kyc_info_id" => kyc_info_id,
                 "render_component" =>
                   step_audit_render.("Public Registry Validate — Skipped", rows)
               }}
            end

            cond do
              Map.get(api, "status") != "ok" or map_size(scan_response) == 0 ->
                skip.("scan_not_ok", [
                  ["HTTP called", "No"],
                  [
                    "Reason",
                    "ID extraction did not succeed — registry validate is not run"
                  ]
                ])

              not Map.get(api, "needs_registry_validate") ->
                skip.("kyc_already_present", [
                  ["HTTP called", "No"],
                  [
                    "Reason",
                    "Scan already returned a verified KYC result"
                  ]
                ])

              document_type not in ["PAN", "Driving License", "Voter ID"] ->
                fail.("unsupported_document_type", "user_fixable", %{})

              true ->
                id_number = extract_number.(%{}, ocr, document_type)

                cond do
                  id_number in [nil, ""] ->
                    fail.("id_number_missing", "user_fixable", %{})

                  document_type == "Driving License" and is_nil(parse_dob.(Map.get(ocr, "dob"))) ->
                    fail.("driving_license_dob_missing", "user_fixable", %{})

                  true ->
                    dl_dob =
                      if document_type == "Driving License",
                        do: parse_dob.(Map.get(ocr, "dob")),
                        else: nil

                    try do
                      case registry_api.call_api(document_type, id_number, dob: dl_dob) do
                        {:ok, registry_body, registry_attachments} ->
                          if registry_api.valid?(registry_body) do
                            registry_attachment =
                              attachment_for_client.(
                                registry_attachments,
                                "public_registry_validation_response.json"
                              )

                            if registry_attachment do
                              case attach_to_kyc.(ctx, kyc_info, registry_attachments, user_id) do
                                :ok ->
                                  workflow_log.("registry_validate", "ok", %{})

                                  {:ok,
                                   %{
                                     "status" => "ok",
                                     "kyc_info_id" => kyc_info_id,
                                     "render_component" =>
                                       step_audit_render.("Public Registry Validate — OK", [
                                         ["Status", "Registry validation completed"]
                                       ])
                                   }}

                                _ ->
                                  fail.(
                                    "registry_attachment_save_failed",
                                    "provider_error",
                                    %{}
                                  )
                              end
                            else
                              fail.("registry_audit_missing", "provider_error", registry_attachments)
                            end
                          else
                            failure_type = classify_registry_response.(registry_body)
                            fail.("registry_validation_failed", failure_type, registry_attachments)
                          end

                        {:error, reason} when is_map(reason) and not is_struct(reason) ->
                          fail.("registry_validation_failed", classify_registry_response.(reason), %{})

                        {:error, reason} ->
                          fail.(
                            "registry_validation_failed",
                            classify_registry_error.(reason),
                            %{}
                          )
                      end
                    rescue
                      _ ->
                        fail.("registry_validation_failed", "provider_error", %{})
                    end
                end
            end

              _ ->
                workflow_log.("registry_validate", "failed", %{
                  "error_code" => "authorization_failed",
                  "failure_type" => "user_fixable"
                })

                notify_parent.(ctx)

                {:failed,
                 %{
                   "status" => "failed",
                   "kyc_info_id" => kyc_info_id,
                   "error_code" => "authorization_failed",
                   "failure_type" => "user_fixable",
                   "render_component" =>
                     registry_validate_failed_render.("authorization_failed", "user_fixable")
                 }}
            end
          end
        ]

      validate_step =
        [
          "validate",
          "Review Extracted KYC Data",
          [
            ["api", "registry_validate"],
            fn inputs, step_results, _ctx ->
              child_mode?.(inputs) and
                get_in(step_results, ["api", "status"]) == "ok" and
                get_in(step_results, ["registry_validate", "status"]) in ["ok", "skipped"]
            end
          ],
          fn _wi, step_results, _message, ctx ->
            api_result = Map.get(step_results, "api", %{})
            registry_result = Map.get(step_results, "registry_validate", %{})
            kyc_info_id = Map.get(api_result, "kyc_info_id")
            user_id = get_in(step_results, ["form", "authorized_user_id"])
            case authorized_kyc.(ctx, kyc_info_id, user_id) do
              {:ok, kyc_info} ->
            document_type = kyc_info.document_type

            scan_response =
              case load_attachment_json.(kyc_info, "kyc_id_extraction_response.json") do
                {:ok, body} -> body
                _ -> %{}
              end

            effective_response =
              if Map.get(registry_result, "status") == "ok" do
                case load_attachment_json.(kyc_info, "public_registry_validation_response.json") do
                  {:ok, reg_body} ->
                    scan_response
                    |> Map.put("kycStatus", Map.get(reg_body, "kycStatus"))
                    |> Map.put("kycResult", Map.get(reg_body, "kycResult"))
                    |> Map.put("publicRegistryValidateResponse", reg_body)

                  _ ->
                    %{}
                end
              else
                scan_response
              end

            response = effective_response

            kyc_result = (is_map(response) && Map.get(response, "kycResult")) || %{}
            ocr_result = (is_map(response) && Map.get(response, "ocrResult")) || %{}

            resp_num = extract_number.(kyc_result, ocr_result, document_type)

            try do
              if map_size(response) == 0, do: raise("secured response unavailable")

              id_status = check_document_number.(kyc_info.document_uid, resp_num)

              {name_status, dob_status} =
                if document_type == "PAN" do
                  sole_prop =
                    Dash.SoleProprietorships.get_sole_proprietorship!(
                      kyc_info.sole_proprietorship_id
                    )

                  resp_name = extract_pan_name.(kyc_result, ocr_result, document_type)
                  resp_dob = extract_pan_dob.(kyc_result, ocr_result, document_type)

                  {check_pan_name.(sole_prop.name, resp_name),
                   check_pan_dob.(sole_prop.dob, resp_dob)}
                else
                  {:skip, :skip}
                end

              verdict = fn label ->
                verdict_table.(label, [
                  ["Document No.", mark.(id_status)],
                  ["Name (PAN)", mark.(name_status)],
                  ["DOB (PAN)", mark.(dob_status)]
                ])
              end

              statuses = [id_status, name_status, dob_status]

              registry_action =
                case Map.get(registry_result, "status") do
                  "ok" -> "used_registry_kycResult"
                  "skipped" -> Map.get(registry_result, "skip_reason") || "skipped"
                  _ -> "none"
                end

              cond do
                Enum.member?(statuses, :rescan) ->
                  workflow_log.("validate", "rescan_required", %{
                    "id" => id_status,
                    "name" => name_status,
                    "dob" => dob_status,
                    "registry" => registry_action
                  })

                  notify_parent.(ctx)

                  # Terminal: only a new scan can fix this — the parent
                  # respawns a fresh child, which re-shows the KYC form.
                  {:failed,
                   %{
                     "valid" => false,
                     "kyc_info_id" => kyc_info_id,
                     "render_component" => verdict.("Re-scan required")
                   }}

                Enum.member?(statuses, :edit) ->
                  workflow_log.("validate", "fix_applicant_details", %{
                    "id" => id_status,
                    "name" => name_status,
                    "dob" => dob_status,
                    "registry" => registry_action
                  })

                  {:waiting, ["form", unquote(sole_prop_identity_form_encoded)],
                   %{"render_component" => verdict.("Fix applicant details")}}

                true ->
                  workflow_log.("validate", "passed", %{
                    "registry" => registry_action
                  })

                  {:ok,
                   %{
                     "valid" => true,
                     "kyc_info_id" => kyc_info_id,
                     "registry_status" => Map.get(registry_result, "status"),
                     "render_component" => verdict.("Passed")
                   }}
              end
            rescue
              _ ->
                notify_parent.(ctx)

                {:failed,
                 %{
                   "valid" => false,
                   "kyc_info_id" => kyc_info_id,
                   "error_code" => "validation_failed",
                   "render_component" => validation_error_render.()
                 }}
            end

              _ ->
                notify_parent.(ctx)

                {:failed,
                 %{
                   "valid" => false,
                   "kyc_info_id" => kyc_info_id,
                   "error_code" => "authorization_failed",
                   "render_component" =>
                     ["list", ["Validation Error", [["Status", "Access denied"], ["Error Code", "authorization_failed"]]]]
                 }}
            end
          end
        ]

      save_step =
        [
          "save",
          "Save KYC Verification",
          [
            ["validate"],
            fn inputs, step_results, _ctx ->
              child_mode?.(inputs) and get_in(step_results, ["validate", "valid"]) == true
            end
          ],
          fn _wi, step_results, _message, ctx ->
            validate_result = Map.get(step_results, "validate", %{})
            kyc_info_id = Map.get(validate_result, "kyc_info_id")
            user_id = get_in(step_results, ["form", "authorized_user_id"])

            case with_retries.(fn -> persist_verification.(ctx, validate_result, user_id) end) do
              {:ok, _saved_kyc_info_id} ->
                workflow_log.("save", "verified", %{
                  "kyc_info_id" => kyc_info_id
                })

                notify_parent.(ctx)

                {:completed,
                   %{
                     "kyc_info_id" => kyc_info_id,
                     "verification_status" => "Yes",
                     "render_component" => verified_render.(ctx, kyc_info_id)
                   }}

              {:error, error_code} ->
                workflow_log.("save", "failed", %{"error_code" => error_code})
                notify_parent.(ctx)

                {:failed,
                 %{
                     "status" => "failed",
                     "kyc_info_id" => kyc_info_id,
                     "error_code" => error_code,
                     "render_component" => save_failed_render.()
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
            id: "kyc-child-#{child_run_id}",
            workflow_run_id: child_run_id,
            orchestrator: Dash.Automation.Workflows.Orchestrator,
            workflow_name: "KYC Verification — attempt #{i + 1}",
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
          "Verify Identity Document — Attempt #{i + 1}",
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
                       "error_code" => "child_start_failed",
                       "render_component" => [
                         "list",
                         [
                           "KYC Verification",
                           [
                             ["Status", "Failed"],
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

      [[form_step, api_step, registry_validate_step, validate_step, save_step] ++ attempt_steps,
       %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.Automation.Workflows.Orchestrator
