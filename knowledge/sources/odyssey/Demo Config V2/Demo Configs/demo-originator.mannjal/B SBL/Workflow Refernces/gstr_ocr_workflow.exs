# FOS product workflow — upload via Product → Workflows with stub: "fos-gstr-ocr"
# Product ID: 5560461f-6d69-48c3-b8b7-e2ef6df625ab (see FOS/fos.exs)
#
# GSTR Analytics OCR workflow (sole proprietorship only).
#
# Cloned from the ITR OCR Pull workflow structure (itself cloned from GST
# extraction). Signzy's GSTR Analytics OCR product is asynchronous: submit the
# GSTR filing PDFs + GSTIN + a MMYYYY period range → requestId, then poll
# fetch-data until the consolidated GSTR raw data (gstr1/gstr2a/gstr2b/gstr3b)
# is ready. The data arrives INLINE (potentially megabytes) — it is captured
# only in the encrypted S3 response audit attachment; the workflow persists a
# bounded summary digest, never the payload.
#
# API calls go through:
#   Dash.Integrations.Signzy.GSTR.GstrOcrCreateRequestAPI — call_api/1 (creds,
#     tokenized file URLs, x-client-unique-id header, HTTP; stores
#     request/response as encrypted S3 attachments), request_id/1, valid?/1
#   Dash.Integrations.Signzy.GSTR.GstrFetchDataAPI — call_api/1 (classifies
#     "completed"/"in_progress"/"failed"; full payload stays in the S3 audit
#     attachment), summarize/1
#
# ONE workflow, ONE step list — parent/child variant (same shape as ITR OCR):
#
#   PARENT (no "child_of"): attempt_i chain, CAPPED AT 5 ATTEMPTS; attempt_i
#   spawns a CHILD run of THIS SAME workflow, parks on the child's +2s
#   terminal notification with a 300s dead-man's-switch self-poll.
#
#   CHILD ("child_of" set): single pass, no retries:
#     • form   — show the GST Return record in EDIT mode (gstin, period
#                dates, attachments). On submit, require a valid GSTIN, both
#                period dates, and ≥1 attachment (verified via DB reload).
#     • submit — GstrOcrCreateRequestAPI.call_api(gstin + MMYYYY period from
#                return_period_from/to + attachments) → requestId.
#     • poll   — parked self-waking step (60s wakeups, CAP 20 polls ≈ 20 min).
#                GstrFetchDataAPI.call_api(request_id):
#                  "in_progress"          → re-park (counts toward the cap)
#                  "completed"            → persist summary digest + audit
#                                           attachments onto the GST Return
#                                           record, {:completed, …}
#                  "failed" (200!)        → terminal — result.status FAILED and
#                                           OTP-expired analogs arrive as 200
#                  {:error, 4xx}          → terminal (bad requestId / auth)
#                  {:error, 5xx/transport} → re-park (counts toward the cap)
#   Any failure notifies the parent and returns {:failed, …}; retrying is the
#   parent's job, in a new child run.
#
# render_component audit cards on all automated steps.
# All automated steps emit :logger.info lines tagged [gstr-ocr].
#
# INPUT: create the run with:
#   %{"gst_return_id" => sole_proprietorship_gst_returns id}
#
# NOTE: this is a SCRIPT (.exs). It binds `workflow_config` and `orchestrator`
# at the top level for the workflow uploader to capture.
# Workflow stub for upload: "fos-gstr-ocr"

