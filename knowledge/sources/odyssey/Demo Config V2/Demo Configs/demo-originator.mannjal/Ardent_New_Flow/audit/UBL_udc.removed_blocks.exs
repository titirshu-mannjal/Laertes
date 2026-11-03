# Removed UBL_udc.exs blocks — preservation copy

# Source: Ardent_New_Flow/UBL_udc.exs
# These blocks were removed locally on 2026-09-23.
# Original line ranges refer to the pre-removal HEAD source.
# This file is archival only and is not loaded by Dash.

# BEGIN REMOVED BLOCK: application_overview_ast (original lines 1516-1670)

application_overview_ast = quote do
  alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
alias DashWeb.Utils.Layout, as: LayoutUtils
  fn application, _user ->
    # Get application record - treat application as a single record
    records = [application]

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_status = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        "Live" -> ["badge-success", "Live"]
        "OnHold" -> ["badge-warning", "OnHold"]
        "Reject" -> ["badge-error", "Reject"]
        "Drop" -> ["badge-error", "Drop"]
        other -> to_string(other)
      end
    end

    format_priority = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        "High" -> ["badge-error", "High"]
        "Medium" -> ["badge-warning", "Medium"]
        "Low" -> ["badge-info", "Low"]
        other -> to_string(other)
      end
    end

    format_attachments = fn value ->
      case value do
        nil -> "-"
        %{} = att when map_size(att) == 0 -> "-"
        %{} = att when map_size(att) > 0 -> "#{map_size(att)} file(s)"
        list when is_list(list) and length(list) == 0 -> "-"
        list when is_list(list) and length(list) > 0 -> "#{length(list)} file(s)"
        _ -> "-"
      end
    end

    format_current_stage = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    table_form =
      [
        "table_form",
        %{
          title: "Application Overview",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Lender Unique ID",
              render: fn rec -> format_text.(Map.get(rec, :lender_unique_id) || Map.get(rec, "lender_unique_id")) end
            },
            %{
              label: "Primary borrower",
              render: fn rec -> format_text.(Map.get(rec, :primary_borrower) || Map.get(rec, "primary_borrower")) end
            },
            %{
              label: "Borrower Phone",
              render: fn rec -> format_text.(Map.get(rec, :primary_borrower_phone_number) || Map.get(rec, "primary_borrower_phone_number")) end
            },
            %{
              label: "Branch name",
              render: fn rec -> format_text.(Map.get(rec, :branch_name) || Map.get(rec, "branch_name")) end
            },
            %{
              label: "RM Name",
              render: fn rec ->
                udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                format_text.(Map.get(udfd, "RM Name"))
              end
            },
            %{
              label: "Status",
              render: fn rec -> format_status.(Map.get(rec, :status) || Map.get(rec, "status")) end
            },
            %{
              label: "Priority",
              render: fn rec -> format_priority.(Map.get(rec, :priority) || Map.get(rec, "priority")) end
            },
            %{
              label: "Current Stage",
              render: fn rec -> format_current_stage.(Map.get(rec, :current_stage) || Map.get(rec, "current_stage")) end
            },
            %{
              label: "Attachments",
              render: fn rec -> format_attachments.(Map.get(rec, :attachments) || Map.get(rec, "attachments")) end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("application")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.ProductApplicationLive.FormComponent,
              inner_id: "application-overview-" <> to_string(application.id || :new),
              layout_key: "application",
              module_assigns: %{
                application_id: application.id,
                product: Map.get(application, :product) || Map.get(application, "product")
              }
            ],
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  application: rec,
                  product: Map.get(application, :product) || Map.get(application, "product")
                }
              }
            end
          }
        }
      ]

    content_items =
      [
        ["text", "Review and manage application overview details including borrower information, status, and current stage."],
        table_form
      ]

    [
      [
        "application_overview",
        ["text", "Overview"],
        [
          "multi",
          content_items
        ]
      ]
    ]
  end
end

application_overview_encoded = application_overview_ast |> Macro.to_string() |> Base.encode64()

# END REMOVED BLOCK: application_overview_ast

# BEGIN REMOVED BLOCK: unified_banking_breakdowns_action_ast (original lines 3817-4756)

