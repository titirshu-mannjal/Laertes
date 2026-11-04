
################################ BRE LOGIC START #################################


# Since protocol implementation isn't working in this context,
# we'll ensure no ApplicationAttachment structs exist in the data that gets JSON encoded.
# Apply comprehensive cleanup RIGHT AT THE BEGINNING to prevent any JSON encoding issues.
comprehensive_cleanup = fn cleanup_fn, value ->
  cond do
    is_struct(value) and value.__struct__ == Dash.Applications.ApplicationAttachment ->
      %{
        id: Map.get(value, :id, ""),
        key: Map.get(value, :key, ""),
        attachment: Map.get(value, :attachment, %{}),
        marked_for_deletion: Map.get(value, :marked_for_deletion, false),
        local_deleted: Map.get(value, :local_deleted, false),
        source: Map.get(value, :source, ""),
        local_sync_status: Map.get(value, :local_sync_status, nil),
        application_id: Map.get(value, :application_id, ""),
        inserted_at: Map.get(value, :inserted_at, nil),
        updated_at: Map.get(value, :updated_at, nil)
      }

    is_struct(value) ->
      cleaned_struct =
        value
        |> Map.from_struct()
        |> Enum.reduce(%{}, fn {k, v}, acc ->
          Map.put(acc, k, cleanup_fn.(cleanup_fn, v))
        end)

      Map.merge(value, cleaned_struct)

    is_list(value) ->
      Enum.map(value, fn item -> cleanup_fn.(cleanup_fn, item) end)

    is_map(value) ->
      Enum.reduce(value, %{}, fn {k, v}, acc ->
        Map.put(acc, k, cleanup_fn.(cleanup_fn, v))
      end)

    true ->
      value
  end
end

# Final comprehensive cleanup before finishing to ensure no ApplicationAttachment structs remain
final_cleanup = fn cleanup_fn, value ->
  cond do
    is_struct(value) and value.__struct__ == Dash.Applications.ApplicationAttachment ->
      %{
        id: Map.get(value, :id, ""),
        key: Map.get(value, :key, ""),
        attachment: Map.get(value, :attachment, %{}),
        marked_for_deletion: Map.get(value, :marked_for_deletion, false),
        local_deleted: Map.get(value, :local_deleted, false),
        source: Map.get(value, :source, ""),
        local_sync_status: Map.get(value, :local_sync_status, nil),
        application_id: Map.get(value, :application_id, ""),
        inserted_at: Map.get(value, :inserted_at, nil),
        updated_at: Map.get(value, :updated_at, nil)
      }

    is_list(value) ->
      Enum.map(value, fn item -> cleanup_fn.(cleanup_fn, item) end)

    is_map(value) and not is_struct(value) ->
      Enum.reduce(value, %{}, fn {k, v}, acc ->
        Map.put(acc, k, cleanup_fn.(cleanup_fn, v))
      end)

    true ->
      value
  end
end

info = comprehensive_cleanup.(comprehensive_cleanup, info)
# Drop list field; attachment payloads for downloads come from info.application.attachments + nested maps
info = Map.delete(info, :application_attachments)

borrowers = Map.get(info.application, :borrowers, [])
companies = Map.get(info.application, :companies, [])
partnership_firms = Map.get(info.application, :partnership_firms, [])
sole_proprietorships = Map.get(info.application, :sole_proprietorships, [])

cm_average_bank_balance = 100_000
pf_average_bank_balance = 100_000
sp_average_bank_balance = 100_000
sales_threshold = 10_000
credit_score = 725
avg_monthly_credits = 10
avg_monthly_debits = 5
account_balance_threshold = 50_000
loan_amount_limiter = 500_000
loan_purpose_list = ["Inventory purchase", "Working capital for business", "Small capex for business expansion", "Loan consolidation for all micro finance loans for single obligation"]
bkyc_list = ["Udhyam"]

# Util functions - TODO - move to code base
# Converts money struct to amount value
return_amount = fn x ->
  case x do
    nil -> 0
    %{amount: val} when is_number(val) -> val/100
    %{amount: val} when is_nil(val) -> 0
    _ -> 0
  end
end

# Loan amount converted from money struct
loan_amount = Map.get((info.application || %{}).loan_requirement || %{}, :applied_loan_amount, %{amount: 0}) |> return_amount.()

# Date difference from today
date_diff_today = fn
  x ->
    if x == nil, do: 0, else: Date.diff(Date.utc_today(), x)
end

# Date difference between 2 dates
date_diff = fn
  x, y ->
    if x == nil or y == nil, do: 0, else: Date.diff(y, x)
end

# Calculate Age from birthday
calculate_age = fn
  x ->
    if x == nil, do: 0, else: ((Date.diff(Date.utc_today(), x)) / 365) |> floor
end

to_bool = fn
  x -> if x not in ["false", nil], do: true, else: false
end

# Calculate interest rate using loan amount, annual interest rate and tenure in months
calculate_emi = fn
  amount, annual_interest_rate, tenure_in_months ->
    monthly_interest_rate = annual_interest_rate / (12 * 100)
    numerator = amount * monthly_interest_rate * :math.pow(1 + monthly_interest_rate, tenure_in_months)
    denominator = :math.pow(1 + monthly_interest_rate, tenure_in_months) - 1
    emi = numerator / denominator
    emi
end

udf = fn
  data ->
    Map.get(data || %{}, :udfd, %{}) || %{}
end

# Validator function to check if a param in the udf map is nil or empty
validate_udf_params = fn udf, param, val ->
  value = Map.get(udf, param, nil)
  if value not in [nil, ""] and value == val, do: true, else: false
end

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"]

# Enrich the existing check with the first failing summary rule; do not create another check.
reference_check = fn current_info, title, status, rows ->
  failed_row = Enum.find(rows || [], fn row ->
    case Enum.at(row, 2) do
      [_, row_status] when row_status in ["Deviation", "Fail", "Failed", "Incomplete", "Incomplete Data"] -> true
      _ -> false
    end
  end)

  details =
    case {status, failed_row} do
      {:failed, [rule, result, _row_status, next_step | rest]} ->
        policy_reference = List.first(rest) || ""
        %{
          "failure_reason" => "#{rule}: #{result}",
          "impact" => "#{rule} did not meet the configured reference#{if policy_reference != "", do: " (#{policy_reference})", else: ""}.",
          "next_step" => if(is_binary(next_step), do: next_step, else: "Review the related rule and supporting data."),
          "expected" => policy_reference,
          "actual" => result
        }

      {:failed, _} ->
        %{
          "failure_reason" => "One or more rules in this section did not pass.",
          "impact" => "This section requires attention before related work can proceed.",
          "next_step" => "Review the section summary and correct the failing data.",
          "expected" => "All configured rules pass",
          "actual" => "One or more rules did not pass"
        }

      _ ->
        %{
          "impact" => "All configured rules for this section passed.",
          "expected" => "All configured rules pass",
          "actual" => "All configured rules passed"
        }
    end

  check_result = fn _application, _current_user ->
    Map.merge(%{"title" => title, "status" => if(status == :failed, do: "failed", else: "passed"), "required" => true}, details)
  end

  func_check(
    current_info,
    title,
    check_result,
    required: true,
    failure_reason: Map.get(details, "failure_reason"),
    impact: Map.get(details, "impact"),
    next_step: Map.get(details, "next_step")
  )
end


# Define download export type (used by summary download buttons)
application_attachment_export = :file_download
download_text = "Download Attachments"

# FILE COLLECTION MAPS (for download buttons)
# Application-level attachments (same as A UBL bre_summary.exs) — often where KYC docs land for zip export
files = %{}

files =
  Enum.reduce(
    Map.get(info.application || %{}, :attachments) ||
      Map.get(info.application || %{}, "attachments") ||
      %{},
    files,
    fn {key, attachment_item}, acc ->
    path_key =
      Map.get(attachment_item, :s3_path) ||
        Map.get(attachment_item, "s3_path") ||
        key

    attachment_data = %{path_key => attachment_item}

    Map.merge(acc, attachment_data)
  end)

# DEMOGRAPHICS FILES - KYC documents from sole_proprietorship_kyc_info (atom + string keys, A UBL-aligned)
demographics_files =
  Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
    kyc_infos =
      Map.get(sp || %{}, :sole_proprietorship_kyc_info) ||
        Map.get(sp || %{}, "sole_proprietorship_kyc_info") ||
        []

    Enum.reduce(List.wrap(kyc_infos), acc, fn kyc_info, acc2 ->
      attachments =
        Map.get(kyc_info || %{}, :attachments) || Map.get(kyc_info || %{}, "attachments")

      if attachments && is_map(attachments), do: Map.merge(acc2, attachments), else: acc2
    end)
  end)

# Merge app-level + per-KYC maps so the DEMOGRAPHICS zip is never empty when either side has files
demographics_files = Map.merge(files, demographics_files)

# BANKING-OVERALL & BUSINESS AND REFERENCES downloads (atom + string keys; align with A UBL bre_summary)
merge_bank_attachment_map = fn record, acc ->
  att = Map.get(record, :attachments) || Map.get(record, "attachments")
  if att && is_map(att), do: Map.merge(acc, att), else: acc
end

# BANKING & INCOME FILES
banking_income_files =
  Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
    financial_info_raw =
      Map.get(sp, :sole_proprietorship_financial_info) ||
        Map.get(sp, "sole_proprietorship_financial_info")

    financial_info =
      case financial_info_raw do
        list when is_list(list) -> List.first(list) || %{}
        %{} = m -> m
        _ -> %{}
      end

    bank_accounts =
      Map.get(financial_info, :sole_proprietorship_bank_accounts) ||
        Map.get(financial_info, "sole_proprietorship_bank_accounts") || []

    itr_financials =
      Map.get(financial_info, :sole_proprietorship_itr_and_financials) ||
        Map.get(financial_info, "sole_proprietorship_itr_and_financials") || []

    salaries =
      Map.get(financial_info, :sole_proprietorship_salary) ||
        Map.get(financial_info, "sole_proprietorship_salary") || []

    other_income_expenses =
      Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
        Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") || []

    banking_files = acc

    banking_files = Enum.reduce(bank_accounts, banking_files, merge_bank_attachment_map)

    banking_files =
      Enum.reduce(bank_accounts, banking_files, fn bank_account, acc2 ->
        analyses =
          Map.get(bank_account, :sole_proprietorship_banking_analysis) ||
            Map.get(bank_account, "sole_proprietorship_banking_analysis") || []

        Enum.reduce(analyses, acc2, merge_bank_attachment_map)
      end)

    banking_files = Enum.reduce(itr_financials, banking_files, merge_bank_attachment_map)
    banking_files = Enum.reduce(salaries, banking_files, merge_bank_attachment_map)
    Enum.reduce(other_income_expenses, banking_files, merge_bank_attachment_map)
  end)

# BUSINESS AND REFERENCES FILES
business_files =
  Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
    business_info_list =
      Map.get(sp, :sole_proprietorship_business_info) ||
        Map.get(sp, "sole_proprietorship_business_info") || []

    verification_list =
      Map.get(sp, :sole_proprietorship_verification_details) ||
        Map.get(sp, "sole_proprietorship_verification_details") || []

    business_files_acc = Enum.reduce(business_info_list, acc, merge_bank_attachment_map)
    Enum.reduce(verification_list, business_files_acc, merge_bank_attachment_map)
  end)

# CREDIT BUREAU FILES (required map; not used for download buttons in sections)
credit_bureau_files =
  Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
    credit_infos =
      case Map.get(sp || %{}, :sole_proprietorship_credit_info) || Map.get(sp || %{}, "sole_proprietorship_credit_info") do
        list when is_list(list) -> list
        %{} = one -> [one]
        _ -> []
      end

    Enum.reduce(credit_infos, acc, fn credit_info, acc2 ->
      attachments = Map.get(credit_info || %{}, :attachments) || Map.get(credit_info || %{}, "attachments")
      if attachments && is_map(attachments), do: Map.merge(acc2, attachments), else: acc2
    end)
  end)

# Application-level attachments in every section zip (matches DEMOGRAPHICS merge above)
banking_income_files = Map.merge(files, banking_income_files)
business_files = Map.merge(files, business_files)

# ================================================================
# ACTION AST DEFINITIONS + ENCODING (copied from mudra reference)
# ================================================================

# Create Sole Proprietorship AST for DEMOGRAPHICS
create_sole_prop_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = Map.get(application, :sole_proprietorships, []) || []

    table_form =
      [
        "table_form",
        %{
          title: "Sole Proprietorships",
          records: sole_props,
          row_id: fn record ->
            record_id =
              Map.get(record, :id) ||
                Map.get(record, "id") ||
                Map.get(record, :uuid) ||
                Map.get(record, "uuid") ||
                Map.get(record, :temp_id) ||
                Map.get(record, "temp_id")

            record_id
            |> case do
              nil -> to_string(System.unique_integer([:positive]))
              other -> to_string(other)
            end
          end,
          columns: [
            %{label: "Name(Applicant Type)", render: fn record ->
                name =
                  Map.get(record, :name) ||
                    Map.get(record, "name") ||
                    "-"

                applicant_type =
                  Map.get(record, :applicant_type) ||
                    Map.get(record, "applicant_type")

                case {name, applicant_type} do
                  {"-", _} -> "-"
                  {name_val, nil} -> name_val
                  {name_val, type} -> "#{name_val} (#{type})"
                end
              end},
            %{label: "Mobile", render: fn record ->
                Map.get(record, :mobile_number) ||
                  Map.get(record, "mobile_number") ||
                  "-"
              end},
            %{label: "Gender", render: fn record ->
                Map.get(record, :gender) ||
                  Map.get(record, "gender") ||
                  "-"
              end},
            %{label: "Age", render: fn record ->
                calculate_age = fn dob ->
                  case dob do
                    %Date{} = date ->
                      today = Date.utc_today()
                      age = Date.diff(today, date) / 365.25
                      trunc(age)

                    date_string when is_binary(date_string) ->
                      case Date.from_iso8601(date_string) do
                        {:ok, date} ->
                          today = Date.utc_today()
                          age = Date.diff(today, date) / 365.25
                          trunc(age)

                        _ ->
                          nil
                      end

                    _ ->
                      nil
                  end
                end

                dob =
                  Map.get(record, :dob) ||
                    Map.get(record, "dob") ||
                    Map.get(record, :date_of_birth) ||
                    Map.get(record, "date_of_birth")

                case dob do
                  nil ->
                    Map.get(record, :age) ||
                      Map.get(record, "age") ||
                      "-"

                  dob_value ->
                    calculated_age = calculate_age.(dob_value)

                    case calculated_age do
                      nil -> "-"
                      age -> to_string(age)
                    end
                end
              end},
            %{label: "Relationship with Applicant", render: fn record ->
                Map.get(record, :relationship_with_applicant) ||
                  Map.get(record, "relationship_with_applicant") ||
                  "-"
            end},
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorships")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SoleProprietorship.SoleProprietorshipLive.FormComponent,
              inner_id: "sole-proprietorship-" <> to_string(application.id || :new),
              layout_key: "sole_proprietorships",
              module_assigns: %{
                application_id: application.id
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  sole_proprietorship: record
                }
              }
            end
          }
        }
      ]

    [
      [
        "create_sp",
        ["text", "Create Sole Proprietorship"],
        [
          "multi",
          [
            ["text", "Review existing sole proprietorships and add or edit records.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

create_sole_prop_encoded = create_sole_prop_ast |> Macro.to_string() |> Base.encode64()

# Bank Info AST for BANKING-OVERALL
sole_prop_bank_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = sp.id || :new
        tab_id = to_string(sp_id)

        financial_info =
          case Map.get(sp, :sole_proprietorship_financial_info) do
            list when is_list(list) -> List.first(list)
            %{} = info -> info
            _ -> nil
          end

        financial_info_id = financial_info && financial_info.id

        bank_accounts =
          case financial_info do
            nil -> []
            info ->
              case Map.get(info, :sole_proprietorship_bank_accounts) do
                list when is_list(list) -> list
                %{} = account -> [account]
                _ -> []
              end
          end

        table_form =
          [
            "table_form",
            %{
              title: "Bank Accounts",
              records: bank_accounts,
              row_id: &(&1.id),
              columns: [
                %{label: "Bank", render: fn record -> record.bank_name || "-" end},
                %{label: "Account Number", render: fn record -> record.account_number || "-" end},
                %{label: "Type", render: fn record -> record.account_type || "-" end},
                %{label: "Repayment?", render: fn record -> if(record.repayment_account, do: "Yes", else: "No") end},
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_bank_accounts")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.FormComponent,
                  inner_id: "bank-account-" <> tab_id,
                  layout_key: "sole_proprietorship_bank_accounts",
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
                      sole_proprietorship_bank_account: record
                    }
                  }
                end
              }
            }
          ]

        table_section =
          [
            "multi",
            [
              ["text", "Review and manage bank account details for this sole proprietorship.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]

        [
          "bank-accounts-" <> tab_id,
          ["text", sp.name || "Sole Proprietor"],
          table_section
        ]
      end)
      |> case do
        [] ->
          [[
            "no-bank-info",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding banking information."]
          ]]

        data ->
          data
      end

    [["sole-prop-bank", ["text", "Banking Information"], ["tabs", tabs]]]
  end
end

sole_prop_bank_info_encoded = sole_prop_bank_info_ast |> Macro.to_string() |> Base.encode64()

# Credit Info AST for form actions
sole_prop_credit_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = sp.id || :new
        tab_id = to_string(sp_id)

        credit_infos =
          case Map.get(sp, :sole_proprietorship_credit_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Credit Information",
              records: credit_infos,
              row_id: &(&1 && (&1.id || Map.get(&1, "id")) || to_string(System.unique_integer([:positive]))),
              columns: [
                %{label: "Bureau", render: fn record -> Map.get(record, :credit_bureau) || Map.get(record, "credit_bureau") || "-" end},
                %{label: "Score", render: fn record -> Map.get(record, :credit_score) || Map.get(record, "credit_score") || "-" end},
                %{label: "Score Date", render: fn record ->
                    case Map.get(record, :scored_score_date) || Map.get(record, "scored_score_date") do
                      nil -> "-"
                      date -> Date.to_string(date)
                    end
                  end},
                %{label: "Consent", render: fn record ->
                    value =
                      case record.udfd do
                        %{} = udfd -> Map.get(udfd, "Consent to share credit information")
                        _ -> nil
                      end

                    value = value || Map.get(record, "Consent to share credit information")

                    case value do
                      true -> "Yes"
                      false -> "No"
                      nil -> "-"
                      other -> to_string(other)
                    end
                end},
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_credit_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.CreditInfoLive.FormComponent,
                  inner_id: "credit-info-" <> tab_id,
                  layout_key: "sole_proprietorship_credit_info",
                  module_assigns: %{
                    sole_proprietorship_id: sp.id,
                    sole_proprietorship_name: sp.name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{}
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      credit_info: record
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
              ["text", "Capture bureau pulls, scores, and consent history for this proprietor.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]

        [
          "credit-info-" <> tab_id,
          ["text", sp.name || "Sole Proprietor"],
          section
        ]
      end)
      |> case do
        [] ->
          [[
            "no-credit-info",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding credit information."]
          ]]

        data ->
          data
      end

    [["sole-prop-credit", ["text", "Credit Information"], ["tabs", tabs]]]
  end
end

sole_prop_credit_info_encoded = sole_prop_credit_info_ast |> Macro.to_string() |> Base.encode64()

full_application_export_ast = quote do
  fn application, user ->
    user_role = Dash.Roles.get_user_role!(user.id, application.product_id)
    role_info = Map.get(user_role || %{}, :role, %{})
    current_stage = Dash.Applications.get_current_stage(application)
    role_permissions = role_info |> Map.get(:permissions, %{})
    stage_permissions = role_permissions |> Map.get(current_stage, %{})
    act_permissions = stage_permissions |> Map.get("actions", [])
    has_full_export_permission = "Full Application Export" in act_permissions

    export_template_folder = [
      "folder",
      "Export Templates",
      [
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Application Form.docx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["convert_to_pdf", {:jq, ".output"}],
                ["rename", {:jq, ".output"}, "Application Form.pdf"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Loan Docs.docx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["convert_to_pdf", {:jq, ".output"}],
                ["rename", {:jq, ".output"}, "Loan Docs.pdf"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Query.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Query.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "((.application.companies // .companies // []) | if type == \"array\" then . else (to_entries | map(.value)) end | length) as $n | (if .application then .application else . end) as $app | if $n > 0 then [$app.product.export_application_templates // {} | to_entries[] | .value | select((.client_name == \"Companies_export_template.xlsx\") or (.client_name == \"Company_export_template.xlsx\"))] else [] end"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Companies_export_template.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "((.application.sole_proprietorships // .sole_proprietorships // []) | if type == \"array\" then . else (to_entries | map(.value)) end | length) as $n | (if .application then .application else . end) as $app | if $n > 0 then [$app.product.export_application_templates // {} | to_entries[] | .value | select((.client_name == \"SoleProp__Export_Template.xlsx\") or (.client_name == \"SoleProp_Export_Template.xlsx\"))] else [] end"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "SoleProp_Export_Template.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "((.application.partnership_firms // .partnership_firms // []) | if type == \"array\" then . else (to_entries | map(.value)) end | length) as $n | (if .application then .application else . end) as $app | if $n > 0 then [$app.product.export_application_templates // {} | to_entries[] | .value | select((.client_name == \"Partnership_Export_Template.xlsx\") or (.client_name == \"Partnership_export_template.xlsx\"))] else [] end"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Partnership_Export_Template.xlsx"]
              ]
            ]
          ]
        ]
      ]
    ]
    default_zip_name = {:jq, "\"\\(.application.primary_borrower)_\\(.application.id).zip\""}
    base_cfg = Dash.Automation.Helpers.DocumentExportHelper.export_documents_config(application, user, [])
    # Prepend Export Templates to zip items; work with any structure that has ["zip", name, items]
    prepend_export_templates = fn
      ["zip", zip_name, zip_items] when is_list(zip_items) ->
        existing = Enum.reject(zip_items, fn
          ["folder", "Export Templates" | _] -> true
          ["folder", "Exported Templates" | _] -> true
          _ -> false
        end)
        ["zip", zip_name, [export_template_folder | existing]]
      other ->
        other
    end
    walk_prepend = fn
      walk, ["zip", zip_name, zip_items] when is_list(zip_items) ->
        prepend_export_templates.(["zip", zip_name, zip_items])
      walk, [h | t] ->
        [walk.(walk, h) | Enum.map(t, &walk.(walk, &1))]
      _, term ->
        term
    end
    export_documents_config =
      cond do
        is_nil(base_cfg) ->
          ["download_link", [["zip", default_zip_name, [export_template_folder]]]]
        is_list(base_cfg) ->
          updated = walk_prepend.(walk_prepend, base_cfg)
          # If walk didn't find a zip, try get_in fallback
          zip_items = get_in(updated, [Access.at(1), Access.at(0), Access.at(2)])
          if is_list(zip_items) and length(zip_items) > 0 and hd(zip_items) == export_template_folder do
            updated
          else
            zip_items_fallback = get_in(base_cfg, [Access.at(1), Access.at(0), Access.at(2)])
            if is_list(zip_items_fallback) do
              existing = Enum.reject(zip_items_fallback, fn
                ["folder", "Export Templates" | _] -> true
                ["folder", "Exported Templates" | _] -> true
                _ -> false
              end)
              put_in(base_cfg, [Access.at(1), Access.at(0), Access.at(2)], [export_template_folder | existing])
            else
              ["download_link", [["zip", default_zip_name, [export_template_folder]]]]
            end
          end
        true ->
          ["download_link", [["zip", default_zip_name, [export_template_folder]]]]
      end
    if has_full_export_permission do
      [
        [
          "export_application",
          ["text", "Export Full Application"],
          [
            "multi",
            [
              [
                "text",
                "Complete application export with all documents (Application Exports, attachments, Loan Requirement, Loan Application Fees, Vehicle Info, Workflow Details, Messages, Queries, Property Info, Sanction Details, Disbursal Details, Companies, Partnership Firms, Sole Proprietorships).",
                [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
              ],
              [
                "live_component",
                %{
                  module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                  id: "full-export-#{application.id}-#{Ecto.UUID.generate()}",
                  export_documents_config: export_documents_config
                }
              ]
            ]
          ]
        ]
      ]
    else
      [
        [
          "export_application",
          ["text", "Export Full Application"],
          ["text", "No permission to export full application" ] ]
      ]
    end
  end
end
full_application_export_encoded = full_application_export_ast |> Macro.to_string() |> Base.encode64()

sp_demographics = []
sp_banking = []
sp_business = []
sp_income = []
net_income = 0
obligations = 0

sp_applicant_list = Enum.filter(sole_proprietorships || [], fn sp ->
  Map.get(sp || %{}, :applicant_type, "") == "Applicant"
end) || []

# Define immediate family relationships
immediate_family = ["Parent", "Child", "Spouse", "Sibling", "Mother", "Father", "Son", "Daughter", "Wife", "Husband", "Brother", "Sister"]

# Gender and Co-Applicant Relationship Check (executed once, not per sole_proprietorship)
# Get all co-applicants
co_applicants = Enum.filter(sole_proprietorships || [], fn x ->
  Map.get(x || %{}, :applicant_type, "") == "Co-Applicant"
end)

# Check for female applicant/co-applicant
has_female = Enum.any?(sole_proprietorships || [], fn x ->
  Map.get(x || %{}, :gender, "") == "Female"
end)

# Check co-applicant relationships
valid_relationship = Enum.any?(co_applicants, fn co_app ->
  Map.get(co_app || %{}, :relationship_with_applicant, "") in immediate_family
end)

gender_coapplicant_result = cond do
  # All conditions met
  length(co_applicants) > 0 and has_female and valid_relationship ->
    [["Gender & Co-Applicant",
      "All Requirements Met",
      ["badge-success", "Pass"],
      "Female applicant and valid co-applicant relationship verified",
      "Co-Applicant Required Section"]]

  # No co-applicant
  length(co_applicants) == 0 ->
    [["Gender & Co-Applicant",
      "Missing Co-Applicant",
      ["badge-warning", "Deviation"],
      "Co-applicant is mandatory",
      "Co-Applicant Required Section"]]

  # No female applicant/co-applicant
  not has_female ->
    [["Gender & Co-Applicant",
      "No Female Applicant",
      ["badge-warning", "Deviation"],
      "At least one female applicant/co-applicant required",
      "Co-Applicant Required Section"]]

  # Invalid relationship
  not valid_relationship ->
    [["Gender & Co-Applicant",
      "Invalid Co-Applicant Relationship",
      ["badge-warning", "Deviation"],
      "Co-applicant must be an immediate family member",
      "Co-Applicant Required Section"]]

  # Catch all other cases
  true ->
    [["Gender & Co-Applicant",
      "Requirements Not Met",
      ["badge-warning", "Deviation"],
      "Check female applicant and co-applicant relationship requirements",
      "Co-Applicant Required Section"]]
end

sp_demographics = sp_demographics ++ gender_coapplicant_result

# Residential Ownership Check
sp_demographics = Enum.reduce(sp_applicant_list || [], sp_demographics, fn sp, acc ->
  # Get family info and KYC detailsFbre
  family_info = Map.get(sp || %{}, :sole_proprietorship_family_info, %{})
  kyc_info = Map.get(sp || %{}, :sole_proprietorship_kyc_info, []) || []

  # Check for ownership proof documents
  has_ownership_proof = Enum.any?(kyc_info, fn ki ->
    doc_type = Map.get(ki || %{}, :document_type, "")
    verification_status = Map.get(ki || %{}, :verification_status, "")

    # Check if document is ownership proof and verified
    doc_type in ["Electricity Bill", "Water Bill", "Gas Bill", "Property Tax Receipt", "telephone bill", "certificate from governing body"] &&
    verification_status == "Yes"
  end)

  sp_name = Map.get(sp || %{}, :name, "Unknown")
  if has_ownership_proof do
    acc ++ [["Resi Ownership",
            "Ownership Proof Verified - " <> sp_name,
            ["badge-success", "Pass"],
            "Residence ownership proof verified",
            "Negative/Caution Profiles Section & Business & Reference Section"]]
  else
    acc ++ [["Resi Ownership",
            "Missing Ownership Proof - " <> sp_name,
            ["badge-warning", "Deviation"],
            "ownership proof not available/verified",
            "Negative/Caution Profiles Section & Business & Reference Section"]]
  end
end)

# Banking rules
loan_requirement = Map.get(info.application || %{}, :loan_requirement, %{}) || %{}

# ========== FOIR CALCULATION - COMPREHENSIVE LOGIC ==========
# Helper function to round numbers (handles both integers and floats)
round_value = fn value, decimals ->
  case value do
    nil -> 0.0
    val when is_number(val) -> val |> Kernel.*(1.0) |> Float.round(decimals)
    _ -> 0.0
  end
end

# Helper to extract amount from various formats (converts to rupees)
# This is more comprehensive than return_amount - handles Money structs, nil, etc.
extract_amount_rupees = fn value ->
  case value do
    nil -> 0
    %Money{} = money -> div(money.amount, 100)
    %{amount: val} when is_number(val) -> val/100
    %{amount: val} when is_nil(val) -> 0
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

# Industry Margin Mapping
industry_margins = %{
  "Agri cultivation" => %{urban: 75, rural: 75},
  "Dairy / Milk production" => %{urban: 65, rural: 65},
  "Allied agri activities" => %{urban: 55, rural: 55},
  "Retail Trade" => %{urban: 25, rural: 25},
  "Wholesale Trade" => %{urban: 15, rural: 15},
  "Manufacturing" => %{urban: 30, rural: 30},
  "Services / Job works" => %{urban: 45, rural: 45},
  "Salary / Rental / Pension / Interest" => %{urban: 100, rural: 100}
}

# Helper function to get industry margin based on nature of business and locality
# Matches udc.exs logic: check for rural first, then urban, default to urban if neither found
get_industry_margin = fn business_name, locality ->
  # Normalize business name: trim and try case-insensitive lookup
  business_name_normalized = (business_name || "") |> String.trim()

  # Try exact match first, then case-insensitive match
  margins = case Map.get(industry_margins, business_name_normalized) do
    nil ->
      # Try case-insensitive lookup
      found_key = Enum.find(Map.keys(industry_margins), fn key ->
        String.downcase(String.trim(key)) == String.downcase(business_name_normalized)
      end)
      if found_key, do: Map.get(industry_margins, found_key), else: %{urban: 20, rural: 25}
    found -> found
  end

  locality_str = (locality || "") |> String.trim()
  locality_lower = String.downcase(locality_str)

  is_rural = String.contains?(locality_lower, "rural")
  is_urban = String.contains?(locality_lower, "urban")

  # Match udc.exs logic: check rural first, then urban, default to urban
  cond do
    is_rural -> Map.get(margins, :rural, 25)
    is_urban -> Map.get(margins, :urban, 20)
    true -> Map.get(margins, :urban, 20)  # Default to urban if neither found
  end
end

# Product checks removed as per updated policy (single product policy enforced by ranges below)

# Calculate Banking Credit Assessment Income Summary from raw data
# Returns list of {business_name, avg_business_credits, operating_expenses, net_income_before_factoring}
calculate_banking_credit_summaries = fn sp ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, []) || []
  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []

  # Get all banking analyses from all bank accounts
  Enum.flat_map(bank_accounts, fn bank_account ->
    analyses = Map.get(bank_account || %{}, :sole_proprietorship_banking_analysis, []) || []

    Enum.map(analyses, fn analysis ->
      analysis_id = Map.get(analysis, :id) || Map.get(analysis, "id") || ""
      label = Map.get(analysis, :label) || Map.get(analysis, "label") || "Banking Analysis"

      # Get breakdown records for this analysis - IT'S PLURAL: breakdowns (with 's')
      breakdown_records = case Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                              Map.get(analysis, :sole_proprietorship_banking_analysis_breakdown) ||
                              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdown") do
        nil -> []
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end

      # Calculate average business credits from breakdown records (convert to rupees)
      {total_business_credits_rupees, record_count} = Enum.reduce(breakdown_records, {0, 0}, fn record, {acc_total, acc_count} ->
        credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                 Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") || %{}

        business_credits_value = Map.get(credit, :business_credits) || Map.get(credit, "business_credits")
        business_credits_rupees = extract_amount_rupees.(business_credits_value)

        case business_credits_rupees do
          0 -> {acc_total, acc_count}
          amount -> {acc_total + amount, acc_count + 1}
        end
      end)

      average_business_credits_rupees = case record_count do
        0 -> 0
        count -> div(total_business_credits_rupees, count)
      end

      # Calculate operating expenses from other income records (sum of all monthly expense amounts)
      # Monthly expense amounts are in the sole_proprietorship_business_expenses association
      total_operating_expenses_rupees = Enum.reduce(other_income_entries, 0, fn record, acc ->
        business_expenses = Map.get(record, :sole_proprietorship_business_expenses) ||
                           Map.get(record, "sole_proprietorship_business_expenses") || %{}

        expense1_value = Map.get(business_expenses, :monthly_expense_amount_1) ||
                         Map.get(business_expenses, "monthly_expense_amount_1")
        expense2_value = Map.get(business_expenses, :monthly_expense_amount_2) ||
                         Map.get(business_expenses, "monthly_expense_amount_2")
        expense3_value = Map.get(business_expenses, :monthly_expense_amount_3) ||
                         Map.get(business_expenses, "monthly_expense_amount_3")

        expense1 = extract_amount_rupees.(expense1_value)
        expense2 = extract_amount_rupees.(expense2_value)
        expense3 = extract_amount_rupees.(expense3_value)

        acc + expense1 + expense2 + expense3
      end)

      # Calculate Net Monthly Income (before factoring) = Average Business Credits - Operating Expenses
      net_income_before_factoring_rupees = average_business_credits_rupees - total_operating_expenses_rupees

      # Only return a summary if we have valid data (at least some business credits)
      if record_count > 0 and average_business_credits_rupees > 0 do
        {
          label,
          average_business_credits_rupees,
          total_operating_expenses_rupees,
          net_income_before_factoring_rupees
        }
      else
        nil
      end
    end)
    |> Enum.filter(&(&1 != nil))
  end)
  |> List.flatten()
end

# Calculate PD Income Assessment Income Summary from raw data
# Returns list of {business_name, total_net_revenue, operating_expenses, net_income_before_factoring}
calculate_pd_income_summaries = fn sp ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  itr_financials = Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []

  Enum.map(itr_financials, fn itr_entry ->
    # Get income sources from this ITR entry
    income_sources = Map.get(itr_entry, :sole_proprietorship_income_sources, []) || []

    # Calculate Total Net Revenue = sum of (Per month Sale * Sale Price) for all income sources (in rupees)
    total_net_revenue_rupees = Enum.reduce(income_sources, 0, fn record, acc ->
      udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
      per_month_sale = Map.get(udfd, "Per month Sale*") ||
                       Map.get(udfd, "Per month Sale") ||
                       Map.get(record, :value_1) ||
                       Map.get(record, "Per month Sale")
      sale_price = Map.get(udfd, "Sale Price*") ||
                   Map.get(udfd, "Sale Price") ||
                   Map.get(record, :field_2) ||
                   Map.get(record, "Sale Price")

      per_month_rupees = extract_amount_rupees.(per_month_sale)
      sale_price_rupees = extract_amount_rupees.(sale_price)

      case {per_month_rupees, sale_price_rupees} do
        {0, _} -> acc
        {_, 0} -> acc
        {per_month, sale} when per_month > 0 and sale > 0 ->
          acc + (per_month * sale)
        _ -> acc
      end
    end)

    # Calculate total Operating Expenses from all income source records (in rupees)
    total_operating_expenses_rupees = Enum.reduce(income_sources, 0, fn record, acc ->
      operating_expenses_value = Map.get(record, :operating_expenses) || Map.get(record, "operating_expenses")
      expense_amount_rupees = extract_amount_rupees.(operating_expenses_value)
      acc + expense_amount_rupees
    end)

    # Calculate Net Monthly Income (before factoring) = Total Net Revenue - Operating Expenses
    net_income_before_factoring_rupees = total_net_revenue_rupees - total_operating_expenses_rupees

    business_name = "Business #{length(itr_financials)}"

    {
      business_name,
      total_net_revenue_rupees,
      total_operating_expenses_rupees,
      net_income_before_factoring_rupees
    }
  end)
end

# Calculate Other Income & Expenses Income Summary from raw data
# Returns list of {business_name, avg_revenue, operating_expenses, net_income_before_factoring}
calculate_other_income_summaries = fn sp ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []

  Enum.map(other_income_entries, fn record ->
    udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
    business_name = Map.get(udfd, "Business Name*") ||
                    Map.get(udfd, "Business Name") ||
                    Map.get(record, :business_name) ||
                    Map.get(record, "business_name") ||
                    "Business"

    # Get Month 1, 2, 3 Revenue
    month1_revenue = Map.get(udfd, "Month 1 Revenue*") || Map.get(udfd, "Month 1 Revenue") ||
                     Map.get(record, :month_1_revenue) || Map.get(record, "month_1_revenue")
    month2_revenue = Map.get(udfd, "Month 2 Revenue*") || Map.get(udfd, "Month 2 Revenue") ||
                     Map.get(record, :month_2_revenue) || Map.get(record, "month_2_revenue")
    month3_revenue = Map.get(udfd, "Month 3 Revenue*") || Map.get(udfd, "Month 3 Revenue") ||
                     Map.get(record, :month_3_revenue) || Map.get(record, "month_3_revenue")

    amount1 = extract_amount_rupees.(month1_revenue)
    amount2 = extract_amount_rupees.(month2_revenue)
    amount3 = extract_amount_rupees.(month3_revenue)

    # Calculate Average Net Monthly Revenue
    revenue_count = [amount1, amount2, amount3] |> Enum.filter(fn x -> x > 0 end) |> length()
    avg_revenue = case revenue_count do
      0 -> 0
      count -> div(amount1 + amount2 + amount3, count)
    end

    # Calculate Operating Expenses
    # Monthly expense amounts are in the sole_proprietorship_business_expenses association
    business_expenses = Map.get(record, :sole_proprietorship_business_expenses) ||
                       Map.get(record, "sole_proprietorship_business_expenses") || %{}

    expense1_value = Map.get(business_expenses, :monthly_expense_amount_1) ||
                     Map.get(business_expenses, "monthly_expense_amount_1")
    expense2_value = Map.get(business_expenses, :monthly_expense_amount_2) ||
                     Map.get(business_expenses, "monthly_expense_amount_2")
    expense3_value = Map.get(business_expenses, :monthly_expense_amount_3) ||
                     Map.get(business_expenses, "monthly_expense_amount_3")

    expense1 = extract_amount_rupees.(expense1_value)
    expense2 = extract_amount_rupees.(expense2_value)
    expense3 = extract_amount_rupees.(expense3_value)
    operating_expenses = expense1 + expense2 + expense3

    # Net Monthly Income (before factoring) = Average Net Monthly Revenue - Operating Expenses
    net_income_before_factoring = avg_revenue - operating_expenses

    # Only return a summary if we have valid data (at least some revenue)
    if avg_revenue > 0 do
      {business_name, avg_revenue, operating_expenses, net_income_before_factoring}
    else
      nil
    end
  end)
  |> Enum.filter(&(&1 != nil))
end
# ROI and Tenure checks removed from BANKING-OVERALL (handled elsewhere if needed)
sp_banking = sp_banking

sp_banking

# Business rules
# Checks if the loan purpose is one of the allowed list

end_use = Map.get(loan_requirement || %{}, :end_use, nil)
sp_business = if (loan_requirement not in [%{}, nil] and end_use != nil and end_use not in loan_purpose_list) do
  sp_business ++ [["Loan Purpose Verification", "Non-Permissible Loan Purpose", ["badge-warning", "Deviation"], "Loan Purpose is not specified/Loan Can't be granted for the requested purpose", "Loan Purpose Section"]]
else
  sp_business ++ [["Loan Purpose Verification", "Loan Purpose Verified", ["badge-success", "Pass"], "None", "Loan Purpose Section"]]
end

# Loan Requirement Assessment Summary Section
sp_loan_requirement = []
sp_loan_requirement = if loan_requirement not in [%{}, nil] do
  applied_loan_tenure = Map.get(loan_requirement, :applied_loan_tenure, nil)
  applied_loan_interest = Map.get(loan_requirement, :applied_loan_interest, nil)
  end_use_value = Map.get(loan_requirement, :end_use, nil)

  # 1. Loan Amount Assessment (₹2,00,000 to ₹15,00,000)
  loan_amount_status = cond do
    loan_amount == nil or loan_amount <= 0 ->
      ["badge-error", "Failed"]
    loan_amount >= 200_000 and loan_amount <= 1_500_000 ->
      ["badge-success", "Pass"]
    loan_amount < 200_000 ->
      ["badge-warning", "Deviation"]
    loan_amount > 1_500_000 ->
      ["badge-warning", "Deviation"]
    true ->
      ["badge-error", "Failed"]
  end

  loan_amount_action = cond do
    loan_amount == nil or loan_amount <= 0 ->
      "Loan amount must be specified"
    loan_amount >= 200_000 and loan_amount <= 1_500_000 ->
      "None"
    loan_amount < 200_000 ->
      "Loan amount below minimum threshold (₹2,00,000)"
    loan_amount > 1_500_000 ->
      "Loan amount exceeds maximum threshold (₹15,00,000)"
    true ->
      "Loan amount assessment error"
  end

  sp_loan_requirement = sp_loan_requirement ++ [["Loan Amount",
    "₹#{if loan_amount != nil, do: trunc(loan_amount) |> Integer.to_string() |> String.replace(~r/(\d)(?=(\d{3})+(?!\d))/, "\\1,"), else: "0"}",
    loan_amount_status,
    loan_amount_action,
    "Loan Amount Guidelines Section"]]

  # 2. Tenure Assessment (36 to 60 months)
  tenure_status = cond do
    applied_loan_tenure == nil ->
      ["badge-error", "Failed"]
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_tenure in 36..60 ->
      ["badge-success", "Pass"]
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_tenure < 36 ->
      ["badge-error", "Failed"]
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_tenure > 60 ->
      ["badge-error", "Failed"]
    # Loan amount outside allowed range
    loan_amount < 200_000 or loan_amount > 1_500_000 ->
      ["badge-warning", "Deviation"]
    true ->
      ["badge-warning", "Deviation"]
  end

  tenure_action = cond do
    applied_loan_tenure == nil ->
      "Tenure not specified"
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_tenure in 36..60 ->
      "None"
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_tenure < 36 ->
      "Minimum tenure is 36 months"
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_tenure > 60 ->
      "Maximum tenure is 60 months"
    # Loan amount outside allowed range
    loan_amount < 200_000 ->
      "Loan amount below minimum - tenure assessment not applicable"
    loan_amount > 1_500_000 ->
      "Loan amount above maximum - tenure assessment not applicable"
    true ->
      "Tenure not within policy range (36-60 months)"
  end

  sp_loan_requirement = sp_loan_requirement ++ [["Tenure",
    "#{if applied_loan_tenure != nil, do: applied_loan_tenure, else: "Not Specified"} months",
    tenure_status,
    tenure_action,
    "Loan Tenure Guidelines Section"]]

  # 3. Interest Rate Assessment (24% to 26%)
  interest_status = cond do
    applied_loan_interest == nil ->
      ["badge-error", "Failed"]
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_interest >= 24.0 and applied_loan_interest <= 26.0 ->
      ["badge-success", "Pass"]
    true ->
      ["badge-warning", "Deviation"]
  end

  interest_action = cond do
    applied_loan_interest == nil ->
      "Interest rate not specified"
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_interest >= 24.0 and applied_loan_interest <= 26.0 ->
      "None"
    loan_amount >= 200_000 and loan_amount <= 1_500_000 ->
      "Interest rate should be 24-26%"
    true ->
      "Interest rate not within policy range (24-26%)"
  end

  sp_loan_requirement = sp_loan_requirement ++ [["Interest Rate",
    "#{if applied_loan_interest != nil, do: applied_loan_interest, else: "Not Specified"}%",
    interest_status,
    interest_action,
    "Pricing Policy Section"]]

  # 4. Loan Purpose Assessment
  purpose_status = if end_use_value != nil and end_use_value in loan_purpose_list,
    do: ["badge-success", "Pass"],
    else: ["badge-warning", "Deviation"]

  purpose_action = if end_use_value != nil and end_use_value in loan_purpose_list,
    do: "None",
    else: "Loan purpose must be from approved list"

  sp_loan_requirement = sp_loan_requirement ++ [["Loan Purpose",
    end_use_value || "Not Specified",
    purpose_status,
    purpose_action,
    "Loan Purpose Section"]]

  sp_loan_requirement
else
  # No loan requirement data available
  [["Loan Amount", "Not Specified", ["badge-error", "Failed"], "Loan requirement data missing", "Loan Amount Guidelines Section"],
   ["Tenure", "Not Specified", ["badge-error", "Failed"], "Loan requirement data missing", "Loan Tenure Guidelines Section"],
   ["Interest Rate", "Not Specified", ["badge-error", "Failed"], "Loan requirement data missing", "Pricing Policy Section"],
   ["Loan Purpose", "Not Specified", ["badge-error", "Failed"], "Loan requirement data missing", "Loan Purpose Section"]]
end

# Checks if there are atleast 2 verification details for the sole propreitorship
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sole_proprietorship, b ->
  # Get financial info
  financial_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_financial_info, %{}) || %{}

  # Check for income documents
  has_itr = length(Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []) > 0
  has_salary = length(Map.get(financial_info, :sole_proprietorship_salary, []) || []) > 0
  has_other_income = length(Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []) > 0

  has_income_docs = has_itr or has_salary or has_other_income
  sp_name = Map.get(sole_proprietorship || %{}, :name, "Unknown")

  cond do
    # Pass if income docs available
    has_income_docs ->
      b ++ [["Income Documentation",
             sp_name <> " - Income Documents Verified",
             ["badge-success", "Pass"],
             "None",
             "Income Documents Section"]]

    # Deviation allowed for small loans
    loan_amount <= 99_000 ->
      b ++ [["Income Documentation",
             sp_name <> " - Income Documents Missing",
             ["badge-warning", "Deviation"],
             "Income documents not available for UBL-1",
             "Income Documents Section"]]

    # Fail for larger loans without docs
    true ->
      b ++ [["Income Documentation",
             sp_name <> " - Income Documents Missing",
             ["badge-warning", "Deviation"],
             "Income documentation mandatory for loan amount > 99,000",
             "Income Documents Section"]]
  end
end)

# Checks if kyc info entries exists for sole proprietorships and if there are no failed KYC checks
sp_demographics = Enum.reduce(sole_proprietorships || [], sp_demographics, fn sp, acc ->
  kyc_info = Map.get(sp || %{}, :sole_proprietorship_kyc_info, []) || []
  sp_name = Map.get(sp || %{}, :name, "Unknown")

  # Check for verified PAN
  has_pan = Enum.any?(kyc_info, fn x ->
    Map.get(x || %{}, :document_type, "") == "PAN" and
    Map.get(x || %{}, :verification_status, "") == "Yes"
  end)

  # Check for verified Aadhaar
  has_aadhaar = Enum.any?(kyc_info, fn x ->
    Map.get(x || %{}, :document_type, "") in ["Aadhaar", "Aadhar"] and
    Map.get(x || %{}, :verification_status, "") == "Yes"
  end)

  # Check for verified Form 60
  has_form60 = Enum.any?(kyc_info, fn x ->
    Map.get(x || %{}, :document_type, "") == "Form 60" and
    Map.get(x || %{}, :verification_status, "") == "Yes"
  end)

  # Check for verified Voter ID
  has_voter_id = Enum.any?(kyc_info, fn x ->
    Map.get(x || %{}, :document_type, "") in ["Voter ID", "Voter Id", "VoterID"] and
    Map.get(x || %{}, :verification_status, "") == "Yes"
  end)

  # Check if address is present in borrower info
  current_address = Map.get(sp || %{}, :current_address, "")
  permanent_address = Map.get(sp || %{}, :permanent_address, "")
  address_line_1 = Map.get(sp || %{}, :address_line_1, "")
  address = Map.get(sp || %{}, :address, "")

  has_address = current_address not in [nil, ""] or
                permanent_address not in [nil, ""] or
                address_line_1 not in [nil, ""] or
                address not in [nil, ""]

  # Validate KYC documents
  # Valid if: (PAN + Aadhaar) OR (Form 60 + Voter ID + Aadhaar) AND Address is present
  valid_kyc = ((has_pan and has_aadhaar) or (has_form60 and has_voter_id and has_aadhaar)) and has_address

  # Determine appropriate message
  {status, message, action} = cond do
    valid_kyc ->
      {["badge-success", "Pass"], sp_name <> " - ID & Address Proof Verified", "None"}

    not has_address ->
      {["badge-warning", "Deviation"], sp_name <> " - Address Missing", "Address information required in borrower info"}

    true ->
      {["badge-warning", "Deviation"], sp_name <> " - Missing or Incorrect Proof", "Required: (PAN + Aadhaar) OR (Form 60 + Voter ID + Aadhaar) + Address"}
  end

  acc = acc ++ [["Identity & Address Proof", message, status, action, "KYC Policy Section"]]
  # Checks if any of the sole proprietorship is obligated for foir
  credit_info = Map.get(sp || %{}, :sole_proprietorship_credit_info, []) || []
  ach = Enum.any?(credit_info, fn ci ->
    existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) || []
    Enum.any?(existing_loans, fn vl ->
      Map.get(vl || %{}, :obligated_for_foir, false)
    end)
  end)
  # Checks if dpb for all sole proprietorships are present
  dob = Map.get(sp || %{}, :dob, nil)
  applicant_type = Map.get(sp || %{}, :applicant_type, "")
  acc = if dob != nil do
    age = calculate_age.(dob)
    cond do
      # Applicant: 21-60 years
      applicant_type == "Applicant" and age in 21..60 ->
        acc ++ [["Age Validation", "Age Verified - #{age} years", ["badge-success", "Pass"], "None", "Age Validation Section"]]
      # Co-Applicant/Guarantor: 18-70 years
      applicant_type in ["Co-Applicant", "Guarantor"] and age in 18..70 ->
        acc ++ [["Age Validation", "Age Verified - #{age} years", ["badge-success", "Pass"], "None", "Age Validation Section"]]
      # Deviation cases
      applicant_type == "Applicant" ->
        expected_range = "21-60 years"
        acc ++ [["Age Validation", "Age Not Within Required Range - #{age} years", ["badge-warning", "Deviation"], "Age must be between #{expected_range}", "Age Validation Section"]]
      applicant_type in ["Co-Applicant", "Guarantor"] ->
        expected_range = "18-70 years"
        acc ++ [["Age Validation", "Age Not Within Required Range - #{age} years", ["badge-warning", "Deviation"], "Age must be between #{expected_range}", "Age Validation Section"]]
      true ->
        acc ++ [["Age Validation", "Age Not Within Required Range - #{age} years", ["badge-warning", "Deviation"], "Please verify applicant type and age requirements", "Age Validation Section"]]
    end
  else
    acc ++ [["Age Validation", "Age Data Not Present", ["badge-warning", "Deviation"], "Please provide age data", "Age Validation Section"]]
  end

end)

"WORKS - 2"

sp_applicant = Enum.find(sole_proprietorships || [], fn sp ->
  Map.get(sp || %{}, :applicant_type, "") == "Applicant"
end) || %{}
# Checks if an applicant is present and if they have the kyc docs in the bkyc list and they are verified
sp_business = if sp_applicant not in [nil, %{}] do
  kyc_info = Map.get(sp_applicant, :sole_proprietorship_kyc_info, []) || []
  if Enum.any?(kyc_info, fn ki ->
    Map.get(ki || %{}, :document_type, "") in bkyc_list and Map.get(ki || %{}, :verification_status, "") == "Yes"
  end),
    do: sp_business ++ [["BKYC", "Business KYC Verified", ["badge-success", "Pass"], "None", "KYC Policy Section"]],
    else: sp_business ++ [["BKYC", "Missing Business KYC Documents", ["badge-warning", "Deviation"], "Udhyam Required for Business KYC", "KYC Policy Section"]]
else
  sp_business ++ [["BKYC", "Missing Business KYC Documents", ["badge-warning", "Deviation"], "Udhyam Required for Business KYC", "KYC Policy Section"]]
end

# Checks if any business checks fail and adds it to checks section
info = if Enum.any?(sp_business, fn [_,_,x,_, _] -> x in [["badge-warning", "Deviation"], ["badge-warning", "Deviation"]] end),
  do: reference_check.(info, "BUSINESS AND REFERENCES", :failed, sp_business),
  else: reference_check.(info, "BUSINESS AND REFERENCES", :passed, sp_business)

"WORKS - 3"


# NET INCOME CALCULATIONS
net_income = 0
net_income = Enum.reduce(sole_proprietorships || [], net_income, fn sole_proprietorship, income ->
  financial_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_financial_info, %{}) || %{}
  itr_financials = Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []

  # Get business income from P&L
  income_pnl = List.first(itr_financials)
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:sole_proprietorship_debits, %{})
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:ebidta, %{amount: 0}) || %{amount: 0}

  income_pnl = return_amount.(income_pnl)

  # Get other income
  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []
  other_income = Enum.reduce(other_income_entries, 0, fn ie, oi ->
    net_monthly_income = Map.get(ie || %{}, :net_monthly_income, %{amount: 0}) || %{amount: 0}
    oi + return_amount.(net_monthly_income)
  end)

  # Get salary income
  salary_entries = Map.get(financial_info, :sole_proprietorship_salary, []) || []
  salary = Enum.reduce(salary_entries, 0, fn salary, s ->
    net_salary = Map.get(salary || %{}, :net_salary, %{amount: 0}) || %{amount: 0}
    s + return_amount.(net_salary)
  end)

  # Add all income sources
  income + ((income_pnl/12) + salary + other_income)
end)

net_monthly_business_income = 0
net_monthly_business_income = Enum.reduce(sole_proprietorships || [], net_monthly_business_income, fn sole_proprietorship, income ->
  financial_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_financial_info, %{}) || %{}
  itr_financials = Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []

  # Get business income from P&L
  income_pnl = List.first(itr_financials)
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:sole_proprietorship_debits, %{})
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:ebidta, %{amount: 0}) || %{amount: 0}

  income_pnl = return_amount.(income_pnl)

  # Get other income
  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []
  other_income = Enum.reduce(other_income_entries, 0, fn ie, oi ->
    net_monthly_income = Map.get(ie || %{}, :net_monthly_income, %{amount: 0}) || %{amount: 0}
    oi + return_amount.(net_monthly_income)
  end)

  # Add all income sources
  income + ((income_pnl/12) + other_income)
end)


total_outstanding = Enum.reduce(sole_proprietorships || [], 0, fn sole_proprietorship, obligation ->
  credit_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_credit_info, []) || []
  ob = Enum.reduce(credit_info, 0, fn ci, sum ->
    existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) || []
    valid_loans = Enum.filter(existing_loans, fn vl ->
      Map.get(vl || %{}, :obligated_for_foir, false) and Map.get(vl || %{}, :loan_type, "") == "Unsecured"
    end)
    sum_obliged = Enum.reduce(valid_loans, 0, fn vl, s ->
      outstanding_amount = Map.get(vl || %{}, :outstanding_amount, %{amount: 0}) || %{amount: 0}
      s = s + return_amount.(outstanding_amount)
    end)
    sum = sum + sum_obliged
  end)
  obligation = obligation + ob
end)

# Net Cash Flow Calculation - Commented out
# net_cash_flow = 0
# net_cash_flow = Enum.reduce(sole_proprietorships || [], net_cash_flow, fn sole_proprietorship, cash_flow ->
#   # Get business income from P&L
#   turnover = (sole_proprietorship.sole_proprietorship_financial_info.sole_proprietorship_gst || %{})
#                |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#                |> Map.get(:sole_proprietorship_gst_returns, [])
#                |> List.first()
#                |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#                |> Map.get(:sole_proprietorship_gst_analysis, %{})
#                |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#                |> Map.get(:turnover) || %{amount: 0}
#
#   turnover = return_amount.(turnover)
#
#   expenses = Enum.reduce(sole_proprietorship.sole_proprietorship_financial_info.sole_proprietorship_other_income_and_expenses || [], 0, fn ie, oi ->
#     oi + (return_amount.(ie.sole_proprietorship_business_expenses.total_business_expenses || %{amount: 0}) * 12) + (return_amount.(ie.sole_proprietorship_personal_expenses.total_personal_expense || %{amount: 0}) * 12)
#   end)
#
#   # Get other income
#
#   # Get salary income
#   cash_flow + (turnover - expenses)
# end)

# Set net_cash_flow to 0 since calculation is commented out
net_cash_flow = 0

# House Expenses Calculation - Commented out
# house_expenses = 0
# house_expenses = Enum.reduce(sole_proprietorships || [], house_expenses, fn sole_proprietorship, cash_flow ->
#   # Get salary income
#   expenses = Enum.reduce(sole_proprietorship.sole_proprietorship_financial_info.sole_proprietorship_other_income_and_expenses || [], 0, fn ie, oi ->
#     oi + return_amount.(ie.sole_proprietorship_personal_expenses.total_personal_expense || %{amount: 0})
#   end)
#   cash_flow + expenses
# end)

# Set house_expenses to 0 since calculation is commented out
house_expenses = 0

"WORKS - 4"
# OBLIGATIONS

obligations = Enum.reduce(sole_proprietorships || [], 0, fn sole_proprietorship, obligation ->
  credit_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_credit_info, []) || []
  ob = Enum.reduce(credit_info, 0, fn ci, sum ->
    existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) || []
    valid_loans = Enum.filter(existing_loans, fn vl ->
      Map.get(vl || %{}, :obligated_for_foir, false)
    end)
    sum_obliged = Enum.reduce(valid_loans, 0, fn vl, s ->
      monthly_obligations = Map.get(vl || %{}, :monthly_obligations, %{amount: 0}) || %{amount: 0}
      s = s + return_amount.(monthly_obligations)
    end)
    sum = sum + sum_obliged
  end)
  obligation = obligation + ob
end)

"WORKS - 5"
monthly_emi = if loan_requirement not in [%{}, nil] do
  applied_loan_interest = Map.get(loan_requirement, :applied_loan_interest, nil)
  applied_loan_tenure = Map.get(loan_requirement, :applied_loan_tenure, nil)
  if loan_amount != nil and loan_amount != 0 and applied_loan_interest != nil and applied_loan_interest != 0 and applied_loan_tenure != nil and applied_loan_tenure != 0,
    do: calculate_emi.(loan_amount, applied_loan_interest, applied_loan_tenure),
    else: 0
else
  0
end

"WORKS - 6"

# ========== COMPREHENSIVE FOIR CALCULATION (UDC-aligned, paise math) ==========
# Money parsing helpers (paise/rupees)
parse_money_paise = fn value ->
  cond do
    match?(%Money{}, value) -> value.amount
    is_map(value) and Map.has_key?(value, :amount) -> Map.get(value, :amount)
    is_map(value) and Map.has_key?(value, "amount") -> Map.get(value, "amount")
    is_integer(value) -> value
    is_float(value) -> trunc(value)
    is_binary(value) ->
      case Float.parse(String.trim(value)) do
        {val, _} -> trunc(val)
        :error -> 0
      end
    true -> 0
  end
end

parse_money_rupees = fn value ->
  cond do
    match?(%Money{}, value) -> value.amount / 100
    is_map(value) and Map.has_key?(value, :amount) -> Map.get(value, :amount) / 100
    is_map(value) and Map.has_key?(value, "amount") -> Map.get(value, "amount") / 100
    is_integer(value) -> value
    is_float(value) -> value
    is_binary(value) ->
      case Float.parse(String.trim(value)) do
        {val, _} -> val
        :error -> 0
      end
    true -> 0
  end
end

parse_udf_number = fn value ->
  cond do
    is_integer(value) -> value
    is_float(value) -> trunc(value)
    is_binary(value) ->
      case Float.parse(String.trim(value)) do
        {val, _} -> trunc(val)
        :error -> 0
      end
    match?(%Money{}, value) -> div(value.amount, 100)
    is_map(value) and Map.has_key?(value, :amount) -> div(Map.get(value, :amount), 100)
    true -> 0
  end
end

# Operating expenses helper (matches UDC)
extract_operating_expenses_rupees = fn other_income_records ->
  Enum.reduce(other_income_records, 0, fn record, acc ->
    record_udf = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

    expense1 =
      Map.get(record, :monthly_expense_amount_1) ||
        Map.get(record, "monthly_expense_amount_1") ||
        Map.get(record_udf, "Monthly expense amount 1")

    expense2 =
      Map.get(record, :monthly_expense_amount_2) ||
        Map.get(record, "monthly_expense_amount_2") ||
        Map.get(record_udf, "Monthly expense amount 2")

    expense3 =
      Map.get(record, :monthly_expense_amount_3) ||
        Map.get(record, "monthly_expense_amount_3") ||
        Map.get(record_udf, "Monthly expense amount 3")

    acc + parse_udf_number.(expense1) + parse_udf_number.(expense2) + parse_udf_number.(expense3)
  end)
end

# Global average business credits in rupees (used for factoring)
compute_avg_business_credits_rupees = fn ->
  sp_applicant_list
  |> Enum.reduce({0, 0}, fn sp, {total_credits, total_count} ->
    financial_infos =
      case Map.get(sp, :sole_proprietorship_financial_info) do
        list when is_list(list) -> list
        %{} = info -> [info]
        _ -> []
      end

    financial_infos
    |> Enum.reduce({total_credits, total_count}, fn info, {credits_acc, count_acc} ->
      bank_accounts =
        case Map.get(info, :sole_proprietorship_bank_accounts) do
          list when is_list(list) -> list
          %{} = account -> [account]
          _ -> []
        end

      bank_accounts
      |> Enum.reduce({credits_acc, count_acc}, fn account, {ba_credits, ba_count} ->
        analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []

        analyses
        |> Enum.reduce({ba_credits, ba_count}, fn analysis, {an_credits, an_count} ->
          breakdowns =
            Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
              []
            |> case do
              nil -> []
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          breakdowns
          |> Enum.reduce({an_credits, an_count}, fn record, {br_credits, br_count} ->
            credit =
              Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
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
              nil -> {br_credits, br_count}
              amount -> {br_credits + amount, br_count + 1}
            end
          end)
        end)
      end)
    end)
  end)
  |> case do
    {_, 0} -> 0
    {total, count} -> total / count / 100
  end
end

avg_business_credits_rupees = compute_avg_business_credits_rupees.()

# Income calculations (paise)
compute_business_income_for_foir_paise = fn ->
  sole_proprietorships
  |> Enum.reduce(0, fn sp, acc ->
    business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
    get_business_info_by_idx = fn idx ->
      Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
    end
    get_industry_margin_for_idx = fn idx ->
      business_info = get_business_info_by_idx.(idx)
      business_info_udf = udf.(business_info)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      locality = Map.get(business_info_udf, "Locality Type")
      get_industry_margin.(nob, locality)
    end

    financial_infos =
      case Map.get(sp, :sole_proprietorship_financial_info) do
        list when is_list(list) -> list
        %{} = info -> [info]
        _ -> []
      end

    analyses_with_expenses =
      financial_infos
      |> Enum.flat_map(fn info ->
        other_income_records =
          Map.get(info, :sole_proprietorship_other_income_and_expenses) ||
            Map.get(info, "sole_proprietorship_other_income_and_expenses") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        total_operating_expenses_rupees = extract_operating_expenses_rupees.(other_income_records)

        bank_accounts =
          case Map.get(info, :sole_proprietorship_bank_accounts) do
            list when is_list(list) -> list
            %{} = account -> [account]
            _ -> []
          end

        bank_accounts
        |> Enum.flat_map(fn account ->
          analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []
          Enum.map(analyses, fn analysis -> {analysis, total_operating_expenses_rupees} end)
        end)
      end)

    analyses_with_expenses
    |> Enum.with_index()
    |> Enum.reduce(acc, fn {{analysis, total_operating_expenses_rupees}, analysis_idx}, acc2 ->
      breakdowns =
        Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
          Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
          []

      breakdown_records =
        case breakdowns do
          nil -> []
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end

      {total_business_credits_paise, record_count} =
        breakdown_records
        |> Enum.reduce({0, 0}, fn record, {sum, count} ->
          credit =
            Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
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
            nil -> {sum, count}
            amount -> {sum + amount, count + 1}
          end
        end)

      average_business_credits_paise =
        case record_count do
          0 -> 0
          count -> div(total_business_credits_paise, count)
        end

      base_revenue_rupees = average_business_credits_paise / 100
      net_income_rupees = max(base_revenue_rupees - total_operating_expenses_rupees, 0)

      net_margin =
        if base_revenue_rupees > 0 do
          (net_income_rupees / base_revenue_rupees) * 100
        else
          nil
        end

      industry_margin = get_industry_margin_for_idx.(analysis_idx)

      effective_margin =
        case {net_margin, industry_margin} do
          {nm, im} when is_number(nm) and is_number(im) -> min(nm, im)
          _ -> nil
        end

      income_considered_rupees =
        if effective_margin && base_revenue_rupees > 0 do
          base_revenue_rupees * (effective_margin / 100)
        else
          0
        end

      acc2 + trunc(income_considered_rupees * 100)
    end)
  end)
end

compute_kachha_income_for_foir_paise = fn ->
  sole_proprietorships
  |> Enum.reduce(0, fn sp, acc ->
    business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
    get_business_info_by_idx = fn idx ->
      Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
    end
    get_industry_margin_for_idx = fn idx ->
      business_info = get_business_info_by_idx.(idx)
      business_info_udf = udf.(business_info)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      locality = Map.get(business_info_udf, "Locality Type")
      get_industry_margin.(nob, locality)
    end

    financial_info =
      Map.get(sp, :sole_proprietorship_financial_info) ||
        Map.get(sp, "sole_proprietorship_financial_info") ||
        %{}

    other_income_records =
      Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
        Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
        []
      |> case do
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end

    other_income_records
    |> Enum.with_index()
    |> Enum.reduce(acc, fn {record, record_idx}, acc2 ->
      udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

      month1 = Map.get(udfd_record, "Month 1 Revenue") || Map.get(record, :month_1_revenue) || Map.get(record, "month_1_revenue")
      month2 = Map.get(udfd_record, "Month 2 Revenue") || Map.get(udfd_record, "Month 2 Revenue*") || Map.get(record, :month_2_revenue) || Map.get(record, "month_2_revenue")
      month3 = Map.get(udfd_record, "Month 3 Revenue") || Map.get(udfd_record, "Month 3 Revenue*") || Map.get(record, :month_3_revenue) || Map.get(record, "month_3_revenue")

      amount1 = parse_udf_number.(month1)
      amount2 = parse_udf_number.(month2)
      amount3 = parse_udf_number.(month3)

      average_net_monthly_revenue_rupees = div(amount1 + amount2 + amount3, 3)
      total_operating_expenses_rupees = extract_operating_expenses_rupees.([record])
      base_revenue_rupees = average_net_monthly_revenue_rupees

      factor =
        if base_revenue_rupees > 0 and avg_business_credits_rupees / base_revenue_rupees > 0.75 do
          1.0
        else
          0.75
        end

      net_margin =
        if base_revenue_rupees > 0 do
          ((base_revenue_rupees - total_operating_expenses_rupees) * factor / base_revenue_rupees) * 100
      else
        nil
      end

      industry_margin = get_industry_margin_for_idx.(record_idx)

      effective_margin =
        case {net_margin, industry_margin} do
          {nm, im} when is_number(nm) and is_number(im) -> min(nm, im)
          _ -> nil
        end

      income_considered_rupees =
        if effective_margin && base_revenue_rupees > 0 do
          base_revenue_rupees * (effective_margin / 100)
        else
          0
        end

      acc2 + trunc(income_considered_rupees * 100)
    end)
  end)
end

compute_pd_income_for_foir_paise = fn ->
  sp_applicant_list
  |> Enum.reduce(0, fn sp, acc ->
    business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
    get_business_info_by_idx = fn idx ->
      Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
    end
    get_industry_margin_for_idx = fn idx ->
      business_info = get_business_info_by_idx.(idx)
      business_info_udf = udf.(business_info)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      locality = Map.get(business_info_udf, "Locality Type")
      get_industry_margin.(nob, locality)
    end

    financial_info =
      Map.get(sp, :sole_proprietorship_financial_info) ||
        Map.get(sp, "sole_proprietorship_financial_info") ||
        %{}

    itr_entries =
      case Map.get(financial_info, :sole_proprietorship_itr_and_financials) || Map.get(financial_info, "sole_proprietorship_itr_and_financials") do
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end

    itr_entries
    |> Enum.with_index()
    |> Enum.reduce(acc, fn {itr, itr_idx}, acc2 ->
      income_sources =
        case Map.get(itr, :sole_proprietorship_income_sources) || Map.get(itr, "sole_proprietorship_income_sources") do
          nil -> []
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end

      income_sources
      |> Enum.reduce(acc2, fn record, acc3 ->
        udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

        per_month_sale_value = Map.get(record, :value_1) || Map.get(record, "value_1") || 0
        sale_price_value = Map.get(record, :field_2) || Map.get(record, "field_2") || 0
        operating_expense_value =
          Map.get(udfd_record, "Operating Expense") ||
            Map.get(record, :operating_expenses) ||
            Map.get(record, "operating_expenses") ||
            Map.get(record, :value_3) ||
            0

        per_month_sale_units = parse_udf_number.(per_month_sale_value)
        sale_price_rupees = parse_udf_number.(sale_price_value)
        revenue_rupees = per_month_sale_units * sale_price_rupees
        expense_rupees = parse_udf_number.(operating_expense_value)

        factor =
          if revenue_rupees > 0 and avg_business_credits_rupees / revenue_rupees > 0.75 do
            1.0
          else
            0.75
          end

        net_margin =
          if revenue_rupees > 0 do
            ((revenue_rupees - expense_rupees) * factor / revenue_rupees) * 100
          else
            nil
          end

        industry_margin = get_industry_margin_for_idx.(itr_idx)

        effective_margin =
          case {net_margin, industry_margin} do
            {nm, im} when is_number(nm) and is_number(im) -> min(nm, im)
            _ -> nil
          end

        income_considered_rupees =
          if effective_margin && revenue_rupees > 0 do
            revenue_rupees * (effective_margin / 100)
          else
            0
          end

        acc3 + trunc(income_considered_rupees * 100)
      end)
    end)
  end)
end

compute_salary_income_paise = fn ->
  sp_applicant_list
  |> Enum.reduce(0, fn sp, acc ->
    financial_info =
      Map.get(sp, :sole_proprietorship_financial_info) ||
        Map.get(sp, "sole_proprietorship_financial_info") ||
        %{}

    salary_records =
      Map.get(financial_info, :sole_proprietorship_salary) ||
        Map.get(financial_info, "sole_proprietorship_salary") ||
        []
      |> case do
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end

    salary_records
    |> Enum.reduce(acc, fn salary_record, acc2 ->
      net_salary = Map.get(salary_record, :net_salary) || Map.get(salary_record, "net_salary")
      credited_to_bank = Map.get(salary_record, :credited_to_bank) || Map.get(salary_record, "credited_to_bank") || false
      salary_amount_paise = parse_money_paise.(net_salary)
      factoring_ratio = if credited_to_bank, do: 1.0, else: 0.75
      acc2 + trunc(salary_amount_paise * factoring_ratio)
    end)
  end)
end

compute_existing_emi_paise = fn ->
  sp_applicant_list
  |> Enum.reduce(0, fn sp, acc ->
    credit_infos =
      Map.get(sp, :sole_proprietorship_credit_info) ||
        Map.get(sp, "sole_proprietorship_credit_info") ||
        []
      |> case do
        list when is_list(list) -> list
        %{} = info -> [info]
        _ -> []
      end

    credit_infos
    |> Enum.reduce(acc, fn credit_info, acc2 ->
      existing_loans =
        Map.get(credit_info, :sole_proprietorship_existing_loans) ||
          Map.get(credit_info, "sole_proprietorship_existing_loans") ||
          []
        |> case do
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end

      existing_loans
      |> Enum.reduce(acc2, fn loan, acc3 ->
        obligated_for_foir = Map.get(loan, :obligated_for_foir) || Map.get(loan, "obligated_for_foir") || false

        if obligated_for_foir do
          acc3
        else
          monthly_obligations = Map.get(loan, :monthly_obligations) || Map.get(loan, "monthly_obligations")
          acc3 + parse_money_paise.(monthly_obligations)
        end
      end)
    end)
  end)
end

business_income_for_foir_paise = compute_business_income_for_foir_paise.()
kachha_income_for_foir_paise = compute_kachha_income_for_foir_paise.()
pd_income_for_foir_paise = compute_pd_income_for_foir_paise.()
salary_income_paise = compute_salary_income_paise.()
existing_emi_paise = compute_existing_emi_paise.()

# Calculate Business Credits breakdown (aggregate all analyses)
# Include both applicants and co-applicants (like PD assessment and kaccha bills)
business_credits_breakdown = sole_proprietorships
|> Enum.reduce(%{net_income_before: 0, net_income_after: 0, income_for_foir: 0, industry_margins: []}, fn sp, acc ->
  business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
  get_business_info_by_idx = fn idx ->
    Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
  end
  get_industry_margin_for_idx = fn idx ->
    business_info = get_business_info_by_idx.(idx)
    business_info_udf = udf.(business_info)
    nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
    locality = Map.get(business_info_udf, "Locality Type")
    get_industry_margin.(nob, locality)
  end

  financial_infos = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> list
    %{} = info -> [info]
    _ -> []
  end

  analyses_with_expenses = financial_infos
  |> Enum.flat_map(fn info ->
    other_income_records = Map.get(info, :sole_proprietorship_other_income_and_expenses) ||
                           Map.get(info, "sole_proprietorship_other_income_and_expenses") ||
                           []
    |> case do
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end

    total_operating_expenses_rupees = extract_operating_expenses_rupees.(other_income_records)

    bank_accounts = case Map.get(info, :sole_proprietorship_bank_accounts) do
      list when is_list(list) -> list
      %{} = account -> [account]
      _ -> []
    end

    bank_accounts
    |> Enum.flat_map(fn account ->
      analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []
      Enum.map(analyses, fn analysis -> {analysis, total_operating_expenses_rupees} end)
    end)
  end)

  analyses_with_expenses
  |> Enum.with_index()
  |> Enum.reduce(acc, fn {{analysis, total_operating_expenses_rupees}, analysis_idx}, acc2 ->
    breakdowns = Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                 Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                 []

    breakdown_records = case breakdowns do
      nil -> []
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end

    {total_business_credits_paise, record_count} = breakdown_records
    |> Enum.reduce({0, 0}, fn record, {sum, count} ->
      credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
               Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
               %{}

      business_credits_amount = case Map.get(credit, :business_credits) || Map.get(credit, "business_credits") do
        %Money{} = money -> money.amount
        %{amount: amount} -> amount
        amount when is_integer(amount) -> amount
        _ -> nil
      end

      case business_credits_amount do
        nil -> {sum, count}
        amount -> {sum + amount, count + 1}
      end
    end)

    average_business_credits_paise = case record_count do
      0 -> 0
      count -> div(total_business_credits_paise, count)
    end

    base_revenue_rupees = average_business_credits_paise / 100
    net_income_rupees = max(base_revenue_rupees - total_operating_expenses_rupees, 0)

    net_margin = if base_revenue_rupees > 0 do
      (net_income_rupees / base_revenue_rupees) * 100
    else
      nil
    end

    industry_margin = get_industry_margin_for_idx.(analysis_idx)

    effective_margin = case {net_margin, industry_margin} do
      {nm, im} when is_number(nm) and is_number(im) -> min(nm, im)
      _ -> nil
    end

    income_considered_rupees = if effective_margin && base_revenue_rupees > 0 do
      base_revenue_rupees * (effective_margin / 100)
    else
      0
    end

    updated_industry_margins = if industry_margin != nil do
      acc2.industry_margins ++ [industry_margin]
    else
      acc2.industry_margins
    end

    %{
      net_income_before: acc2.net_income_before + net_income_rupees,
      net_income_after: acc2.net_income_after + net_income_rupees,  # No factoring for business credits
      income_for_foir: acc2.income_for_foir + income_considered_rupees,
      industry_margins: updated_industry_margins
    }
  end)
end)

avg_business_credits_industry_margin = case business_credits_breakdown.industry_margins do
  [] -> nil
  margins -> Enum.sum(margins) / length(margins)
end

# Calculate PD Income breakdown (aggregate all ITR entries)
# Only consider applicants/co-applicants who have PD income entries
pd_income_breakdown = sole_proprietorships
|> Enum.filter(fn sp ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  itr_entries = case Map.get(financial_info, :sole_proprietorship_itr_and_financials) || Map.get(financial_info, "sole_proprietorship_itr_and_financials") do
    list when is_list(list) -> list
    %{} = record -> [record]
    _ -> []
  end

  # Only include if there are ITR entries with income sources
  Enum.any?(itr_entries, fn itr ->
    income_sources = case Map.get(itr, :sole_proprietorship_income_sources) || Map.get(itr, "sole_proprietorship_income_sources") do
      nil -> []
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end
    length(income_sources) > 0
  end)
end)
|> Enum.reduce(%{net_income_before: 0, net_income_after: 0, income_for_foir: 0, industry_margins: [], total_revenue: 0}, fn sp, acc ->
  business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
  get_business_info_by_idx = fn idx ->
    Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
  end
  get_industry_margin_for_idx = fn idx ->
    business_info = get_business_info_by_idx.(idx)
    business_info_udf = udf.(business_info)
    nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
    locality = Map.get(business_info_udf, "Locality Type")
    get_industry_margin.(nob, locality)
  end

  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  itr_entries = case Map.get(financial_info, :sole_proprietorship_itr_and_financials) || Map.get(financial_info, "sole_proprietorship_itr_and_financials") do
    list when is_list(list) -> list
    %{} = record -> [record]
    _ -> []
  end

  itr_entries
  |> Enum.with_index()
  |> Enum.reduce(acc, fn {itr, itr_idx}, acc2 ->
    income_sources = case Map.get(itr, :sole_proprietorship_income_sources) || Map.get(itr, "sole_proprietorship_income_sources") do
      nil -> []
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end

    income_sources
    |> Enum.reduce(acc2, fn record, acc3 ->
      udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

      per_month_sale_value = Map.get(record, :value_1) || Map.get(record, "value_1") || 0
      sale_price_value = Map.get(record, :field_2) || Map.get(record, "field_2") || 0
      operating_expense_value = Map.get(udfd_record, "Operating Expense") ||
                                Map.get(record, :operating_expenses) ||
                                Map.get(record, "operating_expenses") ||
                                Map.get(record, :value_3) ||
                                0

      per_month_sale_units = parse_udf_number.(per_month_sale_value)
      sale_price_rupees = parse_udf_number.(sale_price_value)
      revenue_rupees = per_month_sale_units * sale_price_rupees
      expense_rupees = parse_udf_number.(operating_expense_value)

      # Net Monthly Income (Before Factoring)
      net_income_before_rupees = revenue_rupees - expense_rupees

      # Factor is calculated per-record for income calculation, but we'll calculate aggregate factor later
      factor = if revenue_rupees > 0 and avg_business_credits_rupees / revenue_rupees > 0.75 do
        1.0
      else
        0.75
      end

      # Net Monthly Income (After Factoring)
      net_income_after_rupees = net_income_before_rupees * factor

      net_margin = if revenue_rupees > 0 do
        ((revenue_rupees - expense_rupees) * factor / revenue_rupees) * 100
      else
        nil
      end

      industry_margin = get_industry_margin_for_idx.(itr_idx)

      effective_margin = case {net_margin, industry_margin} do
        {nm, im} when is_number(nm) and is_number(im) -> min(nm, im)
        _ -> nil
      end

      income_considered_rupees = if effective_margin && revenue_rupees > 0 do
        revenue_rupees * (effective_margin / 100)
      else
        0
      end

      updated_industry_margins = if industry_margin != nil do
        acc3.industry_margins ++ [industry_margin]
      else
        acc3.industry_margins
      end

      %{
        net_income_before: acc3.net_income_before + net_income_before_rupees,
        net_income_after: acc3.net_income_after + net_income_after_rupees,
        income_for_foir: acc3.income_for_foir + income_considered_rupees,
        industry_margins: updated_industry_margins,
        total_revenue: acc3.total_revenue + revenue_rupees
      }
    end)
  end)
end)

# Calculate aggregate factor based on total PD revenue (not average of per-record factors)
pd_total_factor = if pd_income_breakdown.total_revenue > 0 and avg_business_credits_rupees / pd_income_breakdown.total_revenue > 0.75 do
  1.0
else
  0.75
end

avg_pd_industry_margin = case pd_income_breakdown.industry_margins do
  [] -> nil
  margins -> Enum.sum(margins) / length(margins)
end

applied_loan_amount_val = Map.get(loan_requirement, :applied_loan_amount) || Map.get(loan_requirement, "applied_loan_amount")
applied_loan_interest = Map.get(loan_requirement, :applied_loan_interest) || Map.get(loan_requirement, "applied_loan_interest")
applied_loan_tenure = Map.get(loan_requirement, :applied_loan_tenure) || Map.get(loan_requirement, "applied_loan_tenure")

prospective_emi_paise =
  case {applied_loan_amount_val, applied_loan_interest, applied_loan_tenure} do
    {nil, _, _} -> 0
    {_, nil, _} -> 0
    {_, _, nil} -> 0
    {amount_val, interest_val, tenure_val} when is_number(interest_val) and is_number(tenure_val) and tenure_val > 0 ->
      loan_amount_rupees = parse_money_rupees.(amount_val)

      if loan_amount_rupees > 0 and interest_val > 0 do
        monthly_rate = interest_val / 12 / 100
        numerator = loan_amount_rupees * monthly_rate * :math.pow(1 + monthly_rate, tenure_val)
        denominator = :math.pow(1 + monthly_rate, tenure_val) - 1
        emi_rupees = numerator / denominator
        trunc(emi_rupees * 100)
      else
        0
      end

    _ ->
      0
  end

total_emi_paise = existing_emi_paise + prospective_emi_paise

# FOIR calculations (single-layer selection)
compute_foir = fn income_paise ->
  denominator = salary_income_paise + income_paise

  cond do
    denominator <= 0 -> nil
    total_emi_paise == 0 -> 0.0
    true -> (total_emi_paise / denominator) * 100
  end
end

foir_business = compute_foir.(business_income_for_foir_paise)
foir_kachha = compute_foir.(kachha_income_for_foir_paise)
foir_pd = compute_foir.(pd_income_for_foir_paise)

# Product checks removed: always consider all three FOIR assessments when available
assessment_options =
  [{:business_credits, foir_business}, {:kachha_bills, foir_kachha}, {:pd_income, foir_pd}]
  |> Enum.filter(fn {_k, v} -> is_number(v) end)

{selected_assessment, selected_foir} =
  case assessment_options do
    [] -> {:none, nil}
    options -> Enum.min_by(options, fn {_k, v} -> v end)
  end

selected_income_paise =
  case selected_assessment do
    :business_credits -> business_income_for_foir_paise
    :kachha_bills -> kachha_income_for_foir_paise
    :pd_income -> pd_income_for_foir_paise
    _ -> 0
  end

selected_indicator = fn assessment_type ->
  if selected_assessment == assessment_type do
    " ✓ (Selected)"
  else
    ""
  end
end

format_foir = fn foir_value ->
  case foir_value do
    value when is_number(value) -> :erlang.float_to_binary(value * 1.0, decimals: 2) <> "%"
    _ -> "Enter Data"
  end
end

format_money_from_paise = fn amount_paise ->
  cond do
    is_nil(amount_paise) -> "-"
    amount_paise == 0 -> "₹0.00"
    true -> "₹" <> :erlang.float_to_binary(amount_paise / 100, decimals: 2)
  end
end

comparison_table_rows = [
  [
    ["text", "Business Credits FOIR"],
    ["text", format_foir.(foir_business) <> selected_indicator.(:business_credits)]
  ],
  [
    ["text", "Kachha Bills FOIR"],
    ["text", format_foir.(foir_kachha) <> selected_indicator.(:kachha_bills)]
  ],
  [
    ["text", "PD Income Assessment FOIR"],
    ["text", format_foir.(foir_pd) <> selected_indicator.(:pd_income)]
  ]
]

comparison_table = [
  "list",
  ["Assessment Selection - FOIR", comparison_table_rows],
  [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
]

total_income_considered_paise = salary_income_paise + selected_income_paise

# Personal expenses (paise)
total_personal_expenses_paise =
  sp_applicant_list
  |> Enum.reduce(0, fn sp, total ->
    financial_info =
      case Map.get(sp, :sole_proprietorship_financial_info) do
        list when is_list(list) -> List.first(list) || %{}
        %{} = info -> info
        _ -> %{}
      end

    other_income_entries =
      Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
        Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
        []

    sp_personal_expenses = Enum.reduce(other_income_entries, 0, fn entry, sum ->
      personal_expenses =
        Map.get(entry, :sole_proprietorship_personal_expenses) ||
          Map.get(entry, "sole_proprietorship_personal_expenses") ||
          %{}

      personal_expenses_list =
        case personal_expenses do
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end

      Enum.reduce(personal_expenses_list, sum, fn pe_record, acc ->
        personal_expenses_udf =
          Map.get(pe_record, :udfd) ||
            Map.get(pe_record, "udfd") ||
            %{}

        house_rent = Map.get(pe_record, :house_rent_per_month) || Map.get(pe_record, "house_rent_per_month")
        children_education = Map.get(pe_record, :children_education_per_month) || Map.get(pe_record, "children_education_per_month")
        medical_cost = Map.get(pe_record, :medical_cost_per_month) || Map.get(pe_record, "medical_cost_per_month")
        other_personal_expense = Map.get(pe_record, :other_personal_expense_per_month) || Map.get(pe_record, "other_personal_expense_per_month")

        core_expenses_paise =
          [house_rent, children_education, medical_cost, other_personal_expense]
          |> Enum.reduce(0, fn value, field_acc ->
            if value != nil do
              amount_rupees = parse_money_rupees.(value)
              field_acc + trunc(amount_rupees * 100)
            else
              field_acc
            end
          end)

        udf_field_names = ["Life Insurance", "Health Insurance", "Vehicle Insurance", "Chit fund", "Electricity", "Groceries"]

        udf_expenses_paise =
          udf_field_names
          |> Enum.reduce(0, fn field_name, udf_acc ->
            field_value = Map.get(personal_expenses_udf, field_name)

            if field_value != nil and field_value != "" do
              amount_rupees = parse_money_rupees.(field_value)
              udf_acc + trunc(amount_rupees * 100)
            else
              udf_acc
            end
          end)

        acc + core_expenses_paise + udf_expenses_paise
      end)
    end)

    total + sp_personal_expenses
  end)

free_cash_flows_paise = total_income_considered_paise - existing_emi_paise - prospective_emi_paise - total_personal_expenses_paise

# Unsecured POS (paise)
unsecured_loan_types =
  [
    "Personal Loan",
    "Business Loan",
    "Credit Card",
    "BNPL",
    "Cash Credit",
    "Overdraft",
    "Capsafe Loan",
    "JLG / MFI loan",
    "Consumer Durable loan",
    "Other Unsecured Term loan",
    "Other unsecured loan"
  ]
  |> Enum.map(fn t -> t |> String.downcase() |> String.trim() end)

unsecured_pos_paise =
  sole_proprietorships
  |> Enum.reduce(0, fn sp, total ->
    credit_infos =
      Map.get(sp, :sole_proprietorship_credit_info) ||
        Map.get(sp, "sole_proprietorship_credit_info") ||
        []
      |> case do
        list when is_list(list) -> list
        %{} = info -> [info]
        _ -> []
      end

    sp_unsecured = Enum.reduce(credit_infos, 0, fn ci, sum ->
      existing_loans =
        Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) ||
          Map.get(ci || %{}, "sole_proprietorship_existing_loans", []) ||
          []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

      loans_unsecured = Enum.reduce(existing_loans, 0, fn loan, unsecured_sum ->
        loan_type_raw = Map.get(loan || %{}, :loan_type, "") || Map.get(loan || %{}, "loan_type", "") || ""
        loan_type = loan_type_raw |> to_string() |> String.downcase() |> String.trim()
        outstanding_amount_value = Map.get(loan || %{}, :outstanding_amount, %{amount: 0}) || Map.get(loan || %{}, "outstanding_amount", %{amount: 0}) || %{amount: 0}

        if loan_type in unsecured_loan_types do
          unsecured_sum + parse_money_paise.(outstanding_amount_value)
        else
          unsecured_sum
        end
      end)

      sum + loans_unsecured
    end)

    total + sp_unsecured
  end)

# Turnover inputs driven by FOIR selection (product checks removed)
pd_allowed_for_turnover = true

turnover_assessment_options =
  [{:banking_credit, business_income_for_foir_paise}, {:other_income, kachha_income_for_foir_paise}] ++
    (if pd_allowed_for_turnover, do: [{:pd_income, pd_income_for_foir_paise}], else: [])
  |> Enum.filter(fn {_k, v} -> is_number(v) and v > 0 end)

{overall_source_type_for_turnover, _} =
  case turnover_assessment_options do
    [] -> {:banking_credit, business_income_for_foir_paise}
    options -> Enum.max_by(options, fn {_k, v} -> v end)
  end

monthly_base_revenue_rupees =
  case overall_source_type_for_turnover do
    :other_income ->
      sp_applicant_list
      |> Enum.reduce(0, fn sp, acc ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        other_income_records =
          Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
            Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        other_income_records
        |> Enum.reduce(acc, fn record, acc2 ->
          udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
          month1 = Map.get(udfd_record, "Month 1 Revenue") || Map.get(record, :month_1_revenue) || Map.get(record, "month_1_revenue")
          month2 = Map.get(udfd_record, "Month 2 Revenue") || Map.get(udfd_record, "Month 2 Revenue*") || Map.get(record, :month_2_revenue) || Map.get(record, "month_2_revenue")
          month3 = Map.get(udfd_record, "Month 3 Revenue") || Map.get(udfd_record, "Month 3 Revenue*") || Map.get(record, :month_3_revenue) || Map.get(record, "month_3_revenue")
          amount1 = parse_udf_number.(month1)
          amount2 = parse_udf_number.(month2)
          amount3 = parse_udf_number.(month3)
          avg_revenue_rupees = div(amount1 + amount2 + amount3, 3)
          acc2 + avg_revenue_rupees
        end)
      end)

    :banking_credit ->
      sp_applicant_list
      |> Enum.reduce(0, fn sp, acc ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts) || Map.get(financial_info, "sole_proprietorship_bank_accounts") || []

        bank_accounts
        |> Enum.reduce(acc, fn account, acc2 ->
          analyses = Map.get(account, :sole_proprietorship_banking_analysis) || Map.get(account, "sole_proprietorship_banking_analysis") || []

          analyses
          |> Enum.reduce(acc2, fn analysis, acc3 ->
            breakdowns =
              Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                []
                |> case do
                  nil -> []
                  list when is_list(list) -> list
                  %{} = record -> [record]
                  _ -> []
                end

            {total_credits, count} =
              breakdowns
              |> Enum.reduce({0, 0}, fn record, {total_acc, count_acc} ->
                credit =
                  Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                    Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                    %{}

                business_credits_amount =
                  case Map.get(credit, :business_credits) ||
                         Map.get(credit, "business_credits") do
                    %Money{} = money -> money.amount
                    %{amount: amount} -> amount
                    amount when is_integer(amount) -> amount
                    _ -> nil
                  end

                case business_credits_amount do
                  nil -> {total_acc, count_acc}
                  amount -> {total_acc + amount, count_acc + 1}
                end
              end)

            avg_credits_rupees =
              case count do
                0 -> 0
                c -> (total_credits / 100) / c
              end

            acc3 + avg_credits_rupees
          end)
        end)
      end)

    :pd_income ->
      sp_applicant_list
      |> Enum.reduce(0, fn sp, acc ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        itr_entries =
          case Map.get(financial_info, :sole_proprietorship_itr_and_financials) || Map.get(financial_info, "sole_proprietorship_itr_and_financials") do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_entries
        |> Enum.reduce(acc, fn itr, acc2 ->
          income_sources =
            case Map.get(itr, :sole_proprietorship_income_sources) || Map.get(itr, "sole_proprietorship_income_sources") do
              nil -> []
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          total_revenue_rupees =
            income_sources
            |> Enum.reduce(0, fn record, revenue_acc ->
              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
              per_month_sale = Map.get(record, :value_1) || Map.get(record, "value_1") || 0
              sale_price = Map.get(record, :field_2) || Map.get(record, "field_2") || 0

              per_month_rupees = parse_udf_number.(per_month_sale)
              sale_price_rupees = parse_udf_number.(sale_price)
              operating_expense_value =
                Map.get(udfd, "Operating Expense") ||
                  Map.get(record, :operating_expenses) ||
                  Map.get(record, "operating_expenses") ||
                  Map.get(record, :value_3) ||
                  0
              expense_rupees = parse_udf_number.(operating_expense_value)
              net_revenue_rupees = max((per_month_rupees * sale_price_rupees) - expense_rupees, 0)
              revenue_acc + net_revenue_rupees
            end)

            acc2 + total_revenue_rupees
          end)
      end)
  end

# Annual salary (rupees)
total_salary_annual_rupees =
  sp_applicant_list
  |> Enum.reduce(0, fn sp, total ->
    financial_info =
      case Map.get(sp, :sole_proprietorship_financial_info) do
        list when is_list(list) -> List.first(list) || %{}
        %{} = info -> info
        _ -> %{}
      end

    salary_entries = Map.get(financial_info, :sole_proprietorship_salary) || Map.get(financial_info, "sole_proprietorship_salary") || []

    sp_salary = Enum.reduce(salary_entries, 0, fn salary_record, sum ->
      net_salary_value = Map.get(salary_record, :net_salary) ||
        Map.get(salary_record, "net_salary")
      net_salary_rupees = parse_money_rupees.(net_salary_value)
      sum + net_salary_rupees
    end)

    total + sp_salary
  end)

# Gross assessed annual turnover (rupees)
gross_assessed_annual_turnover_rupees = (monthly_base_revenue_rupees * 12) + (total_salary_annual_rupees * 12)

applied_loan_amount_rupees = parse_money_rupees.(applied_loan_amount_val)
total_unsecured_exposure_rupees = (unsecured_pos_paise / 100) + applied_loan_amount_rupees

unsecured_leverage_percentage =
  if gross_assessed_annual_turnover_rupees > 0 do
    (total_unsecured_exposure_rupees / gross_assessed_annual_turnover_rupees) * 100
  else
    0
  end

# Kept when UNSECURED LEVERAGE card is commented out; remove `_ =` if you restore that table
_ = unsecured_leverage_percentage

format_percentage = fn percentage_value ->
  if is_number(percentage_value) do
    :erlang.float_to_binary(percentage_value * 1.0, decimals: 2) <> "%"
  else
    "-"
  end
end

foir_table_rows_global =
  if selected_assessment != :none and is_number(selected_foir) do
    [
      [
        ["text", "Total Income considered for FOIR"],
        ["text", format_money_from_paise.(total_income_considered_paise)]
      ],
      [
        ["text", "Total EMI Obligations"],
        ["text", format_money_from_paise.(total_emi_paise)]
      ],
      [
        ["text", "FOIR"],
        ["text", format_foir.(selected_foir)]
      ],
      [
        ["text", "Free Cash Flows"],
        ["text", format_money_from_paise.(free_cash_flows_paise)]
      ],
      [
        ["text", "Unsecured POS"],
        ["text", format_money_from_paise.(unsecured_pos_paise)]
      ]
      # Hidden from UI: Unsecured Leverage row
      # ,
      # [
      #   ["text", "Unsecured Leverage"],
      #   ["text", format_percentage.(unsecured_leverage_percentage)]
      # ]
    ]
  else
    []
  end

foir_unavailable_message =
  if selected_assessment == :none do
    ["FOIR not available – no valid assessment option"]
  else
    []
  end

show_foir_table_global = length(foir_table_rows_global) > 0

# Preserve BRE UI sections with updated calculations
selected_income_for_foir_rupees = total_income_considered_paise / 100
total_existing_loan_emi_rupees = existing_emi_paise / 100
monthly_emi_rupees = prospective_emi_paise / 100
total_personal_expenses_rupees = total_personal_expenses_paise / 100
foir_percentage_value = selected_foir || 0

foir_status = if selected_assessment == :none, do: ["badge-warning", "Deviation"], else: ["badge-success", "Pass"]

# Backfill legacy summary variables with aggregates for downstream UI
business_breakdowns = [
  %{label: "Business Credits", net_income_before: business_credits_breakdown.net_income_before, factoring: nil, net_income_after: business_credits_breakdown.net_income_after, industry_margin: avg_business_credits_industry_margin, income_for_foir: business_income_for_foir_paise / 100},
  %{label: "Kachha Bills", net_income_before: nil, factoring: nil, net_income_after: nil, industry_margin: nil, income_for_foir: kachha_income_for_foir_paise / 100},
  %{label: "PD Income", net_income_before: pd_income_breakdown.net_income_before, factoring: pd_total_factor, net_income_after: pd_income_breakdown.net_income_after, industry_margin: avg_pd_industry_margin, income_for_foir: pd_income_for_foir_paise / 100}
] |> Enum.filter(fn row -> is_number(row.income_for_foir) and row.income_for_foir > 0 end)

salary_breakdowns =
  if salary_income_paise > 0 do
    [%{label: "Salary", net_salary: salary_income_paise / 100, factoring: nil, income_for_foir: salary_income_paise / 100}]
  else
    []
  end

foir_totals = %{
  business_breakdowns: business_breakdowns,
  salary_breakdowns: salary_breakdowns,
  source_types: if(selected_assessment == :none, do: [], else: [selected_assessment]),
  total_income_for_foir: total_income_considered_paise / 100
}

# Calculate per-person kaccha bills income (for both applicants and co-applicants)
# Using same logic as compute_kachha_income_for_foir_paise but per-person
per_person_kaccha_income = sole_proprietorships
|> Enum.map(fn sp ->
  person_name = Map.get(sp, :name, "Unknown") || Map.get(sp, "name", "Unknown")
  applicant_type = Map.get(sp, :applicant_type, "") || Map.get(sp, "applicant_type", "")
  person_label = "#{person_name} (#{applicant_type})"

  business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
  get_business_info_by_idx = fn idx ->
    Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
  end
  get_industry_margin_for_idx = fn idx ->
    business_info = get_business_info_by_idx.(idx)
    business_info_udf = udf.(business_info)
    nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
    locality = Map.get(business_info_udf, "Locality Type")
    get_industry_margin.(nob, locality)
  end

  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  other_income_records = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) ||
                         Map.get(financial_info, "sole_proprietorship_other_income_and_expenses", []) ||
                         []
  |> case do
    list when is_list(list) -> list
    %{} = record -> [record]
    _ -> []
  end

  # Calculate all kaccha bills fields for this person (aggregating across all records)
  person_kaccha_data = other_income_records
  |> Enum.with_index()
  |> Enum.reduce(%{net_income_before: 0, net_income_after: 0, income_for_foir: 0, industry_margins: [], factors: []}, fn {record, record_idx}, acc ->
    udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

    month1 = Map.get(udfd_record, "Month 1 Revenue") || Map.get(record, :month_1_revenue) || Map.get(record, "month_1_revenue")
    month2 = Map.get(udfd_record, "Month 2 Revenue") || Map.get(udfd_record, "Month 2 Revenue*") || Map.get(record, :month_2_revenue) || Map.get(record, "month_2_revenue")
    month3 = Map.get(udfd_record, "Month 3 Revenue") || Map.get(udfd_record, "Month 3 Revenue*") || Map.get(record, :month_3_revenue) || Map.get(record, "month_3_revenue")

    amount1 = parse_udf_number.(month1)
    amount2 = parse_udf_number.(month2)
    amount3 = parse_udf_number.(month3)

    average_net_monthly_revenue_rupees = div(amount1 + amount2 + amount3, 3)
    total_operating_expenses_rupees = extract_operating_expenses_rupees.([record])
    base_revenue_rupees = average_net_monthly_revenue_rupees

    # Net Monthly Income (Before Factoring)
    net_income_before_rupees = average_net_monthly_revenue_rupees - total_operating_expenses_rupees

    factor = if base_revenue_rupees > 0 and avg_business_credits_rupees / base_revenue_rupees > 0.75 do
      1.0
    else
      0.75
    end

    # Net Monthly Income (After Factoring)
    net_income_after_rupees = net_income_before_rupees * factor

    net_margin = if base_revenue_rupees > 0 do
      ((base_revenue_rupees - total_operating_expenses_rupees) * factor / base_revenue_rupees) * 100
    else
      nil
    end

    industry_margin = get_industry_margin_for_idx.(record_idx)

    effective_margin = case {net_margin, industry_margin} do
      {nm, im} when is_number(nm) and is_number(im) -> min(nm, im)
      _ -> nil
    end

    income_considered_rupees = if effective_margin && base_revenue_rupees > 0 do
      base_revenue_rupees * (effective_margin / 100)
    else
      0
    end

    # Aggregate values
    updated_industry_margins = if industry_margin != nil do
      acc.industry_margins ++ [industry_margin]
    else
      acc.industry_margins
    end

    %{
      net_income_before: acc.net_income_before + net_income_before_rupees,
      net_income_after: acc.net_income_after + net_income_after_rupees,
      income_for_foir: acc.income_for_foir + income_considered_rupees,
      industry_margins: updated_industry_margins,
      factors: acc.factors ++ [factor]
    }
  end)

  # Calculate average factoring and industry margin
  avg_factor = case person_kaccha_data.factors do
    [] -> nil
    factors -> Enum.sum(factors) / length(factors)
  end

  avg_industry_margin = case person_kaccha_data.industry_margins do
    [] -> nil
    margins -> Enum.sum(margins) / length(margins)
  end

  # Only include if there's income for FOIR
  if person_kaccha_data.income_for_foir > 0 do
    %{
      label: person_label,
      net_income_before: person_kaccha_data.net_income_before,
      factoring: avg_factor,
      net_income_after: person_kaccha_data.net_income_after,
      industry_margin: avg_industry_margin,
      income_for_foir: person_kaccha_data.income_for_foir
    }
  else
    nil
  end
end)
|> Enum.filter(&(&1 != nil))

# Create per-business breakdown table (excluding kaccha bills - will add per-person)
business_table_rows = Enum.map(foir_totals.business_breakdowns || [], fn business ->
  # Skip Kachha Bills - we'll add per-person entries instead
  if business.label == "Kachha Bills" do
    nil
  else
    [
      business.label,
      round_value.(business.net_income_before, 2),
      (if is_number(business.factoring), do: round_value.(business.factoring, 2), else: "—"),
      round_value.(business.net_income_after, 2),
      round_value.(business.industry_margin, 2),
      round_value.(business.income_for_foir, 2)
    ]
  end
end)
|> Enum.filter(&(&1 != nil))

# Add per-person kaccha bills rows
kaccha_table_rows = Enum.map(per_person_kaccha_income, fn person_data ->
  [
    "Kachha Bills - #{person_data.label}",
    round_value.(person_data.net_income_before, 2),
    (if is_number(person_data.factoring), do: round_value.(person_data.factoring, 2), else: "—"),
    round_value.(person_data.net_income_after, 2),
    round_value.(person_data.industry_margin, 2),
    round_value.(person_data.income_for_foir, 2)
  ]
end)

# Create salary breakdown table
salary_table_rows = Enum.map(foir_totals.salary_breakdowns || [], fn salary ->
  [
    salary.label,
    round_value.(salary.net_salary, 2),
    round_value.(salary.factoring, 2),
    "—",  # No "after factoring" for salary (it's already factored)
    "—",  # No industry margin for salary
    round_value.(salary.income_for_foir, 2)
  ]
end)

# Combine business, kaccha, and salary rows
all_table_rows = business_table_rows ++ kaccha_table_rows ++ salary_table_rows

business_table = if length(all_table_rows) > 0 do
  [
    ["Source", "Net Monthly Income (Before Factoring)", "Factoring", "Net Monthly Income (After Factoring)", "Industry Margin (%)", "Income Considered for FOIR"] |
    all_table_rows
  ]
else
  [
    ["Source", "Net Monthly Income (Before Factoring)", "Factoring", "Net Monthly Income (After Factoring)", "Industry Margin (%)", "Income Considered for FOIR"],
    ["No income sources found", "—", "—", "—", "—", "—"]
  ]
end

# Add FOIR CALCULATION - PER INCOME SOURCE table as the first table
foir_per_income_source_table = table("FOIR CALCULATION - PER INCOME SOURCE", :table, business_table)

foir_table =
  case {show_foir_table_global, foir_unavailable_message} do
    {true, _} ->
      rows = [
        ["INCOME ASSESSMENT", Atom.to_string(selected_assessment)],
        ["TOTAL INCOME CONSIDERED FOR FOIR", round_value.(selected_income_for_foir_rupees, 2)],
        ["FIXED OBLIGATIONS FOR FOIR", round_value.(total_existing_loan_emi_rupees, 2)],
        ["EMI FOR PROPOSED LOAN", round_value.(monthly_emi_rupees, 2)],
        ["SUM OF OBLIGATION AND EMI", round_value.(total_emi_paise / 100, 2)],
        ["FOIR %", round_value.(foir_percentage_value, 2)],
        ["STATUS", foir_status]
      ]

      table("FOIR", :table, [["Key", "Value"] | rows])

    {false, [msg]} ->
      table("FOIR", :table, [["Key", "Value"] | [["NOTICE", msg]]])

    _ ->
      nil
  end

# Unsecured leverage summary
#unsecured_leverage_status = if unsecured_leverage_percentage <= 25, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]

#info =
#  summary(info, "UNSECURED LEVERAGE CALCULATION", :list, [
 #   %{key: "Unsecured POS", value: round_value.(unsecured_pos_paise / 100, 2)},
 #   %{key: "Applied Loan Amount", value: round_value.(applied_loan_amount_rupees, 2)},
 #   %{key: "Total Unsecured Exposure", value: round_value.(total_unsecured_exposure_rupees, 2)},
 #   %{key: "Gross Assessed Annual Turnover", value: round_value.(gross_assessed_annual_turnover_rupees, 2)},
 #   %{key: "Unsecured Leverage", value: Float.to_string(round_value.(unsecured_leverage_percentage, 2)) <> "%"},
 #   %{key: "STATUS", value: unsecured_leverage_status}
 # ])

# Free cash flow summary
cash_flow = free_cash_flows_paise / 100
cash_flow_status = if cash_flow > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]

cash_flow_rows = [
  ["Total Income (Considered for FOIR)", round_value.(selected_income_for_foir_rupees, 2)],
  ["Fixed EMI Obligations", round_value.(total_existing_loan_emi_rupees, 2)],
  ["EMI for Proposed Loan", round_value.(monthly_emi_rupees, 2)],
  ["Personal Expenses", round_value.(total_personal_expenses_rupees, 2)],
  ["Cash Flow", round_value.(cash_flow, 2)],
  ["STATUS", cash_flow_status]
]

cash_flows_table = table("CASH FLOWS", :table, [["Key", "Value"] | cash_flow_rows])

# Unsecured leverage — entire "UNSECURED LEVERAGE CALCULATION" card hidden from Financial Analysis UI
# (restore by uncommenting below and adding `unsecured_leverage_table` back to financial_analysis_tables)
# unsecured_leverage_status =
#   if (unsecured_leverage_percentage || 0) <= 25 do
#     ["badge-success", "Pass"]
#   else
#     ["badge-warning", "Deviation"]
#   end
#
# unsecured_leverage_rows = [
#   ["Unsecured POS", round_value.((unsecured_pos_paise || 0) / 100, 2)],
#   ["Applied Loan Amount", round_value.(applied_loan_amount_rupees || 0, 2)],
#   ["Total Unsecured Exposure", round_value.(total_unsecured_exposure_rupees || 0, 2)],
#   ["Gross Assessed Annual Turnover", round_value.(gross_assessed_annual_turnover_rupees || 0, 2)],
#   ["Unsecured Leverage", Float.to_string(round_value.(unsecured_leverage_percentage || 0, 2)) <> "%"],
#   ["STATUS", unsecured_leverage_status]
# ]
#
# unsecured_leverage_table = table("UNSECURED LEVERAGE CALCULATION", :table, [["Key", "Value"] | unsecured_leverage_rows])

# Collect Financial Analysis tables for grouped section later
financial_analysis_tables =
  [foir_per_income_source_table, foir_table, cash_flows_table]
  |> Enum.filter(&(!is_nil(&1)))

# Checks alignment
info = if foir_status == ["badge-success", "Pass"], do: reference_check.(info, "FOIR", :passed, sp_income || []), else: reference_check.(info, "FOIR", :failed, sp_income || [])

# Checks if any of the demographics check fails and adds it to checks section
info = if Enum.any?(sp_demographics || [], fn [_,_,x,_, _] -> x == ["badge-warning", "Deviation"] end) or length(sp_demographics || []) == 0,
  do: reference_check.(info, "DEMOGRAPHICS - OVERALL", :failed, sp_demographics),
  else: reference_check.(info, "DEMOGRAPHICS - OVERALL", :passed, sp_demographics)

# Adds Demographics checks to summary section if present
sp_demographics_with_action =
  if sp_demographics != nil and length(sp_demographics) > 0 do
    sp_demographics ++ [
      ["Manage Applicants", "Add/Edit Sole Proprietorships", ["badge-info", "Action"], ["form", "Upload", create_sole_prop_encoded], "Demographics Section"],
      ["Export Full Application", "Templates & full application export", ["badge-info", "Action"], ["form", "Full Application Download", full_application_export_encoded], "Demographics Section"]
    ]
  else
    [
      ["Manage Applicants", "Add/Edit Sole Proprietorships", ["badge-info", "Action"], ["form", "Upload", create_sole_prop_encoded], "Demographics Section"],
      ["Export Full Application", "Templates & full application export", ["badge-info", "Action"], ["form", "Full Application Download", full_application_export_encoded], "Demographics Section"]
    ]
  end

info = summary(info, ["DEMOGRAPHICS", "", [application_attachment_export, "Download", [demographics_files]]], :table, [summary_title | sp_demographics_with_action])


"WORKS - 8"

# Helper function to perform credit bureau checks
check_credit_bureau = fn(credit_info, person_type) ->
  credit_checks = []

  if credit_info not in [%{}, nil] do
    credit_bureau_raw = Map.get(credit_info, :credit_bureau, "") || ""
    credit_bureau = String.trim(credit_bureau_raw)
    credit_score_raw = Map.get(credit_info, :credit_score, nil)

    # Convert credit_score to integer if it's a string
    credit_score = case credit_score_raw do
      val when is_integer(val) -> val
      val when is_float(val) -> trunc(val)
      val when is_binary(val) ->
        case Integer.parse(val) do
          {int_val, _} -> int_val
          :error -> nil
        end
      _ -> credit_score_raw
    end

    credit_checks = case credit_bureau do
      "CIBIL" ->
        cond do
          credit_score != nil and credit_score in 650..900 ->
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "Credit Score Verified",
                             ["badge-success", "Pass"],
                             "Score meets minimum requirement of 650",
                             "Bureau Section"]]
          credit_score != nil and credit_score in 625..649 ->
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "Score In Deviation Range",
                             ["badge-warning", "Deviation"],
                             "Score within acceptable deviation range (625-649). Requires justification.",
                             "Bureau Section"]]
          credit_score == -1 ->
            # New to Credit logic (no product): Co-Applicant Pass, Applicant Deviation
            {status, action} = cond do
              person_type == "Co-Applicant" ->
                {["badge-success", "Pass"], "None"}
              true ->
                {["badge-warning", "Deviation"], "No credit history. Additional assessment required."}
            end
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "New to Credit",
                             status,
                             action,
                             "Bureau Section"]]
          true ->
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "Score Below Minimum",
                             ["badge-warning", "Deviation"],
                             "Score below minimum acceptable range of 625",
                             "Bureau Section"]]
        end

      "Equifax" ->
        cond do
          credit_score != nil and credit_score in 650..900 ->
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "Credit Score Verified",
                             ["badge-success", "Pass"],
                             "Score meets minimum requirement of 650",
                             "Bureau Section"]]
          credit_score != nil and credit_score in 625..649 ->
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "Score In Deviation Range",
                             ["badge-warning", "Deviation"],
                             "Score within acceptable deviation range (625-649). Requires justification.",
                             "Bureau Section"]]
          credit_score == -1 ->
            # New to Credit logic (no product): Co-Applicant Pass, Applicant Deviation
            {status, action} = cond do
              person_type == "Co-Applicant" ->
                {["badge-success", "Pass"], "None"}
              true ->
                {["badge-warning", "Deviation"], "No credit history. Additional assessment required."}
            end
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "New to Credit",
                             status,
                             action,
                             "Bureau Section"]]
          true ->
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "Score Below Minimum",
                             ["badge-warning", "Deviation"],
                             "Score below minimum acceptable range of 625",
                             "Bureau Section"]]
        end

      "CRIF" ->
        cond do
          credit_score != nil and credit_score in 600..900 ->
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "Credit Score Verified",
                             ["badge-success", "Pass"],
                             "Score meets minimum requirement of 600",
                             "Bureau Section"]]
          credit_score != nil and credit_score in 575..599 ->
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "Score In Deviation Range",
                             ["badge-warning", "Deviation"],
                             "Score within acceptable deviation range (575-599). Requires justification.",
                             "Bureau Section"]]
          credit_score == -1 ->
            # New to Credit logic (no product): Co-Applicant Pass, Applicant Deviation
            {status, action} = cond do
              person_type == "Co-Applicant" ->
                {["badge-success", "Pass"], "None"}
              true ->
                {["badge-warning", "Deviation"], "No credit history. Additional assessment required."}
            end
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "New to Credit",
                             status,
                             action,
                             "Bureau Section"]]
          true ->
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "Score Below Minimum",
                             ["badge-warning", "Deviation"],
                             "Score below minimum acceptable range of 575",
                             "Bureau Section"]]
        end

      # Unsupported bureau
      _ ->
        credit_checks ++ [["Credit Score - #{person_type}",
                          "Unsupported Credit Bureau",
                          ["badge-warning", "Deviation"],
                          "Credit report required from CIBIL (650+), Equifax (650+), or CRIF (600+)",
                          "Bureau Section"]]
    end

    # Checks if there are existing loans
    existing_loans = Map.get(credit_info, :sole_proprietorship_existing_loans, []) || []
    credit_checks = if length(existing_loans) > 0 or (credit_score != nil and credit_score < 299) do
      # Checks if the overdue amount is not more than 5000
      och = Enum.filter(existing_loans, fn sp_existing_loan ->
        overdue = Map.get(sp_existing_loan || %{}, :overdue, %{amount: 0}) || %{amount: 0}
        last_report_date = Map.get(sp_existing_loan || %{}, :last_report_date, nil)
        return_amount.(overdue) > 5000 and date_diff_today.(last_report_date) < 365
      end)
      credit_checks = if length(och) > 0,
        do: credit_checks ++ [["Credit Overdue - #{person_type}", "Significant Overdue", ["badge-warning", "Deviation"], "Need Clearance Proof", "Bureau Section & Bureau Overdue Section"]],
        else: credit_checks ++ [["Credit Overdue - #{person_type}", "No Significant Overdue", ["badge-success", "Pass"], "None", "Bureau Section & Bureau Overdue Section"]]

      credit_checks
    else
      credit_checks = credit_checks ++ [["Credit Overdue - #{person_type}", "No Existing Loan Details Present", ["badge-success", "Pass"], "None", "Bureau Section & Bureau Overdue Section"]]
    end

    credit_checks
  else
    []
  end
end

# Checks if the credit scores are present and within the range specific for the current program
{info, credit_bureau_tables} = Enum.reduce(sole_proprietorships || [], {info, []}, fn sole_proprietorship, {i, acc_tables} ->
  credit_checks = []

  # Get applicant type
  applicant_type = Map.get(sole_proprietorship || %{}, :applicant_type, "")
  person_label = case applicant_type do
    "Applicant" -> "Applicant"
    "Co-Applicant" -> "Co-Applicant"
    _ -> "Unknown"
  end

  # Get credit info
  credit_info_list = Map.get(sole_proprietorship || %{}, :sole_proprietorship_credit_info, []) || []
  credit_info = List.first(credit_info_list) || %{}

  # Perform credit bureau checks
  credit_checks = check_credit_bureau.(credit_info, person_label)

  "LOOP -1"
  # Checks if any of the credit checks failed and show it in checks section
  sp_name = Map.get(sole_proprietorship || %{}, :name, "Unknown")
  i = if Enum.any?(credit_checks || [], fn [_,_,x,_,_] -> x == ["badge-warning", "Deviation"] end) or length(credit_checks || []) == 0,
    do: reference_check.(i, "CREDIT BUREAU - " <> sp_name, :failed, credit_checks),
    else: reference_check.(i, "CREDIT BUREAU - " <> sp_name, :passed, credit_checks)

  "LOOP -2"
  credit_checks
  credit_checks_with_action =
    if credit_checks != nil and length(credit_checks) > 0 do
      credit_checks ++ [["Manage Credit Info", "Add/Edit Credit Information", ["badge-info", "Action"], ["form", "Upload", sole_prop_credit_info_encoded], "Credit Information Section"]]
    else
      [["No credit information available", "—", ["badge-warning", "Deviation"], "Credit information not found", "Bureau Section"],
       ["Manage Credit Info", "Add/Edit Credit Information", ["badge-info", "Action"], ["form", "Upload", sole_prop_credit_info_encoded], "Credit Information Section"]]
    end

  credit_table = table("CREDIT BUREAU - " <> sp_name, :table, [summary_title | credit_checks_with_action])

  {i, acc_tables ++ [credit_table]}
end)

"LOOP -END"

sp_banking

unsecured_leverage = if net_income != 0 and net_income * 12 != 0 do
  (total_outstanding / (net_income * 12)) * 100
else
  0
end

# sp_income = if unsecured_leverage <= 25,
#   do: sp_income ++ [["Max Unsecured Leverage", "Maximum 25% of Assessed Gross Turnover (TO) allowed as unsecured leverage", ["badge-success", "Pass"], "None", "Unsecured Leverage"]],
#   else:  sp_income ++ [["Max Unsecured Leverage", "Maximum 25% of Assessed Gross Turnover (TO) allowed as unsecured leverage", ["badge-warning", "Deviation"], "Unsecured leverage to be max 25% of Gross Assessed Annual Turnover", "Unsecured Leverage"]]

# sp_income = if net_monthly_business_income >= 10_000,
#   do: sp_income ++ [["Net Monthly Income Validation", "Minimum monthly business income: ₹10,000.", ["badge-success", "Pass"], "None", "Income Restrictions Section"]],
#   else: sp_income ++ [["Net Monthly Income Validation", "Minimum monthly business income: ₹10,000.", ["badge-warning", "Deviation"], "Minimum Business Income to be ₹10,000/- per month from the primary business.", "Income Restrictions Section"]]

# Cash Flow Assessment - Commented out
# sp_income = if (net_cash_flow / 12) - monthly_emi >= 0,
#   do: sp_income ++ [["Cash Flow Assessment", "Cash flow analysis based on gross turnover, business expenses, and fixed/household obligations noted during PD.", ["badge-success", "Pass"], "None", "Income Assessment Section"]],
#   else: sp_income ++ [["Cash Flow Assessment", "Cash flow analysis based on gross turnover, business expenses, and fixed/household obligations noted during PD.", ["badge-warning", "Deviation"], "Deviation allowed up to 10% on standard industry margin with proper justification.", "Income Assessment Section"]]

# Keep heading only
# sp_income = sp_income ++ [["Cash Flow Assessment", "", "", "", "Income Assessment Section"]]

# sp_income = if (net_monthly_business_income - obligations - house_expenses - monthly_emi) > 0,
#   do: sp_income ++ [["Net Monthly Income", "Validate applicant's net monthly income post deductions.", ["badge-success", "Pass"], "None", "Free Cash Flow Section"]],
#   else: sp_income ++ [["Net Monthly Income", "Validate applicant's net monthly income post deductions.", ["badge-error", "Fail"], "No Deviation Allowed", "Free Cash Flow Section"]]

# # Net Cash Flow Check - Added to Income Assessment
# sp_income = Enum.reduce(sp_applicant_list || [], sp_income, fn sp, acc ->
#   # Get financial info with nil handling
#   financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})

#   # Get business income from P&L
#   pnl_info = List.first(financial_info.sole_proprietorship_itr_and_financials || [])
#              |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#              |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
#              |> then(fn x -> if(x == nil, do: %{}, else: x) end)

#   business_income = return_amount.(Map.get(pnl_info, :ebidta, %{amount: 0})) / 12

#   # Get salary income
#   salary_list = Map.get(financial_info || %{}, :sole_proprietorship_salary, [])
#   salary_details = if is_list(salary_list), do: List.first(salary_list), else: %{}
#   net_salary = case Map.get(salary_details || %{}, :net_salary) do
#     nil -> %{amount: 0}
#     val when is_map(val) -> val
#     _ -> %{amount: 0}
#   end
#   salary_income = return_amount.(net_salary)

#   # Get other income
#   other_income_list = Map.get(financial_info || %{}, :sole_proprietorship_other_income_and_expenses, [])
#   other_income = Enum.reduce(other_income_list || [], 0, fn income, sum ->
#     sum + return_amount.(Map.get(income || %{}, :net_monthly_income, %{amount: 0}))
#   end)

#   # Get monthly household expenses
#   family_info = Map.get(sp || %{}, :sole_proprietorship_family_info, %{})
#   monthly_household_expenses = return_amount.(Map.get(family_info || %{}, :monthly_household_expenses, %{amount: 0}))

#   # Calculate total monthly income and free cash flow
#   total_monthly_income = business_income + salary_income + other_income
#   total_obligations = obligations + monthly_emi
#   free_cash_flow = total_monthly_income - total_obligations - monthly_household_expenses

#   cond do
#     # No income data
#     total_monthly_income == 0 ->
#       acc ++ [["Net Cash Flow",
#               "Missing Income Data - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Income data not available",
#               "Free Cash Flow Section"]]

#     # High household expenses but manageable
#     monthly_household_expenses > 0.4 * total_monthly_income and free_cash_flow > 0.8 * monthly_emi ->
#       acc ++ [["Net Cash Flow",
#               "High Household Expenses - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Verify if abnormal household expenses of #{if monthly_household_expenses == 0, do: 0, else: Float.round(monthly_household_expenses, 2)} are hampering free cash flow",
#               "Free Cash Flow Section"]]

#     # Sufficient free cash flow
#     free_cash_flow > monthly_emi ->
#       acc ++ [["Net Cash Flow",
#               "Sufficient Cash Flow - " <> (sp.name || "Unknown"),
#               ["badge-success", "Pass"],
#               "Free cash flow of #{if free_cash_flow in [nil, 0.0], do: 0, else: Float.round(free_cash_flow, 2)} exceeds proposed obligation of #{if monthly_emi == 0.0, do: 0, else: Float.round(monthly_emi, 2)}",
#               "Free Cash Flow Section"]]

#     # Insufficient free cash flow
#     true ->
#       acc ++ [["Net Cash Flow",
#               "Insufficient Cash Flow - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Free cash flow of #{if free_cash_flow in [nil, 0.0], do: 0, else: Float.round(free_cash_flow, 2)} less than proposed obligation of #{if monthly_emi == 0.0, do: 0, else: Float.round(monthly_emi, 2)}",
#               "Free Cash Flow Section"]]
#   end
# end)

# # Industry Margin Check - Added to Income Assessment
# sp_income = Enum.reduce(sp_applicant_list || [], sp_income, fn sp, acc ->
#   # Get financial info and business info with nil handling
#   financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
#   business_info = List.first(sp.sole_proprietorship_business_info || []) || %{}

#   # Get monthly revenue and net income from P&L with nil handling
#   pnl_info = List.first(financial_info.sole_proprietorship_itr_and_financials || [])
#              |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#              |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
#              |> then(fn x -> if(x == nil, do: %{}, else: x) end)

#   total_revenue = Map.get(pnl_info, :total_revenue, %{amount: 0})
#   monthly_revenue = if total_revenue == nil, do: 0, else: return_amount.(total_revenue) / 12

#   ebidta = Map.get(pnl_info, :ebidta, %{amount: 0})
#   net_monthly_income = if ebidta == nil, do: 0, else: return_amount.(ebidta) / 12

#   # Get industry margin with nil handling
#   industry_margin = case Map.get(business_info || %{}, :industry_margin) do
#     nil -> 0
#     margin when is_number(margin) -> margin
#     _ -> 0
#   end

#   # Calculate actual margin with nil/zero handling
#   actual_margin = cond do
#     monthly_revenue == nil or monthly_revenue == 0 -> 0
#     net_monthly_income == nil -> 0
#     true -> (net_monthly_income / monthly_revenue) * 100
#   end

#   margin_difference = actual_margin - industry_margin

#   cond do
#     # No revenue or income data
#     monthly_revenue == 0 or net_monthly_income == 0 ->
#       acc ++ [["Industry Margin",
#               "Missing Financial Data - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Revenue or income data not available",
#               "Income Assessment Section"]]

#     # Revenue below threshold - no check needed
#     monthly_revenue <= 150_000 ->
#       acc ++ [["Industry Margin",
#               "Low Revenue Business - " <> (sp.name || "Unknown"),
#               ["badge-success", "Pass"],
#               "Monthly revenue below 1.5L threshold",
#               "Income Assessment Section"]]

#     # Margin within industry standard
#     margin_difference <= 0 ->
#       acc ++ [["Industry Margin",
#               "Standard Margins - " <> (sp.name || "Unknown"),
#               ["badge-success", "Pass"],
#               "Business margins within industry standards",
#               "Income Assessment Section"]]

#     # Margin slightly higher than industry
#     margin_difference > 0 and margin_difference <= 10 ->
#       acc ++ [["Industry Margin",
#               "Higher Margins - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Business margins are #{Float.round(margin_difference, 2)}% higher than defined industry margins; justification with risk mitigants is required",
#               "Income Assessment Section"]]

#     # Margin significantly higher than industry
#     true ->
#       acc ++ [["Industry Margin",
#               "Excessive Margins - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Business margins exceed industry standards by #{Float.round(margin_difference || 0.0, 2)}%",
#               "Income Assessment Section"]]
#   end
# end)

# Income assessment table output removed as requested (keep checks/logic intact)
# info = if sp_income != nil, do: summary(info, "INCOME ASSESSMENT", :table, [summary_title | sp_income]), else: info

info = if Enum.any?(sp_income || [], fn [_,_,x,_, _] -> x != ["badge-success", "Pass"] end) or length(sp_income || []) == 0,
  do: reference_check.(info, "INCOME & ELIGIBILITY CHECKS", :failed, sp_income),
  else: reference_check.(info, "INCOME & ELIGIBILITY CHECKS", :passed, sp_income)

# Checks if the bank statements are available for 6 months for the sole propreitorships
sp_banking = Enum.reduce(sp_applicant_list || [], sp_banking, fn sp, spb ->
  financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{}) || %{}
  bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, []) || []
  sp_name = Map.get(sp || %{}, :name, "Unknown")

  ba = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
    Enum.any?(banking_analysis, fn analysis ->
      statement_from = Map.get(analysis || %{}, :statement_from, nil)
      statement_to = Map.get(analysis || %{}, :statement_to, nil)
      (date_diff.(statement_from, statement_to) > 180 and loan_amount > 100_000) or (date_diff.(statement_from, statement_to) > 90 and loan_amount <= 100_000)
    end)
  end)

  bb = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
    Enum.any?(banking_analysis, fn analysis ->
      last_transaction_date = Map.get(analysis || %{}, :last_transaction_date, nil)
      if last_transaction_date, do: date_diff_today.(last_transaction_date) <=31, else: false
    end)
  end)

  # Check EMI/Cheque bounces in last 6 months
  bc = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
    Enum.any?(banking_analysis, fn analysis ->
      hygiene_check = Map.get(analysis || %{}, :sole_proprietorship_hygiene_check, %{}) || %{}

      # Get bounce counts for last 6 months
      l6m_emi_bounces = Map.get(hygiene_check, :l6m_emi_bounces, 0) || 0
      l6m_cheque_returns = Map.get(hygiene_check, :l6m_cheque_returns, 0) || 0

      # Check if either bounce type exceeds 2 in last 6 months
      l6m_emi_bounces > 2 or l6m_cheque_returns > 2
    end)
  end)

  bc

  spb = if length(ba) > 0,
    do: spb ++ [["Bank Account Verification", "Bank Statement Period Verified - " <> sp_name, ["badge-success", "Pass"], "None", "Banking Norms Section"]],
    else: spb ++ [["Bank Account Verification", "Insufficient Bank Statement - " <> sp_name, ["badge-warning", "Deviation"], "Need Bank Statement for 6 Months", "Banking Norms Section"]]

  spb = if length(bb) > 0,
    do: spb ++ [["Transaction Activity", "Active Transaction Activity Verified - " <> sp_name, ["badge-success", "Pass"], "None", "Banking Norms Section"]],
    else: spb ++ [["Transaction Activity", "No Recent Transaction Activity - " <> sp_name, ["badge-warning", "Deviation"], "Deviation at L2/L3 if Justified", "Banking Norms Section"]]

  spb = if length(bc) == 0,
    do: spb ++ [["EMI/Chq Bounce Check 1",
                 "EMI/Cheque Bounce Check Verified - " <> sp_name,
                 ["badge-success", "Pass"],
                 "None",
                 "Banking Norms Section"]],
    else: spb ++ [["EMI/Chq Bounce Check 1",
                   "High Bounce Rate - " <> sp_name,
                   ["badge-warning", "Deviation"],
                   "EMI/Chq bounce >2 in L6M",
                   "Banking Norms Section"]]

  # Check EMI/Cheque bounces in last 1 month
  bd = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
    Enum.any?(banking_analysis, fn analysis ->
      hygiene_check = Map.get(analysis || %{}, :sole_proprietorship_hygiene_check, %{}) || %{}

      # Get bounce counts for last 1 month
      l1m_emi_bounces = Map.get(hygiene_check, :l1m_emi_bounces, 0) || 0
      l1m_cheque_returns = Map.get(hygiene_check, :l1m_cheque_returns, 0) || 0

      # Check if there are any bounces in last month
      l1m_emi_bounces > 0 or l1m_cheque_returns > 0
    end)
  end)

  spb = if length(bd) == 0,
    do: spb ++ [["EMI/Chq Bounce Check 2",
                 "No Recent Bounces - " <> sp_name,
                 ["badge-success", "Pass"],
                 "None",
                 "Banking Norms Section"]],
    else: spb ++ [["EMI/Chq Bounce Check 2",
                   "Recent Bounces Present - " <> sp_name,
                   ["badge-warning", "Deviation"],
                   "EMI/Chq bounce in L1M",
                   "Banking Norms Section"]]
end)

#ABB & ABC checks

# ... existing code ...

# Bank Balance and Credits Validation
sp_banking = Enum.reduce(sp_applicant_list || [], sp_banking, fn sp, acc ->
  # Get financial and banking info
  financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
  banking_info = Map.get(financial_info || %{}, :sole_proprietorship_bank_accounts, [])

  # Get loan amount and EMI from application-level loan_requirement (not from individual SP)
  # loan_requirement is already defined globally at line ~189
  loan_amount = return_amount.(Map.get(loan_requirement || %{}, :applied_loan_amount, %{amount: 0}))
  applied_loan_interest = Map.get(loan_requirement || %{}, :applied_loan_interest, 0)
  applied_loan_tenure = Map.get(loan_requirement || %{}, :applied_loan_tenure, 0)

  # Calculate EMI using formula: [P x R x (1+R)^N] / [(1+R)^N-1]
  monthly_emi = if loan_amount > 0 and applied_loan_interest > 0 and applied_loan_tenure > 0 do
    monthly_rate = applied_loan_interest / 12 / 100
    numerator = loan_amount * monthly_rate * :math.pow(1 + monthly_rate, applied_loan_tenure)
    denominator = :math.pow(1 + monthly_rate, applied_loan_tenure) - 1
    numerator / denominator
  else
    0.0
  end

  # Calculate required threshold for ABC only (ABB is checked separately)
  min_abc = if loan_amount > 300_000, do: monthly_emi * 2, else: 0.0

  # Calculate ABC across all bank accounts by summing credits from breakdown records and averaging
  {total_credits_sum, breakdown_count} = Enum.reduce(banking_info || [], {0, 0}, fn bank_account, {credits_acc, count_acc} ->
    analysis_list = Map.get(bank_account || %{}, :sole_proprietorship_banking_analysis, [])

    # Get credits from all breakdown records within this banking analysis
    Enum.reduce(analysis_list || [], {credits_acc, count_acc}, fn analysis, {inner_credits, inner_count} ->
      # Get breakdown records for this analysis
      breakdown_records = case Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                              Map.get(analysis, :sole_proprietorship_banking_analysis_breakdown) ||
                              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdown") do
        nil -> []
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end

      # Sum all credits from breakdown records
      {breakdown_credits, breakdown_records_count} = Enum.reduce(breakdown_records, {0, 0}, fn record, {acc_credits, acc_count} ->
        credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                 Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") || %{}

        # Try multiple field names for credits
        credits_value = Map.get(credit, :total_credits) ||
                        Map.get(credit, "total_credits") ||
                        Map.get(credit, :business_credits) ||
                        Map.get(credit, "business_credits") ||
                        %{amount: 0}

        # Use return_amount to properly convert from paisa to rupees
        credits_amount = return_amount.(credits_value)

        if credits_amount > 0 do
          {acc_credits + credits_amount, acc_count + 1}
        else
          {acc_credits, acc_count}
        end
      end)

      {inner_credits + breakdown_credits, inner_count + breakdown_records_count}
    end)
  end)

  # Calculate average ABC (must be float for Float.round/2 — integer 0 crashes Elixir 1.18+)
  total_abc = if breakdown_count > 0, do: total_credits_sum / breakdown_count, else: 0.0

  cond do
    # No loan amount or EMI specified
    loan_amount == 0 or monthly_emi == 0 ->
      missing_details = cond do
        loan_amount == 0 and monthly_emi == 0 -> "Both loan amount and EMI calculation params (applied_loan_interest, applied_loan_tenure) missing"
        loan_amount == 0 -> "Loan amount (applied_loan_amount) not specified"
        true -> "EMI cannot be calculated - need applied_loan_interest and applied_loan_tenure"
      end
      acc ++ [["Average Banking Credits (ABC)",
              "Missing Loan Details - " <> (sp.name || "Unknown"),
              ["badge-warning", "Deviation"],
              missing_details,
              "Banking Analysis Section"]]

    # No banking data available
    length(banking_info || []) == 0 ->
      acc ++ [["Average Banking Credits (ABC)",
              "Missing Banking Data - " <> (sp.name || "Unknown"),
              ["badge-warning", "Deviation"],
              "Bank account details not available",
              "Banking Analysis Section"]]

    # Loan <= 3L, no minimum requirements
    loan_amount <= 300_000 ->
      acc ++ [["Average Banking Credits (ABC)",
              "No Minimum Requirements - " <> (sp.name || "Unknown"),
              ["badge-success", "Pass"],
              "Loan amount ≤ ₹3L, no minimum ABC requirements",
              "Banking Analysis Section"]]

    # ABC below threshold
    total_abc < min_abc ->
      acc ++ [["Average Banking Credits (ABC)",
              "Low Average Credits - " <> (sp.name || "Unknown"),
              ["badge-warning", "Deviation"],
              "ABC (#{Float.round(total_abc * 1.0, 2)}) below required #{Float.round(min_abc * 1.0, 2)} (2x EMI)",
              "Banking Analysis Section"]]

    # ABC requirement met
    true ->
      acc ++ [["Average Banking Credits (ABC)",
              "Banking Credits Sufficient - " <> (sp.name || "Unknown"),
              ["badge-success", "Pass"],
              "ABC (#{Float.round(total_abc * 1.0, 2)}) meets minimum requirement",
              "Banking Analysis Section"]]
  end
end)

# Enhanced ABB and ABC Checks - Separate Detailed Assessments
sp_banking = Enum.reduce(sp_applicant_list || [], sp_banking, fn sp, acc ->
  # Get financial and banking info
  financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
  banking_info = Map.get(financial_info || %{}, :sole_proprietorship_bank_accounts, [])

  # Get loan amount and EMI from application-level loan_requirement (not from individual SP)
  # loan_requirement is already defined globally at line ~189
  loan_amount = return_amount.(Map.get(loan_requirement || %{}, :applied_loan_amount, %{amount: 0}))
  applied_loan_interest = Map.get(loan_requirement || %{}, :applied_loan_interest, 0)
  applied_loan_tenure = Map.get(loan_requirement || %{}, :applied_loan_tenure, 0)

  # Calculate EMI using formula: [P x R x (1+R)^N] / [(1+R)^N-1]
  monthly_emi = if loan_amount > 0 and applied_loan_interest > 0 and applied_loan_tenure > 0 do
    monthly_rate = applied_loan_interest / 12 / 100
    numerator = loan_amount * monthly_rate * :math.pow(1 + monthly_rate, applied_loan_tenure)
    denominator = :math.pow(1 + monthly_rate, applied_loan_tenure) - 1
    numerator / denominator
  else
    0.0
  end

  # Calculate required threshold for ABB based on UBL Policy
  min_abb = if loan_amount > 300_000, do: monthly_emi * 0.5, else: 0.0

  # Calculate ABB across all bank accounts
  total_abb = Enum.reduce(banking_info || [], 0, fn bank_account, abb_acc ->
    analysis_list = Map.get(bank_account || %{}, :sole_proprietorship_banking_analysis, [])

    # Get ABB from banking analysis - using correct field names
    account_abb = Enum.reduce(analysis_list || [], 0, fn analysis, sum ->
      sum + return_amount.(Map.get(analysis || %{}, :average_bank_balance, %{amount: 0}))
    end)

    abb_acc + account_abb
  end)

  # Format amounts for display
  formatted_abb = trunc(total_abb) |> Integer.to_string() |> String.replace(~r/(\d)(?=(\d{3})+(?!\d))/, "\\1,")
  formatted_min_abb = trunc(min_abb) |> Integer.to_string() |> String.replace(~r/(\d)(?=(\d{3})+(?!\d))/, "\\1,")

  # ABB Assessment
  abb_status = cond do
    # No loan amount or EMI specified
    loan_amount == 0 or monthly_emi == 0 ->
      ["badge-warning", "Deviation"]
    # No banking data available
    length(banking_info || []) == 0 ->
      ["badge-warning", "Deviation"]
    # Loan <= 3L, no minimum requirements
    loan_amount <= 300_000 ->
      ["badge-success", "Pass"]
    # ABB meets requirement
    total_abb >= min_abb ->
      ["badge-success", "Pass"]
    # ABB below threshold
    true ->
      ["badge-warning", "Deviation"]
  end

  abb_action = cond do
    loan_amount == 0 or monthly_emi == 0 ->
      if loan_amount == 0 and monthly_emi == 0 do
        "Both loan amount and EMI calculation params (applied_loan_interest, applied_loan_tenure) missing"
      else
        if loan_amount == 0 do
          "Loan amount (applied_loan_amount) not specified"
        else
          "EMI cannot be calculated - need applied_loan_interest and applied_loan_tenure"
        end
      end
    length(banking_info || []) == 0 ->
      "Bank account details not available"
    loan_amount <= 300_000 ->
      "Loan amount ≤ ₹3L, no minimum ABB requirements"
    total_abb >= min_abb ->
      "None"
    true ->
      "ABB (₹#{formatted_abb}) below required ₹#{formatted_min_abb} (0.5x EMI)"
  end

  # Add ABB check to banking summary
  acc = acc ++ [["Average Banking Balance (ABB)",
    "₹#{formatted_abb}",
    abb_status,
    abb_action,
    "Banking Analysis Section"]]

  acc
end)

"SP BANKING DONE"

# Business Premises Check
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
  business_info_list = Map.get(sp || %{}, :sole_proprietorship_business_info, []) || []
  business_info = List.first(business_info_list) || %{}
  business_info_udf = Map.get(business_info || %{}, :udfd, %{}) || Map.get(business_info || %{}, "udfd", %{}) || %{}

  # Get "Type of Structure" from UDF
  type_of_structure = Map.get(business_info_udf, "Type of Structure", "") || ""
  nature_of_business = Map.get(business_info || %{}, :nature_of_business, "") || Map.get(business_info || %{}, "nature_of_business", "") || ""
  sp_name = Map.get(sp || %{}, :name, "Unknown")

  cond do
    # Missing basic information
    type_of_structure in [nil, ""] or nature_of_business in [nil, ""] ->
      missing_fields = []
      missing_fields = if type_of_structure in [nil, ""], do: missing_fields ++ ["Type of Structure"], else: missing_fields
      missing_fields = if nature_of_business in [nil, ""], do: missing_fields ++ ["nature_of_business"], else: missing_fields
      missing_text = Enum.join(missing_fields, ", ")

      acc ++ [["Business Premises",
              "Missing Business Premises Info - " <> sp_name,
              ["badge-warning", "Deviation"],
              "Missing required fields: #{missing_text}",
              "Business Premise Section"]]

    # Check for tin shed/temporary structures
    type_of_structure in ["Shop - tin shed walls & ceilings", "Shop - Wodden structure", "Shop - Kachha structure", "Temporary set up", "Road side vendor"] ->
      if loan_amount != nil and loan_amount > 1_000_000 do
        acc ++ [["Business Premises",
                "Loan Amount Exceeds Structure Limit - " <> sp_name,
                ["badge-warning", "Deviation"],
                "Loan amount restricted to Rs. 10 lacs for tin shed/temporary structures",
                "Business Premise Section"]]
      else
        acc ++ [["Business Premises",
                "Structure Within Loan Limits - " <> sp_name,
                ["badge-success", "Pass"],
                "Business premises structure verified",
                "Business Premise Section"]]
      end

    # All checks passed
    true ->
      acc ++ [["Business Premises",
              "Business Structure Verified - " <> sp_name,
              ["badge-success", "Pass"],
              "Business premises structure verified",
              "Business Premise Section"]]
  end
end)

"SP BUSINESS DONE - 1"

# Business Vintage Check
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
  # Get business info
  business_info_list = Map.get(sp || %{}, :sole_proprietorship_business_info, []) || []
  business_info = List.first(business_info_list) || %{}
  sp_name = Map.get(sp || %{}, :name, "Unknown")

  # Get years in business
  years_in_business = Map.get(business_info || %{}, :years_in_business, 0) || 0

  cond do
    # Business has sufficient vintage (2+ years)
    years_in_business >= 2 ->
      acc ++ [["Business Vintage",
              "Business Vintage Verified - " <> sp_name,
              ["badge-success", "Pass"],
              "Business operating for #{years_in_business} years",
              "Business Vintage Section"]]

    # Business vintage less than 2 years
    years_in_business > 0 and years_in_business < 2 ->
      acc ++ [["Business Vintage",
              "Insufficient Business Vintage - " <> sp_name,
              ["badge-warning", "Deviation"],
              "Business vintage is #{years_in_business} years. Minimum 2 years required.",
              "Business Vintage Section"]]

    # No business vintage information
    true ->
      acc ++ [["Business Vintage",
              "Missing Business Vintage - " <> sp_name,
              ["badge-warning", "Deviation"],
              "Years in business not specified",
              "Business Vintage Section"]]
  end
end)

"SP BUSINESS DONE - 2"

# Add after the Cash Salary check, before FOIR calculations:

# Agricultural Income Stream Check
# sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
#  # Get business info and KYC details
#  business_info = List.first(sp.sole_proprietorship_business_info || [])
#  kyc_info = sp.sole_proprietorship_kyc_info || []

  # Check business activity and sector
#  business_activity = Map.get(business_info || %{}, :business_activity, "")
#  business_sector = Map.get(business_info || %{}, :business_sector, "")

  # Check for agricultural land proof
#  has_agri_land = Enum.any?(kyc_info, fn ki ->
#    doc_type = Map.get(ki || %{}, :document_type, "")
#    doc_type in ["Land Record", "Khasra", "7/12 Extract"] &&
#    Map.get(ki || %{}, :verification_status, "") == "Yes"
#  end)

  # Check if business is in agri/food supply chain

  #is_agri_business = String.contains?(String.downcase(business_activity || ""), "agri") ||
  #                  String.contains?(String.downcase(business_activity || ""), "food") ||
  #                  String.contains?(String.downcase(business_sector || ""), "agri") ||
  #                  String.contains?(String.downcase(business_sector || ""), "food")

 # cond do
    # Business is in agri/food supply chain
  #  is_agri_business ->
   #   acc ++ [["Agri Income Stream",
   #           "Valid Agri Business - " <> sp.name,
   #           ["badge-success", "Pass"],
   #           "Business in agricultural/food supply chain",
   #           ""]]

    # Has agricultural land proof
    #has_agri_land ->
    #  acc ++ [["Agri Income Stream",
    #          "Agri Land Verified - " <> sp.name,
    #          ["badge-success", "Pass"],
    #          "Agricultural land ownership verified",
    #          ""]]

    # No agri connection
    # true ->
    #  acc ++ [["Agri Income Stream",
    #          "Missing Agri Connection - " <> sp.name,
    #          ["badge-warning", "Deviation"],
    #          "Need alternate income stream from agriculture or agricultural land proof",
    #          ""]]
  #end
#end)

"SP BUSINESS DONE - 3"

# Cash Salary Check
# sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
#   # Get salary income from financial info, handling nil cases
#   financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
#  salary_list = Map.get(financial_info || %{}, :sole_proprietorship_salary, [])
#  salary_details = if is_list(salary_list), do: List.first(salary_list), else: %{}

  # Safely get net salary with nil handling
#  net_salary = case Map.get(salary_details || %{}, :net_salary) do
#    nil -> %{amount: 0}
#    val when is_map(val) -> val
#    _ -> %{amount: 0}
#  end
#  salary_income = return_amount.(net_salary)

  # Safely get banking info with nil handling
#  banking_info = case Map.get(financial_info || %{}, :sole_proprietorship_bank_accounts) do
#    nil -> []
#    val when is_list(val) -> val
#    _ -> []
#  end

  # Check for salary credits in bank with nil handling
#  has_salary_credits = Enum.any?(banking_info, fn ba ->
#    analysis_list = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, [])
#    analysis_list = if is_list(analysis_list), do: analysis_list, else: []

#    Enum.any?(analysis_list, fn analysis ->
#      Map.get(analysis || %{}, :salary_credits_available, false)
#    end)
#  end)

#  cond do
    # No salary income - no check required
#    salary_income == 0 ->
#      acc ++ [["Cash Salary",
#              "No Salary Income - " <> (sp.name || "Unknown"),
#              ["badge-success", "Pass"],
#              "No cash salary check required",
#              ""]]

    # Has salary income and bank credits
#    salary_income > 0 and has_salary_credits ->
#      acc ++ [["Cash Salary",
#              "Salary Credits Verified - " <> (sp.name || "Unknown"),
#              ["badge-success", "Pass"],
#              "Salary credits verified in bank statements",
#              ""]]

    # Cash salary within limit
#    salary_income > 0 and salary_income <= 15_000 ->
#      acc ++ [["Cash Salary",
#              "Cash Salary Within Limit - " <> (sp.name || "Unknown"),
#              ["badge-success", "Pass"],
#              "Cash salary within acceptable limit of 15k",
#              ""]]

    # Cash salary exceeds limit
#    true ->
#      acc ++ [["Cash Salary",
#              "High Cash Salary - " <> (sp.name || "Unknown"),
#              ["badge-warning", "Deviation"],
#              "Need to restrict cash salary to 15k",
#              ""]]
#  end
#end)

"SP BUSINESS DONE - 4"

"SP BUSINESS DONE - 5"

"WORKS -YY"

# Create per-business breakdown table
business_table_rows = Enum.map(foir_totals.business_breakdowns || [], fn business ->
  [
    business.label,
    round_value.(business.net_income_before, 2),
    (if is_number(business.factoring), do: round_value.(business.factoring, 2), else: "—"),
    round_value.(business.net_income_after, 2),
    round_value.(business.industry_margin, 2),
    round_value.(business.income_for_foir, 2)
  ]
end)

# Create salary breakdown table
salary_table_rows = Enum.map(foir_totals.salary_breakdowns || [], fn salary ->
  [
    salary.label,
    round_value.(salary.net_salary, 2),
    round_value.(salary.factoring, 2),
    "—",  # No "after factoring" for salary (it's already factored)
    "—",  # No industry margin for salary
    round_value.(salary.income_for_foir, 2)
  ]
end)

# Combine business and salary rows
all_table_rows = business_table_rows ++ salary_table_rows

business_table = if length(all_table_rows) > 0 do
  [
    ["Source", "Net Monthly Income (Before Factoring)", "Factoring", "Net Monthly Income (After Factoring)", "Industry Margin (%)", "Income Considered for FOIR"] |
    all_table_rows
  ]
else
  [
    ["Source", "Net Monthly Income (Before Factoring)", "Factoring", "Net Monthly Income (After Factoring)", "Industry Margin (%)", "Income Considered for FOIR"],
    ["No income sources found", "—", "—", "—", "—", "—"]
  ]
end

# Duplicate FOIR CALCULATION - PER INCOME SOURCE output removed (already rendered above)
# info = summary(info, "FOIR CALCULATION - PER INCOME SOURCE", :table, business_table)

# Create final summary table with totals
# Removed FOIR SUMMARY - TOTALS table as requested
# final_summary_table = [
#   ["Item", "Value"],
#   ["Total Income Considered for FOIR", round_value.(foir_totals.total_income_for_foir, 2)],
#   ["Total EMI Obligations", round_value.(total_emi_obligations, 2)],
#   ["FOIR", Float.to_string(round_value.(foir_percentage, 2)) <> "%"]
# ]

# info = summary(info, "FOIR SUMMARY - TOTALS", :table, final_summary_table)

# Determine primary income assessment type based on selected FOIR assessment
income_assessment_label = case selected_assessment do
  :business_credits -> "Business Credits"
  :kachha_bills -> "Average of L3M Kachha Bills"
  :pd_income -> "PD Based Assessment"
  :none ->
    # Fallback to most common source type if no FOIR selection
    if length(foir_totals.source_types) > 0 do
      source_type_counts = Enum.reduce(foir_totals.source_types, %{}, fn source_type, acc ->
        Map.update(acc, source_type, 1, &(&1 + 1))
      end)
      primary_source_type = source_type_counts
        |> Enum.max_by(fn {_, count} -> count end, fn -> {:pd_income, 0} end)
        |> elem(0)
      case primary_source_type do
        :pd_income -> "PD Based Assessment"
        :other_income -> "Average of L3M Kachha Bills"
        :banking_credit -> "Business Credits"
        _ -> "PD Based Assessment"
      end
    else
      "PD Based Assessment"
    end
  _ -> "PD Based Assessment"
end

# Removed: duplicate FOIR summary (old format) to avoid FOIR tables appearing twice.

# Unsecured Leverage and Cash Flow calculations are now handled in the paise-based FOIR section above
# These duplicate sections have been removed as the logic is now integrated with the FOIR calculation

"WORKS -XX"
# Checks if any of the banking check fails and adds it to checks sections
info = if Enum.any?(sp_banking || [], fn [_,_,x,_,_] -> x == ["badge-warning", "Deviation"] end) or length(sp_banking || []) == 0,
  do: reference_check.(info, "BANKING - OVERALL", :failed, sp_banking),
  else: reference_check.(info, "BANKING - OVERALL", :passed, sp_banking)

"WORKS -ZZ"

# Checks if any of the loan requirement assessment fails and adds it to checks sections
info = if Enum.any?(sp_loan_requirement || [], fn [_,_,x,_,_] -> x in [["badge-warning", "Deviation"], ["badge-error", "Failed"]] end) or length(sp_loan_requirement || []) == 0,
  do: reference_check.(info, "LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :failed, sp_loan_requirement),
  else: reference_check.(info, "LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :passed, sp_loan_requirement)

# Checks if the banking checks are not nil and adds it to summary section
# Add action button row for managing bank accounts
sp_banking_with_action =
  if sp_banking != nil and length(sp_banking) > 0 do
    sp_banking ++ [["Manage Bank Accounts", "Add/Edit Bank Account Information", ["badge-info", "Action"], ["form", "Upload", sole_prop_bank_info_encoded], "Banking Section"]]
  else
    [["Manage Bank Accounts", "Add/Edit Bank Account Information", ["badge-info", "Action"], ["form", "Upload", sole_prop_bank_info_encoded], "Banking Section"]]
  end

info = summary(info, ["BANKING-OVERALL", "", [application_attachment_export, "Download", [banking_income_files]]], :table, [summary_title | sp_banking_with_action])

# Checks if the business checks are not nil and adds it to summary section
info = if sp_business != nil, do: summary(info, ["BUSINESS AND REFERENCES", "", [application_attachment_export, "Download", [business_files]]], :table, [summary_title | sp_business]), else: info

# Convert LOAN REQUIREMENT ASSESSMENT to table for grouping into Loan Details section
loan_requirement_table =
  if sp_loan_requirement != nil do
    table("LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :table, [summary_title | sp_loan_requirement])
  else
    nil
  end

# ================================================================
# Document Collection Status (Grouped Section)
# ================================================================

# sp_loan_checks can remain empty if action functions don't exist in this config
sp_loan_checks = []

kyc_kyb_summary_data = []

kyc_kyb_summary_data =
  if sp_applicant not in [nil, %{}] do
    kyc_docs = Map.get(sp_applicant || %{}, :sole_proprietorship_kyc_info, []) || []
    kyc_docs_count = length(kyc_docs)
    kyc_verified_count = Enum.count(kyc_docs, fn ki -> Map.get(ki || %{}, :verification_status, "") == "Yes" end)

    kyc_kyb_summary_data =
      if kyc_docs_count > 0 do
        kyc_kyb_summary_data ++ [["KYC Documents", "KYC documents collected (#{kyc_docs_count})", ["badge-success", "Pass"], "None"]]
      else
        kyc_kyb_summary_data ++ [["KYC Documents", "No KYC documents collected", ["badge-warning", "Deviation"], "Please upload KYC documents"]]
      end

    kyc_kyb_summary_data =
      if kyc_verified_count == kyc_docs_count and kyc_docs_count > 0 do
        kyc_kyb_summary_data ++ [["KYC Verification", "All KYC documents verified (#{kyc_verified_count}/#{kyc_docs_count})", ["badge-success", "Pass"], "None"]]
      else
        kyc_kyb_summary_data ++ [["KYC Verification", "KYC documents verification pending (#{kyc_verified_count}/#{kyc_docs_count})", ["badge-warning", "Deviation"], "Please verify KYC documents"]]
      end

    kyb_docs = ["Udyam MSME Certificate", "GST Certificate", "Alternate Business Proof"]

    kyb_uploaded =
      Enum.count(kyb_docs, fn doc_type ->
        Enum.any?(kyc_docs, fn ki -> Map.get(ki || %{}, :document_type, "") == doc_type end)
      end)

    kyc_kyb_summary_data =
      if kyb_uploaded > 0 do
        kyc_kyb_summary_data ++ [["KYB Documents", "KYB documents collected (#{kyb_uploaded}/#{length(kyb_docs)})", ["badge-success", "Pass"], "None"]]
      else
        kyc_kyb_summary_data ++ [["KYB Documents", "No KYB documents collected", ["badge-warning", "Deviation"], "Please upload KYB documents"]]
      end

    kyc_kyb_summary_data
  else
    [["KYC/KYB Status", "No applicant data available", ["badge-warning", "Deviation"], "Please add applicant first"]]
  end

application_info_summary_title = ["BRE/Action", "Result", "Actions/Next Steps"]
application_info_table = table("APPLICATION INFORMATION", :table, [application_info_summary_title | sp_loan_checks])
kyc_kyb_summary_table = table("KYC KYB Document Status", :table, [summary_title | kyc_kyb_summary_data])

document_collection_tables = [application_info_table, kyc_kyb_summary_table] |> Enum.filter(&(!is_nil(&1)))
info = section(info, "Document Collection Status", :section, document_collection_tables)

# ================================================================
# Credit Analysis (Grouped Section)
# ================================================================

credit_bureau_tables_final =
  if length(credit_bureau_tables || []) > 0 do
    credit_bureau_tables
  else
    [table("Credit Analysis", :table, [summary_title | [["No credit information available", "—", ["badge-info", "N/A"], "Please add credit information", "Credit Bureau Section"]]])]
  end

info = section(info, "Credit Analysis", :section, credit_bureau_tables_final)

# ================================================================
# Financial Analysis (Grouped Section)
# ================================================================

financial_analysis_tables_final =
  if length(financial_analysis_tables || []) > 0 do
    financial_analysis_tables
  else
    [table("Financial Analysis", :table, [summary_title | [["No financial analysis data available", "—", ["badge-info", "N/A"], "Please add financial information", "Financial Analysis Section"]]])]
  end

info = section(info, "Financial Analysis", :section, financial_analysis_tables_final)

  # --- LTV ASSESSMENT ---
sp_ltv_assessment = []



# Get property info (assuming first property in list)
property_info = List.first(Map.get(info.application || %{}, :property_info, []) || []) || %{}

# Get Property Valuation
property_valuation_money = Map.get(property_info, :final_collateral_value)

# Property value for LTV = final_collateral_value + cost_of_land + cost_of_construction + cost_of_interiors_and_improvements
# (safely handle Money/map-with-amount, raw numbers, and missing keys)
extract_number = fn val ->
  cond do
    is_nil(val) -> 0.0
    is_number(val) -> val * 1.0
    is_map(val) and Map.has_key?(val, :amount) -> return_amount.(val) * 1.0
    true -> 0.0
  end
end

base_property_value = extract_number.(property_valuation_money)
cost_of_land = extract_number.(Map.get(property_info, :cost_of_land))
cost_of_construction = extract_number.(Map.get(property_info, :cost_of_construction))
cost_of_interiors_and_improvements = extract_number.(Map.get(property_info, :cost_of_interiors_and_improvements))

property_valuation =
  base_property_value + cost_of_land + cost_of_construction + cost_of_interiors_and_improvements

# Get Property Type and Additional Details
property_type = Map.get(property_info, :property_type) || "Unknown"
construction_progress = Map.get(property_info, :construction_progress, 100.0)
occupancy_type = Map.get(property_info, :occupancy_type, "")
is_land_value = Map.get(property_info, :is_land_value, false)

# Calculate LTV Percentage
ltv_percentage = if property_valuation > 0, do: (loan_amount / property_valuation) * 100, else: 0.0

# Get additional property details for LTV calculation
property_age = Map.get(property_info, :property_age, 0)
residual_age = Map.get(property_info, :residual_age, 0)
is_mixed_use = Map.get(property_info, :is_mixed_use, false)
land_value_percentage = Map.get(property_info, :land_value_percentage, 0.0)

# Determine LTV Status based on Property Type and Exceptions
{ltv_status, result_message, next_steps} = cond do
  # Case 1: Cannot calculate LTV
  property_valuation <= 0 ->
    {["badge-error", "Fail"],
     "Cannot calculate LTV: Property Valuation missing or zero.",
     "Verify property valuation data."}

  # Case 2: Property Type Unknown/Other
  property_type == "Unknown" ->
    {["badge-error", "Fail"],
     "Cannot determine LTV limit: Property Type missing.",
     "Verify property type data."}

  # Case 3: Land Value Cap Check (40% cap for properties with residual age < 10 years OR age > 30 years)
  (residual_age < 10 or property_age > 30) and land_value_percentage > 40.0 ->
    {["badge-error", "Fail"],
     "Land value (#{Float.round(land_value_percentage, 2)}%) exceeds 40% cap for property with residual age < 10 years or age > 30 years.",
     "Land value must be capped at maximum 40% of overall valuation for properties with residual age < 10 years OR age > 30 years."}

  # Case 4: Under Construction Property (5% lower LTV)
  construction_progress < 100.0 ->
    base_ltv = case property_type do
      "Residential" -> 60.0
      "Commercial" -> 55.0
      "Industrial" -> 50.0
      "Vacant Property" -> 45.0
      "Agricultural" -> 40.0
      _ -> 55.0  # Default fallback
    end
    adjusted_ltv = base_ltv - 5.0
    if ltv_percentage <= adjusted_ltv do
      {["badge-success", "Pass"],
       "LTV (#{Float.round(ltv_percentage, 2)}%) within adjusted limit for Under Construction #{property_type} (#{adjusted_ltv}% - 5% reduction applied).",
       "None"}
    else
      {["badge-error", "Fail"],
       "LTV (#{Float.round(ltv_percentage, 2)}%) exceeds adjusted limit for Under Construction #{property_type} (#{adjusted_ltv}%).",
       "Deviation allowed only with higher approval and mitigants."}
    end

  # Case 5: Partially Rented Property (5% lower LTV)
  occupancy_type == "Partially Rented" ->
    base_ltv = case property_type do
      "Residential" -> 60.0
      "Commercial" -> 55.0
      "Industrial" -> 50.0
      "Vacant Property" -> 45.0
      "Agricultural" -> 40.0
      _ -> 55.0  # Default fallback
    end
    adjusted_ltv = base_ltv - 5.0
    if ltv_percentage <= adjusted_ltv do
      {["badge-success", "Pass"],
       "LTV (#{Float.round(ltv_percentage, 2)}%) within adjusted limit for Partially Rented #{property_type} (#{adjusted_ltv}% - 5% reduction applied).",
       "None"}
    else
      {["badge-error", "Fail"],
       "LTV (#{Float.round(ltv_percentage, 2)}%) exceeds adjusted limit for Partially Rented #{property_type} (#{adjusted_ltv}%).",
       "Deviation allowed only with higher approval and mitigants."}
    end

  # Case 6: Mixed Use Property (Lower LTV)
  is_mixed_use == true ->
    base_ltv = case property_type do
      "Residential" -> 50.0
      "Commercial" -> 45.0
      "Industrial" -> 40.0
      "Vacant Property" -> 35.0
      "Agricultural" -> 30.0
      _ -> 45.0  # Default fallback
    end
    if ltv_percentage <= base_ltv do
      {["badge-success", "Pass"],
       "LTV (#{Float.round(ltv_percentage, 2)}%) within limit for Mixed Use #{property_type} (#{base_ltv}%).",
       "None"}
    else
      {["badge-error", "Fail"],
       "LTV (#{Float.round(ltv_percentage, 2)}%) exceeds limit for Mixed Use #{property_type} (#{base_ltv}%).",
       "Deviation allowed only with higher approval and mitigants."}
    end

  # Case 7: Standard Property Types (Policy Grid LTV 40-60%)
  true ->
    max_ltv = case property_type do
      "Residential" -> 60.0
      "Commercial" -> 55.0
      "Industrial" -> 50.0
      "Vacant Property" -> 45.0
      "Agricultural" -> 40.0
      _ -> 55.0  # Default fallback
    end
    if ltv_percentage <= max_ltv do
      {["badge-success", "Pass"],
       "LTV (#{Float.round(ltv_percentage, 2)}%) within policy grid limit for #{property_type} (#{max_ltv}%).",
       "None"}
    else
      {["badge-error", "Fail"],
       "LTV (#{Float.round(ltv_percentage, 2)}%) exceeds policy grid limit for #{property_type} (#{max_ltv}%).",
       "Deviation allowed only with higher approval and mitigants."}
    end
end

sp_ltv_assessment = sp_ltv_assessment ++ [[
  "Loan to Value (LTV) Validation", # BRE/Action
  result_message,                   # Result
  ltv_status,                       # Status
  next_steps,                       # Actions/Next Steps
  "LTV Norms Section"               # Policy Reference
]]

# Add LTV Assessment summary table
ltv_assessment_table =
  if sp_ltv_assessment != nil do
    table("LTV Assessment", :table, [summary_title | sp_ltv_assessment])
  else
    nil
  end

# Add LTV Assessment overall check
overall_ltv_failed? = Enum.any?(sp_ltv_assessment, fn [_, _, status, _, _] -> status != ["badge-success", "Pass"] end)
info = if overall_ltv_failed?,
  do: reference_check.(info, "LTV ASSESSMENT - OVERALL", :failed, sp_ltv_assessment),
  else: reference_check.(info, "LTV ASSESSMENT - OVERALL", :passed, sp_ltv_assessment)

# --- END LTV ASSESSMENT ---

# --- COLLATERAL NORMS VALIDATION ---
# Based on image: "Acceptable properties" with "demarcation" and "Only acceptable property allowed as security"

# Initialize property validation list
sp_property_validation = []

# Collateral Norms Validation (UDF check)
# Check if UDFs in property_info are holding some value: West, South, East, North
property_udfd = Map.get(property_info || %{}, :udfd, %{}) || %{}
get_udf_val = fn key ->
  Map.get(property_udfd, key) || Map.get(property_udfd, to_string(key)) || Map.get(property_info || %{}, key) || Map.get(property_info || %{}, to_string(key))
end

has_value? = fn v ->
  cond do
    is_nil(v) -> false
    is_binary(v) -> String.trim(v) != ""
    is_number(v) -> v != 0
    is_boolean(v) -> v == true
    is_list(v) -> length(v) > 0
    is_map(v) -> map_size(v) > 0
    true -> true
  end
end

west_val = get_udf_val.("West")
south_val = get_udf_val.("South")
east_val = get_udf_val.("East")
north_val = get_udf_val.("North")

all_present? =
  has_value?.(west_val) and has_value?.(south_val) and has_value?.(east_val) and has_value?.(north_val)

{collateral_result_message, collateral_status, collateral_next_steps} =
  if all_present? do
    {"Collateral Norms Validation - Directions captured",
     ["badge-success", "Pass"],
     "None"}
  else
    missing =
      []
      |> then(fn acc -> if(has_value?.(west_val), do: acc, else: ["West" | acc]) end)
      |> then(fn acc -> if(has_value?.(south_val), do: acc, else: ["South" | acc]) end)
      |> then(fn acc -> if(has_value?.(east_val), do: acc, else: ["East" | acc]) end)
      |> then(fn acc -> if(has_value?.(north_val), do: acc, else: ["North" | acc]) end)
      |> Enum.reverse()

    {"Collateral Norms Validation - Missing: #{Enum.join(missing, ", ")}",
     ["badge-warning", "Deviation"],
     "Fill UDFs in Property Info: West, South, East, North"}
  end

# Add Collateral Norms Validation to the summary
sp_property_validation = sp_property_validation ++ [[
  "Collateral Norms Validation",  # BRE/Action
  collateral_result_message,      # Result
  collateral_status,              # Status
  collateral_next_steps,          # Actions/Next Steps
  "Collateral Norms Section"      # Policy Reference
]]

collateral_applicant_list =
  Enum.filter(sole_proprietorships || [], fn sp -> sp.applicant_type == "Applicant" end)

# Enhanced property value extraction function as per collateral norms policy
extract_property_value_enhanced = fn property_info, applicant_name ->
  # Try all possible field names for property value based on policy requirements
  possible_fields = [
    :property_value, :final_collateral_value, :collateral_value, :property_valuation,
    :market_value, :assessed_value, :value, :price, :cost, :total_value,
    :estimated_value, :appraised_value, :current_value, :loan_amount,
    :security_value, :mortgage_value, :lien_value
  ]

  # Try to get value from any of these fields
  raw_value = Enum.reduce_while(possible_fields, 0, fn field, _acc ->
    value = Map.get(property_info, field, 0)
    if value != 0 and value != nil, do: {:halt, value}, else: {:cont, 0}
  end)

  # If no direct value found, try nested structures
  if raw_value == 0 do
    nested_structures = [:valuation, :details, :info, :property_details, :collateral_details, :security_details]

    raw_value = Enum.reduce_while(nested_structures, 0, fn structure_key, _acc ->
      nested_data = Map.get(property_info, structure_key, %{})
      if is_map(nested_data) and map_size(nested_data) > 0 do
        nested_value = Map.get(nested_data, :amount, 0) ||
                      Map.get(nested_data, :value, 0) ||
                      Map.get(nested_data, :price, 0) ||
                      Map.get(nested_data, :valuation, 0) ||
                      0
        if nested_value != 0 and nested_value != nil, do: {:halt, nested_value}, else: {:cont, 0}
      else
        {:cont, 0}
      end
    end)
  end

    # Handle money struct if the value is a map with amount
  final_value = case raw_value do
    %{amount: amount} when is_number(amount) ->
      # Check if amount is in paise (typically very large numbers)
      if amount > 1_000_000, do: amount / 100, else: amount
    %{amount: amount} when is_nil(amount) -> 0
    %{value: value} when is_number(value) ->
      if value > 1_000_000, do: value / 100, else: value
    %{price: price} when is_number(price) ->
      if price > 1_000_000, do: price / 100, else: price
    amount when is_number(amount) ->
      # Check if the raw amount is in paise (very large numbers)
      if amount > 1_000_000, do: amount / 100, else: amount
    _ -> 0
  end

  # Debug logging for troubleshooting
  if final_value == 0 do
    "No property value found for #{applicant_name}. Available keys: #{inspect(Map.keys(property_info))}"
  else
    "Property value found for #{applicant_name}: #{final_value}"
  end

  final_value
end

# Enhanced fixtures value extraction function
extract_fixtures_value_enhanced = fn property_info ->
  possible_fixture_fields = [
    :furniture_fixtures_cost, :fixtures_value, :furniture_value, :fixtures_cost,
    :interior_cost, :renovation_cost, :improvement_cost, :decoration_cost,
    :appliance_cost, :furnishing_cost
  ]

  fixtures_value = Enum.reduce_while(possible_fixture_fields, 0, fn field, _acc ->
    value = Map.get(property_info, field, 0)
    if value != 0 and value != nil, do: {:halt, value}, else: {:cont, 0}
  end)

  # Handle money struct for fixtures value
  case fixtures_value do
      %{amount: amount} when is_number(amount) -> amount
      %{amount: amount} when is_nil(amount) -> 0
      amount when is_number(amount) -> amount
      _ -> 0
  end
end

# Legal Verification Check
{legal_ver_result_message, legal_ver_status, legal_ver_next_steps} =
  cond do
    property_info != nil and property_info != %{} and Map.get(property_info, :legal_status) == "Clear" ->
      {"Legal Verification Completed", ["badge-success", "Pass"], "None"}

    property_info != nil and property_info != %{} and
        (Map.get(property_info, :legal_ownership_title_document) == "" or
           Map.get(property_info, :legal_ownership_title_document) == nil) ->
      {"Legal Ownership Title Document Missing", ["badge-error", "Fail"],
       "Legal ownership title document is mandatory for all legal verification cases"}

    property_info != nil and property_info != %{} and Map.get(property_info, :legal_status) == "Refer To Credit" ->
      {"Legal Verification Unclear", ["badge-warning", "Deviation"],
       "Legal title is unclear. Please provide more information."}

    property_info != nil and property_info != %{} and Map.get(property_info, :legal_status) == "Negative" ->
      {"Legal Verification Not Clear", ["badge-error", "Fail"], "Clear legal title is mandatory"}

    true ->
      {"Property Info Missing", ["badge-error", "Fail"], "Property details are required for legal verification"}
  end

# Add Legal Verification Check to the summary
sp_property_validation = sp_property_validation ++ [[
  "Legal Verification Check", # BRE/Action
  legal_ver_result_message,   # Result
  legal_ver_status,           # Status
  legal_ver_next_steps,       # Actions/Next Steps
  "Legal Verification Section" # Policy Reference
]]

# Technical Verification Check
{technical_ver_result_message, technical_ver_status, technical_ver_next_steps} =
  cond do
    property_info != nil and property_info != %{} and Map.get(property_info, :technical_status) == "Clear" ->
      {"Technical Verification Completed", ["badge-success", "Pass"], "None"}

    property_info != nil and property_info != %{} and Map.get(property_info, :technical_status) == "Refer To Credit" ->
      {"Technical Verification Unclear", ["badge-warning", "Deviation"],
       "Technical title is unclear. Please provide more information."}

    property_info != nil and property_info != %{} and Map.get(property_info, :valuation_report_captured) == "true" ->
      {"Valuation Report Captured", ["badge-success", "Pass"], "Valuation report has been successfully captured"}

    property_info != nil and property_info != %{} and Map.get(property_info, :valuation_report_captured) == "false" ->
      {"Valuation Report Captured Missing", ["badge-error", "Fail"],
       "Valuation report captured is mandatory for all Technical verification cases"}

    property_info != nil and property_info != %{} and Map.get(property_info, :technical_status) == "Negative" ->
      {"Technical Verification Not Clear", ["badge-error", "Fail"], "Clear Technical title is mandatory"}

    true ->
      {"Property Info Missing", ["badge-error", "Fail"], "Property details are required for technical verification"}
  end

# Add Technical Verification Check to the summary
sp_property_validation = sp_property_validation ++ [[
  "Technical Verification Check", # BRE/Action
  technical_ver_result_message,   # Result
  technical_ver_status,           # Status
  technical_ver_next_steps,       # Actions/Next Steps
  "Technical Verification Section" # Policy Reference
]]

# Property Ownership Norms: sum ownership_share in Borrower Property Share section
borrower_property_shares =
  Map.get(property_info || %{}, :borrower_property_shares) ||
    Map.get(property_info || %{}, "borrower_property_shares") ||
    []

ownership_share_sum =
  (borrower_property_shares || [])
  |> Enum.reduce(0.0, fn rec, acc ->
    v = Map.get(rec || %{}, :ownership_share) || Map.get(rec || %{}, "ownership_share") || 0
    acc + (if is_number(v), do: v * 1.0, else: 0.0)
  end)

{prop_own_result_message, prop_own_status, prop_own_next_steps} =
  if ownership_share_sum < 100.0 do
    {"Ownership share total < 100% (#{Float.round(ownership_share_sum, 2)}%)",
     ["badge-warning", "Deviation"],
     "Ensure Borrower Property Share ownership_share totals to 100%"}
  else
    {"Ownership share total is 100% (#{Float.round(ownership_share_sum, 2)}%)",
     ["badge-success", "Pass"],
     "None"}
  end



# Add Property Ownership Check to the summary
sp_property_validation = sp_property_validation ++ [[
"Property Ownership Norms", # BRE/Action
prop_own_result_message,    # Result
prop_own_status,            # Status
prop_own_next_steps,        # Actions/Next Steps
"Property Ownership Section" # Policy Reference
]]

# Additional Collateral Norms Check
{collateral_norms_result_message, collateral_norms_status, collateral_norms_next_steps} =
cond do
# 1. Property info missing
is_nil(property_info) or property_info == %{} ->
  {"Property Info Missing", ["badge-error", "Fail"], "Property details are required for collateral norms validation"}

# 2. Property value validation (Min-Max range: >= Rs 3L and <= Rs 75L)
property_info != nil and property_info != %{} ->
  # Try to get the value and convert it properly
  # Property value as per LTV calculation:
  # final_collateral_value + cost_of_land + cost_of_construction + cost_of_interiors_and_improvements
  raw_value = Map.get(property_info, :final_collateral_value, 0)
  base_property_value = extract_number.(raw_value)
  cost_of_land = extract_number.(Map.get(property_info, :cost_of_land))
  cost_of_construction = extract_number.(Map.get(property_info, :cost_of_construction))
  cost_of_interiors_and_improvements = extract_number.(Map.get(property_info, :cost_of_interiors_and_improvements))

  final_collateral_value =
    base_property_value + cost_of_land + cost_of_construction + cost_of_interiors_and_improvements

  # Debug output
  IO.puts("=== DEBUG: Property Value ===")
  IO.puts("Raw value: #{inspect(raw_value)}")
  IO.puts("Final value: #{final_collateral_value}")
  IO.puts("Type: #{inspect(final_collateral_value)}")
  IO.puts("Is > 7500000? #{final_collateral_value > 7500000}")
  IO.puts("=== END DEBUG ===")

  cond do
    # Check if property value is within range
    final_collateral_value < 300000 ->
      {"Property Value Below Minimum", ["badge-error", "Fail"], "Property value must be >= Rs 3 Lakhs as per collateral norms"}

    final_collateral_value > 7500000 ->
      {"Property Value Above Maximum", ["badge-error", "Fail"], "Property value must be <= Rs 75 Lakhs as per collateral norms"}

    # 3. Construction completion validation (80% completed)
    # Try different possible field names for construction progress
    construction_progress = Map.get(property_info, :construction_completion_percentage, 0) ||
                            Map.get(property_info, :construction_progress, 0) ||
                            Map.get(property_info, :completion_percentage, 0) ||
                            Map.get(property_info, :progress_percentage, 0)

    # Debug output
    IO.puts("=== DEBUG: Construction Progress ===")
    IO.puts("Construction progress value: #{construction_progress}")
    IO.puts("Is < 80.0? #{construction_progress < 80.0}")
    IO.puts("Property info keys: #{Map.keys(property_info)}")
    IO.puts("=== END DEBUG ===")

    construction_progress < 80.0 ->
      {"Construction Incomplete", ["badge-error", "Fail"], "Property must be 80% completed as per collateral norms"}

    # 4. SO (Site Officer) PD verification
    Map.get(property_info, :verification_status) == "Positive" ->
      {"SO PD Verification Completed", ["badge-success", "Pass"], "SO (Site Officer) PD verification completed successfully"}

    Map.get(property_info, :verification_status) == "Negative" ->
      {"SO PD Verification Failed", ["badge-error", "Fail"], "SO (Site Officer) PD verification failed as per collateral norms"}

    Map.get(property_info, :verification_status) in ["Pending", "Refer"] ->
      {"SO PD Verification Pending", ["badge-warning", "Deviation"], "SO (Site Officer) PD verification is pending or requires referral as per collateral norms"}

    Map.get(property_info, :verification_status) == "" or Map.get(property_info, :verification_status) == nil ->
      {"SO PD Verification Missing", ["badge-error", "Fail"], "SO (Site Officer) PD verification status is required as per collateral norms"}

    # 5. Rented property - tenant NOC and main source of income validation
    Map.get(property_info, :property_type) == "Rented" and Map.get(property_info, :tenant_noc_obtained) != true ->
      {"Tenant NOC Missing", ["badge-error", "Fail"], "Tenant NOC is mandatory for rented properties as per collateral norms"}

    Map.get(property_info, :property_type) == "Rented" and Map.get(property_info, :rental_income_main_source) == true ->
      {"Rental Income as Main Source", ["badge-error", "Fail"], "Rental income cannot be the main source of income for rented properties as per collateral norms"}

    # 6. Property exclusion list validation
    Map.get(property_info, :is_vacant_land) == true ->
      {"Vacant Land Not Allowed", ["badge-error", "Fail"], "Vacant land is excluded as per collateral norms policy"}

    Map.get(property_info, :is_tin_shed_structure) == true ->
      {"Tin Shed Structure Not Allowed", ["badge-error", "Fail"], "Tin shed structures are excluded as per collateral norms policy"}

    Map.get(property_info, :is_outside_village) == true ->
      {"Outside Village Location Not Allowed", ["badge-error", "Fail"], "Properties outside village are excluded as per collateral norms policy"}

    Map.get(property_info, :has_no_approach_road) == true ->
      {"No Approach Road Not Allowed", ["badge-error", "Fail"], "Properties with no approach road are excluded as per collateral norms policy"}

    Map.get(property_info, :is_slum_area) == true ->
      {"Slum Area Not Allowed", ["badge-error", "Fail"], "Properties in slum areas are excluded as per collateral norms policy"}

    # 7. Demolition for renovation/extension validation
    Map.get(property_info, :demolition_required) == true ->
      {"Demolition Required Not Allowed", ["badge-error", "Fail"], "Properties requiring demolition for renovation/extension are excluded as per collateral norms policy"}

    # 8. Minor interest properties validation
    Map.get(property_info, :minor_interest_property) == true ->
      {"Minor Interest Property Not Allowed", ["badge-error", "Fail"], "Properties with minor interest are excluded as per collateral norms policy"}

    # All norms passed
    true ->
      {"Collateral Norms Compliance", ["badge-success", "Pass"], "Property complies with all additional collateral norms: Min-Max value range (≤Rs3L, ≥Rs75L), 80% construction completion, SO PD verification, tenant NOC compliance, and exclusion list validation"}
  end

# Fallback case
true ->
  {"Collateral Norms Validation Error", ["badge-error", "Fail"], "Unable to validate collateral norms due to missing property information"}
end

# Add Additional Collateral Norms Check to the summary
sp_property_validation = sp_property_validation ++ [[
"Additional Collateral Norms", # BRE/Action
collateral_norms_result_message, # Result
collateral_norms_status,         # Status
collateral_norms_next_steps,     # Actions/Next Steps
"Additional norms for property under Collateral norms" # Policy Reference
]]
# Collateral validation removed as requested
combined_collateral_validation = sp_property_validation

# Add comprehensive collateral norms policy summary - ONE UNIFIED RULE
collateral_policy_summary = [
["Collateral Norms - Additional Norms",
"Comprehensive property validation against all collateral norms as per policy",
if(length(combined_collateral_validation) > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
"Property must comply with: Min-Max value range (≥Rs3L rural/≥Rs5L urban, ≤Rs75L), 80.0% construction completion, SO PD verification with kitchen/bedroom setup, tenant NOC for rented properties (rental not sole income), exclusion list (no vacant land/tin sheds/outside village/no approach road/slum areas), no demolition for renovation/extension, no minor interest properties",
"Additional norms for property under Collateral norms"]
]

# Add Collateral Norms Validation to the main summary
collateral_norms_table =
  if combined_collateral_validation != [] do
    table("COLLATERAL NORMS", :table, [summary_title | combined_collateral_validation])
  else
    nil
  end

################### SECTION [DOCUMENT VALIDATION] ##########################

################### SECTION [APR CALCULATION] ##########################
# Run APR - DETAILS at this stage (inlined logic)

apr_details = fn info ->
  return_amount = fn %{amount: val} -> val/100 end

  calculate_emi = fn amount, annual_rate, tenure_m ->
    m = annual_rate / 1200
    if m == 0 or tenure_m in [nil, 0], do: 0.0,
      else: amount * m * :math.pow(1 + m, tenure_m) / (:math.pow(1 + m, tenure_m) - 1)
  end

  udf = fn data -> Map.get(data || %{}, :udfd, %{}) || %{} end

  parse_number =
    fn
      x when is_number(x) -> x
      x when is_binary(x) ->
        x
        |> String.replace(~r/[^0-9.]/, "")
        |> case do
          "" -> 0.0
          s -> try do String.to_float(s) rescue _ -> 0.0 end
        end
      %{} = m -> try do return_amount.(m) rescue _ -> 0.0 end
      _ -> 0.0
    end

  # Inputs
  loan_req = info.application.loan_requirement || %{}
  loan_req_udf = udf.(loan_req)
  loan_amount = return_amount.(Map.get(loan_req, :applied_loan_amount, %{amount: 0}))
  tenure_months = parse_number.(Map.get(loan_req, :applied_loan_tenure, 0))
  roi_annual = parse_number.(Map.get(loan_req, :applied_loan_interest, 0))
  monthly_emi = calculate_emi.(loan_amount, roi_annual, tenure_months)

  # Manual Premium Rate (UDF) overrides slab if present (>0)
  sd_map = udf.(info.application.sanction_details)
  manual_premium_rate = parse_number.(Map.get(sd_map, "Premium Rate", 0))

  # APR inputs should come from sanction_details (fallback to loan_requirement if missing)
  get_sd_number =
    fn keys ->
      Enum.find_value(keys, 0.0, fn k ->
        v = parse_number.(Map.get(sd_map, k, 0))
        if v > 0, do: v, else: nil
      end) || 0.0
    end

  sd_loan_amount   = get_sd_number.(["Sanction Amount", "Loan Amount", "Loan amout", "Sanction amount"])
  sd_roi_annual    = get_sd_number.(["ROI % (Annual)", "ROI (Annual)", "ROI", "Interest Rate"])
  sd_tenure_months = get_sd_number.(["Loan Tenure (months)", "Tenure (months)", "Tenure", "loan tenure"])

  loan_amount_apr = if sd_loan_amount > 0, do: sd_loan_amount, else: loan_amount
  roi_annual_apr = if sd_roi_annual > 0, do: sd_roi_annual, else: roi_annual
  tenure_months_apr = if sd_tenure_months > 0, do: sd_tenure_months, else: tenure_months

  # Age
  applicant = Enum.find(info.application.sole_proprietorships || [], &(&1.applicant_type == "Applicant")) || %{}
  age = case Map.get(applicant, :dob, nil) do nil -> 0; d -> floor(Date.diff(Date.utc_today(), d) / 365) end

  # Premium slab JSON (embedded data from CSV)
  premium_slab_json = """
{
  "31": {
    "61": 10.77,
    "82": 14.33,
    "31": 5.51,
    "27": 4.83,
    "78": 13.67,
    "72": 12.68,
    "5": 0.97,
    "26": 4.66,
    "3": 0.58,
    "46": 8.09,
    "59": 10.42,
    "20": 3.65,
    "11": 2.13,
    "66": 11.64,
    "30": 5.34,
    "17": 3.15,
    "65": 11.47,
    "24": 4.32,
    "40": 7.05,
    "41": 7.22,
    "81": 14.16,
    "28": 5.0,
    "12": 2.32,
    "74": 13.01,
    "51": 8.98,
    "45": 7.91,
    "18": 3.32,
    "10": 1.93,
    "79": 13.83,
    "34": 6.02,
    "58": 10.24,
    "71": 12.51,
    "62": 10.94,
    "38": 6.7,
    "60": 10.6,
    "54": 9.52,
    "22": 3.99,
    "9": 1.74,
    "6": 1.16,
    "53": 9.34,
    "37": 6.53,
    "21": 3.82,
    "69": 12.16,
    "56": 9.88,
    "25": 4.49,
    "47": 8.26,
    "57": 10.06,
    "83": 14.49,
    "67": 11.81,
    "63": 11.12,
    "80": 14.0,
    "2": 0.39,
    "8": 1.55,
    "84": 14.66,
    "76": 13.34,
    "68": 11.99,
    "77": 13.5,
    "15": 2.82,
    "13": 2.49,
    "73": 12.85,
    "35": 6.19,
    "48": 8.43,
    "64": 11.29,
    "33": 5.85,
    "39": 6.87,
    "19": 3.49,
    "42": 7.39,
    "52": 9.16,
    "29": 5.17,
    "50": 8.8,
    "70": 12.33,
    "14": 2.65,
    "32": 5.68,
    "43": 7.57,
    "4": 0.78,
    "44": 7.74,
    "23": 4.16,
    "7": 1.36,
    "55": 9.7,
    "16": 2.99,
    "36": 6.35,
    "1": 0.2,
    "75": 13.18,
    "49": 8.62
  },
  "27": {
    "61": 9.66,
    "82": 12.61,
    "31": 5.09,
    "27": 4.48,
    "78": 12.07,
    "72": 11.26,
    "5": 0.92,
    "26": 4.33,
    "3": 0.55,
    "46": 7.37,
    "59": 9.37,
    "20": 3.42,
    "11": 2.02,
    "66": 10.39,
    "30": 4.94,
    "17": 2.96,
    "65": 10.24,
    "24": 4.03,
    "40": 6.45,
    "41": 6.6,
    "81": 12.47,
    "28": 4.63,
    "12": 2.2,
    "74": 11.53,
    "51": 8.14,
    "45": 7.22,
    "18": 3.12,
    "10": 1.83,
    "79": 12.2,
    "34": 5.54,
    "58": 9.21,
    "71": 11.12,
    "62": 9.81,
    "38": 6.14,
    "60": 9.52,
    "54": 8.6,
    "22": 3.73,
    "9": 1.65,
    "6": 1.1,
    "53": 8.44,
    "37": 5.99,
    "21": 3.57,
    "69": 10.83,
    "56": 8.9,
    "25": 4.18,
    "47": 7.52,
    "57": 9.06,
    "83": 12.74,
    "67": 10.54,
    "63": 9.95,
    "80": 12.34,
    "2": 0.37,
    "8": 1.47,
    "84": 12.88,
    "76": 11.8,
    "68": 10.68,
    "77": 11.93,
    "15": 2.66,
    "13": 2.35,
    "73": 11.4,
    "35": 5.69,
    "48": 7.67,
    "64": 10.1,
    "33": 5.39,
    "39": 6.3,
    "19": 3.27,
    "42": 6.76,
    "52": 8.29,
    "29": 4.78,
    "50": 7.98,
    "70": 10.97,
    "14": 2.51,
    "32": 5.24,
    "43": 6.91,
    "4": 0.74,
    "44": 7.06,
    "23": 3.88,
    "7": 1.29,
    "55": 8.75,
    "16": 2.81,
    "36": 5.84,
    "1": 0.19,
    "75": 11.67,
    "49": 7.83
  },
  "26": {
    "61": 9.54,
    "82": 12.39,
    "31": 5.05,
    "27": 4.46,
    "78": 11.88,
    "72": 11.12,
    "5": 0.91,
    "26": 4.31,
    "3": 0.55,
    "46": 7.29,
    "59": 9.25,
    "20": 3.4,
    "11": 2.0,
    "66": 10.26,
    "30": 4.9,
    "17": 2.95,
    "65": 10.11,
    "24": 4.01,
    "40": 6.39,
    "41": 6.54,
    "81": 12.26,
    "28": 4.61,
    "12": 2.18,
    "74": 11.37,
    "51": 8.04,
    "45": 7.14,
    "18": 3.1,
    "10": 1.82,
    "79": 12.01,
    "34": 5.5,
    "58": 9.1,
    "71": 10.97,
    "62": 9.69,
    "38": 6.09,
    "60": 9.4,
    "54": 8.49,
    "22": 3.71,
    "9": 1.64,
    "6": 1.09,
    "53": 8.34,
    "37": 5.94,
    "21": 3.56,
    "69": 10.69,
    "56": 8.8,
    "25": 4.16,
    "47": 7.44,
    "57": 8.95,
    "83": 12.52,
    "67": 10.4,
    "63": 9.83,
    "80": 12.14,
    "2": 0.37,
    "8": 1.46,
    "84": 12.64,
    "76": 11.63,
    "68": 10.54,
    "77": 11.75,
    "15": 2.64,
    "13": 2.34,
    "73": 11.24,
    "35": 5.65,
    "48": 7.59,
    "64": 9.97,
    "33": 5.35,
    "39": 6.24,
    "19": 3.25,
    "42": 6.69,
    "52": 8.19,
    "29": 4.76,
    "50": 7.89,
    "70": 10.83,
    "14": 2.49,
    "32": 5.2,
    "43": 6.84,
    "4": 0.73,
    "44": 6.99,
    "23": 3.86,
    "7": 1.28,
    "55": 8.64,
    "16": 2.79,
    "36": 5.79,
    "1": 0.19,
    "75": 11.5,
    "49": 7.74
  },
  "46": {
    "61": 31.8,
    "82": 44.85,
    "31": 14.66,
    "27": 12.62,
    "78": 42.32,
    "72": 38.52,
    "5": 2.22,
    "26": 12.11,
    "3": 1.33,
    "46": 22.78,
    "59": 30.58,
    "20": 9.17,
    "11": 4.88,
    "66": 34.86,
    "30": 14.15,
    "17": 7.72,
    "65": 34.25,
    "24": 11.09,
    "40": 19.43,
    "41": 19.99,
    "81": 44.22,
    "28": 13.13,
    "12": 5.32,
    "74": 39.79,
    "51": 25.72,
    "45": 22.22,
    "18": 8.2,
    "10": 4.43,
    "79": 42.95,
    "34": 16.18,
    "58": 29.98,
    "71": 37.91,
    "62": 32.41,
    "38": 18.32,
    "60": 31.19,
    "54": 27.54,
    "22": 10.13,
    "9": 3.99,
    "6": 2.66,
    "53": 26.93,
    "37": 17.76,
    "21": 9.65,
    "69": 36.69,
    "56": 28.76,
    "25": 11.6,
    "47": 23.33,
    "57": 29.37,
    "83": 45.48,
    "67": 35.47,
    "63": 33.03,
    "80": 43.58,
    "2": 0.89,
    "8": 3.55,
    "84": 46.12,
    "76": 41.05,
    "68": 36.08,
    "77": 41.69,
    "15": 6.76,
    "13": 5.8,
    "73": 39.15,
    "35": 16.69,
    "48": 23.89,
    "64": 33.64,
    "33": 15.67,
    "39": 18.87,
    "19": 8.69,
    "42": 20.55,
    "52": 26.32,
    "29": 13.64,
    "50": 25.11,
    "70": 37.3,
    "14": 6.28,
    "32": 15.16,
    "43": 21.1,
    "4": 1.78,
    "44": 21.66,
    "23": 10.61,
    "7": 3.11,
    "55": 28.15,
    "16": 7.24,
    "36": 17.2,
    "1": 0.45,
    "75": 40.42,
    "49": 24.5
  },
  "59": {
    "61": 102.16,
    "82": 138.48,
    "31": 49.14,
    "27": 42.46,
    "78": 131.57,
    "72": 121.2,
    "5": 7.37,
    "26": 40.79,
    "3": 4.42,
    "46": 75.0,
    "59": 98.61,
    "20": 30.86,
    "11": 16.21,
    "66": 110.82,
    "30": 47.47,
    "17": 25.92,
    "65": 109.09,
    "24": 37.45,
    "40": 64.5,
    "41": 66.25,
    "81": 136.75,
    "28": 44.13,
    "12": 17.68,
    "74": 124.66,
    "51": 83.98,
    "45": 73.25,
    "18": 27.57,
    "10": 14.74,
    "79": 133.3,
    "34": 54.15,
    "58": 96.78,
    "71": 119.47,
    "62": 103.89,
    "38": 61.0,
    "60": 100.43,
    "54": 89.47,
    "22": 34.16,
    "9": 13.26,
    "6": 8.84,
    "53": 87.64,
    "37": 59.25,
    "21": 32.51,
    "69": 116.01,
    "56": 93.12,
    "25": 39.12,
    "47": 76.75,
    "57": 94.95,
    "83": 140.21,
    "67": 112.55,
    "63": 105.62,
    "80": 135.03,
    "2": 2.95,
    "8": 11.79,
    "84": 141.94,
    "76": 128.11,
    "68": 114.28,
    "77": 129.84,
    "15": 22.63,
    "13": 19.33,
    "73": 122.93,
    "35": 55.82,
    "48": 78.5,
    "64": 107.36,
    "33": 52.48,
    "39": 62.75,
    "19": 29.22,
    "42": 68.0,
    "52": 85.81,
    "29": 45.8,
    "50": 82.15,
    "70": 117.74,
    "14": 20.98,
    "32": 50.81,
    "43": 69.75,
    "4": 5.9,
    "44": 71.5,
    "23": 35.8,
    "7": 10.32,
    "55": 91.29,
    "16": 24.27,
    "36": 57.49,
    "1": 1.48,
    "75": 126.39,
    "49": 80.33
  },
  "20": {
    "61": 9.41,
    "82": 12.06,
    "31": 5.05,
    "27": 4.45,
    "78": 11.59,
    "72": 10.9,
    "5": 0.91,
    "26": 4.3,
    "3": 0.55,
    "46": 7.26,
    "59": 9.13,
    "20": 3.39,
    "11": 1.99,
    "66": 10.09,
    "30": 4.9,
    "17": 2.94,
    "65": 9.95,
    "24": 4.0,
    "40": 6.38,
    "41": 6.53,
    "81": 11.94,
    "28": 4.6,
    "12": 2.17,
    "74": 11.13,
    "51": 7.98,
    "45": 7.11,
    "18": 3.09,
    "10": 1.81,
    "79": 11.71,
    "34": 5.5,
    "58": 8.99,
    "71": 10.76,
    "62": 9.54,
    "38": 6.09,
    "60": 9.27,
    "54": 8.41,
    "22": 3.7,
    "9": 1.63,
    "6": 1.09,
    "53": 8.27,
    "37": 5.94,
    "21": 3.55,
    "69": 10.49,
    "56": 8.7,
    "25": 4.15,
    "47": 7.41,
    "57": 8.84,
    "83": 12.18,
    "67": 10.22,
    "63": 9.68,
    "80": 11.83,
    "2": 0.37,
    "8": 1.45,
    "84": 12.29,
    "76": 11.36,
    "68": 10.36,
    "77": 11.48,
    "15": 2.63,
    "13": 2.33,
    "73": 11.01,
    "35": 5.65,
    "48": 7.55,
    "64": 9.81,
    "33": 5.35,
    "39": 6.23,
    "19": 3.24,
    "42": 6.67,
    "52": 8.13,
    "29": 4.75,
    "50": 7.84,
    "70": 10.63,
    "14": 2.48,
    "32": 5.2,
    "43": 6.82,
    "4": 0.73,
    "44": 6.97,
    "23": 3.85,
    "7": 1.27,
    "55": 8.56,
    "16": 2.78,
    "36": 5.79,
    "1": 0.19,
    "75": 11.25,
    "49": 7.7
  },
  "30": {
    "61": 10.4,
    "82": 13.76,
    "31": 5.35,
    "27": 4.7,
    "78": 13.14,
    "72": 12.2,
    "5": 0.95,
    "26": 4.53,
    "3": 0.57,
    "46": 7.84,
    "59": 10.06,
    "20": 3.56,
    "11": 2.09,
    "66": 11.22,
    "30": 5.19,
    "17": 3.08,
    "65": 11.06,
    "24": 4.21,
    "40": 6.84,
    "41": 7.0,
    "81": 13.6,
    "28": 4.86,
    "12": 2.27,
    "74": 12.52,
    "51": 8.69,
    "45": 7.68,
    "18": 3.24,
    "10": 1.9,
    "79": 13.29,
    "34": 5.84,
    "58": 9.89,
    "71": 12.04,
    "62": 10.56,
    "38": 6.5,
    "60": 10.23,
    "54": 9.21,
    "22": 3.88,
    "9": 1.71,
    "6": 1.14,
    "53": 9.04,
    "37": 6.33,
    "21": 3.72,
    "69": 11.71,
    "56": 9.55,
    "25": 4.37,
    "47": 8.01,
    "57": 9.72,
    "83": 13.91,
    "67": 11.38,
    "63": 10.73,
    "80": 13.45,
    "2": 0.38,
    "8": 1.52,
    "84": 14.07,
    "76": 12.83,
    "68": 11.55,
    "77": 12.98,
    "15": 2.76,
    "13": 2.44,
    "73": 12.36,
    "35": 6.0,
    "48": 8.18,
    "64": 10.89,
    "33": 5.68,
    "39": 6.67,
    "19": 3.4,
    "42": 7.17,
    "52": 8.86,
    "29": 5.02,
    "50": 8.52,
    "70": 11.88,
    "14": 2.6,
    "32": 5.51,
    "43": 7.34,
    "4": 0.76,
    "44": 7.51,
    "23": 4.05,
    "7": 1.33,
    "55": 9.38,
    "16": 2.92,
    "36": 6.16,
    "1": 0.19,
    "75": 12.67,
    "49": 8.35
  },
  "24": {
    "61": 9.43,
    "82": 12.15,
    "31": 5.05,
    "27": 4.46,
    "78": 11.66,
    "72": 10.94,
    "5": 0.92,
    "26": 4.31,
    "3": 0.55,
    "46": 7.26,
    "59": 9.15,
    "20": 3.41,
    "11": 2.02,
    "66": 10.11,
    "30": 4.9,
    "17": 2.96,
    "65": 9.98,
    "24": 4.01,
    "40": 6.38,
    "41": 6.53,
    "81": 12.03,
    "28": 4.61,
    "12": 2.2,
    "74": 11.18,
    "51": 7.99,
    "45": 7.11,
    "18": 3.11,
    "10": 1.83,
    "79": 11.79,
    "34": 5.5,
    "58": 9.0,
    "71": 10.8,
    "62": 9.57,
    "38": 6.09,
    "60": 9.29,
    "54": 8.42,
    "22": 3.71,
    "9": 1.65,
    "6": 1.1,
    "53": 8.28,
    "37": 5.94,
    "21": 3.56,
    "69": 10.52,
    "56": 8.71,
    "25": 4.16,
    "47": 7.41,
    "57": 8.86,
    "83": 12.27,
    "67": 10.25,
    "63": 9.7,
    "80": 11.91,
    "2": 0.37,
    "8": 1.47,
    "84": 12.39,
    "76": 11.42,
    "68": 10.39,
    "77": 11.54,
    "15": 2.65,
    "13": 2.35,
    "73": 11.06,
    "35": 5.65,
    "48": 7.55,
    "64": 9.84,
    "33": 5.35,
    "39": 6.23,
    "19": 3.26,
    "42": 6.67,
    "52": 8.13,
    "29": 4.76,
    "50": 7.84,
    "70": 10.66,
    "14": 2.5,
    "32": 5.2,
    "43": 6.82,
    "4": 0.74,
    "44": 6.97,
    "23": 3.86,
    "7": 1.29,
    "55": 8.57,
    "16": 2.8,
    "36": 5.79,
    "1": 0.19,
    "75": 11.3,
    "49": 7.7
  },
  "40": {
    "61": 18.35,
    "82": 25.29,
    "31": 8.83,
    "27": 7.66,
    "78": 23.96,
    "72": 21.96,
    "5": 1.43,
    "26": 7.37,
    "3": 0.86,
    "46": 13.4,
    "59": 17.69,
    "20": 5.67,
    "11": 3.14,
    "66": 19.99,
    "30": 8.54,
    "17": 4.82,
    "65": 19.66,
    "24": 6.79,
    "40": 11.53,
    "41": 11.84,
    "81": 24.96,
    "28": 7.95,
    "12": 3.42,
    "74": 22.63,
    "51": 15.03,
    "45": 13.09,
    "18": 5.1,
    "10": 2.85,
    "79": 24.29,
    "34": 9.7,
    "58": 17.36,
    "71": 21.63,
    "62": 18.68,
    "38": 10.91,
    "60": 18.02,
    "54": 16.03,
    "22": 6.23,
    "9": 2.57,
    "6": 1.71,
    "53": 15.69,
    "37": 10.6,
    "21": 5.95,
    "69": 20.98,
    "56": 16.69,
    "25": 7.08,
    "47": 13.72,
    "57": 17.02,
    "83": 25.62,
    "67": 20.32,
    "63": 19.01,
    "80": 24.62,
    "2": 0.57,
    "8": 2.28,
    "84": 25.95,
    "76": 23.29,
    "68": 20.65,
    "77": 23.63,
    "15": 4.26,
    "13": 3.7,
    "73": 22.3,
    "35": 9.99,
    "48": 14.03,
    "64": 19.34,
    "33": 9.41,
    "39": 11.22,
    "19": 5.39,
    "42": 12.16,
    "52": 15.36,
    "29": 8.25,
    "50": 14.69,
    "70": 21.31,
    "14": 3.98,
    "32": 9.12,
    "43": 12.47,
    "4": 1.14,
    "44": 12.78,
    "23": 6.51,
    "7": 2.0,
    "55": 16.36,
    "16": 4.54,
    "36": 10.28,
    "1": 0.29,
    "75": 22.96,
    "49": 14.36
  },
  "41": {
    "61": 19.87,
    "82": 27.5,
    "31": 9.49,
    "27": 8.23,
    "78": 26.04,
    "72": 23.84,
    "5": 1.52,
    "26": 7.91,
    "3": 0.91,
    "46": 14.47,
    "59": 19.15,
    "20": 6.07,
    "11": 3.34,
    "66": 21.68,
    "30": 9.17,
    "17": 5.16,
    "65": 21.32,
    "24": 7.28,
    "40": 12.42,
    "41": 12.76,
    "81": 27.14,
    "28": 8.54,
    "12": 3.64,
    "74": 24.57,
    "51": 16.24,
    "45": 14.13,
    "18": 5.46,
    "10": 3.04,
    "79": 26.4,
    "34": 10.43,
    "58": 18.79,
    "71": 23.48,
    "62": 20.23,
    "38": 11.74,
    "60": 19.51,
    "54": 17.33,
    "22": 6.68,
    "9": 2.73,
    "6": 1.82,
    "53": 16.97,
    "37": 11.4,
    "21": 6.37,
    "69": 22.76,
    "56": 18.06,
    "25": 7.6,
    "47": 14.81,
    "57": 18.42,
    "83": 27.87,
    "67": 22.04,
    "63": 20.6,
    "80": 26.77,
    "2": 0.61,
    "8": 2.43,
    "84": 28.23,
    "76": 25.31,
    "68": 22.4,
    "77": 25.67,
    "15": 4.55,
    "13": 3.95,
    "73": 24.21,
    "35": 10.74,
    "48": 15.15,
    "64": 20.96,
    "33": 10.12,
    "39": 12.08,
    "19": 5.77,
    "42": 13.1,
    "52": 16.6,
    "29": 8.86,
    "50": 15.88,
    "70": 23.12,
    "14": 4.25,
    "32": 9.8,
    "43": 13.45,
    "4": 1.22,
    "44": 13.79,
    "23": 6.98,
    "7": 2.13,
    "55": 17.7,
    "16": 4.86,
    "36": 11.06,
    "1": 0.31,
    "75": 24.94,
    "49": 15.51
  },
  "28": {
    "61": 9.84,
    "82": 12.91,
    "31": 5.15,
    "27": 4.53,
    "78": 12.35,
    "72": 11.5,
    "5": 0.93,
    "26": 4.37,
    "3": 0.56,
    "46": 7.48,
    "59": 9.53,
    "20": 3.45,
    "11": 2.03,
    "66": 10.59,
    "30": 4.99,
    "17": 2.99,
    "65": 10.44,
    "24": 4.06,
    "40": 6.55,
    "41": 6.7,
    "81": 12.77,
    "28": 4.68,
    "12": 2.21,
    "74": 11.78,
    "51": 8.27,
    "45": 7.32,
    "18": 3.14,
    "10": 1.85,
    "79": 12.49,
    "34": 5.61,
    "58": 9.37,
    "71": 11.35,
    "62": 9.99,
    "38": 6.23,
    "60": 9.69,
    "54": 8.74,
    "22": 3.76,
    "9": 1.66,
    "6": 1.11,
    "53": 8.58,
    "37": 6.08,
    "21": 3.6,
    "69": 11.05,
    "56": 9.06,
    "25": 4.22,
    "47": 7.63,
    "57": 9.22,
    "83": 13.05,
    "67": 10.75,
    "63": 10.14,
    "80": 12.63,
    "2": 0.37,
    "8": 1.48,
    "84": 13.19,
    "76": 12.06,
    "68": 10.9,
    "77": 12.21,
    "15": 2.68,
    "13": 2.37,
    "73": 11.64,
    "35": 5.77,
    "48": 7.79,
    "64": 10.29,
    "33": 5.46,
    "39": 6.39,
    "19": 3.29,
    "42": 6.86,
    "52": 8.42,
    "29": 4.84,
    "50": 8.11,
    "70": 11.2,
    "14": 2.52,
    "32": 5.3,
    "43": 7.01,
    "4": 0.74,
    "44": 7.17,
    "23": 3.91,
    "7": 1.29,
    "55": 8.9,
    "16": 2.83,
    "36": 5.92,
    "1": 0.19,
    "75": 11.92,
    "49": 7.95
  },
  "51": {
    "61": 53.82,
    "82": 74.66,
    "31": 24.86,
    "27": 21.35,
    "78": 70.65,
    "72": 64.64,
    "5": 3.67,
    "26": 20.47,
    "3": 2.2,
    "46": 38.72,
    "59": 51.82,
    "20": 15.41,
    "11": 8.07,
    "66": 58.74,
    "30": 23.98,
    "17": 12.94,
    "65": 57.75,
    "24": 18.72,
    "40": 33.04,
    "41": 33.98,
    "81": 73.66,
    "28": 22.23,
    "12": 8.8,
    "74": 66.64,
    "51": 43.67,
    "45": 37.77,
    "18": 13.76,
    "10": 7.34,
    "79": 71.65,
    "34": 27.49,
    "58": 50.8,
    "71": 63.65,
    "62": 54.8,
    "38": 31.14,
    "60": 52.83,
    "54": 46.73,
    "22": 17.07,
    "9": 6.6,
    "6": 4.4,
    "53": 45.71,
    "37": 30.19,
    "21": 16.24,
    "69": 61.69,
    "56": 48.76,
    "25": 19.6,
    "47": 39.67,
    "57": 49.78,
    "83": 75.66,
    "67": 59.72,
    "63": 55.78,
    "80": 72.65,
    "2": 1.47,
    "8": 5.87,
    "84": 76.66,
    "76": 68.65,
    "68": 60.7,
    "77": 69.65,
    "15": 11.28,
    "13": 9.63,
    "73": 65.64,
    "35": 28.37,
    "48": 40.62,
    "64": 56.77,
    "33": 26.62,
    "39": 32.09,
    "19": 14.59,
    "42": 34.93,
    "52": 44.69,
    "29": 23.11,
    "50": 42.65,
    "70": 62.67,
    "14": 10.46,
    "32": 25.74,
    "43": 35.88,
    "4": 2.94,
    "44": 36.83,
    "23": 17.89,
    "7": 5.14,
    "55": 47.74,
    "16": 12.11,
    "36": 29.25,
    "1": 0.74,
    "75": 67.64,
    "49": 41.64
  },
  "45": {
    "61": 28.7,
    "82": 40.37,
    "31": 13.29,
    "27": 11.46,
    "78": 38.1,
    "72": 34.7,
    "5": 2.04,
    "26": 11.01,
    "3": 1.23,
    "46": 20.6,
    "59": 27.61,
    "20": 8.36,
    "11": 4.48,
    "66": 31.42,
    "30": 12.83,
    "17": 7.06,
    "65": 30.88,
    "24": 10.09,
    "40": 17.58,
    "41": 18.09,
    "81": 39.8,
    "28": 11.92,
    "12": 4.89,
    "74": 35.83,
    "51": 23.24,
    "45": 20.1,
    "18": 7.49,
    "10": 4.08,
    "79": 38.67,
    "34": 14.66,
    "58": 27.06,
    "71": 34.15,
    "62": 29.24,
    "38": 16.58,
    "60": 28.15,
    "54": 24.88,
    "22": 9.23,
    "9": 3.67,
    "6": 2.45,
    "53": 24.33,
    "37": 16.08,
    "21": 8.79,
    "69": 33.06,
    "56": 25.97,
    "25": 10.55,
    "47": 21.1,
    "57": 26.52,
    "83": 40.94,
    "67": 31.97,
    "63": 29.79,
    "80": 39.24,
    "2": 0.82,
    "8": 3.26,
    "84": 41.51,
    "76": 36.97,
    "68": 32.51,
    "77": 37.53,
    "15": 6.19,
    "13": 5.32,
    "73": 35.26,
    "35": 15.12,
    "48": 21.61,
    "64": 30.33,
    "33": 14.2,
    "39": 17.08,
    "19": 7.92,
    "42": 18.59,
    "52": 23.79,
    "29": 12.38,
    "50": 22.7,
    "70": 33.61,
    "14": 5.76,
    "32": 13.75,
    "43": 19.09,
    "4": 1.63,
    "44": 19.6,
    "23": 9.66,
    "7": 2.85,
    "55": 25.43,
    "16": 6.62,
    "36": 15.57,
    "1": 0.41,
    "75": 36.4,
    "49": 22.15
  },
  "18": {
    "61": 9.25,
    "82": 11.89,
    "31": 4.88,
    "27": 4.29,
    "78": 11.43,
    "72": 10.74,
    "5": 0.88,
    "26": 4.15,
    "3": 0.53,
    "46": 7.07,
    "59": 8.97,
    "20": 3.27,
    "11": 1.93,
    "66": 9.93,
    "30": 4.73,
    "17": 2.83,
    "65": 9.79,
    "24": 3.86,
    "40": 6.19,
    "41": 6.34,
    "81": 11.78,
    "28": 4.44,
    "12": 2.1,
    "74": 10.97,
    "51": 7.8,
    "45": 6.92,
    "18": 2.98,
    "10": 1.75,
    "79": 11.55,
    "34": 5.31,
    "58": 8.83,
    "71": 10.6,
    "62": 9.39,
    "38": 5.9,
    "60": 9.12,
    "54": 8.24,
    "22": 3.56,
    "9": 1.58,
    "6": 1.05,
    "53": 8.1,
    "37": 5.75,
    "21": 3.42,
    "69": 10.33,
    "56": 8.53,
    "25": 4.0,
    "47": 7.22,
    "57": 8.68,
    "83": 12.01,
    "67": 10.06,
    "63": 9.52,
    "80": 11.66,
    "2": 0.35,
    "8": 1.4,
    "84": 12.12,
    "76": 11.2,
    "68": 10.2,
    "77": 11.31,
    "15": 2.54,
    "13": 2.25,
    "73": 10.85,
    "35": 5.46,
    "48": 7.36,
    "64": 9.66,
    "33": 5.17,
    "39": 6.04,
    "19": 3.12,
    "42": 6.48,
    "52": 7.95,
    "29": 4.59,
    "50": 7.66,
    "70": 10.47,
    "14": 2.39,
    "32": 5.02,
    "43": 6.63,
    "4": 0.7,
    "44": 6.78,
    "23": 3.71,
    "7": 1.23,
    "55": 8.39,
    "16": 2.69,
    "36": 5.6,
    "1": 0.18,
    "75": 11.08,
    "49": 7.51
  },
  "34": {
    "61": 12.38,
    "82": 16.67,
    "31": 6.2,
    "27": 5.42,
    "78": 15.87,
    "72": 14.66,
    "5": 1.05,
    "26": 5.22,
    "3": 0.63,
    "46": 9.21,
    "59": 11.96,
    "20": 4.06,
    "11": 2.31,
    "66": 13.42,
    "30": 6.0,
    "17": 3.49,
    "65": 13.21,
    "24": 4.83,
    "40": 7.99,
    "41": 8.19,
    "81": 16.47,
    "28": 5.61,
    "12": 2.52,
    "74": 15.06,
    "51": 10.25,
    "45": 9.0,
    "18": 3.68,
    "10": 2.1,
    "79": 16.07,
    "34": 6.78,
    "58": 11.75,
    "71": 14.45,
    "62": 12.59,
    "38": 7.58,
    "60": 12.18,
    "54": 10.89,
    "22": 4.45,
    "9": 1.89,
    "6": 1.26,
    "53": 10.68,
    "37": 7.38,
    "21": 4.26,
    "69": 14.04,
    "56": 11.32,
    "25": 5.03,
    "47": 9.41,
    "57": 11.54,
    "83": 16.87,
    "67": 13.62,
    "63": 12.8,
    "80": 16.27,
    "2": 0.42,
    "8": 1.68,
    "84": 17.08,
    "76": 15.46,
    "68": 13.83,
    "77": 15.66,
    "15": 3.1,
    "13": 2.72,
    "73": 14.86,
    "35": 6.98,
    "48": 9.61,
    "64": 13.0,
    "33": 6.59,
    "39": 7.78,
    "19": 3.87,
    "42": 8.39,
    "52": 10.47,
    "29": 5.81,
    "50": 10.04,
    "70": 14.24,
    "14": 2.91,
    "32": 6.39,
    "43": 8.6,
    "4": 0.84,
    "44": 8.8,
    "23": 4.64,
    "7": 1.47,
    "55": 11.11,
    "16": 3.29,
    "36": 7.17,
    "1": 0.21,
    "75": 15.26,
    "49": 9.83
  },
  "58": {
    "61": 95.41,
    "82": 129.33,
    "31": 45.83,
    "27": 39.59,
    "78": 122.89,
    "72": 113.22,
    "5": 6.86,
    "26": 38.03,
    "3": 4.12,
    "46": 70.0,
    "59": 92.08,
    "20": 28.76,
    "11": 15.09,
    "66": 103.5,
    "30": 44.27,
    "17": 24.15,
    "65": 101.88,
    "24": 34.9,
    "40": 60.18,
    "41": 61.82,
    "81": 127.72,
    "28": 41.15,
    "12": 16.46,
    "74": 116.44,
    "51": 78.4,
    "45": 68.36,
    "18": 25.68,
    "10": 13.72,
    "79": 124.5,
    "34": 50.51,
    "58": 90.37,
    "71": 111.6,
    "62": 97.03,
    "38": 56.91,
    "60": 93.79,
    "54": 83.53,
    "22": 31.83,
    "9": 12.35,
    "6": 8.23,
    "53": 81.82,
    "37": 55.27,
    "21": 30.29,
    "69": 108.36,
    "56": 86.95,
    "25": 36.47,
    "47": 71.63,
    "57": 88.66,
    "83": 130.95,
    "67": 105.12,
    "63": 98.64,
    "80": 126.11,
    "2": 2.75,
    "8": 10.98,
    "84": 132.56,
    "76": 119.66,
    "68": 106.74,
    "77": 121.28,
    "15": 21.07,
    "13": 18.0,
    "73": 114.83,
    "35": 52.08,
    "48": 73.27,
    "64": 100.26,
    "33": 48.95,
    "39": 58.54,
    "19": 27.22,
    "42": 63.45,
    "52": 80.11,
    "29": 42.71,
    "50": 76.69,
    "70": 109.98,
    "14": 19.54,
    "32": 47.39,
    "43": 65.09,
    "4": 5.49,
    "44": 66.73,
    "23": 33.37,
    "7": 9.61,
    "55": 85.24,
    "16": 22.61,
    "36": 53.64,
    "1": 1.38,
    "75": 118.05,
    "49": 74.98
  },
  "38": {
    "61": 15.87,
    "82": 21.66,
    "31": 7.73,
    "27": 6.73,
    "78": 20.56,
    "72": 18.9,
    "5": 1.28,
    "26": 6.48,
    "3": 0.77,
    "46": 11.67,
    "59": 15.31,
    "20": 5.0,
    "11": 2.8,
    "66": 17.25,
    "30": 7.48,
    "17": 4.27,
    "65": 16.97,
    "24": 5.97,
    "40": 10.06,
    "41": 10.33,
    "81": 21.39,
    "28": 6.98,
    "12": 3.05,
    "74": 19.45,
    "51": 13.05,
    "45": 11.4,
    "18": 4.51,
    "10": 2.55,
    "79": 20.83,
    "34": 8.48,
    "58": 15.03,
    "71": 18.63,
    "62": 16.14,
    "38": 9.52,
    "60": 15.59,
    "54": 13.9,
    "22": 5.49,
    "9": 2.29,
    "6": 1.53,
    "53": 13.62,
    "37": 9.25,
    "21": 5.24,
    "69": 18.07,
    "56": 14.46,
    "25": 6.22,
    "47": 11.94,
    "57": 14.74,
    "83": 21.94,
    "67": 17.52,
    "63": 16.42,
    "80": 21.11,
    "2": 0.51,
    "8": 2.04,
    "84": 22.21,
    "76": 20.01,
    "68": 17.8,
    "77": 20.28,
    "15": 3.78,
    "13": 3.3,
    "73": 19.18,
    "35": 8.73,
    "48": 12.2,
    "64": 16.69,
    "33": 8.23,
    "39": 9.79,
    "19": 4.76,
    "42": 10.59,
    "52": 13.33,
    "29": 7.23,
    "50": 12.77,
    "70": 18.35,
    "14": 3.54,
    "32": 7.98,
    "43": 10.86,
    "4": 1.02,
    "44": 11.13,
    "23": 5.73,
    "7": 1.78,
    "55": 14.18,
    "16": 4.03,
    "36": 8.98,
    "1": 0.26,
    "75": 19.73,
    "49": 12.49
  },
  "60": {
    "61": 109.37,
    "82": 148.28,
    "31": 52.63,
    "27": 45.48,
    "78": 140.86,
    "72": 129.74,
    "5": 7.89,
    "26": 43.69,
    "3": 4.74,
    "46": 80.28,
    "59": 105.56,
    "20": 33.06,
    "11": 17.36,
    "66": 118.63,
    "30": 50.84,
    "17": 27.76,
    "65": 116.77,
    "24": 40.12,
    "40": 69.05,
    "41": 70.92,
    "81": 146.43,
    "28": 47.26,
    "12": 18.93,
    "74": 133.45,
    "51": 89.9,
    "45": 78.41,
    "18": 29.53,
    "10": 15.78,
    "79": 142.72,
    "34": 57.99,
    "58": 103.6,
    "71": 127.89,
    "62": 111.22,
    "38": 65.31,
    "60": 107.51,
    "54": 95.77,
    "22": 36.59,
    "9": 14.2,
    "6": 9.47,
    "53": 93.81,
    "37": 63.43,
    "21": 34.82,
    "69": 124.18,
    "56": 99.68,
    "25": 41.9,
    "47": 82.16,
    "57": 101.64,
    "83": 150.14,
    "67": 120.48,
    "63": 113.07,
    "80": 144.57,
    "2": 3.16,
    "8": 12.62,
    "84": 151.99,
    "76": 137.16,
    "68": 122.33,
    "77": 139.01,
    "15": 24.23,
    "13": 20.7,
    "73": 131.59,
    "35": 59.77,
    "48": 84.03,
    "64": 114.92,
    "33": 56.2,
    "39": 67.18,
    "19": 31.29,
    "42": 72.79,
    "52": 91.86,
    "29": 49.05,
    "50": 87.94,
    "70": 126.03,
    "14": 22.47,
    "32": 54.41,
    "43": 74.67,
    "4": 6.31,
    "44": 76.54,
    "23": 38.35,
    "7": 11.05,
    "55": 97.73,
    "16": 26.0,
    "36": 61.56,
    "1": 1.58,
    "75": 135.3,
    "49": 85.98
  },
  "54": {
    "61": 70.69,
    "82": 96.69,
    "31": 33.32,
    "27": 28.71,
    "78": 91.73,
    "72": 84.28,
    "5": 4.94,
    "26": 27.55,
    "3": 2.96,
    "46": 51.4,
    "59": 68.15,
    "20": 20.78,
    "11": 10.86,
    "66": 76.86,
    "30": 32.17,
    "17": 17.43,
    "65": 75.63,
    "24": 25.24,
    "40": 44.02,
    "41": 45.25,
    "81": 95.45,
    "28": 29.86,
    "12": 11.84,
    "74": 86.76,
    "51": 57.76,
    "45": 50.17,
    "18": 18.54,
    "10": 9.87,
    "79": 92.97,
    "34": 36.78,
    "58": 66.85,
    "71": 83.04,
    "62": 71.92,
    "38": 41.55,
    "60": 69.45,
    "54": 61.66,
    "22": 23.01,
    "9": 8.88,
    "6": 5.92,
    "53": 60.36,
    "37": 40.32,
    "21": 21.89,
    "69": 80.57,
    "56": 64.26,
    "25": 26.4,
    "47": 52.63,
    "57": 65.55,
    "83": 97.94,
    "67": 78.1,
    "63": 73.16,
    "80": 94.21,
    "2": 1.98,
    "8": 7.9,
    "84": 99.18,
    "76": 89.24,
    "68": 79.34,
    "77": 90.49,
    "15": 15.19,
    "13": 12.96,
    "73": 85.52,
    "35": 37.94,
    "48": 53.86,
    "64": 74.39,
    "33": 35.63,
    "39": 42.78,
    "19": 19.66,
    "42": 46.48,
    "52": 59.06,
    "29": 31.01,
    "50": 56.46,
    "70": 81.81,
    "14": 14.08,
    "32": 34.48,
    "43": 47.71,
    "4": 3.95,
    "44": 48.94,
    "23": 24.13,
    "7": 6.91,
    "55": 62.96,
    "16": 16.31,
    "36": 39.09,
    "1": 0.99,
    "75": 88.0,
    "49": 55.16
  },
  "22": {
    "61": 9.43,
    "82": 12.09,
    "31": 5.06,
    "27": 4.47,
    "78": 11.62,
    "72": 10.92,
    "5": 0.92,
    "26": 4.33,
    "3": 0.55,
    "46": 7.27,
    "59": 9.15,
    "20": 3.42,
    "11": 2.02,
    "66": 10.1,
    "30": 4.91,
    "17": 2.96,
    "65": 9.97,
    "24": 4.03,
    "40": 6.39,
    "41": 6.53,
    "81": 11.97,
    "28": 4.62,
    "12": 2.2,
    "74": 11.15,
    "51": 8.0,
    "45": 7.13,
    "18": 3.12,
    "10": 1.83,
    "79": 11.74,
    "34": 5.5,
    "58": 9.0,
    "71": 10.78,
    "62": 9.56,
    "38": 6.09,
    "60": 9.29,
    "54": 8.43,
    "22": 3.73,
    "9": 1.65,
    "6": 1.1,
    "53": 8.29,
    "37": 5.94,
    "21": 3.57,
    "69": 10.51,
    "56": 8.72,
    "25": 4.18,
    "47": 7.42,
    "57": 8.86,
    "83": 12.2,
    "67": 10.24,
    "63": 9.7,
    "80": 11.85,
    "2": 0.37,
    "8": 1.47,
    "84": 12.32,
    "76": 11.38,
    "68": 10.37,
    "77": 11.5,
    "15": 2.66,
    "13": 2.35,
    "73": 11.03,
    "35": 5.65,
    "48": 7.57,
    "64": 9.83,
    "33": 5.35,
    "39": 6.24,
    "19": 3.27,
    "42": 6.68,
    "52": 8.14,
    "29": 4.77,
    "50": 7.86,
    "70": 10.65,
    "14": 2.51,
    "32": 5.21,
    "43": 6.83,
    "4": 0.74,
    "44": 6.98,
    "23": 3.88,
    "7": 1.29,
    "55": 8.57,
    "16": 2.81,
    "36": 5.79,
    "1": 0.19,
    "75": 11.27,
    "49": 7.71
  },
  "53": {
    "61": 64.9,
    "82": 89.14,
    "31": 30.38,
    "27": 26.14,
    "78": 84.51,
    "72": 77.56,
    "5": 4.49,
    "26": 25.08,
    "3": 2.7,
    "46": 47.03,
    "59": 62.54,
    "20": 18.9,
    "11": 9.88,
    "66": 70.65,
    "30": 29.32,
    "17": 15.85,
    "65": 69.5,
    "24": 22.96,
    "40": 40.22,
    "41": 41.36,
    "81": 87.98,
    "28": 27.2,
    "12": 10.77,
    "74": 79.88,
    "51": 52.91,
    "45": 45.9,
    "18": 16.87,
    "10": 8.98,
    "79": 85.67,
    "34": 33.56,
    "58": 61.34,
    "71": 76.41,
    "62": 66.05,
    "38": 37.95,
    "60": 63.74,
    "54": 56.52,
    "22": 20.93,
    "9": 8.08,
    "6": 5.39,
    "53": 55.32,
    "37": 36.82,
    "21": 19.92,
    "69": 74.11,
    "56": 58.93,
    "25": 24.02,
    "47": 48.17,
    "57": 60.13,
    "83": 90.3,
    "67": 71.81,
    "63": 67.2,
    "80": 86.82,
    "2": 1.8,
    "8": 7.18,
    "84": 91.45,
    "76": 82.19,
    "68": 72.96,
    "77": 83.35,
    "15": 13.82,
    "13": 11.79,
    "73": 78.72,
    "35": 34.62,
    "48": 49.3,
    "64": 68.35,
    "33": 32.5,
    "39": 39.09,
    "19": 17.89,
    "42": 42.49,
    "52": 54.12,
    "29": 28.26,
    "50": 51.71,
    "70": 75.26,
    "14": 12.81,
    "32": 31.44,
    "43": 43.63,
    "4": 3.59,
    "44": 44.76,
    "23": 21.95,
    "7": 6.29,
    "55": 57.73,
    "16": 14.84,
    "36": 35.68,
    "1": 0.9,
    "75": 81.04,
    "49": 50.51
  },
  "37": {
    "61": 14.82,
    "82": 20.18,
    "31": 7.28,
    "27": 6.33,
    "78": 19.16,
    "72": 17.64,
    "5": 1.21,
    "26": 6.1,
    "3": 0.73,
    "46": 10.93,
    "59": 14.3,
    "20": 4.71,
    "11": 2.65,
    "66": 16.1,
    "30": 7.04,
    "17": 4.03,
    "65": 15.85,
    "24": 5.62,
    "40": 9.45,
    "41": 9.69,
    "81": 19.93,
    "28": 6.57,
    "12": 2.89,
    "74": 18.15,
    "51": 12.21,
    "45": 10.68,
    "18": 4.26,
    "10": 2.41,
    "79": 19.42,
    "34": 7.99,
    "58": 14.04,
    "71": 17.39,
    "62": 15.08,
    "38": 8.95,
    "60": 14.56,
    "54": 12.99,
    "22": 5.17,
    "9": 2.17,
    "6": 1.45,
    "53": 12.73,
    "37": 8.71,
    "21": 4.94,
    "69": 16.87,
    "56": 13.52,
    "25": 5.86,
    "47": 11.18,
    "57": 13.78,
    "83": 20.43,
    "67": 16.36,
    "63": 15.33,
    "80": 19.67,
    "2": 0.49,
    "8": 1.93,
    "84": 20.69,
    "76": 18.66,
    "68": 16.62,
    "77": 18.91,
    "15": 3.57,
    "13": 3.12,
    "73": 17.9,
    "35": 8.22,
    "48": 11.42,
    "64": 15.59,
    "33": 7.75,
    "39": 9.2,
    "19": 4.48,
    "42": 9.94,
    "52": 12.47,
    "29": 6.8,
    "50": 11.95,
    "70": 17.13,
    "14": 3.35,
    "32": 7.51,
    "43": 10.19,
    "4": 0.97,
    "44": 10.44,
    "23": 5.4,
    "7": 1.69,
    "55": 13.26,
    "16": 3.8,
    "36": 8.46,
    "1": 0.25,
    "75": 18.4,
    "49": 11.69
  },
  "21": {
    "61": 9.43,
    "82": 12.09,
    "31": 5.06,
    "27": 4.47,
    "78": 11.62,
    "72": 10.92,
    "5": 0.92,
    "26": 4.33,
    "3": 0.55,
    "46": 7.27,
    "59": 9.15,
    "20": 3.42,
    "11": 2.02,
    "66": 10.1,
    "30": 4.91,
    "17": 2.96,
    "65": 9.97,
    "24": 4.03,
    "40": 6.39,
    "41": 6.53,
    "81": 11.97,
    "28": 4.62,
    "12": 2.2,
    "74": 11.15,
    "51": 8.0,
    "45": 7.13,
    "18": 3.12,
    "10": 1.83,
    "79": 11.74,
    "34": 5.5,
    "58": 9.0,
    "71": 10.78,
    "62": 9.56,
    "38": 6.09,
    "60": 9.29,
    "54": 8.43,
    "22": 3.73,
    "9": 1.65,
    "6": 1.1,
    "53": 8.29,
    "37": 5.94,
    "21": 3.57,
    "69": 10.51,
    "56": 8.72,
    "25": 4.18,
    "47": 7.42,
    "57": 8.86,
    "83": 12.2,
    "67": 10.24,
    "63": 9.7,
    "80": 11.85,
    "2": 0.37,
    "8": 1.47,
    "84": 12.32,
    "76": 11.38,
    "68": 10.37,
    "77": 11.5,
    "15": 2.66,
    "13": 2.35,
    "73": 11.03,
    "35": 5.65,
    "48": 7.57,
    "64": 9.83,
    "33": 5.35,
    "39": 6.24,
    "19": 3.27,
    "42": 6.68,
    "52": 8.14,
    "29": 4.77,
    "50": 7.86,
    "70": 10.65,
    "14": 2.51,
    "32": 5.21,
    "43": 6.83,
    "4": 0.74,
    "44": 6.98,
    "23": 3.88,
    "7": 1.29,
    "55": 8.57,
    "16": 2.81,
    "36": 5.79,
    "1": 0.19,
    "75": 11.27,
    "49": 7.71
  },
  "56": {
    "61": 82.74,
    "82": 112.46,
    "31": 39.46,
    "27": 34.04,
    "78": 106.81,
    "72": 98.34,
    "5": 5.88,
    "26": 32.69,
    "3": 3.53,
    "46": 60.51,
    "59": 79.83,
    "20": 24.69,
    "11": 12.94,
    "66": 89.83,
    "30": 38.1,
    "17": 20.73,
    "65": 88.41,
    "24": 29.98,
    "40": 51.94,
    "41": 53.37,
    "81": 111.04,
    "28": 35.4,
    "12": 14.11,
    "74": 101.16,
    "51": 67.85,
    "45": 59.08,
    "18": 22.05,
    "10": 11.76,
    "79": 108.22,
    "34": 43.52,
    "58": 78.33,
    "71": 96.92,
    "62": 84.16,
    "38": 49.08,
    "60": 81.32,
    "54": 72.34,
    "22": 27.34,
    "9": 10.59,
    "6": 7.06,
    "53": 70.85,
    "37": 47.65,
    "21": 26.01,
    "69": 94.08,
    "56": 75.34,
    "25": 31.33,
    "47": 61.93,
    "57": 76.83,
    "83": 113.87,
    "67": 91.25,
    "63": 85.58,
    "80": 109.63,
    "2": 2.36,
    "8": 9.41,
    "84": 115.28,
    "76": 103.98,
    "68": 92.67,
    "77": 105.4,
    "15": 18.08,
    "13": 15.44,
    "73": 99.75,
    "35": 44.87,
    "48": 63.36,
    "64": 87.0,
    "33": 42.17,
    "39": 50.51,
    "19": 23.37,
    "42": 54.79,
    "52": 69.35,
    "29": 36.75,
    "50": 66.36,
    "70": 95.5,
    "14": 16.76,
    "32": 40.81,
    "43": 56.22,
    "4": 4.71,
    "44": 57.65,
    "23": 28.66,
    "7": 8.24,
    "55": 73.84,
    "16": 19.4,
    "36": 46.23,
    "1": 1.18,
    "75": 102.57,
    "49": 64.86
  },
  "25": {
    "61": 9.47,
    "82": 12.25,
    "31": 5.05,
    "27": 4.46,
    "78": 11.74,
    "72": 10.98,
    "5": 0.91,
    "26": 4.31,
    "3": 0.55,
    "46": 7.27,
    "59": 9.18,
    "20": 3.4,
    "11": 2.0,
    "66": 10.16,
    "30": 4.9,
    "17": 2.95,
    "65": 10.02,
    "24": 4.01,
    "40": 6.39,
    "41": 6.53,
    "81": 12.12,
    "28": 4.61,
    "12": 2.18,
    "74": 11.24,
    "51": 8.01,
    "45": 7.13,
    "18": 3.1,
    "10": 1.82,
    "79": 11.87,
    "34": 5.5,
    "58": 9.03,
    "71": 10.85,
    "62": 9.6,
    "38": 6.09,
    "60": 9.33,
    "54": 8.45,
    "22": 3.71,
    "9": 1.64,
    "6": 1.09,
    "53": 8.3,
    "37": 5.94,
    "21": 3.56,
    "69": 10.57,
    "56": 8.74,
    "25": 4.16,
    "47": 7.42,
    "57": 8.89,
    "83": 12.38,
    "67": 10.29,
    "63": 9.74,
    "80": 12.0,
    "2": 0.37,
    "8": 1.46,
    "84": 12.5,
    "76": 11.49,
    "68": 10.43,
    "77": 11.62,
    "15": 2.64,
    "13": 2.34,
    "73": 11.11,
    "35": 5.65,
    "48": 7.57,
    "64": 9.88,
    "33": 5.35,
    "39": 6.24,
    "19": 3.25,
    "42": 6.68,
    "52": 8.16,
    "29": 4.76,
    "50": 7.86,
    "70": 10.71,
    "14": 2.49,
    "32": 5.2,
    "43": 6.83,
    "4": 0.73,
    "44": 6.98,
    "23": 3.86,
    "7": 1.28,
    "55": 8.59,
    "16": 2.79,
    "36": 5.79,
    "1": 0.19,
    "75": 11.36,
    "49": 7.72
  },
  "47": {
    "61": 35.41,
    "82": 49.82,
    "31": 16.23,
    "27": 13.96,
    "78": 47.01,
    "72": 42.8,
    "5": 2.44,
    "26": 13.39,
    "3": 1.47,
    "46": 25.3,
    "59": 34.05,
    "20": 10.12,
    "11": 5.37,
    "66": 38.77,
    "30": 15.66,
    "17": 8.52,
    "65": 38.1,
    "24": 12.26,
    "40": 21.56,
    "41": 22.18,
    "81": 49.12,
    "28": 14.53,
    "12": 5.86,
    "74": 44.21,
    "51": 28.59,
    "45": 24.67,
    "18": 9.06,
    "10": 4.88,
    "79": 47.72,
    "34": 17.93,
    "58": 33.37,
    "71": 42.13,
    "62": 36.08,
    "38": 20.31,
    "60": 34.73,
    "54": 30.64,
    "22": 11.19,
    "9": 4.4,
    "6": 2.93,
    "53": 29.96,
    "37": 19.69,
    "21": 10.66,
    "69": 40.79,
    "56": 32.0,
    "25": 12.82,
    "47": 25.92,
    "57": 32.69,
    "83": 50.52,
    "67": 39.44,
    "63": 36.75,
    "80": 48.42,
    "2": 0.98,
    "8": 3.91,
    "84": 51.22,
    "76": 45.61,
    "68": 40.11,
    "77": 46.31,
    "15": 7.46,
    "13": 6.39,
    "73": 43.51,
    "35": 18.5,
    "48": 26.54,
    "64": 37.42,
    "33": 17.36,
    "39": 20.93,
    "19": 9.59,
    "42": 22.8,
    "52": 29.27,
    "29": 15.09,
    "50": 27.91,
    "70": 41.46,
    "14": 6.93,
    "32": 16.8,
    "43": 23.43,
    "4": 1.96,
    "44": 24.05,
    "23": 11.72,
    "7": 3.42,
    "55": 31.32,
    "16": 7.99,
    "36": 19.06,
    "1": 0.49,
    "75": 44.91,
    "49": 27.23
  },
  "57": {
    "61": 88.97,
    "82": 120.7,
    "31": 42.61,
    "27": 36.79,
    "78": 114.66,
    "72": 105.61,
    "5": 6.37,
    "26": 35.33,
    "3": 3.82,
    "46": 65.18,
    "59": 85.85,
    "20": 26.71,
    "11": 14.0,
    "66": 96.53,
    "30": 41.15,
    "17": 22.42,
    "65": 95.02,
    "24": 32.42,
    "40": 56.0,
    "41": 57.53,
    "81": 119.19,
    "28": 38.24,
    "12": 15.27,
    "74": 108.63,
    "51": 73.05,
    "45": 63.65,
    "18": 23.85,
    "10": 12.73,
    "79": 116.17,
    "34": 46.97,
    "58": 84.25,
    "71": 104.1,
    "62": 90.48,
    "38": 52.94,
    "60": 87.45,
    "54": 77.85,
    "22": 29.56,
    "9": 11.46,
    "6": 7.64,
    "53": 76.25,
    "37": 51.41,
    "21": 28.13,
    "69": 101.07,
    "56": 81.05,
    "25": 33.88,
    "47": 66.71,
    "57": 82.65,
    "83": 122.21,
    "67": 98.05,
    "63": 91.99,
    "80": 117.68,
    "2": 2.55,
    "8": 10.18,
    "84": 123.71,
    "76": 111.65,
    "68": 99.56,
    "77": 113.16,
    "15": 19.56,
    "13": 16.7,
    "73": 107.12,
    "35": 48.43,
    "48": 68.24,
    "64": 93.51,
    "33": 45.52,
    "39": 54.47,
    "19": 25.28,
    "42": 59.06,
    "52": 74.65,
    "29": 39.7,
    "50": 71.45,
    "70": 102.59,
    "14": 18.13,
    "32": 44.06,
    "43": 60.59,
    "4": 5.09,
    "44": 62.12,
    "23": 30.99,
    "7": 8.91,
    "55": 79.45,
    "16": 20.99,
    "36": 49.88,
    "1": 1.28,
    "75": 110.14,
    "49": 69.85
  },
  "35": {
    "61": 13.11,
    "82": 17.71,
    "31": 6.51,
    "27": 5.68,
    "78": 16.84,
    "72": 15.54,
    "5": 1.1,
    "26": 5.47,
    "3": 0.66,
    "46": 9.71,
    "59": 12.66,
    "20": 4.26,
    "11": 2.42,
    "66": 14.21,
    "30": 6.3,
    "17": 3.65,
    "65": 13.99,
    "24": 5.06,
    "40": 8.4,
    "41": 8.62,
    "81": 17.49,
    "28": 5.89,
    "12": 2.64,
    "74": 15.98,
    "51": 10.83,
    "45": 9.49,
    "18": 3.85,
    "10": 2.2,
    "79": 17.06,
    "34": 7.12,
    "58": 12.43,
    "71": 15.32,
    "62": 13.33,
    "38": 7.97,
    "60": 12.88,
    "54": 11.51,
    "22": 4.66,
    "9": 1.98,
    "6": 1.32,
    "53": 11.29,
    "37": 7.75,
    "21": 4.46,
    "69": 14.88,
    "56": 11.97,
    "25": 5.27,
    "47": 9.93,
    "57": 12.2,
    "83": 17.93,
    "67": 14.44,
    "63": 13.55,
    "80": 17.28,
    "2": 0.44,
    "8": 1.76,
    "84": 18.14,
    "76": 16.41,
    "68": 14.66,
    "77": 16.63,
    "15": 3.25,
    "13": 2.85,
    "73": 15.76,
    "35": 7.33,
    "48": 10.14,
    "64": 13.77,
    "33": 6.92,
    "39": 8.19,
    "19": 4.05,
    "42": 8.84,
    "52": 11.06,
    "29": 6.09,
    "50": 10.6,
    "70": 15.1,
    "14": 3.05,
    "32": 6.71,
    "43": 9.06,
    "4": 0.88,
    "44": 9.27,
    "23": 4.86,
    "7": 1.54,
    "55": 11.74,
    "16": 3.45,
    "36": 7.54,
    "1": 0.22,
    "75": 16.19,
    "49": 10.37
  },
  "48": {
    "61": 39.4,
    "82": 55.35,
    "31": 18.03,
    "27": 15.49,
    "78": 52.26,
    "72": 47.62,
    "5": 2.69,
    "26": 14.86,
    "3": 1.62,
    "46": 28.16,
    "59": 37.9,
    "20": 11.21,
    "11": 5.91,
    "66": 43.14,
    "30": 17.4,
    "17": 9.42,
    "65": 42.39,
    "24": 13.59,
    "40": 23.99,
    "41": 24.68,
    "81": 54.58,
    "28": 16.13,
    "12": 6.45,
    "74": 49.17,
    "51": 31.83,
    "45": 27.47,
    "18": 10.02,
    "10": 5.38,
    "79": 53.03,
    "34": 19.94,
    "58": 37.14,
    "71": 46.87,
    "62": 40.15,
    "38": 22.6,
    "60": 38.65,
    "54": 34.1,
    "22": 12.4,
    "9": 4.84,
    "6": 3.23,
    "53": 33.35,
    "37": 21.9,
    "21": 11.8,
    "69": 45.38,
    "56": 35.62,
    "25": 14.22,
    "47": 28.86,
    "57": 36.38,
    "83": 56.12,
    "67": 43.89,
    "63": 40.9,
    "80": 53.8,
    "2": 1.08,
    "8": 4.3,
    "84": 56.89,
    "76": 50.71,
    "68": 44.63,
    "77": 51.49,
    "15": 8.23,
    "13": 7.04,
    "73": 48.39,
    "35": 20.57,
    "48": 29.55,
    "64": 41.64,
    "33": 19.3,
    "39": 23.29,
    "19": 10.61,
    "42": 25.38,
    "52": 32.59,
    "29": 16.76,
    "50": 31.07,
    "70": 46.13,
    "14": 7.64,
    "32": 18.67,
    "43": 26.08,
    "4": 2.15,
    "44": 26.77,
    "23": 12.99,
    "7": 3.76,
    "55": 34.86,
    "16": 8.83,
    "36": 21.21,
    "1": 0.54,
    "75": 49.94,
    "49": 30.31
  },
  "33": {
    "61": 11.76,
    "82": 15.77,
    "31": 5.92,
    "27": 5.18,
    "78": 15.02,
    "72": 13.9,
    "5": 1.02,
    "26": 5.0,
    "3": 0.62,
    "46": 8.77,
    "59": 11.37,
    "20": 3.9,
    "11": 2.25,
    "66": 12.74,
    "30": 5.74,
    "17": 3.36,
    "65": 12.54,
    "24": 4.63,
    "40": 7.62,
    "41": 7.81,
    "81": 15.58,
    "28": 5.37,
    "12": 2.45,
    "74": 14.28,
    "51": 9.76,
    "45": 8.58,
    "18": 3.54,
    "10": 2.04,
    "79": 15.21,
    "34": 6.48,
    "58": 11.17,
    "71": 13.71,
    "62": 11.96,
    "38": 7.23,
    "60": 11.57,
    "54": 10.36,
    "22": 4.26,
    "9": 1.84,
    "6": 1.23,
    "53": 10.16,
    "37": 7.04,
    "21": 4.08,
    "69": 13.32,
    "56": 10.77,
    "25": 4.81,
    "47": 8.97,
    "57": 10.97,
    "83": 15.96,
    "67": 12.93,
    "63": 12.15,
    "80": 15.4,
    "2": 0.41,
    "8": 1.63,
    "84": 16.14,
    "76": 14.65,
    "68": 13.12,
    "77": 14.84,
    "15": 2.99,
    "13": 2.63,
    "73": 14.09,
    "35": 6.66,
    "48": 9.16,
    "64": 12.35,
    "33": 6.29,
    "39": 7.43,
    "19": 3.72,
    "42": 8.0,
    "52": 9.96,
    "29": 5.55,
    "50": 9.56,
    "70": 13.51,
    "14": 2.81,
    "32": 6.11,
    "43": 8.2,
    "4": 0.82,
    "44": 8.39,
    "23": 4.44,
    "7": 1.43,
    "55": 10.57,
    "16": 3.18,
    "36": 6.85,
    "1": 0.21,
    "75": 14.46,
    "49": 9.36
  },
  "39": {
    "61": 17.04,
    "82": 23.36,
    "31": 8.25,
    "27": 7.17,
    "78": 22.15,
    "72": 20.34,
    "5": 1.35,
    "26": 6.9,
    "3": 0.81,
    "46": 12.48,
    "59": 16.43,
    "20": 5.32,
    "11": 2.96,
    "66": 18.54,
    "30": 7.98,
    "17": 4.53,
    "65": 18.24,
    "24": 6.36,
    "40": 10.75,
    "41": 11.04,
    "81": 23.06,
    "28": 7.44,
    "12": 3.23,
    "74": 20.94,
    "51": 13.98,
    "45": 12.2,
    "18": 4.79,
    "10": 2.69,
    "79": 22.45,
    "34": 9.06,
    "58": 16.12,
    "71": 20.04,
    "62": 17.34,
    "38": 10.17,
    "60": 16.73,
    "54": 14.9,
    "22": 5.84,
    "9": 2.42,
    "6": 1.62,
    "53": 14.59,
    "37": 9.88,
    "21": 5.58,
    "69": 19.44,
    "56": 15.51,
    "25": 6.63,
    "47": 12.77,
    "57": 15.82,
    "83": 23.66,
    "67": 18.84,
    "63": 17.64,
    "80": 22.76,
    "2": 0.54,
    "8": 2.15,
    "84": 23.96,
    "76": 21.55,
    "68": 19.14,
    "77": 21.85,
    "15": 4.01,
    "13": 3.49,
    "73": 20.64,
    "35": 9.33,
    "48": 13.06,
    "64": 17.94,
    "33": 8.79,
    "39": 10.46,
    "19": 5.06,
    "42": 11.33,
    "52": 14.29,
    "29": 7.71,
    "50": 13.67,
    "70": 19.74,
    "14": 3.75,
    "32": 8.52,
    "43": 11.62,
    "4": 1.08,
    "44": 11.91,
    "23": 6.1,
    "7": 1.89,
    "55": 15.2,
    "16": 4.27,
    "36": 9.6,
    "1": 0.27,
    "75": 21.25,
    "49": 13.37
  },
  "19": {
    "61": 9.36,
    "82": 12.0,
    "31": 4.99,
    "27": 4.4,
    "78": 11.54,
    "72": 10.84,
    "5": 0.9,
    "26": 4.25,
    "3": 0.54,
    "46": 7.19,
    "59": 9.08,
    "20": 3.36,
    "11": 1.98,
    "66": 10.03,
    "30": 4.84,
    "17": 2.91,
    "65": 9.9,
    "24": 3.96,
    "40": 6.31,
    "41": 6.46,
    "81": 11.89,
    "28": 4.55,
    "12": 2.16,
    "74": 11.07,
    "51": 7.92,
    "45": 7.04,
    "18": 3.06,
    "10": 1.8,
    "79": 11.65,
    "34": 5.43,
    "58": 8.94,
    "71": 10.71,
    "62": 9.5,
    "38": 6.02,
    "60": 9.23,
    "54": 8.35,
    "22": 3.66,
    "9": 1.62,
    "6": 1.08,
    "53": 8.21,
    "37": 5.87,
    "21": 3.51,
    "69": 10.44,
    "56": 8.64,
    "25": 4.1,
    "47": 7.33,
    "57": 8.79,
    "83": 12.12,
    "67": 10.17,
    "63": 9.63,
    "80": 11.77,
    "2": 0.36,
    "8": 1.44,
    "84": 12.24,
    "76": 11.31,
    "68": 10.3,
    "77": 11.42,
    "15": 2.61,
    "13": 2.31,
    "73": 10.96,
    "35": 5.58,
    "48": 7.48,
    "64": 9.76,
    "33": 5.28,
    "39": 6.17,
    "19": 3.21,
    "42": 6.6,
    "52": 8.06,
    "29": 4.69,
    "50": 7.77,
    "70": 10.57,
    "14": 2.46,
    "32": 5.14,
    "43": 6.75,
    "4": 0.72,
    "44": 6.9,
    "23": 3.81,
    "7": 1.26,
    "55": 8.5,
    "16": 2.76,
    "36": 5.73,
    "1": 0.18,
    "75": 11.19,
    "49": 7.63
  },
  "42": {
    "61": 21.64,
    "82": 30.1,
    "31": 10.26,
    "27": 8.88,
    "78": 28.46,
    "72": 26.0,
    "5": 1.62,
    "26": 8.54,
    "3": 0.98,
    "46": 15.69,
    "59": 20.84,
    "20": 6.53,
    "11": 3.57,
    "66": 23.62,
    "30": 9.91,
    "17": 5.54,
    "65": 23.22,
    "24": 7.85,
    "40": 13.47,
    "41": 13.84,
    "81": 29.69,
    "28": 9.22,
    "12": 3.89,
    "74": 26.82,
    "51": 17.64,
    "45": 15.32,
    "18": 5.87,
    "10": 3.24,
    "79": 28.87,
    "34": 11.29,
    "58": 20.44,
    "71": 25.6,
    "62": 22.04,
    "38": 12.72,
    "60": 21.24,
    "54": 18.84,
    "22": 7.19,
    "9": 2.92,
    "6": 1.95,
    "53": 18.44,
    "37": 12.35,
    "21": 6.86,
    "69": 24.81,
    "56": 19.64,
    "25": 8.19,
    "47": 16.06,
    "57": 20.04,
    "83": 30.51,
    "67": 24.02,
    "63": 22.43,
    "80": 29.28,
    "2": 0.65,
    "8": 2.59,
    "84": 30.92,
    "76": 27.64,
    "68": 24.41,
    "77": 28.05,
    "15": 4.88,
    "13": 4.22,
    "73": 26.41,
    "35": 11.64,
    "48": 16.43,
    "64": 22.83,
    "33": 10.95,
    "39": 13.09,
    "19": 6.2,
    "42": 14.21,
    "52": 18.04,
    "29": 9.57,
    "50": 17.23,
    "70": 25.2,
    "14": 4.55,
    "32": 10.6,
    "43": 14.58,
    "4": 1.3,
    "44": 14.95,
    "23": 7.52,
    "7": 2.27,
    "55": 19.24,
    "16": 5.21,
    "36": 11.98,
    "1": 0.33,
    "75": 27.23,
    "49": 16.83
  },
  "52": {
    "61": 59.25,
    "82": 81.78,
    "31": 27.54,
    "27": 23.68,
    "78": 77.46,
    "72": 70.98,
    "5": 4.06,
    "26": 22.72,
    "3": 2.44,
    "46": 42.77,
    "59": 57.07,
    "20": 17.1,
    "11": 8.93,
    "66": 64.58,
    "30": 26.58,
    "17": 14.34,
    "65": 63.51,
    "24": 20.78,
    "40": 36.53,
    "41": 37.57,
    "81": 80.7,
    "28": 24.65,
    "12": 9.74,
    "74": 73.14,
    "51": 48.19,
    "45": 41.73,
    "18": 15.26,
    "10": 8.12,
    "79": 78.54,
    "34": 30.44,
    "58": 55.96,
    "71": 69.91,
    "62": 60.31,
    "38": 34.45,
    "60": 58.18,
    "54": 51.52,
    "22": 18.94,
    "9": 7.31,
    "6": 4.87,
    "53": 50.41,
    "37": 33.41,
    "21": 18.02,
    "69": 67.78,
    "56": 53.74,
    "25": 21.75,
    "47": 43.81,
    "57": 54.85,
    "83": 82.86,
    "67": 65.65,
    "63": 61.38,
    "80": 79.62,
    "2": 1.63,
    "8": 6.5,
    "84": 83.94,
    "76": 75.3,
    "68": 66.71,
    "77": 76.38,
    "15": 12.5,
    "13": 10.66,
    "73": 72.06,
    "35": 31.41,
    "48": 44.85,
    "64": 62.45,
    "33": 29.48,
    "39": 35.49,
    "19": 16.18,
    "42": 38.61,
    "52": 49.3,
    "29": 25.61,
    "50": 47.08,
    "70": 68.85,
    "14": 11.58,
    "32": 28.51,
    "43": 39.65,
    "4": 3.25,
    "44": 40.69,
    "23": 19.86,
    "7": 5.69,
    "55": 52.63,
    "16": 13.42,
    "36": 32.37,
    "1": 0.82,
    "75": 74.22,
    "49": 45.97
  },
  "29": {
    "61": 10.08,
    "82": 13.28,
    "31": 5.22,
    "27": 4.6,
    "78": 12.7,
    "72": 11.82,
    "5": 0.93,
    "26": 4.44,
    "3": 0.56,
    "46": 7.63,
    "59": 9.75,
    "20": 3.5,
    "11": 2.04,
    "66": 10.87,
    "30": 5.07,
    "17": 3.02,
    "65": 10.71,
    "24": 4.13,
    "40": 6.65,
    "41": 6.82,
    "81": 13.13,
    "28": 4.75,
    "12": 2.23,
    "74": 12.11,
    "51": 8.45,
    "45": 7.47,
    "18": 3.18,
    "10": 1.86,
    "79": 12.84,
    "34": 5.69,
    "58": 9.59,
    "71": 11.67,
    "62": 10.23,
    "38": 6.33,
    "60": 9.92,
    "54": 8.94,
    "22": 3.81,
    "9": 1.67,
    "6": 1.12,
    "53": 8.77,
    "37": 6.16,
    "21": 3.66,
    "69": 11.35,
    "56": 9.26,
    "25": 4.29,
    "47": 7.79,
    "57": 9.43,
    "83": 13.42,
    "67": 11.03,
    "63": 10.39,
    "80": 12.99,
    "2": 0.38,
    "8": 1.49,
    "84": 13.57,
    "76": 12.4,
    "68": 11.19,
    "77": 12.55,
    "15": 2.71,
    "13": 2.39,
    "73": 11.97,
    "35": 5.85,
    "48": 7.96,
    "64": 10.55,
    "33": 5.53,
    "39": 6.49,
    "19": 3.34,
    "42": 6.98,
    "52": 8.61,
    "29": 4.91,
    "50": 8.28,
    "70": 11.51,
    "14": 2.55,
    "32": 5.38,
    "43": 7.14,
    "4": 0.75,
    "44": 7.31,
    "23": 3.97,
    "7": 1.3,
    "55": 9.1,
    "16": 2.86,
    "36": 6.0,
    "1": 0.19,
    "75": 12.26,
    "49": 8.12
  },
  "50": {
    "61": 48.62,
    "82": 67.78,
    "31": 22.36,
    "27": 19.2,
    "78": 64.11,
    "72": 58.6,
    "5": 3.3,
    "26": 18.42,
    "3": 1.98,
    "46": 34.89,
    "59": 46.79,
    "20": 13.87,
    "11": 7.26,
    "66": 53.16,
    "30": 21.57,
    "17": 11.64,
    "65": 52.25,
    "24": 16.84,
    "40": 29.74,
    "41": 30.59,
    "81": 66.86,
    "28": 19.99,
    "12": 7.92,
    "74": 60.44,
    "51": 39.39,
    "45": 34.03,
    "18": 12.38,
    "10": 6.6,
    "79": 65.03,
    "34": 24.72,
    "58": 45.86,
    "71": 57.69,
    "62": 49.53,
    "38": 28.02,
    "60": 47.71,
    "54": 42.16,
    "22": 15.35,
    "9": 5.94,
    "6": 3.96,
    "53": 41.24,
    "37": 27.16,
    "21": 14.61,
    "69": 55.88,
    "56": 44.01,
    "25": 17.63,
    "47": 35.75,
    "57": 44.94,
    "83": 68.7,
    "67": 54.06,
    "63": 50.43,
    "80": 65.95,
    "2": 1.32,
    "8": 5.28,
    "84": 69.62,
    "76": 62.27,
    "68": 54.97,
    "77": 63.19,
    "15": 10.15,
    "13": 8.66,
    "73": 59.52,
    "35": 25.51,
    "48": 36.61,
    "64": 51.34,
    "33": 23.93,
    "39": 28.88,
    "19": 13.12,
    "42": 31.45,
    "52": 40.31,
    "29": 20.78,
    "50": 38.46,
    "70": 56.79,
    "14": 9.41,
    "32": 23.15,
    "43": 32.31,
    "4": 2.64,
    "44": 33.17,
    "23": 16.1,
    "7": 4.62,
    "55": 43.09,
    "16": 10.89,
    "36": 26.3,
    "1": 0.66,
    "75": 61.35,
    "49": 37.54
  },
  "32": {
    "61": 11.23,
    "82": 14.99,
    "31": 5.7,
    "27": 5.0,
    "78": 14.29,
    "72": 13.24,
    "5": 0.99,
    "26": 4.82,
    "3": 0.6,
    "46": 8.41,
    "59": 10.85,
    "20": 3.77,
    "11": 2.18,
    "66": 12.14,
    "30": 5.52,
    "17": 3.25,
    "65": 11.96,
    "24": 4.47,
    "40": 7.31,
    "41": 7.49,
    "81": 14.82,
    "28": 5.17,
    "12": 2.37,
    "74": 13.59,
    "51": 9.34,
    "45": 8.22,
    "18": 3.42,
    "10": 1.98,
    "79": 14.47,
    "34": 6.23,
    "58": 10.66,
    "71": 13.06,
    "62": 11.41,
    "38": 6.94,
    "60": 11.04,
    "54": 9.91,
    "22": 4.12,
    "9": 1.78,
    "6": 1.19,
    "53": 9.72,
    "37": 6.76,
    "21": 3.94,
    "69": 12.69,
    "56": 10.29,
    "25": 4.64,
    "47": 8.59,
    "57": 10.48,
    "83": 15.17,
    "67": 12.33,
    "63": 11.59,
    "80": 14.64,
    "2": 0.4,
    "8": 1.58,
    "84": 15.34,
    "76": 13.94,
    "68": 12.51,
    "77": 14.12,
    "15": 2.9,
    "13": 2.55,
    "73": 13.42,
    "35": 6.4,
    "48": 8.77,
    "64": 11.78,
    "33": 6.05,
    "39": 7.13,
    "19": 3.6,
    "42": 7.68,
    "52": 9.53,
    "29": 5.35,
    "50": 9.15,
    "70": 12.88,
    "14": 2.72,
    "32": 5.88,
    "43": 7.86,
    "4": 0.79,
    "44": 8.04,
    "23": 4.29,
    "7": 1.39,
    "55": 10.1,
    "16": 3.07,
    "36": 6.58,
    "1": 0.2,
    "75": 13.77,
    "49": 8.96
  },
  "43": {
    "61": 23.66,
    "82": 33.07,
    "31": 11.12,
    "27": 9.61,
    "78": 31.24,
    "72": 28.5,
    "5": 1.74,
    "26": 9.23,
    "3": 1.05,
    "46": 17.09,
    "59": 22.78,
    "20": 7.04,
    "11": 3.83,
    "66": 25.86,
    "30": 10.74,
    "17": 5.97,
    "65": 25.42,
    "24": 8.47,
    "40": 14.64,
    "41": 15.05,
    "81": 32.61,
    "28": 9.98,
    "12": 4.17,
    "74": 29.41,
    "51": 19.23,
    "45": 16.68,
    "18": 6.32,
    "10": 3.48,
    "79": 31.69,
    "34": 12.25,
    "58": 22.34,
    "71": 28.06,
    "62": 24.1,
    "38": 13.82,
    "60": 23.22,
    "54": 20.56,
    "22": 7.76,
    "9": 3.13,
    "6": 2.09,
    "53": 20.12,
    "37": 13.41,
    "21": 7.4,
    "69": 27.18,
    "56": 21.45,
    "25": 8.85,
    "47": 17.49,
    "57": 21.89,
    "83": 33.52,
    "67": 26.3,
    "63": 24.54,
    "80": 32.15,
    "2": 0.7,
    "8": 2.78,
    "84": 33.98,
    "76": 30.32,
    "68": 26.74,
    "77": 30.78,
    "15": 5.25,
    "13": 4.53,
    "73": 28.95,
    "35": 12.63,
    "48": 17.9,
    "64": 24.98,
    "33": 11.87,
    "39": 14.23,
    "19": 6.68,
    "42": 15.45,
    "52": 19.68,
    "29": 10.36,
    "50": 18.79,
    "70": 27.62,
    "14": 4.89,
    "32": 11.5,
    "43": 15.86,
    "4": 1.39,
    "44": 16.27,
    "23": 8.12,
    "7": 2.44,
    "55": 21.01,
    "16": 5.61,
    "36": 13.01,
    "1": 0.35,
    "75": 29.87,
    "49": 18.35
  },
  "44": {
    "61": 26.01,
    "82": 36.47,
    "31": 12.13,
    "27": 10.47,
    "78": 34.43,
    "72": 31.38,
    "5": 1.88,
    "26": 10.06,
    "3": 1.13,
    "46": 18.71,
    "59": 25.03,
    "20": 7.65,
    "11": 4.13,
    "66": 28.45,
    "30": 11.72,
    "17": 6.47,
    "65": 27.96,
    "24": 9.23,
    "40": 16.01,
    "41": 16.46,
    "81": 35.96,
    "28": 10.89,
    "12": 4.5,
    "74": 32.4,
    "51": 21.09,
    "45": 18.26,
    "18": 6.87,
    "10": 3.75,
    "79": 34.94,
    "34": 13.38,
    "58": 24.54,
    "71": 30.89,
    "62": 26.5,
    "38": 15.11,
    "60": 25.52,
    "54": 22.57,
    "22": 8.44,
    "9": 3.38,
    "6": 2.25,
    "53": 22.07,
    "37": 14.66,
    "21": 8.05,
    "69": 29.91,
    "56": 23.55,
    "25": 9.64,
    "47": 19.16,
    "57": 24.04,
    "83": 36.98,
    "67": 28.94,
    "63": 26.98,
    "80": 35.45,
    "2": 0.75,
    "8": 3.0,
    "84": 37.49,
    "76": 33.41,
    "68": 29.42,
    "77": 33.92,
    "15": 5.69,
    "13": 4.9,
    "73": 31.89,
    "35": 13.79,
    "48": 19.61,
    "64": 27.47,
    "33": 12.96,
    "39": 15.56,
    "19": 7.26,
    "42": 16.91,
    "52": 21.58,
    "29": 11.3,
    "50": 20.6,
    "70": 30.4,
    "14": 5.29,
    "32": 12.55,
    "43": 17.36,
    "4": 1.5,
    "44": 17.81,
    "23": 8.83,
    "7": 2.63,
    "55": 23.06,
    "16": 6.08,
    "36": 14.2,
    "1": 0.38,
    "75": 32.9,
    "49": 20.1
  },
  "23": {
    "61": 9.41,
    "82": 12.1,
    "31": 5.05,
    "27": 4.46,
    "78": 11.63,
    "72": 10.92,
    "5": 0.92,
    "26": 4.31,
    "3": 0.55,
    "46": 7.26,
    "59": 9.13,
    "20": 3.41,
    "11": 2.02,
    "66": 10.09,
    "30": 4.9,
    "17": 2.96,
    "65": 9.96,
    "24": 4.01,
    "40": 6.38,
    "41": 6.53,
    "81": 11.98,
    "28": 4.61,
    "12": 2.2,
    "74": 11.15,
    "51": 7.98,
    "45": 7.11,
    "18": 3.11,
    "10": 1.83,
    "79": 11.75,
    "34": 5.5,
    "58": 8.99,
    "71": 10.78,
    "62": 9.55,
    "38": 6.09,
    "60": 9.27,
    "54": 8.41,
    "22": 3.71,
    "9": 1.65,
    "6": 1.1,
    "53": 8.27,
    "37": 5.94,
    "21": 3.56,
    "69": 10.51,
    "56": 8.7,
    "25": 4.16,
    "47": 7.41,
    "57": 8.84,
    "83": 12.22,
    "67": 10.23,
    "63": 9.68,
    "80": 11.86,
    "2": 0.37,
    "8": 1.47,
    "84": 12.34,
    "76": 11.39,
    "68": 10.37,
    "77": 11.51,
    "15": 2.65,
    "13": 2.35,
    "73": 11.04,
    "35": 5.65,
    "48": 7.55,
    "64": 9.82,
    "33": 5.35,
    "39": 6.23,
    "19": 3.26,
    "42": 6.67,
    "52": 8.13,
    "29": 4.76,
    "50": 7.84,
    "70": 10.64,
    "14": 2.5,
    "32": 5.2,
    "43": 6.82,
    "4": 0.74,
    "44": 6.97,
    "23": 3.86,
    "7": 1.29,
    "55": 8.56,
    "16": 2.8,
    "36": 5.79,
    "1": 0.19,
    "75": 11.27,
    "49": 7.7
  },
  "55": {
    "61": 76.61,
    "82": 104.42,
    "31": 36.35,
    "27": 31.33,
    "78": 99.11,
    "72": 91.14,
    "5": 5.4,
    "26": 30.07,
    "3": 3.24,
    "46": 55.89,
    "59": 73.89,
    "20": 22.69,
    "11": 11.87,
    "66": 83.22,
    "30": 35.09,
    "17": 19.04,
    "65": 81.9,
    "24": 27.57,
    "40": 47.93,
    "41": 49.25,
    "81": 103.1,
    "28": 32.58,
    "12": 12.95,
    "74": 93.8,
    "51": 62.73,
    "45": 54.56,
    "18": 20.26,
    "10": 10.79,
    "79": 100.44,
    "34": 40.11,
    "58": 72.5,
    "71": 89.82,
    "62": 77.93,
    "38": 45.27,
    "60": 75.29,
    "54": 66.91,
    "22": 25.13,
    "9": 9.71,
    "6": 6.48,
    "53": 65.52,
    "37": 43.95,
    "21": 23.91,
    "69": 87.18,
    "56": 69.71,
    "25": 28.82,
    "47": 57.21,
    "57": 71.1,
    "83": 105.75,
    "67": 84.54,
    "63": 79.25,
    "80": 101.77,
    "2": 2.16,
    "8": 8.63,
    "84": 107.08,
    "76": 96.46,
    "68": 85.86,
    "77": 97.78,
    "15": 16.6,
    "13": 14.17,
    "73": 92.47,
    "35": 41.36,
    "48": 58.54,
    "64": 80.57,
    "33": 38.86,
    "39": 46.6,
    "19": 21.48,
    "42": 50.58,
    "52": 64.12,
    "29": 33.84,
    "50": 61.33,
    "70": 88.5,
    "14": 15.39,
    "32": 37.6,
    "43": 51.91,
    "4": 4.32,
    "44": 53.23,
    "23": 26.35,
    "7": 7.56,
    "55": 68.31,
    "16": 17.82,
    "36": 42.62,
    "1": 1.08,
    "75": 95.13,
    "49": 59.94
  },
  "36": {
    "61": 13.9,
    "82": 18.87,
    "31": 6.86,
    "27": 5.98,
    "78": 17.93,
    "72": 16.52,
    "5": 1.15,
    "26": 5.76,
    "3": 0.69,
    "46": 10.28,
    "59": 13.42,
    "20": 4.46,
    "11": 2.53,
    "66": 15.09,
    "30": 6.64,
    "17": 3.82,
    "65": 14.85,
    "24": 5.31,
    "40": 8.89,
    "41": 9.12,
    "81": 18.63,
    "28": 6.2,
    "12": 2.76,
    "74": 16.99,
    "51": 11.48,
    "45": 10.05,
    "18": 4.04,
    "10": 2.3,
    "79": 18.16,
    "34": 7.52,
    "58": 13.18,
    "71": 16.28,
    "62": 14.14,
    "38": 8.43,
    "60": 13.67,
    "54": 12.21,
    "22": 4.89,
    "9": 2.07,
    "6": 1.38,
    "53": 11.96,
    "37": 8.2,
    "21": 4.67,
    "69": 15.8,
    "56": 12.69,
    "25": 5.53,
    "47": 10.51,
    "57": 12.94,
    "83": 19.1,
    "67": 15.33,
    "63": 14.38,
    "80": 18.4,
    "2": 0.46,
    "8": 1.84,
    "84": 19.34,
    "76": 17.46,
    "68": 15.57,
    "77": 17.69,
    "15": 3.4,
    "13": 2.97,
    "73": 16.75,
    "35": 7.75,
    "48": 10.74,
    "64": 14.62,
    "33": 7.3,
    "39": 8.66,
    "19": 4.25,
    "42": 9.36,
    "52": 11.72,
    "29": 6.42,
    "50": 11.23,
    "70": 16.04,
    "14": 3.19,
    "32": 7.08,
    "43": 9.59,
    "4": 0.92,
    "44": 9.82,
    "23": 5.1,
    "7": 1.61,
    "55": 12.45,
    "16": 3.61,
    "36": 7.97,
    "1": 0.23,
    "75": 17.22,
    "49": 10.99
  },
  "49": {
    "61": 43.81,
    "82": 61.35,
    "31": 20.09,
    "27": 17.25,
    "78": 57.95,
    "72": 52.84,
    "5": 2.98,
    "26": 16.54,
    "3": 1.79,
    "46": 31.37,
    "59": 42.15,
    "20": 12.46,
    "11": 6.55,
    "66": 47.92,
    "30": 19.38,
    "17": 10.47,
    "65": 47.1,
    "24": 15.12,
    "40": 26.73,
    "41": 27.5,
    "81": 60.5,
    "28": 17.96,
    "12": 7.14,
    "74": 54.54,
    "51": 35.44,
    "45": 30.6,
    "18": 11.13,
    "10": 5.95,
    "79": 58.8,
    "34": 22.21,
    "58": 41.31,
    "71": 52.02,
    "62": 44.63,
    "38": 25.18,
    "60": 42.99,
    "54": 37.96,
    "22": 13.79,
    "9": 5.36,
    "6": 3.57,
    "53": 37.12,
    "37": 24.4,
    "21": 13.13,
    "69": 50.38,
    "56": 39.64,
    "25": 15.83,
    "47": 32.15,
    "57": 40.48,
    "83": 62.2,
    "67": 48.74,
    "63": 45.45,
    "80": 59.65,
    "2": 1.19,
    "8": 4.76,
    "84": 63.06,
    "76": 56.24,
    "68": 49.56,
    "77": 57.1,
    "15": 9.14,
    "13": 7.81,
    "73": 53.69,
    "35": 22.92,
    "48": 32.92,
    "64": 46.27,
    "33": 21.5,
    "39": 25.95,
    "19": 11.8,
    "42": 28.28,
    "52": 36.28,
    "29": 18.67,
    "50": 34.6,
    "70": 51.2,
    "14": 8.47,
    "32": 20.79,
    "43": 29.05,
    "4": 2.38,
    "44": 29.82,
    "23": 14.46,
    "7": 4.17,
    "55": 38.8,
    "16": 9.8,
    "36": 23.63,
    "1": 0.6,
    "75": 55.39,
    "49": 33.76
  }
}
"""

  # Load premium slab JSON and build lookup %{age :: integer => %{tenure :: integer => rate :: float}}
  load_premium_slab = fn ->
    txt = premium_slab_json
    case Jason.decode(txt) do
      {:ok, data} ->
        to_int = fn
          x when is_integer(x) -> x
          x when is_float(x) -> trunc(x)
          x when is_binary(x) ->
            x
            |> String.replace(~r/[^0-9\-]/, "")
            |> case do
              "" -> nil
              s -> try do String.to_integer(s) rescue _ -> nil end
            end
          _ -> nil
        end

        to_float = fn
          x when is_number(x) -> x * 1.0
          x when is_binary(x) ->
            x
            |> String.replace(~r/[^0-9.\-]/, "")
            |> case do
              "" -> 0.0
              s -> try do String.to_float(s) rescue _ -> 0.0 end
            end
          _ -> 0.0
        end

        build_by_age = fn by_age_map ->
          Enum.reduce(by_age_map, %{}, fn {age_k, tenure_map}, acc ->
            case to_int.(age_k) do
              nil -> acc
              age_i ->
                inner =
                  Enum.reduce(tenure_map || %{}, %{}, fn {ten_k, rate_v}, m ->
                    case to_int.(ten_k) do
                      nil -> m
                      ten_i -> Map.put(m, ten_i, to_float.(rate_v))
                    end
                  end)
                Map.put(acc, age_i, inner)
            end
          end)
        end

        cond do
          is_list(data) ->
            # Expect list of %{"age" => a, "tenure" => t, "rate" => r}
            Enum.reduce(data, %{}, fn row, acc ->
              age_i = to_int.(Map.get(row, "age"))
              ten_i = to_int.(Map.get(row, "tenure"))
              rate_f = to_float.(Map.get(row, "rate"))
              if is_nil(age_i) or is_nil(ten_i) do
                acc
              else
                inner = Map.get(acc, age_i, %{})
                Map.put(acc, age_i, Map.put(inner, ten_i, rate_f))
              end
            end)

          is_map(data) and Map.has_key?(data, "by_age") ->
            build_by_age.(Map.get(data, "by_age") || %{})

          is_map(data) and Map.has_key?(data, "by_tenure") ->
            # Transpose tenure->age into age->tenure
            by_tenure = Map.get(data, "by_tenure") || %{}
            Enum.reduce(by_tenure, %{}, fn {ten_k, age_map}, acc ->
              ten_i = to_int.(ten_k)
              Enum.reduce(age_map || %{}, acc, fn {age_k, rate_v}, acc2 ->
                case {to_int.(age_k), ten_i} do
                  {nil, _} -> acc2
                  {_age_i, nil} -> acc2
                  {age_i, ten_i2} ->
                    inner = Map.get(acc2, age_i, %{})
                    Map.put(acc2, age_i, Map.put(inner, ten_i2, to_float.(rate_v)))
                end
              end)
            end)

          is_map(data) ->
            # Assume already age -> tenure -> rate
            build_by_age.(data)

          true ->
            %{}
        end

      _ ->
        %{}
    end
  end

  premium_slab_index = load_premium_slab.()

  get_premium_rate = fn a, t ->
    age_i = if is_number(a), do: trunc(a), else: 0
    tenure_i = if is_number(t), do: trunc(Float.round(t * 1.0)), else: 0
    case Map.get(premium_slab_index, age_i) do
      %{} = m -> Map.get(m, tenure_i, 0.0)
      _ -> 0.0
    end
  end

  # Compute insurance using premium rate from slab (per 1000 of loan amount)
  compute_insurance = fn ->
    rate_from_slab =
      if manual_premium_rate > 0 do
        manual_premium_rate
      else
        get_premium_rate.(age, tenure_months_apr)
      end
    premium = (rate_from_slab * loan_amount_apr) / 1000.0
    %{premium: premium, rate: rate_from_slab, age: age, tenure: tenure_months_apr}
  end

  ins = compute_insurance.()
  insurance_base = ins.premium
  insurance_gst = insurance_base * 0.18
  insurance_amount = insurance_base + insurance_gst
  insurance_rate = ins.rate

  sanction_amount = loan_amount_apr

  # PF with GST
  processing_fee_base = parse_number.(Map.get(loan_req_udf, "Processing Fee Percentage", 0))
  pf_total = ((processing_fee_base + (processing_fee_base * 0.18)) * sanction_amount) / 100.0
  pf1_with_gst = 0.25 * pf_total
  pf2_with_gst = 0.75 * pf_total

  # Round-to-nearest whole for money fields
  sanction_amount_r = round(sanction_amount)
  pf1_with_gst_r = round(pf1_with_gst)
  pf2_with_gst_r = round(pf2_with_gst)
  pf_total_r = round(pf_total)
  insurance_amount_r = round(insurance_amount)
  monthly_emi_r = round(monthly_emi)

  # Net disbursed (rounded)
  net_disbursed_r = max(sanction_amount_r - (pf_total_r + insurance_amount_r), 0)

  # APR solve (bisection)
  solve_rate = fn n, pmt, pv ->
    cond do
      n <= 0 or pmt <= 0 or pv <= 0 -> 0.0
      true ->
        f = fn r -> if r == 0.0, do: pv - pmt * n, else: pv - pmt * (1.0 - :math.pow(1.0 + r, -n)) / r end
        {lo, hi, itr, eps} = {0.0, 0.10, 80, 1.0e-10}
        initial = f.(0.0000001)
        sign = if initial >= 0, do: 1, else: -1
        {r_lo, r_hi} =
          Enum.reduce_while(1..itr, {lo, hi}, fn _, {a, b} ->
            mid = (a + b) / 2.0
            v = f.(mid) * sign
            cond do
              abs(v) < eps or abs(b - a) < eps -> {:halt, {a, b}}
              v > 0 -> {:cont, {mid, b}}
              true -> {:cont, {a, mid}}
            end
          end)
        (r_lo + r_hi) / 2.0
    end
  end

  apr_monthly = solve_rate.(round(tenure_months_apr), monthly_emi_r, net_disbursed_r * 1.0)
  apr_pct = Float.round(apr_monthly * 1200.0, 2)

  apr_rows = [
    ["Sanction Amount", sanction_amount_r],
    ["Processing Fee (0.75%)", pf1_with_gst_r],
    ["Monitoring Fee (2.25%)", pf2_with_gst_r],
    ["Processing Fee Total (PF + GST + 283)", pf_total_r + 283.0],
    ["Insurance Premium", insurance_amount_r],
    ["Premium Rate", Float.round(insurance_rate * 1.0, 2)],
    ["Net Disbursement Amount", net_disbursed_r],
    ["ROI % (Annual)", Float.round(roi_annual_apr * 1.0, 2)],
    ["APR %", apr_pct],
    ["Loan Tenure (months)", to_string(round(tenure_months_apr))],
    ["EMI", monthly_emi_r],
    ["Age", to_string(ins.age)],
    ["Loan Amount", round(loan_amount_apr)]
  ]

  # Safe call to summary function (provided by low-code platform runtime)
  # Wrapped in try/rescue to prevent crashes if function is not available
  apr_details_table =
    try do
      table("APR - DETAILS", :table, [["Metric", "Value"] | apr_rows])
    rescue
      _ -> nil
    end

  {info, apr_details_table}
end

{info, apr_details_table} = apr_details.(info)

# ================================================================
# Loan Details (Grouped Section)
# ================================================================

loan_details_tables =
  [loan_requirement_table, ltv_assessment_table, collateral_norms_table, apr_details_table]
  |> Enum.filter(&(!is_nil(&1)))

loan_details_tables_final =
  if length(loan_details_tables) > 0 do
    loan_details_tables
  else
    [table("Loan Details", :table, [summary_title | [["No loan details available", "—", ["badge-info", "N/A"], "Please add loan requirement and sanction details", "Loan Details Section"]]])]
  end

info = section(info, "Loan Details", :section, loan_details_tables_final)

info

# Run APR - DETAILS at this stage (inlined logic)
#
# Note: This script previously had two copies of APR computation/output. Keeping only the
# first APR - DETAILS output above and removing the duplicate block below.
#
# apr_details = fn info ->
# (disabled duplicate APR block)
if false do
  return_amount = fn %{amount: val} -> val/100 end

  calculate_emi = fn amount, annual_rate, tenure_m ->
    m = annual_rate / 1200
    if m == 0 or tenure_m in [nil, 0], do: 0.0,
      else: amount * m * :math.pow(1 + m, tenure_m) / (:math.pow(1 + m, tenure_m) - 1)
  end

  udf = fn data -> Map.get(data || %{}, :udfd, %{}) || %{} end

  parse_number =
    fn
      x when is_number(x) -> x
      x when is_binary(x) ->
        x
        |> String.replace(~r/[^0-9.]/, "")
        |> case do
          "" -> 0.0
          s -> try do String.to_float(s) rescue _ -> 0.0 end
        end
      %{} = m -> try do return_amount.(m) rescue _ -> 0.0 end
      _ -> 0.0
    end

  # Inputs
  loan_req = info.application.loan_requirement || %{}
  loan_amount = return_amount.(Map.get(loan_req, :applied_loan_amount, %{amount: 0}))
  tenure_months = parse_number.(Map.get(loan_req, :applied_loan_tenure, 0))
  roi_annual = parse_number.(Map.get(loan_req, :applied_loan_interest, 0))
  monthly_emi = calculate_emi.(loan_amount, roi_annual, tenure_months)

  # Manual Premium Rate (UDF) overrides slab if present (>0)
  sd_map = udf.(info.application.sanction_details)
  manual_premium_rate = parse_number.(Map.get(sd_map, "Premium Rate", 0))

  # APR inputs should come from sanction_details (fallback to loan_requirement if missing)
  get_sd_number =
    fn keys ->
      Enum.find_value(keys, 0.0, fn k ->
        v = parse_number.(Map.get(sd_map, k, 0))
        if v > 0, do: v, else: nil
      end) || 0.0
    end

  sd_loan_amount   = get_sd_number.(["Sanction Amount", "Loan Amount", "Loan amout", "Sanction amount"])
  sd_roi_annual    = get_sd_number.(["ROI % (Annual)", "ROI (Annual)", "ROI", "Interest Rate"])
  sd_tenure_months = get_sd_number.(["Loan Tenure (months)", "Tenure (months)", "Tenure", "loan tenure"])

  loan_amount_apr = if sd_loan_amount > 0, do: sd_loan_amount, else: loan_amount
  roi_annual_apr = if sd_roi_annual > 0, do: sd_roi_annual, else: roi_annual
  tenure_months_apr = if sd_tenure_months > 0, do: sd_tenure_months, else: tenure_months

  # Age
  applicant = Enum.find(info.application.sole_proprietorships || [], &(&1.applicant_type == "Applicant")) || %{}
  age = case Map.get(applicant, :dob, nil) do nil -> 0; d -> floor(Date.diff(Date.utc_today(), d) / 365) end

  # Premium slab JSON (embedded data from CSV)
  premium_slab_json = """
{
  "31": {
    "61": 10.77,
    "82": 14.33,
    "31": 5.51,
    "27": 4.83,
    "78": 13.67,
    "72": 12.68,
    "5": 0.97,
    "26": 4.66,
    "3": 0.58,
    "46": 8.09,
    "59": 10.42,
    "20": 3.65,
    "11": 2.13,
    "66": 11.64,
    "30": 5.34,
    "17": 3.15,
    "65": 11.47,
    "24": 4.32,
    "40": 7.05,
    "41": 7.22,
    "81": 14.16,
    "28": 5.0,
    "12": 2.32,
    "74": 13.01,
    "51": 8.98,
    "45": 7.91,
    "18": 3.32,
    "10": 1.93,
    "79": 13.83,
    "34": 6.02,
    "58": 10.24,
    "71": 12.51,
    "62": 10.94,
    "38": 6.7,
    "60": 10.6,
    "54": 9.52,
    "22": 3.99,
    "9": 1.74,
    "6": 1.16,
    "53": 9.34,
    "37": 6.53,
    "21": 3.82,
    "69": 12.16,
    "56": 9.88,
    "25": 4.49,
    "47": 8.26,
    "57": 10.06,
    "83": 14.49,
    "67": 11.81,
    "63": 11.12,
    "80": 14.0,
    "2": 0.39,
    "8": 1.55,
    "84": 14.66,
    "76": 13.34,
    "68": 11.99,
    "77": 13.5,
    "15": 2.82,
    "13": 2.49,
    "73": 12.85,
    "35": 6.19,
    "48": 8.43,
    "64": 11.29,
    "33": 5.85,
    "39": 6.87,
    "19": 3.49,
    "42": 7.39,
    "52": 9.16,
    "29": 5.17,
    "50": 8.8,
    "70": 12.33,
    "14": 2.65,
    "32": 5.68,
    "43": 7.57,
    "4": 0.78,
    "44": 7.74,
    "23": 4.16,
    "7": 1.36,
    "55": 9.7,
    "16": 2.99,
    "36": 6.35,
    "1": 0.2,
    "75": 13.18,
    "49": 8.62
  },
  "27": {
    "61": 9.66,
    "82": 12.61,
    "31": 5.09,
    "27": 4.48,
    "78": 12.07,
    "72": 11.26,
    "5": 0.92,
    "26": 4.33,
    "3": 0.55,
    "46": 7.37,
    "59": 9.37,
    "20": 3.42,
    "11": 2.02,
    "66": 10.39,
    "30": 4.94,
    "17": 2.96,
    "65": 10.24,
    "24": 4.03,
    "40": 6.45,
    "41": 6.6,
    "81": 12.47,
    "28": 4.63,
    "12": 2.2,
    "74": 11.53,
    "51": 8.14,
    "45": 7.22,
    "18": 3.12,
    "10": 1.83,
    "79": 12.2,
    "34": 5.54,
    "58": 9.21,
    "71": 11.12,
    "62": 9.81,
    "38": 6.14,
    "60": 9.52,
    "54": 8.6,
    "22": 3.73,
    "9": 1.65,
    "6": 1.1,
    "53": 8.44,
    "37": 5.99,
    "21": 3.57,
    "69": 10.83,
    "56": 8.9,
    "25": 4.18,
    "47": 7.52,
    "57": 9.06,
    "83": 12.74,
    "67": 10.54,
    "63": 9.95,
    "80": 12.34,
    "2": 0.37,
    "8": 1.47,
    "84": 12.88,
    "76": 11.8,
    "68": 10.68,
    "77": 11.93,
    "15": 2.66,
    "13": 2.35,
    "73": 11.4,
    "35": 5.69,
    "48": 7.67,
    "64": 10.1,
    "33": 5.39,
    "39": 6.3,
    "19": 3.27,
    "42": 6.76,
    "52": 8.29,
    "29": 4.78,
    "50": 7.98,
    "70": 10.97,
    "14": 2.51,
    "32": 5.24,
    "43": 6.91,
    "4": 0.74,
    "44": 7.06,
    "23": 3.88,
    "7": 1.29,
    "55": 8.75,
    "16": 2.81,
    "36": 5.84,
    "1": 0.19,
    "75": 11.67,
    "49": 7.83
  },
  "26": {
    "61": 9.54,
    "82": 12.39,
    "31": 5.05,
    "27": 4.46,
    "78": 11.88,
    "72": 11.12,
    "5": 0.91,
    "26": 4.31,
    "3": 0.55,
    "46": 7.29,
    "59": 9.25,
    "20": 3.4,
    "11": 2.0,
    "66": 10.26,
    "30": 4.9,
    "17": 2.95,
    "65": 10.11,
    "24": 4.01,
    "40": 6.39,
    "41": 6.54,
    "81": 12.26,
    "28": 4.61,
    "12": 2.18,
    "74": 11.37,
    "51": 8.04,
    "45": 7.14,
    "18": 3.1,
    "10": 1.82,
    "79": 12.01,
    "34": 5.5,
    "58": 9.1,
    "71": 10.97,
    "62": 9.69,
    "38": 6.09,
    "60": 9.4,
    "54": 8.49,
    "22": 3.71,
    "9": 1.64,
    "6": 1.09,
    "53": 8.34,
    "37": 5.94,
    "21": 3.56,
    "69": 10.69,
    "56": 8.8,
    "25": 4.16,
    "47": 7.44,
    "57": 8.95,
    "83": 12.52,
    "67": 10.4,
    "63": 9.83,
    "80": 12.14,
    "2": 0.37,
    "8": 1.46,
    "84": 12.64,
    "76": 11.63,
    "68": 10.54,
    "77": 11.75,
    "15": 2.64,
    "13": 2.34,
    "73": 11.24,
    "35": 5.65,
    "48": 7.59,
    "64": 9.97,
    "33": 5.35,
    "39": 6.24,
    "19": 3.25,
    "42": 6.69,
    "52": 8.19,
    "29": 4.76,
    "50": 7.89,
    "70": 10.83,
    "14": 2.49,
    "32": 5.2,
    "43": 6.84,
    "4": 0.73,
    "44": 6.99,
    "23": 3.86,
    "7": 1.28,
    "55": 8.64,
    "16": 2.79,
    "36": 5.79,
    "1": 0.19,
    "75": 11.5,
    "49": 7.74
  },
  "46": {
    "61": 31.8,
    "82": 44.85,
    "31": 14.66,
    "27": 12.62,
    "78": 42.32,
    "72": 38.52,
    "5": 2.22,
    "26": 12.11,
    "3": 1.33,
    "46": 22.78,
    "59": 30.58,
    "20": 9.17,
    "11": 4.88,
    "66": 34.86,
    "30": 14.15,
    "17": 7.72,
    "65": 34.25,
    "24": 11.09,
    "40": 19.43,
    "41": 19.99,
    "81": 44.22,
    "28": 13.13,
    "12": 5.32,
    "74": 39.79,
    "51": 25.72,
    "45": 22.22,
    "18": 8.2,
    "10": 4.43,
    "79": 42.95,
    "34": 16.18,
    "58": 29.98,
    "71": 37.91,
    "62": 32.41,
    "38": 18.32,
    "60": 31.19,
    "54": 27.54,
    "22": 10.13,
    "9": 3.99,
    "6": 2.66,
    "53": 26.93,
    "37": 17.76,
    "21": 9.65,
    "69": 36.69,
    "56": 28.76,
    "25": 11.6,
    "47": 23.33,
    "57": 29.37,
    "83": 45.48,
    "67": 35.47,
    "63": 33.03,
    "80": 43.58,
    "2": 0.89,
    "8": 3.55,
    "84": 46.12,
    "76": 41.05,
    "68": 36.08,
    "77": 41.69,
    "15": 6.76,
    "13": 5.8,
    "73": 39.15,
    "35": 16.69,
    "48": 23.89,
    "64": 33.64,
    "33": 15.67,
    "39": 18.87,
    "19": 8.69,
    "42": 20.55,
    "52": 26.32,
    "29": 13.64,
    "50": 25.11,
    "70": 37.3,
    "14": 6.28,
    "32": 15.16,
    "43": 21.1,
    "4": 1.78,
    "44": 21.66,
    "23": 10.61,
    "7": 3.11,
    "55": 28.15,
    "16": 7.24,
    "36": 17.2,
    "1": 0.45,
    "75": 40.42,
    "49": 24.5
  },
  "59": {
    "61": 102.16,
    "82": 138.48,
    "31": 49.14,
    "27": 42.46,
    "78": 131.57,
    "72": 121.2,
    "5": 7.37,
    "26": 40.79,
    "3": 4.42,
    "46": 75.0,
    "59": 98.61,
    "20": 30.86,
    "11": 16.21,
    "66": 110.82,
    "30": 47.47,
    "17": 25.92,
    "65": 109.09,
    "24": 37.45,
    "40": 64.5,
    "41": 66.25,
    "81": 136.75,
    "28": 44.13,
    "12": 17.68,
    "74": 124.66,
    "51": 83.98,
    "45": 73.25,
    "18": 27.57,
    "10": 14.74,
    "79": 133.3,
    "34": 54.15,
    "58": 96.78,
    "71": 119.47,
    "62": 103.89,
    "38": 61.0,
    "60": 100.43,
    "54": 89.47,
    "22": 34.16,
    "9": 13.26,
    "6": 8.84,
    "53": 87.64,
    "37": 59.25,
    "21": 32.51,
    "69": 116.01,
    "56": 93.12,
    "25": 39.12,
    "47": 76.75,
    "57": 94.95,
    "83": 140.21,
    "67": 112.55,
    "63": 105.62,
    "80": 135.03,
    "2": 2.95,
    "8": 11.79,
    "84": 141.94,
    "76": 128.11,
    "68": 114.28,
    "77": 129.84,
    "15": 22.63,
    "13": 19.33,
    "73": 122.93,
    "35": 55.82,
    "48": 78.5,
    "64": 107.36,
    "33": 52.48,
    "39": 62.75,
    "19": 29.22,
    "42": 68.0,
    "52": 85.81,
    "29": 45.8,
    "50": 82.15,
    "70": 117.74,
    "14": 20.98,
    "32": 50.81,
    "43": 69.75,
    "4": 5.9,
    "44": 71.5,
    "23": 35.8,
    "7": 10.32,
    "55": 91.29,
    "16": 24.27,
    "36": 57.49,
    "1": 1.48,
    "75": 126.39,
    "49": 80.33
  },
  "20": {
    "61": 9.41,
    "82": 12.06,
    "31": 5.05,
    "27": 4.45,
    "78": 11.59,
    "72": 10.9,
    "5": 0.91,
    "26": 4.3,
    "3": 0.55,
    "46": 7.26,
    "59": 9.13,
    "20": 3.39,
    "11": 1.99,
    "66": 10.09,
    "30": 4.9,
    "17": 2.94,
    "65": 9.95,
    "24": 4.0,
    "40": 6.38,
    "41": 6.53,
    "81": 11.94,
    "28": 4.6,
    "12": 2.17,
    "74": 11.13,
    "51": 7.98,
    "45": 7.11,
    "18": 3.09,
    "10": 1.81,
    "79": 11.71,
    "34": 5.5,
    "58": 8.99,
    "71": 10.76,
    "62": 9.54,
    "38": 6.09,
    "60": 9.27,
    "54": 8.41,
    "22": 3.7,
    "9": 1.63,
    "6": 1.09,
    "53": 8.27,
    "37": 5.94,
    "21": 3.55,
    "69": 10.49,
    "56": 8.7,
    "25": 4.15,
    "47": 7.41,
    "57": 8.84,
    "83": 12.18,
    "67": 10.22,
    "63": 9.68,
    "80": 11.83,
    "2": 0.37,
    "8": 1.45,
    "84": 12.29,
    "76": 11.36,
    "68": 10.36,
    "77": 11.48,
    "15": 2.63,
    "13": 2.33,
    "73": 11.01,
    "35": 5.65,
    "48": 7.55,
    "64": 9.81,
    "33": 5.35,
    "39": 6.23,
    "19": 3.24,
    "42": 6.67,
    "52": 8.13,
    "29": 4.75,
    "50": 7.84,
    "70": 10.63,
    "14": 2.48,
    "32": 5.2,
    "43": 6.82,
    "4": 0.73,
    "44": 6.97,
    "23": 3.85,
    "7": 1.27,
    "55": 8.56,
    "16": 2.78,
    "36": 5.79,
    "1": 0.19,
    "75": 11.25,
    "49": 7.7
  },
  "30": {
    "61": 10.4,
    "82": 13.76,
    "31": 5.35,
    "27": 4.7,
    "78": 13.14,
    "72": 12.2,
    "5": 0.95,
    "26": 4.53,
    "3": 0.57,
    "46": 7.84,
    "59": 10.06,
    "20": 3.56,
    "11": 2.09,
    "66": 11.22,
    "30": 5.19,
    "17": 3.08,
    "65": 11.06,
    "24": 4.21,
    "40": 6.84,
    "41": 7.0,
    "81": 13.6,
    "28": 4.86,
    "12": 2.27,
    "74": 12.52,
    "51": 8.69,
    "45": 7.68,
    "18": 3.24,
    "10": 1.9,
    "79": 13.29,
    "34": 5.84,
    "58": 9.89,
    "71": 12.04,
    "62": 10.56,
    "38": 6.5,
    "60": 10.23,
    "54": 9.21,
    "22": 3.88,
    "9": 1.71,
    "6": 1.14,
    "53": 9.04,
    "37": 6.33,
    "21": 3.72,
    "69": 11.71,
    "56": 9.55,
    "25": 4.37,
    "47": 8.01,
    "57": 9.72,
    "83": 13.91,
    "67": 11.38,
    "63": 10.73,
    "80": 13.45,
    "2": 0.38,
    "8": 1.52,
    "84": 14.07,
    "76": 12.83,
    "68": 11.55,
    "77": 12.98,
    "15": 2.76,
    "13": 2.44,
    "73": 12.36,
    "35": 6.0,
    "48": 8.18,
    "64": 10.89,
    "33": 5.68,
    "39": 6.67,
    "19": 3.4,
    "42": 7.17,
    "52": 8.86,
    "29": 5.02,
    "50": 8.52,
    "70": 11.88,
    "14": 2.6,
    "32": 5.51,
    "43": 7.34,
    "4": 0.76,
    "44": 7.51,
    "23": 4.05,
    "7": 1.33,
    "55": 9.38,
    "16": 2.92,
    "36": 6.16,
    "1": 0.19,
    "75": 12.67,
    "49": 8.35
  },
  "24": {
    "61": 9.43,
    "82": 12.15,
    "31": 5.05,
    "27": 4.46,
    "78": 11.66,
    "72": 10.94,
    "5": 0.92,
    "26": 4.31,
    "3": 0.55,
    "46": 7.26,
    "59": 9.15,
    "20": 3.41,
    "11": 2.02,
    "66": 10.11,
    "30": 4.9,
    "17": 2.96,
    "65": 9.98,
    "24": 4.01,
    "40": 6.38,
    "41": 6.53,
    "81": 12.03,
    "28": 4.61,
    "12": 2.2,
    "74": 11.18,
    "51": 7.99,
    "45": 7.11,
    "18": 3.11,
    "10": 1.83,
    "79": 11.79,
    "34": 5.5,
    "58": 9.0,
    "71": 10.8,
    "62": 9.57,
    "38": 6.09,
    "60": 9.29,
    "54": 8.42,
    "22": 3.71,
    "9": 1.65,
    "6": 1.1,
    "53": 8.28,
    "37": 5.94,
    "21": 3.56,
    "69": 10.52,
    "56": 8.71,
    "25": 4.16,
    "47": 7.41,
    "57": 8.86,
    "83": 12.27,
    "67": 10.25,
    "63": 9.7,
    "80": 11.91,
    "2": 0.37,
    "8": 1.47,
    "84": 12.39,
    "76": 11.42,
    "68": 10.39,
    "77": 11.54,
    "15": 2.65,
    "13": 2.35,
    "73": 11.06,
    "35": 5.65,
    "48": 7.55,
    "64": 9.84,
    "33": 5.35,
    "39": 6.23,
    "19": 3.26,
    "42": 6.67,
    "52": 8.13,
    "29": 4.76,
    "50": 7.84,
    "70": 10.66,
    "14": 2.5,
    "32": 5.2,
    "43": 6.82,
    "4": 0.74,
    "44": 6.97,
    "23": 3.86,
    "7": 1.29,
    "55": 8.57,
    "16": 2.8,
    "36": 5.79,
    "1": 0.19,
    "75": 11.3,
    "49": 7.7
  },
  "40": {
    "61": 18.35,
    "82": 25.29,
    "31": 8.83,
    "27": 7.66,
    "78": 23.96,
    "72": 21.96,
    "5": 1.43,
    "26": 7.37,
    "3": 0.86,
    "46": 13.4,
    "59": 17.69,
    "20": 5.67,
    "11": 3.14,
    "66": 19.99,
    "30": 8.54,
    "17": 4.82,
    "65": 19.66,
    "24": 6.79,
    "40": 11.53,
    "41": 11.84,
    "81": 24.96,
    "28": 7.95,
    "12": 3.42,
    "74": 22.63,
    "51": 15.03,
    "45": 13.09,
    "18": 5.1,
    "10": 2.85,
    "79": 24.29,
    "34": 9.7,
    "58": 17.36,
    "71": 21.63,
    "62": 18.68,
    "38": 10.91,
    "60": 18.02,
    "54": 16.03,
    "22": 6.23,
    "9": 2.57,
    "6": 1.71,
    "53": 15.69,
    "37": 10.6,
    "21": 5.95,
    "69": 20.98,
    "56": 16.69,
    "25": 7.08,
    "47": 13.72,
    "57": 17.02,
    "83": 25.62,
    "67": 20.32,
    "63": 19.01,
    "80": 24.62,
    "2": 0.57,
    "8": 2.28,
    "84": 25.95,
    "76": 23.29,
    "68": 20.65,
    "77": 23.63,
    "15": 4.26,
    "13": 3.7,
    "73": 22.3,
    "35": 9.99,
    "48": 14.03,
    "64": 19.34,
    "33": 9.41,
    "39": 11.22,
    "19": 5.39,
    "42": 12.16,
    "52": 15.36,
    "29": 8.25,
    "50": 14.69,
    "70": 21.31,
    "14": 3.98,
    "32": 9.12,
    "43": 12.47,
    "4": 1.14,
    "44": 12.78,
    "23": 6.51,
    "7": 2.0,
    "55": 16.36,
    "16": 4.54,
    "36": 10.28,
    "1": 0.29,
    "75": 22.96,
    "49": 14.36
  },
  "41": {
    "61": 19.87,
    "82": 27.5,
    "31": 9.49,
    "27": 8.23,
    "78": 26.04,
    "72": 23.84,
    "5": 1.52,
    "26": 7.91,
    "3": 0.91,
    "46": 14.47,
    "59": 19.15,
    "20": 6.07,
    "11": 3.34,
    "66": 21.68,
    "30": 9.17,
    "17": 5.16,
    "65": 21.32,
    "24": 7.28,
    "40": 12.42,
    "41": 12.76,
    "81": 27.14,
    "28": 8.54,
    "12": 3.64,
    "74": 24.57,
    "51": 16.24,
    "45": 14.13,
    "18": 5.46,
    "10": 3.04,
    "79": 26.4,
    "34": 10.43,
    "58": 18.79,
    "71": 23.48,
    "62": 20.23,
    "38": 11.74,
    "60": 19.51,
    "54": 17.33,
    "22": 6.68,
    "9": 2.73,
    "6": 1.82,
    "53": 16.97,
    "37": 11.4,
    "21": 6.37,
    "69": 22.76,
    "56": 18.06,
    "25": 7.6,
    "47": 14.81,
    "57": 18.42,
    "83": 27.87,
    "67": 22.04,
    "63": 20.6,
    "80": 26.77,
    "2": 0.61,
    "8": 2.43,
    "84": 28.23,
    "76": 25.31,
    "68": 22.4,
    "77": 25.67,
    "15": 4.55,
    "13": 3.95,
    "73": 24.21,
    "35": 10.74,
    "48": 15.15,
    "64": 20.96,
    "33": 10.12,
    "39": 12.08,
    "19": 5.77,
    "42": 13.1,
    "52": 16.6,
    "29": 8.86,
    "50": 15.88,
    "70": 23.12,
    "14": 4.25,
    "32": 9.8,
    "43": 13.45,
    "4": 1.22,
    "44": 13.79,
    "23": 6.98,
    "7": 2.13,
    "55": 17.7,
    "16": 4.86,
    "36": 11.06,
    "1": 0.31,
    "75": 24.94,
    "49": 15.51
  },
  "28": {
    "61": 9.84,
    "82": 12.91,
    "31": 5.15,
    "27": 4.53,
    "78": 12.35,
    "72": 11.5,
    "5": 0.93,
    "26": 4.37,
    "3": 0.56,
    "46": 7.48,
    "59": 9.53,
    "20": 3.45,
    "11": 2.03,
    "66": 10.59,
    "30": 4.99,
    "17": 2.99,
    "65": 10.44,
    "24": 4.06,
    "40": 6.55,
    "41": 6.7,
    "81": 12.77,
    "28": 4.68,
    "12": 2.21,
    "74": 11.78,
    "51": 8.27,
    "45": 7.32,
    "18": 3.14,
    "10": 1.85,
    "79": 12.49,
    "34": 5.61,
    "58": 9.37,
    "71": 11.35,
    "62": 9.99,
    "38": 6.23,
    "60": 9.69,
    "54": 8.74,
    "22": 3.76,
    "9": 1.66,
    "6": 1.11,
    "53": 8.58,
    "37": 6.08,
    "21": 3.6,
    "69": 11.05,
    "56": 9.06,
    "25": 4.22,
    "47": 7.63,
    "57": 9.22,
    "83": 13.05,
    "67": 10.75,
    "63": 10.14,
    "80": 12.63,
    "2": 0.37,
    "8": 1.48,
    "84": 13.19,
    "76": 12.06,
    "68": 10.9,
    "77": 12.21,
    "15": 2.68,
    "13": 2.37,
    "73": 11.64,
    "35": 5.77,
    "48": 7.79,
    "64": 10.29,
    "33": 5.46,
    "39": 6.39,
    "19": 3.29,
    "42": 6.86,
    "52": 8.42,
    "29": 4.84,
    "50": 8.11,
    "70": 11.2,
    "14": 2.52,
    "32": 5.3,
    "43": 7.01,
    "4": 0.74,
    "44": 7.17,
    "23": 3.91,
    "7": 1.29,
    "55": 8.9,
    "16": 2.83,
    "36": 5.92,
    "1": 0.19,
    "75": 11.92,
    "49": 7.95
  },
  "51": {
    "61": 53.82,
    "82": 74.66,
    "31": 24.86,
    "27": 21.35,
    "78": 70.65,
    "72": 64.64,
    "5": 3.67,
    "26": 20.47,
    "3": 2.2,
    "46": 38.72,
    "59": 51.82,
    "20": 15.41,
    "11": 8.07,
    "66": 58.74,
    "30": 23.98,
    "17": 12.94,
    "65": 57.75,
    "24": 18.72,
    "40": 33.04,
    "41": 33.98,
    "81": 73.66,
    "28": 22.23,
    "12": 8.8,
    "74": 66.64,
    "51": 43.67,
    "45": 37.77,
    "18": 13.76,
    "10": 7.34,
    "79": 71.65,
    "34": 27.49,
    "58": 50.8,
    "71": 63.65,
    "62": 54.8,
    "38": 31.14,
    "60": 52.83,
    "54": 46.73,
    "22": 17.07,
    "9": 6.6,
    "6": 4.4,
    "53": 45.71,
    "37": 30.19,
    "21": 16.24,
    "69": 61.69,
    "56": 48.76,
    "25": 19.6,
    "47": 39.67,
    "57": 49.78,
    "83": 75.66,
    "67": 59.72,
    "63": 55.78,
    "80": 72.65,
    "2": 1.47,
    "8": 5.87,
    "84": 76.66,
    "76": 68.65,
    "68": 60.7,
    "77": 69.65,
    "15": 11.28,
    "13": 9.63,
    "73": 65.64,
    "35": 28.37,
    "48": 40.62,
    "64": 56.77,
    "33": 26.62,
    "39": 32.09,
    "19": 14.59,
    "42": 34.93,
    "52": 44.69,
    "29": 23.11,
    "50": 42.65,
    "70": 62.67,
    "14": 10.46,
    "32": 25.74,
    "43": 35.88,
    "4": 2.94,
    "44": 36.83,
    "23": 17.89,
    "7": 5.14,
    "55": 47.74,
    "16": 12.11,
    "36": 29.25,
    "1": 0.74,
    "75": 67.64,
    "49": 41.64
  },
  "45": {
    "61": 28.7,
    "82": 40.37,
    "31": 13.29,
    "27": 11.46,
    "78": 38.1,
    "72": 34.7,
    "5": 2.04,
    "26": 11.01,
    "3": 1.23,
    "46": 20.6,
    "59": 27.61,
    "20": 8.36,
    "11": 4.48,
    "66": 31.42,
    "30": 12.83,
    "17": 7.06,
    "65": 30.88,
    "24": 10.09,
    "40": 17.58,
    "41": 18.09,
    "81": 39.8,
    "28": 11.92,
    "12": 4.89,
    "74": 35.83,
    "51": 23.24,
    "45": 20.1,
    "18": 7.49,
    "10": 4.08,
    "79": 38.67,
    "34": 14.66,
    "58": 27.06,
    "71": 34.15,
    "62": 29.24,
    "38": 16.58,
    "60": 28.15,
    "54": 24.88,
    "22": 9.23,
    "9": 3.67,
    "6": 2.45,
    "53": 24.33,
    "37": 16.08,
    "21": 8.79,
    "69": 33.06,
    "56": 25.97,
    "25": 10.55,
    "47": 21.1,
    "57": 26.52,
    "83": 40.94,
    "67": 31.97,
    "63": 29.79,
    "80": 39.24,
    "2": 0.82,
    "8": 3.26,
    "84": 41.51,
    "76": 36.97,
    "68": 32.51,
    "77": 37.53,
    "15": 6.19,
    "13": 5.32,
    "73": 35.26,
    "35": 15.12,
    "48": 21.61,
    "64": 30.33,
    "33": 14.2,
    "39": 17.08,
    "19": 7.92,
    "42": 18.59,
    "52": 23.79,
    "29": 12.38,
    "50": 22.7,
    "70": 33.61,
    "14": 5.76,
    "32": 13.75,
    "43": 19.09,
    "4": 1.63,
    "44": 19.6,
    "23": 9.66,
    "7": 2.85,
    "55": 25.43,
    "16": 6.62,
    "36": 15.57,
    "1": 0.41,
    "75": 36.4,
    "49": 22.15
  },
  "18": {
    "61": 9.25,
    "82": 11.89,
    "31": 4.88,
    "27": 4.29,
    "78": 11.43,
    "72": 10.74,
    "5": 0.88,
    "26": 4.15,
    "3": 0.53,
    "46": 7.07,
    "59": 8.97,
    "20": 3.27,
    "11": 1.93,
    "66": 9.93,
    "30": 4.73,
    "17": 2.83,
    "65": 9.79,
    "24": 3.86,
    "40": 6.19,
    "41": 6.34,
    "81": 11.78,
    "28": 4.44,
    "12": 2.1,
    "74": 10.97,
    "51": 7.8,
    "45": 6.92,
    "18": 2.98,
    "10": 1.75,
    "79": 11.55,
    "34": 5.31,
    "58": 8.83,
    "71": 10.6,
    "62": 9.39,
    "38": 5.9,
    "60": 9.12,
    "54": 8.24,
    "22": 3.56,
    "9": 1.58,
    "6": 1.05,
    "53": 8.1,
    "37": 5.75,
    "21": 3.42,
    "69": 10.33,
    "56": 8.53,
    "25": 4.0,
    "47": 7.22,
    "57": 8.68,
    "83": 12.01,
    "67": 10.06,
    "63": 9.52,
    "80": 11.66,
    "2": 0.35,
    "8": 1.4,
    "84": 12.12,
    "76": 11.2,
    "68": 10.2,
    "77": 11.31,
    "15": 2.54,
    "13": 2.25,
    "73": 10.85,
    "35": 5.46,
    "48": 7.36,
    "64": 9.66,
    "33": 5.17,
    "39": 6.04,
    "19": 3.12,
    "42": 6.48,
    "52": 7.95,
    "29": 4.59,
    "50": 7.66,
    "70": 10.47,
    "14": 2.39,
    "32": 5.02,
    "43": 6.63,
    "4": 0.7,
    "44": 6.78,
    "23": 3.71,
    "7": 1.23,
    "55": 8.39,
    "16": 2.69,
    "36": 5.6,
    "1": 0.18,
    "75": 11.08,
    "49": 7.51
  },
  "34": {
    "61": 12.38,
    "82": 16.67,
    "31": 6.2,
    "27": 5.42,
    "78": 15.87,
    "72": 14.66,
    "5": 1.05,
    "26": 5.22,
    "3": 0.63,
    "46": 9.21,
    "59": 11.96,
    "20": 4.06,
    "11": 2.31,
    "66": 13.42,
    "30": 6.0,
    "17": 3.49,
    "65": 13.21,
    "24": 4.83,
    "40": 7.99,
    "41": 8.19,
    "81": 16.47,
    "28": 5.61,
    "12": 2.52,
    "74": 15.06,
    "51": 10.25,
    "45": 9.0,
    "18": 3.68,
    "10": 2.1,
    "79": 16.07,
    "34": 6.78,
    "58": 11.75,
    "71": 14.45,
    "62": 12.59,
    "38": 7.58,
    "60": 12.18,
    "54": 10.89,
    "22": 4.45,
    "9": 1.89,
    "6": 1.26,
    "53": 10.68,
    "37": 7.38,
    "21": 4.26,
    "69": 14.04,
    "56": 11.32,
    "25": 5.03,
    "47": 9.41,
    "57": 11.54,
    "83": 16.87,
    "67": 13.62,
    "63": 12.8,
    "80": 16.27,
    "2": 0.42,
    "8": 1.68,
    "84": 17.08,
    "76": 15.46,
    "68": 13.83,
    "77": 15.66,
    "15": 3.1,
    "13": 2.72,
    "73": 14.86,
    "35": 6.98,
    "48": 9.61,
    "64": 13.0,
    "33": 6.59,
    "39": 7.78,
    "19": 3.87,
    "42": 8.39,
    "52": 10.47,
    "29": 5.81,
    "50": 10.04,
    "70": 14.24,
    "14": 2.91,
    "32": 6.39,
    "43": 8.6,
    "4": 0.84,
    "44": 8.8,
    "23": 4.64,
    "7": 1.47,
    "55": 11.11,
    "16": 3.29,
    "36": 7.17,
    "1": 0.21,
    "75": 15.26,
    "49": 9.83
  },
  "58": {
    "61": 95.41,
    "82": 129.33,
    "31": 45.83,
    "27": 39.59,
    "78": 122.89,
    "72": 113.22,
    "5": 6.86,
    "26": 38.03,
    "3": 4.12,
    "46": 70.0,
    "59": 92.08,
    "20": 28.76,
    "11": 15.09,
    "66": 103.5,
    "30": 44.27,
    "17": 24.15,
    "65": 101.88,
    "24": 34.9,
    "40": 60.18,
    "41": 61.82,
    "81": 127.72,
    "28": 41.15,
    "12": 16.46,
    "74": 116.44,
    "51": 78.4,
    "45": 68.36,
    "18": 25.68,
    "10": 13.72,
    "79": 124.5,
    "34": 50.51,
    "58": 90.37,
    "71": 111.6,
    "62": 97.03,
    "38": 56.91,
    "60": 93.79,
    "54": 83.53,
    "22": 31.83,
    "9": 12.35,
    "6": 8.23,
    "53": 81.82,
    "37": 55.27,
    "21": 30.29,
    "69": 108.36,
    "56": 86.95,
    "25": 36.47,
    "47": 71.63,
    "57": 88.66,
    "83": 130.95,
    "67": 105.12,
    "63": 98.64,
    "80": 126.11,
    "2": 2.75,
    "8": 10.98,
    "84": 132.56,
    "76": 119.66,
    "68": 106.74,
    "77": 121.28,
    "15": 21.07,
    "13": 18.0,
    "73": 114.83,
    "35": 52.08,
    "48": 73.27,
    "64": 100.26,
    "33": 48.95,
    "39": 58.54,
    "19": 27.22,
    "42": 63.45,
    "52": 80.11,
    "29": 42.71,
    "50": 76.69,
    "70": 109.98,
    "14": 19.54,
    "32": 47.39,
    "43": 65.09,
    "4": 5.49,
    "44": 66.73,
    "23": 33.37,
    "7": 9.61,
    "55": 85.24,
    "16": 22.61,
    "36": 53.64,
    "1": 1.38,
    "75": 118.05,
    "49": 74.98
  },
  "38": {
    "61": 15.87,
    "82": 21.66,
    "31": 7.73,
    "27": 6.73,
    "78": 20.56,
    "72": 18.9,
    "5": 1.28,
    "26": 6.48,
    "3": 0.77,
    "46": 11.67,
    "59": 15.31,
    "20": 5.0,
    "11": 2.8,
    "66": 17.25,
    "30": 7.48,
    "17": 4.27,
    "65": 16.97,
    "24": 5.97,
    "40": 10.06,
    "41": 10.33,
    "81": 21.39,
    "28": 6.98,
    "12": 3.05,
    "74": 19.45,
    "51": 13.05,
    "45": 11.4,
    "18": 4.51,
    "10": 2.55,
    "79": 20.83,
    "34": 8.48,
    "58": 15.03,
    "71": 18.63,
    "62": 16.14,
    "38": 9.52,
    "60": 15.59,
    "54": 13.9,
    "22": 5.49,
    "9": 2.29,
    "6": 1.53,
    "53": 13.62,
    "37": 9.25,
    "21": 5.24,
    "69": 18.07,
    "56": 14.46,
    "25": 6.22,
    "47": 11.94,
    "57": 14.74,
    "83": 21.94,
    "67": 17.52,
    "63": 16.42,
    "80": 21.11,
    "2": 0.51,
    "8": 2.04,
    "84": 22.21,
    "76": 20.01,
    "68": 17.8,
    "77": 20.28,
    "15": 3.78,
    "13": 3.3,
    "73": 19.18,
    "35": 8.73,
    "48": 12.2,
    "64": 16.69,
    "33": 8.23,
    "39": 9.79,
    "19": 4.76,
    "42": 10.59,
    "52": 13.33,
    "29": 7.23,
    "50": 12.77,
    "70": 18.35,
    "14": 3.54,
    "32": 7.98,
    "43": 10.86,
    "4": 1.02,
    "44": 11.13,
    "23": 5.73,
    "7": 1.78,
    "55": 14.18,
    "16": 4.03,
    "36": 8.98,
    "1": 0.26,
    "75": 19.73,
    "49": 12.49
  },
  "60": {
    "61": 109.37,
    "82": 148.28,
    "31": 52.63,
    "27": 45.48,
    "78": 140.86,
    "72": 129.74,
    "5": 7.89,
    "26": 43.69,
    "3": 4.74,
    "46": 80.28,
    "59": 105.56,
    "20": 33.06,
    "11": 17.36,
    "66": 118.63,
    "30": 50.84,
    "17": 27.76,
    "65": 116.77,
    "24": 40.12,
    "40": 69.05,
    "41": 70.92,
    "81": 146.43,
    "28": 47.26,
    "12": 18.93,
    "74": 133.45,
    "51": 89.9,
    "45": 78.41,
    "18": 29.53,
    "10": 15.78,
    "79": 142.72,
    "34": 57.99,
    "58": 103.6,
    "71": 127.89,
    "62": 111.22,
    "38": 65.31,
    "60": 107.51,
    "54": 95.77,
    "22": 36.59,
    "9": 14.2,
    "6": 9.47,
    "53": 93.81,
    "37": 63.43,
    "21": 34.82,
    "69": 124.18,
    "56": 99.68,
    "25": 41.9,
    "47": 82.16,
    "57": 101.64,
    "83": 150.14,
    "67": 120.48,
    "63": 113.07,
    "80": 144.57,
    "2": 3.16,
    "8": 12.62,
    "84": 151.99,
    "76": 137.16,
    "68": 122.33,
    "77": 139.01,
    "15": 24.23,
    "13": 20.7,
    "73": 131.59,
    "35": 59.77,
    "48": 84.03,
    "64": 114.92,
    "33": 56.2,
    "39": 67.18,
    "19": 31.29,
    "42": 72.79,
    "52": 91.86,
    "29": 49.05,
    "50": 87.94,
    "70": 126.03,
    "14": 22.47,
    "32": 54.41,
    "43": 74.67,
    "4": 6.31,
    "44": 76.54,
    "23": 38.35,
    "7": 11.05,
    "55": 97.73,
    "16": 26.0,
    "36": 61.56,
    "1": 1.58,
    "75": 135.3,
    "49": 85.98
  },
  "54": {
    "61": 70.69,
    "82": 96.69,
    "31": 33.32,
    "27": 28.71,
    "78": 91.73,
    "72": 84.28,
    "5": 4.94,
    "26": 27.55,
    "3": 2.96,
    "46": 51.4,
    "59": 68.15,
    "20": 20.78,
    "11": 10.86,
    "66": 76.86,
    "30": 32.17,
    "17": 17.43,
    "65": 75.63,
    "24": 25.24,
    "40": 44.02,
    "41": 45.25,
    "81": 95.45,
    "28": 29.86,
    "12": 11.84,
    "74": 86.76,
    "51": 57.76,
    "45": 50.17,
    "18": 18.54,
    "10": 9.87,
    "79": 92.97,
    "34": 36.78,
    "58": 66.85,
    "71": 83.04,
    "62": 71.92,
    "38": 41.55,
    "60": 69.45,
    "54": 61.66,
    "22": 23.01,
    "9": 8.88,
    "6": 5.92,
    "53": 60.36,
    "37": 40.32,
    "21": 21.89,
    "69": 80.57,
    "56": 64.26,
    "25": 26.4,
    "47": 52.63,
    "57": 65.55,
    "83": 97.94,
    "67": 78.1,
    "63": 73.16,
    "80": 94.21,
    "2": 1.98,
    "8": 7.9,
    "84": 99.18,
    "76": 89.24,
    "68": 79.34,
    "77": 90.49,
    "15": 15.19,
    "13": 12.96,
    "73": 85.52,
    "35": 37.94,
    "48": 53.86,
    "64": 74.39,
    "33": 35.63,
    "39": 42.78,
    "19": 19.66,
    "42": 46.48,
    "52": 59.06,
    "29": 31.01,
    "50": 56.46,
    "70": 81.81,
    "14": 14.08,
    "32": 34.48,
    "43": 47.71,
    "4": 3.95,
    "44": 48.94,
    "23": 24.13,
    "7": 6.91,
    "55": 62.96,
    "16": 16.31,
    "36": 39.09,
    "1": 0.99,
    "75": 88.0,
    "49": 55.16
  },
  "22": {
    "61": 9.43,
    "82": 12.09,
    "31": 5.06,
    "27": 4.47,
    "78": 11.62,
    "72": 10.92,
    "5": 0.92,
    "26": 4.33,
    "3": 0.55,
    "46": 7.27,
    "59": 9.15,
    "20": 3.42,
    "11": 2.02,
    "66": 10.1,
    "30": 4.91,
    "17": 2.96,
    "65": 9.97,
    "24": 4.03,
    "40": 6.39,
    "41": 6.53,
    "81": 11.97,
    "28": 4.62,
    "12": 2.2,
    "74": 11.15,
    "51": 8.0,
    "45": 7.13,
    "18": 3.12,
    "10": 1.83,
    "79": 11.74,
    "34": 5.5,
    "58": 9.0,
    "71": 10.78,
    "62": 9.56,
    "38": 6.09,
    "60": 9.29,
    "54": 8.43,
    "22": 3.73,
    "9": 1.65,
    "6": 1.1,
    "53": 8.29,
    "37": 5.94,
    "21": 3.57,
    "69": 10.51,
    "56": 8.72,
    "25": 4.18,
    "47": 7.42,
    "57": 8.86,
    "83": 12.2,
    "67": 10.24,
    "63": 9.7,
    "80": 11.85,
    "2": 0.37,
    "8": 1.47,
    "84": 12.32,
    "76": 11.38,
    "68": 10.37,
    "77": 11.5,
    "15": 2.66,
    "13": 2.35,
    "73": 11.03,
    "35": 5.65,
    "48": 7.57,
    "64": 9.83,
    "33": 5.35,
    "39": 6.24,
    "19": 3.27,
    "42": 6.68,
    "52": 8.14,
    "29": 4.77,
    "50": 7.86,
    "70": 10.65,
    "14": 2.51,
    "32": 5.21,
    "43": 6.83,
    "4": 0.74,
    "44": 6.98,
    "23": 3.88,
    "7": 1.29,
    "55": 8.57,
    "16": 2.81,
    "36": 5.79,
    "1": 0.19,
    "75": 11.27,
    "49": 7.71
  },
  "53": {
    "61": 64.9,
    "82": 89.14,
    "31": 30.38,
    "27": 26.14,
    "78": 84.51,
    "72": 77.56,
    "5": 4.49,
    "26": 25.08,
    "3": 2.7,
    "46": 47.03,
    "59": 62.54,
    "20": 18.9,
    "11": 9.88,
    "66": 70.65,
    "30": 29.32,
    "17": 15.85,
    "65": 69.5,
    "24": 22.96,
    "40": 40.22,
    "41": 41.36,
    "81": 87.98,
    "28": 27.2,
    "12": 10.77,
    "74": 79.88,
    "51": 52.91,
    "45": 45.9,
    "18": 16.87,
    "10": 8.98,
    "79": 85.67,
    "34": 33.56,
    "58": 61.34,
    "71": 76.41,
    "62": 66.05,
    "38": 37.95,
    "60": 63.74,
    "54": 56.52,
    "22": 20.93,
    "9": 8.08,
    "6": 5.39,
    "53": 55.32,
    "37": 36.82,
    "21": 19.92,
    "69": 74.11,
    "56": 58.93,
    "25": 24.02,
    "47": 48.17,
    "57": 60.13,
    "83": 90.3,
    "67": 71.81,
    "63": 67.2,
    "80": 86.82,
    "2": 1.8,
    "8": 7.18,
    "84": 91.45,
    "76": 82.19,
    "68": 72.96,
    "77": 83.35,
    "15": 13.82,
    "13": 11.79,
    "73": 78.72,
    "35": 34.62,
    "48": 49.3,
    "64": 68.35,
    "33": 32.5,
    "39": 39.09,
    "19": 17.89,
    "42": 42.49,
    "52": 54.12,
    "29": 28.26,
    "50": 51.71,
    "70": 75.26,
    "14": 12.81,
    "32": 31.44,
    "43": 43.63,
    "4": 3.59,
    "44": 44.76,
    "23": 21.95,
    "7": 6.29,
    "55": 57.73,
    "16": 14.84,
    "36": 35.68,
    "1": 0.9,
    "75": 81.04,
    "49": 50.51
  },
  "37": {
    "61": 14.82,
    "82": 20.18,
    "31": 7.28,
    "27": 6.33,
    "78": 19.16,
    "72": 17.64,
    "5": 1.21,
    "26": 6.1,
    "3": 0.73,
    "46": 10.93,
    "59": 14.3,
    "20": 4.71,
    "11": 2.65,
    "66": 16.1,
    "30": 7.04,
    "17": 4.03,
    "65": 15.85,
    "24": 5.62,
    "40": 9.45,
    "41": 9.69,
    "81": 19.93,
    "28": 6.57,
    "12": 2.89,
    "74": 18.15,
    "51": 12.21,
    "45": 10.68,
    "18": 4.26,
    "10": 2.41,
    "79": 19.42,
    "34": 7.99,
    "58": 14.04,
    "71": 17.39,
    "62": 15.08,
    "38": 8.95,
    "60": 14.56,
    "54": 12.99,
    "22": 5.17,
    "9": 2.17,
    "6": 1.45,
    "53": 12.73,
    "37": 8.71,
    "21": 4.94,
    "69": 16.87,
    "56": 13.52,
    "25": 5.86,
    "47": 11.18,
    "57": 13.78,
    "83": 20.43,
    "67": 16.36,
    "63": 15.33,
    "80": 19.67,
    "2": 0.49,
    "8": 1.93,
    "84": 20.69,
    "76": 18.66,
    "68": 16.62,
    "77": 18.91,
    "15": 3.57,
    "13": 3.12,
    "73": 17.9,
    "35": 8.22,
    "48": 11.42,
    "64": 15.59,
    "33": 7.75,
    "39": 9.2,
    "19": 4.48,
    "42": 9.94,
    "52": 12.47,
    "29": 6.8,
    "50": 11.95,
    "70": 17.13,
    "14": 3.35,
    "32": 7.51,
    "43": 10.19,
    "4": 0.97,
    "44": 10.44,
    "23": 5.4,
    "7": 1.69,
    "55": 13.26,
    "16": 3.8,
    "36": 8.46,
    "1": 0.25,
    "75": 18.4,
    "49": 11.69
  },
  "21": {
    "61": 9.43,
    "82": 12.09,
    "31": 5.06,
    "27": 4.47,
    "78": 11.62,
    "72": 10.92,
    "5": 0.92,
    "26": 4.33,
    "3": 0.55,
    "46": 7.27,
    "59": 9.15,
    "20": 3.42,
    "11": 2.02,
    "66": 10.1,
    "30": 4.91,
    "17": 2.96,
    "65": 9.97,
    "24": 4.03,
    "40": 6.39,
    "41": 6.53,
    "81": 11.97,
    "28": 4.62,
    "12": 2.2,
    "74": 11.15,
    "51": 8.0,
    "45": 7.13,
    "18": 3.12,
    "10": 1.83,
    "79": 11.74,
    "34": 5.5,
    "58": 9.0,
    "71": 10.78,
    "62": 9.56,
    "38": 6.09,
    "60": 9.29,
    "54": 8.43,
    "22": 3.73,
    "9": 1.65,
    "6": 1.1,
    "53": 8.29,
    "37": 5.94,
    "21": 3.57,
    "69": 10.51,
    "56": 8.72,
    "25": 4.18,
    "47": 7.42,
    "57": 8.86,
    "83": 12.2,
    "67": 10.24,
    "63": 9.7,
    "80": 11.85,
    "2": 0.37,
    "8": 1.47,
    "84": 12.32,
    "76": 11.38,
    "68": 10.37,
    "77": 11.5,
    "15": 2.66,
    "13": 2.35,
    "73": 11.03,
    "35": 5.65,
    "48": 7.57,
    "64": 9.83,
    "33": 5.35,
    "39": 6.24,
    "19": 3.27,
    "42": 6.68,
    "52": 8.14,
    "29": 4.77,
    "50": 7.86,
    "70": 10.65,
    "14": 2.51,
    "32": 5.21,
    "43": 6.83,
    "4": 0.74,
    "44": 6.98,
    "23": 3.88,
    "7": 1.29,
    "55": 8.57,
    "16": 2.81,
    "36": 5.79,
    "1": 0.19,
    "75": 11.27,
    "49": 7.71
  },
  "56": {
    "61": 82.74,
    "82": 112.46,
    "31": 39.46,
    "27": 34.04,
    "78": 106.81,
    "72": 98.34,
    "5": 5.88,
    "26": 32.69,
    "3": 3.53,
    "46": 60.51,
    "59": 79.83,
    "20": 24.69,
    "11": 12.94,
    "66": 89.83,
    "30": 38.1,
    "17": 20.73,
    "65": 88.41,
    "24": 29.98,
    "40": 51.94,
    "41": 53.37,
    "81": 111.04,
    "28": 35.4,
    "12": 14.11,
    "74": 101.16,
    "51": 67.85,
    "45": 59.08,
    "18": 22.05,
    "10": 11.76,
    "79": 108.22,
    "34": 43.52,
    "58": 78.33,
    "71": 96.92,
    "62": 84.16,
    "38": 49.08,
    "60": 81.32,
    "54": 72.34,
    "22": 27.34,
    "9": 10.59,
    "6": 7.06,
    "53": 70.85,
    "37": 47.65,
    "21": 26.01,
    "69": 94.08,
    "56": 75.34,
    "25": 31.33,
    "47": 61.93,
    "57": 76.83,
    "83": 113.87,
    "67": 91.25,
    "63": 85.58,
    "80": 109.63,
    "2": 2.36,
    "8": 9.41,
    "84": 115.28,
    "76": 103.98,
    "68": 92.67,
    "77": 105.4,
    "15": 18.08,
    "13": 15.44,
    "73": 99.75,
    "35": 44.87,
    "48": 63.36,
    "64": 87.0,
    "33": 42.17,
    "39": 50.51,
    "19": 23.37,
    "42": 54.79,
    "52": 69.35,
    "29": 36.75,
    "50": 66.36,
    "70": 95.5,
    "14": 16.76,
    "32": 40.81,
    "43": 56.22,
    "4": 4.71,
    "44": 57.65,
    "23": 28.66,
    "7": 8.24,
    "55": 73.84,
    "16": 19.4,
    "36": 46.23,
    "1": 1.18,
    "75": 102.57,
    "49": 64.86
  },
  "25": {
    "61": 9.47,
    "82": 12.25,
    "31": 5.05,
    "27": 4.46,
    "78": 11.74,
    "72": 10.98,
    "5": 0.91,
    "26": 4.31,
    "3": 0.55,
    "46": 7.27,
    "59": 9.18,
    "20": 3.4,
    "11": 2.0,
    "66": 10.16,
    "30": 4.9,
    "17": 2.95,
    "65": 10.02,
    "24": 4.01,
    "40": 6.39,
    "41": 6.53,
    "81": 12.12,
    "28": 4.61,
    "12": 2.18,
    "74": 11.24,
    "51": 8.01,
    "45": 7.13,
    "18": 3.1,
    "10": 1.82,
    "79": 11.87,
    "34": 5.5,
    "58": 9.03,
    "71": 10.85,
    "62": 9.6,
    "38": 6.09,
    "60": 9.33,
    "54": 8.45,
    "22": 3.71,
    "9": 1.64,
    "6": 1.09,
    "53": 8.3,
    "37": 5.94,
    "21": 3.56,
    "69": 10.57,
    "56": 8.74,
    "25": 4.16,
    "47": 7.42,
    "57": 8.89,
    "83": 12.38,
    "67": 10.29,
    "63": 9.74,
    "80": 12.0,
    "2": 0.37,
    "8": 1.46,
    "84": 12.5,
    "76": 11.49,
    "68": 10.43,
    "77": 11.62,
    "15": 2.64,
    "13": 2.34,
    "73": 11.11,
    "35": 5.65,
    "48": 7.57,
    "64": 9.88,
    "33": 5.35,
    "39": 6.24,
    "19": 3.25,
    "42": 6.68,
    "52": 8.16,
    "29": 4.76,
    "50": 7.86,
    "70": 10.71,
    "14": 2.49,
    "32": 5.2,
    "43": 6.83,
    "4": 0.73,
    "44": 6.98,
    "23": 3.86,
    "7": 1.28,
    "55": 8.59,
    "16": 2.79,
    "36": 5.79,
    "1": 0.19,
    "75": 11.36,
    "49": 7.72
  },
  "47": {
    "61": 35.41,
    "82": 49.82,
    "31": 16.23,
    "27": 13.96,
    "78": 47.01,
    "72": 42.8,
    "5": 2.44,
    "26": 13.39,
    "3": 1.47,
    "46": 25.3,
    "59": 34.05,
    "20": 10.12,
    "11": 5.37,
    "66": 38.77,
    "30": 15.66,
    "17": 8.52,
    "65": 38.1,
    "24": 12.26,
    "40": 21.56,
    "41": 22.18,
    "81": 49.12,
    "28": 14.53,
    "12": 5.86,
    "74": 44.21,
    "51": 28.59,
    "45": 24.67,
    "18": 9.06,
    "10": 4.88,
    "79": 47.72,
    "34": 17.93,
    "58": 33.37,
    "71": 42.13,
    "62": 36.08,
    "38": 20.31,
    "60": 34.73,
    "54": 30.64,
    "22": 11.19,
    "9": 4.4,
    "6": 2.93,
    "53": 29.96,
    "37": 19.69,
    "21": 10.66,
    "69": 40.79,
    "56": 32.0,
    "25": 12.82,
    "47": 25.92,
    "57": 32.69,
    "83": 50.52,
    "67": 39.44,
    "63": 36.75,
    "80": 48.42,
    "2": 0.98,
    "8": 3.91,
    "84": 51.22,
    "76": 45.61,
    "68": 40.11,
    "77": 46.31,
    "15": 7.46,
    "13": 6.39,
    "73": 43.51,
    "35": 18.5,
    "48": 26.54,
    "64": 37.42,
    "33": 17.36,
    "39": 20.93,
    "19": 9.59,
    "42": 22.8,
    "52": 29.27,
    "29": 15.09,
    "50": 27.91,
    "70": 41.46,
    "14": 6.93,
    "32": 16.8,
    "43": 23.43,
    "4": 1.96,
    "44": 24.05,
    "23": 11.72,
    "7": 3.42,
    "55": 31.32,
    "16": 7.99,
    "36": 19.06,
    "1": 0.49,
    "75": 44.91,
    "49": 27.23
  },
  "57": {
    "61": 88.97,
    "82": 120.7,
    "31": 42.61,
    "27": 36.79,
    "78": 114.66,
    "72": 105.61,
    "5": 6.37,
    "26": 35.33,
    "3": 3.82,
    "46": 65.18,
    "59": 85.85,
    "20": 26.71,
    "11": 14.0,
    "66": 96.53,
    "30": 41.15,
    "17": 22.42,
    "65": 95.02,
    "24": 32.42,
    "40": 56.0,
    "41": 57.53,
    "81": 119.19,
    "28": 38.24,
    "12": 15.27,
    "74": 108.63,
    "51": 73.05,
    "45": 63.65,
    "18": 23.85,
    "10": 12.73,
    "79": 116.17,
    "34": 46.97,
    "58": 84.25,
    "71": 104.1,
    "62": 90.48,
    "38": 52.94,
    "60": 87.45,
    "54": 77.85,
    "22": 29.56,
    "9": 11.46,
    "6": 7.64,
    "53": 76.25,
    "37": 51.41,
    "21": 28.13,
    "69": 101.07,
    "56": 81.05,
    "25": 33.88,
    "47": 66.71,
    "57": 82.65,
    "83": 122.21,
    "67": 98.05,
    "63": 91.99,
    "80": 117.68,
    "2": 2.55,
    "8": 10.18,
    "84": 123.71,
    "76": 111.65,
    "68": 99.56,
    "77": 113.16,
    "15": 19.56,
    "13": 16.7,
    "73": 107.12,
    "35": 48.43,
    "48": 68.24,
    "64": 93.51,
    "33": 45.52,
    "39": 54.47,
    "19": 25.28,
    "42": 59.06,
    "52": 74.65,
    "29": 39.7,
    "50": 71.45,
    "70": 102.59,
    "14": 18.13,
    "32": 44.06,
    "43": 60.59,
    "4": 5.09,
    "44": 62.12,
    "23": 30.99,
    "7": 8.91,
    "55": 79.45,
    "16": 20.99,
    "36": 49.88,
    "1": 1.28,
    "75": 110.14,
    "49": 69.85
  },
  "35": {
    "61": 13.11,
    "82": 17.71,
    "31": 6.51,
    "27": 5.68,
    "78": 16.84,
    "72": 15.54,
    "5": 1.1,
    "26": 5.47,
    "3": 0.66,
    "46": 9.71,
    "59": 12.66,
    "20": 4.26,
    "11": 2.42,
    "66": 14.21,
    "30": 6.3,
    "17": 3.65,
    "65": 13.99,
    "24": 5.06,
    "40": 8.4,
    "41": 8.62,
    "81": 17.49,
    "28": 5.89,
    "12": 2.64,
    "74": 15.98,
    "51": 10.83,
    "45": 9.49,
    "18": 3.85,
    "10": 2.2,
    "79": 17.06,
    "34": 7.12,
    "58": 12.43,
    "71": 15.32,
    "62": 13.33,
    "38": 7.97,
    "60": 12.88,
    "54": 11.51,
    "22": 4.66,
    "9": 1.98,
    "6": 1.32,
    "53": 11.29,
    "37": 7.75,
    "21": 4.46,
    "69": 14.88,
    "56": 11.97,
    "25": 5.27,
    "47": 9.93,
    "57": 12.2,
    "83": 17.93,
    "67": 14.44,
    "63": 13.55,
    "80": 17.28,
    "2": 0.44,
    "8": 1.76,
    "84": 18.14,
    "76": 16.41,
    "68": 14.66,
    "77": 16.63,
    "15": 3.25,
    "13": 2.85,
    "73": 15.76,
    "35": 7.33,
    "48": 10.14,
    "64": 13.77,
    "33": 6.92,
    "39": 8.19,
    "19": 4.05,
    "42": 8.84,
    "52": 11.06,
    "29": 6.09,
    "50": 10.6,
    "70": 15.1,
    "14": 3.05,
    "32": 6.71,
    "43": 9.06,
    "4": 0.88,
    "44": 9.27,
    "23": 4.86,
    "7": 1.54,
    "55": 11.74,
    "16": 3.45,
    "36": 7.54,
    "1": 0.22,
    "75": 16.19,
    "49": 10.37
  },
  "48": {
    "61": 39.4,
    "82": 55.35,
    "31": 18.03,
    "27": 15.49,
    "78": 52.26,
    "72": 47.62,
    "5": 2.69,
    "26": 14.86,
    "3": 1.62,
    "46": 28.16,
    "59": 37.9,
    "20": 11.21,
    "11": 5.91,
    "66": 43.14,
    "30": 17.4,
    "17": 9.42,
    "65": 42.39,
    "24": 13.59,
    "40": 23.99,
    "41": 24.68,
    "81": 54.58,
    "28": 16.13,
    "12": 6.45,
    "74": 49.17,
    "51": 31.83,
    "45": 27.47,
    "18": 10.02,
    "10": 5.38,
    "79": 53.03,
    "34": 19.94,
    "58": 37.14,
    "71": 46.87,
    "62": 40.15,
    "38": 22.6,
    "60": 38.65,
    "54": 34.1,
    "22": 12.4,
    "9": 4.84,
    "6": 3.23,
    "53": 33.35,
    "37": 21.9,
    "21": 11.8,
    "69": 45.38,
    "56": 35.62,
    "25": 14.22,
    "47": 28.86,
    "57": 36.38,
    "83": 56.12,
    "67": 43.89,
    "63": 40.9,
    "80": 53.8,
    "2": 1.08,
    "8": 4.3,
    "84": 56.89,
    "76": 50.71,
    "68": 44.63,
    "77": 51.49,
    "15": 8.23,
    "13": 7.04,
    "73": 48.39,
    "35": 20.57,
    "48": 29.55,
    "64": 41.64,
    "33": 19.3,
    "39": 23.29,
    "19": 10.61,
    "42": 25.38,
    "52": 32.59,
    "29": 16.76,
    "50": 31.07,
    "70": 46.13,
    "14": 7.64,
    "32": 18.67,
    "43": 26.08,
    "4": 2.15,
    "44": 26.77,
    "23": 12.99,
    "7": 3.76,
    "55": 34.86,
    "16": 8.83,
    "36": 21.21,
    "1": 0.54,
    "75": 49.94,
    "49": 30.31
  },
  "33": {
    "61": 11.76,
    "82": 15.77,
    "31": 5.92,
    "27": 5.18,
    "78": 15.02,
    "72": 13.9,
    "5": 1.02,
    "26": 5.0,
    "3": 0.62,
    "46": 8.77,
    "59": 11.37,
    "20": 3.9,
    "11": 2.25,
    "66": 12.74,
    "30": 5.74,
    "17": 3.36,
    "65": 12.54,
    "24": 4.63,
    "40": 7.62,
    "41": 7.81,
    "81": 15.58,
    "28": 5.37,
    "12": 2.45,
    "74": 14.28,
    "51": 9.76,
    "45": 8.58,
    "18": 3.54,
    "10": 2.04,
    "79": 15.21,
    "34": 6.48,
    "58": 11.17,
    "71": 13.71,
    "62": 11.96,
    "38": 7.23,
    "60": 11.57,
    "54": 10.36,
    "22": 4.26,
    "9": 1.84,
    "6": 1.23,
    "53": 10.16,
    "37": 7.04,
    "21": 4.08,
    "69": 13.32,
    "56": 10.77,
    "25": 4.81,
    "47": 8.97,
    "57": 10.97,
    "83": 15.96,
    "67": 12.93,
    "63": 12.15,
    "80": 15.4,
    "2": 0.41,
    "8": 1.63,
    "84": 16.14,
    "76": 14.65,
    "68": 13.12,
    "77": 14.84,
    "15": 2.99,
    "13": 2.63,
    "73": 14.09,
    "35": 6.66,
    "48": 9.16,
    "64": 12.35,
    "33": 6.29,
    "39": 7.43,
    "19": 3.72,
    "42": 8.0,
    "52": 9.96,
    "29": 5.55,
    "50": 9.56,
    "70": 13.51,
    "14": 2.81,
    "32": 6.11,
    "43": 8.2,
    "4": 0.82,
    "44": 8.39,
    "23": 4.44,
    "7": 1.43,
    "55": 10.57,
    "16": 3.18,
    "36": 6.85,
    "1": 0.21,
    "75": 14.46,
    "49": 9.36
  },
  "39": {
    "61": 17.04,
    "82": 23.36,
    "31": 8.25,
    "27": 7.17,
    "78": 22.15,
    "72": 20.34,
    "5": 1.35,
    "26": 6.9,
    "3": 0.81,
    "46": 12.48,
    "59": 16.43,
    "20": 5.32,
    "11": 2.96,
    "66": 18.54,
    "30": 7.98,
    "17": 4.53,
    "65": 18.24,
    "24": 6.36,
    "40": 10.75,
    "41": 11.04,
    "81": 23.06,
    "28": 7.44,
    "12": 3.23,
    "74": 20.94,
    "51": 13.98,
    "45": 12.2,
    "18": 4.79,
    "10": 2.69,
    "79": 22.45,
    "34": 9.06,
    "58": 16.12,
    "71": 20.04,
    "62": 17.34,
    "38": 10.17,
    "60": 16.73,
    "54": 14.9,
    "22": 5.84,
    "9": 2.42,
    "6": 1.62,
    "53": 14.59,
    "37": 9.88,
    "21": 5.58,
    "69": 19.44,
    "56": 15.51,
    "25": 6.63,
    "47": 12.77,
    "57": 15.82,
    "83": 23.66,
    "67": 18.84,
    "63": 17.64,
    "80": 22.76,
    "2": 0.54,
    "8": 2.15,
    "84": 23.96,
    "76": 21.55,
    "68": 19.14,
    "77": 21.85,
    "15": 4.01,
    "13": 3.49,
    "73": 20.64,
    "35": 9.33,
    "48": 13.06,
    "64": 17.94,
    "33": 8.79,
    "39": 10.46,
    "19": 5.06,
    "42": 11.33,
    "52": 14.29,
    "29": 7.71,
    "50": 13.67,
    "70": 19.74,
    "14": 3.75,
    "32": 8.52,
    "43": 11.62,
    "4": 1.08,
    "44": 11.91,
    "23": 6.1,
    "7": 1.89,
    "55": 15.2,
    "16": 4.27,
    "36": 9.6,
    "1": 0.27,
    "75": 21.25,
    "49": 13.37
  },
  "19": {
    "61": 9.36,
    "82": 12.0,
    "31": 4.99,
    "27": 4.4,
    "78": 11.54,
    "72": 10.84,
    "5": 0.9,
    "26": 4.25,
    "3": 0.54,
    "46": 7.19,
    "59": 9.08,
    "20": 3.36,
    "11": 1.98,
    "66": 10.03,
    "30": 4.84,
    "17": 2.91,
    "65": 9.9,
    "24": 3.96,
    "40": 6.31,
    "41": 6.46,
    "81": 11.89,
    "28": 4.55,
    "12": 2.16,
    "74": 11.07,
    "51": 7.92,
    "45": 7.04,
    "18": 3.06,
    "10": 1.8,
    "79": 11.65,
    "34": 5.43,
    "58": 8.94,
    "71": 10.71,
    "62": 9.5,
    "38": 6.02,
    "60": 9.23,
    "54": 8.35,
    "22": 3.66,
    "9": 1.62,
    "6": 1.08,
    "53": 8.21,
    "37": 5.87,
    "21": 3.51,
    "69": 10.44,
    "56": 8.64,
    "25": 4.1,
    "47": 7.33,
    "57": 8.79,
    "83": 12.12,
    "67": 10.17,
    "63": 9.63,
    "80": 11.77,
    "2": 0.36,
    "8": 1.44,
    "84": 12.24,
    "76": 11.31,
    "68": 10.3,
    "77": 11.42,
    "15": 2.61,
    "13": 2.31,
    "73": 10.96,
    "35": 5.58,
    "48": 7.48,
    "64": 9.76,
    "33": 5.28,
    "39": 6.17,
    "19": 3.21,
    "42": 6.6,
    "52": 8.06,
    "29": 4.69,
    "50": 7.77,
    "70": 10.57,
    "14": 2.46,
    "32": 5.14,
    "43": 6.75,
    "4": 0.72,
    "44": 6.9,
    "23": 3.81,
    "7": 1.26,
    "55": 8.5,
    "16": 2.76,
    "36": 5.73,
    "1": 0.18,
    "75": 11.19,
    "49": 7.63
  },
  "42": {
    "61": 21.64,
    "82": 30.1,
    "31": 10.26,
    "27": 8.88,
    "78": 28.46,
    "72": 26.0,
    "5": 1.62,
    "26": 8.54,
    "3": 0.98,
    "46": 15.69,
    "59": 20.84,
    "20": 6.53,
    "11": 3.57,
    "66": 23.62,
    "30": 9.91,
    "17": 5.54,
    "65": 23.22,
    "24": 7.85,
    "40": 13.47,
    "41": 13.84,
    "81": 29.69,
    "28": 9.22,
    "12": 3.89,
    "74": 26.82,
    "51": 17.64,
    "45": 15.32,
    "18": 5.87,
    "10": 3.24,
    "79": 28.87,
    "34": 11.29,
    "58": 20.44,
    "71": 25.6,
    "62": 22.04,
    "38": 12.72,
    "60": 21.24,
    "54": 18.84,
    "22": 7.19,
    "9": 2.92,
    "6": 1.95,
    "53": 18.44,
    "37": 12.35,
    "21": 6.86,
    "69": 24.81,
    "56": 19.64,
    "25": 8.19,
    "47": 16.06,
    "57": 20.04,
    "83": 30.51,
    "67": 24.02,
    "63": 22.43,
    "80": 29.28,
    "2": 0.65,
    "8": 2.59,
    "84": 30.92,
    "76": 27.64,
    "68": 24.41,
    "77": 28.05,
    "15": 4.88,
    "13": 4.22,
    "73": 26.41,
    "35": 11.64,
    "48": 16.43,
    "64": 22.83,
    "33": 10.95,
    "39": 13.09,
    "19": 6.2,
    "42": 14.21,
    "52": 18.04,
    "29": 9.57,
    "50": 17.23,
    "70": 25.2,
    "14": 4.55,
    "32": 10.6,
    "43": 14.58,
    "4": 1.3,
    "44": 14.95,
    "23": 7.52,
    "7": 2.27,
    "55": 19.24,
    "16": 5.21,
    "36": 11.98,
    "1": 0.33,
    "75": 27.23,
    "49": 16.83
  },
  "52": {
    "61": 59.25,
    "82": 81.78,
    "31": 27.54,
    "27": 23.68,
    "78": 77.46,
    "72": 70.98,
    "5": 4.06,
    "26": 22.72,
    "3": 2.44,
    "46": 42.77,
    "59": 57.07,
    "20": 17.1,
    "11": 8.93,
    "66": 64.58,
    "30": 26.58,
    "17": 14.34,
    "65": 63.51,
    "24": 20.78,
    "40": 36.53,
    "41": 37.57,
    "81": 80.7,
    "28": 24.65,
    "12": 9.74,
    "74": 73.14,
    "51": 48.19,
    "45": 41.73,
    "18": 15.26,
    "10": 8.12,
    "79": 78.54,
    "34": 30.44,
    "58": 55.96,
    "71": 69.91,
    "62": 60.31,
    "38": 34.45,
    "60": 58.18,
    "54": 51.52,
    "22": 18.94,
    "9": 7.31,
    "6": 4.87,
    "53": 50.41,
    "37": 33.41,
    "21": 18.02,
    "69": 67.78,
    "56": 53.74,
    "25": 21.75,
    "47": 43.81,
    "57": 54.85,
    "83": 82.86,
    "67": 65.65,
    "63": 61.38,
    "80": 79.62,
    "2": 1.63,
    "8": 6.5,
    "84": 83.94,
    "76": 75.3,
    "68": 66.71,
    "77": 76.38,
    "15": 12.5,
    "13": 10.66,
    "73": 72.06,
    "35": 31.41,
    "48": 44.85,
    "64": 62.45,
    "33": 29.48,
    "39": 35.49,
    "19": 16.18,
    "42": 38.61,
    "52": 49.3,
    "29": 25.61,
    "50": 47.08,
    "70": 68.85,
    "14": 11.58,
    "32": 28.51,
    "43": 39.65,
    "4": 3.25,
    "44": 40.69,
    "23": 19.86,
    "7": 5.69,
    "55": 52.63,
    "16": 13.42,
    "36": 32.37,
    "1": 0.82,
    "75": 74.22,
    "49": 45.97
  },
  "29": {
    "61": 10.08,
    "82": 13.28,
    "31": 5.22,
    "27": 4.6,
    "78": 12.7,
    "72": 11.82,
    "5": 0.93,
    "26": 4.44,
    "3": 0.56,
    "46": 7.63,
    "59": 9.75,
    "20": 3.5,
    "11": 2.04,
    "66": 10.87,
    "30": 5.07,
    "17": 3.02,
    "65": 10.71,
    "24": 4.13,
    "40": 6.65,
    "41": 6.82,
    "81": 13.13,
    "28": 4.75,
    "12": 2.23,
    "74": 12.11,
    "51": 8.45,
    "45": 7.47,
    "18": 3.18,
    "10": 1.86,
    "79": 12.84,
    "34": 5.69,
    "58": 9.59,
    "71": 11.67,
    "62": 10.23,
    "38": 6.33,
    "60": 9.92,
    "54": 8.94,
    "22": 3.81,
    "9": 1.67,
    "6": 1.12,
    "53": 8.77,
    "37": 6.16,
    "21": 3.66,
    "69": 11.35,
    "56": 9.26,
    "25": 4.29,
    "47": 7.79,
    "57": 9.43,
    "83": 13.42,
    "67": 11.03,
    "63": 10.39,
    "80": 12.99,
    "2": 0.38,
    "8": 1.49,
    "84": 13.57,
    "76": 12.4,
    "68": 11.19,
    "77": 12.55,
    "15": 2.71,
    "13": 2.39,
    "73": 11.97,
    "35": 5.85,
    "48": 7.96,
    "64": 10.55,
    "33": 5.53,
    "39": 6.49,
    "19": 3.34,
    "42": 6.98,
    "52": 8.61,
    "29": 4.91,
    "50": 8.28,
    "70": 11.51,
    "14": 2.55,
    "32": 5.38,
    "43": 7.14,
    "4": 0.75,
    "44": 7.31,
    "23": 3.97,
    "7": 1.3,
    "55": 9.1,
    "16": 2.86,
    "36": 6.0,
    "1": 0.19,
    "75": 12.26,
    "49": 8.12
  },
  "50": {
    "61": 48.62,
    "82": 67.78,
    "31": 22.36,
    "27": 19.2,
    "78": 64.11,
    "72": 58.6,
    "5": 3.3,
    "26": 18.42,
    "3": 1.98,
    "46": 34.89,
    "59": 46.79,
    "20": 13.87,
    "11": 7.26,
    "66": 53.16,
    "30": 21.57,
    "17": 11.64,
    "65": 52.25,
    "24": 16.84,
    "40": 29.74,
    "41": 30.59,
    "81": 66.86,
    "28": 19.99,
    "12": 7.92,
    "74": 60.44,
    "51": 39.39,
    "45": 34.03,
    "18": 12.38,
    "10": 6.6,
    "79": 65.03,
    "34": 24.72,
    "58": 45.86,
    "71": 57.69,
    "62": 49.53,
    "38": 28.02,
    "60": 47.71,
    "54": 42.16,
    "22": 15.35,
    "9": 5.94,
    "6": 3.96,
    "53": 41.24,
    "37": 27.16,
    "21": 14.61,
    "69": 55.88,
    "56": 44.01,
    "25": 17.63,
    "47": 35.75,
    "57": 44.94,
    "83": 68.7,
    "67": 54.06,
    "63": 50.43,
    "80": 65.95,
    "2": 1.32,
    "8": 5.28,
    "84": 69.62,
    "76": 62.27,
    "68": 54.97,
    "77": 63.19,
    "15": 10.15,
    "13": 8.66,
    "73": 59.52,
    "35": 25.51,
    "48": 36.61,
    "64": 51.34,
    "33": 23.93,
    "39": 28.88,
    "19": 13.12,
    "42": 31.45,
    "52": 40.31,
    "29": 20.78,
    "50": 38.46,
    "70": 56.79,
    "14": 9.41,
    "32": 23.15,
    "43": 32.31,
    "4": 2.64,
    "44": 33.17,
    "23": 16.1,
    "7": 4.62,
    "55": 43.09,
    "16": 10.89,
    "36": 26.3,
    "1": 0.66,
    "75": 61.35,
    "49": 37.54
  },
  "32": {
    "61": 11.23,
    "82": 14.99,
    "31": 5.7,
    "27": 5.0,
    "78": 14.29,
    "72": 13.24,
    "5": 0.99,
    "26": 4.82,
    "3": 0.6,
    "46": 8.41,
    "59": 10.85,
    "20": 3.77,
    "11": 2.18,
    "66": 12.14,
    "30": 5.52,
    "17": 3.25,
    "65": 11.96,
    "24": 4.47,
    "40": 7.31,
    "41": 7.49,
    "81": 14.82,
    "28": 5.17,
    "12": 2.37,
    "74": 13.59,
    "51": 9.34,
    "45": 8.22,
    "18": 3.42,
    "10": 1.98,
    "79": 14.47,
    "34": 6.23,
    "58": 10.66,
    "71": 13.06,
    "62": 11.41,
    "38": 6.94,
    "60": 11.04,
    "54": 9.91,
    "22": 4.12,
    "9": 1.78,
    "6": 1.19,
    "53": 9.72,
    "37": 6.76,
    "21": 3.94,
    "69": 12.69,
    "56": 10.29,
    "25": 4.64,
    "47": 8.59,
    "57": 10.48,
    "83": 15.17,
    "67": 12.33,
    "63": 11.59,
    "80": 14.64,
    "2": 0.4,
    "8": 1.58,
    "84": 15.34,
    "76": 13.94,
    "68": 12.51,
    "77": 14.12,
    "15": 2.9,
    "13": 2.55,
    "73": 13.42,
    "35": 6.4,
    "48": 8.77,
    "64": 11.78,
    "33": 6.05,
    "39": 7.13,
    "19": 3.6,
    "42": 7.68,
    "52": 9.53,
    "29": 5.35,
    "50": 9.15,
    "70": 12.88,
    "14": 2.72,
    "32": 5.88,
    "43": 7.86,
    "4": 0.79,
    "44": 8.04,
    "23": 4.29,
    "7": 1.39,
    "55": 10.1,
    "16": 3.07,
    "36": 6.58,
    "1": 0.2,
    "75": 13.77,
    "49": 8.96
  },
  "43": {
    "61": 23.66,
    "82": 33.07,
    "31": 11.12,
    "27": 9.61,
    "78": 31.24,
    "72": 28.5,
    "5": 1.74,
    "26": 9.23,
    "3": 1.05,
    "46": 17.09,
    "59": 22.78,
    "20": 7.04,
    "11": 3.83,
    "66": 25.86,
    "30": 10.74,
    "17": 5.97,
    "65": 25.42,
    "24": 8.47,
    "40": 14.64,
    "41": 15.05,
    "81": 32.61,
    "28": 9.98,
    "12": 4.17,
    "74": 29.41,
    "51": 19.23,
    "45": 16.68,
    "18": 6.32,
    "10": 3.48,
    "79": 31.69,
    "34": 12.25,
    "58": 22.34,
    "71": 28.06,
    "62": 24.1,
    "38": 13.82,
    "60": 23.22,
    "54": 20.56,
    "22": 7.76,
    "9": 3.13,
    "6": 2.09,
    "53": 20.12,
    "37": 13.41,
    "21": 7.4,
    "69": 27.18,
    "56": 21.45,
    "25": 8.85,
    "47": 17.49,
    "57": 21.89,
    "83": 33.52,
    "67": 26.3,
    "63": 24.54,
    "80": 32.15,
    "2": 0.7,
    "8": 2.78,
    "84": 33.98,
    "76": 30.32,
    "68": 26.74,
    "77": 30.78,
    "15": 5.25,
    "13": 4.53,
    "73": 28.95,
    "35": 12.63,
    "48": 17.9,
    "64": 24.98,
    "33": 11.87,
    "39": 14.23,
    "19": 6.68,
    "42": 15.45,
    "52": 19.68,
    "29": 10.36,
    "50": 18.79,
    "70": 27.62,
    "14": 4.89,
    "32": 11.5,
    "43": 15.86,
    "4": 1.39,
    "44": 16.27,
    "23": 8.12,
    "7": 2.44,
    "55": 21.01,
    "16": 5.61,
    "36": 13.01,
    "1": 0.35,
    "75": 29.87,
    "49": 18.35
  },
  "44": {
    "61": 26.01,
    "82": 36.47,
    "31": 12.13,
    "27": 10.47,
    "78": 34.43,
    "72": 31.38,
    "5": 1.88,
    "26": 10.06,
    "3": 1.13,
    "46": 18.71,
    "59": 25.03,
    "20": 7.65,
    "11": 4.13,
    "66": 28.45,
    "30": 11.72,
    "17": 6.47,
    "65": 27.96,
    "24": 9.23,
    "40": 16.01,
    "41": 16.46,
    "81": 35.96,
    "28": 10.89,
    "12": 4.5,
    "74": 32.4,
    "51": 21.09,
    "45": 18.26,
    "18": 6.87,
    "10": 3.75,
    "79": 34.94,
    "34": 13.38,
    "58": 24.54,
    "71": 30.89,
    "62": 26.5,
    "38": 15.11,
    "60": 25.52,
    "54": 22.57,
    "22": 8.44,
    "9": 3.38,
    "6": 2.25,
    "53": 22.07,
    "37": 14.66,
    "21": 8.05,
    "69": 29.91,
    "56": 23.55,
    "25": 9.64,
    "47": 19.16,
    "57": 24.04,
    "83": 36.98,
    "67": 28.94,
    "63": 26.98,
    "80": 35.45,
    "2": 0.75,
    "8": 3.0,
    "84": 37.49,
    "76": 33.41,
    "68": 29.42,
    "77": 33.92,
    "15": 5.69,
    "13": 4.9,
    "73": 31.89,
    "35": 13.79,
    "48": 19.61,
    "64": 27.47,
    "33": 12.96,
    "39": 15.56,
    "19": 7.26,
    "42": 16.91,
    "52": 21.58,
    "29": 11.3,
    "50": 20.6,
    "70": 30.4,
    "14": 5.29,
    "32": 12.55,
    "43": 17.36,
    "4": 1.5,
    "44": 17.81,
    "23": 8.83,
    "7": 2.63,
    "55": 23.06,
    "16": 6.08,
    "36": 14.2,
    "1": 0.38,
    "75": 32.9,
    "49": 20.1
  },
  "23": {
    "61": 9.41,
    "82": 12.1,
    "31": 5.05,
    "27": 4.46,
    "78": 11.63,
    "72": 10.92,
    "5": 0.92,
    "26": 4.31,
    "3": 0.55,
    "46": 7.26,
    "59": 9.13,
    "20": 3.41,
    "11": 2.02,
    "66": 10.09,
    "30": 4.9,
    "17": 2.96,
    "65": 9.96,
    "24": 4.01,
    "40": 6.38,
    "41": 6.53,
    "81": 11.98,
    "28": 4.61,
    "12": 2.2,
    "74": 11.15,
    "51": 7.98,
    "45": 7.11,
    "18": 3.11,
    "10": 1.83,
    "79": 11.75,
    "34": 5.5,
    "58": 8.99,
    "71": 10.78,
    "62": 9.55,
    "38": 6.09,
    "60": 9.27,
    "54": 8.41,
    "22": 3.71,
    "9": 1.65,
    "6": 1.1,
    "53": 8.27,
    "37": 5.94,
    "21": 3.56,
    "69": 10.51,
    "56": 8.7,
    "25": 4.16,
    "47": 7.41,
    "57": 8.84,
    "83": 12.22,
    "67": 10.23,
    "63": 9.68,
    "80": 11.86,
    "2": 0.37,
    "8": 1.47,
    "84": 12.34,
    "76": 11.39,
    "68": 10.37,
    "77": 11.51,
    "15": 2.65,
    "13": 2.35,
    "73": 11.04,
    "35": 5.65,
    "48": 7.55,
    "64": 9.82,
    "33": 5.35,
    "39": 6.23,
    "19": 3.26,
    "42": 6.67,
    "52": 8.13,
    "29": 4.76,
    "50": 7.84,
    "70": 10.64,
    "14": 2.5,
    "32": 5.2,
    "43": 6.82,
    "4": 0.74,
    "44": 6.97,
    "23": 3.86,
    "7": 1.29,
    "55": 8.56,
    "16": 2.8,
    "36": 5.79,
    "1": 0.19,
    "75": 11.27,
    "49": 7.7
  },
  "55": {
    "61": 76.61,
    "82": 104.42,
    "31": 36.35,
    "27": 31.33,
    "78": 99.11,
    "72": 91.14,
    "5": 5.4,
    "26": 30.07,
    "3": 3.24,
    "46": 55.89,
    "59": 73.89,
    "20": 22.69,
    "11": 11.87,
    "66": 83.22,
    "30": 35.09,
    "17": 19.04,
    "65": 81.9,
    "24": 27.57,
    "40": 47.93,
    "41": 49.25,
    "81": 103.1,
    "28": 32.58,
    "12": 12.95,
    "74": 93.8,
    "51": 62.73,
    "45": 54.56,
    "18": 20.26,
    "10": 10.79,
    "79": 100.44,
    "34": 40.11,
    "58": 72.5,
    "71": 89.82,
    "62": 77.93,
    "38": 45.27,
    "60": 75.29,
    "54": 66.91,
    "22": 25.13,
    "9": 9.71,
    "6": 6.48,
    "53": 65.52,
    "37": 43.95,
    "21": 23.91,
    "69": 87.18,
    "56": 69.71,
    "25": 28.82,
    "47": 57.21,
    "57": 71.1,
    "83": 105.75,
    "67": 84.54,
    "63": 79.25,
    "80": 101.77,
    "2": 2.16,
    "8": 8.63,
    "84": 107.08,
    "76": 96.46,
    "68": 85.86,
    "77": 97.78,
    "15": 16.6,
    "13": 14.17,
    "73": 92.47,
    "35": 41.36,
    "48": 58.54,
    "64": 80.57,
    "33": 38.86,
    "39": 46.6,
    "19": 21.48,
    "42": 50.58,
    "52": 64.12,
    "29": 33.84,
    "50": 61.33,
    "70": 88.5,
    "14": 15.39,
    "32": 37.6,
    "43": 51.91,
    "4": 4.32,
    "44": 53.23,
    "23": 26.35,
    "7": 7.56,
    "55": 68.31,
    "16": 17.82,
    "36": 42.62,
    "1": 1.08,
    "75": 95.13,
    "49": 59.94
  },
  "36": {
    "61": 13.9,
    "82": 18.87,
    "31": 6.86,
    "27": 5.98,
    "78": 17.93,
    "72": 16.52,
    "5": 1.15,
    "26": 5.76,
    "3": 0.69,
    "46": 10.28,
    "59": 13.42,
    "20": 4.46,
    "11": 2.53,
    "66": 15.09,
    "30": 6.64,
    "17": 3.82,
    "65": 14.85,
    "24": 5.31,
    "40": 8.89,
    "41": 9.12,
    "81": 18.63,
    "28": 6.2,
    "12": 2.76,
    "74": 16.99,
    "51": 11.48,
    "45": 10.05,
    "18": 4.04,
    "10": 2.3,
    "79": 18.16,
    "34": 7.52,
    "58": 13.18,
    "71": 16.28,
    "62": 14.14,
    "38": 8.43,
    "60": 13.67,
    "54": 12.21,
    "22": 4.89,
    "9": 2.07,
    "6": 1.38,
    "53": 11.96,
    "37": 8.2,
    "21": 4.67,
    "69": 15.8,
    "56": 12.69,
    "25": 5.53,
    "47": 10.51,
    "57": 12.94,
    "83": 19.1,
    "67": 15.33,
    "63": 14.38,
    "80": 18.4,
    "2": 0.46,
    "8": 1.84,
    "84": 19.34,
    "76": 17.46,
    "68": 15.57,
    "77": 17.69,
    "15": 3.4,
    "13": 2.97,
    "73": 16.75,
    "35": 7.75,
    "48": 10.74,
    "64": 14.62,
    "33": 7.3,
    "39": 8.66,
    "19": 4.25,
    "42": 9.36,
    "52": 11.72,
    "29": 6.42,
    "50": 11.23,
    "70": 16.04,
    "14": 3.19,
    "32": 7.08,
    "43": 9.59,
    "4": 0.92,
    "44": 9.82,
    "23": 5.1,
    "7": 1.61,
    "55": 12.45,
    "16": 3.61,
    "36": 7.97,
    "1": 0.23,
    "75": 17.22,
    "49": 10.99
  },
  "49": {
    "61": 43.81,
    "82": 61.35,
    "31": 20.09,
    "27": 17.25,
    "78": 57.95,
    "72": 52.84,
    "5": 2.98,
    "26": 16.54,
    "3": 1.79,
    "46": 31.37,
    "59": 42.15,
    "20": 12.46,
    "11": 6.55,
    "66": 47.92,
    "30": 19.38,
    "17": 10.47,
    "65": 47.1,
    "24": 15.12,
    "40": 26.73,
    "41": 27.5,
    "81": 60.5,
    "28": 17.96,
    "12": 7.14,
    "74": 54.54,
    "51": 35.44,
    "45": 30.6,
    "18": 11.13,
    "10": 5.95,
    "79": 58.8,
    "34": 22.21,
    "58": 41.31,
    "71": 52.02,
    "62": 44.63,
    "38": 25.18,
    "60": 42.99,
    "54": 37.96,
    "22": 13.79,
    "9": 5.36,
    "6": 3.57,
    "53": 37.12,
    "37": 24.4,
    "21": 13.13,
    "69": 50.38,
    "56": 39.64,
    "25": 15.83,
    "47": 32.15,
    "57": 40.48,
    "83": 62.2,
    "67": 48.74,
    "63": 45.45,
    "80": 59.65,
    "2": 1.19,
    "8": 4.76,
    "84": 63.06,
    "76": 56.24,
    "68": 49.56,
    "77": 57.1,
    "15": 9.14,
    "13": 7.81,
    "73": 53.69,
    "35": 22.92,
    "48": 32.92,
    "64": 46.27,
    "33": 21.5,
    "39": 25.95,
    "19": 11.8,
    "42": 28.28,
    "52": 36.28,
    "29": 18.67,
    "50": 34.6,
    "70": 51.2,
    "14": 8.47,
    "32": 20.79,
    "43": 29.05,
    "4": 2.38,
    "44": 29.82,
    "23": 14.46,
    "7": 4.17,
    "55": 38.8,
    "16": 9.8,
    "36": 23.63,
    "1": 0.6,
    "75": 55.39,
    "49": 33.76
  }
}
"""

  # Load premium slab JSON and build lookup %{age :: integer => %{tenure :: integer => rate :: float}}
  load_premium_slab = fn ->
    txt = premium_slab_json
    case Jason.decode(txt) do
      {:ok, data} ->
        to_int = fn
          x when is_integer(x) -> x
          x when is_float(x) -> trunc(x)
          x when is_binary(x) ->
            x
            |> String.replace(~r/[^0-9\-]/, "")
            |> case do
              "" -> nil
              s -> try do String.to_integer(s) rescue _ -> nil end
            end
          _ -> nil
        end

        to_float = fn
          x when is_number(x) -> x * 1.0
          x when is_binary(x) ->
            x
            |> String.replace(~r/[^0-9.\-]/, "")
            |> case do
              "" -> 0.0
              s -> try do String.to_float(s) rescue _ -> 0.0 end
            end
          _ -> 0.0
        end

        build_by_age = fn by_age_map ->
          Enum.reduce(by_age_map, %{}, fn {age_k, tenure_map}, acc ->
            case to_int.(age_k) do
              nil -> acc
              age_i ->
                inner =
                  Enum.reduce(tenure_map || %{}, %{}, fn {ten_k, rate_v}, m ->
                    case to_int.(ten_k) do
                      nil -> m
                      ten_i -> Map.put(m, ten_i, to_float.(rate_v))
                    end
                  end)
                Map.put(acc, age_i, inner)
            end
          end)
        end

        cond do
          is_list(data) ->
            # Expect list of %{"age" => a, "tenure" => t, "rate" => r}
            Enum.reduce(data, %{}, fn row, acc ->
              age_i = to_int.(Map.get(row, "age"))
              ten_i = to_int.(Map.get(row, "tenure"))
              rate_f = to_float.(Map.get(row, "rate"))
              if is_nil(age_i) or is_nil(ten_i) do
                acc
              else
                inner = Map.get(acc, age_i, %{})
                Map.put(acc, age_i, Map.put(inner, ten_i, rate_f))
              end
            end)

          is_map(data) and Map.has_key?(data, "by_age") ->
            build_by_age.(Map.get(data, "by_age") || %{})

          is_map(data) and Map.has_key?(data, "by_tenure") ->
            # Transpose tenure->age into age->tenure
            by_tenure = Map.get(data, "by_tenure") || %{}
            Enum.reduce(by_tenure, %{}, fn {ten_k, age_map}, acc ->
              ten_i = to_int.(ten_k)
              Enum.reduce(age_map || %{}, acc, fn {age_k, rate_v}, acc2 ->
                case {to_int.(age_k), ten_i} do
                  {nil, _} -> acc2
                  {_age_i, nil} -> acc2
                  {age_i, ten_i2} ->
                    inner = Map.get(acc2, age_i, %{})
                    Map.put(acc2, age_i, Map.put(inner, ten_i2, to_float.(rate_v)))
                end
              end)
            end)

          is_map(data) ->
            # Assume already age -> tenure -> rate
            build_by_age.(data)

          true ->
            %{}
        end

      _ ->
        %{}
    end
  end

  premium_slab_index = load_premium_slab.()

  get_premium_rate = fn a, t ->
    age_i = if is_number(a), do: trunc(a), else: 0
    tenure_i = if is_number(t), do: trunc(Float.round(t * 1.0)), else: 0
    case Map.get(premium_slab_index, age_i) do
      %{} = m -> Map.get(m, tenure_i, 0.0)
      _ -> 0.0
    end
  end

  # Compute insurance using premium rate from slab (per 1000 of loan amount)
  compute_insurance = fn ->
    rate_from_slab =
      if manual_premium_rate > 0 do
        manual_premium_rate
      else
        get_premium_rate.(age, tenure_months_apr)
      end
    premium = (rate_from_slab * loan_amount_apr) / 1000.0
    %{premium: premium, rate: rate_from_slab, age: age, tenure: tenure_months_apr}
  end

  ins = compute_insurance.()
  insurance_base = ins.premium
  insurance_gst = insurance_base * 0.18
  insurance_amount = insurance_base + insurance_gst
  insurance_rate = ins.rate

  sanction_amount = loan_amount_apr

  # PF with GST
  pf1 = 0.0075 * sanction_amount
  pf2 = 0.0225 * sanction_amount
  pf1_with_gst = pf1 + 0.18 * pf1
  pf2_with_gst = pf2 + 0.18 * pf2
  pf_total = pf1_with_gst + pf2_with_gst + 283.0

  # Round-to-nearest whole for money fields
  sanction_amount_r = round(sanction_amount)
  pf1_with_gst_r = round(pf1_with_gst)
  pf2_with_gst_r = round(pf2_with_gst)
  pf_total_r = round(pf1_with_gst_r + pf2_with_gst_r + 283.0)
  insurance_amount_r = round(insurance_amount)
  monthly_emi_r = round(monthly_emi)

  # Net disbursed (rounded)
  net_disbursed_r = max(sanction_amount_r - (pf_total_r + insurance_amount_r), 0)

  # APR solve (bisection)
  solve_rate = fn n, pmt, pv ->
    cond do
      n <= 0 or pmt <= 0 or pv <= 0 -> 0.0
      true ->
        f = fn r -> if r == 0.0, do: pv - pmt * n, else: pv - pmt * (1.0 - :math.pow(1.0 + r, -n)) / r end
        {lo, hi, itr, eps} = {0.0, 0.10, 80, 1.0e-10}
        initial = f.(0.0000001)
        sign = if initial >= 0, do: 1, else: -1
        {r_lo, r_hi} =
          Enum.reduce_while(1..itr, {lo, hi}, fn _, {a, b} ->
            mid = (a + b) / 2.0
            v = f.(mid) * sign
            cond do
              abs(v) < eps or abs(b - a) < eps -> {:halt, {a, b}}
              v > 0 -> {:cont, {mid, b}}
              true -> {:cont, {a, mid}}
            end
          end)
        (r_lo + r_hi) / 2.0
    end
  end

  apr_monthly = solve_rate.(round(tenure_months_apr), monthly_emi_r, net_disbursed_r * 1.0)
  apr_pct = Float.round(apr_monthly * 1200.0, 2)

  apr_rows = [
    ["Sanction Amount", sanction_amount_r],
    ["Processing Fee (0.75%)", pf1_with_gst_r],
    ["Monitoring Fee (2.25%)", pf2_with_gst_r],
    ["Processing Fee Total (PF + GST + 283)", pf_total_r],
    ["Insurance Premium", insurance_amount_r],
    ["Premium Rate", Float.round(insurance_rate * 1.0, 2)],
    ["Net Disbursement Amount", net_disbursed_r],
    ["ROI % (Annual)", Float.round(roi_annual_apr * 1.0, 2)],
    ["APR %", apr_pct],
    ["Loan Tenure (months)", to_string(round(tenure_months_apr))],
    ["EMI", monthly_emi_r],
    ["Age", to_string(ins.age)],
    ["Loan Amount", round(loan_amount_apr)]
  ]

  # Safe call to summary function (provided by low-code platform runtime)
  # Wrapped in try/rescue to prevent crashes if function is not available
  try do
    # Duplicate APR table output disabled
    # summary(info, "APR - DETAILS", :table, [["Metric", "Value"] | apr_rows])
    info
  rescue
    UndefinedFunctionError ->
      # summary function not available - return info without displaying table
      info
    _ ->
      # Any other error - return info safely
      info
  end
# end
#
# info = apr_details.(info)
# info
else
  info
end
