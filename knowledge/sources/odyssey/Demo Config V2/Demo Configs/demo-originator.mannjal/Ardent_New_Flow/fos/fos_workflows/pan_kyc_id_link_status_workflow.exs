# FOS workflow — PAN/Aadhaar link-status verification for a sole proprietorship.
# Upload with a stub such as "fos-pan-kyc-id-link-status".
#
# Caller input:
#   %{"sole_proprietorship_id" => sole_prop_id}
#
# The parent creates one child attempt at a time. The child displays masked PAN
# and Aadhaar values belonging to the sole proprietorship and an action button. The
# button calls Signzy's PAN KYC ID Link Status API and wakes the child with the
# result. A linked result completes the child and parent; every other result
# fails the child, allowing the parent to create the next attempt.

link_form_ast =
  quote do
    fn workflow_inputs, _step_results, current_user, _saved_item, ctx ->
      sole_prop_id = Map.get(workflow_inputs, "sole_proprietorship_id")
      run_id = ctx.run_id
      orchestrator = ctx.orchestrator

      load_authorized_kyc = fn application, user ->
        try do
          application_id = Map.get(application || %{}, :id) || Map.get(application || %{}, "id")
          user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

          authorization =
            if is_nil(user_id) or is_nil(application_id) do
              {:error, :unavailable}
            else
              Dash.Authorization.Application.authorize(
                user_id,
                application_id,
                [
                  "application",
                  ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]
                ]
              )
            end

          with {:ok, _} <- authorization do
            sole_prop = Dash.SoleProprietorships.get_sole_proprietorship!(sole_prop_id)

            owner_application_id =
              Map.get(sole_prop, :application_id) || Map.get(sole_prop, "application_id")

            if to_string(owner_application_id) == to_string(application_id) do
              sole_prop = Dash.Repo.preload(sole_prop, :sole_proprietorship_kyc_info)
              items = sole_prop.sole_proprietorship_kyc_info || []
              pan = Enum.find(items, &(&1.document_type == "PAN"))
              aadhar = Enum.find(items, &(&1.document_type == "Aadhar"))
              {:ok, pan, aadhar}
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

      mask_identifier = fn document_type, value ->
        normalized =
          case value do
            value when is_binary(value) ->
              value
              |> String.trim()
              |> String.replace(~r/[^[:alnum:]]/u, "")

            value when is_integer(value) ->
              Integer.to_string(value)

            _ ->
              ""
          end

        cond do
          normalized == "" ->
            "Missing"

          String.length(normalized) < 8 ->
            "••••"

          document_type |> to_string() |> String.downcase() |> then(&(&1 in ["aadhar", "aadhaar"])) ->
            "•••• •••• #{String.slice(normalized, -4, 4)}"

          true ->
            "••••••#{String.slice(normalized, -4, 4)}"
        end
      end

      current_application = Map.get(ctx, :application) || Map.get(ctx, "application")

      case load_authorized_kyc.(current_application, current_user) do
        {:ok, pan, aadhar} ->
          pan_number = pan && pan.document_uid
          kyc_id = aadhar && aadhar.document_uid

          action = fn _data, application, user ->
            send_result = fn payload ->
              Dash.Automation.Workflows.DAGExecutor.create_message(
                run_id,
                Map.put(payload, "step_id", "check_link"),
                orchestrator: orchestrator
              )
            end

            case load_authorized_kyc.(application, user) do
              {:ok, current_pan, current_aadhar} ->
                current_pan_number = current_pan && current_pan.document_uid
                current_kyc_id = current_aadhar && current_aadhar.document_uid
                authorized_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

                send_authorized_result = fn payload ->
                  payload
                  |> Map.put("authorized_user_id", authorized_user_id)
                  |> send_result.()
                end

                cond do
                  is_nil(current_pan_number) or String.trim(to_string(current_pan_number)) == "" ->
                    send_authorized_result.(%{"status" => "error", "failure_code" => "missing_pan"})
                    "PAN number is missing"

                  is_nil(current_kyc_id) or String.trim(to_string(current_kyc_id)) == "" ->
                    send_authorized_result.(%{"status" => "error", "failure_code" => "missing_aadhaar"})
                    "Aadhaar number is missing"

                  true ->
                    case Dash.Integrations.Signzy.Kyc.PanKycIdLinkStatusAPI.call_api(%{
                           "pan_number" => to_string(current_pan_number),
                           "kyc_id" => to_string(current_kyc_id)
                         }) do
                      {:ok, response, attachments} ->
                        linked = get_in(response, ["result", "linked"]) == true

                        if linked do
                          try do
                            linkage =
                              Dash.SoleProprietorships.create_kyc_info(%{
                                sole_proprietorship_id: sole_prop_id,
                                document_type: "Aadhar PAN Linkage",
                                attachments: if(is_map(attachments), do: attachments, else: %{}),
                                verification_status: "Yes"
                              })

                            send_authorized_result.(%{
                              "status" => "linked",
                              "kyc_info_id" => linkage.id
                            })

                            "PAN is linked to Aadhaar"
                          rescue
                            _ ->
                              send_authorized_result.(%{
                                "status" => "error",
                                "failure_code" => "persistence_failed"
                              })

                              "PAN/Aadhaar link check failed"
                          end
                        else
                          try do
                            linkage =
                              Dash.SoleProprietorships.create_kyc_info(%{
                                sole_proprietorship_id: sole_prop_id,
                                document_type: "Aadhar PAN Linkage",
                                attachments: if(is_map(attachments), do: attachments, else: %{}),
                                verification_status: "No"
                              })

                              send_authorized_result.(%{
                                "status" => "error",
                                "failure_code" => "not_linked",
                                "kyc_info_id" => linkage.id
                              })

                              "PAN is not linked to Aadhaar"
                          rescue
                            _ ->
                              send_authorized_result.(%{
                                "status" => "error",
                                "failure_code" => "artifact_storage_failed"
                              })

                              "PAN/Aadhaar link check failed"
                          end
                        end

                      {:error, _reason} ->
                        send_authorized_result.(%{
                          "status" => "error",
                          "failure_code" => "provider_unavailable"
                        })

                        "PAN/Aadhaar link check failed"
                    end
                end

              {:error, :unavailable} ->
                "PAN/Aadhaar link check is unavailable"
            end
          end

          {:waiting,
           [
             "multi",
             [
               [
                 "table",
                 [
                   "PAN / Aadhaar Link Check",
                   [
                     ["Input", "Value"],
                     ["PAN", mask_identifier.("PAN", pan_number)],
                     ["Aadhaar", mask_identifier.("Aadhar", kyc_id)]
                   ]
                 ]
               ],
               [
                 "action_button",
                 "Check PAN–Aadhaar Link",
                 %{"id" => "pan-aadhar-link-" <> to_string(run_id)},
                 action
               ]
             ]
           ], %{}}

        {:error, :unavailable} ->
          {:waiting, ["text", "PAN/Aadhaar link check is unavailable"], %{}}
      end
    end
  end