unified_banking_breakdowns_action_ast = quote do
  fn application, user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    app_id = Map.get(application, :id) || Map.get(application, "id")

    app_udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}

    allowed_entities =
      case Map.get(app_udfd, "Constitution") do
        c when c in ["Proprietorship", "Self Employed professional"] -> [:sole_proprietorship]
        c when c in ["Partnerships", "Limited liability partnerships"] -> [:sole_proprietorship, :partnership_firm]
        c when c in ["One person companies", "Private limited companies", "Public limited companies"] -> [:sole_proprietorship, :company]
        _ -> [:sole_proprietorship, :company, :partnership_firm]
      end
      |> MapSet.new()

    companies =
      if MapSet.member?(allowed_entities, :company) do
        Map.get(application, :companies) || Map.get(application, "companies") || []
      else
        []
      end
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    app_udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}

    allowed_entities =
      case Map.get(app_udfd, "Constitution") do
        c when c in ["Proprietorship", "Self Employed professional"] -> [:sole_proprietorship]
        c when c in ["Partnerships", "Limited liability partnerships"] -> [:sole_proprietorship, :partnership_firm]
        c when c in ["One person companies", "Private limited companies", "Public limited companies"] -> [:sole_proprietorship, :company]
        _ -> [:sole_proprietorship, :company, :partnership_firm]
      end
      |> MapSet.new()

    partnership_firms =
      if MapSet.member?(allowed_entities, :partnership_firm) do
        Map.get(application, :partnership_firms, []) || Map.get(application, "partnership_firms") || []
      else
        []
      end

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    # Company Banking Breakdowns Tabs
    company_tabs =
      companies
      |> Enum.flat_map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        financial_info =
          Map.get(company, :company_financial_info) ||
            Map.get(company, "company_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        bank_accounts =
          financial_info
          |> Map.get(:company_bank_accounts) ||
            Map.get(financial_info, "company_bank_accounts") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = account -> [account]
            _ -> []
          end

        bank_accounts
        |> Enum.flat_map(fn account ->
          account_id = Map.get(account, :id) || Map.get(account, "id")
          bank_name = Map.get(account, :bank_name) || Map.get(account, "bank_name") || "Bank"

          analyses =
            account
            |> Map.get(:company_banking_analysis) ||
              Map.get(account, "company_banking_analysis") ||
              []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          Enum.map(analyses, fn analysis ->
            analysis_id = Map.get(analysis, :id) || Map.get(analysis, "id") || :new

            statement_from = case Map.get(analysis, :statement_from) || Map.get(analysis, "statement_from") do
              nil -> nil
              %Date{} = date -> Date.to_string(date)
              date_str when is_binary(date_str) -> date_str
              _ -> nil
            end

            statement_to = case Map.get(analysis, :statement_to) || Map.get(analysis, "statement_to") do
              nil -> nil
              %Date{} = date -> Date.to_string(date)
              date_str when is_binary(date_str) -> date_str
              _ -> nil
            end

            period_label = [statement_from, statement_to]
              |> Enum.reject(&is_nil/1)
              |> case do
                [] -> "Analysis"
                dates -> Enum.join(dates, " to ")
              end

            label = [company_name, bank_name, period_label]
              |> Enum.reject(&is_nil/1)
              |> Enum.join(" • ")

            breakdowns = Map.get(analysis, :company_banking_analysis_breakdowns) ||
              Map.get(analysis, "company_banking_analysis_breakdowns") ||
              []

            breakdown_records =
              case breakdowns do
                nil -> []
                list when is_list(list) -> list
                %{} = record -> [record]
                _ -> []
              end

            breakdown_id = breakdown_records |> Enum.find_value(fn r -> Map.get(r, :id) || Map.get(r, "id") end)

            table_form =
              [
                "table_form",
                %{
                  title: "Banking Analysis Breakdowns",
                  records: breakdown_records,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Month", render: fn record ->
                        Map.get(record, :month) || Map.get(record, "month") || "-"
                      end},
                    %{label: "Business Credits", render: fn record ->
                        credit = Map.get(record, :company_banking_analysis_breakdown_credit) ||
                          Map.get(record, "company_banking_analysis_breakdown_credit") ||
                          %{}
                        format_money.(Map.get(credit, :business_credits) || Map.get(credit, "business_credits"))
                      end},
                    %{label: "Non-Business Credits", render: fn record ->
                        credit = Map.get(record, :company_banking_analysis_breakdown_credit) ||
                          Map.get(record, "company_banking_analysis_breakdown_credit") ||
                          %{}
                        format_money.(Map.get(credit, :non_business_credits) || Map.get(credit, "non_business_credits"))
                      end},
                    %{label: "Total Credits", render: fn record ->
                        credit = Map.get(record, :company_banking_analysis_breakdown_credit) ||
                          Map.get(record, "company_banking_analysis_breakdown_credit") ||
                          %{}
                        format_money.(Map.get(credit, :total_credits) || Map.get(credit, "total_credits"))
                      end},
                    %{label: "Operating Expenses", render: fn record ->
                        debit = Map.get(record, :company_banking_analysis_breakdown_debit) ||
                          Map.get(record, "company_banking_analysis_breakdown_debit") ||
                          %{}
                        format_money.(Map.get(debit, :operating_expenses) || Map.get(debit, "operating_expenses"))
                      end},
                    AttachmentHelpers.column("company_banking_analysis_breakdown")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.Company.CompanyBankingAnalysisBreakdownLive.FormComponent,
                      inner_id: "company-banking-breakdown-" <> to_string(account_id || :new) <> "-" <> to_string(analysis_id || :new) <> (if breakdown_id, do: "-" <> to_string(breakdown_id), else: "-new"),
                      layout_key: "company_banking_analysis_breakdown",
                      current_user: user,
                      module_assigns: %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        company_financial_info_id: financial_info_id,
                        company_bank_account_id: account_id,
                        company_banking_analysis_id: analysis_id,
                        current_user: user,
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        current_user: user,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_bank_account_id: account_id,
                          company_banking_analysis_id: analysis_id,
                          current_user: user,
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        current_user: user,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_bank_account_id: account_id,
                          company_banking_analysis_id: analysis_id,
                          company_banking_analysis_breakdown: record,
                          current_user: user,
                        }
                      }
                    end
                  }
                }
              ]

            [
              "company-banking-breakdown-" <> to_string(account_id || :new) <> "-" <> to_string(analysis_id || :new) <> (if breakdown_id, do: "-" <> to_string(breakdown_id), else: "-new"),
              ["text", label],
              [
                "multi",
                [
                  ["text", "Review business credits, non-business credits, total credits, and operating expenses for this banking analysis breakdown."],
                  table_form
                ]
              ]
            ]
          end)
        end)
      end)
      |> case do
        [] ->
          [[
            "no-companies-banking-breakdowns",
            ["text", "No Banking Analysis"],
            ["text", "Add company banking analysis before recording breakdown details."]
          ]]

        data ->
          data
      end


    # Sole Proprietorship Banking Breakdowns Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        financial_infos =
          case Map.get(sp, :sole_proprietorship_financial_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        financial_infos
        |> Enum.flat_map(fn info ->
          bank_accounts =
            case Map.get(info, :sole_proprietorship_bank_accounts) do
              list when is_list(list) -> list
              %{} = account -> [account]
              _ -> []
            end

          # Collect all analyses from all accounts with account reference for global indexing
          all_analyses_with_accounts = bank_accounts
            |> Enum.flat_map(fn account ->
              analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []
              Enum.map(analyses, fn analysis -> {analysis, account} end)
            end)

          all_analyses_with_accounts
          |> Enum.with_index()
          |> Enum.map(fn {{analysis, account}, analysis_idx} ->
              analysis_id = analysis.id || :new

              statement_from = case Map.get(analysis, :statement_from) || Map.get(analysis, "statement_from") do
                nil -> nil
                %Date{} = date -> Date.to_string(date)
                date_str when is_binary(date_str) -> date_str
                _ -> nil
              end

              statement_to = case Map.get(analysis, :statement_to) || Map.get(analysis, "statement_to") do
                nil -> nil
                %Date{} = date -> Date.to_string(date)
                date_str when is_binary(date_str) -> date_str
                _ -> nil
              end

              period_label = [statement_from, statement_to]
                |> Enum.reject(&is_nil/1)
                |> case do
                  [] -> "Analysis"
                  dates -> Enum.join(dates, " to ")
                end

              label = [sp.name || "Sole Proprietor", account.bank_name || "Bank", period_label]
                |> Enum.reject(&is_nil/1)
                |> Enum.join(" - ")

              breakdowns = Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                []

              breakdown_records =
                case breakdowns do
                  nil -> []
                  list when is_list(list) -> list
                  %{} = record -> [record]
                  _ -> []
                end

              format_money = fn value ->
                case value do
                  %Money{} = money -> Money.to_string(money)
                  %{amount: amount} -> to_string(amount)
                  nil -> "-"
                  "" -> "-"
                  other -> to_string(other)
                end
              end

              format_float = fn value ->
                cond do
                  value in [nil, ""] -> "-"
                  is_number(value) -> :erlang.float_to_binary(value * 1.0, decimals: 2)
                  true -> to_string(value)
                end
              end

              format_date = fn value ->
                case value do
                  nil -> "-"
                  %Date{} = date -> Date.to_string(date)
                  date_str when is_binary(date_str) -> date_str
                  _ -> "-"
                end
              end

              format_integer = fn value ->
                case value do
                  nil -> "-"
                  "" -> "-"
                  value when is_integer(value) -> to_string(value)
                  value when is_binary(value) -> value
                  _ -> "-"
                end
              end

              # Calculate total operating expenses from other_income_and_expenses
              # Sum of "Monthly Expense Amount 1", "Monthly Expense Amount 2", and "Monthly Expense Amount 3" from all records
              other_income_records =
                Map.get(info, :sole_proprietorship_other_income_and_expenses) ||
                  Map.get(info, "sole_proprietorship_other_income_and_expenses") ||
                  []
                |> case do
                  list when is_list(list) -> list
                  %{} = record -> [record]
                  _ -> []
                end

              # Helper function to extract expense amount from a record
              extract_expense_amount = fn record, field_name ->
                number = case field_name do
                  "Monthly Expense Amount 1" -> "1"
                  "Monthly Expense Amount 2" -> "2"
                  "Monthly Expense Amount 3" -> "3"
                  _ ->
                    case Regex.run(~r/(\d+)$/, field_name) do
                      [_, num] -> num
                      _ -> nil
                    end
                end

                snake_case = field_name
                  |> String.downcase()
                  |> String.replace(" ", "_")

                value = Map.get(record, String.to_atom(snake_case)) ||
                  Map.get(record, snake_case) ||
                  (if number do
                    Map.get(record, String.to_atom("monthly_expense_amount_#{number}")) ||
                    Map.get(record, "monthly_expense_amount_#{number}") ||
                    Map.get(record, String.to_atom("monthly_expense_amount#{number}")) ||
                    Map.get(record, "monthly_expense_amount#{number}")
                  else
                    nil
                  end) ||
                  (fn ->
                    business_expenses = Map.get(record, :sole_proprietorship_business_expenses) ||
                      Map.get(record, "sole_proprietorship_business_expenses")

                    case business_expenses do
                      %{} = be when map_size(be) > 0 ->
                        Map.get(be, String.to_atom(snake_case)) ||
                        Map.get(be, snake_case) ||
                        (if number do
                          Map.get(be, String.to_atom("monthly_expense_amount_#{number}")) ||
                          Map.get(be, "monthly_expense_amount_#{number}") ||
                          Map.get(be, String.to_atom("monthly_expense_amount#{number}")) ||
                          Map.get(be, "monthly_expense_amount#{number}")
                        else
                          nil
                        end)
                      _ -> nil
                    end
                  end).()

                case value do
                  %Money{} = money -> div(money.amount, 100)
                  %{amount: amount} = map ->
                    case Map.get(map, :currency) do
                      :INR -> div(amount, 100)
                      _ -> amount
                    end
                  amount when is_integer(amount) -> amount
                  amount when is_float(amount) -> trunc(amount)
                  amount when is_binary(amount) ->
                    case Integer.parse(String.trim(amount)) do
                      {int_value, _} -> int_value
                      :error ->
                        case Float.parse(String.trim(amount)) do
                          {float_value, _} -> trunc(float_value)
                          :error -> 0
                        end
                    end
                  _ -> 0
                end
              end

              # Sum all monthly expense amounts (1, 2, 3) from all records
              total_operating_expenses_rupees =
                other_income_records
                |> Enum.reduce(0, fn record, acc ->
                  expense1 = extract_expense_amount.(record, "Monthly Expense Amount 1")
                  expense2 = extract_expense_amount.(record, "Monthly Expense Amount 2")
                  expense3 = extract_expense_amount.(record, "Monthly Expense Amount 3")

                  record_total = expense1 + expense2 + expense3
                  acc + record_total
                end)

              total_operating_expenses_money =
                case total_operating_expenses_rupees do
                  0 -> nil
                  total_rupees -> %Money{amount: total_rupees * 100, currency: :INR}
                end

              # Calculate average business credits from all breakdown records
              {total_business_credits, record_count} =
                breakdown_records
                |> Enum.reduce({0, 0}, fn record, {acc_total, acc_count} ->
                  credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                    Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                    %{}

                  business_credits_amount =
                    case Map.get(credit, :business_credits) || Map.get(credit, "business_credits") do
                      %Money{} = money -> money.amount
                      %{amount: amount} -> amount
                      amount when is_integer(amount) -> amount
                      _ -> nil
                    end

                  case business_credits_amount do
                    nil -> {acc_total, acc_count}
                    amount -> {acc_total + amount, acc_count + 1}
                  end
                end)

              average_business_credits_money =
                case record_count do
                  0 -> nil
                  count ->
                    average_amount = div(total_business_credits, count)
                    %Money{amount: average_amount, currency: :INR}
                end

              # Calculate Net Monthly Income (before factoring)
              # For first banking analysis (analysis_idx == 0): Average Business Credits - Operating Expenses
              # For subsequent analyses: Average Business Credits (no deduction)
              net_monthly_income_money =
                if analysis_idx == 0 do
                  # First analysis: deduct operating expenses
                  case {average_business_credits_money, total_operating_expenses_money} do
                    {nil, _} -> nil
                    {_, nil} -> average_business_credits_money
                    {%Money{amount: avg_amount}, %Money{amount: exp_amount}} ->
                      net_amount = avg_amount - exp_amount
                      %Money{amount: net_amount, currency: :INR}
                  end
                else
                  # Subsequent analyses: no deduction, use average business credits directly
                  average_business_credits_money
                end

              breakdown_table =
                [
                  "table_form",
                  %{
                    title: "Banking Analysis Breakdowns",
                    records: breakdown_records,
                    row_id: fn record ->
                      case Map.get(record, :id) do
                        nil ->
                          case Map.get(record, "id") do
                            nil -> to_string(System.unique_integer([:positive]))
                            id -> to_string(id)
                          end
                        id -> to_string(id)
                      end
                    end,
                    columns: [
                      %{
                        label: "Month",
                        render: fn record ->
                          month = Map.get(record, :month) || Map.get(record, "month")
                          case month do
                            nil ->
                              # Check UDF field - try both "Month" and "Month"
                              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
                              Map.get(udfd, "Month*") || Map.get(udfd, "Month*") || "-"
                            "" -> "-"
                            value -> to_string(value)
                          end
                        end
                      },
                      %{
                        label: "Total Credits",
                        render: fn record ->
                          credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                            Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                            %{}

                          # First check if total_credits is already stored
                          total_credits_value = Map.get(credit, :total_credits) || Map.get(credit, "total_credits")

                          case total_credits_value do
                            %Money{} = money -> format_money.(money)
                            %{amount: amount, currency: currency} ->
                              currency_atom = case currency do
                                atom when is_atom(atom) -> atom
                                "INR" -> :INR
                                "USD" -> :USD
                                str when is_binary(str) ->
                                  try do
                                    String.to_existing_atom(str)
                                  rescue
                                    ArgumentError -> :INR
                                  end
                                _ -> :INR
                              end
                              format_money.(%Money{amount: amount, currency: currency_atom})
                            amount when is_integer(amount) and amount > 0 -> format_money.(%Money{amount: amount, currency: :INR})
                            _ ->
                              # Calculate total credits from business_credits + non_business_credits
                              # Both should be in paise for Money structs
                              business_credits_amount =
                                case Map.get(credit, :business_credits) || Map.get(credit, "business_credits") do
                                  %Money{} = money -> money.amount  # Already in paise
                                  %{amount: amount} -> amount  # Already in paise
                                  amount when is_integer(amount) -> amount  # Assume paise if integer
                                  _ -> 0
                                end

                              non_business_credits_amount =
                                case Map.get(credit, :non_business_credits) || Map.get(credit, "non_business_credits") do
                                  %Money{} = money -> money.amount  # Already in paise
                                  %{amount: amount} -> amount  # Already in paise
                                  amount when is_integer(amount) ->
                                    # Check if business_credits is Money (in paise) - if so, non_business_credits integer is likely in rupees
                                    business_is_money = case Map.get(credit, :business_credits) || Map.get(credit, "business_credits") do
                                      %Money{} -> true
                                      %{amount: _} -> true
                                      _ -> false
                                    end
                                    # If business_credits is Money, assume non_business_credits integer is in rupees, convert to paise
                                    if business_is_money do
                                      amount * 100  # Convert rupees to paise
                                    else
                                      amount  # Both are integers, assume same unit (paise)
                                    end
                                  _ -> 0
                                end

                              total_credits_paise = business_credits_amount + non_business_credits_amount
                              case total_credits_paise do
                                0 -> "-"
                                _ -> format_money.(%Money{amount: total_credits_paise, currency: :INR})
                              end
                          end
                        end
                      },
                      %{
                        label: "Non Business Credits",
                        render: fn record ->
                          credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                            Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                            %{}
                          format_integer.(Map.get(credit, :non_business_credits) || Map.get(credit, "non_business_credits"))
                        end
                      },
                      %{
                        label: "Business Credits",
                        render: fn record ->
                          credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                            Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                            %{}
                          format_money.(Map.get(credit, :business_credits) || Map.get(credit, "business_credits"))
                        end
                      },
                      Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_banking_analysis_breakdown")
                    ],
                    form: %{
                      action_form: [
                        target_module: DashWeb.SoleProprietorship.SoleProprietorshipBankingAnalysisBreakdownLive.FormComponent,
                        inner_id: "banking-breakdown-" <> to_string(analysis_id),
                        layout_key: "sole_proprietorship_banking_analysis_breakdown",
                        current_user: user,
                        module_assigns: %{
                          sole_proprietorship_id: sp.id,
                          sole_proprietorship_name: sp.name,
                          sole_proprietorship_financial_info_id: info.id,
                          sole_proprietorship_bank_account_id: account.id,
                          sole_proprietorship_bank_name: account.bank_name,
                          sole_proprietorship_banking_analysis_id: analysis.id,
                          current_user: user,
                        }
                      ],
                      on_new: fn _ctx ->
                        %{
                          action: :new,
                          current_user: user,
                          module_assigns: %{
                            sole_proprietorship_id: sp.id,
                            sole_proprietorship_name: sp.name,
                            sole_proprietorship_financial_info_id: info.id,
                            sole_proprietorship_bank_account_id: account.id,
                            sole_proprietorship_bank_name: account.bank_name,
                            sole_proprietorship_banking_analysis_id: analysis.id,
                            current_user: user,
                          }
                        }
                      end,
                      on_edit: fn record, _ctx ->
                        %{
                          action: :edit,
                          current_user: user,
                          module_assigns: %{
                            sole_proprietorship_id: sp.id,
                            sole_proprietorship_name: sp.name,
                            sole_proprietorship_financial_info_id: info.id,
                            sole_proprietorship_bank_account_id: account.id,
                            sole_proprietorship_bank_name: account.bank_name,
                            sole_proprietorship_banking_analysis_id: analysis.id,
                            sole_proprietorship_banking_analysis_breakdown: record,
                            current_user: user,
                          }
                        }
                      end
                    }
                  }
                ]

              summary_rows = [
                [
                  ["text", "Average Business Credits"],
                  ["text", case average_business_credits_money do
                    %Money{} = money -> format_money.(money)
                    nil -> "-"
                    _ -> "-"
                  end]
                ],
                [
                  ["text", "Operating Expenses"],
                  ["text", case total_operating_expenses_money do
                    %Money{} = money -> format_money.(money)
                    nil -> "-"
                    _ -> "-"
                  end]
                ],
                [
                  ["text", "Net Monthly Income (before factoring)"],
                  ["text", case net_monthly_income_money do
                    %Money{} = money -> format_money.(money)
                    nil -> "-"
                    _ -> "-"
                  end]
                ]
              ]

              summary_list =
                [
                  "list",
                  ["Income Summary", summary_rows]
                ]

              section =
                [
                  "multi",
                  [
                    ["text", "Review business credits, non-business credits, total credits, and operating expenses for this banking analysis breakdown."],
                    ["text", "Add new record for every Month"],
                    summary_list,
                    breakdown_table
                  ]
                ]

              [
                "banking-breakdown-" <> to_string(analysis_id),
                ["text", label],
                section
              ]
            end)
        end)
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-banking-breakdowns",
            ["text", "No Banking Analysis"],
            ["text", "Add sole proprietorship banking analysis before recording breakdown details."]
          ]]

        data ->
          data
      end

    # Partnership firm banking breakdowns tabs (nested under banking_analysis)
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        financial_infos =
          case Map.get(pf, :partnership_firm_financial_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        financial_infos
        |> Enum.flat_map(fn info ->
          bank_accounts =
            case Map.get(info, :partnership_firm_bank_accounts) do
              list when is_list(list) -> list
              %{} = account -> [account]
              _ -> []
            end

          bank_accounts
          |> Enum.flat_map(fn account ->
            analysis =
              Map.get(account, :partnership_firm_banking_analysis) ||
                Map.get(account, "partnership_firm_banking_analysis")

            analysis_record =
              case analysis do
                list when is_list(list) -> List.first(list) || %{}
                %{} = record -> record
                _ -> %{}
              end

            analysis_id = Map.get(analysis_record, :id) || Map.get(analysis_record, "id")

            breakdowns =
              case Map.get(analysis_record, :partnership_firm_banking_analysis_breakdowns) do
                list when is_list(list) -> list
                %{} = breakdown -> [breakdown]
                _ -> []
              end

            account_id = Map.get(account, :id) || Map.get(account, "id")
            bank_name = Map.get(account, :bank_name) || Map.get(account, "bank_name") || "Bank"
            pf_name = Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"
            label = "#{pf_name} - #{bank_name}"

            breakdowns
            |> Enum.map(fn breakdown ->
              breakdown_id = Map.get(breakdown, :id) || Map.get(breakdown, "id")

              table_form =
                [
                  "table_form",
                  %{
                    title: "Banking Breakdown",
                    records: [breakdown],
                    row_id: fn record ->
                      Map.get(record, :id) ||
                        Map.get(record, "id") ||
                        to_string(System.unique_integer([:positive]))
                    end,
                    columns: [
                      %{label: "Month", render: fn record ->
                          Map.get(record, :month) ||
                            Map.get(record, "month") ||
                            "-"
                        end},
                      %{label: "Business Credits", render: fn record ->
                          format_money.(Map.get(record, :business_credits) || Map.get(record, "business_credits"))
                        end},
                      %{label: "Non-Business Credits", render: fn record ->
                          format_money.(Map.get(record, :non_business_credits) || Map.get(record, "non_business_credits"))
                        end}
                    ],
                    form: %{
                      action_form: [
                        target_module: DashWeb.PartnershipFirm.PartnershipFirmBankingAnalysisBreakdownLive.FormComponent,
                        inner_id: "partnership-firm-banking-breakdown-" <> to_string(account_id || :new) <> "-" <> to_string(analysis_id || :new) <> (if breakdown_id, do: "-" <> to_string(breakdown_id), else: "-new"),
                        layout_key: "partnership_firm_banking_analysis_breakdown",
                        current_user: user,
                        module_assigns: %{
                          application_id: app_id,
                          partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                          partnership_firm_name: pf_name,
                          partnership_firm_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                          partnership_firm_bank_account_id: account_id,
                          partnership_firm_banking_analysis_id: analysis_id,
                          partnership_firm_bank_name: bank_name,
                          assoc_udf_schemas: %{},
                          current_user: user,
                        }
                      ],
                      on_new: fn _ctx ->
                        %{
                          action: :new,
                          current_user: user,
                          module_assigns: %{
                            application_id: app_id,
                            partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                            partnership_firm_name: pf_name,
                            partnership_firm_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                            partnership_firm_bank_account_id: account_id,
                            partnership_firm_banking_analysis_id: analysis_id,
                            partnership_firm_bank_name: bank_name,
                            assoc_udf_schemas: %{},
                            current_user: user,
                          }
                        }
                      end,
                      on_edit: fn record, _ctx ->
                        %{
                          action: :edit,
                          current_user: user,
                          module_assigns: %{
                            application_id: app_id,
                            partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                            partnership_firm_name: pf_name,
                            partnership_firm_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                            partnership_firm_bank_account_id: account_id,
                            partnership_firm_banking_analysis_id: analysis_id,
                            partnership_firm_bank_name: bank_name,
                            partnership_firm_banking_analysis_breakdown: record,
                            assoc_udf_schemas: %{},
                            current_user: user,
                          }
                        }
                      end
                    }
                  }
                ]

              [
                "partnership-firm-banking-breakdown-" <> to_string(account_id || :new) <> "-" <> to_string(analysis_id || :new) <> (if breakdown_id, do: "-" <> to_string(breakdown_id), else: "-new"),
                ["text", label],
                [
                  "multi",
                  [
                    ["text", "Review business credits, non-business credits, total credits, and operating expenses for this banking analysis breakdown."],
                    table_form
                  ]
                ]
              ]
            end)
          end)
        end)
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-banking-breakdowns",
            ["text", "No Banking Analysis"],
            ["text", "Add partnership firm banking analysis before recording breakdown details."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-banking-breakdowns-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-banking-breakdowns-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-banking-breakdowns-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-banking-breakdowns", ["text", "Banking Analysis Breakdowns"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_banking_breakdowns_action_encoded = unified_banking_breakdowns_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Credit Info Action

# END REMOVED BLOCK: unified_banking_breakdowns_action_ast

# BEGIN REMOVED BLOCK: unified_salary_action_ast (original lines 12826-13086)

unified_salary_action_ast = quote do
  alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
  alias DashWeb.Utils.Layout, as: LayoutUtils
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")

    # Empty company tabs for this sole prop specific action
    company_tabs = [[
      "no-companies-salary",
      ["text", "No Companies"],
      ["text", "Salary information is not applicable for companies."]
    ]]

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    app_udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}

    allowed_entities =
      case Map.get(app_udfd, "Constitution") do
        c when c in ["Proprietorship", "Self Employed professional"] -> [:sole_proprietorship]
        c when c in ["Partnerships", "Limited liability partnerships"] -> [:sole_proprietorship, :partnership_firm]
        c when c in ["One person companies", "Private limited companies", "Public limited companies"] -> [:sole_proprietorship, :company]
        _ -> [:sole_proprietorship, :company, :partnership_firm]
      end
      |> MapSet.new()

    partnership_firms =
      if MapSet.member?(allowed_entities, :partnership_firm) do
        Map.get(application, :partnership_firms, []) || Map.get(application, "partnership_firms") || []
      else
        []
      end

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    format_date = fn value ->
      case value do
        %Date{} = date -> Date.to_string(date)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    # Sole Proprietorship Salary Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        sp_id = sp.id || :new
        tab_id = to_string(sp_id)

        financial_info =
          case Map.get(sp, :sole_proprietorship_financial_info) do
            list when is_list(list) -> List.first(list)
            %{} = info -> info
            _ -> nil
          end

        financial_info_id = financial_info && financial_info.id

        salary_records =
          case financial_info do
            nil -> []
            info ->
              case Map.get(info, :sole_proprietorship_salary) do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
              end
          end

        format_money = fn value ->
          case value do
            %Money{} = money -> Money.to_string(money)
            %{amount: amount} -> to_string(amount)
            %{"amount" => amount} -> to_string(amount)
            nil -> "-"
            "" -> "-"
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

        format_bool = fn value ->
          case value do
            true -> "Yes"
            false -> "No"
            nil -> "-"
            other -> to_string(other)
          end
          end

        cond do
          is_nil(financial_info_id) ->
            [[
              "salary-" <> to_string(tab_id),
              ["text", sp.name || "Sole Proprietor"],
                [
                  "multi",
                  [
                    [
                      "text",
                    "Set up financial information before adding salary records."
                  ]
                ]
              ]
            ]]

          true ->
            table_form =
                    [
                      "table_form",
                      %{
                  title: "Salary Information",
                  records: salary_records,
                  row_id: &(&1 && (&1.id || Map.get(&1, "id")) || to_string(System.unique_integer([:positive]))),
                        columns: [

                          %{
                      label: "Net Salary",
                            render: fn record ->
                        format_money.(Map.get(record, :net_salary) || Map.get(record, "net_salary"))
                            end
                          },
                          %{
                      label: "Income Document",
                            render: fn record ->
                        Map.get(record, :income_document) || Map.get(record, "income_document") || "-"
                            end
                          },
                          %{
                      label: "Credited to Bank",
                            render: fn record ->
                        format_bool.(Map.get(record, :credited_to_bank) || Map.get(record, "credited_to_bank"))
                            end
                          },
                          %{
                      label: "Salary Credit Date",
                            render: fn record ->
                        format_date.(Map.get(record, :salary_credit_date) || Map.get(record, "salary_credit_date"))
                            end
                          },
                          %{
                      label: "Attachments",
                            render: fn record ->
                        attachments = Map.get(record, :attachments) || Map.get(record, "attachments")
                        cond do
                          is_map(attachments) -> if(map_size(attachments) > 0, do: "✓", else: "✗")
                          is_list(attachments) -> if(length(attachments) > 0, do: "✓", else: "✗")
                          attachments in [nil, "", %{}] -> "✗"
                          true -> "✓"
                        end
                            end
                        },
                        Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_salary")
                        ],
                        form: %{
                          action_form: [
                      target_module: DashWeb.SoleProprietorship.SoleProprietorshipSalaryLive.FormComponent,
                      inner_id: "salary-" <> tab_id,
                      layout_key: "sole_proprietorship_salary",
                            module_assigns: %{
                        sole_proprietorship_id: sp.id,
                        sole_proprietorship_name: sp.name,
                        sole_proprietorship_financial_info_id: financial_info_id
                            }
                          ],
                          on_new: fn _ctx ->
                            %{
                              action: :new,
                              module_assigns: %{
                          sole_proprietorship_id: sp.id,
                          sole_proprietorship_name: sp.name,
                          sole_proprietorship_financial_info_id: financial_info_id
                              }
                            }
                          end,
                          on_edit: fn record, _ctx ->
                            %{
                              action: :edit,
                              module_assigns: %{
                          sole_proprietorship_id: sp.id,
                          sole_proprietorship_name: sp.name,
                                sole_proprietorship_financial_info_id: financial_info_id,
                          sole_proprietorship_salary: record
                              }
                            }
                          end
                        }
                      }
                    ]

            section =
              [
                "multi",
                [
                  ["text", "Capture salary details including gross, variable, and net salary along with supporting documents."],
                  table_form
                ]
              ]

            [[
              "salary-" <> tab_id,
              ["text", sp.name || "Sole Proprietor"],
              section
            ]]
          end
        end)
      |> case do
        [] ->
          [[
            "no-salary",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding salary information."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-salary-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-salary-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ]
    ]

    [["unified-salary", ["text", "Salary"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_salary_action_encoded = unified_salary_action_ast |> Macro.to_string() |> Base.encode64()



# END REMOVED BLOCK: unified_salary_action_ast

# BEGIN REMOVED BLOCK: disbursal_esign_ast (original lines 13418-13527)

disbursal_esign_ast = quote do
  fn application, _user ->
    alias DashWeb.Utils.Layout, as: LayoutUtils
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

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

    disbursal_details_layout =
      DashWeb.DisbursalDetailsLive.Utils.default_layout()
      |> Enum.map(fn
        other -> other
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
          "loan_category", "multiple_disbursals", "disbursal_tranche_number", "disbursal_date",
          "disbursal_amount", "effective_loan_date", "pre_emi_interest_period",
          "attachments", "udfd", "disbursal_bank_account"
        ]
      end)
      |> LayoutUtils.attachments_at_bottom()

    table_form =
      [
        "table_form",
        %{
          title: "Deductions",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Deductions",
              render: fn rec -> format_money.(Map.get(rec, :deductions) || Map.get(rec, "deductions")) end
            },
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DisbursalDetailsLive.FormComponent,
              inner_id: "disbursal-details-" <> to_string(application.id || :new),
              layout_key: "disbursal_details_layout",
              layout: disbursal_details_layout,
              module_assigns: %{
                application_id: application.id || Map.get(application, "id"),
                udv: disbursal_esign_udv
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  udv: disbursal_esign_udv
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  disbursal_details: rec,
                  udv: disbursal_esign_udv
                }
              }
            end
          }
        }
      ]

    content_items =
      [
        table_form
      ]

    [
      [
        "deductions",
        ["text", "Deductions"],
        [
          "multi",
          content_items
        ]
      ]
    ]
  end
