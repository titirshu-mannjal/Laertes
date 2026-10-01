# FOS product workflow — upload via Product → Workflows with stub: "udhyam-workflow"
# Product ID: 1c4e6371-29d2-474f-b35e-d1612a6ad027 (see ardent_ubl/fos.exs)
# No install script — upload manually under the FOS product (Product → Workflows).
#
# Phone → Udyam lookup workflow (sole proprietorship) — parent/child variant,
# with a PAN → Udyam fallback.
#
# ONE workflow, ONE step list. The DAG always contains both the child steps
# and the parent attempt_i steps; every step checks the "child_of" input in
# its OWN eligibility function, so only one half of the DAG is ever eligible
# for a given run:
#
#   PARENT (no "child_of" — what tasks/UDC trigger): a chain of attempt_i
#   steps. attempt_i spawns a CHILD run of THIS SAME workflow with inputs +
#   {"child_of" => parent run id, "notify_step_id" => "attempt_i"}, parks on
#   "message" and embeds the child run's full workflow UI in its step UI.
#   Child completed → parent completes; child failed/cancelled → the DAG
#   regenerates with attempt_{i+1}, which spawns a FRESH child run. The child
#   notifies the parent on every terminal condition via a scheduled message
#   (now+2s); a 300s self-poll remains as a dead-man's switch.
#
#   CHILD ("child_of" set — internal only): single pass, no retries:
#     • form       — confirm/collect the proprietor's 10-digit mobile number
#                    (sole_proprietorship.mobile_number).
#     • phone_api  — PhoneToUdyamAPI.call_api. "No Udyam found" outcomes
#                    (404 / empty result) COMPLETE with status "not_found" so
#                    the PAN fallback can run; hard errors fail the child.
#     • pan_lookup — only when phone found nothing. PAN from inputs, else the
#                    sole prop's PAN KycInfo row; if absent, the row is
#                    created and a form parks to collect the PAN.
#     • pan_api    — PanToUdyamAPI.call_api. "No Udyam found" here means BOTH
#                    lookups failed → child fails user_fixable (manual
#                    document-extraction flow is a separate, later feature).
#     • select     — one Udyam → auto-selects; several (phone can return
#                    many) → form parks: the user types the Udyam number to
#                    keep into document_uid.
#     • validate   — usable registration number required; partial data
#                    (details fetch failed upstream) passes with a warning.
#     • save       — UdyamDetailsParser.to_kyc_info_payload/2 writes
#                    document_uid + human-readable udfd fields, attaches the
#                    downloaded Udyam certificate (or serialized details for
#                    partial data) plus the API request/response audit files.
#                    Raw provider responses stay encrypted on the owning KYC
#                    record; parsed candidates are reconstructed only in the
#                    executing step. Step results carry only record ids, safe
#                    status/source, and the selected index. The completed action
#                    reauthorizes, reloads the owned KYC row, and masks its id.
#   Any failure notifies the parent and returns {:failed, …} — the child RUN
#   fails; retrying is the parent's job, in a new child run.
#
# API modules: Dash.Integrations.Signzy.KYB.Udyam.{PhoneToUdyamAPI,
# PanToUdyamAPI} — call_api/2 ({:ok, body, audit_attachments}), parse/1
# (KycInfo-shaped items), valid?/1 — and
# Dash.Integrations.Signzy.KYB.Udyam.UdyamDetailsParser.to_kyc_info_payload/2.
#
# render_component audit cards on all automated steps.
# All automated steps emit :logger.info lines tagged [phone-to-udyam].
#
# INPUT: create the run with the target Udyam KycInfo record's id, e.g.
#   Orchestrator.create_workflow_run(%{
#     workflow_stub: "udhyam-workflow",
#     application_id: application_id,
#     stub: "phone-udyam-" <> kyc_info_id,
#     inputs: %{"sole_prop_kyc_info_id" => kyc_info_id}
#   }, orchestrator: Dash.Automation.Workflows.Orchestrator)
#
# NOTE: this is a SCRIPT (.exs). It binds `workflow_config` and `orchestrator` at
# the top level for the workflow uploader to capture.
# Workflow stub for upload: "udhyam-workflow"

# ── Phone confirmation form (5-arg form fn, evaluated by DagExecutorComponent) ─
# The action callback is persisted as encoded AST so the render descriptor stays
# JSON-safe. It performs exact entity-policy authorization and direct ownership
# validation before returning a locally masked summary.
kyc_summary_action_ast =
  quote do
    fn data, application, current_user ->
      try do
        entity_kind = Map.get(data, "entity_kind")
        kyc_info_id = Map.get(data, "kyc_info_id")

        policy =
          case entity_kind do
            "company" ->
              ["application", ["companies", "read", ["company_kyc_info", "read"]]]

            "partnership_firm" ->
              [
                "application",
                ["partnership_firms", "read", ["partnership_firm_kyc_info", "read"]]
              ]

            kind when kind in ["sole_prop", "sole_proprietorship"] ->
              [
                "application",
                ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]
              ]

            _ ->
              nil
          end

        with true <- is_binary(kyc_info_id),
             true <- is_list(policy),
             %{id: application_id} <- application,
             %{id: user_id} <- current_user,
             {:ok, _authorization} <-
               Dash.Authorization.Application.authorize(user_id, application_id, policy),
             {entity, kyc_info} <-
               (case entity_kind do
                 "company" ->
                   kyc_info = Dash.Companies.get_kyc_info!(kyc_info_id)
                   {Dash.Companies.get_company!(kyc_info.company_id), kyc_info}

                 "partnership_firm" ->
                   kyc_info = Dash.PartnershipFirms.get_kyc_info!(kyc_info_id)

                   {Dash.PartnershipFirms.get_partnership_firm!(
                      kyc_info.partnership_firm_id
                    ), kyc_info}

                 _ ->
                   kyc_info = Dash.SoleProprietorships.get_kyc_info!(kyc_info_id)

                   {Dash.SoleProprietorships.get_sole_proprietorship!(
                      kyc_info.sole_proprietorship_id
                    ), kyc_info}
               end),
             true <- entity.application_id == application_id do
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

          "Udyam KYC verified - registration: #{masked_uid}"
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