# ── GSTR filings form (5-arg form fn, evaluated by DagExecutorComponent) ───────
gstr_form_ast =
  quote do
    fn workflow_inputs, _step_results, _current_user, saved_item, ctx ->
      gstin_regex = ~r/^\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[0-9A-Z]$/

      attachment_count_of = fn
        att when is_map(att) -> map_size(att)
        att when is_list(att) -> length(att)
        _ -> 0
      end

      resolve_target = fn inputs ->
        id = Map.get(inputs, "gst_return_id")
        entity_type = Map.get(inputs, "entity_type", "sole_proprietorship")

        if id in [nil, ""] do
          raise "GSTR OCR workflow requires gst_return_id"
        end

        case entity_type do
          "company" ->
            gst_return = Dash.Companies.get_company_gst_return!(id) |> Dash.Repo.preload(:company_gst_analysis)
            gst = Dash.Companies.get_company_gst!(gst_return.company_gst_id)
            financial_info = Dash.Companies.get_company_financial_info!(gst.company_financial_info_id)
            entity = Dash.Companies.get_company!(financial_info.company_id)
            %{gst_return: gst_return, gst_return_id: gst_return.id, gst: gst, financial_info: financial_info, entity: entity, entity_type: entity_type}

          "partnership_firm" ->
            gst_return = Dash.PartnershipFirms.get_partnership_firm_gst_return!(id) |> Dash.Repo.preload(:partnership_firm_gst_analysis)
            gst = Dash.PartnershipFirms.get_partnership_firm_gst!(gst_return.partnership_firm_gst_id)
            financial_info = Dash.PartnershipFirms.get_partnership_firm_financial_info!(gst.partnership_firm_financial_info_id)
            entity = Dash.PartnershipFirms.get_partnership_firm!(financial_info.partnership_firm_id)
            %{gst_return: gst_return, gst_return_id: gst_return.id, gst: gst, financial_info: financial_info, entity: entity, entity_type: entity_type}

          _ ->
            gst_return = Dash.SoleProprietorships.get_sole_proprietorship_gst_return!(id) |> Dash.Repo.preload(:sole_proprietorship_gst_analysis)
            gst = Dash.SoleProprietorships.get_sole_proprietorship_gst!(gst_return.sole_proprietorship_gst_id)
            financial_info = Dash.SoleProprietorships.get_sole_proprietorship_financial_info!(gst.sole_proprietorship_financial_info_id)
            entity = Dash.SoleProprietorships.get_sole_proprietorship!(financial_info.sole_proprietorship_id)
            %{gst_return: gst_return, gst_return_id: gst_return.id, gst: gst, financial_info: financial_info, entity: entity, entity_type: "sole_proprietorship"}
        end
      end

      form_layout_of = fn entity_type ->
        module = case entity_type do
          "company" -> Dash.Companies.CompanyFinancialInfo.CompanyGST.CompanyGSTReturn
          "partnership_firm" -> Dash.PartnershipFirms.PartnershipFirmFinancialInfo.PartnershipFirmGST.PartnershipFirmGSTReturn
          _ -> Dash.SoleProprietorships.SoleProprietorshipFinancialInfo.SoleProprietorshipGST.SoleProprietorshipGSTReturn
        end

        module.default_layout()
        |> Enum.filter(fn [field | _] ->
          field in ["gstin", "return_period_from", "return_period_to", "attachments"]
        end)
        |> Enum.map(fn
          ["attachments", _, t] -> ["attachments", "GSTR Filings (PDF)", t]
          x -> x
        end)
      end

      render_form = fn target, gst_return ->
        application =
          case Map.get(ctx, :application) do
            app when is_struct(app) ->
              Dash.Repo.preload(app, product: :application_requirements)

            _ ->
              Dash.Applications.get_application!(target.entity.application_id)
              |> Dash.Repo.preload(product: :application_requirements)
          end

        base_assigns = %{
            module: case target.entity_type do
              "company" -> DashWeb.Company.CompanyGSTReturnLive.FormComponent
              "partnership_firm" -> DashWeb.PartnershipFirm.PartnershipFirmGSTReturnLive.FormComponent
              _ -> DashWeb.SoleProprietorship.SoleProprietorshipGSTReturnLive.FormComponent
            end,
            id: gst_return.id || :new,
            action: if(gst_return.id, do: :edit, else: :new),
            application_id: application.id,
            product_id: application.product_id,
            user_layout: form_layout_of.(target.entity_type),
            udf: []
          }

        entity_assigns = case target.entity_type do
          "company" -> %{company_gst_return: gst_return, company_gst_id: target.gst.id, company_financial_info_id: target.financial_info.id, company_id: target.entity.id, company_name: target.entity.name}
          "partnership_firm" -> %{partnership_firm_gst_return: gst_return, partnership_firm_gst_id: target.gst.id, partnership_firm_financial_info_id: target.financial_info.id, partnership_firm_id: target.entity.id, partnership_firm_name: target.entity.name}
          _ -> %{sole_proprietorship_gst_return: gst_return, sole_proprietorship_gst_id: target.gst.id, sole_proprietorship_financial_info_id: target.financial_info.id, sole_proprietorship_id: target.entity.id, sole_proprietorship_name: target.entity.name}
        end

        ["live_component", Map.merge(base_assigns, entity_assigns)]
      end

      target = resolve_target.(workflow_inputs)

      case saved_item do
        nil ->
          {:waiting, render_form.(target, target.gst_return), %{}}

        %{} = item ->
          item_id = Map.get(item, :id) || Map.get(item, "id") || target.gst_return_id

          db_return =
            try do
              case target.entity_type do
                "company" -> Dash.Companies.get_company_gst_return!(item_id) |> Dash.Repo.preload(:company_gst_analysis)
                "partnership_firm" -> Dash.PartnershipFirms.get_partnership_firm_gst_return!(item_id) |> Dash.Repo.preload(:partnership_firm_gst_analysis)
                _ -> Dash.SoleProprietorships.get_sole_proprietorship_gst_return!(item_id) |> Dash.Repo.preload(:sole_proprietorship_gst_analysis)
              end
            rescue
              _ -> nil
            end

          gstin = to_string((db_return && db_return.gstin) || "") |> String.trim() |> String.upcase()
          period_from = db_return && db_return.return_period_from
          period_to = db_return && db_return.return_period_to

          db_attachments = (db_return && (db_return.attachments || %{})) || %{}

          if Regex.match?(gstin_regex, gstin) and not is_nil(period_from) and
               not is_nil(period_to) and attachment_count_of.(db_attachments) > 0 do
            {:completed,
             %{
               "gst_return_id" => (db_return && db_return.id) || item_id,
               "gstin" => gstin,
               "attachment_count" => attachment_count_of.(db_attachments)
             }}
          else
            {:waiting, render_form.(target, db_return || target.gst_return), %{}}
          end
      end
    end
  end