end

disbursal_esign_encoded = disbursal_esign_ast |> Macro.to_string() |> Base.encode64()


# END REMOVED BLOCK: disbursal_esign_ast

# BEGIN REMOVED BLOCK: sanction_details_ast (original lines 13528-14041)

sanction_details_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

    sanction_details =
      case sanction_details do
        list when is_list(list) -> List.first(list) || %{}
        %{} = rec -> rec
        _ -> %{}
      end
    sanction_details_udv = fn changeset ->
      # Enforce required base fields (schema/UDL)
      changeset =
        Ecto.Changeset.validate_required(
          changeset,
          [:loan_amount, :loan_type, :tenure_type, :rate_of_interest, :tenure],
          message: "This field is required!"
        )

      # Enforce required UDF/UDV fields
      # Note: "Code & Mail ID" fields are required in the form UI, but are not validated here.
      udf_required_fields = [
        "Credit Approved Date*"
      ]

      udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

      Enum.reduce(udf_required_fields, changeset, fn field_name, acc ->
        case Map.fetch(udfd, field_name) do
          {:ok, value} when value in [nil, "", []] ->
            Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
          :error ->
            Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
          _ ->
            acc
        end
      end)
    end
    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_percent = fn value ->
      cond do
        is_float(value) -> :erlang.float_to_binary(value * 1.0, [decimals: 2]) <> "%"
        is_integer(value) -> to_string(value) <> "%"
        value in [nil, "", :undefined] -> "-"
        true -> to_string(value)
      end
    end

    format_bool = fn value ->
      case value do
        true -> "Yes"
        false -> "No"
        nil -> "-"
        other -> to_string(other)
      end
    end

    data = sanction_details

    user_layout =
      DashWeb.SanctionDetailsLive.Utils.default_layout()
      |> Enum.filter(fn [x | _] ->
        x in [
          "loan_amount",
          "loan_type",
          "tenure_type",
          "tenure",
          "rate_of_interest",
          "repayment_instrument",
          "udfd",
          "attachments"
        ]
      end)

    udf = %{
      "sanction_details" => [
        %{"name" => "Credit Approved Date*", "type" => "date"},
        %{"name" => "Agreement Number", "type" => "text"},
        %{"name" => "Asset ID", "type" => "text"},
        %{"name" => "CIF ID", "type" => "text"}
      ]
    }

    # Sanction Checklist Summary (reuse docgen checklist summary)
    sa_udf = Map.get(data || %{}, :udfd) || Map.get(data || %{}, "udfd") || %{}

    status_options = %{
      "KFS Status" => [
        "KFS generated and verified with repayment schedule appended.",
        "KFS not uploaded, preparation required."
      ],
      "Sanction Letter Status" => [
        "Loan sanction terms finalized and approved.",
        "Sanction letter not available."
      ],
      "DPN Status" => [
        "Demand Promissory Note signed and verified.",
        "Demand Promissory Note not uploaded, execution required."
      ],
      "DPN Waiver Letter Status" => [
        "Waiver letter verified and signed by the borrower.",
        "Waiver letter not uploaded, signing required."
      ],
      "TLA Stamp Paper Status" => [
        "Stamp papers for TLA verified and reconciled.",
        "Stamp papers for TLA not shared, allocation required."
      ],
      "TLA Status" => [
        "Term Loan Agreement signed and verified.",
        "TLA not available, signing and upload required."
      ],
      "PG Stamp Paper Status" => [
        "Stamp papers for PG verified and reconciled.",
        " Stamp papers for PG not shared, allocation required."
      ],
      "PG Deed Status" => [
        "Deed of Guarantee signed and verified.",
        "Deed of Guarantee not available, signing required."
      ],
      "Declaration Status" => [
        "Declaration and undertaking signed and verified.",
        "Declaration and undertaking not available, upload required."
      ],
      "NACH Mandate Status" => [
        "NACH mandate completed and utility code registered.",
        "NACH mandate not available, registration required."
      ],
      "Welcome Letter Status" => [
        "Welcome letter prepared and shared with borrower.",
        "Welcome letter not available, generation required."
      ],
      "Fair Practices Code Status" => [
        "Borrower acknowledgment of fair practices verified.",
        "Fair Practices Code acknowledgment missing, upload required."
      ],
      "Indemnity Letter Status" => [
        "Indemnity letter for communication signed and verified.",
        "Indemnity letter not uploaded, signing required."
      ],
      "Self-Declaration Status" => [
        "Borrower self-declaration form signed and verified.",
        "Self-declaration form not available, upload required."
      ],
      "Report Authorization Status" => [
        "Report authorization signed and verified.",
        "Report authorization not available, upload required."
      ],
      "Disbursement Request Status" => [
        "Disbursement request received and verified.",
        "Disbursement request not submitted, upload required."
      ],
      "Borrower Letter Status" => [
        "Borrower's acknowledgment letter verified.",
        "Acknowledgment letter not available, upload required."
      ],
      "Proprietorship Declaration Status" => [
        "Proprietorship declaration signed and verified.",
        "Proprietorship declaration not available, upload required."
      ],
      "Net Worth Certificate Status" => [
        "Net worth certificate verified and uploaded.",
        "Net worth certificate not available, upload required."
      ],
      "Insurance Policy Status" => [
        "Insurance policy details shared.",
        "Insurance policy details not yet shared."
      ],
      "Consent Documentation Status" => [
        "Customer consent document verified and uploaded.",
        "Customer consent document not available, upload required."
      ],
      "Disbursement Note Status" => [
        "Disbursement note verified and ready for release.",
        "Disbursement note not available, final check required."
      ]
    }

    app_id = Map.get(application, :id) || Map.get(application, "id")

    to_list = fn
      list when is_list(list) -> list
      %{} = rec -> [rec]
      _ -> []
    end

    record_id = fn record ->
      Map.get(record, :id) ||
        Map.get(record, "id") ||
        Map.get(record, :uuid) ||
        Map.get(record, "uuid") ||
        Map.get(record, :temp_id) ||
        Map.get(record, "temp_id")
    end

    attachment_name = fn key, info ->
      Map.get(info, "client_name") ||
        Map.get(info, :client_name) ||
        Map.get(info, "filename") ||
        Map.get(info, :filename) ||
        Map.get(info, "name") ||
        Map.get(info, :name) ||
        to_string(key)
    end

    build_attachment_link = fn entity_path ->
      fn record, key, _info ->
        case record_id.(record) do
          nil -> nil
          id -> "/file/#{entity_path}/attachments/#{to_string(id)}/#{key}"
        end
      end
    end

    readonly_form = fn target_module, inner_id, module_assigns ->
      %{
        action_form: [
          target_module: target_module,
          inner_id: inner_id,
          layout_key: "readonly_attachments",
          layout: [],
          module_assigns: module_assigns
        ],
        on_new: nil,
        on_edit: nil
      }
    end

    attachment_column = fn entity_path ->
      link_fun = build_attachment_link.(entity_path)

      %{
        label: "Documents",
        type: :attachments,
        field: :attachments,
        attachment_name: fn _record, key, info -> attachment_name.(key, info) end,
        attachment_link: link_fun,
        attachment_preview_link: link_fun,
        attachment_download_link: link_fun,
        attachment_copy_link: link_fun
      }
    end

    attachments =
      Map.get(data || %{}, :attachments) ||
        Map.get(data || %{}, "attachments") ||
        %{}

    filter_attachments = fn name_contains ->
      matcher = String.downcase(name_contains)

      cond do
        is_map(attachments) ->
          attachments
          |> Enum.filter(fn {key, info} ->
            attachment_name.(key, info)
            |> String.downcase()
            |> String.contains?(matcher)
          end)
          |> Enum.into(%{})

        is_list(attachments) ->
          Enum.filter(attachments, fn info ->
            attachment_name.("attachment", info)
            |> String.downcase()
            |> String.contains?(matcher)
          end)

        true ->
          %{}
      end
    end

    tla_attachments = filter_attachments.("tla")
    audit_attachments = filter_attachments.("audit")

    nach_kin_attachments =
      cond do
        is_map(attachments) ->
          attachments
          |> Enum.filter(fn {key, info} ->
            name =
              attachment_name.(key, info)
              |> String.downcase()

            String.contains?(name, "nach") || String.contains?(name, "kin")
          end)
          |> Enum.into(%{})

        is_list(attachments) ->
          Enum.filter(attachments, fn info ->
            name =
              attachment_name.("attachment", info)
              |> String.downcase()

            String.contains?(name, "nach") || String.contains?(name, "kin")
          end)

        true ->
          %{}
      end

    sanction_id = Map.get(data || %{}, :id) || Map.get(data || %{}, "id")

    sanction_doc_records = [
      %{id: sanction_id, document_type: "Term Loan Agreement (TLA)", attachments: tla_attachments},
      %{id: sanction_id, document_type: "Audit Trail", attachments: audit_attachments},
      %{id: sanction_id, document_type: "NACH/KIN", attachments: nach_kin_attachments}
    ]

    tla_table =
      [
        "table_form",
        %{
          title: "Sanction Details",
          records: sanction_doc_records,
          row_id: fn rec ->
            (Map.get(rec, :document_type) || Map.get(rec, "document_type") || "sanction-doc")
            |> to_string()
          end,
          columns: [
            %{
              label: "Document Type",
              render: fn rec ->
                Map.get(rec, :document_type) || Map.get(rec, "document_type") || "-"
              end
            },
            attachment_column.("sanction_details")
          ],
          form: readonly_form.(
            DashWeb.SanctionDetailsLive.FormComponent,
            "sanction-details-readonly-" <> to_string(app_id || :new),
            %{application_id: app_id}
          ),
          actions: [],
          show_actions: false,
          show_form: false
        }
      ]

    build_kyc_table = fn title, records, attachment_key, form_config ->
      [
        "table_form",
        %{
          title: title,
          records: records,
          row_id: fn record ->
            Map.get(record, :id) ||
              Map.get(record, "id") ||
              Map.get(record, :uuid) ||
              Map.get(record, "uuid") ||
              Map.get(record, :temp_id) ||
              Map.get(record, "temp_id") ||
              to_string(System.unique_integer([:positive]))
          end,
          columns: [
            %{
              label: "Document Type",
              render: fn record ->
                Map.get(record, :document_type) ||
                  Map.get(record, "document_type") ||
                  "-"
              end
            },
            attachment_column.(attachment_key)
          ],
          form: form_config,
          actions: [],
          show_actions: false,
          show_form: false
        }
      ]
    end

    company_tables =
      application
      |> Map.get(:companies, Map.get(application, "companies") || [])
      |> to_list.()
      |> Enum.map(fn company ->
        company_id = record_id.(company)
        name = Map.get(company, :name) || Map.get(company, "name") || "Company"
        applicant_type = Map.get(company, :applicant_type) || Map.get(company, "applicant_type") || "Applicant"
        title = "#{name} - #{applicant_type}"
        kyc_entries =
          (Map.get(company, :company_kyc_info) ||
             Map.get(company, "company_kyc_info") ||
             [])
          |> to_list.()

        build_kyc_table.(
          title,
          kyc_entries,
          "company_kyc_info",
          readonly_form.(
            DashWeb.Company.KycInfoLive.FormComponent,
            "company-kyc-readonly-" <> to_string(company_id || :new),
            %{application_id: app_id, company_id: company_id, company_name: name}
          )
        )
      end)

    partnership_tables =
      application
      |> Map.get(:partnership_firms, Map.get(application, "partnership_firms") || [])
      |> to_list.()
      |> Enum.map(fn partnership ->
        partnership_id = record_id.(partnership)
        name = Map.get(partnership, :name) || Map.get(partnership, "name") || "Partnership Firm"
        applicant_type = Map.get(partnership, :applicant_type) || Map.get(partnership, "applicant_type") || "Applicant"
        title = "#{name} - #{applicant_type}"
        kyc_entries =
          (Map.get(partnership, :partnership_firm_kyc_info) ||
             Map.get(partnership, "partnership_firm_kyc_info") ||
             [])
          |> to_list.()

        build_kyc_table.(
          title,
          kyc_entries,
          "partnership_firm_kyc_info",
          readonly_form.(
            DashWeb.PartnershipFirm.KycInfoLive.FormComponent,
            "partnership-kyc-readonly-" <> to_string(partnership_id || :new),
            %{application_id: app_id, partnership_firm_id: partnership_id, partnership_firm_name: name}
          )
        )
      end)

    sole_prop_tables =
      application
      |> Map.get(:sole_proprietorships, Map.get(application, "sole_proprietorships") || [])
      |> to_list.()
      |> Enum.map(fn sp ->
        sp_id = record_id.(sp)
        name = Map.get(sp, :name) || Map.get(sp, "name") || "Applicant"
        applicant_type = Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type") || "Applicant"
        title = "#{name} - #{applicant_type}"
        kyc_entries =
          (Map.get(sp, :sole_proprietorship_kyc_info) ||
             Map.get(sp, "sole_proprietorship_kyc_info") ||
             [])
          |> to_list.()

        build_kyc_table.(
          title,
          kyc_entries,
          "sole_proprietorship_kyc_info",
          readonly_form.(
            DashWeb.SoleProprietorship.KycInfoLive.FormComponent,
            "sole-prop-kyc-readonly-" <> to_string(sp_id || :new),
            %{application_id: app_id, sole_proprietorship_id: sp_id, sole_proprietorship_name: name}
          )
        )
      end)

    kyc_tables = company_tables ++ partnership_tables ++ sole_prop_tables

    checklist_content = [tla_table] ++ kyc_tables

    section =
      [
        "multi",
        [
          ["text", "View-only: validate the details captured in previous stages."],
          ["text", "Raise any discrepancies via Query; edits are not allowed in this view."],
          [
            "live_component",
            %{
              module: DashWeb.SanctionDetailsLive.ShowEmbedded,
              id: "sanction-details-readonly-#{application.id || Map.get(application, "id") || :new}",
              data: data,
              user_layout: user_layout,
              udf: udf,
              application_permissions: []
            }
          ]
        ] ++ checklist_content
      ]

    [
      [
        "sanction-details",
        ["text", "Sanction Details"],
        section
      ]
    ]
  end
