# FOS product workflow — upload via Product → Workflows with stub: "fos-itr-ocr-pull"
# Product ID: 5560461f-6d69-48c3-b8b7-e2ef6df625ab (see FOS/fos.exs)
#
# ITR OCR Pull workflow (sole proprietorship only).
#
# Cloned from the GST extraction workflow structure; async submit + poll parts
# swapped in. Signzy's ITR OCR product is asynchronous: submit the ITR PDFs +
# PAN → requestId, then poll fetch-reports until jsonDataUrl/excelDataUrl are
# ready, download both into encrypted S3 attachments and save them on the ITR
# record.
#
# API calls go through:
#   Dash.Integrations.Signzy.ITR.ItrOcrPullAPI          — call_api/1 (creds,
#     tokenized file URLs, HTTP; stores request/response as encrypted S3
#     attachments, passwords redacted), request_id/1, valid?/1
#   Dash.Integrations.Signzy.ITR.ItrOcrFetchReportsAPI  — call_api/1 (classifies
#     "completed"/"in_progress"), download_reports/3 (report URLs → encrypted
#     S3 attachments, non-fatal warnings)
#
# ONE workflow, ONE step list — parent/child variant (same shape as GST):
#
#   PARENT (no "child_of"): attempt_i chain, CAPPED AT 5 ATTEMPTS. attempt_i
#   spawns a CHILD run of THIS SAME workflow with {"child_of" => parent run id,
#   "notify_step_id" => "attempt_i"}, parks on "message" and embeds the child
#   run's UI. Child completed → parent completes; child failed/cancelled → the
#   DAG regenerates with attempt_{i+1} (up to the cap). The child notifies the
#   parent on every terminal condition (+2s scheduled message); a 300s
#   self-poll remains as a dead-man's switch.
#
#   CHILD ("child_of" set): single pass, no retries:
#     • form   — show the ITR & Financials record in EDIT mode (attachments
#                only). On submit, require at least one attachment (verified
#                via DB reload).
#     • submit — resolve the proprietor's PAN from the verified PAN KYC row,
#                ItrOcrPullAPI.call_api(pan + attachments) → requestId. Store
#                only the requestId + audit attachments delta in step state.
#     • poll   — parked self-waking step (60s wakeups, CAP 20 polls ≈ 20 min).
#                ItrOcrFetchReportsAPI.call_api(request_id):
#                  "in_progress"      → re-park (counts toward the cap)
#                  "completed"        → download both reports, persist onto the
#                                       ITR record (attachments + udfd marker),
#                                       {:completed, …}
#                  {:error, 4xx}      → terminal (bad requestId / auth) — fail
#                  {:error, 5xx/transport} → re-park (counts toward the cap)
#   Any failure notifies the parent and returns {:failed, …}; retrying is the
#   parent's job, in a new child run.
#
# render_component audit cards on all automated steps.
# All automated steps emit :logger.info lines tagged [itr-ocr-pull].
#
# INPUT: create the run with:
#   %{"itr_record_id" => sole_proprietorship_itr_and_financials id}
#
# NOTE: this is a SCRIPT (.exs). It binds `workflow_config` and `orchestrator`
# at the top level for the workflow uploader to capture.
# Workflow stub for upload: "fos-itr-ocr-pull"