gstr_form_encoded = gstr_form_ast |> :erlang.term_to_binary() |> Base.encode64()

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

      create_api = Dash.Integrations.Signzy.GSTR.GstrOcrCreateRequestAPI
      fetch_api = Dash.Integrations.Signzy.GSTR.GstrFetchDataAPI

      # Poll pacing: 60s between polls, at most 20 polls per child run.
      poll_interval_seconds = 60
      max_polls = 20

      # ── Entity resolve ─────────────────────────────────────────────────────
      resolve_target = fn inputs ->
        id = Map.get(inputs, "gst_return_id")
        case Map.get(inputs, "entity_type", "sole_proprietorship") do
          "company" ->
            gst_return = Dash.Companies.get_company_gst_return!(id) |> Dash.Repo.preload(:company_gst_analysis)
            gst = Dash.Companies.get_company_gst!(gst_return.company_gst_id)
            financial_info = Dash.Companies.get_company_financial_info!(gst.company_financial_info_id)
            entity = Dash.Companies.get_company!(financial_info.company_id)
            %{gst_return: gst_return, gst_return_id: gst_return.id, gst: gst, financial_info: financial_info, entity: entity, entity_type: "company"}

          "partnership_firm" ->
            gst_return = Dash.PartnershipFirms.get_partnership_firm_gst_return!(id) |> Dash.Repo.preload(:partnership_firm_gst_analysis)
            gst = Dash.PartnershipFirms.get_partnership_firm_gst!(gst_return.partnership_firm_gst_id)
            financial_info = Dash.PartnershipFirms.get_partnership_firm_financial_info!(gst.partnership_firm_financial_info_id)
            entity = Dash.PartnershipFirms.get_partnership_firm!(financial_info.partnership_firm_id)
            %{gst_return: gst_return, gst_return_id: gst_return.id, gst: gst, financial_info: financial_info, entity: entity, entity_type: "partnership_firm"}

          _ ->
            gst_return = Dash.SoleProprietorships.get_sole_proprietorship_gst_return!(id) |> Dash.Repo.preload(:sole_proprietorship_gst_analysis)
            gst = Dash.SoleProprietorships.get_sole_proprietorship_gst!(gst_return.sole_proprietorship_gst_id)
            financial_info = Dash.SoleProprietorships.get_sole_proprietorship_financial_info!(gst.sole_proprietorship_financial_info_id)
            entity = Dash.SoleProprietorships.get_sole_proprietorship!(financial_info.sole_proprietorship_id)
            %{gst_return: gst_return, gst_return_id: gst_return.id, gst: gst, financial_info: financial_info, entity: entity, entity_type: "sole_proprietorship"}
        end
      end

      # %Date{} → "MMYYYY" (Signzy's period format).
      mmyyyy = fn
        %Date{} = d -> String.pad_leading("#{d.month}", 2, "0") <> "#{d.year}"
        _ -> nil
      end

      # ── Step audit (UI cards + server logs) ────────────────────────────────
      workflow_log = fn step_id, event, details ->
        try do
          detail_str =
            (details || %{})
            |> Enum.map(fn {k, v} -> "#{k}=#{inspect(v)}" end)
            |> Enum.join(" ")

          :logger.info("[gstr-ocr] #{step_id} #{event} #{detail_str}")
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

      submitted_render = fn request_id, gstin, period, attachment_count ->
        [
          "list",
          [
            "GSTR Analytics OCR — Submitted",
            [
              ["HTTP", "Yes — POST /api/v3/gstr-analytics/create-ocr-request"],
              ["GSTIN", gstin || "—"],
              ["Period", period || "—"],
              ["Documents submitted", to_string(attachment_count)],
              ["Request ID", request_id || "—"],
              ["Status", "Submitted — data generation in progress"]
            ]
          ]
        ]
      end

      polling_render = fn request_id, attempt, status_message ->
        [
          "list",
          [
            "GSTR Data — Generating",
            [
              ["Request ID", request_id || "—"],
              ["Polls so far", "#{attempt}/#{max_polls}"],
              ["Provider message", status_message || "—"],
              ["Next check", "in #{poll_interval_seconds}s"]
            ]
          ]
        ]
      end

      completed_render = fn summary ->
        summary = summary || %{}
        months = Map.get(summary, "months_covered") || %{}

        section_rows =
          Enum.map(months, fn {section, count} ->
            [String.upcase(section), "#{count} month(s)"]
          end)

        [
          "list",
          [
            "GSTR Data — Saved",
            [
              ["Status", "Completed / Saved"],
              ["Request ID", Map.get(summary, "request_id") || "—"],
              ["GSTIN", Map.get(summary, "gstin") || "—"],
              ["Sections", Enum.join(Map.get(summary, "sections_present") || [], ", ")],
              ["Raw data stored", "Yes (encrypted S3 response attachment)"]
            ] ++ section_rows
          ]
        ]
      end

      # ── Child steps (single pass, no retries — the parent respawns) ────────
      form_step = [
        "form",
        "Review GSTR Filing Documents",
        [[], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
        fn _wi, _sr, message, _ctx ->
          case message do
            nil -> {:waiting, ["form", unquote(gstr_form_encoded)], %{}}
            msg -> {:ok, msg["form_result"]}
          end
        end
      ]

      submit_step =
        [
          "submit",
          "Submit GSTR Documents for OCR",
          [["form"], fn inputs, _sr, _ctx -> child_mode?.(inputs) end],
          fn inputs, step_results, _message, ctx ->
            form_result = Map.get(step_results, "form", %{})

            gst_return_id =
              Map.get(form_result, "gst_return_id") || Map.get(inputs, "gst_return_id")

            fail = fn reason ->
              reason = to_string(reason)
              workflow_log.("submit", "failed", %{"reason" => reason})
              notify_parent.(ctx)

              {:failed,
               %{
                 "status" => "failed",
                 "gst_return_id" => gst_return_id,
                 "reason" => reason,
                 "render_component" => failed_render.("GSTR OCR Submit Failed", reason)
               }}
            end

            try do
              target = resolve_target.(%{"gst_return_id" => gst_return_id, "entity_type" => Map.get(inputs, "entity_type")})
              gst_return = target.gst_return
              attachments = gst_return.attachments || %{}
              from_date = mmyyyy.(gst_return.return_period_from)
              to_date = mmyyyy.(gst_return.return_period_to)

              cond do
                map_size(attachments) == 0 ->
                  fail.("No GSTR documents uploaded — upload at least one PDF")

                is_nil(from_date) or is_nil(to_date) ->
                  fail.("Return period (from/to) must be set on the GST Return record")

                true ->
                  case create_api.call_api(%{
                         "gstin" => to_string(gst_return.gstin || ""),
                         "from_date" => from_date,
                         "to_date" => to_date,
                         "attachments" => attachments
                       }) do
                    {:ok, response_body, api_attachments} ->
                      if create_api.valid?(response_body) do
                        request_id = create_api.request_id(response_body)

                        workflow_log.("submit", "submitted", %{
                          "request_id" => request_id,
                          "gstin" => gst_return.gstin,
                          "documents" => map_size(attachments)
                        })

                        {:ok,
                         %{
                           "status" => "ok",
                           "gst_return_id" => gst_return_id,
                           "request_id" => request_id,
                           "gstin" => gst_return.gstin,
                           "period" => "#{from_date} → #{to_date}",
                           "render_component" =>
                             submitted_render.(
                               request_id,
                               gst_return.gstin,
                               "#{from_date} → #{to_date}",
                               map_size(attachments)
                             )
                         }, %{add: api_attachments}}
                      else
                        fail.(
                          "Signzy accepted the request but returned no requestId: " <>
                            inspect(Map.get(response_body, "result") || response_body)
                        )
                      end

                    {:error, reason} when is_map(reason) ->
                      fail.(Map.get(reason, "message") || inspect(reason))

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
          "Retrieve and Save GSTR Analysis",
          [
            ["submit"],
            fn inputs, step_results, _ctx ->
              child_mode?.(inputs) and get_in(step_results, ["submit", "status"]) == "ok"
            end
          ],
          fn inputs, step_results, _message, ctx ->
            submit_result = Map.get(step_results, "submit", %{})
            request_id = Map.get(submit_result, "request_id")

            gst_return_id =
              Map.get(submit_result, "gst_return_id") || Map.get(inputs, "gst_return_id")

            prior = Map.get(step_results, "poll") || %{}
            attempt = Map.get(prior, "attempt", 0)

            fail = fn reason ->
              reason = to_string(reason)
              workflow_log.("poll", "failed", %{"reason" => reason, "request_id" => request_id})
              notify_parent.(ctx)

              {:failed,
               %{
                 "status" => "failed",
                 "gst_return_id" => gst_return_id,
                 "request_id" => request_id,
                 "reason" => reason,
                 "render_component" => failed_render.("GSTR Data Failed", reason)
               }}
            end

            repark = fn status_message ->
              if attempt >= max_polls do
                fail.(
                  "Data not ready after #{attempt} polls (~#{div(attempt * poll_interval_seconds, 60)} min) — last status: #{status_message}"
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
                {:ok, %{"status" => "completed", "summary" => summary, "parsed" => parsed}, audit_attachments} ->
              target = resolve_target.(%{"gst_return_id" => gst_return_id, "entity_type" => Map.get(inputs, "entity_type")})

                  analysis_attrs =
                    parsed
                    |> Map.take(["average_sales", "turnover", "purchases", "net_gst_liability"])

                  analysis_result =
                    analysis = case target.entity_type do
                      "company" -> target.gst_return.company_gst_analysis
                      "partnership_firm" -> target.gst_return.partnership_firm_gst_analysis
                      _ -> target.gst_return.sole_proprietorship_gst_analysis
                    end

                    {analysis_entity, analysis_fk} = case target.entity_type do
                      "company" -> {"company_gst_analysis", "company_gst_return_id"}
                      "partnership_firm" -> {"partnership_firm_gst_analysis", "partnership_firm_gst_return_id"}
                      _ -> {"sole_proprietorship_gst_analysis", "sole_proprietorship_gst_return_id"}
                    end

                    case analysis do
                      %{} = analysis ->
                        DashWeb.Automation.ExecutorUtils.update(
                          ctx,
                          analysis_entity,
                          analysis,
                          analysis_attrs
                        )

                      nil ->
                        DashWeb.Automation.ExecutorUtils.create(
                          ctx,
                          analysis_entity,
                          Map.put(analysis_attrs, analysis_fk, gst_return_id)
                        )
                    end

                  return_entity = case target.entity_type do
                    "company" -> "company_gst_return"
                    "partnership_firm" -> "partnership_firm_gst_return"
                    _ -> "sole_proprietorship_gst_return"
                  end

                  case DashWeb.Automation.ExecutorUtils.update(
                         ctx,
                         return_entity,
                         target.gst_return,
                         %{},
                         %{},
                         %{"new_files" => audit_attachments, "delete_files" => []}
                       ) do
                    {:ok, _saved} ->
                      case analysis_result do
                        {:ok, _} ->
                          workflow_log.("poll", "completed", %{
                            "request_id" => request_id,
                            "polls" => attempt,
                            "sections" => Map.get(summary || %{}, "sections_present")
                          })

                          notify_parent.(ctx)

                          {:completed,
                           %{
                             "status" => "completed",
                             "gst_return_id" => gst_return_id,
                             "request_id" => request_id,
                             "summary" => summary,
                             "parsed" => parsed,
                             "render_component" => completed_render.(summary)
                           }, %{add: audit_attachments}}

                        other ->
                          fail.("Parsed GST data save failed: #{inspect(other)}")
                      end

                    other ->
                      fail.("Data ready but save failed: #{inspect(other)}")
                  end

                {:ok, %{"status" => "in_progress"} = status, _audit_attachments} ->
                  workflow_log.("poll", "in_progress", %{
                    "request_id" => request_id,
                    "attempt" => attempt + 1
                  })

                  repark.(status["status_message"])

                # Terminal-as-200: result.status FAILED / OTP-expired analogs.
                {:ok, %{"status" => "failed"} = status, _audit_attachments} ->
                  fail.("Signzy reported failure: #{status["status_message"]}")

                # Generic policy: any 4xx is terminal — client/auth problem,
                # retrying the same requestId cannot fix it.
                {:error, %{"status_code" => sc} = reason} when sc in 400..499 ->
                  fail.(Map.get(reason, "message") || inspect(reason))

                # 5xx and transport blips are retryable within the poll cap.
                {:error, reason} ->
                  message = (is_map(reason) && Map.get(reason, "message")) || inspect(reason)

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
            id: "gstr-ocr-child-#{child_run_id}",
            workflow_run_id: child_run_id,
            orchestrator: Dash.Automation.Workflows.Orchestrator,
            workflow_name: "GSTR Analytics OCR — attempt #{i + 1}",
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
          "Process GSTR Filings — Attempt #{i + 1}",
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
                           "GSTR Analytics OCR",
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