end

sanction_details_encoded = sanction_details_ast |> Macro.to_string() |> Base.encode64()


# END REMOVED BLOCK: sanction_details_ast

# BEGIN REMOVED BLOCK: sanction_checklist_form_docgen_ast (original lines 14211-14410)

sanction_checklist_form_docgen_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias Dash.Applications.SanctionDetails
    alias DashWeb.SanctionDetailsLive.Utils
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id =
      application.id ||
        Map.get(application, "id") ||
        Map.get(application, :application_id) ||
        Map.get(application, "application_id")

    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details") ||
        %{}

    sa_udf = Map.get(sanction_details, :udfd) || Map.get(sanction_details, "udfd") || %{}

    status_fields = [
      {"TLA Status", "TLA Status"}
    ]

    status_options = %{
      "TLA Status" => [
        "Term Loan Agreement signed and verified.",
        "TLA not available, signing and upload required."
      ]
    }

    sanction_checklist_udf_defs = [
      %{"name" => "TLA Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Term Loan Agreement signed and verified.", "TLA not available, signing and upload required."]}
    ]

    checklist_udf_map =
      Enum.map(sanction_checklist_udf_defs, fn %{"name" => name} = defn ->
        type =
          case Map.get(defn, "type") do
            "options" -> ["options", Map.get(defn, "options", [])]
            nil -> "text"
            other -> other
          end

        [name, name, type]
      end)

    checklist_defs = [
      {"Term Loan Agreement (TLA)", "TLA Status"}
    ]

    available_badge = fn ok? -> if ok?, do: ["badge-info", "Available"], else: ["badge-error", "Not Available"] end

    summary_rows =
      Enum.map(checklist_defs, fn {doc_label, status_key} ->
        expected =
          case Map.get(status_options, status_key, []) do
            [first | _] -> first
            _ -> nil
          end

        ok? = Map.get(sa_udf, status_key) == expected

        [
          ["text", doc_label],
          available_badge.(ok?)
        ]
      end)

    summary_header = [["text", "Document Type"], ["text", "Available/Not Available(NA)"]]

    summary_table =
      [
        "table",
        ["Sanction Details", [summary_header | summary_rows]]
      ]

    checklist_layout =
      DashWeb.SanctionDetailsLive.Utils.default_layout()
      |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)
      |> Enum.map(fn
        ["udfd" = f, l, ["map", _t]] ->
          [f, l, ["map", checklist_udf_map]]

        x ->
          x
      end)
      |> LayoutUtils.attachments_at_bottom()

    records =
      case sanction_details do
        %SanctionDetails{} = rec ->
          udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
          id = Map.get(rec, :id) || Map.get(rec, "id")

          attachments = Map.get(rec, :attachments) || Map.get(rec, "attachments") || %{}

          if id || map_size(udfd) > 0 do
            [
              %SanctionDetails{
                rec
                | udfd: udfd,
                  id: id,
                  attachments: attachments,
                  application_id: Map.get(rec, :application_id) || Map.get(rec, "application_id") || app_id
              }
            ]
          else
            []
          end

        %{} = rec ->
          udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
          id = Map.get(rec, :id) || Map.get(rec, "id")
          attachments = Map.get(rec, :attachments) || Map.get(rec, "attachments") || %{}

          if id || map_size(udfd) > 0 do
            [%SanctionDetails{udfd: udfd, id: id, attachments: attachments, application_id: app_id}]
          else
            []
          end

        _ ->
          []
      end

    [
      [
        "sanction-checklist-summary",
        ["text", "Sanction Document Checklist Summary"],
        [
          "multi",
          [
            [
              "table_form",
              %{
                title: "Sanction Document Checklist Summary",
                records: records,
                row_id: fn _rec -> "sanction-checklist-summary" end,
                columns:
                  Enum.map(status_fields, fn {udf_key, label} ->
                    %{
                      label: label,
                      render: fn rec ->
                        udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                        Map.get(udfd, udf_key) || Map.get(udfd, String.to_atom(udf_key), "-") || "-"
                      end
                    }
                  end) ++ [AttachmentHelpers.column("sanction_details")],
                form: %{
                  action_form: [
                    target_module: DashWeb.SanctionDetailsLive.FormComponent,
                    inner_id: "sanction-checklist-" <> to_string(application.id || Map.get(application, "id") || :new),
                    layout_key: "sanction_checklist_layout",
                    layout: checklist_layout,
                    module_assigns: %{
                      application_id: app_id,
                      udf: sanction_checklist_udf_defs
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        application_id: app_id,
                        udf: sanction_checklist_udf_defs
                      }
                    }
                  end,
                  on_edit: fn rec, _ctx ->
                    rec_id = Map.get(rec, :id) || Map.get(rec, "id")

                    %{
                      action: if(rec_id, do: :edit, else: :new),
                      module_assigns:
                        if rec_id do
                          %{
                            application_id: app_id,
                            sanction_details: rec,
                            udf: sanction_checklist_udf_defs
                          }
                        else
                          %{
                            application_id: app_id,
                            udf: sanction_checklist_udf_defs
                          }
                        end
                    }
                  end
                }
              }
            ],
            summary_table
          ]
        ]
      ]
    ]
  end