phone_form_ast =
  quote do
    fn workflow_inputs, _step_results, current_user, saved_item, ctx ->
      entity_kind = Map.get(workflow_inputs, "entity_kind", "sole_prop")
      entity_id = Map.get(workflow_inputs, "entity_id")

      read_policy =
        case entity_kind do
          "company" -> ["application", ["companies", "read", ["company_kyc_info", "read"]]]
          "partnership_firm" -> ["application", ["partnership_firms", "read", ["partnership_firm_kyc_info", "read"]]]
          _ -> ["application", ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]]
        end

      authorize_application = fn ->
        with %{id: user_id} <- current_user,
             %{id: application_id} <- ctx.application,
             {:ok, _authorization} <-
               Dash.Authorization.Application.authorize(user_id, application_id, read_policy) do
          {:ok, application_id, user_id}
        else
          _ -> {:error, :unauthorized}
        end
      end

      kyc_info_id =
        Map.get(workflow_inputs, "sole_prop_kyc_info_id") ||
          if entity_kind == "sole_prop" and entity_id not in [nil, ""] do
            try do
              with {:ok, application_id, _user_id} <- authorize_application.(),
                   sp <- Dash.SoleProprietorships.get_sole_proprietorship!(entity_id),
                   true <- sp.application_id == application_id do
                sp = Dash.Repo.preload(sp, :sole_proprietorship_kyc_info)

                case Enum.find(sp.sole_proprietorship_kyc_info || [], fn k ->
                       to_string(k.document_type || "") in ["Udyam", "Udhyam"]
                     end) do
                  %{id: id} ->
                    to_string(id)

                  nil ->
                    k =
                      Dash.SoleProprietorships.create_kyc_info(%{
                        "sole_proprietorship_id" => sp.id,
                        "document_type" => "Udyam",
                        "attachments" => %{}
                      })

                    to_string(k.id)
                end
              else
                _ -> nil
              end
            rescue
              _ -> nil
            end
          end

      normalize_phone = fn value ->
        value |> to_string() |> String.replace(~r/\D/, "")
      end

      valid_phone? = fn value -> Regex.match?(~r/^\d{10}$/, normalize_phone.(value)) end

      render_form = fn entity, status_text, status_class ->
        application =
          case Map.get(ctx, :application) do
            app when is_struct(app) -> app
            _ -> Dash.Applications.get_application!(entity.application_id)
          end

        [
          "multi",
          [
            ["text", status_text, [class: status_class]],
            [
              "live_component",
              %{
                module: case entity_kind do
                  "company" -> DashWeb.Company.CompanyLive.FormComponent
                  "partnership_firm" -> DashWeb.PartnershipFirm.PartnershipFirmLive.FormComponent
                  _ -> DashWeb.SoleProprietorship.SoleProprietorshipLive.FormComponent
                end,
                id: entity.id,
                action: :edit,
                sole_proprietorship: if(entity_kind == "sole_prop", do: entity, else: nil),
                company: if(entity_kind == "company", do: entity, else: nil),
                partnership_firm: if(entity_kind == "partnership_firm", do: entity, else: nil),
                sole_proprietorship_id: if(entity_kind == "sole_prop", do: entity.id, else: nil),
                company_id: if(entity_kind == "company", do: entity.id, else: nil),
                partnership_firm_id: if(entity_kind == "partnership_firm", do: entity.id, else: nil),
                application_id: application.id,
                product_id: application.product_id,
                user_layout: [["mobile_number", "Registered Mobile Number", "string"]],
                udf: []
              }
            ]
          ]
        ]
      end

      load_entity = fn ->
        with {:ok, application_id, user_id} <- authorize_application.() do
          {entity, kyc_info} = case entity_kind do
            "company" ->
              k = Dash.Companies.get_kyc_info!(kyc_info_id)
              {Dash.Companies.get_company!(k.company_id), k}
            "partnership_firm" ->
              k = Dash.PartnershipFirms.get_kyc_info!(kyc_info_id)
              {Dash.PartnershipFirms.get_partnership_firm!(k.partnership_firm_id), k}
            _ ->
              k = Dash.SoleProprietorships.get_kyc_info!(kyc_info_id)
              {Dash.SoleProprietorships.get_sole_proprietorship!(k.sole_proprietorship_id), k}
          end

          if entity.application_id != application_id, do: raise("authorization_failed")

        # SoleProprietorshipLive.FormComponent walks these assocs while
        # rendering (assign_assoc_udf_forms → Ecto.Changeset.get_field), which
        # raises on a NotLoaded assoc and kills the whole LiveView — preload
        # exactly what the digilocker workflow preloads for the same component.
        entity = if entity_kind == "sole_prop",
          do: Dash.Repo.preload(entity, [:sole_proprietorship_family_info, :current_address, :permanent_address]),
          else: entity
          {:ok, entity, kyc_info, user_id}
        else
          _ -> {:error, :unauthorized}
        end
      end

      case saved_item do
        nil ->
          # Always park on first render — DagExecutorComponent.load/1 evaluates
          # form fns with saved_item = nil purely for rendering and only shows
          # {:waiting, _}; a {:completed, _} here would neither render nor
          # advance the step. Saving the (prefilled) form advances it.
          case load_entity.() do
            {:ok, sole_prop, _kyc_info, _user_id} ->

          if valid_phone?.(sole_prop.mobile_number) do
            {:waiting,
             render_form.(
               sole_prop,
               "Confirm the proprietor's mobile number registered with Udyam, then Save.",
               "text-xs text-gray-700 font-medium pb-2"
             ), %{}}
          else
            {:waiting,
             render_form.(
               sole_prop,
               "Enter the proprietor's mobile number registered with Udyam, then Save.",
               "text-xs text-amber-700 font-medium pb-2"
             ), %{}}
          end

            _ ->
              {:waiting, ["list", ["Udyam Lookup", [["Status", "Access denied"], ["Error Code", "authorization_failed"]]]], %{}}
          end

        # NEVER pattern-match saved_item as a map — outbound saves notify with
        # a bare {} (NetworkForm save/4: notify_saved(socket, {})); this branch
        # re-reads DB truth and never dereferences saved_item.
        _item ->
          case load_entity.() do
            {:ok, sole_prop, kyc_info, user_id} ->

          if valid_phone?.(sole_prop.mobile_number) do
            {:completed,
             %{
               "kyc_info_id" => kyc_info.id,
               "authorized_user_id" => user_id
             }}
          else
            {:waiting,
             render_form.(
               sole_prop,
               "Mobile number must be a 10-digit number — correct it and Save.",
               "text-xs text-amber-700 font-medium pb-2"
             ), %{}}
          end

            _ ->
              {:waiting, ["list", ["Udyam Lookup", [["Status", "Access denied"], ["Error Code", "authorization_failed"]]]], %{}}
          end
      end
    end
  end

phone_form_encoded = phone_form_ast |> :erlang.term_to_binary() |> Base.encode64()

