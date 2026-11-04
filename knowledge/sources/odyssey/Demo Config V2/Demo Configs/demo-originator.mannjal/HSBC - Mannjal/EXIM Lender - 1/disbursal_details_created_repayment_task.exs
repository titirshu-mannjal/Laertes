# Event name: DISBURSAL_DETAILS_CREATED
# Purpose: After a disbursal row is saved, create the Create Repayments task for the linked invoice.
# Invoice id resolution (first match wins): saved row / udfd, task_id → Task.stub, info.task stub,
# info.inner_id suffix …-inv-<invoice_id>, or exactly one record_disbursal_for_invoice_* task on this stage.

alias Dash.Applications.{AssignmentManager, Task}
alias Dash.Repo
import Ecto.Query

application = info.application
disbursal = info.item || %{}

application_id =
  info.application_id ||
    Map.get(application, :id) ||
    Map.get(application, "id")

udfd = Map.get(disbursal, :udfd) || Map.get(disbursal, "udfd") || %{}

invoice_id_from_record =
  Map.get(disbursal, :invoice_id) ||
    Map.get(disbursal, "invoice_id") ||
    (if is_map(udfd) do
       Map.get(udfd, :linked_invoice_id) ||
         Map.get(udfd, "linked_invoice_id") ||
         Map.get(udfd, :invoice_id) ||
         Map.get(udfd, "invoice_id")
     end)

stage_name = "Invoice Processing"

invoice_id_from_task_id =
  case Map.get(info, :task_id) || Map.get(info, "task_id") ||
         Map.get(info, :current_task_id) ||
         Map.get(info, "current_task_id") do
    nil ->
      nil

    tid ->
      case Repo.get(Task, tid) do
        %{stub: stub} when is_binary(stub) ->
          case stub do
            "record_disbursal_for_invoice_" <> rest -> String.trim(rest)
            _ -> nil
          end

        _ ->
          nil
      end
  end

invoice_id_from_info_task =
  case Map.get(info, :task) || Map.get(info, "task") do
    %{stub: stub} when is_binary(stub) ->
      case stub do
        "record_disbursal_for_invoice_" <> rest -> String.trim(rest)
        _ -> nil
      end

    task when is_map(task) ->
      stub = Map.get(task, :stub) || Map.get(task, "stub")

      case stub do
        s when is_binary(s) ->
          case s do
            "record_disbursal_for_invoice_" <> rest -> String.trim(rest)
            _ -> nil
          end

        _ ->
          nil
      end

    _ ->
      nil
  end

invoice_id_from_inner_id =
  case Map.get(info, :inner_id) || Map.get(info, "inner_id") do
    inner when is_binary(inner) ->
      case String.split(inner, "-inv-", parts: 2) do
        [_, inv] -> String.trim(inv)
        _ -> nil
      end

    _ ->
      nil
  end

invoice_id_from_lone_disbursement_stub =
  if is_nil(application_id) do
    nil
  else
    # Record Disbursement tasks use stub record_disbursal_for_invoice_* (stage may vary by product).
    stubs =
      Repo.all(
        from t in Task,
          where: t.application_id == ^application_id,
          select: t.stub
      )
      |> Enum.filter(&String.starts_with?(&1, "record_disbursal_for_invoice_"))
      |> Enum.map(&String.replace(&1, "record_disbursal_for_invoice_", ""))

    case stubs do
      [one] -> one
      _ -> nil
    end
  end

# Exactly one invoice has a Record Disbursement task but no Create Repayments task yet (pipeline state).
invoice_id_from_single_pending_pipeline =
  if is_nil(application_id) do
    nil
  else
    invoices =
      Map.get(application, :invoices) ||
        Map.get(application, "invoices") ||
        []

    ids =
      invoices
      |> Enum.map(fn inv ->
        to_string(Map.get(inv, :id) || Map.get(inv, "id") || "")
      end)
      |> Enum.reject(&(&1 == ""))

    candidates =
      Enum.filter(ids, fn inv_id ->
        has_disb =
          not is_nil(
            Repo.get_by(Task,
              application_id: application_id,
              stub: "record_disbursal_for_invoice_#{inv_id}"
            )
          )

        no_rep =
          is_nil(
            Repo.get_by(Task,
              application_id: application_id,
              stage_name: stage_name,
              stub: "create_repayments_for_invoice_#{inv_id}"
            )
          )

        has_disb and no_rep
      end)

    case candidates do
      [one] -> one
      _ -> nil
    end
  end

invoice_id_raw =
  invoice_id_from_record ||
    invoice_id_from_task_id ||
    invoice_id_from_info_task ||
    invoice_id_from_inner_id ||
    invoice_id_from_lone_disbursement_stub ||
    invoice_id_from_single_pending_pipeline