end


# END REMOVED BLOCK: sanction_checklist_form_docgen_ast

# BEGIN REMOVED BLOCK: sanction_checklist_form_docgen_encoded (original lines 14612-14613)

sanction_checklist_form_docgen_encoded = sanction_checklist_form_docgen_ast |> Macro.to_string() |> Base.encode64()


# END REMOVED BLOCK: sanction_checklist_form_docgen_encoded

# BEGIN REMOVED BLOCK: sanction_letter_fees_ast (original lines 14614-14791)

sanction_letter_fees_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    alias DashWeb.Utils.Layout, as: LayoutUtils
    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

    sanction_details_id =
      case sanction_details do
        nil -> nil
        %{id: id} -> id
        %{"id" => id} -> id
        _ -> nil
      end

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_float = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        float when is_float(float) -> :erlang.float_to_binary(float * 1.0, decimals: 2)
        integer when is_integer(integer) -> to_string(integer)
        other -> to_string(other)
      end
    end

    # Sanction Letter Fees Table
    sanction_letter_fees =
      case sanction_details do
        nil -> []
        %{sanction_letter_fees: fees} when is_list(fees) -> fees
        %{"sanction_letter_fees" => fees} when is_list(fees) -> fees
        %{sanction_letter_fees: %{} = fee} -> [fee]
        %{"sanction_letter_fees" => %{} = fee} -> [fee]
        _ -> []
      end

    sanction_letter_fees_table =
      [
        "table_form",
        %{
          title: "Sanction Letter Fees",
          records: sanction_letter_fees,
          row_id: fn record ->
            case Map.get(record, :id) do
              nil ->
                case Map.get(record, "id") do
                  nil -> to_string(System.unique_integer([:positive]))
                  id -> to_string(id)
                end
              id -> to_string(id)
            end
          end,
          columns: [
            %{
              label: "Fee Type",
              render: fn record ->
                format_text.(Map.get(record, :fee_type) || Map.get(record, "fee_type"))
              end
            },
            %{
              label: "Fee Amount",
              render: fn record ->
                format_money.(Map.get(record, :fee_amount) || Map.get(record, "fee_amount"))
              end
            },
            %{
              label: "Fee Waiver",
              render: fn record ->
                format_money.(Map.get(record, :fee_waiver) || Map.get(record, "fee_waiver"))
              end
            },
            %{
              label: "Net Fees",
              render: fn record ->
                format_money.(Map.get(record, :net_fees) || Map.get(record, "net_fees"))
              end
            },
            %{
              label: "Fee %",
              render: fn record ->
                format_float.(Map.get(record, :fee_loan_percentage) || Map.get(record, "fee_loan_percentage"))
              end
            },
            %{
              label: "Payment Method",
              render: fn record ->
                format_text.(Map.get(record, :payment_method) || Map.get(record, "payment_method"))
              end
            },
            %{
              label: "Stage of Payment",
              render: fn record ->
                format_text.(Map.get(record, :stage_of_payment) || Map.get(record, "stage_of_payment"))
              end
            },
            %{
              label: "Transaction Ref No",
              render: fn record ->
                format_text.(Map.get(record, :transaction_ref_no) || Map.get(record, "transaction_ref_no"))
              end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sanction_letter_fee")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SanctionLetterFeeLive.FormComponent,
              inner_id: "sanction-letter-fees-" <> to_string(sanction_details_id || :new),
              layout_key: "sanction_letter_fees",
              module_assigns: %{
                application_id: application.id || Map.get(application, "id"),
                sanction_details_id: sanction_details_id
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  sanction_details_id: sanction_details_id
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  sanction_details_id: sanction_details_id,
                  sanction_letter_fee: record
                }
              }
            end
          }
        }
      ]

    section =
      [
        "multi",
        [
          ["text", "Record fees associated with the sanction letter including CERSAI, bounce charges, and other fees."],
          sanction_letter_fees_table
        ]
      ]

    [
      [
        "sanction-letter-fees",
        ["text", "Sanction Letter Fees"],
        section
      ]
    ]
  end
