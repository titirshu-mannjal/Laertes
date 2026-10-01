# Event name: INVOICE_CREATED
# Purpose: Create one disbursement capture task per new invoice. Repayment tasks (incl. invoice vs repayment summary) are created
#          by disbursal_details_created_repayment_task.exs on DISBURSAL_DETAILS_CREATED.

alias Dash.Applications.{AssignmentManager, Task}
alias Dash.Repo

application = info.application
invoice = info.item || %{}

application_id =
  info.application_id ||
    Map.get(application, :id) ||
    Map.get(application, "id")

invoice_id =
  Map.get(invoice, :id) ||
    Map.get(invoice, "id")

invoice_number =
  Map.get(invoice, :invoice_number) ||
    Map.get(invoice, "invoice_number")

stage_name = "Invoice Processing"

if is_nil(application_id) or is_nil(invoice_id) do
  :ok
else
  invoice_id = to_string(invoice_id)
  invoice_number = if invoice_number in [nil, ""], do: invoice_id, else: to_string(invoice_number)
  stub = "record_disbursal_for_invoice_#{invoice_id}"

  existing_task =
    Repo.get_by(
      Task,
      application_id: application_id,
      stage_name: stage_name,
      stub: stub
    )

  if is_nil(existing_task) do
    manage_disbursal_ast = quote do
      fn application, _user ->
        alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

        invoice_id = unquote(invoice_id)

        disbursal_details =
          Map.get(application, :disbursal_details) ||
            Map.get(application, "disbursal_details")

        records =
          case disbursal_details do
            nil -> []
            list when is_list(list) -> list
            record -> [record]
          end

        format_money = fn value ->
          case value do
            %Money{} = money -> Money.to_string(money)
            %{amount: amount} -> to_string(amount)
            %{"amount" => amount} -> to_string(amount)
            nil -> "-"
            other -> to_string(other)
          end
        end

        format_date = fn value ->
          case value do
            %Date{} = date -> Date.to_string(date)
            %NaiveDateTime{} = nd -> Date.to_string(NaiveDateTime.to_date(nd))
            value when is_binary(value) -> value
            _ -> "-"
          end
        end

        app_id = Map.get(application, :id) || Map.get(application, "id")

        inner_id =
          "disbursal-details-" <> to_string(app_id || :new) <> "-inv-" <> invoice_id

        table_form = [
          "table_form",
          %{
            title: "Disbursal Details",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
              |> to_string()
            end,
            columns: [
              %{
                label: "Disbursal Date",
                render: fn rec -> format_date.(Map.get(rec, :disbursal_date) || Map.get(rec, "disbursal_date")) end
              },
              %{
                label: "Amount",
                render: fn rec -> format_money.(Map.get(rec, :disbursal_amount) || Map.get(rec, "disbursal_amount")) end
              },
              AttachmentHelpers.column("disbursal_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.DisbursalDetailsLive.FormComponent,
                inner_id: inner_id,
                layout_key: "disbursal_details",
                module_assigns: %{
                  application_id: app_id,
                  invoice_id: invoice_id
                }
              ],
              on_new: fn _ctx ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: app_id,
                    invoice_id: invoice_id
                  }
                }
              end,
              on_edit: fn rec, _ctx ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: app_id,
                    invoice_id: invoice_id,
                    disbursal_details: rec
                  }
                }
              end
            }
          }
        ]

        [[
          "disbursal-details-invoice-" <> invoice_id,
          ["text", "Disbursal • " <> unquote(invoice_number)],
          [
            "multi",
            [
              [
                "text",
                "Record disbursement for this invoice. After the disbursal row is saved, a Create Repayments task will be generated.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              table_form
            ]
          ]
        ]]
      end
    end

    manage_disbursal_encoded = manage_disbursal_ast |> Macro.to_string() |> Base.encode64()

    task_config = [
      9999,
      stub,
      "Record Disbursement • #{invoice_number}",
      "Capture disbursal details for invoice #{invoice_number}. Saving a disbursal record opens the repayment step for this invoice.",
      "data_capture",
      ["maker:role:tm_maker", "checker:role:tm_checker"],
      [["Record Disbursal", manage_disbursal_encoded]],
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