if is_nil(application_id) or invoice_id_raw in [nil, ""] do
  :ok
else
  invoice_id = to_string(invoice_id_raw)

  invoices =
    Map.get(application, :invoices) ||
      Map.get(application, "invoices") ||
      []

  invoice =
    Enum.find(invoices, fn record ->
      to_string(Map.get(record, :id) || Map.get(record, "id") || "") == invoice_id
    end) || %{}

  invoice_number =
    Map.get(invoice, :invoice_number) ||
      Map.get(invoice, "invoice_number")

  invoice_number =
    if invoice_number in [nil, ""], do: invoice_id, else: to_string(invoice_number)

  stub = "create_repayments_for_invoice_#{invoice_id}"

  existing_task =
    Repo.get_by(
      Task,
      application_id: application_id,
      stage_name: stage_name,
      stub: stub
    )

  if is_nil(existing_task) do
    manage_repayments_ast = quote do
      fn application, _user ->
        alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
        alias Dash.Repo

        invoice_id = unquote(invoice_id)

        # Match manage_invoices_encoded: invoices/repayments are often NotLoaded; preload repayments for the table.
        invoices =
          case Map.get(application, :invoices) || Map.get(application, "invoices") do
            %Ecto.Association.NotLoaded{} ->
              []

            nil ->
              []

            list when is_list(list) and list != [] ->
              try do
                Repo.preload(list, :repayments)
              rescue
                _ -> list
              end

            list when is_list(list) ->
              list

            _ ->
              []
          end

        invoice =
          Enum.find(invoices, fn record ->
            to_string(Map.get(record, :id) || Map.get(record, "id") || "") == invoice_id
          end) || %{}

        invoice_number =
          Map.get(invoice, :invoice_number) ||
            Map.get(invoice, "invoice_number") ||
            invoice_id

        repayments =
          case Map.get(invoice, :repayments) || Map.get(invoice, "repayments") do
            %Ecto.Association.NotLoaded{} ->
              []

            nil ->
              []

            list when is_list(list) ->
              list

            _ ->
              []
          end

        invoice_amount_minor_fn = fn inv ->
          amt = Map.get(inv, :invoice_amount_taxable) || Map.get(inv, "invoice_amount_taxable")

          case amt do
            %Money{amount: a} -> a
            %{amount: a} when is_integer(a) -> a
            %{"amount" => a} when is_integer(a) -> a
            _ -> 0
          end
        end

        repayment_amount_minor_fn = fn rep ->
          amt =
            Map.get(rep, :repayment_amount) ||
              Map.get(rep, "repayment_amount") ||
              Map.get(rep, :amount) ||
              Map.get(rep, "amount")

          case amt do
            %Money{amount: a} -> a
            %{amount: a} when is_integer(a) -> a
            %{"amount" => a} when is_integer(a) -> a
            %Decimal{} = d -> d |> Decimal.round(0) |> Decimal.to_integer()
            n when is_integer(n) -> n
            n when is_float(n) -> trunc(n)
            _ -> 0
          end
        end

        repayment_counts_toward_total? = fn rep ->
          status =
            Map.get(rep, :settlement_status) ||
              Map.get(rep, "settlement_status") ||
              Map.get(rep, :repayment_status) ||
              Map.get(rep, "repayment_status")

          case status do
            nil ->
              true

            "" ->
              true

            s when is_binary(s) ->
              st = s |> String.trim() |> String.downcase()

              st not in [
                "pending",
                "draft",
                "cancelled",
                "rejected",
                "disputed",
                "not settled",
                "unsettled",
                "select"
              ]

            _ ->
              true
          end
        end

        ref_currency =
          case Map.get(invoice, :invoice_amount_taxable) || Map.get(invoice, "invoice_amount_taxable") do
            %Money{currency: c} -> c
            _ -> :INR
          end

        inv_minor = invoice_amount_minor_fn.(invoice)

        total_repaid_minor =
          repayments
          |> Enum.filter(repayment_counts_toward_total?)
          |> Enum.reduce(0, fn rep, acc -> acc + repayment_amount_minor_fn.(rep) end)

        pending_minor = max(0, inv_minor - total_repaid_minor)

        # Summary "Status" follows repayment line `repayment_status` (same options as the form: Pending, Partial, Full, Overdue).
        repayment_status_summary_txt =
          case repayments do
            [] ->
              if inv_minor > 0, do: "Pending", else: "—"

            reps ->
              lowered =
                reps
                |> Enum.map(fn rep ->
                  (Map.get(rep, :repayment_status) || Map.get(rep, "repayment_status") || "")
                  |> to_string()
                  |> String.trim()
                  |> String.downcase()
                end)

              cond do
                Enum.any?(lowered, &(&1 == "overdue")) -> "Overdue"
                Enum.any?(lowered, &(&1 == "partial")) -> "Partial"
                Enum.any?(lowered, &(&1 == "pending")) -> "Pending"
                Enum.any?(lowered, &(&1 == "full")) -> "Full"
                Enum.any?(lowered, &(&1 in ["", "select"])) and inv_minor > 0 -> "Pending"
                true -> "Pending"
              end
          end

        pending_display = Money.new(pending_minor, ref_currency) |> Money.to_string()
        inv_display = Money.new(inv_minor, ref_currency) |> Money.to_string()
        rep_display = Money.new(total_repaid_minor, ref_currency) |> Money.to_string()

        # Same ["table", ...] AST shape as Facility & limit summary in udc.exs — renders in modal/split layouts
        # where plain ["text", ...] and table_form title are hidden or overridden by layout_key.
        invoice_repayment_summary_table = [
          "table",
          [
            "Invoice vs repayment",
            [
              [
                ["text", "Metric"],
                ["text", "Value"]
              ],
              [
                ["text", "Invoice amount (taxable)"],
                ["text", inv_display]
              ],
              [
                ["text", "Total repaid (posted)"],
                ["text", rep_display]
              ],
              [
                ["text", "Status"],
                ["text", repayment_status_summary_txt]
              ],
              [
                ["text", "Pending amount"],
                ["text", pending_display]
              ]
            ]
          ],
          [class: "rounded-lg border border-gray-200 bg-white w-full mb-3"]
        ]

        table_form = [
          "table_form",
          %{
            title: "Repayments",
            records: repayments,
            row_id: fn record ->
              (Map.get(record, :id) || Map.get(record, "id") || to_string(System.unique_integer([:positive])))
              |> to_string()
            end,
            columns: [
              %{
                label: "Date",
                render: fn record ->
                  case Map.get(record, :repayment_date) ||
                         Map.get(record, "repayment_date") ||
                         Map.get(record, :date) ||
                         Map.get(record, "date") do
                    nil -> "—"
                    value -> to_string(value)
                  end
                end
              },
              %{
                label: "Amount",
                render: fn record ->
                  case Map.get(record, :repayment_amount) ||
                         Map.get(record, "repayment_amount") ||
                         Map.get(record, :amount) ||
                         Map.get(record, "amount") do
                    %Money{} = money -> Money.to_string(money)
                    %{amount: amount} -> to_string(amount)
                    %{"amount" => amount} -> to_string(amount)
                    nil -> "—"
                    other -> to_string(other)
                  end
                end
              },
              %{
                label: "Repayment Status",
                render: fn record ->
                  Map.get(record, :repayment_status) ||
                    Map.get(record, "repayment_status") ||
                    "—"
                end
              },
              %{
                label: "Settlement",
                render: fn record ->
                  Map.get(record, :settlement_status) ||
                    Map.get(record, "settlement_status") ||
                    "—"
                end
              },
              AttachmentHelpers.column("repayments")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.RepaymentLive.FormComponent,
                inner_id: "repayment-form-" <> invoice_id,
                layout_key: "repayments",
                module_assigns: %{
                  invoice_id: invoice_id
                }
              ],
              on_new: fn _ctx ->
                %{
                  action: :new,
                  module_assigns: %{
                    invoice_id: invoice_id
                  }
                }
              end,
              on_edit: fn record, _ctx ->
                %{
                  action: :edit,
                  module_assigns: %{
                    invoice_id: invoice_id,
                    repayment: record
                  }
                }
              end
            }
          }
        ]

        [[
          "invoice-repayments-" <> invoice_id,
          ["text", "Repayments • " <> to_string(invoice_number), [class: "text-sm text-gray-900 pb-1"]],
          [
            "multi",
            [
              invoice_repayment_summary_table,
              [
                "text",
                "Create and manage repayment records for this invoice.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              table_form
            ]
          ]
        ]]
      end
    end

    manage_repayments_encoded = manage_repayments_ast |> Macro.to_string() |> Base.encode64()

    task_config = [
      9999,
      stub,
      "Create Repayments • #{invoice_number}",
      "Create repayment records for invoice #{invoice_number}.",
      "data_capture",
      ["maker:role:tm_maker", "checker:role:tm_checker"],
      [["Manage Repayments", manage_repayments_encoded]],
      [],
      "1d",
      %{task_origin: :events, disable_user_actions: false}
    ]

    _ = AssignmentManager.create_task_from_config(
      task_config,
      application,
      stage_name,
      force_task_origin: :events
    )
  else
    {:ok, existing_task}
  end
end

info