# ── ITR document form (5-arg form fn, evaluated by DagExecutorComponent) ───────
itr_form_ast =
  quote do
    fn workflow_inputs, _step_results, _current_user, saved_item, ctx ->
      attachment_count_of = fn
        att when is_map(att) -> map_size(att)
        att when is_list(att) -> length(att)
        _ -> 0
      end

      # The FormComponent's changeset/assoc-UDF plumbing manipulates the
      # record's associations — hand it a record preloaded exactly like the
      # canonical FOS hierarchy (Dash.ProductApplications.get_application_details!/2,
      # sole_proprietorship_itr_and_financials subtree) or it crashes with
      # "association ... not loaded".
      itr_preloads = [
        :sole_proprietorship_itr,
        :sole_proprietorship_cash_flow_statement,
        :sole_proprietorship_income_sources,
        :sole_proprietorship_liabilities,
        :sole_proprietorship_assets,
        sole_proprietorship_profit_and_loss_account: [
          :sole_proprietorship_credits,
          :sole_proprietorship_debits
        ],
        sole_proprietorship_balance_sheet: [
          :sole_proprietorship_equity,
          :sole_proprietorship_current_asset,
          :sole_proprietorship_current_liabilities,
          :sole_proprietorship_non_current_asset,
          :sole_proprietorship_non_current_liabilities
        ]
      ]

      resolve_target = fn inputs ->
        id = Map.get(inputs, "itr_record_id")

        if id in [nil, ""] do
          raise "ITR OCR workflow requires itr_record_id"
        end

        itr =
          Dash.SoleProprietorships.get_sole_proprietorship_itr_and_financials!(id)
          |> Dash.Repo.preload(itr_preloads)

        financial_info =
          Dash.SoleProprietorships.get_sole_proprietorship_financial_info!(
            itr.sole_proprietorship_financial_info_id
          )

        sp =
          Dash.SoleProprietorships.get_sole_proprietorship!(financial_info.sole_proprietorship_id)

        %{itr: itr, itr_id: itr.id, financial_info: financial_info, sp: sp}
      end

      render_form = fn target, itr ->
        application =
          case Map.get(ctx, :application) do
            app when is_struct(app) ->
              Dash.Repo.preload(app, product: :application_requirements)

            _ ->
              Dash.Applications.get_application!(target.sp.application_id)
              |> Dash.Repo.preload(product: :application_requirements)
          end

        [
          "live_component",
          %{
            module: DashWeb.SoleProprietorship.SoleProprietorshipITRAndFinancialsLive.FormComponent,
            id: itr.id || :new,
            action: if(itr.id, do: :edit, else: :new),
            sole_proprietorship_itr_and_financials: itr,
            sole_proprietorship_financial_info_id: target.financial_info.id,
            sole_proprietorship_id: target.sp.id,
            sole_proprietorship_name: target.sp.name,
            application_id: application.id,
            product_id: application.product_id,
            user_layout: [["attachments", "ITR Documents (PDF)", "files"]],
            udf: []
          }
        ]
      end

      target = resolve_target.(workflow_inputs)

      case saved_item do
        nil ->
          {:waiting, render_form.(target, target.itr), %{}}

        %{} = item ->
          item_id =
            Map.get(item, :id) || Map.get(item, "id") || target.itr_id

          db_itr =
            try do
              Dash.SoleProprietorships.get_sole_proprietorship_itr_and_financials!(item_id)
              |> Dash.Repo.preload(itr_preloads)
            rescue
              _ -> nil
            end

          db_attachments =
            (db_itr && (db_itr.attachments || %{})) ||
              Map.get(item, :attachments) || Map.get(item, "attachments") || %{}

          if attachment_count_of.(db_attachments) > 0 do
            {:completed,
             %{
               "itr_record_id" => (db_itr && db_itr.id) || item_id,
               "attachment_count" => attachment_count_of.(db_attachments)
             }}
          else
            {:waiting, render_form.(target, db_itr || target.itr), %{}}
          end
      end
    end
  end

itr_form_encoded = itr_form_ast |> :erlang.term_to_binary() |> Base.encode64()