# ── PAN entry form (parks only when no PAN is on file) ─────────────────────────
pan_form_ast =
  quote do
    fn workflow_inputs, _step_results, current_user, saved_item, ctx ->
      udyam_kyc_info_id = Map.get(workflow_inputs, "sole_prop_kyc_info_id")
      pan_regex = ~r/^[A-Z]{5}[0-9]{4}[A-Z]$/

      normalize_pan = fn value ->
        value |> to_string() |> String.replace(~r/\s/, "") |> String.upcase()
      end

      find_pan_kyc_info = fn ->
        %{id: user_id} = current_user
        %{id: application_id} = ctx.application

        {:ok, _authorization} =
          Dash.Authorization.Application.authorize(
            user_id,
            application_id,
            [
              "application",
              ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]
            ]
          )

        udyam_kyc_info = Dash.SoleProprietorships.get_kyc_info!(udyam_kyc_info_id)

        sole_prop =
          Dash.SoleProprietorships.get_sole_proprietorship!(udyam_kyc_info.sole_proprietorship_id)
          |> Dash.Repo.preload(:sole_proprietorship_kyc_info)

        true = sole_prop.application_id == application_id

        {sole_prop,
         Enum.find(sole_prop.sole_proprietorship_kyc_info, fn ki ->
           to_string(ki.document_type || "") in ["PAN", "Pan"]
         end)}
      end

      render_form = fn sole_prop, pan_kyc_info, status_text, status_class ->
        application =
          case Map.get(ctx, :application) do
            app when is_struct(app) -> app
            _ -> Dash.Applications.get_application!(sole_prop.application_id)
          end

        [
          "multi",
          [
            ["text", status_text, [class: status_class]],
            [
              "live_component",
              %{
                module: DashWeb.SoleProprietorship.KycInfoLive.FormComponent,
                id: pan_kyc_info.id,
                action: :edit,
                kyc_info: pan_kyc_info,
                application_id: application.id,
                product_id: application.product_id,
                sole_proprietorship_id: sole_prop.id,
                sole_proprietorship_name: sole_prop.name,
                user_layout: [["document_uid", "PAN", "string"]],
                udf: []
              }
            ]
          ]
        ]
      end

      {sole_prop, pan_kyc_info} = find_pan_kyc_info.()

      pan = normalize_pan.(pan_kyc_info && pan_kyc_info.document_uid)

      cond do
        Regex.match?(pan_regex, pan) and not is_nil(saved_item) ->
          {:completed, %{"pan_kyc_info_id" => pan_kyc_info.id}}

        Regex.match?(pan_regex, pan) ->
          # First render (saved_item = nil) never completes — the executor
          # only renders {:waiting, _} and only advances on a real save; a
          # {:completed, _} here would park the step invisibly forever.
          {:waiting,
           render_form.(
             sole_prop,
             pan_kyc_info,
             "No Udyam was found for the phone number. Confirm the proprietor's PAN to retry the lookup, then Save.",
             "text-xs text-gray-700 font-medium pb-2"
           ), %{}}

        is_nil(pan_kyc_info) ->
          # The pan_lookup step creates the row before parking; reaching here
          # without one means that create failed — surface it instead of
          # rendering a broken form.
          {:waiting,
           [
             "multi",
             [
               [
                 "text",
                 "No PAN record found for this applicant — add the PAN KYC record, then reopen this task.",
                 [class: "text-xs text-amber-700 font-medium pb-2"]
               ]
             ]
           ], %{}}

        true ->
          status_text =
            case saved_item do
              nil ->
                "No Udyam was found for the phone number. Enter the proprietor's PAN to retry the lookup, then Save."

              _ ->
                "PAN must match the format AAAAA9999A — correct it and Save."
            end

          {:waiting,
           render_form.(sole_prop, pan_kyc_info, status_text, "text-xs text-amber-700 font-medium pb-2"),
           %{}}
      end
    end
  end

pan_form_encoded = pan_form_ast |> :erlang.term_to_binary() |> Base.encode64()

# ── Udyam selection form (parks only when several Udyams were found) ───────────
select_form_ast =
  quote do
    fn workflow_inputs, step_results, current_user, saved_item, ctx ->
      kyc_info_id = Map.get(workflow_inputs, "sole_prop_kyc_info_id")
      entity_kind = Map.get(workflow_inputs, "entity_kind", "sole_prop")

      normalize_reg = fn value ->
        value |> to_string() |> String.replace(~r/\s/, "") |> String.upcase()
      end

      {source, parser_module} =
        if Map.get(Map.get(step_results, "phone_api", %{}), "status") == "ok" do
          {"phone", Dash.Integrations.Signzy.KYB.Udyam.PhoneToUdyamAPI}
        else
          {"pan", Dash.Integrations.Signzy.KYB.Udyam.PanToUdyamAPI}
        end

      read_policy =
        case entity_kind do
          "company" -> ["application", ["companies", "read", ["company_kyc_info", "read"]]]
          "partnership_firm" -> ["application", ["partnership_firms", "read", ["partnership_firm_kyc_info", "read"]]]
          _ -> ["application", ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]]
        end

      %{id: user_id} = current_user
      %{id: application_id} = ctx.application
      {:ok, _authorization} =
        Dash.Authorization.Application.authorize(user_id, application_id, read_policy)

      kyc_info =
        case entity_kind do
          "company" -> Dash.Companies.get_kyc_info!(kyc_info_id)
          "partnership_firm" -> Dash.PartnershipFirms.get_kyc_info!(kyc_info_id)
          _ -> Dash.SoleProprietorships.get_kyc_info!(kyc_info_id)
        end

      owner_application_id =
        case entity_kind do
          "company" -> Dash.Companies.get_company!(kyc_info.company_id).application_id
          "partnership_firm" ->
            Dash.PartnershipFirms.get_partnership_firm!(kyc_info.partnership_firm_id).application_id
          _ ->
            Dash.SoleProprietorships.get_sole_proprietorship!(kyc_info.sole_proprietorship_id).application_id
        end

      true = owner_application_id == application_id

      client_name =
        if source == "phone",
          do: "phone_to_udyam_response.json",
          else: "pan_to_udyam_response.json"

      items =
        try do
          metadata =
            Enum.reduce(kyc_info.attachments || %{}, nil, fn {_ref, attachment}, latest ->
              if Map.get(attachment, "client_name") == client_name and
                   (is_nil(latest) or
                      Map.get(attachment, "client_last_modified", 0) >=
                        Map.get(latest, "client_last_modified", 0)),
                do: attachment,
                else: latest
            end)

          with %{"s3_path" => s3_path, "iv" => iv} <- metadata,
               {:ok, body} <- JSON.decode(S3Writer.get_script(s3_path, iv)) do
            parser_module.parse(body)
          else
            _ -> []
          end
        rescue
          _ -> []
        end

      render_form = fn kyc_info, status_text, status_class ->
        {entity, entity_id} = case entity_kind do
          "company" -> {Dash.Companies.get_company!(kyc_info.company_id), kyc_info.company_id}
          "partnership_firm" -> {Dash.PartnershipFirms.get_partnership_firm!(kyc_info.partnership_firm_id), kyc_info.partnership_firm_id}
          _ -> {Dash.SoleProprietorships.get_sole_proprietorship!(kyc_info.sole_proprietorship_id), kyc_info.sole_proprietorship_id}
        end

        application =
          case Map.get(ctx, :application) do
            app when is_struct(app) -> app
            _ -> Dash.Applications.get_application!(entity.application_id)
          end

        [
          "multi",
          [
            ["text", status_text, [class: status_class]],
            [
              "live_component",
              %{
                module: case entity_kind do
                  "company" -> DashWeb.Company.KycInfoLive.FormComponent
                  "partnership_firm" -> DashWeb.PartnershipFirm.KycInfoLive.FormComponent
                  _ -> DashWeb.SoleProprietorship.KycInfoLive.FormComponent
                end,
                id: kyc_info.id,
                action: :edit,
                kyc_info: kyc_info,
                application_id: application.id,
                product_id: application.product_id,
                sole_proprietorship_id: if(entity_kind == "sole_prop", do: entity_id),
                sole_proprietorship_name: if(entity_kind == "sole_prop", do: entity.name),
                company_id: if(entity_kind == "company", do: entity_id),
                partnership_firm_id: if(entity_kind == "partnership_firm", do: entity_id),
                user_layout: [["document_uid", "Udyam Number", "string"]],
                udf: []
              }
            ]
          ]
        ]
      end

      entered = normalize_reg.(kyc_info.document_uid)

      selected_index =
        Enum.find_index(items, fn item ->
          entered != "" and normalize_reg.(Map.get(item, "document_uid")) == entered
        end)

      cond do
        not is_nil(selected_index) and not is_nil(saved_item) ->
          {:completed, %{"selected_index" => selected_index}}

        not is_nil(selected_index) ->
          # First render (saved_item = nil) never completes — the executor
          # only renders {:waiting, _} and only advances on a real save.
          {:waiting,
           render_form.(
             kyc_info,
             "The stored Udyam number matches one of the found registrations — Save to confirm it.",
             "text-xs text-gray-700 font-medium pb-2"
           ), %{}}

        is_nil(saved_item) ->
          {:waiting,
           render_form.(
             kyc_info,
             "Multiple Udyam registrations were found. Enter the Udyam number to keep as this record's Document UID, then Save.",
             "text-xs text-amber-700 font-medium pb-2"
           ), %{}}

        true ->
          {:waiting,
           render_form.(
             kyc_info,
             "The entered Udyam number does not match any of the found registrations — pick one from the list below.",
             "text-xs text-amber-700 font-medium pb-2"
           ), %{}}
      end
    end
  end