end

sanction_letter_fees_encoded = sanction_letter_fees_ast |> Macro.to_string() |> Base.encode64()

# END REMOVED BLOCK: sanction_letter_fees_ast

# BEGIN REMOVED BLOCK: financials_income_ast (original lines 14796-14869)

financials_income_ast = quote do
  fn application, user ->
    run_view = fn encoded ->
      {fun, _} =
        encoded
        |> Base.decode64!()
        |> Code.string_to_quoted!()
        |> Code.eval_quoted()

      fun.(application, user)
    end

    lr = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement")
    lr_udfd =
      case lr do
        nil -> %{}
        rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
      end

    assessment_program = Map.get(lr_udfd, "Assessment Program*")
    sourcing_channel = Map.get(Map.get(application, :udfd) || Map.get(application, "udfd") || %{}, "Sourcing Channel")

    fi_enc = unquote(unified_financial_info_action_encoded)
    gst_enc = unquote(unified_gst_action_encoded)
    pl_enc = unquote(unified_profit_loss_action_encoded)
    bs_enc = unquote(unified_balance_sheet_action_encoded)
    cf_enc = unquote(unified_cash_flow_statement_action_encoded)
    income_src_enc = unquote(unified_income_sources_action_encoded)
    assets_enc = unquote(unified_assets_action_encoded)
    liab_enc = unquote(unified_liabilities_action_encoded)
    other_enc = unquote(sole_prop_other_income_and_expenses_encoded)

    tab = fn id, title, encoded ->
      # run_view returns the sub-action's output: a list of [section_id, label, content]
      # section triples. A tab's content must be a single render node - so unwrap a lone
      # section to its content node, or expose multiple sections as nested tabs. Wrapping
      # the raw section list in ["multi", ...] makes RenderComponent dump it (crash).
      content =
        case run_view.(encoded) do
          [[_sid, _slabel, node]] -> node
          sections when is_list(sections) -> ["tabs", sections]
          other -> other
        end

      [id, ["text", title], content]
    end

    tabs = [
      tab.("itr-financials", "ITR & Financials", fi_enc),
      tab.("pnl", "P&L", pl_enc),
      tab.("balance-sheet", "Balance Sheet", bs_enc),
      tab.("cash-flow", "Cash Flow", cf_enc),
      tab.("income-sources", "Income Sources", income_src_enc),
      tab.("assets", "Assets", assets_enc),
      tab.("liabilities", "Liabilities", liab_enc),
      tab.("gst-returns", "GST Returns", gst_enc),
      tab.("other-income", "Other Income / Cash Sales", other_enc)
    ]

    # assessment_program / sourcing_channel retained for future BRE UX; no tab gating.
    _ = assessment_program
    _ = sourcing_channel

    [
      [
        "financials-income",
        ["text", "Financials & Income"],
        ["tabs", tabs]
      ]
    ]
  end