link_form_encoded = link_form_ast |> :erlang.term_to_binary() |> Base.encode64()

linkage_status_action_ast =
  quote do
    fn data, application, user ->
      mask_identifier = fn document_type, value ->
        normalized =
          case value do
            value when is_binary(value) ->
              value
              |> String.trim()
              |> String.replace(~r/[^[:alnum:]]/u, "")

            value when is_integer(value) ->
              Integer.to_string(value)

            _ ->
              ""
          end

        cond do
          normalized == "" ->
            nil

          String.length(normalized) < 8 ->
            "••••"

          document_type |> to_string() |> String.downcase() |> then(&(&1 in ["aadhar", "aadhaar"])) ->
            "•••• •••• #{String.slice(normalized, -4, 4)}"

          true ->
            "••••••#{String.slice(normalized, -4, 4)}"
        end
      end

      try do
        application_id = Map.get(application || %{}, :id) || Map.get(application || %{}, "id")
        user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")
        kyc_info_id = Map.get(data || %{}, "kyc_info_id")

        with "sole_proprietorship" <- Map.get(data || %{}, "entity_kind"),
             "linked" <- Map.get(data || %{}, "status"),
             false <- is_nil(application_id) or is_nil(user_id) or is_nil(kyc_info_id),
             {:ok, _authorization} <-
               Dash.Authorization.Application.authorize(
                 user_id,
                 application_id,
                 [
                   "application",
                   ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]
                 ]
               ),
             linkage <- Dash.SoleProprietorships.get_kyc_info!(kyc_info_id),
             sole_prop <-
               Dash.SoleProprietorships.get_sole_proprietorship!(
                 linkage.sole_proprietorship_id
               ),
             true <- linkage.document_type == "Aadhar PAN Linkage",
             true <-
               to_string(Map.get(sole_prop, :application_id)) == to_string(application_id) do
          masked_identifier = mask_identifier.(linkage.document_type, linkage.document_uid)

          suffix =
            if masked_identifier,
              do: " (reference #{masked_identifier})",
              else: ""

          status = if linkage.verification_status == "Yes", do: "linked", else: "not linked"
          "PAN/Aadhaar link status: #{status}#{suffix}"
        else
          _ -> "PAN/Aadhaar link status is unavailable"
        end
      rescue
        _ -> "PAN/Aadhaar link status is unavailable"
      catch
        _kind, _reason -> "PAN/Aadhaar link status is unavailable"
      end
    end
  end