select_form_encoded = select_form_ast |> :erlang.term_to_binary() |> Base.encode64()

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

      error_status_code = fn reason ->
        if is_map(reason) do
          Map.get(reason, "status_code") || Map.get(reason, :status_code)
        end
      end

      classify_udyam_failure = fn reason, response ->
        s = to_string(reason)
        code = error_status_code.(response)

        cond do
          code in [409, 500] or String.contains?(s, "timeout") or
              String.contains?(s, "TransportError") or String.contains?(s, "closed") or
              String.contains?(s, "econnrefused") or String.contains?(s, "non-JSON") or
              String.contains?(s, "credentials") ->
            "provider_error"

          code in [400, 404] ->
            "user_fixable"

          String.contains?(s, "phone") or String.contains?(s, "pan") or
              String.contains?(s, "Udyam") ->
            "user_fixable"

          true ->
            "provider_error"
        end
      end

      phone_api_module = Dash.Integrations.Signzy.KYB.Udyam.PhoneToUdyamAPI
      pan_api_module = Dash.Integrations.Signzy.KYB.Udyam.PanToUdyamAPI
      parser_module = Dash.Integrations.Signzy.KYB.Udyam.UdyamDetailsParser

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

      kyc_assoc = fn entity_kind ->
        case entity_kind do
          "company" -> "company_kyc_info"
          "partnership_firm" -> "partnership_firm_kyc_info"
          _ -> "sole_proprietorship_kyc_info"
        end
      end

      read_policy = fn entity_kind ->
        case entity_kind do
          "company" -> ["application", ["companies", "read", ["company_kyc_info", "read"]]]
          "partnership_firm" ->
            ["application", ["partnership_firms", "read", ["partnership_firm_kyc_info", "read"]]]
          _ ->
            ["application", ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]]
        end
      end

      authorized_entity_and_kyc = fn ctx, entity_kind, id, user_id ->
        try do
          with false <- is_nil(user_id),
               %{id: application_id} <- ctx.application,
               {:ok, _authorization} <-
                 Dash.Authorization.Application.authorize(
                   user_id,
                   application_id,
                   read_policy.(entity_kind)
                 ) do
            {entity, kyc_info} =
              case entity_kind do
                "company" ->
                  kyc_info = Dash.Companies.get_kyc_info!(id)
                  {Dash.Companies.get_company!(kyc_info.company_id), kyc_info}

                "partnership_firm" ->
                  kyc_info = Dash.PartnershipFirms.get_kyc_info!(id)
                  {Dash.PartnershipFirms.get_partnership_firm!(kyc_info.partnership_firm_id), kyc_info}

                _ ->
                  kyc_info = Dash.SoleProprietorships.get_kyc_info!(id)
                  {Dash.SoleProprietorships.get_sole_proprietorship!(kyc_info.sole_proprietorship_id), kyc_info}
              end

            if entity.application_id == application_id,
              do: {:ok, entity, kyc_info},
              else: {:error, "authorization_failed"}
          else
            _ -> {:error, "authorization_failed"}
          end
        rescue
          _ -> {:error, "authorization_failed"}
        end
      end

      attach_to_kyc = fn ctx, entity_kind, kyc_info, attachments, user_id ->
        with {:ok, _entity, authorized} <-
               authorized_entity_and_kyc.(ctx, entity_kind, kyc_info.id, user_id) do
          case DashWeb.Automation.ExecutorUtils.update(
                 ctx,
                 kyc_assoc.(entity_kind),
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

      form_authorization = fn inputs, step_results ->
        form_result = Map.get(step_results, "form", %{})
        input_kyc_info_id = Map.get(inputs, "sole_prop_kyc_info_id")
        returned_kyc_info_id = Map.get(form_result, "kyc_info_id")
        user_id = Map.get(form_result, "authorized_user_id")

        same_reference? =
          returned_kyc_info_id not in [nil, ""] and
            (input_kyc_info_id in [nil, ""] or
               to_string(input_kyc_info_id) == to_string(returned_kyc_info_id))

        if same_reference? and user_id not in [nil, ""],
          do: {:ok, input_kyc_info_id || returned_kyc_info_id, user_id},
          else: {:error, "authorization_failed"}
      end

      # ── Step audit (UI cards + server logs) ────────────────────────────────
      workflow_log = fn step_id, event, details ->
        try do
          safe_details =
            Map.take(details || %{}, [
              "error_code",
              "failure_type",
              "count",
              "index",
              "pan_source",
              "detail_status",
              "kyc_info_id",
              "source"
            ])

          detail_str =
            safe_details
            |> Enum.map(fn {k, v} -> "#{k}=#{inspect(v)}" end)
            |> Enum.join(" ")

          :logger.info("[phone-to-udyam] #{step_id} #{event} #{detail_str}")
        rescue
          _ -> :ok
        end
      end

      lookup_summary_render = fn title, source, count ->
        [
          "list",
          [
            title,
            [
              ["Lookup Source", source],
              ["Registrations Found", to_string(count)]
            ]
          ]
        ]
      end

      api_failed_render = fn title, error_code, failure_type ->
        [
          "list",
          [
            title,
            [
              ["Status", "Failed"],
              ["Failure Type", failure_type],
              ["Error Code", error_code]
            ]
          ]
        ]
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

      verified_render = fn ctx, kyc_info_id, entity_kind ->
        [
          "action_button",
          "View masked KYC summary",
          %{
            "id" => "workflow-kyc-summary-#{ctx.run_id}-save",
            "kyc_info_id" => kyc_info_id,
            "entity_kind" => entity_kind,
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

      # Which lookup produced the accepted result set.
      accepted_lookup = fn step_results ->
        phone_api = Map.get(step_results, "phone_api", %{})

        if Map.get(phone_api, "status") == "ok",
          do: {"phone", phone_api},
          else: {"pan", Map.get(step_results, "pan_api", %{})}
      end

      load_lookup_items = fn kyc_info, source ->
        module = if source == "phone", do: phone_api_module, else: pan_api_module
        client_name =
          if source == "phone",
            do: "phone_to_udyam_response.json",
            else: "pan_to_udyam_response.json"

        case load_attachment_json.(kyc_info, client_name) do
          {:ok, body} -> module.parse(body)
          _ -> []
        end
      end

      # ── Child steps (single pass, no retries — the parent respawns) ────────

      form_step = [
        "form",
        "Confirm Applicant Mobile Number",
        [[], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
        fn inputs, _sr, message, ctx ->
          entity_kind = Map.get(inputs, "entity_kind", "sole_prop")

          case message do
            nil ->
              {:waiting, ["form", unquote(phone_form_encoded)], %{}}

            msg ->
              form_result = Map.get(msg, "form_result", %{})
              input_kyc_info_id = Map.get(inputs, "sole_prop_kyc_info_id")
              returned_kyc_info_id = Map.get(form_result, "kyc_info_id")
              kyc_info_id = input_kyc_info_id || returned_kyc_info_id
              user_id = Map.get(form_result, "authorized_user_id")

              same_reference? =
                returned_kyc_info_id not in [nil, ""] and
                  (input_kyc_info_id in [nil, ""] or
                     to_string(input_kyc_info_id) == to_string(returned_kyc_info_id))

              case authorized_entity_and_kyc.(ctx, entity_kind, kyc_info_id, user_id) do
                {:ok, entity, _kyc_info} when same_reference? ->
                  phone = entity.mobile_number |> to_string() |> String.replace(~r/\D/, "")

                  if Regex.match?(~r/^\d{10}$/, phone) do
                    {:ok,
                     %{
                       "kyc_info_id" => kyc_info_id,
                       "authorized_user_id" => user_id
                     }}
                  else
                    {:waiting, ["form", unquote(phone_form_encoded)], %{}}
                  end

                _ ->
                  notify_parent.(ctx)
                  {:failed, %{"status" => "failed", "error_code" => "authorization_failed"}}
              end
          end
        end
      ]

      phone_api_step =
        [
          "phone_api",
          "Find Udyam Registrations by Mobile Number",
          [["form"], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
          fn inputs, step_results, _message, ctx ->
            entity_kind = Map.get(inputs, "entity_kind", "sole_prop")

            {kyc_info_id, user_id} =
              case form_authorization.(inputs, step_results) do
                {:ok, id, id_user_id} -> {id, id_user_id}
                _ -> {nil, nil}
              end

            authorization =
              authorized_entity_and_kyc.(ctx, entity_kind, kyc_info_id, user_id)

            fail = fn error_code, failure_type, attachments ->
              error_code =
                if map_size(attachments || %{}) > 0 do
                  case authorization do
                    {:ok, _entity, owner} ->
                      case attach_to_kyc.(ctx, entity_kind, owner, attachments, user_id) do
                        :ok -> error_code
                        _ -> "phone_attachment_save_failed"
                      end

                    _ ->
                      "authorization_failed"
                  end
                else
                  error_code
                end

              workflow_log.("phone_api", "failed", %{
                "error_code" => error_code,
                "failure_type" => failure_type
              })

              notify_parent.(ctx)

              {:failed,
               %{
                 "status" => "failed",
                 "kyc_info_id" => kyc_info_id,
                 "error_code" => error_code,
                 "failure_type" => failure_type,
                 "render_component" =>
                   api_failed_render.("Phone to Udyam Lookup Failed", error_code, failure_type)
               }}
            end

            not_found = fn attachments ->
              attach_result =
                if map_size(attachments || %{}) == 0,
                  do: :ok,
                  else:
                    case authorization do
                      {:ok, _entity, owner} ->
                        attach_to_kyc.(ctx, entity_kind, owner, attachments, user_id)

                      _ ->
                        {:error, "authorization_failed"}
                    end

              case attach_result do
                :ok ->
                  workflow_log.("phone_api", "not_found", %{})

                  {:ok,
                   %{
                     "status" => "not_found",
                     "kyc_info_id" => kyc_info_id,
                     "render_component" =>
                       [
                         "list",
                         [
                           "Phone to Udyam — No Match",
                           [
                             ["Lookup Source", "phone"],
                             ["Registrations Found", "0"],
                             ["Next", "Falling back to the PAN → Udyam lookup"]
                           ]
                         ]
                       ]
                   }}

                _ ->
                  fail.("phone_attachment_save_failed", "provider_error", %{})
              end
            end

            case authorization do
              {:ok, sole_prop, kyc_info} ->
                phone = sole_prop.mobile_number

                try do
              case phone_api_module.call_api(%{"phone" => to_string(phone)}) do
                {:ok, response_body, api_attachments} ->
                  response_attachment =
                    attachment_for_client.(api_attachments, "phone_to_udyam_response.json")

                  if phone_api_module.valid?(response_body) do
                    parsed_items = phone_api_module.parse(response_body)

                    workflow_log.("phone_api", "ok", %{
                      "count" => length(parsed_items)
                    })

                    if response_attachment do
                      case attach_to_kyc.(ctx, entity_kind, kyc_info, api_attachments, user_id) do
                        :ok ->
                          {:ok,
                           %{
                             "status" => "ok",
                             "kyc_info_id" => kyc_info_id,
                             "result_count" => length(parsed_items),
                             "render_component" =>
                               lookup_summary_render.(
                                 "Phone to Udyam — OK",
                                 "phone",
                                 length(parsed_items)
                               )
                           }}

                        _ ->
                          fail.("phone_attachment_save_failed", "provider_error", %{})
                      end
                    else
                      fail.("phone_lookup_audit_missing", "provider_error", api_attachments)
                    end
                  else
                    not_found.(api_attachments)
                  end

                {:error, reason} when is_map(reason) ->
                  if error_status_code.(reason) == 404 do
                    not_found.(%{})
                  else
                    fail.(
                      "phone_lookup_failed",
                      classify_udyam_failure.("phone lookup failed", reason),
                      %{}
                    )
                  end

                {:error, _reason} ->
                  fail.("phone_lookup_failed", "provider_error", %{})
              end
                rescue
                  _ -> fail.("phone_lookup_failed", "provider_error", %{})
                end

              _ ->
                fail.("authorization_failed", "user_fixable", %{})
            end
          end
        ]

      pan_lookup_step =
        [
          "pan_lookup",
          "Find Applicant PAN",
          [
            ["phone_api"],
            fn inputs, step_results, _ctx ->
              child_mode?.(inputs) and
                get_in(step_results, ["phone_api", "status"]) == "not_found"
            end
          ],
          fn inputs, step_results, _message, ctx ->
            pan_regex = ~r/^[A-Z]{5}[0-9]{4}[A-Z]$/

            normalize_pan = fn value ->
              value |> to_string() |> String.replace(~r/\s/, "") |> String.upcase()
            end

            entity_kind = Map.get(inputs, "entity_kind", "sole_prop")

            {kyc_info_id, user_id} =
              case form_authorization.(inputs, step_results) do
                {:ok, id, id_user_id} -> {id, id_user_id}
                _ -> {nil, nil}
              end

            case authorized_entity_and_kyc.(
                   ctx,
                   entity_kind,
                   kyc_info_id,
                   user_id
                 ) do
              {:ok, entity, _udyam_kyc_info} ->
                try do
                  entity =
                    case entity_kind do
                      "company" -> Dash.Repo.preload(entity, :company_kyc_info)
                      "partnership_firm" -> Dash.Repo.preload(entity, :partnership_firm_kyc_info)
                      _ -> Dash.Repo.preload(entity, :sole_proprietorship_kyc_info)
                    end

                  kyc_docs =
                    case entity_kind do
                      "company" -> entity.company_kyc_info
                      "partnership_firm" -> entity.partnership_firm_kyc_info
                      _ -> entity.sole_proprietorship_kyc_info
                    end

                  pan_kyc_info = Enum.find(kyc_docs, fn ki ->
                    to_string(ki.document_type || "") in ["PAN", "Pan"]
                  end)

                  stored_pan = normalize_pan.(pan_kyc_info && pan_kyc_info.document_uid)

                  cond do
                    Regex.match?(pan_regex, stored_pan) ->
                      workflow_log.("pan_lookup", "ok", %{"pan_source" => "kyc_info"})
                      {:ok, %{"status" => "ok", "pan_source" => "kyc_info"}}

                    is_nil(pan_kyc_info) ->
                      # Create the PAN KYC row so the form has a record to edit.
                      case DashWeb.Automation.ExecutorUtils.create(
                             ctx,
                             case entity_kind do
                               "company" -> "company_kyc_info"
                               "partnership_firm" -> "partnership_firm_kyc_info"
                               _ -> "sole_proprietorship_kyc_info"
                             end,
                             %{
                               "document_type" => "PAN",
                               "sole_proprietorship_id" => if(entity_kind == "sole_prop", do: entity.id),
                               "company_id" => if(entity_kind == "company", do: entity.id),
                               "partnership_firm_id" => if(entity_kind == "partnership_firm", do: entity.id)
                             }
                           ) do
                        {:ok, _created} ->
                          {:waiting, ["form", unquote(pan_form_encoded)], %{}}

                        _other ->
                          workflow_log.("pan_lookup", "failed", %{
                            "reason" => "could not create PAN KYC record"
                          })

                          notify_parent.(ctx)

                          {:failed,
                           %{
                             "status" => "failed",
                             "error_code" => "pan_record_create_failed",
                             "render_component" =>
                               api_failed_render.(
                                 "PAN Lookup Failed",
                                 "Could not create the PAN KYC record",
                                 "provider_error"
                               )
                           }}
                      end

                    true ->
                      {:waiting, ["form", unquote(pan_form_encoded)], %{}}
                  end
                rescue
                  _ ->
                    notify_parent.(ctx)

                    {:failed,
                     %{
                       "status" => "failed",
                       "error_code" => "pan_lookup_failed",
                       "render_component" =>
                         api_failed_render.(
                           "PAN Lookup Failed",
                           "pan_lookup_failed",
                           "provider_error"
                         )
                     }}
                end

              _ ->
                notify_parent.(ctx)

                {:failed,
                 %{
                   "status" => "failed",
                   "error_code" => "authorization_failed",
                   "render_component" =>
                     api_failed_render.("PAN Lookup Failed", "authorization_failed", "user_fixable")
                 }}
            end
          end
        ]

      pan_api_step =
        [
          "pan_api",
          "Find Udyam Registrations by PAN",
          [
            ["pan_lookup"],
            fn inputs, step_results, _ctx ->
              child_mode?.(inputs) and
                get_in(step_results, ["pan_lookup", "status"]) == "ok"
            end
          ],
          fn inputs, step_results, _message, ctx ->
            entity_kind = Map.get(inputs, "entity_kind", "sole_prop")

            {kyc_info_id, user_id} =
              case form_authorization.(inputs, step_results) do
                {:ok, id, id_user_id} -> {id, id_user_id}
                _ -> {nil, nil}
              end

            authorization =
              authorized_entity_and_kyc.(ctx, entity_kind, kyc_info_id, user_id)

            normalize_pan = fn value ->
              value |> to_string() |> String.replace(~r/\s/, "") |> String.upcase()
            end

            fail = fn error_code, failure_type, attachments ->
              error_code =
                if map_size(attachments || %{}) > 0 do
                  case authorization do
                    {:ok, _entity, owner} ->
                      case attach_to_kyc.(ctx, entity_kind, owner, attachments, user_id) do
                        :ok -> error_code
                        _ -> "pan_attachment_save_failed"
                      end

                    _ ->
                      "authorization_failed"
                  end
                else
                  error_code
                end

              workflow_log.("pan_api", "failed", %{
                "error_code" => error_code,
                "failure_type" => failure_type
              })

              notify_parent.(ctx)

              {:failed,
               %{
                 "status" => "failed",
                 "kyc_info_id" => kyc_info_id,
                 "error_code" => error_code,
                 "failure_type" => failure_type,
                 "render_component" =>
                   api_failed_render.("PAN to Udyam Lookup Failed", error_code, failure_type)
               }}
            end

            both_failed = fn attachments ->
              # Manual document-extraction flow is a separate, later feature.
              fail.("udyam_not_found", "user_fixable", attachments)
            end

            case authorization do
              {:ok, entity, kyc_info} ->
                entity =
                  case entity_kind do
                    "company" -> Dash.Repo.preload(entity, :company_kyc_info)
                    "partnership_firm" -> Dash.Repo.preload(entity, :partnership_firm_kyc_info)
                    _ -> Dash.Repo.preload(entity, :sole_proprietorship_kyc_info)
                  end

                kyc_docs =
                  case entity_kind do
                    "company" -> entity.company_kyc_info
                    "partnership_firm" -> entity.partnership_firm_kyc_info
                    _ -> entity.sole_proprietorship_kyc_info
                  end

                pan =
                  kyc_docs
                  |> Enum.find(fn item -> to_string(item.document_type || "") in ["PAN", "Pan"] end)
                  |> then(fn item -> normalize_pan.(item && item.document_uid) end)

                try do
              case pan_api_module.call_api(%{"pan" => to_string(pan)}) do
                {:ok, response_body, api_attachments} ->
                  response_attachment =
                    attachment_for_client.(api_attachments, "pan_to_udyam_response.json")

                  if pan_api_module.valid?(response_body) do
                    parsed_items = pan_api_module.parse(response_body)

                    workflow_log.("pan_api", "ok", %{"count" => length(parsed_items)})

                    if response_attachment do
                      case attach_to_kyc.(ctx, entity_kind, kyc_info, api_attachments, user_id) do
                        :ok ->
                          {:ok,
                           %{
                             "status" => "ok",
                             "kyc_info_id" => kyc_info_id,
                             "result_count" => length(parsed_items),
                             "render_component" =>
                               lookup_summary_render.(
                                 "PAN to Udyam — OK",
                                 "pan",
                                 length(parsed_items)
                               )
                           }}

                        _ ->
                          fail.("pan_attachment_save_failed", "provider_error", %{})
                      end
                    else
                      fail.("pan_lookup_audit_missing", "provider_error", api_attachments)
                    end
                  else
                    both_failed.(api_attachments)
                  end

                {:error, reason} when is_map(reason) ->
                  if error_status_code.(reason) == 404 do
                    both_failed.(%{})
                  else
                    fail.(
                      "pan_lookup_failed",
                      classify_udyam_failure.("pan lookup failed", reason),
                      %{}
                    )
                  end

                {:error, _reason} ->
                  fail.("pan_lookup_failed", "provider_error", %{})
              end
                rescue
                  _ -> fail.("pan_lookup_failed", "provider_error", %{})
                end

              _ ->
                fail.("authorization_failed", "user_fixable", %{})
            end
          end
        ]

      select_step =
        [
          "select",
          "Select Udyam Registration",
          [
            ["phone_api"],
            fn inputs, step_results, _ctx ->
              child_mode?.(inputs) and
                (get_in(step_results, ["phone_api", "status"]) == "ok" or
                   get_in(step_results, ["pan_api", "status"]) == "ok")
            end
          ],
          fn inputs, step_results, message, ctx ->
            {source, lookup_result} = accepted_lookup.(step_results)
            entity_kind = Map.get(inputs, "entity_kind", "sole_prop")

            {kyc_info_id, user_id} =
              case form_authorization.(inputs, step_results) do
                {:ok, id, id_user_id} ->
                  if to_string(id) == to_string(Map.get(lookup_result, "kyc_info_id")),
                    do: {id, id_user_id},
                    else: {nil, nil}

                _ ->
                  {nil, nil}
              end

            authorization =
              authorized_entity_and_kyc.(ctx, entity_kind, kyc_info_id, user_id)
            parsed_items =
              case authorization do
                {:ok, _entity, kyc_info} -> load_lookup_items.(kyc_info, source)
                _ -> []
              end

            complete_with = fn index ->
              selected = Enum.at(parsed_items, index)

              workflow_log.("select", "selected", %{
                "index" => index
              })

              if selected do
                {:ok,
                 %{
                   "kyc_info_id" => kyc_info_id,
                   "selected_index" => index,
                   "source" => source
                 }}
              else
                notify_parent.(ctx)

                {:failed,
                 %{
                   "status" => "failed",
                   "error_code" => "udyam_selection_invalid",
                   "render_component" =>
                     api_failed_render.(
                       "Select Udyam Registration",
                       "udyam_selection_invalid",
                       "user_fixable"
                     )
                 }}
              end
            end

            cond do
              not match?({:ok, _, _}, authorization) ->
                notify_parent.(ctx)

                {:failed,
                 %{
                   "status" => "failed",
                   "error_code" => "authorization_failed",
                   "render_component" =>
                     api_failed_render.("Select Udyam Registration", "authorization_failed", "user_fixable")
                 }}

              not is_nil(message) ->
                index = get_in(message, ["form_result", "selected_index"]) || 0
                complete_with.(index)

              length(parsed_items) == 1 ->
                complete_with.(0)

              length(parsed_items) > 1 ->
                {:waiting, ["form", unquote(select_form_encoded)], %{}}

              true ->
                notify_parent.(ctx)

                {:failed,
                 %{
                   "status" => "failed",
                   "error_code" => "secured_response_unavailable",
                   "render_component" =>
                     api_failed_render.(
                       "Select Udyam Registration",
                       "secured_response_unavailable",
                       "provider_error"
                     )
                 }}
            end
          end
        ]

      validate_step =
        [
          "validate",
          "Review Selected Udyam Registration",
          [
            ["select"],
            fn inputs, step_results, _ctx ->
              child_mode?.(inputs) and
                not is_nil(get_in(step_results, ["select", "selected_index"]))
            end
          ],
          fn inputs, step_results, _message, ctx ->
            select_result = Map.get(step_results, "select", %{})
            source = Map.get(select_result, "source")
            entity_kind = Map.get(inputs, "entity_kind", "sole_prop")

            {kyc_info_id, user_id} =
              case form_authorization.(inputs, step_results) do
                {:ok, id, id_user_id} ->
                  if to_string(id) == to_string(Map.get(select_result, "kyc_info_id")),
                    do: {id, id_user_id},
                    else: {nil, nil}

                _ ->
                  {nil, nil}
              end

            authorization =
              authorized_entity_and_kyc.(ctx, entity_kind, kyc_info_id, user_id)
            selected_index = Map.get(select_result, "selected_index")
            selected =
              case authorization do
                {:ok, _entity, kyc_info} -> load_lookup_items.(kyc_info, source)
                _ -> []
              end
              |> Enum.at(selected_index)

            reg_no = norm_string.(selected && Map.get(selected, "document_uid"))
            complete? = selected && Map.get(selected, "complete") == true

            warnings =
              if complete?,
                do: [],
                else: [
                  "partial_udyam_details"
                ]

            try do
              if not match?({:ok, _, _}, authorization) do
                notify_parent.(ctx)

                {:failed,
                 %{
                   "valid" => false,
                   "kyc_info_id" => kyc_info_id,
                   "error_code" => "authorization_failed",
                   "render_component" =>
                     api_failed_render.("Validate Udyam Data", "authorization_failed", "user_fixable")
                 }}
              else
              if reg_no in ["", "NA", "N/A"] do
                workflow_log.("validate", "failed", %{"reason" => "missing_reg_no"})
                notify_parent.(ctx)

                {:failed,
                 %{
                   "valid" => false,
                   "kyc_info_id" => kyc_info_id,
                   "error_code" => "udyam_registration_invalid",
                   "render_component" =>
                     verdict_table.("Failed", [
                       ["Udyam Registration No.", "✗ Missing or invalid"]
                     ])
                 }}
              else
                workflow_log.("validate", "passed", %{
                  "detail_status" => if(complete?, do: "complete", else: "partial")
                })

                {:ok,
                 %{
                   "valid" => true,
                   "kyc_info_id" => kyc_info_id,
                   "source" => source,
                   "selected_index" => selected_index,
                   "warning_count" => length(warnings),
                   "render_component" =>
                     verdict_table.("Passed", [
                       ["Udyam Registration No.", "✓ Present"],
                       ["Udyam Details", if(complete?, do: "✓ Complete", else: "⚠ Partial")]
                     ])
                 }}
              end
              end
            rescue
              _ ->
                notify_parent.(ctx)

                {:failed,
                 %{
                   "valid" => false,
                   "kyc_info_id" => kyc_info_id,
                   "error_code" => "udyam_validation_failed",
                   "render_component" =>
                     api_failed_render.(
                       "Validate Udyam Data",
                       "udyam_validation_failed",
                       "provider_error"
                     )
                 }}
            end
          end
        ]

      save_step =
        [
          "save",
          "Save Verified Udyam Registration",
          [
            ["validate"],
            fn inputs, step_results, _ctx ->
              child_mode?.(inputs) and get_in(step_results, ["validate", "valid"]) == true
            end
          ],
          fn inputs, step_results, _message, ctx ->
            try do
              validate_result = Map.get(step_results, "validate", %{})
              entity_kind = Map.get(inputs, "entity_kind", "sole_prop")
              source = Map.get(validate_result, "source")
              selected_index = Map.get(validate_result, "selected_index")
              {:ok, kyc_info_id, user_id} = form_authorization.(inputs, step_results)
              true = to_string(kyc_info_id) == to_string(Map.get(validate_result, "kyc_info_id"))
              {:ok, _entity, kyc_info} =
                authorized_entity_and_kyc.(ctx, entity_kind, kyc_info_id, user_id)

              selected =
                load_lookup_items.(kyc_info, source)
                |> Enum.at(selected_index)

              if is_nil(selected), do: raise("secured_response_unavailable")

              kyc_info_assoc = kyc_assoc.(entity_kind)

              # Attrs + certificate attachment, KycInfo-shaped. Certificate
              # failures degrade to warnings inside the parser.
              payload = parser_module.to_kyc_info_payload(selected, kyc_info.udfd)

              extra_udfd = %{"Udyam Lookup Source" => source}

              attrs =
                payload["attrs"]
                |> Map.update("udfd", extra_udfd, &Map.merge(&1, extra_udfd))
                |> then(fn attrs ->
                  if udyam_type?.(kyc_info.document_type),
                    do: attrs,
                    else: Map.put(attrs, "document_type", "Udyam")
                end)

              files = payload["attachments"] || %{}
              warning_count =
                Map.get(validate_result, "warning_count", 0) + length(payload["warnings"] || [])

              save_result =
                with_retries.(fn ->
                  case DashWeb.Automation.ExecutorUtils.update(
                         ctx,
                         kyc_info_assoc,
                         kyc_info,
                         attrs,
                         %{},
                         %{"new_files" => files, "delete_files" => []}
                       ) do
                    {:ok, _saved} -> {:ok, files}
                    _other -> {:error, "save_failed"}
                  end
                end)

              case save_result do
                {:ok, _attachments} ->
                  workflow_log.("save", "verified", %{
                    "kyc_info_id" => kyc_info_id,
                    "source" => source
                  })

                  notify_parent.(ctx)

                  {:completed,
                   %{
                     "kyc_info_id" => kyc_info_id,
                     "verification_status" => "Yes",
                     "source" => source,
                     "warning_count" => warning_count,
                     "render_component" =>
                       verified_render.(ctx, kyc_info_id, entity_kind)
                   }}

                {:error, _reason} ->
                  workflow_log.("save", "failed", %{"error_code" => "save_failed"})
                  notify_parent.(ctx)

                  {:failed,
                   %{
                     "status" => "failed",
                     "kyc_info_id" => kyc_info_id,
                     "error_code" => "save_failed",
                     "render_component" => save_failed_render.()
                   }}
              end
            rescue
              _ ->
                workflow_log.("save", "failed", %{"error_code" => "save_failed"})
                notify_parent.(ctx)

                {:failed,
                 %{
                   "status" => "failed",
                   "error_code" => "save_failed",
                   "render_component" => save_failed_render.()
                 }}
            catch
              _kind, _reason ->
                workflow_log.("save", "failed", %{"error_code" => "save_failed"})
                notify_parent.(ctx)

                {:failed,
                 %{
                   "status" => "failed",
                   "error_code" => "save_failed",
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
            id: "phone-udyam-child-#{child_run_id}",
            workflow_run_id: child_run_id,
            orchestrator: Dash.Automation.Workflows.Orchestrator,
            workflow_name: "Phone to Udyam — attempt #{i + 1}",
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
          "Find Udyam Registration — Attempt #{i + 1}",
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
                  |> Map.drop(["child_of", "notify_step_id", "phone", "pan"])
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
                           "Udyam Lookup",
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

      [
        [
          form_step,
          phone_api_step,
          pan_lookup_step,
          pan_api_step,
          select_step,
          validate_step,
          save_step
        ] ++ attempt_steps,
        %{}
      ]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.Automation.Workflows.Orchestrator