# ── The DAG config function (re-resolved on every spawn from workflow_state) ────
dag_executor_config_fn_ast =
  quote do
    fn workflow_inputs, workflow_state, _application ->
      parent_run_id = Map.get(workflow_inputs, "child_of")
      notify_step_id = Map.get(workflow_inputs, "notify_step_id")

      child_mode? = fn inputs -> not is_nil(Map.get(inputs, "child_of")) end
      parent_mode? = fn inputs -> is_nil(Map.get(inputs, "child_of")) end

      # ── Child → parent notification (+2s so terminal status persists first) ─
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

      schedule_wakeup = fn ctx, step_id, seconds ->
        Dash.Automation.Workflows.DAGExecutor.create_message(
          ctx.run_id,
          %{"step_id" => step_id},
          type: "scheduled_message",
          deliver_at: DateTime.add(DateTime.utc_now(), seconds, :second),
          orchestrator: ctx.orchestrator
        )
      end

      pull_api = Dash.Integrations.Signzy.ITR.ItrOcrPullAPI
      fetch_api = Dash.Integrations.Signzy.ITR.ItrOcrFetchReportsAPI

      # Poll pacing: 60s between polls, at most 20 polls per child run.
      poll_interval_seconds = 60
      max_polls = 20

      # ── Entity resolve ─────────────────────────────────────────────────────
      resolve_target = fn inputs ->
        id = Map.get(inputs, "itr_record_id")
        itr = Dash.SoleProprietorships.get_sole_proprietorship_itr_and_financials!(id)

        financial_info =
          Dash.SoleProprietorships.get_sole_proprietorship_financial_info!(
            itr.sole_proprietorship_financial_info_id
          )

        sp =
          Dash.SoleProprietorships.get_sole_proprietorship!(financial_info.sole_proprietorship_id)

        %{itr: itr, itr_id: itr.id, financial_info: financial_info, sp: sp}
      end

      # Verified PAN from the proprietor's PAN KYC row (document_uid).
      resolve_pan = fn sp ->
        sp = Dash.Repo.preload(sp, :sole_proprietorship_kyc_info)

        (sp.sole_proprietorship_kyc_info || [])
        |> Enum.find_value(fn k ->
          if to_string(Map.get(k, :document_type) || "") == "PAN" and
               Map.get(k, :document_uid) not in [nil, ""] do
            to_string(k.document_uid)
          end
        end)
      end

      # ── Step audit (UI cards + server logs) ────────────────────────────────
      workflow_log = fn step_id, event, details ->
        try do
          detail_str =
            (details || %{})
            |> Enum.map(fn {k, v} -> "#{k}=#{inspect(v)}" end)
            |> Enum.join(" ")

          :logger.info("[itr-ocr-pull] #{step_id} #{event} #{detail_str}")
        rescue
          _ -> :ok
        end
      end

      failed_render = fn title, reason ->
        [
          "list",
          [
            title,
            [
              ["Status", "Failed"],
              ["Reason", to_string(reason)]
            ]
          ]
        ]
      end

      submitted_render = fn request_id, pan, attachment_count ->
        [
          "list",
          [
            "ITR OCR Pull — Submitted",
            [
              ["HTTP", "Yes — POST /api/v3/itr/itr-ocr-itr-pull"],
              ["PAN", pan || "—"],
              ["Documents submitted", to_string(attachment_count)],
              ["Request ID", request_id || "—"],
              ["Status", "Submitted — report generation in progress"]
            ]
          ]
        ]
      end

      polling_render = fn request_id, attempt, status_message ->
        [
          "list",
          [
            "ITR OCR Report — Generating",
            [
              ["Request ID", request_id || "—"],
              ["Polls so far", "#{attempt}/#{max_polls}"],
              ["Provider message", status_message || "—"],
              ["Next check", "in #{poll_interval_seconds}s"]
            ]
          ]
        ]
      end

      completed_render = fn request_id, warnings ->
        warning_rows = Enum.map(warnings || [], fn w -> ["Warning", w] end)

        [
          "list",
          [
            "ITR OCR Report — Saved",
            [
              ["Status", "Completed / Saved"],
              ["Request ID", request_id || "—"],
              ["JSON report stored", "Yes (encrypted S3 attachment)"],
              ["Excel report stored", "Yes (encrypted S3 attachment)"],
              ["Saved on", "ITR & Financials record"]
            ] ++ warning_rows
          ]
        ]
      end

      # ── Child steps (single pass, no retries — the parent respawns) ────────
      form_step = [
        "form",
        "Review ITR Documents",
        [[], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
        fn _wi, _sr, message, _ctx ->
          case message do
            nil -> {:waiting, ["form", unquote(itr_form_encoded)], %{}}
            msg -> {:ok, msg["form_result"]}
          end
        end
      ]

      submit_step =
        [
          "submit",
          "Submit ITR Documents for OCR",
          [["form"], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
          fn inputs, step_results, _message, ctx ->
            form_result = Map.get(step_results, "form", %{})

            itr_record_id =
              Map.get(form_result, "itr_record_id") || Map.get(inputs, "itr_record_id")

            fail = fn reason ->
              reason = to_string(reason)
              workflow_log.("submit", "failed", %{"reason" => reason})
              notify_parent.(ctx)

              {:failed,
               %{
                 "status" => "failed",
                 "itr_record_id" => itr_record_id,
                 "reason" => reason,
                 "render_component" => failed_render.("ITR OCR Pull Failed", reason)
               }}
            end

            try do
              target = resolve_target.(%{"itr_record_id" => itr_record_id})
              attachments = target.itr.attachments || %{}
              pan = resolve_pan.(target.sp)

              cond do
                map_size(attachments) == 0 ->
                  fail.("No ITR documents uploaded — upload at least one PDF")

                is_nil(pan) ->
                  fail.(
                    "Verified PAN not found for #{target.sp.name} — complete PAN KYC (document number) first"
                  )

                true ->
                  case pull_api.call_api(%{"pan_number" => pan, "attachments" => attachments}) do
                    {:ok, response_body, api_attachments} ->
                      if pull_api.valid?(response_body) do
                        request_id = pull_api.request_id(response_body)

                        workflow_log.("submit", "submitted", %{
                          "request_id" => request_id,
                          "documents" => map_size(attachments)
                        })

                        {:ok,
                         %{
                           "status" => "ok",
                           "itr_record_id" => itr_record_id,
                           "request_id" => request_id,
                           "pan" => pan,
                           "render_component" =>
                             submitted_render.(request_id, pan, map_size(attachments))
                         }, %{add: api_attachments}}
                      else
                        fail.(
                          "Signzy accepted the request but returned no requestId: " <>
                            inspect(Map.get(response_body, "result") || response_body)
                        )
                      end

                    {:error, reason} when is_map(reason) ->
                      fail.(
                        Map.get(reason, "message") || inspect(reason)
                      )

                    {:error, reason} ->
                      fail.(inspect(reason))
                  end
              end
            rescue
              exception -> fail.(Exception.message(exception))
            end
          end
        ]

      poll_step =
        [
          "poll",
          "Retrieve and Save ITR Report",
          [
            ["submit"],
            fn inputs, step_results, _ctx ->
              child_mode?.(inputs) and get_in(step_results, ["submit", "status"]) == "ok"
            end
          ],
          fn inputs, step_results, _message, ctx ->
            submit_result = Map.get(step_results, "submit", %{})
            request_id = Map.get(submit_result, "request_id")
            itr_record_id = Map.get(submit_result, "itr_record_id") || Map.get(inputs, "itr_record_id")

            prior = Map.get(step_results, "poll") || %{}
            attempt = Map.get(prior, "attempt", 0)

            fail = fn reason ->
              reason = to_string(reason)
              workflow_log.("poll", "failed", %{"reason" => reason, "request_id" => request_id})
              notify_parent.(ctx)

              {:failed,
               %{
                 "status" => "failed",
                 "itr_record_id" => itr_record_id,
                 "request_id" => request_id,
                 "reason" => reason,
                 "render_component" => failed_render.("ITR OCR Report Failed", reason)
               }}
            end

            repark = fn status_message ->
              if attempt >= max_polls do
                fail.(
                  "Report not ready after #{attempt} polls (~#{div(attempt * poll_interval_seconds, 60)} min) — last status: #{status_message}"
                )
              else
                schedule_wakeup.(ctx, "poll", poll_interval_seconds)

                {:waiting, "message",
                 %{
                   "attempt" => attempt + 1,
                   "request_id" => request_id,
                   "last_status_message" => to_string(status_message || ""),
                   "render_component" => polling_render.(request_id, attempt + 1, status_message)
                 }}
              end
            end

            try do
              case fetch_api.call_api(request_id) do
                {:ok, %{"status" => "completed"} = status, audit_attachments} ->
                  {report_attachments, warnings} =
                    fetch_api.download_reports(
                      status["json_data_url"],
                      status["excel_data_url"]
                    )

                  if map_size(report_attachments) == 0 do
                    fail.(
                      "Report ready but downloads failed: #{Enum.join(warnings, "; ")}"
                    )
                  else
                    target = resolve_target.(%{"itr_record_id" => itr_record_id})
                    all_files = Map.merge(audit_attachments, report_attachments)

                    existing_udfd =
                      case target.itr.udfd do
                        udfd when is_map(udfd) -> udfd
                        _ -> %{}
                      end

                    itr_attrs = %{
                      "udfd" =>
                        Map.put(existing_udfd, "itr_ocr", %{
                          "request_id" => request_id,
                          "status" => "completed",
                          "status_message" => status["status_message"],
                          "completed_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
                          "warnings" => warnings
                        })
                    }

                    case DashWeb.Automation.ExecutorUtils.update(
                           ctx,
                           "sole_proprietorship_itr_and_financial",
                           target.itr,
                           itr_attrs,
                           %{},
                           %{"new_files" => all_files, "delete_files" => []}
                         ) do
                      {:ok, _saved} ->
                        workflow_log.("poll", "completed", %{
                          "request_id" => request_id,
                          "polls" => attempt,
                          "warnings" => warnings
                        })

                        notify_parent.(ctx)

                        {:completed,
                         %{
                           "status" => "completed",
                           "itr_record_id" => itr_record_id,
                           "request_id" => request_id,
                           "warnings" => warnings,
                           "render_component" => completed_render.(request_id, warnings)
                         }, %{add: all_files}}

                      other ->
                        fail.("Report downloaded but save failed: #{inspect(other)}")
                    end
                  end

                {:ok, %{"status" => "in_progress"} = status, _audit_attachments} ->
                  workflow_log.("poll", "in_progress", %{
                    "request_id" => request_id,
                    "attempt" => attempt + 1
                  })

                  repark.(status["status_message"])

                # Generic policy (ITR error docs pending): any 4xx is terminal —
                # client/auth problem, retrying the same requestId cannot fix it.
                {:error, %{"status_code" => sc} = reason} when sc in 400..499 ->
                  fail.(Map.get(reason, "message") || inspect(reason))

                # 5xx and transport blips are retryable within the poll cap.
                {:error, reason} ->
                  message =
                    (is_map(reason) && Map.get(reason, "message")) || inspect(reason)

                  workflow_log.("poll", "retryable_error", %{
                    "reason" => message,
                    "attempt" => attempt + 1
                  })

                  repark.("provider error: #{message}")
              end
            rescue
              exception -> fail.(Exception.message(exception))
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

      # Capped at 5 attempts (0..4).
      max_attempt = min(last_failed_attempt + 1, 4)

      child_embed = fn child_run_id, i ->
        [
          "live_component",
          %{
            module: DashWeb.WorkflowsLive.DagExecutorComponent,
            id: "itr-ocr-child-#{child_run_id}",
            workflow_run_id: child_run_id,
            orchestrator: Dash.Automation.Workflows.Orchestrator,
            workflow_name: "ITR OCR Pull — attempt #{i + 1}",
            mobile: true,
            presentation: :timeline,
            show_workflow_title: false,
            hide_step_numbers: true
          }
        ]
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
          "Process ITR Documents — Attempt #{i + 1}",
          gate,
          fn inputs, step_results, _message, ctx ->
            prior = Map.get(step_results, step_id) || %{}

            case Map.get(prior, "child_run_id") do
              nil ->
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
                       "render_component" =>
                         failed_render.(
                           "ITR OCR Pull",
                           "could not start child run: #{inspect(other)}"
                         )
                     }}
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

      [[form_step, submit_step, poll_step] ++ attempt_steps, %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.Automation.Workflows.Orchestrator
