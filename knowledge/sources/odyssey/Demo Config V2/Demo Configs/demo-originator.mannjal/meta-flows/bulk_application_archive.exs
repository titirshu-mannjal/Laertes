# MetaFlow: archive applications listed in a CSV packaged inside a ZIP.
#
# Required CSV column:
#   originator_application_id
#
# The batch is validated before an interactive Approve/Reject action appears.
# The selected product scopes the lookup. Approval archives only applications resolved
# by originator_application_id inside that product. Rejection changes nothing.

products = %{
  "HF Testing" => "43e07f33-6fc5-4806-ac0d-f72f9c5a6c23",
  "Muthoot Testing" => "9b8fdd61-8207-461a-9355-1b00a3c2bbd6"
}

inputs = [
  [
    :form,
    "archive_batch",
    "Archive applications",
    [
      ["product", "Target product", ["options", Map.keys(products)]],
      ["files", "Archive application ZIP", "files"]
    ]
  ]
]

roles = [
  ["viewer", ["view"]],
  ["operator", ["view", "create", "edit", "pause", "resume", "cancel", "retry"]]
]

handlers = [
  [
    "status",
    quote do
      fn %{"meta_flow_run" => run, "workflow_state" => state} ->
        {:response, %{"status" => run["status"], "workflow_status" => state["status"]}}
      end
    end
  ],
  [
    "result",
    quote do
      fn %{"meta_flow_run" => run, "workflow_state" => state} ->
        if run["status"] in ["COMPLETED", "EXECUTION_FAILED"] do
          {:response,
           get_in(state, ["steps", "summarize_archive", "result"]) ||
             get_in(state, ["steps", "approval_gate", "result"]) ||
             get_in(state, ["steps", "inspect_batch", "result"])}
        else
          {:pending, %{"status" => run["status"]}}
        end
      end
    end
  ]
]

approval_form_ast =
  quote do
    fn _inputs, step_results, current_user, saved_item, ctx ->
      workflow_run = Dash.MetaFlows.WorkflowStorage.get_workflow_run(ctx.run_id)
      run = Dash.MetaFlows.get_meta_flow_run!(workflow_run.meta_flow_run_id)
      allowed? = Dash.MetaFlows.user_can_meta_flow?(current_user, run.meta_flow_id, :edit)
      inspection = Map.fetch!(step_results, "inspect_batch")

      if allowed? and is_map(saved_item) and saved_item["decision"] in ["Approve", "Reject"] do
        {:completed,
         %{
           "decision" => saved_item["decision"],
           "reviewed_by" => current_user.id,
           "reviewed_at" => DateTime.utc_now() |> DateTime.to_iso8601()
         }}
      else
        actions =
          if allowed? do
            Enum.map(
              [{"Approve archive", "Approve"}, {"Reject archive", "Reject"}],
              fn {label, decision} ->
                [
                  "live_component",
                  %{
                    module: DashWeb.Components.ActionButtonComponent,
                    id: "archive-approval-#{ctx.run_id}-#{decision}",
                    label: label,
                    data: %{"decision" => decision},
                    fun: fn data, _application, _user -> {:saved, data} end
                  }
                ]
              end
            )
          else
            [["text", "A user with permission to edit MetaFlow runs must review this batch."]]
          end

        {:waiting,
         [
           "layout",
           "Review applications to archive",
           [
             "multi",
             [
               [
                 "list",
                 [
                   "Archive summary",
                   [
                     ["Product", inspection["product"]],
                     ["CSV rows", inspection["total"]],
                     ["Ready to archive", inspection["ready"]],
                     ["Already archived", inspection["already_archived"]]
                   ]
                 ]
               ],
               [
                 "text",
                 "Approve archives the validated applications. Reject makes no changes."
               ]
             ] ++ actions
           ]
         ]}
      end
    end
  end

approval_form_encoded = approval_form_ast |> :erlang.term_to_binary() |> Base.encode64()