end

financials_income_encoded = financials_income_ast |> Macro.to_string() |> Base.encode64()

# END REMOVED BLOCK: financials_income_ast

# BEGIN REMOVED BLOCK: deviation_entry_ast (original lines 18628-18785)

deviation_entry_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    deviations_raw =
      Map.get(application, :deviations) ||
        Map.get(application, "deviations")

    deviation_udv = fn changeset ->
      validated_changeset =
        Enum.reduce(
          unquote(Macro.escape(deviation_entry_field_names)),
          changeset,
          fn field_name, acc ->
            v = Ecto.Changeset.get_field(acc, field_name)

            if v in [nil, "", []] do
              Ecto.Changeset.add_error(acc, field_name, "#{field_name} is required")
            else
              acc
            end
          end
        )

      existing_udfd = Ecto.Changeset.get_field(validated_changeset, :udfd) || %{}
      scoped_udfd = Map.put(existing_udfd, "scope", "general")
      Ecto.Changeset.put_change(validated_changeset, :udfd, scoped_udfd)
    end

    records =
      case deviations_raw do
        nil -> []
        list when is_list(list) -> list
        record when is_map(record) -> [record]
        _ -> []
      end
      |> Enum.filter(fn rec ->
        rec_udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
        scope = Map.get(rec_udfd, "scope") || Map.get(rec_udfd, :scope)
        scope == "general"
      end)

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    field_val = fn rec, atom, str ->
      format_text.(Map.get(rec, atom) || Map.get(rec, str))
    end

    deviation_udf_defs = unquote(Macro.escape(deviation_entry_udf_defs))

    deviation_layout = [
      ["type", "Deviation Type", "text"],
      ["reason", "Deviation Related to", "text"],
      ["comments", "Deviation[Description]", "text"],
      [
        "level",
        "Level",
        [
          "options",
          [
            "L1 - AGM",
            "L2 - Director",
            "L3 - MD"
          ]
        ]
      ],
      ["attachments", "Attachments", "files"]
    ]

    table_form =
      [
        "table_form",
        %{
          title: "Deviations",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{label: "Deviation Type", render: fn rec -> field_val.(rec, :type, "type") end},
            %{label: "Deviation Related to", render: fn rec -> field_val.(rec, :reason, "reason") end},
            %{label: "Deviation (Description)", render: fn rec -> field_val.(rec, :comments, "comments") end},
            %{label: "Level", render: fn rec -> field_val.(rec, :level, "level") end},
            AttachmentHelpers.column("deviations")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DeviationsLive.FormComponent,
              inner_id:
                "deviation-entry-" <>
                  to_string(application.id || :new) <>
                  "-" <> Integer.to_string(System.unique_integer([:positive])),
              layout_key: "deviations",
              layout: deviation_layout,
              module_assigns: %{
                application_id: application.id,
                udv: deviation_udv,
                udf: deviation_udf_defs
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id,
                  udv: deviation_udv,
                  udf: deviation_udf_defs
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  deviations: rec,
                  deviation: rec,
                  udv: deviation_udv,
                  udf: deviation_udf_defs
                }
              }
            end
          }
        }
      ]

    [
      [
        "deviation_entry",
        ["text", "Deviations"],
        [
          "multi",
          [
            [
              "text",
              "Max 4 critical deviations per proposal at L1 (Matrix #27). L2 authority is amount-bound to <=₹20L - checker must verify amount, not just role."
            ],
            [
              "text",
              "Use New to add one deviations row with free-text Deviation Type and Deviation Related to values. Capture level (L1/L2/L3). OSP records only."
            ],
            table_form
          ]
        ]
      ]
    ]
  end