linkage_status_action_encoded =
  linkage_status_action_ast |> :erlang.term_to_binary() |> Base.encode64()

dag_executor_config_fn_ast =
  quote do
    fn workflow_inputs, workflow_state, _application ->
      parent_run_id = Map.get(workflow_inputs, "child_of")
      notify_step_id = Map.get(workflow_inputs, "notify_step_id")
      child_mode? = fn inputs -> not is_nil(Map.get(inputs, "child_of")) end
      parent_mode? = fn inputs -> is_nil(Map.get(inputs, "child_of")) end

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

      success_render = fn result, ctx ->
        [
          "action_button",
          "View PAN–Aadhaar Link Status",
          %{
            "id" => "pan-aadhaar-link-status-#{ctx.run_id}-check-link",
            "kyc_info_id" => Map.fetch!(result, "kyc_info_id"),
            "entity_kind" => "sole_proprietorship",
            "status" => "linked"
          },
          unquote(linkage_status_action_encoded)
        ]
      end

      failure_render = fn result ->
        failure_code = Map.get(result, "failure_code") || "link_check_failed"

        [
          "list",
          [
            "PAN / Aadhaar Link Check",
            [["Status", "Failed"], ["Code", failure_code]]
          ]
        ]
      end

      authorize_message = fn result, ctx ->
        try do
          application_id =
            Map.get(ctx.application || %{}, :id) || Map.get(ctx.application || %{}, "id")

          user_id = Map.get(result || %{}, "authorized_user_id")

          with false <- is_nil(application_id) or is_nil(user_id),
               {:ok, _authorization} <-
                 Dash.Authorization.Application.authorize(
                   user_id,
                   application_id,
                   [
                     "application",
                     ["sole_proprietorships", "read", ["sole_proprietorship_kyc_info", "read"]]
                   ]
                 ) do
            {:ok, application_id}
          else
            _ -> {:error, :unauthorized}
          end
        rescue
          _ -> {:error, :unauthorized}
        end
      end

      validate_linkage = fn inputs, result, ctx, expected_verification_status ->
        try do
          with {:ok, application_id} <- authorize_message.(result, ctx),
               kyc_info_id when is_binary(kyc_info_id) and kyc_info_id != "" <-
                 Map.get(result, "kyc_info_id"),
               linkage <- Dash.SoleProprietorships.get_kyc_info!(kyc_info_id),
               sole_prop <-
                 Dash.SoleProprietorships.get_sole_proprietorship!(
                   linkage.sole_proprietorship_id
                 ),
               true <- linkage.document_type == "Aadhar PAN Linkage",
               true <- linkage.verification_status == expected_verification_status,
               true <-
                 to_string(linkage.sole_proprietorship_id) ==
                   to_string(Map.fetch!(inputs, "sole_proprietorship_id")),
               true <-
                 to_string(Map.get(sole_prop, :application_id)) == to_string(application_id) do
            {:ok, linkage}
          else
            _ -> {:error, :invalid_linkage_reference}
          end
        rescue
          _ -> {:error, :invalid_linkage_reference}
        end
      end

      check_link = [
        "check_link",
        "Check PAN / Aadhaar Link Status",
        [[], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
        fn inputs, _step_results, message, ctx ->
          case message do
            nil ->
              {:waiting, ["form", unquote(link_form_encoded)], %{}}

            %{"status" => "linked"} = result ->
              case validate_linkage.(inputs, result, ctx, "Yes") do
                {:ok, linkage} ->
                  safe_result = %{
                    "status" => "linked",
                    "kyc_info_id" => linkage.id
                  }

                  notify_parent.(ctx)

                  {:completed,
                   Map.put(
                     safe_result,
                     "render_component",
                     success_render.(safe_result, ctx)
                   )}

                {:error, _reason} ->
                  failed = %{"status" => "error", "failure_code" => "invalid_linkage_reference"}
                  notify_parent.(ctx)
                  {:failed, Map.put(failed, "render_component", failure_render.(failed))}
              end

            %{"status" => "error"} = result ->
              allowed_failure_codes = [
                "missing_pan",
                "missing_aadhaar",
                "persistence_failed",
                "not_linked",
                "artifact_storage_failed",
                "provider_unavailable",
                "link_check_failed"
              ]

              failure_code =
                case Map.get(result, "failure_code") do
                  code when is_binary(code) ->
                    if code in allowed_failure_codes, do: code, else: "link_check_failed"

                  _ ->
                    "link_check_failed"
                end

              failed =
                case authorize_message.(result, ctx) do
                  {:ok, _application_id} ->
                    safe_result = %{"status" => "error", "failure_code" => failure_code}

                    if failure_code == "not_linked" do
                      case validate_linkage.(inputs, result, ctx, "No") do
                        {:ok, linkage} -> Map.put(safe_result, "kyc_info_id", linkage.id)
                        _ ->
                          %{
                            "status" => "error",
                            "failure_code" => "invalid_linkage_reference"
                          }
                      end
                    else
                      safe_result
                    end

                  {:error, _reason} ->
                    %{"status" => "error", "failure_code" => "authorization_failed"}
                end

              notify_parent.(ctx)
              {:failed, Map.put(failed, "render_component", failure_render.(failed))}

            _ ->
              {:waiting, ["form", unquote(link_form_encoded)], %{}}
          end
        end
      ]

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

      child_embed = fn child_run_id, i ->
        [
          "live_component",
          %{
            module: DashWeb.WorkflowsLive.DagExecutorComponent,
            id: "pan-aadhar-link-child-#{child_run_id}",
            workflow_run_id: child_run_id,
            orchestrator: Dash.Automation.Workflows.Orchestrator,
            workflow_name: "PAN / Aadhaar Link Check — Attempt #{i + 1}",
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
          if i == 0,
            do: [[], fn inputs, _sr, _ctx -> parent_mode?.(inputs) end],
            else: [
              ["attempt_#{i - 1}"],
              fn inputs, step_results, _ctx ->
                parent_mode?.(inputs) and
                  get_in(step_results, ["attempt_#{i - 1}", "child_status"]) == "failed"
              end
            ]

        [
          step_id,
          "Check PAN–Aadhaar Link — Attempt #{i + 1}",
          gate,
          fn inputs, step_results, _message, ctx ->
            prior = Map.get(step_results, step_id) || %{}

            case Map.get(prior, "child_run_id") do
              nil ->
                child_inputs =
                  inputs
                  |> Map.drop(["child_of", "notify_step_id"])
                  |> Map.merge(%{"child_of" => ctx.run_id, "notify_step_id" => step_id})

                case Dash.Automation.Workflows.Orchestrator.create_workflow_run(
                       %{
                         workflow_stub: ctx.workflow_stub,
                         application_id: ctx.application.id,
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
                    {:failed, %{"status" => "error", "failure_code" => "child_start_failed"}}
                end

              child_run_id ->
                case child_status.(child_run_id, ctx) do
                  "completed" ->
                    {:completed,
                     %{
                       "child_run_id" => child_run_id,
                       "child_status" => "completed",
                       "render_component" => child_embed.(child_run_id, i)
                     }}

                  status when status in ["failed", "cancelled"] ->
                    {:ok,
                     %{
                       "child_run_id" => child_run_id,
                       "child_status" => "failed",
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

      max_attempt = last_failed_attempt + 1
      [[check_link | Enum.map(0..max_attempt, attempt_step)], %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.Automation.Workflows.Orchestrator