dag_executor_config_fn_ast =
  quote do
    fn _workflow_inputs, _workflow_state, _application ->
      products = unquote(Macro.escape(products))
      required_columns = ["originator_application_id"]

      list = fn title, rows -> ["list", [title, rows]] end

      render_inspection = fn result ->
        list.("Archive application batch", [
          ["Product", Map.get(result, "product") || "n/a"],
          ["ZIP", Map.get(result, "zip") || "n/a"],
          ["CSV", Map.get(result, "csv") || "n/a"],
          ["CSV rows", Map.get(result, "total", 0)],
          ["Ready to archive", Map.get(result, "ready", 0)],
          ["Already archived", Map.get(result, "already_archived", 0)],
          ["Invalid", Map.get(result, "invalid", 0)],
          ["Error", Map.get(result, "error") || ""]
        ])
      end

      render_summary = fn result ->
        list.("Archive result", [
          ["Decision", Map.get(result, "decision") || "n/a"],
          ["Validated", Map.get(result, "total", 0)],
          ["Archived", Map.get(result, "archived", 0)],
          ["Already archived", Map.get(result, "already_archived", 0)],
          ["Error", Map.get(result, "error") || ""]
        ])
      end

      steps = [
        [
          "inspect_batch",
          "Inspect applications to archive",
          [[]],
          fn wi, _step_results, _message, ctx ->
            try do
              selected_product = get_in(wi, ["archive_batch", "product"])
              target_product_id = Map.get(products, selected_product)

              result =
                cond do
                  is_nil(target_product_id) ->
                    {:error, %{"error" => "select a configured target product"}}

                  true ->
                    case Dash.MetaFlows.Extensions.ZipPackage.inspect(wi,
                         run_id: ctx.run_id,
                         zip_path: ["archive_batch", "files"],
                         extract_dir: "archive-applications"
                       ) do
                    {:ok, package} ->
                      try do
                        csv_files =
                          package
                          |> Map.get("files", [])
                          |> Enum.filter(fn file ->
                            filename = file["filename"] || ""
                            basename = Path.basename(filename)

                            String.downcase(Path.extname(filename)) == ".csv" and
                              not String.starts_with?(basename, ".") and
                              "__MACOSX" not in Path.split(filename)
                          end)

                        case csv_files do
                          [csv_file] ->
                            parsed =
                              csv_file["path"]
                              |> File.read!()
                              |> NimbleCSV.RFC4180.parse_string(skip_headers: false)

                            case parsed do
                              [header | data_rows] ->
                                header =
                                  header
                                  |> Enum.with_index()
                                  |> Enum.map(fn {value, index} ->
                                    value = String.trim(value)
                                    if index == 0, do: String.trim_leading(value, "\uFEFF"), else: value
                                  end)

                                missing = required_columns -- header

                                if missing != [] do
                                  {:error,
                                   %{
                                     "error" => "CSV is missing required columns: #{Enum.join(missing, ", ")}"
                                   }}
                                else
                                  rows =
                                    data_rows
                                    |> Enum.reject(&Enum.all?(&1, fn value -> String.trim(value) == "" end))
                                    |> Enum.with_index(2)
                                    |> Enum.map(fn {values, row_number} ->
                                      values = values ++ List.duplicate("", max(length(header) - length(values), 0))

                                      row =
                                        header
                                        |> Enum.zip(values)
                                        |> Map.new(fn {key, value} -> {key, String.trim(value)} end)

                                      Map.put(row, "row_number", row_number)
                                    end)

                                  frequencies =
                                    rows
                                    |> Enum.map(& &1["originator_application_id"])
                                    |> Enum.frequencies()

                                  checked =
                                    Enum.map(rows, fn row ->
                                      originator_application_id = row["originator_application_id"]

                                      cond do
                                        originator_application_id == "" ->
                                          Map.merge(row, %{
                                            "status" => "invalid",
                                            "error" => "originator_application_id is blank"
                                          })

                                        Map.get(frequencies, originator_application_id, 0) > 1 ->
                                          Map.merge(row, %{
                                            "status" => "invalid",
                                            "error" => "duplicate originator_application_id in CSV"
                                          })

                                        true ->
                                          case Dash.Repo.get_by(Dash.Applications.Application,
                                                 product_id: target_product_id,
                                                 lender_unique_id: originator_application_id
                                               ) do
                                            nil ->
                                              Map.merge(row, %{
                                                "status" => "invalid",
                                                "error" =>
                                                  "originator application ID was not found in the selected product"
                                              })

                                            application ->
                                              cond do
                                                application.archived == true ->
                                                  row
                                                  |> Map.put("application_id", application.id)
                                                  |> Map.put("status", "already_archived")

                                                true ->
                                                  row
                                                  |> Map.put("application_id", application.id)
                                                  |> Map.put("status", "ready")
                                              end
                                          end
                                      end
                                    end)

                                  invalid = Enum.filter(checked, &(&1["status"] == "invalid"))

                                  summary = %{
                                    "status" => if(invalid == [], do: "ready", else: "failed"),
                                    "product" => selected_product,
                                    "product_id" => target_product_id,
                                    "zip" => get_in(package, ["zip", "filename"]),
                                    "csv" => csv_file["filename"],
                                    "total" => length(checked),
                                    "ready" => Enum.count(checked, &(&1["status"] == "ready")),
                                    "already_archived" =>
                                      Enum.count(checked, &(&1["status"] == "already_archived")),
                                    "invalid" => length(invalid),
                                    "rows" => checked
                                  }

                                  if invalid == [] do
                                    {:ok, summary}
                                  else
                                    {:error,
                                     Map.put(
                                       summary,
                                       "error",
                                       "batch contains invalid or mismatched applications"
                                     )}
                                  end
                                end

                              [] ->
                                {:error, %{"error" => "CSV is empty"}}
                            end

                          [] ->
                            {:error, %{"error" => "ZIP does not contain a CSV file"}}

                          _many ->
                            {:error, %{"error" => "ZIP must contain exactly one CSV file"}}
                        end
                      after
                        Dash.MetaFlows.Extensions.Extractor.cleanup_workspace(package)
                      end

                    {:error, reason} ->
                      {:error, %{"error" => inspect(reason)}}
                    end
                end

              case result do
                {:ok, summary} ->
                  {:ok, Map.put(summary, "render_component", render_inspection.(summary))}

                {:error, reason} ->
                  summary =
                    reason
                    |> Map.put_new("product", selected_product)
                    |> Map.put_new("total", 0)
                    |> Map.put_new("ready", 0)
                    |> Map.put_new("already_archived", 0)
                    |> Map.put_new("invalid", 0)

                  {:error, Map.put(summary, "render_component", render_inspection.(summary))}
              end
            rescue
              error ->
                summary = %{
                  "status" => "failed",
                  "product" => get_in(wi, ["archive_batch", "product"]),
                  "error" => Exception.message(error),
                  "total" => 0,
                  "ready" => 0,
                  "already_archived" => 0,
                  "invalid" => 0
                }

                {:error, Map.put(summary, "render_component", render_inspection.(summary))}
            end
          end
        ],
        [
          "approval_gate",
          "Review and archive applications",
          [["inspect_batch"]],
          fn _wi, step_results, message, ctx ->
            try do
              inspection = Map.fetch!(step_results, "inspect_batch")
              decision = if is_map(message), do: Map.get(message, "form_result"), else: nil

              cond do
                inspection["invalid"] > 0 ->
                  {:error, %{"status" => "failed", "error" => inspection["error"]}}

              is_map(decision) and decision["decision"] in ["Approve", "Reject"] ->
                reviewer = Dash.Accounts.get_user!(Map.fetch!(decision, "reviewed_by"))
                workflow_run = Dash.MetaFlows.WorkflowStorage.get_workflow_run(ctx.run_id)
                run = Dash.MetaFlows.get_meta_flow_run!(workflow_run.meta_flow_run_id)

                if Dash.MetaFlows.user_can_meta_flow?(reviewer, run.meta_flow_id, :edit) do
                  if decision["decision"] == "Reject" do
                    {:ok,
                     Map.merge(decision, %{
                       "archived" => 0,
                       "already_archived" => inspection["already_archived"]
                     })}
                  else
                    result =
                      Dash.Repo.transaction(fn ->
                        inspection["rows"]
                        |> Enum.filter(&(&1["status"] == "ready"))
                        |> Enum.map(fn row ->
                          application = Dash.Applications.get_application!(row["application_id"])

                          cond do
                            application.product_id != inspection["product_id"] ->
                              Dash.Repo.rollback("application product changed after approval preview")

                            application.lender_unique_id != row["originator_application_id"] ->
                              Dash.Repo.rollback(
                                "originator application ID changed after approval preview"
                              )

                            application.archived == true ->
                              {:already_archived, application.id}

                            true ->
                              case Dash.NetworkUtils.update_version(
                                     fn product ->
                                       application
                                       |> Dash.Applications.change_application(%{
                                         "archived" => true,
                                         "version" => product.version
                                       })
                                       |> Dash.Applications.update_application()
                                     end,
                                     inspection["product_id"],
                                     :application_only
                                   ) do
                                {:ok, updated} -> {:archived, updated.id}
                                other -> Dash.Repo.rollback(other)
                              end
                          end
                        end)
                      end)

                    case result do
                      {:ok, outcomes} ->
                        {:ok,
                         Map.merge(decision, %{
                           "archived" => Enum.count(outcomes, &match?({:archived, _}, &1)),
                           "already_archived" =>
                             inspection["already_archived"] +
                               Enum.count(outcomes, &match?({:already_archived, _}, &1))
                         })}

                      {:error, reason} ->
                        {:error,
                         Map.merge(decision, %{
                           "status" => "failed",
                           "error" => inspect(reason),
                           "archived" => 0
                         })}
                    end
                  end
                else
                  {:waiting, ["form", unquote(approval_form_encoded)], %{"status" => "waiting"}}
                end

                true ->
                  {:waiting, ["form", unquote(approval_form_encoded)], %{"status" => "waiting"}}
              end
            rescue
              error ->
                {:error, %{"status" => "failed", "error" => Exception.message(error)}}
            end
          end
        ],
        [
          "summarize_archive",
          "Summarize archive result",
          [["approval_gate"]],
          fn _wi, step_results, _message, _ctx ->
            inspection = Map.fetch!(step_results, "inspect_batch")
            approval = Map.fetch!(step_results, "approval_gate")

            summary = %{
              "status" => "completed",
              "decision" => approval["decision"],
              "product" => inspection["product"],
              "product_id" => inspection["product_id"],
              "total" => inspection["total"],
              "archived" => approval["archived"] || 0,
              "already_archived" => approval["already_archived"] || 0
            }

            {:ok, Map.put(summary, "render_component", render_summary.(summary))}
          end
        ]
      ]

      [steps, %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.MetaFlows.Orchestrator