end

deviation_entry_encoded = deviation_entry_ast |> Macro.to_string() |> Base.encode64()

# END REMOVED BLOCK: deviation_entry_ast

# BEGIN REMOVED BLOCK: partner_gate_ast (original lines 19414-19516)

partner_gate_ast = quote do
  fn application, _user ->
    alias DashWeb.Utils.Layout, as: LayoutUtils

    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

    app_id = Map.get(application, :id) || Map.get(application, "id")

    partner_udf_defs = [
      %{"name" => "Partner", "type" => "text"},
      %{"name" => "Program Share %", "type" => "number"},
      %{
        "name" => "Partner Decision",
        "type" => "options",
        "prompt" => "Partner decides independently",
        "options" => ["Approved", "Rejected", "Pending"]
      },
      %{"name" => "Partner Reference", "type" => "text"}
    ]

    partner_udf_map =
      Enum.map(partner_udf_defs, fn %{"name" => name} = defn ->
        type =
          case Map.get(defn, "type") do
            "options" -> ["options", Map.get(defn, "options", [])]
            other -> other || "text"
          end

        [name, name, type]
      end)

    partner_layout =
      [["udfd", "Co-Lending Partner Sanction", ["map", partner_udf_map]]]
      |> LayoutUtils.attachments_at_bottom()

    records =
      case sanction_details do
        nil -> []
        list when is_list(list) -> list
        record -> [record]
      end

    udfd_of = fn r -> Map.get(r, :udfd) || Map.get(r, "udfd") || %{} end

    table_form =
      [
        "table_form",
        %{
          title: "Partner Sanction Gate",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{label: "Partner", render: fn rec -> Map.get(udfd_of.(rec), "Partner") || "-" end},
            %{label: "Program Share %", render: fn rec -> to_string(Map.get(udfd_of.(rec), "Program Share %") || "-") end},
            %{label: "Partner Decision", render: fn rec -> Map.get(udfd_of.(rec), "Partner Decision") || "-" end},
            %{label: "Partner Reference", render: fn rec -> Map.get(udfd_of.(rec), "Partner Reference") || "-" end}
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SanctionDetailsLive.FormComponent,
              inner_id: "partner-gate-" <> to_string(app_id || :new),
              layout_key: "sanction_details",
              layout: partner_layout,
              module_assigns: %{application_id: app_id, udf: partner_udf_defs}
            ],
            on_new: fn _ ->
              %{action: :new, module_assigns: %{application_id: app_id, udf: partner_udf_defs}}
            end,
            on_edit: fn rec, _ ->
              %{
                action: :edit,
                module_assigns: %{application_id: app_id, sanction_details: rec, udf: partner_udf_defs}
              }
            end
          }
        }
      ]

    [
      [
        "partner_gate",
        ["text", "Partner Decision"],
        [
          "multi",
          [
            [
              "text",
              "Partner decides independently - never auto-pass (OSP boundary). Dash records only; fund movement stays outside."
            ],
            table_form
          ]
        ]
      ]
    ]
  end
end

partner_gate_encoded = partner_gate_ast |> Macro.to_string() |> Base.encode64()

# END REMOVED BLOCK: partner_gate_ast

# BEGIN REMOVED BLOCK: post_sanction_docs_ast (original lines 19518-19663)

post_sanction_docs_ast = quote do
  fn application, _user ->
    alias DashWeb.Utils.Layout, as: LayoutUtils

    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

    app_id = Map.get(application, :id) || Map.get(application, "id")

    app_udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}
    constitution = Map.get(app_udfd, "Constitution")

    is_partnership? = constitution in ["Partnerships", "Limited liability partnerships"]
    is_company? = constitution in ["One person companies", "Private limited companies", "Public limited companies"]

    show_board_resolution? = is_company? or constitution == "Limited liability partnerships"

    base_docs = [
      %{"name" => "Acknowledged Sanction Letter", "type" => "boolean"},
      %{"name" => "Loan Agreement", "type" => "boolean"},
      %{"name" => "KFS", "type" => "boolean"},
      %{"name" => "Life Insurance Form (optional; waiver L2+)", "type" => "boolean"},
      %{"name" => "ACH Mandate (if no e-NACH)", "type" => "boolean"},
      %{
        "name" => "3 Undated Security Cheques (Ardent Capital Pvt Ltd - Borrower Name, account payee)",
        "type" => "boolean"
      }
    ]

    base_docs =
      if is_partnership? do
        base_docs ++ [%{"name" => "Letter of Authority", "type" => "boolean"}]
      else
        base_docs
      end

    base_docs =
      if show_board_resolution? do
        base_docs ++ [%{"name" => "Board Resolution", "type" => "boolean"}]
      else
        base_docs
      end

    docs_udf_map =
      Enum.map(base_docs, fn %{"name" => name} = defn ->
        type =
          case Map.get(defn, "type") do
            "options" -> ["options", Map.get(defn, "options", [])]
            nil -> "text"
            other -> other
          end

        [name, name, type]
      end)

    docs_layout = [["udfd", "Post-Sanction Documents", ["map", docs_udf_map]]]

    records =
      case sanction_details do
        nil -> []
        list when is_list(list) -> list
        record -> [record]
      end

    udfd_of = fn r -> Map.get(r, :udfd) || Map.get(r, "udfd") || %{} end

    format_bool = fn label, rec ->
      case Map.get(udfd_of.(rec), label) do
        true -> "Yes"
        false -> "No"
        nil -> "-"
        other -> to_string(other)
      end
    end

    table_form =
      [
        "table_form",
        %{
          title: "Post-Sanction Documents",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns:
            Enum.map(base_docs, fn %{"name" => label} ->
              %{label: label, render: fn rec -> format_bool.(label, rec) end}
            end),
          form: %{
            action_form: [
              target_module: DashWeb.SanctionDetailsLive.FormComponent,
              inner_id: "post-sanction-docs-" <> to_string(app_id || :new),
              layout_key: "sanction_details",
              layout: docs_layout,
              module_assigns: %{application_id: app_id, udf: base_docs}
            ],
            on_new: fn _ ->
              %{action: :new, module_assigns: %{application_id: app_id, udf: base_docs}}
            end,
            on_edit: fn rec, _ ->
              %{
                action: :edit,
                module_assigns: %{application_id: app_id, sanction_details: rec, udf: base_docs}
              }
            end
          }
        }
      ]

    constitution_note =
      cond do
        is_partnership? and show_board_resolution? ->
          "Constitution includes Partnership and Company/LLP - Letter of Authority and Board Resolution required."

        is_partnership? ->
          "Partnership constitution - Letter of Authority row is required."

        show_board_resolution? ->
          "Company/LLP constitution - Board Resolution row is required."

        true ->
          "Document checklist for current constitution tree."
      end

    [
      [
        "post_sanction_docs",
        ["text", "Post-Sanction Docs"],
        [
          "multi",
          [
            [
              "text",
              constitution_note
            ],
            table_form
          ]
        ]
      ]
    ]
  end
end

post_sanction_docs_encoded = post_sanction_docs_ast |> Macro.to_string() |> Base.encode64()

# END REMOVED BLOCK: post_sanction_docs_ast

# BEGIN REMOVED BLOCK: credit_review_detail_views (original lines 20413-20441)

credit_review_detail_views = [
  ["Loan Requirement", loan_requirements_encoded],
  ["Borrower Details", create_entities_action_encoded],
  ["Ownership Info", unified_ownership_info_action_encoded],
  ["KYC/KYB", unified_kyc_info_action_encoded],
  ["Business Details", unified_business_info_action_encoded],
  ["Business Address", unified_office_address_action_encoded],
  ["Credit Information", unified_credit_info_action_encoded],
  ["Existing Loans", unified_existing_loans_action_encoded],
  ["Banking Details", unified_bank_account_action_encoded],
  ["Banking Analysis", unified_banking_analysis_action_encoded],
  ["Banking Breakdowns", unified_banking_breakdowns_action_encoded],
  ["ITR & Financials", unified_financial_info_action_encoded],
  ["P&L", unified_profit_loss_action_encoded],
  ["Balance Sheet", unified_balance_sheet_action_encoded],
  ["Cash Flow", unified_cash_flow_statement_action_encoded],
  ["Income Sources", unified_income_sources_action_encoded],
  ["Assets", unified_assets_action_encoded],
  ["Liabilities", unified_liabilities_action_encoded],
  ["GST Returns", unified_gst_action_encoded],
  ["Other Income / Cash Sales", sole_prop_other_income_and_expenses_encoded],
  ["Sister Concern Business Info", sister_concern_businfo_encoded],
  ["Sister Concern Banking", sister_concern_banking_encoded],
  ["Sister Concern ITR", sister_concern_itr_encoded],
  ["Verification Details", unified_verification_details_action_encoded],
  ["PD", pd_action_encoded],
  ["Deviations", deviation_entry_encoded]
]


# END REMOVED BLOCK: credit_review_detail_views

