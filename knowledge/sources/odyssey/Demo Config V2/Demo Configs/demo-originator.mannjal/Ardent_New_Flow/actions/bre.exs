# =============================================================================
# ACPL UBL — bre.exs  (SELF-CONTAINED — wire THIS file in Dash)
# Structure/idioms mirror the canonical A UBL/bre_summary.exs:
#   comprehensive_cleanup (top) + final_cleanup (bottom); util fns; summary_title;
#   rows = [name, result, [badge,label], action, policy]; standalone summary() cards.
# A BRE renders EVALUATED RULES ONLY. The deviation matrix is a code-side lookup
# used to compose Actions/Next Steps — it is never rendered as a table.
# Local harness: test/demo_run.exs (golden / migration / invalid seeds).
# =============================================================================

################################ BRE LOGIC START #################################

# ---- ApplicationAttachment cleanup (verbatim from reference) -----------------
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
        |> Enum.reduce(%{}, fn {k, v}, acc -> Map.put(acc, k, cleanup_fn.(cleanup_fn, v)) end)

      Map.merge(value, cleaned_struct)

    is_list(value) ->
      Enum.map(value, fn item -> cleanup_fn.(cleanup_fn, item) end)

    is_map(value) ->
      Enum.reduce(value, %{}, fn {k, v}, acc -> Map.put(acc, k, cleanup_fn.(cleanup_fn, v)) end)

    true ->
      value
  end
end

info = comprehensive_cleanup.(comprehensive_cleanup, info)
info = Map.delete(info, :application_attachments)
# Dash supplies prior action output when this BRE is rerun. Start the main BRE
# from application data only, while keeping the top-level accumulators required
# by the core summary()/check() helpers.
info =
  info
  |> Map.delete("summary")
  |> Map.delete("checks")
  |> Map.put(:summary, [])
  |> Map.put(:checks, [])

bre_base_info = info

# ---- Entities ----------------------------------------------------------------
application = info.application || %{}
companies = Map.get(application, :companies, []) || []
partnership_firms = Map.get(application, :partnership_firms, []) || []
sole_proprietorships = Map.get(application, :sole_proprietorships, []) || []
entities = sole_proprietorships ++ partnership_firms ++ companies

# Coerce nil / list / struct to a plain map (Dash returns some has_one as lists)
as_map = fn
  m when is_map(m) -> m
  [h | _] when is_map(h) -> h
  _ -> %{}
end

udf = fn data -> d = as_map.(data); Map.get(d, :udfd, %{}) || Map.get(d, "udfd", %{}) || %{} end
get2 = fn m, a, s -> mm = as_map.(m); Map.get(mm, a) || Map.get(mm, s) end

# Indian-format ₹ (reference formats loan amounts with a thousands separator)
inr = fn v ->
  n = if is_number(v), do: v, else: 0
  s = n |> round() |> abs() |> Integer.to_string()
  {head, tail} =
    if String.length(s) > 3,
      do: {String.slice(s, 0..(String.length(s) - 4)), String.slice(s, -3, 3)},
      else: {"", s}

  head_grouped = head |> String.reverse() |> String.replace(~r/(\d{2})(?=\d)/, "\\1,") |> String.reverse()
  "₹" <> if(head == "", do: tail, else: head_grouped <> "," <> tail)
end

fmt = fn
  v when is_float(v) -> if v == Float.round(v), do: Integer.to_string(round(v)), else: Float.to_string(Float.round(v, 1))
  v when is_number(v) -> to_string(v)
  _ -> "—"
end

to_num = fn v ->
  cond do
    is_number(v) -> v * 1.0
    is_binary(v) ->
      case Float.parse(String.replace(v, ~r/[^0-9.\-]/, "")) do
        {n, _} -> n
        :error -> nil
      end
    true -> nil
  end
end

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"]

badge_pass = ["badge-success", "Pass"]
badge_dev = ["badge-warning", "Deviation"]
badge_fail = ["badge-error", "Failed"]
badge_incomplete = ["badge-info", "Incomplete"]
badge_action = ["badge-info", "Action"]

# -----------------------------------------------------------------------------
# BRE action forms (same pattern as Muthoot HF reference):
#   • Manage Applicants → Upload (sole proprietorship create/edit)
#   • Raise/Record Deviation → pre-sanction deviations form
# Appended to ELIGIBILITY ASSESSMENT table rows below.
# -----------------------------------------------------------------------------

create_sole_prop_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    app_id = Map.get(application, :id) || Map.get(application, "id")
    sole_props =
      Map.get(application, :sole_proprietorships, []) ||
        Map.get(application, "sole_proprietorships") ||
        []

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

            case record_id do
              nil -> to_string(System.unique_integer([:positive]))
              other -> to_string(other)
            end
          end,
          columns: [
            %{
              label: "Name(Applicant Type)",
              render: fn record ->
                name = Map.get(record, :name) || Map.get(record, "name") || "-"
                applicant_type = Map.get(record, :applicant_type) || Map.get(record, "applicant_type")

                case {name, applicant_type} do
                  {"-", _} -> "-"
                  {name_val, nil} -> name_val
                  {name_val, type} -> "#{name_val} (#{type})"
                end
              end
            },
            %{
              label: "Mobile",
              render: fn record ->
                Map.get(record, :mobile_number) || Map.get(record, "mobile_number") || "-"
              end
            },
            %{
              label: "Gender",
              render: fn record ->
                Map.get(record, :gender) || Map.get(record, "gender") || "-"
              end
            },
            AttachmentHelpers.column("sole_proprietorships")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SoleProprietorship.SoleProprietorshipLive.FormComponent,
              inner_id: "sole-proprietorship-" <> to_string(app_id || :new),
              layout_key: "sole_proprietorships",
              module_assigns: %{application_id: app_id}
            ],
            on_new: fn _context ->
              %{action: :new, module_assigns: %{application_id: app_id}}
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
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
            [
              "text",
              "Review existing sole proprietorships and add or edit records.",
              [class: "text-xs text-gray-500 pb-2"]
            ],
            table_form
          ]
        ]
      ]
    ]
  end
end

create_sole_prop_encoded = create_sole_prop_ast |> Macro.to_string() |> Base.encode64()

# ---- KYC Upload form ----
sole_prop_kyc_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    sole_props =
      Map.get(application, :sole_proprietorships, []) ||
        Map.get(application, "sole_proprietorships") ||
        []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

        kyc_infos =
          case Map.get(sp, :sole_proprietorship_kyc_info) || Map.get(sp, "sole_proprietorship_kyc_info") do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "KYC Info",
              records: kyc_infos,
              row_id: fn record ->
                (Map.get(record, :id) || Map.get(record, "id") || to_string(System.unique_integer([:positive])))
                |> to_string()
              end,
              columns: [
                %{
                  label: "Document Type",
                  render: fn record ->
                    Map.get(record, :document_type) || Map.get(record, "document_type") || "-"
                  end
                },
                %{
                  label: "Document UID",
                  render: fn record ->
                    Map.get(record, :document_uid) || Map.get(record, "document_uid") || "-"
                  end
                },
                %{
                  label: "Verification",
                  render: fn record ->
                    Map.get(record, :verification_status) || Map.get(record, "verification_status") || "-"
                  end
                },
                AttachmentHelpers.column("sole_proprietorship_kyc_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.KycInfoLive.FormComponent,
                  inner_id: "kyc-info-" <> tab_id,
                  layout_key: "sole_proprietorship_kyc_info",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: sp_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: sp_name
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: sp_name,
                      kyc_info: record
                    }
                  }
                end
              }
            }
          ]

        [
          "kyc-info-" <> tab_id,
          ["text", sp_name],
          [
            "multi",
            [
              ["text", "Capture KYC documents for this proprietor.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [
            [
              "no-kyc-info",
              ["text", "No Sole Proprietors"],
              ["text", "Create a sole proprietorship before adding KYC."]
            ]
          ]

        data ->
          data
      end

    [["sole-prop-kyc", ["text", "KYC Information"], ["tabs", tabs]]]
  end
end

sole_prop_kyc_info_encoded = sole_prop_kyc_info_ast |> Macro.to_string() |> Base.encode64()

# ---- Bureau / Credit Upload form ----
sole_prop_credit_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    sole_props =
      Map.get(application, :sole_proprietorships, []) ||
        Map.get(application, "sole_proprietorships") ||
        []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

        credit_infos =
          case Map.get(sp, :sole_proprietorship_credit_info) || Map.get(sp, "sole_proprietorship_credit_info") do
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
              row_id: fn record ->
                (Map.get(record, :id) || Map.get(record, "id") || to_string(System.unique_integer([:positive])))
                |> to_string()
              end,
              columns: [
                %{
                  label: "Bureau",
                  render: fn record ->
                    Map.get(record, :credit_bureau) || Map.get(record, "credit_bureau") || "-"
                  end
                },
                %{
                  label: "Score",
                  render: fn record ->
                    Map.get(record, :credit_score) || Map.get(record, "credit_score") || "-"
                  end
                },
                AttachmentHelpers.column("sole_proprietorship_credit_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.CreditInfoLive.FormComponent,
                  inner_id: "credit-info-" <> tab_id,
                  layout_key: "sole_proprietorship_credit_info",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: sp_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: sp_name
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: sp_name,
                      credit_info: record
                    }
                  }
                end
              }
            }
          ]

        [
          "credit-info-" <> tab_id,
          ["text", sp_name],
          [
            "multi",
            [
              ["text", "Capture bureau pulls and scores for this proprietor.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [
            [
              "no-credit-info",
              ["text", "No Sole Proprietors"],
              ["text", "Create a sole proprietorship before adding credit information."]
            ]
          ]

        data ->
          data
      end

    [["sole-prop-credit", ["text", "Credit Information"], ["tabs", tabs]]]
  end
end

sole_prop_credit_info_encoded = sole_prop_credit_info_ast |> Macro.to_string() |> Base.encode64()

# ---- Existing Loans form (DPD / obligations / loan status) ----
sole_prop_existing_loans_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    sole_props =
      Map.get(application, :sole_proprietorships, []) ||
        Map.get(application, "sole_proprietorships") ||
        []

    tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

        credit_infos =
          case Map.get(sp, :sole_proprietorship_credit_info) || Map.get(sp, "sole_proprietorship_credit_info") do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        Enum.map(credit_infos, fn info ->
          credit_info_id = Map.get(info, :id) || Map.get(info, "id")
          credit_bureau = Map.get(info, :credit_bureau) || Map.get(info, "credit_bureau")
          sp_id = Map.get(sp, :id) || Map.get(sp, "id")
          tab_id = to_string(credit_info_id || :new)

          loans =
            case Map.get(info, :sole_proprietorship_existing_loans) || Map.get(info, "sole_proprietorship_existing_loans") do
              list when is_list(list) -> list
              %{} = loan -> [loan]
              _ -> []
            end

          table_form =
            [
              "table_form",
              %{
                title: "Existing Loans",
                records: loans,
                row_id: fn record ->
                  (Map.get(record, :id) || Map.get(record, "id") || to_string(System.unique_integer([:positive])))
                  |> to_string()
                end,
                columns: [
                  %{
                    label: "Lender",
                    render: fn record ->
                      Map.get(record, :lender_name) || Map.get(record, "lender_name") || "-"
                    end
                  },
                  %{
                    label: "Status",
                    render: fn record ->
                      Map.get(record, :loan_status) || Map.get(record, "loan_status") || "-"
                    end
                  },
                  %{
                    label: "Max DPD",
                    render: fn record ->
                      Map.get(record, :dpd_over_30_in_12m) || Map.get(record, "dpd_over_30_in_12m") || "-"
                    end
                  },
                  AttachmentHelpers.column("sole_proprietorship_existing_loans")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.SoleProprietorship.ExistingLoansLive.FormComponent,
                    inner_id: "existing-loans-" <> tab_id,
                    layout_key: "sole_proprietorship_existing_loans",
                    module_assigns: %{
                      sole_proprietorship_id: sp_id,
                      sole_proprietorship_name: sp_name,
                      sole_proprietorship_credit_info_id: credit_info_id,
                      sole_proprietorship_credit_bureau: credit_bureau
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_credit_info_id: credit_info_id,
                        sole_proprietorship_credit_bureau: credit_bureau
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_credit_info_id: credit_info_id,
                        sole_proprietorship_credit_bureau: credit_bureau,
                        existing_loans: record
                      }
                    }
                  end
                }
              }
            ]

          [
            "existing-loans-" <> tab_id,
            ["text", sp_name],
            [
              "multi",
              [
                ["text", "Capture existing-loan DPD, status and obligations for this proprietor.", [class: "text-xs text-gray-500 pb-2"]],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [
            [
              "no-existing-loans",
              ["text", "No Credit Info"],
              ["text", "Create credit information first, then add existing loans."]
            ]
          ]

        data ->
          data
      end

    [["sole-prop-existing-loans", ["text", "Existing Loans"], ["tabs", tabs]]]
  end
end

sole_prop_existing_loans_encoded = sole_prop_existing_loans_ast |> Macro.to_string() |> Base.encode64()

# ---- Banking Upload form ----
sole_prop_bank_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    sole_props =
      Map.get(application, :sole_proprietorships, []) ||
        Map.get(application, "sole_proprietorships") ||
        []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

        financial_info =
          case Map.get(sp, :sole_proprietorship_financial_info) || Map.get(sp, "sole_proprietorship_financial_info") do
            list when is_list(list) -> List.first(list)
            %{} = info -> info
            _ -> nil
          end

        financial_info_id =
          if financial_info,
            do: Map.get(financial_info, :id) || Map.get(financial_info, "id"),
            else: nil

        bank_accounts =
          case financial_info do
            nil ->
              []

            info ->
              case Map.get(info, :sole_proprietorship_bank_accounts) ||
                     Map.get(info, "sole_proprietorship_bank_accounts") do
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
              row_id: fn record ->
                (Map.get(record, :id) || Map.get(record, "id") || to_string(System.unique_integer([:positive])))
                |> to_string()
              end,
              columns: [
                %{
                  label: "Bank",
                  render: fn record ->
                    Map.get(record, :bank_name) || Map.get(record, "bank_name") || "-"
                  end
                },
                %{
                  label: "Account Number",
                  render: fn record ->
                    Map.get(record, :account_number) || Map.get(record, "account_number") || "-"
                  end
                },
                %{
                  label: "Type",
                  render: fn record ->
                    Map.get(record, :account_type) || Map.get(record, "account_type") || "-"
                  end
                },
                AttachmentHelpers.column("sole_proprietorship_bank_accounts")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.FormComponent,
                  inner_id: "bank-account-" <> tab_id,
                  layout_key: "sole_proprietorship_bank_accounts",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: sp_name,
                    sole_proprietorship_financial_info_id: financial_info_id
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: sp_name,
                      sole_proprietorship_financial_info_id: financial_info_id
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: sp_name,
                      sole_proprietorship_financial_info_id: financial_info_id,
                      sole_proprietorship_bank_account: record
                    }
                  }
                end
              }
            }
          ]

        [
          "bank-accounts-" <> tab_id,
          ["text", sp_name],
          [
            "multi",
            [
              ["text", "Capture bank accounts for this proprietor.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [
            [
              "no-bank-info",
              ["text", "No Sole Proprietors"],
              ["text", "Create a sole proprietorship before adding banking information."]
            ]
          ]

        data ->
          data
      end

    [["sole-prop-bank", ["text", "Banking Information"], ["tabs", tabs]]]
  end
end

sole_prop_bank_info_encoded = sole_prop_bank_info_ast |> Macro.to_string() |> Base.encode64()

# ---- Loan Requirement Upload form ----
loan_requirement_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    app_id = Map.get(application, :id) || Map.get(application, "id")

    loan_requirement =
      Map.get(application, :loan_requirement) ||
        Map.get(application, "loan_requirement")

    records =
      case loan_requirement do
        nil -> []
        record -> [record]
      end

    format_money = fn value ->
      case value do
        %Money{} = money ->
          Money.to_string(money)

        %{amount: amount, currency: currency} when is_number(amount) and is_atom(currency) ->
          Money.to_string(%Money{amount: trunc(amount), currency: currency})

        %{amount: amount} when is_number(amount) ->
          Money.to_string(%Money{amount: trunc(amount), currency: :INR})

        %{"amount" => amount} when is_number(amount) ->
          Money.to_string(%Money{amount: trunc(amount), currency: :INR})

        n when is_number(n) ->
          to_string(n)

        nil ->
          "-"

        other ->
          to_string(other)
      end
    end

    table_form =
      [
        "table_form",
        %{
          title: "Loan Requirement",
          records: records,
          row_id: fn record ->
            (Map.get(record, :id) || Map.get(record, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Applied Amount",
              render: fn record ->
                format_money.(
                  Map.get(record, :applied_loan_amount) || Map.get(record, "applied_loan_amount")
                )
              end
            },
            %{
              label: "Tenure",
              render: fn record ->
                Map.get(record, :applied_loan_tenure) || Map.get(record, "applied_loan_tenure") || "-"
              end
            },
            %{
              label: "ROI %",
              render: fn record ->
                Map.get(record, :applied_loan_interest) || Map.get(record, "applied_loan_interest") || "-"
              end
            },
            AttachmentHelpers.column("loan_requirement")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.LoanRequirementLive.FormComponent,
              inner_id: "loan-requirement-" <> to_string(app_id || :new),
              layout_key: "loan_requirement",
              module_assigns: %{application_id: app_id}
            ],
            on_new: fn _ctx ->
              %{action: :new, module_assigns: %{application_id: app_id}}
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  loan_requirement: record
                }
              }
            end
          }
        }
      ]

    [
      [
        "loan_requirement",
        ["text", "Loan Requirement"],
        [
          "multi",
          [
            [
              "text",
              "Capture / edit loan amount, tenure, ROI and related loan requirement fields.",
              [class: "text-xs text-gray-500 pb-2"]
            ],
            table_form
          ]
        ]
      ]
    ]
  end
end

loan_requirement_info_encoded = loan_requirement_info_ast |> Macro.to_string() |> Base.encode64()

# ---- Application Overview (Constitution / sourcing) ----
application_overview_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    app_id = Map.get(application, :id) || Map.get(application, "id")
    udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}

    table_form =
      [
        "table_form",
        %{
          title: "Application Overview",
          records: [application],
          row_id: fn _rec -> to_string(app_id || :new) end,
          columns: [
            %{
              label: "Constitution",
              render: fn _rec -> Map.get(udfd, "Constitution") || "—" end
            },
            %{
              label: "Sourcing Channel",
              render: fn _rec -> Map.get(udfd, "Sourcing Channel") || "—" end
            },
            %{
              label: "Primary borrower",
              render: fn rec ->
                Map.get(rec, :primary_borrower) || Map.get(rec, "primary_borrower") || "—"
              end
            },
            AttachmentHelpers.column("application")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.ProductApplicationLive.FormComponent,
              inner_id: "bre-application-overview-" <> to_string(app_id || :new),
              layout_key: "application",
              module_assigns: %{
                application_id: app_id,
                product: Map.get(application, :product) || Map.get(application, "product")
              }
            ],
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  application: rec,
                  product: Map.get(application, :product) || Map.get(application, "product")
                }
              }
            end
          }
        }
      ]

    [
      [
        "bre-application-overview",
        ["text", "Application Overview"],
        [
          "multi",
          [
            [
              "text",
              "Set Constitution and sourcing details used for BRE routing.",
              [class: "text-xs text-gray-500 pb-2"]
            ],
            table_form
          ]
        ]
      ]
    ]
  end
end

application_overview_encoded = application_overview_ast |> Macro.to_string() |> Base.encode64()

# ---- Business Info Upload form ----
sole_prop_business_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    sole_props =
      Map.get(application, :sole_proprietorships, []) ||
        Map.get(application, "sole_proprietorships") ||
        []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

        business_infos =
          case Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Business Information",
              records: business_infos,
              row_id: fn record ->
                (Map.get(record, :id) || Map.get(record, "id") || to_string(System.unique_integer([:positive])))
                |> to_string()
              end,
              columns: [
                %{
                  label: "Business Name",
                  render: fn record ->
                    Map.get(record, :business_name) || Map.get(record, "business_name") || "-"
                  end
                },
                %{
                  label: "Years In Business",
                  render: fn record ->
                    Map.get(record, :years_in_business) || Map.get(record, "years_in_business") || "-"
                  end
                },
                %{
                  label: "Office Type",
                  render: fn record ->
                    Map.get(record, :office_type) || Map.get(record, "office_type") || "-"
                  end
                },
                AttachmentHelpers.column("sole_proprietorship_business_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent,
                  inner_id: "bre-business-info-" <> tab_id,
                  layout_key: "sole_proprietorship_business_info",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: sp_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: sp_name
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: sp_name,
                      business_info: record
                    }
                  }
                end
              }
            }
          ]

        [
          "bre-business-info-" <> tab_id,
          ["text", sp_name],
          [
            "multi",
            [
              ["text", "Capture industry, vintage, office type and negative-list activity.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [
            [
              "no-business-info",
              ["text", "No Sole Proprietors"],
              ["text", "Create a sole proprietorship before adding business information."]
            ]
          ]

        data ->
          data
      end

    [["sole-prop-business", ["text", "Business Information"], ["tabs", tabs]]]
  end
end

sole_prop_business_info_encoded = sole_prop_business_info_ast |> Macro.to_string() |> Base.encode64()

# ---- Verification Details Upload form ----
sole_prop_verification_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    sole_props =
      Map.get(application, :sole_proprietorships, []) ||
        Map.get(application, "sole_proprietorships") ||
        []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

        verification_details =
          case Map.get(sp, :sole_proprietorship_verification_details) ||
                 Map.get(sp, "sole_proprietorship_verification_details") do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Verification Details",
              records: verification_details,
              row_id: fn record ->
                (Map.get(record, :id) || Map.get(record, "id") || to_string(System.unique_integer([:positive])))
                |> to_string()
              end,
              columns: [
                %{
                  label: "Type",
                  render: fn record ->
                    Map.get(record, :type_of_verification) || Map.get(record, "type_of_verification") || "-"
                  end
                },
                %{
                  label: "Place",
                  render: fn record ->
                    Map.get(record, :place_of_verification) || Map.get(record, "place_of_verification") || "-"
                  end
                },
                %{
                  label: "Status",
                  render: fn record ->
                    Map.get(record, :verification_status) || Map.get(record, "verification_status") || "-"
                  end
                },
                AttachmentHelpers.column("sole_proprietorship_verification_details")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.VerificationDetailsLive.FormComponent,
                  inner_id: "bre-verification-" <> tab_id,
                  layout_key: "sole_proprietorship_verification_details",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: sp_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: sp_name
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: sp_name,
                      verification_details: record
                    }
                  }
                end
              }
            }
          ]

        [
          "bre-verification-" <> tab_id,
          ["text", sp_name],
          [
            "multi",
            [
              ["text", "Add CPV/FI, reference checks, verified vintage and status.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [
            [
              "no-verification",
              ["text", "No Sole Proprietors"],
              ["text", "Create a sole proprietorship before adding verification details."]
            ]
          ]

        data ->
          data
      end

    [["sole-prop-verification", ["text", "Verification Details"], ["tabs", tabs]]]
  end
end

sole_prop_verification_encoded = sole_prop_verification_ast |> Macro.to_string() |> Base.encode64()

# ---- Sanction Details Upload form ----
sanction_details_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    app_id = Map.get(application, :id) || Map.get(application, "id")

    sanction_details =
      Map.get(application, :sanction_details) || Map.get(application, "sanction_details")

    records =
      case sanction_details do
        nil -> []
        list when is_list(list) -> list
        record -> [record]
      end

    table_form =
      [
        "table_form",
        %{
          title: "Sanction Details",
          records: records,
          row_id: fn record ->
            (Map.get(record, :id) || Map.get(record, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Repayment Instrument",
              render: fn record ->
                case Map.get(record, :repayment_instrument) || Map.get(record, "repayment_instrument") do
                  list when is_list(list) -> Enum.join(Enum.map(list, &to_string/1), ", ")
                  nil -> "-"
                  other -> to_string(other)
                end
              end
            },
            AttachmentHelpers.column("sanction_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SanctionDetailsLive.FormComponent,
              inner_id: "bre-sanction-" <> to_string(app_id || :new),
              layout_key: "sanction_details",
              module_assigns: %{application_id: app_id}
            ],
            on_new: fn _ctx ->
              %{action: :new, module_assigns: %{application_id: app_id}}
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{application_id: app_id, sanction_details: record}
              }
            end
          }
        }
      ]

    [
      [
        "bre-sanction-details",
        ["text", "Sanction Details"],
        [
          "multi",
          [
            [
              "text",
              "Capture repayment instruments (eNACH/PDC), insurance and post-sanction documents.",
              [class: "text-xs text-gray-500 pb-2"]
            ],
            table_form
          ]
        ]
      ]
    ]
  end
end

sanction_details_encoded = sanction_details_ast |> Macro.to_string() |> Base.encode64()

deviation_type_options_ubl = [
  "ELIGIBILITY ASSESSMENT",
  "KYC & DOCS",
  "CREDIT & BANKING",
  "PROGRAM ASSESSMENT",
  "MANDATORY CHECKS"
]

deviation_related_to_options_ubl = [
  "Constitution Eligible",
  "Business Registration",
  "Business Vintage",
  "Business Stability",
  "Premises Ownership",
  "Catchment Distance",
  "Minimum Turnover",
  "Negative / Caution List",
  "CIBIL Score",
  "Commercial CMR",
  "FOIR Cap",
  "Other"
]

pre_sanction_deviation_lr_field_names_ubl = [:type, :reason, :comments, :level]

pre_sanction_deviation_lr_udf_defs_ubl = [
  %{
    "name" => "type",
    "type" => "options",
    "prompt" => "Select deviation type",
    "options" => deviation_type_options_ubl
  },
  %{
    "name" => "reason",
    "type" => "options",
    "prompt" => "Select the BRE check this deviation relates to",
    "options" => deviation_related_to_options_ubl
  },
  %{"name" => "comments", "type" => "text"},
  %{
    "name" => "level",
    "type" => "options",
    "prompt" => "Select level",
    "options" => [
      "L1 – AGM",
      "L2 – Director",
      "L3 – MD"
    ]
  }
]

pre_sanction_deviation_raising_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    app_id = Map.get(application, :id) || Map.get(application, "id")

    deviations_raw =
      Map.get(application, :deviations) ||
        Map.get(application, "deviations")

    deviation_udv = fn changeset ->
      changeset_with_required =
        Enum.reduce(
          unquote(Macro.escape(pre_sanction_deviation_lr_field_names_ubl)),
          changeset,
          fn field_name, acc ->
            v = Ecto.Changeset.get_field(acc, field_name)

            if v in [nil, "", []] do
              Ecto.Changeset.add_error(acc, field_name, to_string(field_name) <> " is required")
            else
              acc
            end
          end
        )

      existing_udfd = Ecto.Changeset.get_field(changeset_with_required, :udfd) || %{}
      scoped_udfd = Map.put(existing_udfd, "scope", "pre_sanction")
      Ecto.Changeset.put_change(changeset_with_required, :udfd, scoped_udfd)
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
        scope == "pre_sanction"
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

    pre_sanction_deviation_udf_defs = unquote(Macro.escape(pre_sanction_deviation_lr_udf_defs_ubl))

    pre_sanction_deviation_layout =
      [
        [
          "type",
          "Deviation Type",
          ["options", unquote(Macro.escape(deviation_type_options_ubl))]
        ],
        [
          "reason",
          "Deviation Related to",
          ["options", unquote(Macro.escape(deviation_related_to_options_ubl))]
        ],
        ["comments", "Deviation[Description]", "text"],
        [
          "level",
          "Level",
          [
            "options",
            [
              "L1 – AGM",
              "L2 – Director",
              "L3 – MD"
            ]
          ]
        ],
        ["attachments", "Attachments", "files"]
      ]

    table_form =
      [
        "table_form",
        %{
          title: "Pre-Sanction Deviations",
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
                "deviations-pre-sanction-" <>
                  to_string(app_id || :new) <>
                  "-" <> Integer.to_string(System.unique_integer([:positive])),
              layout_key: "deviations",
              layout: pre_sanction_deviation_layout,
              module_assigns: %{
                application_id: app_id,
                udv: deviation_udv,
                udf: pre_sanction_deviation_udf_defs
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: app_id,
                  udv: deviation_udv,
                  udf: pre_sanction_deviation_udf_defs
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  deviations: rec,
                  deviation: rec,
                  udv: deviation_udv,
                  udf: pre_sanction_deviation_udf_defs
                }
              }
            end
          }
        }
      ]

    [
      [
        "deviations-pre-sanction",
        ["text", "Pre-Sanction Deviations"],
        [
          "multi",
          [
            [
              "text",
              "Use New to add one deviations row per BRE deviation. Select type, reason (BRE row), description, and level.",
              [class: "text-xs text-gray-500 pb-2"]
            ],
            table_form
          ]
        ]
      ]
    ]
  end
end

pre_sanction_deviation_raising_encoded =
  pre_sanction_deviation_raising_ast |> Macro.to_string() |> Base.encode64()

kyc_assessment_action_rows = [
  [
    "Edit KYC documents",
    "Click KYC → add/update PAN, OVD, address and registration documents with Document UID",
    badge_action,
    ["form", "KYC", sole_prop_kyc_info_encoded],
    "KYC Assessment"
  ],
  [
    "Edit verification",
    "Click Verify → add/update CPV/FI (residence + business) and reference verification rows",
    badge_action,
    ["form", "Verify", sole_prop_verification_encoded],
    "KYC Assessment"
  ]
]

bureau_assessment_action_rows = [
  [
    "Edit credit bureau",
    "Click Credit → capture bureau score, enquiries and existing-loan fields",
    badge_action,
    ["form", "Credit", sole_prop_credit_info_encoded],
    "Bureau Assessment"
  ]
]

banking_assessment_action_rows = [
  [
    "Edit banking",
    "Click Bank → update bank accounts, account age, credits and hygiene returns",
    badge_action,
    ["form", "Bank", sole_prop_bank_info_encoded],
    "Banking Assessment"
  ]
]

loan_requirement_assessment_action_rows = [
  [
    "Edit loan requirement",
    "Click Loan → update amount, tenure, ROI and Assessment Program",
    badge_action,
    ["form", "Loan", loan_requirement_info_encoded],
    "Loan Requirement Assessment"
  ],
  [
    "Edit sanction details",
    "Click Sanction → set repayment instrument (eNACH/PDC) and post-sanction docs",
    badge_action,
    ["form", "Sanction", sanction_details_encoded],
    "Loan Requirement Assessment"
  ]
]


# =============================================================================
# PRODUCTION BRE — ACPL UBL 3-tier workbook engine (the ONLY rendered engine)
# Authoritative sources:
#   Workbook : /Users/poshitagoyal/Documents/Muthooth working folder /ACPL UBL BREs_3Tier_v2.xlsx
#              tabs "2L-100L" (56 active rows), "DST" (51), "Kerala" (51)
#   Matrix   : /Users/poshitagoyal/Documents/Muthooth working folder /01_Ardent_Capital/
#              ardetn updated policies/Deviation matrix_ACPL_UBL _240726.xlsx / Sheet1
#              (code-side lookup only — never rendered as a table/catalogue)
# The obsolete rule engine and its legacy threshold/matrix maps have been deleted;
# only the cleanup helpers, util fns, badges and encoded action forms are reused.
# =============================================================================

#>>> PROD_FORMULAS_BEGIN
# Pure formula library. No case data, no closures from the outer scope, so
# test/bre_numeric_fixtures.exs extracts THIS region verbatim and evaluates it —
# the fixtures therefore exercise the production formulas rather than a copy.
prod_formulas = %{
  # arithmetic mean over numeric members only; nil when nothing numeric
  mean: fn values ->
    nums = Enum.filter(values, &is_number/1)
    if nums == [], do: nil, else: Enum.sum(nums) / length(nums)
  end,

  # reducing-balance EMI
  emi: fn principal, annual_rate, months ->
    cond do
      not is_number(principal) or not is_number(annual_rate) or not is_number(months) -> nil
      principal <= 0 or months <= 0 -> nil
      annual_rate == 0 -> principal / months
      true ->
        r = annual_rate / 1200.0
        f = :math.pow(1.0 + r, months)
        principal * r * f / (f - 1.0)
    end
  end,

  # present value of a level EMI stream (exact inverse of :emi)
  pv: fn payment, annual_rate, months ->
    cond do
      not is_number(payment) or not is_number(annual_rate) or not is_number(months) -> nil
      payment <= 0 or months <= 0 -> nil
      annual_rate == 0 -> payment * months
      true ->
        r = annual_rate / 1200.0
        payment * (1.0 - :math.pow(1.0 + r, -months)) / r
    end
  end,

  # annualise a period total where the period is expressed in months
  annualise: fn total, months ->
    if is_number(total) and is_number(months) and months > 0, do: total / months * 12.0, else: nil
  end,

  # adjusted ABB = ABB + add-back of EMIs on loans closing within 6 months
  adjusted_abb: fn abb, addback ->
    if is_number(abb), do: abb + if(is_number(addback), do: addback, else: 0.0), else: nil
  end,

  churn_pct: fn annual_credits, policy_turnover ->
    if is_number(annual_credits) and is_number(policy_turnover) and policy_turnover > 0,
      do: annual_credits / policy_turnover * 100.0,
      else: nil
  end,

  foir_pct: fn monthly_income, obligations, emi ->
    if is_number(monthly_income) and monthly_income > 0 and is_number(emi),
      do: (if(is_number(obligations), do: obligations, else: 0.0) + emi) / monthly_income * 100.0,
      else: nil
  end,

  foir_emi_cap: fn monthly_income, cap_pct, obligations ->
    if is_number(monthly_income) and is_number(cap_pct),
      do: max(monthly_income * cap_pct / 100.0 - if(is_number(obligations), do: obligations, else: 0.0), 0.0),
      else: nil
  end,

  abb_emi_ratio: fn adjusted_abb, emi ->
    if is_number(adjusted_abb) and is_number(emi) and emi > 0, do: adjusted_abb / emi, else: nil
  end,

  abb_emi_cap: fn adjusted_abb, required_ratio ->
    if is_number(adjusted_abb) and is_number(required_ratio) and required_ratio > 0,
      do: adjusted_abb / required_ratio,
      else: nil
  end,

  # cash accrual = PAT + depreciation-and-amortisation (ONE combined figure, so
  # amortisation is never double counted) + interest expense
  # + 60% of promoter / partner / director salary
  cash_accrual: fn pat, dep_and_amort, interest, promoter_salary ->
    if is_number(pat) and is_number(dep_and_amort) and is_number(interest),
      do: pat + dep_and_amort + interest + 0.6 * if(is_number(promoter_salary), do: promoter_salary, else: 0.0),
      else: nil
  end,

  dscr: fn cash_accrual, debt_service ->
    if is_number(cash_accrual) and is_number(debt_service) and debt_service > 0,
      do: cash_accrual / debt_service,
      else: nil
  end,

  # largest monthly instalment that still clears a DSCR floor
  dscr_emi_cap: fn cash_accrual, obligations, floor_dscr ->
    if is_number(cash_accrual) and is_number(floor_dscr) and floor_dscr > 0,
      do: max(cash_accrual / floor_dscr / 12.0 - if(is_number(obligations), do: obligations, else: 0.0), 0.0),
      else: nil
  end,

  # GTP monthly assessed income = higher(audited turnover, annualised eligible
  # banking credits) × margin ÷ 12, plus the ruleset cash-sales term (monthly)
  gtp_monthly_income: fn audited_turnover, annual_banking_credits, margin_pct, cash_term_monthly ->
    base = Enum.filter([audited_turnover, annual_banking_credits], &is_number/1)

    if base == [] or not is_number(margin_pct) do
      nil
    else
      Enum.max(base) * margin_pct / 100.0 / 12.0 +
        if(is_number(cash_term_monthly), do: cash_term_monthly, else: 0.0)
    end
  end,

  # GST monthly assessed income = (min(margin × GST 12M turnover, PAT × 150%)
  # + supported rental income) ÷ 12. Margin×turnover is capped at 150% of
  # audited PAT when PAT is known; uncapped when it isn't. Rent is added
  # after the cap, not inside it.
  gst_monthly_income: fn gst_12m, margin_pct, supported_rent_annual, pat ->
    if is_number(gst_12m) and is_number(margin_pct) do
      max_assessed = gst_12m * margin_pct / 100.0
      capped_assessed = if is_number(pat), do: min(max_assessed, pat * 1.5), else: max_assessed

      (capped_assessed + if(is_number(supported_rent_annual), do: supported_rent_annual, else: 0.0)) / 12.0
    else
      nil
    end
  end,

  # GRP-SEP annual assessed income = average gross receipts per month × 12
  # + validated cash sales, capped at prior-year assessed income + 50%
  grp_annual_income: fn gross_receipts_pm, cash_sales_validated, prior_year_income ->
    if is_number(gross_receipts_pm) do
      raw = gross_receipts_pm * 12.0 + if(is_number(cash_sales_validated), do: cash_sales_validated, else: 0.0)

      if is_number(prior_year_income) and prior_year_income > 0,
        do: min(raw, prior_year_income * 1.5),
        else: raw
    else
      nil
    end
  end,

  age_years: fn dob, today ->
    if match?(%Date{}, dob) and match?(%Date{}, today), do: Date.diff(today, dob) / 365.25, else: nil
  end,

  age_at_maturity: fn dob, today, tenure_months ->
    if match?(%Date{}, dob) and match?(%Date{}, today) and is_number(tenure_months),
      do: Date.diff(today, dob) / 365.25 + tenure_months / 12.0,
      else: nil
  end,

  # first-match routing: DST channel, then Kerala channel, otherwise
  # Retail. The Kerala ₹10L–₹100L band is enforced separately, so an out-of-
  # band Kerala application cannot fall through to Retail rules.
  route: fn channel, kerala?, _amount ->
    cond do
      channel == "DST" -> "DST"
      kerala? -> "Kerala"
      true -> "2L-100L"
    end
  end,

  # assessment-programme band inside the routed schedule
  band: fn ruleset, program ->
    case {ruleset, program} do
      {"DST", _} -> {200_000.0, 1_000_000.0}
      {"Kerala", _} -> {1_000_000.0, 10_000_000.0}
      {"2L-100L", p} when p in ["BKP", "GRP-SEP"] -> {200_000.0, 5_000_000.0}
      {"2L-100L", "GST"} -> {200_000.0, 7_500_000.0}
      {_, _} -> {200_000.0, 10_000_000.0}
    end
  end,

  # Pass 2 eligible amount. Every cap the programme requires must be present:
  # a missing required cap returns nil plus the list of missing terms, so an
  # available cap is never used while a required one is silently ignored.
  eligible_amount: fn caps, required, pv_fn, band_cap ->
    missing = Enum.filter(required, fn key -> not is_number(Map.get(caps, key)) end)

    cond do
      required == [] ->
        {nil, [:programme_scope], nil}

      missing != [] ->
        {nil, missing, nil}

      true ->
        binding = Enum.min_by(required, fn key -> Map.get(caps, key) end)
        emi_cap = Map.get(caps, binding)
        pv = pv_fn.(emi_cap)

        if is_number(pv) and is_number(band_cap),
          do: {min(max(pv, 0.0), band_cap), [], binding},
          else: {nil, [:rate_or_tenure], binding}
    end
  end
}
#<<< PROD_FORMULAS_END

# ---- small local coercions ---------------------------------------------------
prod_list = fn
  value when is_list(value) -> value
  value when is_map(value) -> [value]
  _ -> []
end

prod_present = fn value -> value not in [nil, "", [], %{}] end
prod_yes = fn value -> value in [true, "true", "True", "Yes", "yes", 1, "1"] end
prod_live = fn value -> String.downcase(to_string(value || "active")) in ["active", "live", "current", "open"] end

prod_money = fn value ->
  case value do
    %{amount: amount} when is_number(amount) -> amount / 100.0
    %{"amount" => amount} when is_number(amount) -> amount / 100.0
    value when is_number(value) -> value * 1.0
    value when is_binary(value) -> to_num.(value)
    _ -> nil
  end
end

prod_inr = fn value -> if is_number(value), do: inr.(value), else: "Not Specified" end
prod_pct = fn value -> if is_number(value), do: "#{fmt.(value)}%", else: "Not Specified" end
prod_sum = fn values -> values |> Enum.filter(&is_number/1) |> Enum.sum() end

# Keep rendered BRE copy business-readable. Internal field paths remain in the
# implementation comments, but are never shown with schema punctuation.
prod_display_text = fn
  value when is_binary(value) ->
    value
    |> String.replace("*", "")
    |> String.replace("_", " ")

  value ->
    value
end

prod_field_label = fn value ->
  value
  |> prod_display_text.()
  |> String.replace(~r/\.?udfd\["([^"]+)"\]/, " \\1")
  |> String.replace(~r/[\[\]"\(\)]/, "")
  |> String.replace(".", " ")
  |> String.replace(" with ", " and ")
  |> String.replace(~r/\s+/, " ")
  |> String.trim()
end

prod_today = Date.utc_today()

# Money / Date / DateTime structs are leaves — never traversed for nested keys.
prod_leaf? = fn value ->
  is_struct(value) and (Map.has_key?(value, :amount) or Map.has_key?(value, :calendar) or Map.has_key?(value, :year))
end

# Depth-bounded collection of an EXACT locked schema key anywhere under a node.
# Used instead of hand-written paths so a key is read by its exact schema name.
prod_deep = fn deep, node, key, depth ->
  cond do
    depth > 8 ->
      []

    is_list(node) ->
      Enum.flat_map(node, fn item -> deep.(deep, item, key, depth) end)

    prod_leaf?.(node) ->
      []

    is_map(node) ->
      plain = if is_struct(node), do: Map.from_struct(node), else: node
      atom_key = String.to_atom(key)
      hit = Map.get(plain, atom_key) || Map.get(plain, key)
      found = if is_nil(hit), do: [], else: prod_list.(hit)

      rest =
        plain
        |> Enum.reject(fn {k, _v} -> k in [atom_key, key, :__meta__, :attachments, "attachments", :udfd, "udfd"] end)
        |> Enum.flat_map(fn {_k, v} ->
          if is_list(v) or (is_map(v) and not prod_leaf?.(v)), do: deep.(deep, v, key, depth + 1), else: []
        end)

      found ++ rest

    true ->
      []
  end
end

# =============================================================================
# ROUTING — pass 1 (indicative at login) and pass 2 (authoritative) below
# Field IDs: application.udfd["Sourcing Channel"], application.udfd["Constitution"],
#            loan_requirement.udfd["Assessment Program*"],
#            loan_requirement.applied_loan_amount / applied_loan_tenure /
#            applied_loan_interest / end_use,
#            sole_proprietorship_office_address.state |
#            partnership_firm_business_info_office_address.state |
#            company_office_address.state
# =============================================================================
prod_app = application
prod_app_udf = udf.(prod_app)
prod_lr = Map.get(prod_app, :loan_requirement, %{}) || %{}
prod_lr_udf = udf.(prod_lr)
prod_sanction = as_map.(Map.get(prod_app, :sanction_details))

prod_app_amount = prod_money.(get2.(prod_lr, :applied_loan_amount, "applied_loan_amount")) || 0.0
prod_tenure = to_num.(get2.(prod_lr, :applied_loan_tenure, "applied_loan_tenure"))
# G-22: applied_loan_interest is consumed as r = ROI/12/100, so it must hold a
# whole percent (28), not a fraction (0.28) - the CAM stores it percent-
# formatted, i.e. as a fraction. A value in (0, 1) is a near-certain unit
# error (no real-world ROI is below 1%): reject it rather than silently
# understate every EMI/FOIR/DSCR/ABB-EMI figure derived from it.
prod_roi_raw = to_num.(get2.(prod_lr, :applied_loan_interest, "applied_loan_interest"))
prod_roi = if is_number(prod_roi_raw) and prod_roi_raw > 0 and prod_roi_raw < 1, do: nil, else: prod_roi_raw
prod_end_use = get2.(prod_lr, :end_use, "end_use")
prod_channel = Map.get(prod_app_udf, "Sourcing Channel")
prod_constitution = Map.get(prod_app_udf, "Constitution") || Map.get(prod_lr_udf, "Constitution")
prod_program = Map.get(prod_lr_udf, "Assessment Program*")
prod_program_known? = prod_program in ["GTP", "GST", "GRP-SEP", "BKP", "ITR"]
prod_catchment = to_num.(Map.get(prod_lr_udf, "Catchment Distance (km)"))
prod_facility_type = Map.get(prod_lr_udf, "Facility Type")
prod_existing_acpl_group_exposure = to_num.(Map.get(prod_lr_udf, "Existing ACPL / Group Exposure (₹)"))
prod_topup_mob = to_num.(Map.get(prod_lr_udf, "Top-up / BT MOB"))
prod_topup_remaining_tenure = to_num.(Map.get(prod_lr_udf, "Top-up / BT Remaining Tenure (Months)"))
prod_topup_emi_bounces = to_num.(Map.get(prod_lr_udf, "Top-up / BT EMI Bounces"))
prod_topup_recent_live_loans = to_num.(Map.get(prod_lr_udf, "Top-up / BT New Live Loans (Last 6 Months)"))
prod_topup_treatment = Map.get(prod_lr_udf, "Top-up / BT Treatment")

prod_const_kind =
  cond do
    prod_constitution in ["Proprietorship", "Self Employed professional"] -> :sp
    prod_constitution in ["Partnerships", "Limited liability partnerships"] -> :pf
    prod_constitution in ["One person companies", "Private limited companies", "Public limited companies"] -> :company
    true -> :unknown
  end

prod_prefix =
  case prod_const_kind do
    :sp -> "sole_proprietorship"
    :pf -> "partnership_firm"
    :company -> "company"
    _ -> nil
  end

prod_entities =
  case prod_const_kind do
    :sp -> sole_proprietorships
    :pf -> partnership_firms
    :company -> companies
    _ -> []
  end

prod_find = fn suffix ->
  if is_nil(prod_prefix), do: [], else: prod_deep.(prod_deep, prod_entities, "#{prod_prefix}#{suffix}", 0)
end

prod_child = fn node, suffix ->
  if is_nil(prod_prefix),
    do: %{},
    else: prod_deep.(prod_deep, node, "#{prod_prefix}#{suffix}", 0) |> List.first() |> as_map.()
end

prod_business_info = prod_find.("_business_info") |> List.first() |> as_map.()

# G-17: GRP-SEP is degree-gated (SEP + qualifying profession) per policy and
# per UBL_udc.exs's own tier_grp_degree-style check, but bre.exs's GRP-SEP row
# checked only constitution/income/profitable-years - a non-professional
# business (e.g. a manufacturer) would otherwise pass GRP-SEP on receipts
# alone. Field IDs: sole_proprietorships.udfd["Is SEP (Self-Employed
# Professional)?"] / udfd["Profession"].
prod_sp_udf = sole_proprietorships |> List.first() |> as_map.() |> udf.()
prod_is_sep? = prod_yes.(Map.get(prod_sp_udf, "Is SEP (Self-Employed Professional)?"))
prod_profession = Map.get(prod_sp_udf, "Profession")
prod_qualifying_professions = ["CA", "CMA", "CFA", "Architect", "BDS/MDS", "BAMS/BHMS", "CS", "MBBS/MD/DNB"]
prod_grp_sep_degree_qualified? = prod_is_sep? and prod_profession in prod_qualifying_professions

# Sister-concern registry — elective capture on *_business_info.udfd
# (SP / PF / Company). Incomplete concerns contribute zero income uplift;
# disclosed obligations on any active concern always feed FOIR.
prod_sc_uploaded? = fn status -> to_string(status || "") == "Uploaded" end

prod_sc_slice_complete? = fn concern, slice ->
  block = as_map.(Map.get(concern, slice) || %{})

  case slice do
    "businfo" ->
      prod_sc_uploaded?.(Map.get(block, "business_proof_status")) or prod_yes.(Map.get(block, "complete"))

    "banking" ->
      (prod_sc_uploaded?.(Map.get(block, "statement_status")) and
         is_number(to_num.(Map.get(block, "monthly_inflow")))) or prod_yes.(Map.get(block, "complete"))

    "itr" ->
      (prod_sc_uploaded?.(Map.get(block, "itr_status")) and
         is_number(to_num.(Map.get(block, "declared_annual_income")))) or prod_yes.(Map.get(block, "complete"))

    _ ->
      false
  end
end

prod_sc_complete? = fn concern ->
  Enum.all?(["businfo", "banking", "itr"], fn slice -> prod_sc_slice_complete?.(concern, slice) end)
end

prod_sister_concerns_all =
  prod_find.("_business_info")
  |> Enum.flat_map(fn bi ->
    bi_udf = udf.(bi)
    registry = prod_list.(Map.get(bi_udf, "sister_concerns"))

    if registry != [] do
      registry
    else
      # Fallback: flat election fields before registry merge lands
      if prod_yes.(Map.get(bi_udf, "Declare Sister Concern")) and
           prod_present.(Map.get(bi_udf, "Sister Concern ID")) do
        [
          %{
            "concern_id" => Map.get(bi_udf, "Sister Concern ID"),
            "status" => "active",
            "business_name" => Map.get(bi, :business_name) || Map.get(bi, "business_name"),
            "businfo" => %{
              "business_proof_status" => Map.get(bi_udf, "SC Business Proof Status"),
              "registration_details" => Map.get(bi_udf, "SC Registration Details"),
              "complete" => Map.get(bi_udf, "SC Business Proof Status") == "Uploaded"
            },
            "banking" => %{
              "statement_status" => Map.get(bi_udf, "SC Banking Statement Status"),
              "monthly_inflow" => Map.get(bi_udf, "SC Monthly Inflow"),
              "monthly_obligations" => Map.get(bi_udf, "SC Monthly Obligations"),
              "complete" =>
                Map.get(bi_udf, "SC Banking Statement Status") == "Uploaded" and
                  prod_present.(Map.get(bi_udf, "SC Monthly Inflow"))
            },
            "itr" => %{
              "itr_status" => Map.get(bi_udf, "SC ITR Status"),
              "declared_annual_income" => Map.get(bi_udf, "SC Declared Annual Income"),
              "declared_monthly_liabilities" => Map.get(bi_udf, "SC Declared Monthly Liabilities"),
              "complete" =>
                Map.get(bi_udf, "SC ITR Status") == "Uploaded" and
                  prod_present.(Map.get(bi_udf, "SC Declared Annual Income"))
            }
          }
        ]
      else
        []
      end
    end
  end)

prod_sister_concerns_active =
  Enum.filter(prod_sister_concerns_all, fn c ->
    status = to_string(Map.get(c, "status") || Map.get(c, :status) || "active")
    status != "void"
  end)

prod_sister_concerns_complete = Enum.filter(prod_sister_concerns_active, prod_sc_complete?)

prod_sc_monthly_income =
  prod_sister_concerns_complete
  |> Enum.map(fn c ->
    banking = as_map.(Map.get(c, "banking"))
    itr = as_map.(Map.get(c, "itr"))
    from_banking = to_num.(Map.get(banking, "monthly_inflow"))
    from_itr =
      case to_num.(Map.get(itr, "declared_annual_income")) do
        n when is_number(n) -> n / 12.0
        _ -> nil
      end

    cond do
      is_number(from_banking) and is_number(from_itr) -> max(from_banking, from_itr)
      is_number(from_banking) -> from_banking
      is_number(from_itr) -> from_itr
      true -> 0.0
    end
  end)
  |> prod_sum.()

prod_sc_obligations =
  prod_sister_concerns_active
  |> Enum.map(fn c ->
    banking = as_map.(Map.get(c, "banking"))
    itr = as_map.(Map.get(c, "itr"))
    (to_num.(Map.get(banking, "monthly_obligations")) || 0.0) +
      (to_num.(Map.get(itr, "declared_monthly_liabilities")) || 0.0)
  end)
  |> prod_sum.()

# Kerala routing is Sourcing Channel only - do not infer the variant from
# office-address state or any other proxy (mirrors UBL_udc.exs's
# policy_variant resolution; a Retail-channel application with a Kerala
# office address must stay on the Retail ruleset).
prod_kerala? = prod_channel in ["Kerela", "Kerala"]

prod_ruleset = prod_formulas.route.(prod_channel, prod_kerala?, prod_app_amount)
prod_policy =
  case prod_ruleset do
    "DST" -> "ACPL UBL DST"
    "Kerala" -> "ACPL UBL Kerela"
    _ -> "ACPL UBL Retail"
  end

# Workbook threshold literals per tab.
prod_thresholds = %{
  "2L-100L" => %{
    cibil: 650.0, cibil_bkp: 680.0, cmr: 6.0, enquiries: 7.0, enquiry_window: "3M",
    catchment_small: 50.0, catchment_large: 75.0,
    turnover_floor: 10_000_000.0, churn_floor: 60.0,
    vintage_small: 3.0, vintage_large: 5.0, stability_small: 2.0, stability_large: 3.0,
    tenure: {6.0, 36.0}, roi_floor: 26.0,
    statement_months: 12.0, banking_gate: 90.0,
    entry_age: {25.0, 60.0}, coapp_age: {18.0, 65.0},
    iw_cnt: 10.0, iw_pct: 10.0, ow_cnt: 15.0, ow_pct: 20.0,
    private_funding: 4.0, bkp_vintage: 24.0, emi_bounce_cap: 1.0
  },
  "DST" => %{
    cibil: 680.0, cibil_bkp: 680.0, cmr: 6.0, enquiries: 5.0, enquiry_window: "2M",
    catchment_small: 50.0, catchment_large: 50.0,
    turnover_floor: 2_500_000.0, churn_floor: nil,
    vintage_small: 1.0, vintage_large: 1.0, stability_small: 0.5, stability_large: 0.5,
    tenure: {6.0, 24.0}, roi_floor: 26.0,
    statement_months: 6.0, banking_gate: nil,
    entry_age: {25.0, 65.0}, coapp_age: {18.0, 75.0},
    iw_cnt: 6.0, iw_pct: 5.0, ow_cnt: 10.0, ow_pct: 10.0,
    private_funding: 4.0, bkp_vintage: 12.0, emi_bounce_cap: 1.0
  },
  "Kerala" => %{
    cibil: 650.0, cibil_bkp: 650.0, cmr: 6.0, enquiries: 7.0, enquiry_window: "3M",
    catchment_small: 50.0, catchment_large: 75.0,
    turnover_floor: 60_000_000.0, churn_floor: 60.0,
    vintage_small: 3.0, vintage_large: 5.0, stability_small: 2.0, stability_large: 3.0,
    tenure: {6.0, 36.0}, roi_floor: 26.0,
    statement_months: 12.0, banking_gate: 80.0,
    entry_age: {25.0, 60.0}, coapp_age: {18.0, 65.0},
    iw_cnt: 10.0, iw_pct: 10.0, ow_cnt: 15.0, ow_pct: 20.0,
    private_funding: 4.0, bkp_vintage: 24.0, emi_bounce_cap: 1.0
  }
}

prod_rs = Map.fetch!(prod_thresholds, prod_ruleset)
prod_catchment_limit = if prod_app_amount > 5_000_000, do: prod_rs.catchment_large, else: prod_rs.catchment_small
prod_large_ticket? = prod_app_amount >= 2_000_000

# ---- Deviation matrix (code-side lookup only) --------------------------------
prod_matrix = %{
  "1" => %{class: :critical, l1: "Not allowed", l1_agm: "turnover to ₹80L + verified cash/additional income for loan ≤₹5L", l2: "same for loan ≤₹20L", l3: "same for loan ≤₹100L"},
  "2a" => %{class: :critical, l1: "not below 25", l1_agm: "Not allowed", l2: "down to 23", l3: "down to 20"},
  "2c" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "+3 years", l3: "+5 years"},
  "3" => %{class: :critical, l1: "Not allowed", l1_agm: "up to 1 year", l2: "up to 1 year", l3: "up to 2 years"},
  "4" => %{class: :critical, l1: "Not allowed", l1_agm: "up to 1 year", l2: "up to 2 years", l3: "up to 3 years"},
  "5" => %{class: :critical, l1: "Not allowed", l1_agm: "up to 1 year", l2: "up to 1 year", l3: "up to 1.5 years"},
  "6" => %{class: :critical, l1: "Not allowed", l1_agm: "up to 1 year", l2: "up to 2 years", l3: "up to 2.5 years"},
  "7" => %{class: :non_critical, l1: "up to 1 year", l1_agm: "Not allowed", l2: "up to 1 year", l3: "up to 1 year"},
  "8" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "own property elsewhere; vacant land alone excluded", l3: "same"},
  "9a" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "drop up to 10%", l3: "drop up to 20%"},
  "10b" => %{class: :critical, l1: "with e-filed forms", l1_agm: "Not allowed", l2: "up to 3 months", l3: "up to 3 months"},
  "11" => %{class: :non_critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "dip up to 15%", l3: "dip up to 25%"},
  "12" => %{class: :non_critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "shortfall up to 0.5", l3: "shortfall up to 0.8"},
  "13" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "3% or 15 returns", l3: "5% or 20 returns"},
  "14" => %{class: :non_critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "5% or 20 returns", l3: "20% or 25 returns"},
  "15" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "up to 30%", l3: "up to 30%"},
  "16" => %{class: :critical, l1: "positive Credit Team verification", l1_agm: "positive Credit Team verification", l2: "Allowed", l3: "Allowed"},
  "17a" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "10 points below floor", l3: "50 points below floor"},
  "17c" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "CMR up to 7", l3: "CMR up to 8"},
  "17d" => %{class: :critical, l1: "Not allowed", l1_agm: "with sufficient payment proof", l2: "Allowed", l3: "Allowed"},
  "17e" => %{class: :critical, l1: "Not allowed", l1_agm: "CC/gold; other loans ≤30 days on 1-2 loans", l2: "up to 120 days", l3: "up to 180 days"},
  "17g" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "+3 enquiries", l3: "+5 enquiries"},
  "17h" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "1 bounce/3M and 2/6M", l3: "2/3M and 3/6M"},
  "18" => %{class: :critical, l1: "Not allowed", l1_agm: "+5%", l2: "+15%", l3: "+25%"},
  "19" => %{class: :critical, l1: "Not allowed", l1_agm: "Not applicable", l2: "Not applicable", l3: "Allowed"},
  "20" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "loan ≤₹20L", l3: "loan ≤₹25L"},
  "21" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "CIBIL >740, no bounce 12M, loan ≤₹15L", l3: "same, loan ≤₹25L"},
  "22" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "+5 km", l3: "+10 km"},
  "23b" => %{class: :critical, l1: "Not allowed", l1_agm: "subject to credit verification", l2: "Allowed", l3: "Allowed"},
  "24" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "up to 3 deviations", l3: "up to 4 deviations"},
  "25" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "Allowed", l3: "Allowed"},
  "26" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "Not allowed", l3: "Allowed"},
  "30" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "ROI down to 20%", l3: "ROI down to 20%"},
  "31" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "DSCR down to 0.90", l3: "DSCR down to 0.80"},
  "32" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "maximum 6", l3: "maximum 6"},
  "35" => %{class: :critical, l1: "Not allowed", l1_agm: "Not allowed", l2: "Allowed", l3: "Allowed"}
}

prod_not_allowed = ["Not allowed", "Not Allowed", "Not applicable", "Not Applicable"]

prod_route_tier = fn key ->
  item = Map.fetch!(prod_matrix, key)

  cond do
    item.l1 not in prod_not_allowed -> "L1 (Credit Manager)"
    item.l1_agm not in prod_not_allowed -> "L1 (AGM-Credit & Ops)"
    item.l2 not in prod_not_allowed -> "L2 (Director)"
    true -> "L3 (Managing Director)"
  end
end

prod_dev_action = fn key, breach ->
  item = Map.fetch!(prod_matrix, key)
  "#{breach}. Deviation ##{key}: L1 #{item.l1} / L1 AGM #{item.l1_agm} / L2 #{item.l2} / L3 #{item.l3} -> route #{prod_route_tier.(key)}."
end

# =============================================================================
# CASE READS — every value below is read by its exact locked schema/UDF name
# =============================================================================

# ---- borrowers and bureau ----------------------------------------------------
# Parties are captured on constitution entities (sole_proprietorships / ...).
# application.borrowers is often empty on UBL; fall back to entity party rows.
# Consumer bureau fields also live on *_credit_info for Sole Prop.
# Field IDs: borrowers.dob / gender / applicant_type / relationship_with_applicant,
#            borrowers.credit_info / *_credit_info credit_score / number_of_enquiries,
#            existing_loans.*
prod_borrowers =
  case prod_list.(get2.(prod_app, :borrowers, "borrowers")) do
    [] ->
      case prod_const_kind do
        :sp -> prod_list.(sole_proprietorships)
        :pf -> prod_list.(sole_proprietorships) ++ prod_list.(partnership_firms)
        :company -> prod_list.(sole_proprietorships) ++ prod_list.(companies)
        _ -> prod_list.(sole_proprietorships)
      end

    list ->
      list
  end

prod_party_credit = fn party ->
  prod_list.(get2.(party, :credit_info, "credit_info")) ++
    prod_list.(get2.(party, :sole_proprietorship_credit_info, "sole_proprietorship_credit_info")) ++
    prod_list.(get2.(party, :partnership_firm_credit_info, "partnership_firm_credit_info")) ++
    prod_list.(get2.(party, :company_credit_info, "company_credit_info"))
end

prod_consumer_credit = Enum.flat_map(prod_borrowers, prod_party_credit)
prod_commercial_credit = prod_find.("_credit_info")

# Prefer explicit consumer rows; fall back to entity commercial credit scores.
prod_cibil =
  Enum.find_value(prod_consumer_credit, fn ci -> to_num.(get2.(ci, :credit_score, "credit_score")) end) ||
    Enum.find_value(prod_commercial_credit, fn ci -> to_num.(get2.(ci, :credit_score, "credit_score")) end)

prod_enquiries =
  Enum.find_value(prod_consumer_credit, fn ci -> to_num.(get2.(ci, :number_of_enquiries, "number_of_enquiries")) end) ||
    Enum.find_value(prod_commercial_credit, fn ci -> to_num.(get2.(ci, :number_of_enquiries, "number_of_enquiries")) end)

prod_cmr = Enum.find_value(prod_commercial_credit, fn ci -> to_num.(Map.get(udf.(ci), "CMR Rank (1-10)")) end)

# G-25: DST needs a typed, 2-month-windowed enquiry split the single
# number_of_enquiries count cannot express. Read the manual-capture UDFs
# where available; nil (not 0) when absent, so the rule renders a gap
# rather than a false pass.
prod_business_enquiries_2m =
  Enum.find_value(prod_consumer_credit ++ prod_commercial_credit, fn ci -> to_num.(Map.get(udf.(ci), "Business Loan Enquiries (2M)")) end)

prod_personal_enquiries_2m =
  Enum.find_value(prod_consumer_credit ++ prod_commercial_credit, fn ci -> to_num.(Map.get(udf.(ci), "Personal Loan Enquiries (2M)")) end)

prod_consumer_loans =
  Enum.flat_map(prod_consumer_credit, fn ci ->
    prod_list.(get2.(ci, :existing_loans, "existing_loans")) ++
      prod_list.(get2.(ci, :sole_proprietorship_existing_loans, "sole_proprietorship_existing_loans")) ++
      prod_list.(get2.(ci, :partnership_firm_existing_loans, "partnership_firm_existing_loans")) ++
      prod_list.(get2.(ci, :company_existing_loans, "company_existing_loans"))
  end)

# Entity loans not already pulled via party credit rows (avoid double-count).
prod_entity_loans =
  prod_find.("_existing_loans")
  |> Enum.reject(fn loan -> loan in prod_consumer_loans end)
prod_all_loans = prod_consumer_loans ++ prod_entity_loans

# Kerala requires a no-DPD-last-12-months test that covers every bureau
# subject. The underlying trade-line schema only exposes a 30+ DPD value, so
# retain it for the legacy rule and use these explicit maker-capture fields for
# the Kerala policy test and its documented NOC / MD relaxation path.
prod_kerala_dpd_records =
  Enum.map(prod_consumer_credit ++ prod_commercial_credit, fn ci ->
    info = udf.(ci)

    %{
      days: to_num.(Map.get(info, "DPD Days in Last 12M")),
      cleared?: prod_yes.(Map.get(info, "DPD Cleared / Closed Confirmed")),
      noc?: prod_yes.(Map.get(info, "DPD NOC Available")),
      md_approved?: Map.get(info, "DPD MD Relaxation Status") == "Approved by MD"
    }
  end)

prod_kerala_dpd_complete? =
  prod_kerala_dpd_records != [] and Enum.all?(prod_kerala_dpd_records, &is_number(&1.days))

prod_kerala_dpd_breaches = Enum.filter(prod_kerala_dpd_records, &(&1.days > 0))

prod_kerala_dpd_relaxed? =
  prod_kerala_dpd_breaches != [] and
    Enum.all?(prod_kerala_dpd_breaches, &(&1.cleared? and &1.noc? and &1.md_approved?))

prod_consumer_dpd =
  prod_consumer_loans
  |> Enum.map(fn loan -> to_num.(get2.(loan, :dpd_over_30_in_12m, "dpd_over_30_in_12m")) end)
  |> Enum.filter(&is_number/1)
  |> case do
    [] -> nil
    values -> Enum.max(values)
  end

prod_live_loans = Enum.filter(prod_all_loans, fn loan -> prod_live.(get2.(loan, :loan_status, "loan_status")) end)

# Disposition: Company / Partnership existing loans carry no obligate_for_foir
# lever, so every live obligation is included. Borrower rows use
# obligate_for_foir; SP commercial rows use obligated_for_foir. A captured
# "false" needs a captured reason_for_non_obligation. Nil / unset includes
# (matches the existing UDC FOIR helper — never understate obligations).
#
# Spec §1.7: loans with evidence of maturity ≤6 months are excluded from FOIR
# and their EMI is added back to ABB instead (never both).
prod_foir_flag = fn loan ->
  get2.(loan, :obligate_for_foir, "obligate_for_foir") ||
    get2.(loan, :obligated_for_foir, "obligated_for_foir")
end

prod_months_to_maturity = fn loan -> to_num.(get2.(loan, :months_to_maturity, "months_to_maturity")) end

prod_closing_loan? = fn loan ->
  months = prod_months_to_maturity.(loan)
  is_number(months) and months <= 6
end

prod_flag_included? = fn loan ->
  flag = prod_foir_flag.(loan)
  reason = get2.(loan, :reason_for_non_obligation, "reason_for_non_obligation")
  flag_bearing? = loan in prod_consumer_loans or prod_const_kind == :sp

  cond do
    not flag_bearing? -> true
    prod_yes.(flag) -> true
    flag in [false, "false", "False", "No", "no", 0, "0"] and prod_present.(reason) -> false
    true -> true
  end
end

prod_included_loans =
  Enum.filter(prod_live_loans, fn loan ->
    prod_flag_included?.(loan) and not prod_closing_loan?.(loan)
  end)

prod_excluded_loans = prod_live_loans -- prod_included_loans
prod_closing_loans = Enum.filter(prod_live_loans, prod_closing_loan?)

prod_obligations =
  if prod_live_loans == [] do
    0.0
  else
    values =
      prod_included_loans
      |> Enum.map(fn loan -> prod_money.(get2.(loan, :monthly_obligations, "monthly_obligations")) end)
      |> Enum.filter(&is_number/1)

    if values == [] and prod_included_loans != [], do: nil, else: Enum.sum(values)
  end

# FOIR-always: active sister-concern obligations feed FOIR regardless of doc completeness.
prod_obligations =
  case prod_obligations do
    nil -> if prod_sc_obligations > 0, do: prod_sc_obligations, else: nil
    base -> base + prod_sc_obligations
  end

# months_to_maturity is captured on borrowers.credit_info.existing_loans only —
# the constitution-branched *_existing_loans rows have no such field, so the
# add-back evidence is tagged rather than silently returned as zero.
prod_addback_evidence = Enum.filter(prod_live_loans, fn loan -> is_number(prod_months_to_maturity.(loan)) end)

prod_addback_status =
  cond do
    prod_live_loans == [] -> :not_applicable
    prod_addback_evidence == [] -> :unavailable
    length(prod_addback_evidence) < length(prod_live_loans) -> :partial
    true -> :computed
  end

prod_addback =
  prod_closing_loans
  |> Enum.map(fn loan -> prod_money.(get2.(loan, :monthly_obligations, "monthly_obligations")) end)
  |> prod_sum.()
# ---- audited financials ------------------------------------------------------
# Field IDs: *_itr_and_financials.finance_type / financial_year,
#            *_profit_and_loss_account.total_revenue / profit_after_tax,
#            *_debits.depreciation_and_amortisation | depreciation_and_amortization /
#            interest_expense / director_remuneration / udfd["Salary to promoter"],
#            *_credits.non_operating_income / other_operating_revenue_income /
#            udfd["Rental Income"] / udfd["Rental Income Supported"],
#            *_itr.itr_filing_date
prod_itr_rows = prod_find.("_itr_and_financials")

prod_fy_of = fn row -> to_string(get2.(row, :financial_year, "financial_year") || "") end

prod_audited_rows =
  prod_itr_rows
  |> Enum.filter(fn row -> to_string(get2.(row, :finance_type, "finance_type")) == "Audited" end)
  |> Enum.sort_by(prod_fy_of, :desc)

prod_latest_audited = List.first(prod_audited_rows) |> as_map.()
prod_prior_audited = Enum.at(prod_audited_rows, 1) |> as_map.()

prod_revenue_of = fn row -> prod_money.(get2.(prod_child.(row, "_profit_and_loss_account"), :total_revenue, "total_revenue")) end
prod_pat_of = fn row -> prod_money.(get2.(prod_child.(row, "_profit_and_loss_account"), :profit_after_tax, "profit_after_tax")) end

prod_audited_turnover = prod_revenue_of.(prod_latest_audited)
prod_prior_turnover = prod_revenue_of.(prod_prior_audited)
prod_audited_fy = prod_fy_of.(prod_latest_audited)

prod_pat = prod_pat_of.(prod_latest_audited)
prod_prior_pat = prod_pat_of.(prod_prior_audited)
prod_profitable_years = Enum.count([prod_pat, prod_prior_pat], fn value -> is_number(value) and value > 0 end)

prod_debits = prod_child.(prod_latest_audited, "_debits")
prod_credits = prod_child.(prod_latest_audited, "_credits")
prod_debits_udf = udf.(prod_debits)
prod_credits_udf = udf.(prod_credits)

# Combined depreciation-and-amortisation (UK spelling first, US spelling on SP).
prod_dep_amort =
  prod_money.(get2.(prod_debits, :depreciation_and_amortisation, "depreciation_and_amortisation")) ||
    prod_money.(get2.(prod_debits, :depreciation_and_amortization, "depreciation_and_amortization"))

prod_interest = prod_money.(get2.(prod_debits, :interest_expense, "interest_expense"))

prod_promoter_salary =
  case prod_const_kind do
    :sp -> to_num.(Map.get(prod_debits_udf, "Salary to promoter"))
    _ -> prod_money.(get2.(prod_debits, :director_remuneration, "director_remuneration"))
  end

prod_pl_revenue = prod_money.(get2.(prod_credits, :revenue, "revenue"))
prod_rental_income =
  prod_money.(get2.(prod_credits, :other_operating_revenue_income, "other_operating_revenue_income")) ||
    to_num.(Map.get(prod_credits_udf, "Rental Income"))

prod_rental_supported? = prod_yes.(Map.get(prod_credits_udf, "Rental Income Supported"))
prod_supported_rent = if prod_rental_supported?, do: prod_rental_income, else: nil
prod_other_income = prod_money.(get2.(prod_credits, :non_operating_income, "non_operating_income"))

prod_itr_filing_date =
  prod_deep.(prod_deep, prod_audited_rows ++ prod_itr_rows, "#{prod_prefix || "sole_proprietorship"}_itr", 0)
  |> Enum.map(fn row -> get2.(row, :itr_filing_date, "itr_filing_date") end)
  |> Enum.filter(fn value -> match?(%Date{}, value) end)
  |> case do
    [] -> nil
    dates -> Enum.max_by(dates, &Date.to_erl/1)
  end

prod_fy_end =
  case Regex.run(~r/(\d{4})/, prod_audited_fy) do
    [_, year] -> Date.new!(String.to_integer(year) + 1, 3, 31)
    _ -> nil
  end

prod_itr_gap_months =
  if match?(%Date{}, prod_itr_filing_date) and match?(%Date{}, prod_fy_end),
    do: Date.diff(prod_itr_filing_date, prod_fy_end) / 30.44,
    else: nil

# ---- balance sheet -----------------------------------------------------------
# Field IDs: *_balance_sheet.total_liabilities / total_equity / total_assets
prod_balance_sheet = prod_find.("_balance_sheet") |> List.first() |> as_map.()
prod_bs_udf = udf.(prod_balance_sheet)

# F13/F14: Tangible Net Worth UDF is preferred over the native total_equity
# fallback (both represent the same figure on a clean file, but the UDF is
# the field the CAM/policy actually names).
prod_tnw =
  to_num.(Map.get(prod_bs_udf, "Tangible Net Worth")) ||
    prod_money.(get2.(prod_balance_sheet, :total_equity, "total_equity"))

# G-06: *_balance_sheet.total_liabilities is populated with the full
# balance-sheet FOOTING (= Total Assets, includes net worth), not TOL - the
# CAM's own figure equals Total Assets exactly. Dash's leverage gate needs
# TOL = footing - TNW; loading the raw footing overstates leverage. Fall
# back to the raw footing only when TNW is unavailable (better than a gap,
# but will still overstate leverage in that case).
prod_bs_footing = prod_money.(get2.(prod_balance_sheet, :total_liabilities, "total_liabilities"))

prod_tol =
  if is_number(prod_bs_footing) and is_number(prod_tnw),
    do: prod_bs_footing - prod_tnw,
    else: prod_bs_footing

prod_tol_tnw = if is_number(prod_tol) and is_number(prod_tnw) and prod_tnw > 0, do: prod_tol / prod_tnw, else: nil

# ---- GST ---------------------------------------------------------------------
# Field IDs: *_gst_analysis.udfd["GST Turnover 12M"] / udfd["Cash Sales Validated"],
#            *_gst_analysis.turnover / gross_sales
prod_gst_rows = prod_find.("_gst_analysis")

prod_gst_12m =
  Enum.find_value(prod_gst_rows, fn row -> to_num.(Map.get(udf.(row), "GST Turnover 12M")) end) ||
    Enum.find_value(prod_gst_rows, fn row -> prod_money.(get2.(row, :turnover, "turnover")) end) ||
    Enum.find_value(prod_gst_rows, fn row -> prod_money.(get2.(row, :gross_sales, "gross_sales")) end)

# G-02: policy requires signed-off bill/ledger evidence before cash sales can be
# considered at all ("mandatory... otherwise cash sales cannot be considered").
# Absent or false "Cash Sales Supported" must zero the value out, not just skip
# a percentage sanity check - an unsupported figure is not partially valid.
prod_cash_sales_raw = Enum.find_value(prod_gst_rows, fn row -> to_num.(Map.get(udf.(row), "Cash Sales Validated")) end)
prod_cash_sales_supported? = Enum.find_value(prod_gst_rows, fn row -> prod_yes.(Map.get(udf.(row), "Cash Sales Supported")) end) || false
prod_cash_sales = if prod_cash_sales_supported?, do: prod_cash_sales_raw, else: nil

# ---- banking -----------------------------------------------------------------
# Field IDs: *_bank_accounts.account_type / account_age,
#            *_banking_analysis.average_bank_balance / udfd["Live Private Funding Accounts (count)"],
#            *_banking_analysis_breakdowns.statement_from / statement_to /
#              udfd["5th Balance" ... "30th Balance"],
#            *_banking_analysis_breakdown_credit.business_credits / no_of_credit_transactions,
#            *_banking_analysis_breakdown_debit.no_of_debit_transactions,
#            *_banking_analysis_breakdown_hygiene_check.no_of_iw_cheque_returns /
#              no_of_ow_cheque_returns / no_of_emi_bounces
prod_accounts = prod_find.("_bank_accounts")
prod_banking_analysis = prod_find.("_banking_analysis")
prod_breakdowns = prod_find.("_banking_analysis_breakdowns")

prod_bd_key = fn row ->
  date = get2.(row, :statement_to, "statement_to") || get2.(row, :statement_from, "statement_from") || get2.(row, :last_transaction_date, "last_transaction_date")
  if match?(%Date{}, date), do: Date.to_erl(date), else: {0, 0, 0}
end

# Newest month first. ABB uses only the configured policy lookback window:
# six months for DST and the configured statement period for other schedules.
prod_bd_sorted = Enum.sort_by(prod_breakdowns, prod_bd_key, :desc)

prod_day_keys = ["5th Balance", "10th Balance", "15th Balance", "20th Balance", "25th Balance", "30th Balance"]
prod_abb_months_required = round(prod_rs.statement_months)

prod_month_abbs =
  prod_bd_sorted
  |> Enum.take(prod_abb_months_required)
  |> Enum.map(fn row ->
    row_udf = udf.(row)
    prod_day_keys |> Enum.map(fn key -> to_num.(Map.get(row_udf, key)) end) |> prod_formulas.mean.()
  end)
  |> Enum.filter(&is_number/1)

prod_breakdown_abb =
  if length(prod_month_abbs) == prod_abb_months_required,
    do: prod_formulas.mean.(prod_month_abbs),
    else: nil

prod_average_abb_fallback =
  prod_banking_analysis
  |> Enum.map(fn row -> prod_money.(get2.(row, :average_bank_balance, "average_bank_balance")) end)
  |> prod_formulas.mean.()

prod_abb =
  if prod_ruleset == "DST",
    do: prod_breakdown_abb,
    else: prod_breakdown_abb || prod_average_abb_fallback

prod_abb_fallback? =
  prod_ruleset != "DST" and is_nil(prod_breakdown_abb) and is_number(prod_average_abb_fallback)
prod_adjusted_abb = prod_formulas.adjusted_abb.(prod_abb, prod_addback)

# G-12b: business_credits has been observed carrying the CAM's raw unsplit
# total inflow (identical to total_credits), overstating the churn
# numerator. Where the CAM/extractor separately populates total_credits
# alongside contra_credits/non_business_credits/loan_disbursals, derive the
# net figure per K11's own spec (net = total_credits - contra_credits,
# extended to also exclude non-business and in-window loan disbursals).
# Falls back to business_credits as-is when those breakdown fields are
# absent (today's CAM reality) - behaviour is unchanged until the CAM
# template starts populating them, at which point this corrects itself with
# no further code change.
prod_bd_credits =
  Enum.map(prod_bd_sorted, fn row ->
    credit_row = prod_child.(row, "_banking_analysis_breakdown_credit")
    total = prod_money.(get2.(credit_row, :total_credits, "total_credits"))
    contra = prod_money.(get2.(credit_row, :contra_credits, "contra_credits"))
    non_business = prod_money.(get2.(credit_row, :non_business_credits, "non_business_credits"))
    loan_disbursals = prod_money.(get2.(credit_row, :loan_disbursals, "loan_disbursals"))
    business = prod_money.(get2.(credit_row, :business_credits, "business_credits"))

    if is_number(total),
      do: total - (contra || 0.0) - (non_business || 0.0) - (loan_disbursals || 0.0),
      else: business
  end)
prod_credit_months = Enum.count(prod_bd_credits, &is_number/1)
prod_annual_credits = prod_formulas.annualise.(prod_sum.(prod_bd_credits), prod_credit_months * 1.0)

prod_bd_credit_txns = Enum.map(prod_bd_sorted, fn row -> to_num.(get2.(prod_child.(row, "_banking_analysis_breakdown_credit"), :no_of_credit_transactions, "no_of_credit_transactions")) end)
prod_bd_debit_txns = Enum.map(prod_bd_sorted, fn row -> to_num.(get2.(prod_child.(row, "_banking_analysis_breakdown_debit"), :no_of_debit_transactions, "no_of_debit_transactions")) end)

prod_bd_hygiene = Enum.map(prod_bd_sorted, fn row -> prod_child.(row, "_banking_analysis_breakdown_hygiene_check") end)
prod_bd_iw = Enum.map(prod_bd_hygiene, fn row -> to_num.(get2.(row, :no_of_iw_cheque_returns, "no_of_iw_cheque_returns")) end)
prod_bd_ow = Enum.map(prod_bd_hygiene, fn row -> to_num.(get2.(row, :no_of_ow_cheque_returns, "no_of_ow_cheque_returns")) end)
prod_bd_emi = Enum.map(prod_bd_hygiene, fn row -> to_num.(get2.(row, :no_of_emi_bounces, "no_of_emi_bounces")) end)

prod_hygiene_rows = prod_find.("_hygiene_check") ++ prod_find.("_hygiene_checks")

# G-09: matrix items 13/14 are a 6-month window (policy text: "Inward Cheque
# returns in Last 6 Months" / "Outward ... Last 6 Months"), but iw_cnt/ow_cnt
# in prod_thresholds were being compared against a full-dataset lifetime sum -
# on a 12-month CAM that silently doubles the real figure. prod_bd_sorted is
# already sorted most-recent-first, so the last 6 months is simply its head.
# The threshold constants themselves (10/15 base caps) are unchanged - they
# already match UBL_udc.exs's tier_cheque_inward/outward and matrix 13/14's
# Director/MD tiers exactly; only the window was missing.
prod_bd_iw_6m = Enum.take(prod_bd_iw, 6)
prod_bd_ow_6m = Enum.take(prod_bd_ow, 6)
prod_bd_emi_6m = Enum.take(prod_bd_emi, 6)
prod_bd_debit_txns_6m = Enum.take(prod_bd_debit_txns, 6)

prod_iw_total = if Enum.any?(prod_bd_iw_6m, &is_number/1), do: prod_sum.(prod_bd_iw_6m), else: Enum.find_value(prod_hygiene_rows, fn row -> to_num.(get2.(row, :no_of_iw_cheque_returns, "no_of_iw_cheque_returns")) end)
prod_ow_total = if Enum.any?(prod_bd_ow_6m, &is_number/1), do: prod_sum.(prod_bd_ow_6m), else: Enum.find_value(prod_hygiene_rows, fn row -> to_num.(get2.(row, :no_of_ow_cheque_returns, "no_of_ow_cheque_returns")) end)
prod_emi_bounces = if Enum.any?(prod_bd_emi, &is_number/1), do: prod_sum.(prod_bd_emi), else: Enum.find_value(prod_hygiene_rows, fn row -> to_num.(get2.(row, :no_of_emi_bounces, "no_of_emi_bounces")) end)
prod_emi_bounces_6m = if length(prod_bd_emi_6m) == 6 and Enum.all?(prod_bd_emi_6m, &is_number/1), do: prod_sum.(prod_bd_emi_6m), else: nil
prod_debit_txns = if Enum.any?(prod_bd_debit_txns_6m, &is_number/1), do: prod_sum.(prod_bd_debit_txns_6m), else: nil

prod_take3 = fn values, drop -> values |> Enum.drop(drop) |> Enum.take(3) end
prod_latest3_credits = if length(prod_bd_sorted) >= 6, do: prod_sum.(prod_take3.(prod_bd_credits, 0)), else: nil
prod_prior3_credits = if length(prod_bd_sorted) >= 6, do: prod_sum.(prod_take3.(prod_bd_credits, 3)), else: nil
prod_latest3_iw = if length(prod_bd_sorted) >= 6, do: prod_sum.(prod_take3.(prod_bd_iw, 0)), else: nil
prod_prior3_iw = if length(prod_bd_sorted) >= 6, do: prod_sum.(prod_take3.(prod_bd_iw, 3)), else: nil
prod_iw_last3 = if length(prod_bd_sorted) >= 3, do: prod_sum.(prod_take3.(prod_bd_iw, 0)), else: nil
prod_emi_bounces_3m = if length(prod_bd_emi) >= 3 and Enum.all?(prod_take3.(prod_bd_emi, 0), &is_number/1), do: prod_sum.(prod_take3.(prod_bd_emi, 0)), else: nil

prod_private_funding = Enum.find_value(prod_banking_analysis, fn row -> to_num.(Map.get(udf.(row), "Live Private Funding Accounts (count)")) end)

prod_ecs_return_trend =
  Enum.find_value(prod_banking_analysis, fn row ->
    info = udf.(row)
    latest = to_num.(Map.get(info, "ECS Returns (Latest 3M)"))
    prior = to_num.(Map.get(info, "ECS Returns (Prior 3M)"))
    if is_number(latest) and is_number(prior), do: %{latest: latest, prior: prior}
  end)

prod_bkp_asset_creation = Map.get(prod_lr_udf, "BKP Asset Creation Confirmed")
prod_bkp_ownership_proof = Map.get(prod_lr_udf, "BKP Ownership Proof Verified")

# G-10: derive account vintage rather than trust a manually-typed account_age
# - a hand-entered value sitting exactly on a policy threshold (e.g. exactly
# the BKP vintage floor) is unverifiable. Preferred source: the matching
# existing_loans tradeline's loan_start_date, joined to the CC/OD bank account
# by lender/bank name (this is the account's true opening date - the CAM's own
# Liability Sheet is the one place vintage actually appears reliably). Falls
# back to the earliest banking statement on file, which understates vintage
# whenever the collected statement window is shorter than the account's real
# age - still safer than a manually-typed figure that could be entered to
# just clear the floor.
prod_od_tradeline_start =
  prod_accounts
  |> Enum.flat_map(fn acct ->
    bank_name = to_string(get2.(acct, :bank_name, "bank_name") || "") |> String.downcase() |> String.trim()

    if bank_name == "" do
      []
    else
      Enum.filter(prod_all_loans, fn loan ->
        lender = to_string(get2.(loan, :lender_name, "lender_name") || "") |> String.downcase() |> String.trim()
        lender != "" and (String.contains?(lender, bank_name) or String.contains?(bank_name, lender))
      end)
    end
  end)
  |> Enum.map(fn loan -> get2.(loan, :loan_start_date, "loan_start_date") end)
  |> Enum.filter(fn d -> match?(%Date{}, d) end)
  |> case do
    [] -> nil
    dates -> Enum.min_by(dates, &Date.to_erl/1)
  end

prod_earliest_statement =
  prod_banking_analysis
  |> Enum.map(fn row -> get2.(row, :statement_from, "statement_from") || get2.(row, :statement_to, "statement_to") end)
  |> Enum.filter(fn d -> match?(%Date{}, d) end)
  |> case do
    [] -> nil
    dates -> Enum.min_by(dates, &Date.to_erl/1)
  end

prod_derived_vintage_source = prod_od_tradeline_start || prod_earliest_statement

prod_derived_vintage =
  if match?(%Date{}, prod_derived_vintage_source),
    do: Date.diff(Date.utc_today(), prod_derived_vintage_source) / 30.44,
    else: nil

prod_bkp_vintage =
  prod_derived_vintage ||
    (prod_accounts
     |> Enum.map(fn row -> to_num.(get2.(row, :account_age, "account_age")) end)
     |> Enum.filter(&is_number/1)
     |> case do
       [] -> nil
       values -> Enum.max(values)
     end)

prod_account_types = Enum.map(prod_accounts, fn row -> to_string(get2.(row, :account_type, "account_type") || "") end)
prod_has_od_account? = Enum.any?(prod_account_types, &(&1 in ["OverdraftAccount", "CashCreditAccount"]))

# G-23: cc_od_utilization and no_of_days_limits_overdrawn are stored schema
# fields on the monthly banking_analysis / hygiene_check rows but were never
# read anywhere - meaning a fully-drawn OD balance behind an ABB comfort
# figure was invisible. Mirrors the existing breakdown-preferred, flat-row-
# fallback pattern used for I/W, O/W and EMI-bounce counts above.
prod_bd_days_overdrawn = Enum.map(prod_bd_hygiene, fn row -> to_num.(get2.(row, :no_of_days_limits_overdrawn, "no_of_days_limits_overdrawn")) end)
prod_days_overdrawn = if Enum.any?(prod_bd_days_overdrawn, &is_number/1), do: prod_sum.(prod_bd_days_overdrawn), else: Enum.find_value(prod_hygiene_rows, fn row -> to_num.(get2.(row, :no_of_days_limits_overdrawn, "no_of_days_limits_overdrawn")) end)

prod_od_utilisation_values =
  prod_banking_analysis
  |> Enum.map(fn row -> to_num.(get2.(row, :cc_od_utilization, "cc_od_utilization")) end)
  |> Enum.filter(&is_number/1)

prod_od_utilisation = if prod_od_utilisation_values == [], do: nil, else: prod_formulas.mean.(prod_od_utilisation_values)

# ---- business profile --------------------------------------------------------
# Field IDs: *_business_info.years_in_business / office_type /
#            udfd["Industry Classification"] / udfd["Negative-List Activity*"];
#            loan_requirement.udfd["Industry Margin %"] / ["GTP Margin Source"] /
#            ["GST Margin Source"] (Eligibility Check overrides),
#            *_verification_details.verified_vintage / type_of_verification /
#            place_of_verification / verification_status,
#            loan_requirement.udfd["Residence Ownership Type"]
#            OR borrowers/sole_prop.accomodation_type (captured in Family Info)
#            (+ eligibility_industry_margin_pct_by_label from UBL_udc.exs)
prod_bi_udf = udf.(prod_business_info)
prod_vintage = to_num.(get2.(prod_business_info, :years_in_business, "years_in_business"))
prod_office_type = get2.(prod_business_info, :office_type, "office_type")

# Residence ownership is captured primarily on party Family Info:
#   sole_proprietorship_family_info.accomodation_type (Owned / Rented / Leased / Shared)
# Optional alternate (PD form only — NOT on Loan Requirement intake):
#   loan_requirement.udfd["Residence Ownership Type"] (Own House / Rented House)
prod_party_accommodation = fn party ->
  direct =
    get2.(party, :accomodation_type, "accomodation_type") ||
      get2.(party, :accommodation_type, "accommodation_type")

  family_rows =
    prod_list.(get2.(party, :family_info, "family_info")) ++
      prod_list.(get2.(party, :sole_proprietorship_family_info, "sole_proprietorship_family_info")) ++
      prod_list.(get2.(party, :Sole_proprietorship_family_info, "Sole_proprietorship_family_info"))

  nested =
    Enum.find_value(family_rows, fn fi ->
      get2.(fi, :accomodation_type, "accomodation_type") ||
        get2.(fi, :accommodation_type, "accommodation_type")
    end)

  direct || nested
end

prod_accommodation_type =
  Enum.find_value(prod_borrowers, prod_party_accommodation) ||
    Enum.find_value(prod_list.(sole_proprietorships), prod_party_accommodation)

prod_residence_type =
  case Map.get(prod_lr_udf, "Residence Ownership Type") do
    value when value not in [nil, ""] -> value
    _ -> prod_accommodation_type
  end

prod_business_owned? = fn value ->
  to_string(value || "") in ["Owned", "Own", "Self Owned", "Owned by family"]
end

prod_residence_owned? = fn value ->
  v = to_string(value || "")

  v in [
    "Own House",
    "Owned",
    "Own",
    "Self Owned",
    "Owned by family",
    "Self",
    "Spouse",
    "Father",
    "Mother",
    "Father-in-law",
    "Mother-in-law",
    "Son",
    "Daughter",
    "Daughter-in-law",
    "Brother",
    "Brother-in-law",
    "Sister",
    "Sister-in-law",
    "Uncle",
    "Aunt",
    "Cousin",
    "Son-in-law"
  ]
end

prod_industry = Map.get(prod_bi_udf, "Industry Classification")

# G-15b: auto-derive Negative-List Activity from Industry Classification so a
# qualifying industry is never missed purely because the CAM/maker left the
# manual field blank. This table intentionally covers only mappings confirmed
# against a real case - it is NOT a substitute for the full policy-approved
# Industry Classification -> Negative-List Activity table (646 CAM labels vs.
# 8 restricted categories). An unmatched industry must stay nil (falls through
# to the existing gap below) rather than default to "None".
prod_negative_list_from_industry = %{
  "Manufacturing > Manufacture of paper and paper products > Corrugated paper and paper board, paper cups, saucers, plates etc" => "Paper Product"
}

prod_activity =
  Map.get(prod_bi_udf, "Negative-List Activity*") || Map.get(prod_negative_list_from_industry, prod_industry)
# Margin-source overrides now live on loan_requirement.udfd (Eligibility
# Check), not business_info - business_info only captures Industry
# Classification, which drives the default (Industry-sourced) margin.
prod_manual_margin = to_num.(Map.get(prod_lr_udf, "Industry Margin %"))
prod_margin_source =
  case prod_program do
    "GST" -> Map.get(prod_lr_udf, "GST Margin Source") || "Industry"
    _ -> Map.get(prod_lr_udf, "GTP Margin Source") || "Industry"
  end

# Locked contract: margin = eligibility_industry_margin_pct_by_label[Industry Classification],
# with Industry Margin % as the Manual lever. The lookup table lives in UBL_udc.exs;
# soft-load it when the sibling file is readable (local / package disk), otherwise
# fall back to the UDF that the form populates from the same table.
prod_industry_margin_map =
  try do
    candidates = [
      Path.expand("Demo Configs/demo-originator.mannjal/ardent_ubl/UBL_udc.exs"),
      Path.expand("UBL_udc.exs")
    ]

    Enum.find_value(candidates, fn path ->
      if File.exists?(path) do
        source = File.read!(path)

        case Regex.run(~r/eligibility_industry_margin_pct_by_label = (%\{[\s\S]*?\n\})\n/, source) do
          [_, map_src] ->
            {map, _} = Code.eval_string(map_src)
            if is_map(map), do: map

          _ ->
            nil
        end
      end
    end) || %{}
  rescue
    _ -> %{}
  end

prod_lookup_margin =
  if prod_present.(prod_industry), do: Map.get(prod_industry_margin_map, prod_industry), else: nil

# Group is reference-only metadata (the classification table's numeric NIC-
# style code) - it never determines margin (the same code recurs against
# different margins depending on the Group Name text, e.g. a generic vs
# Wholesale vs Retail variant of the same code), so it is looked up
# separately here purely for display. Mirrors prod_industry_margin_map's
# soft-load pattern exactly.
prod_industry_group_map =
  try do
    candidates = [
      Path.expand("Demo Configs/demo-originator.mannjal/ardent_ubl/UBL_udc.exs"),
      Path.expand("UBL_udc.exs")
    ]

    Enum.find_value(candidates, fn path ->
      if File.exists?(path) do
        source = File.read!(path)

        case Regex.run(~r/eligibility_industry_group_by_label = (%\{[\s\S]*?\n\})\n/, source) do
          [_, map_src] ->
            {map, _} = Code.eval_string(map_src)
            if is_map(map), do: map

          _ ->
            nil
        end
      end
    end) || %{}
  rescue
    _ -> %{}
  end

prod_industry_group =
  if prod_present.(prod_industry), do: Map.get(prod_industry_group_map, prod_industry), else: nil

# Show each edit shortcut only when one of the fields that shortcut covers is
# actually missing; a passing rule must not leave a generic section shortcut.
prod_action_missing? = fn value -> value in [nil, "", [], %{}, "-", 0, 0.0] end

party_action_rows =
  if prod_action_missing?.(prod_residence_type) do
    [[
      "Edit party details",
      "Action: Party → Applicant → Family Info → set Accommodation Type/Residence Ownership (Own / Rented / Leased). No BRE action is required for No. of Earning Members, No. of Members, or Period of Stay.",
      badge_action,
      ["form", "Party", create_sole_prop_encoded],
      "Eligibility Assessment"
    ]]
  else
    []
  end

business_action_rows =
  if Enum.any?([prod_office_type, prod_industry, prod_vintage], fn value -> prod_action_missing?.(value) end) do
    [[
      "Edit business profile",
      "Action: Business → Business Info → set Office Type, Industry Classification, and Business Vintage (Years).",
      badge_action,
      ["form", "Business", sole_prop_business_info_encoded],
      "Eligibility Assessment"
    ]]
  else
    []
  end

eligibility_assessment_action_rows = party_action_rows ++ business_action_rows

# G-05: implement Margin Source = Financial (gross_profit / total_revenue) -
# a stated TODO in both engines; today "Financial" silently falls back to
# Manual/Industry. cogs lives on the same *_debits entity as interest/D&A.
prod_cogs = prod_money.(get2.(prod_debits, :cogs, "cogs"))
prod_gross_profit = if is_number(prod_audited_turnover) and is_number(prod_cogs), do: prod_audited_turnover - prod_cogs, else: nil
prod_financial_margin = if is_number(prod_gross_profit) and is_number(prod_audited_turnover) and prod_audited_turnover > 0, do: prod_gross_profit / prod_audited_turnover * 100.0, else: nil

prod_margin_raw =
  case prod_margin_source do
    "Manual" -> prod_manual_margin
    "Financial" -> prod_financial_margin || to_num.(prod_lookup_margin) || prod_manual_margin
    _ -> to_num.(prod_lookup_margin) || prod_manual_margin
  end

# G-05: never propagate a zero/negative margin - the CAM's GST tab has
# shipped a margin of 0, which zeroes assessed income outright.
prod_margin = if is_number(prod_margin_raw) and prod_margin_raw > 0, do: prod_margin_raw, else: nil

prod_verifications = prod_find.("_verification_details")
# G-15c: verified_vintage is typed as a DURATION (years), but the CAM has been
# observed writing a raw CALENDAR YEAR into this same field (e.g. 2017),
# which then passes every stability threshold trivially. Reject anything
# outside a sane duration range rather than trust it silently.
prod_stability =
  prod_verifications
  |> Enum.map(fn row -> to_num.(get2.(row, :verified_vintage, "verified_vintage")) end)
  |> Enum.filter(fn v -> is_number(v) and v >= 0 and v < 100 end)
  |> case do
    [] -> nil
    values -> Enum.max(values)
  end

prod_verification_positive? = fn rows ->
  Enum.any?(rows, fn row -> to_string(get2.(row, :verification_status, "verification_status")) in ["Positive", "Yes", "Completed", "Verified"] end)
end

prod_verification_adverse? = fn rows ->
  Enum.any?(rows, fn row -> to_string(get2.(row, :verification_status, "verification_status")) in ["Negative", "Refer", "No", "Failed"] end)
end

prod_cpv_rows = Enum.filter(prod_verifications, fn row -> to_string(get2.(row, :type_of_verification, "type_of_verification")) in ["Physical PD", "Virtual PD", "Physical FI", "PhysicalPD", "VirtualPD", "PhysicalFI"] end)
prod_reference_rows = Enum.filter(prod_verifications, fn row -> to_string(get2.(row, :type_of_verification, "type_of_verification")) in ["Reference Verification", "ReferenceVerification", "Telephonic Verification", "TeleVerification"] end)
prod_cpv_places = Enum.map(prod_cpv_rows, fn row -> to_string(get2.(row, :place_of_verification, "place_of_verification")) end)

# ---- KYC ---------------------------------------------------------------------
# Field IDs: *_kyc_info.document_type / document_uid / valid_till /
#            verification_status
prod_kyc_rows = prod_find.("_kyc_info")

prod_kyc_valid? = fn row ->
  uid = get2.(row, :document_uid, "document_uid") || get2.(row, :document_uid_v1, "document_uid_v1")
  valid_till = get2.(row, :valid_till, "valid_till")
  expired? = match?(%Date{}, valid_till) and Date.compare(valid_till, prod_today) == :lt
  prod_present.(uid) and not expired?
end

prod_kyc_verified_yes? = fn row ->
  to_string(get2.(row, :verification_status, "verification_status") || "") == "Yes"
end

prod_kyc_of = fn keywords ->
  Enum.filter(prod_kyc_rows, fn row ->
    doc = String.downcase(to_string(get2.(row, :document_type, "document_type") || ""))
    Enum.any?(keywords, fn word -> String.contains?(doc, word) end)
  end)
end

prod_pan_rows = prod_kyc_of.(["pan"])
prod_aadhaar_rows = prod_kyc_of.(["aadhar", "aadhaar"])
prod_ovd_rows = prod_kyc_of.(["aadhar", "aadhaar", "passport", "voter", "driving"])
prod_registration_rows = prod_kyc_of.(["udyam", "udhyam", "gst", "shop", "msme", "trade licence", "trade license", "incorporation", "partnership deed"])
prod_constitution_doc_rows = prod_kyc_of.(["partnership deed", "incorporation", "memorandum", "articles", "udyam", "gst"])
prod_address_doc_rows = prod_kyc_of.(["rental agreement", "lease deed", "electricity", "bills", "aadhar", "aadhaar", "passport"])

# ---- income ------------------------------------------------------------------
# Field IDs: *_other_income_and_expenses.average_gross_receipts_per_month
prod_gross_receipts_pm =
  prod_find.("_other_income_and_expenses")
  |> Enum.map(fn row -> prod_money.(get2.(row, :average_gross_receipts_per_month, "average_gross_receipts_per_month")) end)
  |> Enum.filter(&is_number/1)
  |> List.first()

prod_policy_turnover = prod_audited_turnover || prod_gst_12m

# GTP cash-sales term.
# Retail / Kerala: 75% of the validated last-six-month bills (aggregate ÷ 6).
# DST: either (a) 2× the mean of Month 1/2/3 Revenue* cash-sales bills, or
# (b) base GTP income with no cash-sales uplift when the 3-month series is absent.
# DST eligibility remains controlled by FOIR 75% (deviation up to 80%), latest-
# six-month ABB and the 1.5x ABB/EMI requirement.
prod_other_income_rows = prod_find.("_other_income_and_expenses")

prod_dst_cash_months =
  prod_other_income_rows
  |> Enum.flat_map(fn row ->
    row_udf = udf.(row)

    [
      to_num.(Map.get(row_udf, "Month 1 Revenue*")) || to_num.(Map.get(row_udf, "Month 1 Revenue")),
      to_num.(Map.get(row_udf, "Month 2 Revenue*")) || to_num.(Map.get(row_udf, "Month 2 Revenue")),
      to_num.(Map.get(row_udf, "Month 3 Revenue*")) || to_num.(Map.get(row_udf, "Month 3 Revenue"))
    ]
  end)
  |> Enum.filter(&is_number/1)

{prod_cash_term_monthly, prod_cash_term_status} =
  cond do
    prod_ruleset == "DST" and length(prod_dst_cash_months) >= 3 ->
      {2.0 * prod_formulas.mean.(Enum.take(prod_dst_cash_months, 3)), :dst_three_month_mean}

    prod_ruleset == "DST" ->
      {0.0, :dst_base_only}

    is_number(prod_cash_sales) ->
      {0.75 * prod_cash_sales / 6.0, :retail_six_month}

    true ->
      {0.0, :absent}
  end

prod_dst_trend_increasing? =
  if is_number(prod_latest3_credits) and is_number(prod_prior3_credits),
    do: prod_latest3_credits > prod_prior3_credits,
    else: nil

prod_gst_banking_gate_ok? =
  if is_number(prod_annual_credits) and is_number(prod_gst_12m) and is_number(prod_rs.banking_gate) and prod_gst_12m > 0,
    do: prod_annual_credits / prod_gst_12m * 100.0 >= prod_rs.banking_gate,
    else: nil

prod_gtp_income = prod_formulas.gtp_monthly_income.(prod_audited_turnover, prod_annual_credits, prod_margin, prod_cash_term_monthly)
prod_gst_income = prod_formulas.gst_monthly_income.(prod_gst_12m, prod_margin, prod_supported_rent, prod_pat)
prod_grp_annual = prod_formulas.grp_annual_income.(prod_gross_receipts_pm, prod_cash_sales, prod_prior_turnover)
prod_grp_income = if is_number(prod_grp_annual), do: prod_grp_annual / 12.0, else: nil
prod_itr_income = if is_number(prod_pat), do: prod_pat / 12.0, else: nil

prod_assessed_monthly_income =
  case prod_program do
    "GTP" -> prod_gtp_income
    "GST" -> prod_gst_income
    "GRP-SEP" -> if prod_const_kind == :sp, do: prod_grp_income, else: nil
    "ITR" -> prod_itr_income
    _ -> nil
  end

# Completeness-gated sister-concern income uplift (incomplete → 0).
prod_assessed_monthly_income =
  if is_number(prod_assessed_monthly_income) do
    prod_assessed_monthly_income + prod_sc_monthly_income
  else
    prod_assessed_monthly_income
  end

prod_proposed_emi = prod_formulas.emi.(prod_app_amount, prod_roi, prod_tenure)
prod_foir = prod_formulas.foir_pct.(prod_assessed_monthly_income, prod_obligations, prod_proposed_emi)

prod_foir_cap =
  cond do
    prod_program == "BKP" -> 150.0
    prod_ruleset == "DST" -> 75.0
    # Kerala is a flat 65% on every programme (workbook tab override).
    prod_ruleset == "Kerala" -> 65.0
    prod_program == "GRP-SEP" and prod_app_amount > 2_500_000 -> 60.0
    prod_program in ["GTP", "GST"] and prod_app_amount > 5_000_000 -> 60.0
    true -> 65.0
  end

prod_required_abb_emi =
  cond do
    prod_ruleset == "DST" -> 1.5
    prod_ruleset == "Kerala" and prod_app_amount <= 5_000_000 -> 1.2
    prod_ruleset == "Kerala" -> 1.5
    prod_program == "BKP" and prod_app_amount <= 1_000_000 -> 1.2
    prod_program == "BKP" and prod_app_amount <= 1_500_000 -> 1.5
    prod_program == "BKP" -> 2.0
    prod_program == "GRP-SEP" -> 1.2
    prod_program == "GTP" and prod_app_amount <= 5_000_000 -> 1.2
    prod_program == "GTP" -> 1.5
    true -> nil
  end

prod_abb_emi = prod_formulas.abb_emi_ratio.(prod_adjusted_abb, prod_proposed_emi)
prod_cash_accrual = prod_formulas.cash_accrual.(prod_pat, prod_dep_amort, prod_interest, prod_promoter_salary)
prod_debt_service = if is_number(prod_obligations) and is_number(prod_proposed_emi), do: (prod_obligations + prod_proposed_emi) * 12.0, else: nil
prod_dscr = prod_formulas.dscr.(prod_cash_accrual, prod_debt_service)

# G-01 cross-programme capacity guard: BKP carries no income test of its own,
# so a file that would fail every capacity-based programme's FOIR/DSCR can
# otherwise sail through under BKP with zero visibility. Reuses the GTP/GST/
# ITR income and DSCR figures above, which are computed unconditionally
# regardless of which programme is actually selected.
prod_capacity_foir_cap =
  cond do
    prod_ruleset == "DST" -> 75.0
    prod_ruleset == "Kerala" -> 65.0
    prod_app_amount > 5_000_000 -> 60.0
    true -> 65.0
  end

prod_gtp_capacity_foir = prod_formulas.foir_pct.(prod_gtp_income, prod_obligations, prod_proposed_emi)
prod_gst_capacity_foir = prod_formulas.foir_pct.(prod_gst_income, prod_obligations, prod_proposed_emi)

prod_gtp_capacity_fail? = is_number(prod_gtp_capacity_foir) and prod_gtp_capacity_foir > prod_capacity_foir_cap
prod_gst_capacity_fail? = is_number(prod_gst_capacity_foir) and prod_gst_capacity_foir > prod_capacity_foir_cap
prod_itr_capacity_fail? = is_number(prod_dscr) and prod_dscr < 1.0

prod_capacity_fail_count = Enum.count([prod_gtp_capacity_fail?, prod_gst_capacity_fail?, prod_itr_capacity_fail?], & &1 == true)

# G-26: matrix item 19 (sanction > computed eligibility) only ever compares
# against the SELECTED programme's eligible amount, so it never fires under
# BKP even when the requested amount exceeds what a capacity-based
# programme would actually support. Compute ITR's eligible amount
# independently of the selected programme, the same way it's always
# computed when ITR itself is selected.
prod_itr_eligible_emi = if is_number(prod_cash_accrual) and is_number(prod_obligations), do: prod_cash_accrual / 12.0 - prod_obligations, else: nil
prod_itr_eligible_amount = if is_number(prod_itr_eligible_emi), do: prod_formulas.pv.(prod_itr_eligible_emi, prod_roi, prod_tenure), else: nil

# =============================================================================
# PASS 2 — eligibility caps, PV, band clamp, authoritative routing, migration
# =============================================================================
prod_caps = %{
  foir: prod_formulas.foir_emi_cap.(prod_assessed_monthly_income, prod_foir_cap, prod_obligations),
  abb: prod_formulas.abb_emi_cap.(prod_adjusted_abb, prod_required_abb_emi),
  dscr: prod_formulas.dscr_emi_cap.(prod_cash_accrual, prod_obligations, 1.0)
}

prod_required_caps =
  case prod_program do
    "GTP" -> [:foir, :abb]
    "GRP-SEP" -> [:foir, :abb]
    "GST" -> [:foir]
    "BKP" -> [:foir, :abb]
    "ITR" -> [:dscr]
    _ -> []
  end

{prod_band_floor, prod_band_cap} = prod_formulas.band.(prod_ruleset, prod_program)
prod_pv_fn = fn payment -> prod_formulas.pv.(payment, prod_roi, prod_tenure) end

{prod_eligible_amount, prod_missing_caps, prod_binding_key} =
  prod_formulas.eligible_amount.(prod_caps, prod_required_caps, prod_pv_fn, prod_band_cap)

prod_binding =
  case prod_binding_key do
    :foir -> "FOIR cap"
    :abb -> "ABB/EMI cap"
    :dscr -> "DSCR cap"
    _ -> "Not computed"
  end

prod_ruleset_authoritative =
  if is_number(prod_eligible_amount),
    do: prod_formulas.route.(prod_channel, prod_kerala?, prod_eligible_amount),
    else: prod_ruleset

prod_migrated? = prod_ruleset_authoritative != prod_ruleset
{prod_auth_floor, prod_auth_cap} = prod_formulas.band.(prod_ruleset_authoritative, prod_program)
prod_band_migrated? = {prod_auth_floor, prod_auth_cap} != {prod_band_floor, prod_band_cap}

# =============================================================================
# ROW CONSTRUCTORS
# =============================================================================
prod_row = fn section, name, result, status, action, ref, dev_key ->
  %{section: section, name: name, result: result, status: status, action: action, ref: ref, dev_key: dev_key, form_key: nil}
end

# Map a missing field path to the BRE edit form the user should open.
# Order matters: more specific paths (existing_loans before credit_info; kyc/bank before generic).
prod_form_for = fn field, _stage ->
  f = to_string(field || "")

  cond do
    String.contains?(f, "Constitution") -> :loan

    String.contains?(f, "sanction") or String.contains?(f, "repayment") or String.contains?(f, "PDC") or
        String.contains?(f, "eNACH") or String.contains?(f, "disbursement") or String.contains?(f, "credit shield") or
          String.contains?(f, "Loan Agreement") ->
      :sanction

    String.contains?(f, "verification") or String.contains?(f, "CPV") or String.contains?(f, "reference") or
        String.contains?(f, "verified vintage") ->
      :verification

    String.contains?(f, "kyc_info") or String.contains?(f, "PAN") or String.contains?(f, "OVD") or
        String.contains?(f, "registration document") or String.contains?(f, "address document") or
          String.contains?(f, "constitution document") ->
      :kyc

    # Existing-loan fields before bare credit_info (paths often nest under credit_info.existing_loans).
    String.contains?(f, "existing_loans") or String.contains?(f, "dpd") or
        String.contains?(f, "months to maturity") or String.contains?(f, "Months to Maturity") or
          String.contains?(f, "monthly_obligations") ->
      :existing_loans

    String.contains?(f, "credit_info") or String.contains?(f, "credit_score") or String.contains?(f, "enquiries") or
        String.contains?(f, "CMR") ->
      :credit

    String.contains?(f, "bank") or String.contains?(f, "ABB") or String.contains?(f, "hygiene") or
        String.contains?(f, "Private Funding") or String.contains?(f, "account_age") or
          String.contains?(f, "emi_bounce") or String.contains?(f, "business_credits") or
            String.contains?(f, "day-wise") ->
      :banking

    String.contains?(f, "office_type") or String.contains?(f, "Residence Ownership") ->
      :business

    String.contains?(f, "loan_requirement") or String.contains?(f, "Assessment Program") or
        String.contains?(f, "end_use") or String.contains?(f, "Catchment") or
          String.contains?(f, "applied_loan") or String.contains?(f, "proposed EMI") or
            String.contains?(f, "foir") or String.contains?(f, "abb cap") ->
      :loan

    String.contains?(f, "business_info") or String.contains?(f, "years_in_business") or
        String.contains?(f, "Industry") or String.contains?(f, "Negative") or String.contains?(f, "sister") or
          String.contains?(f, "itr") or String.contains?(f, "profit_and_loss") or
            String.contains?(f, "gst") or String.contains?(f, "balance_sheet") or
              String.contains?(f, "total_revenue") or String.contains?(f, "turnover") ->
      :business

    String.contains?(f, "borrowers") or String.contains?(f, "applicant_type") or String.contains?(f, "relationship") or
        String.contains?(f, "dob") or String.contains?(f, "gender") ->
      :applicants

    true ->
      nil
  end
end

# Short button labels only — btn-xs clips anything longer than ~10 chars
# into a blank black button (icon only). Put the full instruction in Result.
prod_form_button = fn
  :application -> "App"
  :applicants -> "Party"
  :kyc -> "KYC"
  :credit -> "Credit"
  :existing_loans -> "Loans"
  :banking -> "Bank"
  :loan -> "Loan"
  :business -> "Business"
  :verification -> "Verify"
  :sanction -> "Sanction"
  :deviation -> "Raise"
  _ -> "Open"
end

# Where the user should look inside the opened form.
prod_form_where = fn
  :application -> "Application Overview"
  :applicants -> "Party / Family Info"
  :kyc -> "KYC documents"
  :credit -> "Credit Info"
  :existing_loans -> "Existing Loans"
  :banking -> "Bank Accounts / Banking Analysis"
  :loan -> "Loan Requirement"
  :business -> "Business Info"
  :verification -> "Verification Details"
  :sanction -> "Sanction Details"
  :deviation -> "Pre-Sanction Deviations"
  _ -> "the form"
end

# Result column: explicit next step tied to the short Action button label.
prod_result_for_action = fn form_key, need ->
  button = prod_form_button.(form_key)
  where = prod_form_where.(form_key)
  "Click #{button} → in #{where}, #{need}"
end

# Plain-English "what is missing" for the Result column.
prod_missing_label = fn field ->
  f = to_string(field || "")

  cond do
    String.contains?(f, "verified vintage") -> "set Verified vintage (years at current premises)"
    String.contains?(f, "office_type") and String.contains?(f, "Residence") -> "set Office Type and Accomodation Type"
    String.contains?(f, "office_type") -> "set Office Type (Own / Rented / Leased)"
    String.contains?(f, "Residence Ownership") or String.contains?(f, "Accomodation") ->
      "set Accomodation Type (Own / Rented / Leased / Shared)"

    String.contains?(f, "Constitution") and String.contains?(f, "application") -> "set Constitution"
    String.contains?(f, "applicant_type") and String.contains?(f, "relationship") -> "set Applicant Type and Relationship on each party"
    String.contains?(f, "applicant_type") -> "set Applicant Type on each party"
    String.contains?(f, "dob") -> "set Date of birth (and loan tenure)"
    String.contains?(f, "Catchment") -> "set Catchment Distance (km)"
    String.contains?(f, "Negative") -> "set Negative-List Activity"
    String.contains?(f, "Industry") -> "set Industry Classification"
    String.contains?(f, "end_use") -> "set Loan end-use / purpose"
    String.contains?(f, "years_in_business") -> "set Years in business"
    String.contains?(f, "registration document") -> "add business registration document (Udyam / GST / Shop Act)"
    String.contains?(f, "document_uid") and String.contains?(f, "registration") -> "add registration Document UID and valid-till"
    String.contains?(f, "PAN") and String.contains?(f, "OVD") -> "add PAN and OVD rows with Document UID"
    String.contains?(f, "PAN") and String.contains?(f, "Aadhaar") -> "add PAN and Aadhaar KYC rows with Verification Status Yes"
    String.contains?(f, "constitution document") -> "add constitution / deed / incorporation document"
    String.contains?(f, "address document") -> "add address proof document with Document UID"
    String.contains?(f, "CPV") -> "add CPV / FI rows for residence and business"
    String.contains?(f, "place_of_verification") -> "set Place of verification for residence and business"
    String.contains?(f, "reference") -> "add reference / telephonic verification rows"
    String.contains?(f, "verification_status") -> "set Verification status"
    String.contains?(f, "credit_score") -> "capture consumer bureau credit score"
    String.contains?(f, "CMR") -> "capture Commercial CMR Rank (1-10)"
    String.contains?(f, "enquiries") -> "capture number of bureau enquiries"
    String.contains?(f, "dpd") -> "capture DPD over 30 days in last 12 months on existing loans"
    String.contains?(f, "emi_bounce") -> "capture number of EMI bounces"
    String.contains?(f, "consumer bureau") -> "add consumer bureau report"
    String.contains?(f, "commercial bureau") -> "add commercial bureau report"
    String.contains?(f, "account_age") -> "set bank account age (months)"
    String.contains?(f, "account_type") -> "set bank account type"
    String.contains?(f, "months to maturity") or String.contains?(f, "Months to Maturity") -> "set Months to Maturity on live loans"
    String.contains?(f, "day-wise") -> "capture day-wise bank balances for ABB"
    String.contains?(f, "business_credits") and String.contains?(f, "total_revenue") -> "capture business credits and audited turnover"
    String.contains?(f, "business_credits") -> "capture monthly business credits"
    String.contains?(f, "inward and outward") -> "capture inward / outward cheque return counts"
    String.contains?(f, "Private Funding") -> "set Live Private Funding Accounts (count)"
    String.contains?(f, "itr_filing_date") or String.contains?(f, "itr filing") -> "set ITR filing date and financial year"
    String.contains?(f, "Assessment Program") -> "select Assessment Program"
    String.contains?(f, "foir") or String.contains?(f, "abb cap") -> "complete required eligibility caps for the selected program"
    String.contains?(f, "repayment_instrument") or String.contains?(f, "repayment instrument") -> "set repayment instrument (eNACH / PDC)"
    String.contains?(f, "PDC") -> "add three security cheques (PDC)"
    String.contains?(f, "sister") -> "complete sister-concern Business Proof, Banking and ITR packs"
    true -> "capture #{prod_field_label.(field)}"
  end
end

prod_with_form = fn row, form_key -> Map.put(row, :form_key, form_key) end

prod_pass = fn section, name, result, ref -> prod_row.(section, name, result, :pass, "None", ref, nil) end
prod_fail = fn section, name, result, action, ref -> prod_row.(section, name, result, :fail, action, ref, nil) end

# Result = Click {button} → what to do. Action = short button label only.
prod_hold = fn section, name, field, stage, ref ->
  form_key = prod_form_for.(field, stage)
  button = prod_form_button.(form_key)
  result = prod_result_for_action.(form_key, prod_missing_label.(field))

  prod_row.(section, name, result, :incomplete, button, ref, nil)
  |> prod_with_form.(form_key)
end

# Gap and hold rows have identical rendering semantics.
prod_gap = prod_hold

# If caller already wrote a full result, keep it; otherwise prefix Click {button}.
prod_incomplete_row = fn section, name, result, action, form_key, ref ->
  button = if form_key, do: prod_form_button.(form_key), else: action

  final_result =
    cond do
      is_nil(form_key) -> result
      is_binary(result) and String.starts_with?(result, "Click ") -> result
      true -> prod_result_for_action.(form_key, result)
    end

  prod_row.(section, name, final_result, :incomplete, button, ref, nil)
  |> prod_with_form.(form_key)
end

prod_na = fn section, name, reason, ref -> prod_row.(section, name, "N/A", :na, reason, ref, nil) end

prod_dev = fn section, name, result, key, breach, ref ->
  guidance = prod_dev_action.(key, breach)

  prod_row.(
    section,
    name,
    "Click Raise → record this deviation. #{result}. #{guidance}",
    :dev,
    "Raise",
    ref,
    key
  )
  |> prod_with_form.(:deviation)
end

prod_section_key = %{
  "Demographics" => :demographics,
  "Business Profile & Verification" => :business,
  "Credit Bureau" => :bureau,
  "Banking & Financials" => :banking,
  "Income and Eligibility" => :income,
  "Loan Structure" => :loan,
  "Pre-disbursement Conditions" => :predisbursement
}

prod_sections_order = [
  "Demographics",
  "Business Profile & Verification",
  "Credit Bureau",
  "Banking & Financials",
  "Income and Eligibility",
  "Loan Structure",
  "Pre-disbursement Conditions"
]

# Catalogue: {section, workbook row name, kind, programme scope}.
# Scope :all renders on every programme; a list renders only when the captured
# assessment programme is in that list (workbook applicability column), so
# programme-conditional rows neither flood the output nor vanish silently.
prod_catalog = [
  {"Demographics", "Sourcing Channel Captured", :bre, :all},
  {"Demographics", "Eligible Business Constitution", :bre, :all},
  {"Demographics", "Mandatory Borrower, Co-borrower and Guarantor Structure", :bre, :all},
  {"Demographics", "Applicant and Co-applicant Age", :bre, :all},
  {"Demographics", "Catchment / Geographic Radius", :bre, :all},
  {"Demographics", "Negative, Non-eligible and High-risk Profile Screening", :bre, :all},
  {"Demographics", "DST Female Member Requirement", :bre, :all},
  {"Demographics", "Formal Business Registration", :ore, :all},
  {"Demographics", "KYC, OVD and PAN-Aadhaar Completion", :ore, :all},
  {"Demographics", "Constitution, Signature and Address Document Pack", :ore, :all},
  {"Business Profile & Verification", "Eligible Customer Segment", :bre, :all},
  {"Business Profile & Verification", "Permitted Loan Purpose / End-use", :bre, :all},
  {"Business Profile & Verification", "Business Vintage", :bre, :all},
  {"Business Profile & Verification", "Business Stability at Current Premises", :bre, :all},
  {"Business Profile & Verification", "Premises Ownership and Residence Stability", :bre, :all},
  {"Business Profile & Verification", "CPV, FI and Visit Report Completion", :ore, :all},
  {"Business Profile & Verification", "Business and Neighbourhood Reference Checks", :ore, :all},
  {"Business Profile & Verification", "Sister-Concern Document Completeness", :ore, :all},
  {"Credit Bureau", "Required Bureau Report Coverage", :ore, :all},
  {"Credit Bureau", "Consumer Bureau Score", :bre, :all},
  {"Credit Bureau", "Commercial CMR", :bre, :all},
  {"Credit Bureau", "Bureau DPD and Current Overdue", :bre, :all},
  {"Credit Bureau", "Recent Unsecured Enquiry Velocity", :bre, :all},
  {"Credit Bureau", "Repayment Track Record", :bre, :all},
  {"Credit Bureau", "DST NTC and No-live-loan Ticket Caps", :bre, :all},
  {"Banking & Financials", "Bank Statement Coverage", :ore, :all},
  {"Banking & Financials", "Eligible Accounts for Banking Assessment", :bre, :all},
  {"Banking & Financials", "BKP Bank Account Vintage and Credit Activity", :bre, ["BKP"]},
  {"Banking & Financials", "Adjusted ABB Calculation", :bre, :all},
  {"Banking & Financials", "Banking Turnover / Churn and Trend", :bre, :all},
  {"Banking & Financials", "Bank Cheque / ECS Return Conduct", :bre, :all},
  {"Banking & Financials", "DST Live Private Funding Cap", :bre, :all},
  {"Income and Eligibility", "Income and Assessment Document Completeness", :ore, :all},
  {"Income and Eligibility", "ITR Filing-Date Gap", :bre, :all},
  {"Income and Eligibility", "Minimum Turnover / Gross-Receipt Floor", :bre, :all},
  {"Income and Eligibility", "Turnover and Gross-Receipt Trend", :bre, :all},
  {"Income and Eligibility", "Other-Income Cap and Rental-Income Validation", :bre, :all},
  {"Income and Eligibility", "Obligations Included and Excluded from Eligibility", :bre, :all},
  {"Income and Eligibility", "Industry Margin Override Approval", :bre, :all},
  {"Income and Eligibility", "GTP Assessed Income", :bre, ["GTP"]},
  {"Income and Eligibility", "BKP Programme Preconditions", :bre, ["BKP"]},
  {"Income and Eligibility", "GRP-SEP Eligibility and Assessed Income", :bre, ["GRP-SEP"]},
  {"Income and Eligibility", "GST Programme Eligibility and Assessed Income", :bre, ["GST"]},
  {"Income and Eligibility", "Core ITR Programme - Profitability and Revenue Growth", :bre, ["ITR"]},
  {"Income and Eligibility", "Core ITR Programme - DSCR", :bre, ["ITR"]},
  {"Income and Eligibility", "Core ITR Programme - TOL/TNW", :bre, ["ITR"]},
  {"Income and Eligibility", "FOIR Ceiling", :bre, ["GTP", "GST", "GRP-SEP", "BKP"]},
  {"Income and Eligibility", "ABB-to-EMI Ratio", :bre, ["GTP", "GRP-SEP", "BKP"]},
  {"Loan Structure", "Final Sanctioned Amount within Schedule and Assessment-Programme Band", :bre, :all},
  {"Loan Structure", "Top-up / Balance Transfer Eligibility", :bre, :all},
  {"Loan Structure", "Core Aggregate Group and Top-up Exposure", :bre, :all},
  {"Loan Structure", "Sanctioned Amount versus Computed Eligibility", :bre, :all},
  {"Loan Structure", "Final Tenure", :bre, :all},
  {"Loan Structure", "Rate of Interest", :bre, :all},
  {"Pre-disbursement Conditions", "Loan Credit Shield Choice and Insurance Readiness", :ore, :all},
  {"Pre-disbursement Conditions", "Sanction Acceptance, Loan Agreement and Authority Documents", :ore, :all},
  {"Pre-disbursement Conditions", "NACH / e-NACH / ACH Mandate", :ore, :all},
  {"Pre-disbursement Conditions", "Security Cheques / PDCs", :ore, :all},
  {"Pre-disbursement Conditions", "Disbursement Checklist and Memo Completion", :ore, :all}
]

# Workbook rows marked N/A on a tab are filtered out entirely.
prod_workbook_na = %{
  "2L-100L" => MapSet.new(["DST Female Member Requirement", "DST NTC and No-live-loan Ticket Caps"]),
  "DST" => MapSet.new(["Sister-Concern Document Completeness", "Core Aggregate Group and Top-up Exposure", "Core ITR Programme - Profitability and Revenue Growth", "Core ITR Programme - DSCR", "Core ITR Programme - TOL/TNW", "GRP-SEP Eligibility and Assessed Income", "GST Programme Eligibility and Assessed Income"]),
  "Kerala" => MapSet.new(["DST Female Member Requirement", "DST NTC and No-live-loan Ticket Caps", "Sister-Concern Document Completeness", "Core Aggregate Group and Top-up Exposure", "Core ITR Programme - Profitability and Revenue Growth", "Core ITR Programme - DSCR", "Core ITR Programme - TOL/TNW"])
}

# =============================================================================
# EVALUATOR — one clause per workbook row; leading comment lists its Field IDs
# =============================================================================
prod_eval = fn {section_name, name, rule_type, scope} ->
  section_key = Map.fetch!(prod_section_key, section_name)
  ref = prod_policy
  workbook_na? = MapSet.member?(Map.fetch!(prod_workbook_na, prod_ruleset), name)
  grp_sep_row? = name == "GRP-SEP Eligibility and Assessed Income"
  out_of_scope? = is_list(scope) and (not prod_program_known? or prod_program not in scope)

  cond do
    # Disposition: GRP-SEP is N/A for Company and for Partnership in Phase 1 —
    # these are the ONLY forced N/A rows in the rendered output.
    grp_sep_row? and prod_const_kind in [:pf, :company] ->
      reason = if prod_const_kind == :company, do: "N/A for the Company constitution.", else: "N/A for Partnership in Phase 1."
      prod_na.(section_key, name, reason, ref)

    workbook_na? or out_of_scope? ->
      nil

    true ->
      case name do
        # G-03: routing (band, FOIR cap, ABB/EMI multiple, CIBIL floor, turnover
        # floor, doc charge) is keyed entirely off Sourcing Channel. route/3
        # silently falls through to "2L-100L" when the channel is blank, so a
        # missing value must be caught here, explicitly and first, rather than
        # let every downstream rule render against an assumed Retail ruleset.
        # Field IDs: application.udfd["Sourcing Channel"]
        "Sourcing Channel Captured" ->
          cond do
            is_nil(prod_channel) or prod_channel == "" ->
              prod_fail.(section_key, name, "Sourcing Channel not captured", "Sourcing Channel is mandatory before eligibility can be evaluated - every band, FOIR cap, ABB/EMI multiple, CIBIL floor, turnover floor and documentation charge depends on it. No default channel may be assumed.", ref)

            true ->
              prod_pass.(section_key, name, "Sourcing Channel: #{prod_channel}", ref)
          end

        # Field IDs: application.udfd["Constitution"]
        "Eligible Business Constitution" ->
          allowed =
            case prod_ruleset do
              "DST" -> ["Proprietorship", "Partnerships", "Self Employed professional"]
              _ -> ["Proprietorship", "Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies", "Self Employed professional"]
            end

          cond do
            not prod_present.(prod_constitution) -> prod_gap.(section_key, name, "loan_requirement.udfd[\"Constitution\"] (synced to application.udfd)", "S1", ref)
            prod_constitution in allowed -> prod_pass.(section_key, name, prod_constitution, ref)
            true -> prod_fail.(section_key, name, prod_constitution, "Constitution is not permitted on the #{prod_ruleset} schedule.", ref)
          end

        # Field IDs: borrowers.applicant_type, borrowers.relationship_with_applicant
        "Mandatory Borrower, Co-borrower and Guarantor Structure" ->
          roles = Enum.map(prod_borrowers, fn b -> to_string(get2.(b, :applicant_type, "applicant_type") || "") end)
          primary? = Enum.any?(roles, fn role -> role in ["Self", "Applicant"] end)
          support? = Enum.any?(roles, fn role -> role in ["Co-Applicant", "Guarantor"] end)

          cond do
            prod_borrowers == [] -> prod_hold.(section_key, name, "borrowers.applicant_type + relationship_with_applicant", "S2", ref)
            Enum.all?(roles, fn role -> role == "" end) -> prod_hold.(section_key, name, "borrowers.applicant_type on every party row", "S2", ref)
            primary? and support? -> prod_pass.(section_key, name, "Roles: #{Enum.join(roles, ", ")}", ref)
            primary? -> prod_fail.(section_key, name, "Roles: #{Enum.join(roles, ", ")}", "A co-applicant or guarantor is mandatory alongside the income holder.", ref)
            true -> prod_fail.(section_key, name, "Roles: #{Enum.join(roles, ", ")}", "No Self/Applicant income holder is present on the proposal.", ref)
          end

        # Field IDs: borrowers.dob, borrowers.applicant_type,
        #            loan_requirement.applied_loan_tenure
        "Applicant and Co-applicant Age" ->
          {entry_min, exit_max} = prod_rs.entry_age
          {co_min, co_max} = prod_rs.coapp_age

          assessed =
            Enum.map(prod_borrowers, fn b ->
              role = to_string(get2.(b, :applicant_type, "applicant_type") || "")
              dob = get2.(b, :dob, "dob")
              entry = prod_formulas.age_years.(dob, prod_today)
              maturity = prod_formulas.age_at_maturity.(dob, prod_today, prod_tenure)
              income_holder? = role in ["Self", "Applicant"]
              {role, entry, maturity, income_holder?}
            end)

          measurable = Enum.filter(assessed, fn {_r, entry, maturity, _h} -> is_number(entry) and is_number(maturity) end)

          entry_breach = Enum.find(measurable, fn {_r, entry, _m, holder?} -> holder? and entry < entry_min end)
          exit_breach = Enum.find(measurable, fn {_r, _e, maturity, holder?} -> if holder?, do: maturity > exit_max, else: maturity > co_max end)
          minor = Enum.find(measurable, fn {_r, entry, _m, holder?} -> not holder? and entry < co_min end)
          detail = measurable |> Enum.map(fn {role, entry, maturity, _h} -> "#{role} #{fmt.(entry)}y → #{fmt.(maturity)}y at maturity" end) |> Enum.join("; ")

          cond do
            measurable == [] -> prod_gap.(section_key, name, "borrowers.dob (with applicant_type) and loan_requirement.applied_loan_tenure", "S2", ref)
            minor -> prod_fail.(section_key, name, detail, "A co-applicant/guarantor is below the #{fmt.(co_min)}-year entry age.", ref)
            entry_breach -> prod_dev.(section_key, name, detail, "2a", "Income-holder entry age is below #{fmt.(entry_min)} years", ref)
            exit_breach -> prod_dev.(section_key, name, detail, "2c", "Age at maturity exceeds the policy exit age (#{fmt.(exit_max)}y holder / #{fmt.(co_max)}y co-applicant)", ref)
            true -> prod_pass.(section_key, name, detail, ref)
          end

        # Field IDs: loan_requirement.udfd["Catchment Distance (km)"]
        "Catchment / Geographic Radius" ->
          cond do
            is_nil(prod_catchment) -> prod_hold.(section_key, name, "Catchment Distance (km)", "S2", ref)
            prod_catchment <= prod_catchment_limit -> prod_pass.(section_key, name, "#{fmt.(prod_catchment)} km (limit #{fmt.(prod_catchment_limit)} km)", ref)
            true -> prod_fail.(section_key, name, "#{fmt.(prod_catchment)} km (limit #{fmt.(prod_catchment_limit)} km)", "Catchment exceeds the permitted limit.", ref)
          end

        # Field IDs: *_business_info.udfd["Negative-List Activity*"]
        "Negative, Non-eligible and High-risk Profile Screening" ->
          high_risk = ["Rubber (Kerala)", "FMCG Trading", "Garments (Tirupur)"]

          cond do
            not prod_present.(prod_activity) -> prod_gap.(section_key, name, "*_business_info.udfd[\"Negative-List Activity*\"]", "S2", ref)
            prod_activity == "None" -> prod_pass.(section_key, name, "None", ref)
            prod_activity in high_risk -> prod_dev.(section_key, name, to_string(prod_activity), "21", "Activity is on the high-risk list", ref)
            true -> prod_dev.(section_key, name, to_string(prod_activity), "20", "Activity is on the negative list", ref)
          end

        # Field IDs: borrowers.gender, borrowers.applicant_type,
        #            borrowers.relationship_with_applicant
        "DST Female Member Requirement" ->
          female_coapplicants =
            Enum.filter(prod_borrowers, fn b ->
              gender = to_string(get2.(b, :gender, "gender") || "") |> String.trim() |> String.downcase()
              role = to_string(get2.(b, :applicant_type, "applicant_type") || "") |> String.trim() |> String.downcase()
              relationship = to_string(get2.(b, :relationship_with_applicant, "relationship_with_applicant") || "") |> String.trim() |> String.downcase()
              gender == "female" and role == "co-applicant" and relationship in ["spouse", "mother", "sister", "daughter"]
            end)

          female_parties =
            Enum.filter(prod_borrowers, fn b ->
              to_string(get2.(b, :gender, "gender") || "") |> String.trim() |> String.downcase() == "female"
            end)

          cond do
            prod_borrowers == [] -> prod_gap.(section_key, name, "borrowers.gender + applicant_type + relationship_with_applicant", "S2", ref)
            female_coapplicants != [] ->
              relationships = Enum.map(female_coapplicants, fn b -> to_string(get2.(b, :relationship_with_applicant, "relationship_with_applicant")) end)
              prod_pass.(section_key, name, "Eligible female co-applicant relationship: #{Enum.join(relationships, ", ")}", ref)
            female_parties == [] -> prod_fail.(section_key, name, "No female party on the proposal", "A female immediate-family co-applicant is mandatory for DST proprietorship / SEP cases.", ref)
            true -> prod_fail.(section_key, name, "Female party does not meet the co-applicant / immediate-family requirement", "Only a female spouse, mother, sister or daughter captured as Co-Applicant qualifies; guarantors and fathers do not qualify.", ref)
          end

        # Field IDs: *_kyc_info.document_type / document_uid / valid_till
        "Formal Business Registration" ->
          valid = Enum.filter(prod_registration_rows, prod_kyc_valid?)

          cond do
            prod_registration_rows == [] -> prod_hold.(section_key, name, "*_kyc_info registration document (Udyam / GST / Shop & Establishment / deed)", "S2", ref)
            valid == [] -> prod_hold.(section_key, name, "*_kyc_info.document_uid and valid_till on the registration document", "S2", ref)
            true -> prod_pass.(section_key, name, "#{length(valid)} valid registration document(s): #{valid |> Enum.map(fn r -> to_string(get2.(r, :document_type, "document_type")) end) |> Enum.join(", ")}", ref)
          end

        # Field IDs: *_kyc_info.document_type / verification_status
        # Pass only when both PAN and Aadhaar rows exist with Verification Status = Yes.
        "KYC, OVD and PAN-Aadhaar Completion" ->
          pan_yes? = Enum.any?(prod_pan_rows, prod_kyc_verified_yes?)
          aadhaar_yes? = Enum.any?(prod_aadhaar_rows, prod_kyc_verified_yes?)

          missing =
            []
            |> then(fn acc -> if pan_yes?, do: acc, else: ["PAN and Verification Status" | acc] end)
            |> then(fn acc -> if aadhaar_yes?, do: acc, else: ["Aadhaar and Verification Status" | acc] end)
            |> Enum.reverse()

          cond do
            missing == [] ->
              prod_pass.(section_key, name, "PAN and Aadhaar verified (Yes)", ref)

            true ->
              prod_incomplete_row.(
                section_key,
                name,
                "Incomplete",
                "Add #{Enum.join(missing, " and ")} in S2.",
                nil,
                ref
              )
          end

        # Field IDs: *_kyc_info.document_type / document_uid (constitution and
        #            address document pack)
        "Constitution, Signature and Address Document Pack" ->
          constitution_ok? = prod_const_kind == :sp or Enum.any?(prod_constitution_doc_rows, prod_kyc_valid?)
          address_ok? = Enum.any?(prod_address_doc_rows, prod_kyc_valid?)

          cond do
            not constitution_ok? -> prod_hold.(section_key, name, "*_kyc_info constitution document (deed / incorporation / MOA-AOA)", "S2", ref)
            not address_ok? -> prod_hold.(section_key, name, "*_kyc_info address document with document_uid", "S2", ref)
            true -> prod_pass.(section_key, name, "Constitution and address documents on file", ref)
          end

        # Field IDs: *_business_info.udfd["Industry Classification"]
        "Eligible Customer Segment" ->
          permitted = ["manufact", "trad", "servic", "retail", "whole"]
          label = String.downcase(to_string(prod_industry || ""))

          cond do
            not prod_present.(prod_industry) -> prod_gap.(section_key, name, "*_business_info.udfd[\"Industry Classification\"]", "S2", ref)
            Enum.any?(permitted, fn word -> String.contains?(label, word) end) -> prod_pass.(section_key, name, to_string(prod_industry), ref)
            true -> prod_fail.(section_key, name, to_string(prod_industry), "Industry is outside the permitted manufacturing / trading / services / retail segments.", ref)
          end

        # Field IDs: loan_requirement.end_use
        "Permitted Loan Purpose / End-use" ->
          business_use = [
            "Working Capital",
            "Machinery Purchase",
            "Capex",
            "Business Expansion",
            "Inventory/Stock",
            "Other Revenue Generation",
            "Construction of Commercial Property",
            "Renovation / Extension of Commercial Property",
            "Other Revenue Generation Activities",
            "Agri / Allied Agri Inputs",
            "Cattle Purchase"
          ]

          cond do
            not prod_present.(prod_end_use) -> prod_gap.(section_key, name, "loan_requirement.end_use", "S2", ref)
            prod_end_use in business_use -> prod_pass.(section_key, name, to_string(prod_end_use), ref)
            true -> prod_fail.(section_key, name, to_string(prod_end_use), "End-use is not a permitted business purpose for an unsecured business loan.", ref)
          end

        # Field IDs: *_business_info.years_in_business,
        #            loan_requirement.applied_loan_amount
        "Business Vintage" ->
          threshold = if prod_large_ticket?, do: prod_rs.vintage_large, else: prod_rs.vintage_small
          key = if prod_large_ticket?, do: "4", else: "3"

          cond do
            is_nil(prod_vintage) -> prod_gap.(section_key, name, "*_business_info.years_in_business", "S2", ref)
            prod_vintage >= threshold -> prod_pass.(section_key, name, "#{fmt.(prod_vintage)} years (minimum #{fmt.(threshold)})", ref)
            true -> prod_dev.(section_key, name, "#{fmt.(prod_vintage)} years (minimum #{fmt.(threshold)})", key, "Business vintage is #{fmt.(threshold - prod_vintage)} years short", ref)
          end

        # Field IDs: *_verification_details.verified_vintage
        "Business Stability at Current Premises" ->
          threshold = if prod_large_ticket?, do: prod_rs.stability_large, else: prod_rs.stability_small
          key = if prod_large_ticket?, do: "6", else: "5"

          cond do
            is_nil(prod_stability) -> prod_gap.(section_key, name, "*_verification_details.verified_vintage", "S3", ref)
            prod_stability >= threshold -> prod_pass.(section_key, name, "#{fmt.(prod_stability)} years (minimum #{fmt.(threshold)})", ref)
            true -> prod_dev.(section_key, name, "#{fmt.(prod_stability)} years (minimum #{fmt.(threshold)})", key, "Premises stability is #{fmt.(threshold - prod_stability)} years short", ref)
          end

# Field IDs: *_business_info.office_type,
        #            party Family Info accomodation_type (Owned/Rented/Leased/Shared),
        #            optional PD-only loan_requirement.udfd["Residence Ownership Type"]
        "Premises Ownership and Residence Stability" ->
          business_owned? = prod_business_owned?.(prod_office_type)
          residence_owned? = prod_residence_owned?.(prod_residence_type)
          office_missing? = not prod_present.(prod_office_type)
          residence_missing? = not prod_present.(prod_residence_type)

          cond do
            office_missing? and residence_missing? ->
              prod_incomplete_row.(
                section_key,
                name,
                "Action required: Business → Business Info → Office Type, and Party → Applicant → Family Info → Accommodation Type/Residence Ownership (Own / Rented / Leased). No BRE action is required for the other Family Info fields.",
                nil,
                :business,
                ref
              )

            office_missing? ->
              prod_incomplete_row.(
                section_key,
                name,
                "Action required: Business → Business Info → Office Type (Own / Rented / Leased). Residence Accommodation Type is already #{prod_residence_type}; no other Family Info input is required for this rule.",
                nil,
                :business,
                ref
              )

            residence_missing? ->
              prod_incomplete_row.(
                section_key,
                name,
                "Action required: Party → Applicant → Family Info → Accommodation Type/Residence Ownership (Own / Rented / Leased). Business Office Type is already #{prod_office_type}; no other Family Info input is required for this rule.",
                nil,
                :applicants,
                ref
              )

            business_owned? or residence_owned? ->
              prod_pass.(
                section_key,
                name,
                "Pass: Business Office Type = #{prod_office_type}; Residence Accommodation Type = #{prod_residence_type}. No further Family Info action is required for this rule.",
                ref
              )

            true ->
              prod_dev.(
                section_key,
                name,
                "Business #{prod_office_type}; residence #{prod_residence_type}",
                "8",
                "Both business premises and residence are rented",
                ref
              )
          end

        # Field IDs: *_verification_details.type_of_verification /
        #            place_of_verification / verification_status
        "CPV, FI and Visit Report Completion" ->
          residence? = Enum.any?(prod_cpv_places, fn place -> place in ["Residence", "PermanentAddress"] end)
          office? = Enum.any?(prod_cpv_places, fn place -> place in ["Office", "Factory", "RentalPremises"] end)

          cond do
            prod_cpv_rows == [] -> prod_hold.(section_key, name, "*_verification_details CPV/FI rows", "S3", ref)
            not (residence? and office?) -> prod_hold.(section_key, name, "*_verification_details.place_of_verification for both residence and business", "S3", ref)
            prod_verification_adverse?.(prod_cpv_rows) -> prod_dev.(section_key, name, "Adverse CPV/FI outcome recorded", "16", "CPV/FI is negative or referred", ref)
            prod_verification_positive?.(prod_cpv_rows) -> prod_pass.(section_key, name, "#{length(prod_cpv_rows)} positive CPV/FI report(s) covering residence and business", ref)
            true -> prod_hold.(section_key, name, "*_verification_details.verification_status", "S3", ref)
          end

        # Field IDs: *_verification_details.type_of_verification /
        #            verification_status (Reference / Telephonic verification)
        "Business and Neighbourhood Reference Checks" ->
          cond do
            prod_reference_rows == [] -> prod_hold.(section_key, name, "*_verification_details reference/telephonic verification rows", "S3", ref)
            prod_verification_adverse?.(prod_reference_rows) -> prod_dev.(section_key, name, "Adverse reference feedback recorded", "16", "Reference verification is negative or referred", ref)
            prod_verification_positive?.(prod_reference_rows) -> prod_pass.(section_key, name, "#{length(prod_reference_rows)} positive reference check(s)", ref)
            true -> prod_hold.(section_key, name, "*_verification_details.verification_status on reference rows", "S3", ref)
          end

        # Field IDs: none captured — no restricted-entity / dedupe result field
        #            exists in UBL_udc or master_schema.
        "Restricted-Entity and Dedupe Screening" ->
          prod_incomplete_row.(
            section_key,
            name,
            "record restricted-entity / dedupe screening result",
            nil,
            :credit,
            ref
          )

        # Field IDs: *_business_info.udfd["sister_concerns"] /
        #            Declare Sister Concern / SC* capture slices
        "Sister-Concern Document Completeness" ->
          cond do
            prod_sister_concerns_active == [] ->
              prod_pass.(section_key, name, "No sister concern declared (elective)", ref)

            length(prod_sister_concerns_complete) == length(prod_sister_concerns_active) ->
              prod_pass.(
                section_key,
                name,
                "#{length(prod_sister_concerns_complete)} complete sister concern(s); uplift #{prod_inr.(prod_sc_monthly_income)}/m; FOIR obligations #{prod_inr.(prod_sc_obligations)}/m",
                ref
              )

            true ->
              incomplete = length(prod_sister_concerns_active) - length(prod_sister_concerns_complete)

              prod_incomplete_row.(
                section_key,
                name,
                "complete sister-concern Business Proof, Banking (1y) and ITR (1y) (#{incomplete} remaining)",
                nil,
                :business,
                ref
              )
          end

        # Field IDs: borrowers.credit_info, *_credit_info
        "Required Bureau Report Coverage" ->
          cond do
            prod_consumer_credit == [] -> prod_hold.(section_key, name, "borrowers.credit_info consumer bureau report", "S3", ref)
            prod_commercial_credit == [] -> prod_hold.(section_key, name, "*_credit_info commercial bureau report", "S3", ref)
            true -> prod_pass.(section_key, name, "#{length(prod_consumer_credit)} consumer and #{length(prod_commercial_credit)} commercial report(s)", ref)
          end

        # Field IDs: borrowers.credit_info.credit_score
        # BKP may carry a separate CIBIL floor where the policy defines one;
        # Kerala's revised policy uses the same 650 floor for every programme.
        "Consumer Bureau Score" ->
          cibil_floor = if prod_program == "BKP", do: prod_rs.cibil_bkp, else: prod_rs.cibil

          cond do
            is_nil(prod_cibil) -> prod_gap.(section_key, name, "borrowers.credit_info.credit_score", "S3", ref)
            prod_cibil in [-1.0, 0.0] -> prod_pass.(section_key, name, "New to credit (bureau score #{round(prod_cibil)})", ref)
            prod_cibil >= cibil_floor -> prod_pass.(section_key, name, "CIBIL #{round(prod_cibil)} (floor #{round(cibil_floor)})", ref)
            true -> prod_dev.(section_key, name, "CIBIL #{round(prod_cibil)} (floor #{round(cibil_floor)})", "17a", "Consumer bureau score is #{round(cibil_floor - prod_cibil)} points below the floor", ref)
          end

        # Field IDs: *_credit_info.udfd["CMR Rank (1-10)"]
        "Commercial CMR" ->
          note = if prod_ruleset == "Kerala", do: " (Kerala policy maximum: 6)", else: ""

          cond do
            is_nil(prod_cmr) -> prod_gap.(section_key, name, "*_credit_info.udfd[\"CMR Rank (1-10)\"]#{note}", "S3", ref)
            prod_cmr <= prod_rs.cmr -> prod_pass.(section_key, name, "CMR #{round(prod_cmr)} (maximum #{round(prod_rs.cmr)})#{note}", ref)
            true -> prod_dev.(section_key, name, "CMR #{round(prod_cmr)} (maximum #{round(prod_rs.cmr)})#{note}", "17c", "Commercial CMR is worse than #{round(prod_rs.cmr)}", ref)
          end

        # Field IDs: borrowers.credit_info.existing_loans.dpd_over_30_in_12m
        "Bureau DPD and Current Overdue" ->
          cond do
            prod_ruleset == "Kerala" and not prod_kerala_dpd_complete? ->
              prod_gap.(section_key, name, "*_credit_info.udfd[\"DPD Days in Last 12M\"] for every bureau subject", "S3", ref)

            prod_ruleset == "Kerala" and prod_kerala_dpd_breaches == [] ->
              prod_pass.(section_key, name, "No DPD reported in the last 12 months for any bureau subject", ref)

            prod_ruleset == "Kerala" and prod_kerala_dpd_relaxed? ->
              prod_pass.(section_key, name, "DPD exception recorded as cleared/closed with bank NOC and MD approval for every affected bureau subject", ref)

            prod_ruleset == "Kerala" ->
              prod_fail.(section_key, name, "DPD reported in the last 12 months", "Kerala permits a DPD relaxation only when every affected bureau subject is cleared/closed, has a bank NOC, and is approved by MD.", ref)

            prod_consumer_loans == [] -> prod_pass.(section_key, name, "No bureau trade lines to assess", ref)
            is_nil(prod_consumer_dpd) -> prod_gap.(section_key, name, "borrowers.credit_info.existing_loans.dpd_over_30_in_12m", "S3", ref)
            prod_consumer_dpd <= 0 -> prod_pass.(section_key, name, "No 30+ DPD in the last 12 months", ref)
            true -> prod_dev.(section_key, name, "Peak #{fmt.(prod_consumer_dpd)} days past due", "17e", "30+ DPD reported in the last 12 months", ref)
          end

        # Field IDs: borrowers.credit_info.number_of_enquiries
        # G-25: DST's own rule shape is business/personal-loan-typed over a
        # 2-month window, not the single 3-month count the Main/Kerala rule
        # uses - evaluate DST against its own fields instead of forcing it
        # through a rule shape that can't represent its policy.
        "Recent Unsecured Enquiry Velocity" ->
          cond do
            prod_ruleset == "DST" ->
              cond do
                is_nil(prod_business_enquiries_2m) or is_nil(prod_personal_enquiries_2m) ->
                  prod_gap.(section_key, name, "credit_info.udfd[\"Business Loan Enquiries (2M)\"] and [\"Personal Loan Enquiries (2M)\"]", "S3", ref)

                prod_business_enquiries_2m <= 5 and prod_personal_enquiries_2m <= 3 ->
                  prod_pass.(section_key, name, "#{round(prod_business_enquiries_2m)} business / #{round(prod_personal_enquiries_2m)} personal enquiries in 2M (maximum 5 / 3)", ref)

                true ->
                  prod_dev.(section_key, name, "#{round(prod_business_enquiries_2m)} business / #{round(prod_personal_enquiries_2m)} personal enquiries in 2M", "17g", "DST enquiry velocity exceeds 5 business or 3 personal-loan enquiries in 2 months", ref)
              end

            is_nil(prod_enquiries) -> prod_gap.(section_key, name, "borrowers.credit_info.number_of_enquiries", "S3", ref)
            prod_enquiries <= prod_rs.enquiries -> prod_pass.(section_key, name, "#{round(prod_enquiries)} enquiries / #{prod_rs.enquiry_window} (maximum #{round(prod_rs.enquiries)})", ref)
            true -> prod_dev.(section_key, name, "#{round(prod_enquiries)} enquiries / #{prod_rs.enquiry_window} (maximum #{round(prod_rs.enquiries)})", "17g", "Enquiry velocity exceeds #{round(prod_rs.enquiries)} in #{prod_rs.enquiry_window}", ref)
          end

        # Field IDs: *_banking_analysis_breakdown_hygiene_check.no_of_emi_bounces,
        #            *_hygiene_check(s).no_of_emi_bounces
        "Repayment Track Record" ->
          cond do
            prod_ruleset == "Kerala" and is_nil(prod_emi_bounces_6m) ->
              prod_gap.(section_key, name, "six complete monthly *_banking_analysis_breakdown_hygiene_check.no_of_emi_bounces rows", "S3", ref)

            prod_ruleset == "Kerala" and is_nil(prod_emi_bounces_3m) ->
              prod_gap.(section_key, name, "three complete latest monthly *_banking_analysis_breakdown_hygiene_check.no_of_emi_bounces rows", "S3", ref)

            prod_ruleset == "Kerala" and prod_emi_bounces_6m <= 1 and prod_emi_bounces_3m == 0 ->
              prod_pass.(section_key, name, "#{round(prod_emi_bounces_6m)} EMI bounce(s) in the last 6M and none in the latest 3M", ref)

            prod_ruleset == "Kerala" ->
              prod_fail.(section_key, name, "#{round(prod_emi_bounces_6m)} EMI bounce(s) in the last 6M; #{round(prod_emi_bounces_3m)} in the latest 3M", "Kerala permits at most one EMI bounce in six months and none in the latest three months.", ref)

            is_nil(prod_emi_bounces) -> prod_gap.(section_key, name, "*_hygiene_check(s).no_of_emi_bounces", "S3", ref)
            prod_emi_bounces <= prod_rs.emi_bounce_cap -> prod_pass.(section_key, name, "#{round(prod_emi_bounces)} EMI bounce(s) (maximum #{round(prod_rs.emi_bounce_cap)})", ref)
            true -> prod_dev.(section_key, name, "#{round(prod_emi_bounces)} EMI bounce(s) (maximum #{round(prod_rs.emi_bounce_cap)})", "17h", "EMI bounces exceed the repayment-track threshold", ref)
          end

        # Field IDs: borrowers.credit_info.existing_loans.loan_status,
        #            loan_requirement.applied_loan_amount / applied_loan_tenure
        "DST NTC and No-live-loan Ticket Caps" ->
          live_consumer = Enum.filter(prod_consumer_loans, fn loan -> prod_live.(get2.(loan, :loan_status, "loan_status")) end)

          cond do
            prod_consumer_loans == [] and prod_app_amount > 200_000 ->
              prod_fail.(section_key, name, "New to credit; #{prod_inr.(prod_app_amount)} requested", "A new-to-credit DST case is capped at ₹2,00,000.", ref)

            prod_consumer_loans == [] and is_number(prod_tenure) and prod_tenure > 12 ->
              prod_fail.(section_key, name, "New to credit; #{round(prod_tenure)} months", "A new-to-credit DST case is capped at 12 months.", ref)

            prod_consumer_loans == [] ->
              prod_pass.(section_key, name, "New to credit; #{prod_inr.(prod_app_amount)} within the ₹2,00,000 cap", ref)

            live_consumer == [] and prod_app_amount > 500_000 ->
              prod_fail.(section_key, name, "No live loans; #{prod_inr.(prod_app_amount)} requested", "A DST case with closed-only history is capped at ₹5,00,000.", ref)

            true ->
              prod_pass.(section_key, name, "#{length(live_consumer)} live / #{length(prod_consumer_loans)} total bureau trade line(s)", ref)
          end

        # Field IDs: *_banking_analysis_breakdowns.statement_from / statement_to
        "Bank Statement Coverage" ->
          months = length(prod_bd_sorted) * 1.0

          cond do
            prod_bd_sorted == [] -> prod_hold.(section_key, name, "*_banking_analysis_breakdowns monthly rows", "S3", ref)
            months < prod_rs.statement_months -> prod_hold.(section_key, name, "#{round(prod_rs.statement_months - months)} more monthly breakdown row(s) (#{round(months)} of #{round(prod_rs.statement_months)} captured)", "S3", ref)
            true -> prod_pass.(section_key, name, "#{round(months)} monthly statement row(s) (minimum #{round(prod_rs.statement_months)})", ref)
          end

        # Field IDs: *_bank_accounts.account_type
        "Eligible Accounts for Banking Assessment" ->
          allowed =
            if prod_ruleset == "DST",
              do: ["SavingsAccount", "CurrentAccount", "OverdraftAccount", "CashCreditAccount"],
              else: ["CurrentAccount", "OverdraftAccount", "CashCreditAccount", "SavingsAccount"]
          eligible = Enum.filter(prod_account_types, fn type -> type in allowed end)
          kerala_bkp_savings_exception? = prod_constitution in ["Proprietorship", "Self Employed professional", "One person companies"]
          kerala_bkp_current_account? = Enum.any?(prod_account_types, &(&1 == "CurrentAccount"))

          cond do
            prod_accounts == [] -> prod_gap.(section_key, name, "*_bank_accounts.account_type", "S3", ref)
            prod_ruleset == "Kerala" and prod_program == "BKP" and not kerala_bkp_savings_exception? and not kerala_bkp_current_account? ->
              prod_fail.(section_key, name, Enum.join(prod_account_types, ", "), "Kerala BKP requires a current account unless the borrower is a proprietorship, self-employed professional, or one-person company.", ref)
            eligible == [] -> prod_fail.(section_key, name, Enum.join(prod_account_types, ", "), "No account of an eligible type (#{Enum.join(allowed, " / ")}) is captured for banking assessment.", ref)
            true -> prod_pass.(section_key, name, "Bank Account record validated: #{length(eligible)} eligible account(s) (#{Enum.join(eligible, ", ")}). Monthly Banking Analysis rows are not required for this account-type check.", ref)
          end

        # Field IDs: *_bank_accounts.account_age,
        #            *_banking_analysis_breakdown_credit.no_of_credit_transactions
        "BKP Bank Account Vintage and Credit Activity" ->
          credits_year = prod_sum.(prod_bd_credit_txns)
          credits_6m = prod_sum.(prod_bd_credit_txns |> Enum.take(6))
          credits_q = prod_sum.(prod_bd_credit_txns |> Enum.take(3))
          activity_ok? = credits_q >= 5 and credits_6m >= 8 and credits_year >= 15

          cond do
            is_nil(prod_bkp_vintage) -> prod_gap.(section_key, name, "*_bank_accounts.account_age", "S3", ref)
            not Enum.any?(prod_bd_credit_txns, &is_number/1) ->
              prod_incomplete_row.(section_key, name, "Bank Account record validated: #{round(prod_bkp_vintage)} months vintage. Add monthly credit-transaction rows to complete the BKP activity test.", "*_banking_analysis_breakdown_credit.no_of_credit_transactions", :credit, ref)
            prod_bkp_vintage < prod_rs.bkp_vintage -> prod_fail.(section_key, name, "#{round(prod_bkp_vintage)} months vintage", "BKP requires at least #{round(prod_rs.bkp_vintage)} months of account vintage.", ref)
            not activity_ok? -> prod_fail.(section_key, name, "#{round(credits_q)} credits/quarter, #{round(credits_6m)}/6M, #{round(credits_year)}/12M", "BKP credit activity must be at least 5 per quarter, 8 per half-year and 15 per year.", ref)
            true -> prod_pass.(section_key, name, "#{round(prod_bkp_vintage)} months vintage; #{round(credits_q)} credits/quarter, #{round(credits_6m)}/6M, #{round(credits_year)}/12M", ref)
          end

        # Field IDs: *_banking_analysis_breakdowns.udfd["5th Balance" ... "30th Balance"],
        #            *_banking_analysis.average_bank_balance (verify-tagged fallback),
        #            existing_loans.months_to_maturity / monthly_obligations
        "Adjusted ABB Calculation" ->
          cond do
            is_nil(prod_adjusted_abb) ->
              prod_gap.(section_key, name, "day-wise bank balances", "S3", ref)

            prod_addback_status in [:unavailable, :partial] ->
              uncovered = length(prod_live_loans) - length(prod_addback_evidence)

              prod_incomplete_row.(
                section_key,
                name,
                "set Months to Maturity on #{uncovered} of #{length(prod_live_loans)} live loan(s) (current Adjusted ABB #{prod_inr.(prod_adjusted_abb)})",
                nil,
                :credit,
                ref
              )

            prod_abb_fallback? ->
              prod_pass.(section_key, name, "Adjusted ABB #{prod_inr.(prod_adjusted_abb)} from monthly average bank balance — verify day-wise balances", ref)

            true ->
              prod_pass.(section_key, name, "Adjusted ABB #{prod_inr.(prod_adjusted_abb)} over #{length(prod_month_abbs)} month(s), including eligible EMIs ending within 6 months", ref)
          end

        # Field IDs: *_banking_analysis_breakdown_credit.business_credits,
        #            audited *_profit_and_loss_account.total_revenue
        "Banking Turnover / Churn and Trend" ->
          churn = prod_formulas.churn_pct.(prod_annual_credits, prod_policy_turnover)

          cond do
            prod_ruleset == "DST" and is_nil(prod_dst_trend_increasing?) ->
              prod_gap.(section_key, name, "six monthly *_banking_analysis_breakdown_credit.business_credits rows for the latest-3M versus prior-3M trend (#{length(prod_bd_sorted)} row(s) captured)", "S3", ref)

            prod_ruleset == "DST" and prod_dst_trend_increasing? ->
              prod_pass.(section_key, name, "Latest 3M #{prod_inr.(prod_latest3_credits)} > prior 3M #{prod_inr.(prod_prior3_credits)}", ref)

            prod_ruleset == "DST" ->
              prod_dev.(section_key, name, "Latest 3M #{prod_inr.(prod_latest3_credits)} vs prior 3M #{prod_inr.(prod_prior3_credits)}", "11", "Banking credits dipped over the latest three months", ref)

            is_nil(prod_annual_credits) or is_nil(prod_policy_turnover) ->
              prod_gap.(section_key, name, "*_banking_analysis_breakdown_credit.business_credits and audited *_profit_and_loss_account.total_revenue", "S3/S4", ref)

            is_nil(churn) ->
              prod_gap.(section_key, name, "a non-zero policy turnover for the churn denominator", "S4", ref)

            churn >= prod_rs.churn_floor ->
              prod_pass.(section_key, name, "Churn #{prod_pct.(churn)} (floor #{round(prod_rs.churn_floor)}%)", ref)

            is_number(prod_latest3_credits) and is_number(prod_prior3_credits) and prod_latest3_credits < prod_prior3_credits ->
              prod_dev.(section_key, name, "Churn #{prod_pct.(churn)} with latest 3M #{prod_inr.(prod_latest3_credits)} below prior 3M #{prod_inr.(prod_prior3_credits)}", "11", "Banking turnover dipped over the latest three months and churn is below #{round(prod_rs.churn_floor)}%", ref)

            true ->
              prod_fail.(section_key, name, "Churn #{prod_pct.(churn)} (floor #{round(prod_rs.churn_floor)}%)", "Banking churn is below the #{round(prod_rs.churn_floor)}% floor without a turnover dip; matrix #11 covers a trend dip only, so a flat shortfall has no lever.", ref)
          end

        # Field IDs: *_banking_analysis_breakdown_hygiene_check.no_of_iw_cheque_returns /
        #            no_of_ow_cheque_returns,
        #            *_banking_analysis_breakdown_debit.no_of_debit_transactions
        "Bank Cheque / ECS Return Conduct" ->
          iw_pct = if is_number(prod_iw_total) and is_number(prod_debit_txns) and prod_debit_txns > 0, do: prod_iw_total / prod_debit_txns * 100.0, else: nil
          ow_pct = if is_number(prod_ow_total) and is_number(prod_debit_txns) and prod_debit_txns > 0, do: prod_ow_total / prod_debit_txns * 100.0, else: nil
          detail = "IW #{fmt.(prod_iw_total || 0)} in the last 6M (#{prod_pct.(iw_pct)}) / OW #{fmt.(prod_ow_total || 0)} in the last 6M (#{prod_pct.(ow_pct)})"

          cond do
            is_nil(prod_iw_total) or is_nil(prod_ow_total) ->
              prod_gap.(section_key, name, "*_banking_analysis_breakdown_hygiene_check inward and outward return counts", "S3", ref)

            prod_iw_total > prod_rs.iw_cnt or (is_number(iw_pct) and iw_pct > prod_rs.iw_pct) ->
              prod_dev.(section_key, name, detail, "13", "Inward cheque returns in the last 6 months exceed #{round(prod_rs.iw_cnt)} or #{round(prod_rs.iw_pct)}% of debit transactions", ref)

            prod_ow_total > prod_rs.ow_cnt or (is_number(ow_pct) and ow_pct > prod_rs.ow_pct) ->
              prod_dev.(section_key, name, detail, "14", "Outward cheque returns in the last 6 months exceed #{round(prod_rs.ow_cnt)} or #{round(prod_rs.ow_pct)}% of debit transactions", ref)

            prod_ruleset == "Kerala" and is_nil(prod_ecs_return_trend) ->
              prod_gap.(section_key, name, "*_banking_analysis.udfd[\"ECS Returns (Latest 3M)\"] and [\"ECS Returns (Prior 3M)\"]", "S3", ref)

            prod_ruleset == "Kerala" and prod_ecs_return_trend.latest > prod_ecs_return_trend.prior ->
              prod_fail.(section_key, name, "#{detail}; ECS latest 3M #{round(prod_ecs_return_trend.latest)} vs prior 3M #{round(prod_ecs_return_trend.prior)}", "Kerala requires ECS returns in the latest three months not to exceed the prior three months.", ref)

            is_number(prod_latest3_iw) and is_number(prod_prior3_iw) and prod_latest3_iw > prod_prior3_iw ->
              prod_dev.(section_key, name, "#{detail}; latest 3M #{round(prod_latest3_iw)} vs prior 3M #{round(prod_prior3_iw)}", "15", "Return conduct deteriorated over the latest three months", ref)

            true ->
              prod_pass.(section_key, name, detail, ref)
          end

        # Field IDs: *_banking_analysis.udfd["Live Private Funding Accounts (count)"]
        "DST Live Private Funding Cap" ->
          cap = prod_rs.private_funding

          cond do
            prod_ruleset != "DST" ->
              prod_pass.(section_key, name, "Not applicable: this is a DST-only private-funding check; #{prod_ruleset} uses no DST cap.", ref)

            is_nil(prod_private_funding) -> prod_gap.(section_key, name, "*_banking_analysis.udfd[\"Live Private Funding Accounts (count)\"]", "S3", ref)
            prod_private_funding <= cap -> prod_pass.(section_key, name, "#{round(prod_private_funding)} live private-funding account(s) (maximum #{round(cap)})", ref)
            true -> prod_fail.(section_key, name, "#{round(prod_private_funding)} live private-funding account(s)", "More than #{round(cap)} live private-funding accounts is a hard decline.", ref)
          end

        # Field IDs: *_itr_and_financials.finance_type, *_gst_analysis rows,
        #            *_banking_analysis_breakdowns count
        "Income and Assessment Document Completeness" ->
          audited = length(prod_audited_rows)
          gst_rows = length(prod_gst_rows)
          months = length(prod_bd_sorted)

          {need_audited, need_gst} =
            cond do
              prod_ruleset == "Kerala" -> {2, 1}
              prod_ruleset == "DST" and prod_app_amount <= 1_000_000 -> {0, 0}
              prod_ruleset == "DST" -> {2, 1}
              prod_app_amount >= 1_000_000 -> {2, 1}
              true -> {0, 1}
            end

          cond do
            audited < need_audited -> prod_hold.(section_key, name, "#{need_audited - audited} more audited *_itr_and_financials year(s) for #{prod_ruleset} at #{prod_inr.(prod_app_amount)}", "S4", ref)
            gst_rows < need_gst -> prod_hold.(section_key, name, "*_gst_analysis returns data", "S4", ref)
            months == 0 -> prod_hold.(section_key, name, "*_banking_analysis_breakdowns statement rows", "S3", ref)
            true -> prod_pass.(section_key, name, "#{audited} audited year(s), #{gst_rows} GST record(s), #{months} banking month(s)", ref)
          end

        # Field IDs: *_itr.itr_filing_date, *_itr_and_financials.financial_year
        "ITR Filing-Date Gap" ->
          cond do
            is_nil(prod_itr_gap_months) and prod_program == "ITR" ->
              prod_gap.(section_key, name, "*_itr.itr_filing_date with *_itr_and_financials.financial_year", "S4", ref)

            is_nil(prod_itr_gap_months) ->
              prod_hold.(section_key, name, "*_itr.itr_filing_date with *_itr_and_financials.financial_year", "S4", ref)

            prod_itr_gap_months <= 6 ->
              prod_pass.(section_key, name, "#{fmt.(prod_itr_gap_months)} months after FY end #{Date.to_string(prod_fy_end)}", ref)

            true ->
              prod_dev.(section_key, name, "#{fmt.(prod_itr_gap_months)} months after FY end #{Date.to_string(prod_fy_end)}", "10b", "ITR was filed more than 6 months after the financial-year end", ref)
          end

        # Field IDs: audited *_profit_and_loss_account.total_revenue,
        #            *_gst_analysis GST turnover, *_other_income_and_expenses receipts
        "Minimum Turnover / Gross-Receipt Floor" ->
          note = if prod_ruleset == "2L-100L", do: " (Residual: the v2 workbook sets the Core floor at ₹1 Cr, reversing the 15-Jul verbal ₹3 Cr — Ardent to confirm.)", else: ""

          cond do
            is_nil(prod_policy_turnover) -> prod_gap.(section_key, name, "audited *_profit_and_loss_account.total_revenue or *_gst_analysis turnover#{note}", "S4", ref)
            prod_policy_turnover >= prod_rs.turnover_floor -> prod_pass.(section_key, name, "#{prod_inr.(prod_policy_turnover)} (floor #{prod_inr.(prod_rs.turnover_floor)})#{note}", ref)
            true -> prod_dev.(section_key, name, "#{prod_inr.(prod_policy_turnover)} (floor #{prod_inr.(prod_rs.turnover_floor)})#{note}", "1", "Turnover is #{prod_inr.(prod_rs.turnover_floor - prod_policy_turnover)} below the floor", ref)
          end

        # Field IDs: audited *_profit_and_loss_account.total_revenue for the two
        #            latest *_itr_and_financials financial_year rows
        "Turnover and Gross-Receipt Trend" ->
          cond do
            not (is_number(prod_audited_turnover) and is_number(prod_prior_turnover)) ->
              prod_gap.(section_key, name, "two audited *_profit_and_loss_account.total_revenue rows keyed by financial_year", "S4", ref)

            prod_prior_turnover <= 0 ->
              prod_gap.(section_key, name, "a non-zero prior-year audited total_revenue", "S4", ref)

            true ->
              change = (prod_audited_turnover - prod_prior_turnover) / prod_prior_turnover * 100.0
              detail = "#{prod_inr.(prod_prior_turnover)} → #{prod_inr.(prod_audited_turnover)} (#{prod_pct.(change)})"

              cond do
                change >= 0 -> prod_pass.(section_key, name, detail, ref)
                change >= -10 -> prod_pass.(section_key, name, "#{detail}; dip within the 10% tolerance", ref)
                true -> prod_dev.(section_key, name, detail, "9a", "Turnover dropped #{fmt.(abs(change))}% year on year", ref)
              end
          end

        # Field IDs: *_credits.non_operating_income /
        #            other_operating_revenue_income | udfd["Rental Income"],
        #            *_credits.udfd["Rental Income Supported"], *_credits.revenue
        "Other-Income Cap and Rental-Income Validation" ->
          total = prod_sum.([prod_pl_revenue, prod_rental_income, prod_other_income])
          non_core = prod_sum.([prod_rental_income, prod_other_income])
          share = if total > 0, do: non_core / total * 100.0, else: nil

          cond do
            prod_credits == %{} ->
              prod_gap.(section_key, name, "*_credits revenue / non_operating_income and udfd[\"Rental Income\"] + udfd[\"Rental Income Supported\"]", "S4", ref)

            is_number(prod_rental_income) and prod_rental_income > 0 and not prod_rental_supported? ->
              prod_fail.(section_key, name, "Rental income #{prod_inr.(prod_rental_income)} unsupported", "Rental income cannot be assessed unless *_credits.udfd[\"Rental Income Supported\"] is true with a registered agreement and banking credits.", ref)

            is_nil(share) ->
              prod_gap.(section_key, name, "*_credits.revenue for the other-income denominator", "S4", ref)

            share <= 50 ->
              prod_pass.(section_key, name, "Non-core income #{prod_inr.(non_core)} = #{prod_pct.(share)} of #{prod_inr.(total)}", ref)

            true ->
              prod_fail.(section_key, name, "Non-core income #{prod_pct.(share)} of total", "Other and rental income together may not exceed 50% of assessed income.", ref)
          end

        # Field IDs: existing_loans.loan_status / monthly_obligations /
        #            obligate_for_foir | obligated_for_foir /
        #            reason_for_non_obligation / months_to_maturity
        "Obligations Included and Excluded from Eligibility" ->
          basis =
            if prod_const_kind in [:pf, :company],
              do: "Company/Partnership rows carry no FOIR exclusion lever, so every live obligation is included unless maturity ≤6M evidence excludes it into the ABB add-back",
              else: "borrower rows use obligate_for_foir; SP commercial rows use obligated_for_foir; maturity ≤6M evidence excludes into the ABB add-back"

          cond do
            is_nil(prod_obligations) ->
              prod_gap.(section_key, name, "existing_loans.monthly_obligations on #{length(prod_included_loans)} included live loan(s)", "S3", ref)

            prod_live_loans == [] ->
              prod_pass.(section_key, name, "No live obligations reported", ref)

            true ->
              prod_pass.(section_key, name, "#{prod_inr.(prod_obligations)} per month across #{length(prod_included_loans)} included / #{length(prod_excluded_loans)} excluded (#{length(prod_closing_loans)} closing ≤6M into ABB add-back) — #{basis}", ref)
          end

        # G-05: a Manual Industry Margin % override that exceeds the
        # Classification lookup has no approval trail today. Field IDs:
        # loan_requirement.udfd["Industry Margin %"] / ["GTP Margin Source"] /
        # ["GST Margin Source"] (Eligibility Check); *_business_info.udfd["Industry Classification"].
        "Industry Margin Override Approval" ->
          cond do
            prod_margin_source != "Manual" ->
              prod_pass.(section_key, name, "Margin source: #{prod_margin_source}", ref)

            is_nil(prod_manual_margin) or is_nil(prod_lookup_margin) ->
              prod_pass.(section_key, name, "Manual margin or classification lookup unavailable - nothing to compare", ref)

            prod_manual_margin <= to_num.(prod_lookup_margin) ->
              prod_pass.(section_key, name, "Manual margin #{fmt.(prod_manual_margin)}% does not exceed the classification lookup #{fmt.(prod_lookup_margin)}%", ref)

            true ->
              prod_dev.(section_key, name, "Manual margin #{fmt.(prod_manual_margin)}% vs classification lookup #{fmt.(prod_lookup_margin)}%", "35", "Manual Industry Margin % override exceeds the Industry Classification lookup with no recorded approval", ref)
          end

        # Field IDs: audited *_profit_and_loss_account.total_revenue,
        #            *_banking_analysis_breakdown_credit.business_credits,
        #            loan_requirement.udfd["Industry Margin %"] (Eligibility Check),
        #            *_gst_analysis.udfd["Cash Sales Validated"],
        #            *_other_income_and_expenses.udfd["Month 1/2/3 Revenue*"] (DST)
        "GTP Assessed Income" ->
          base =
            case Enum.filter([prod_audited_turnover, prod_annual_credits], &is_number/1) do
              [] -> nil
              values -> Enum.max(values)
            end

          cond do
            is_nil(prod_margin) ->
              prod_gap.(section_key, name, "*_business_info.udfd[\"Industry Classification\"] → eligibility_industry_margin_pct_by_label (or loan_requirement.udfd[\"Industry Margin %\"] on Eligibility Check)", "S4", ref)

            is_nil(prod_gtp_income) ->
              prod_gap.(section_key, name, "audited total_revenue or annualised business_credits for the GTP base", "S4", ref)

            prod_cash_term_status == :dst_three_month_mean ->
              mean3 = prod_formulas.mean.(Enum.take(prod_dst_cash_months, 3))
              prod_pass.(section_key, name, "#{prod_inr.(prod_gtp_income)} per month = higher of audited turnover #{prod_inr.(prod_audited_turnover)} and annualised credits #{prod_inr.(prod_annual_credits)} (#{prod_inr.(base)}) × #{fmt.(prod_margin)}% ÷ 12 + 2× 3-month cash-sales mean #{prod_inr.(mean3)}", ref)

            prod_cash_term_status == :dst_base_only ->
              prod_pass.(section_key, name, "#{prod_inr.(prod_gtp_income)} per month from the higher of audited turnover #{prod_inr.(prod_audited_turnover)} and annualised credits #{prod_inr.(prod_annual_credits)} (#{prod_inr.(base)}) at #{fmt.(prod_margin)}%; 3-month cash-sales bills not captured so cash-sales uplift not applied", ref)

            true ->
              prod_pass.(section_key, name, "#{prod_inr.(prod_gtp_income)} per month = higher of audited turnover #{prod_inr.(prod_audited_turnover)} and annualised credits #{prod_inr.(prod_annual_credits)} (#{prod_inr.(base)}) × #{fmt.(prod_margin)}% ÷ 12 + cash-sales term #{prod_inr.(prod_cash_term_monthly)}", ref)
          end

        # Field IDs: *_bank_accounts.account_age,
        #            *_banking_analysis_breakdown_credit.no_of_credit_transactions,
        #            adjusted ABB and proposed EMI
        "BKP Programme Preconditions" ->
          # G-23: computed once and appended below regardless of which branch
          # fires - originally only attached to the final pass message, which
          # meant it silently never rendered on any file that also trips the
          # G-01/G-26 guards below (discovered by actually running this rule
          # against a fixture where all three conditions are true at once).
          od_note =
            if prod_has_od_account? do
              ", drawn on a CC/OD account (#{if is_number(prod_od_utilisation), do: prod_pct.(prod_od_utilisation * 100.0), else: "utilisation unknown"}#{if is_number(prod_days_overdrawn), do: " utilised, #{round(prod_days_overdrawn)} day(s) overdrawn", else: " utilised"} in the period)"
            else
              ""
            end

          row =
            cond do
              prod_ruleset == "Kerala" and (is_nil(prod_bkp_asset_creation) or is_nil(prod_bkp_ownership_proof)) ->
                prod_gap.(section_key, name, "loan_requirement.udfd[\"BKP Asset Creation Confirmed\"] and [\"BKP Ownership Proof Verified\"]", "S3", ref)

              prod_ruleset == "Kerala" and (not prod_yes.(prod_bkp_asset_creation) or not prod_yes.(prod_bkp_ownership_proof)) ->
                prod_fail.(section_key, name, "BKP asset creation: #{inspect(prod_bkp_asset_creation)}; ownership proof: #{inspect(prod_bkp_ownership_proof)}", "Kerala BKP requires confirmed asset creation and verified ownership proof (sale deed plus latest electricity bill).", ref)

              is_nil(prod_adjusted_abb) -> prod_gap.(section_key, name, "adjusted ABB inputs for the BKP banking-conduct assessment", "S3", ref)
              is_nil(prod_bkp_vintage) -> prod_gap.(section_key, name, "*_bank_accounts.account_age", "S3", ref)

              prod_capacity_fail_count >= 2 ->
                prod_dev.(section_key, name, "GTP FOIR #{prod_pct.(prod_gtp_capacity_foir)}, GST FOIR #{prod_pct.(prod_gst_capacity_foir)}, ITR DSCR #{fmt.(prod_dscr)}", "26", "BKP selected while #{prod_capacity_fail_count} capacity-based programme(s) (GTP/GST FOIR, ITR DSCR) fail on the same loan structure", ref)

              # G-26: matrix item 19 never fires under BKP because it only
              # compares against BKP's own (typically much larger) eligible
              # amount - check independently against what ITR alone would
              # support on the same figures.
              is_number(prod_itr_eligible_amount) and prod_app_amount > prod_itr_eligible_amount ->
                prod_dev.(section_key, name, "Requested #{prod_inr.(prod_app_amount)} against ITR-only eligible #{prod_inr.(prod_itr_eligible_amount)}", "19", "Sanction exceeds ITR's independently-computed eligibility by #{prod_inr.(prod_app_amount - prod_itr_eligible_amount)}, invisible under BKP's own eligibility figure", ref)

              true ->
                prod_pass.(section_key, name, "Banking-conduct programme: adjusted ABB #{prod_inr.(prod_adjusted_abb)}, #{round(prod_bkp_vintage)} months vintage, no income computation and FOIR capped at 150%", ref)
            end

          if od_note == "", do: row, else: Map.update!(row, :result, &(&1 <> od_note))

        # Field IDs: sole_proprietorship_other_income_and_expenses.average_gross_receipts_per_month,
        #            *_gst_analysis.udfd["Cash Sales Validated"],
        #            audited *_profit_and_loss_account.profit_after_tax (two years)
        "GRP-SEP Eligibility and Assessed Income" ->
          cond do
            is_nil(prod_gross_receipts_pm) ->
              prod_gap.(section_key, name, "sole_proprietorship_other_income_and_expenses.average_gross_receipts_per_month", "S4", ref)

            not prod_grp_sep_degree_qualified? ->
              prod_fail.(section_key, name, "Is SEP: #{prod_is_sep?}, Profession: #{prod_profession || "not set"}", "GRP-SEP is restricted to self-employed professionals in a qualifying profession (#{Enum.join(prod_qualifying_professions, "/")}); this is not deviation-eligible.", ref)

            prod_profitable_years < 2 ->
              prod_fail.(section_key, name, "#{prod_profitable_years} profitable audited year(s)", "GRP-SEP requires two consecutive profitable years of audited financials.", ref)

            prod_grp_annual < 250_000 ->
              prod_fail.(section_key, name, "#{prod_inr.(prod_grp_annual)} annual assessed income", "GRP-SEP requires a minimum annual income of ₹2,50,000.", ref)

            true ->
              prod_pass.(section_key, name, "#{prod_inr.(prod_grp_income)} per month = (receipts #{prod_inr.(prod_gross_receipts_pm)} × 12 + validated cash sales #{prod_inr.(prod_cash_sales)}) ÷ 12, capped at prior year + 50%", ref)
          end

        # Field IDs: *_gst_analysis.udfd["GST Turnover 12M"] | turnover | gross_sales,
        #            loan_requirement.udfd["Industry Margin %"] (Eligibility Check),
        #            *_credits rental income + Rental Income Supported,
        #            audited profit_after_tax,
        #            *_banking_analysis_breakdown_credit.business_credits,
        #            *_banking_analysis_breakdown_hygiene_check.no_of_iw_cheque_returns
        "GST Programme Eligibility and Assessed Income" ->
          cond do
            is_nil(prod_gst_12m) ->
              prod_gap.(section_key, name, "*_gst_analysis.udfd[\"GST Turnover 12M\"] (or native turnover / gross_sales)", "S4", ref)

            is_nil(prod_margin) ->
              prod_gap.(section_key, name, "*_business_info.udfd[\"Industry Classification\"] → eligibility_industry_margin_pct_by_label (or loan_requirement.udfd[\"Industry Margin %\"] on Eligibility Check)", "S4", ref)

            is_nil(prod_gst_banking_gate_ok?) ->
              prod_gap.(section_key, name, "annualised *_banking_analysis_breakdown_credit.business_credits for the #{round(prod_rs.banking_gate)}% banking gate", "S3", ref)

            not prod_gst_banking_gate_ok? ->
              prod_fail.(section_key, name, "Banking credits #{prod_inr.(prod_annual_credits)} against GST turnover #{prod_inr.(prod_gst_12m)}", "GST assessment requires banking credits of at least #{round(prod_rs.banking_gate)}% of GST turnover.", ref)

            is_nil(prod_iw_last3) ->
              prod_gap.(section_key, name, "three months of *_banking_analysis_breakdown_hygiene_check.no_of_iw_cheque_returns for the nil-return gate", "S3", ref)

            prod_iw_last3 > 0 ->
              prod_fail.(section_key, name, "#{round(prod_iw_last3)} inward return(s) in the latest 3 months", "GST assessment requires nil inward returns over the latest three months.", ref)

            not (is_number(prod_pat) and prod_pat > 0) ->
              prod_fail.(section_key, name, "PAT #{prod_inr.(prod_pat)}", "GST assessed income adds PAT, which must be positive and audited.", ref)

            true ->
              prod_pass.(section_key, name, "#{prod_inr.(prod_gst_income)} per month = (min(#{fmt.(prod_margin)}% × GST 12M #{prod_inr.(prod_gst_12m)}, PAT #{prod_inr.(prod_pat)} × 150%) + supported rent #{prod_inr.(prod_supported_rent)}) ÷ 12", ref)
          end

        # Field IDs: audited *_profit_and_loss_account.profit_after_tax and
        #            total_revenue for the two latest financial_year rows
        "Core ITR Programme - Profitability and Revenue Growth" ->
          cond do
            length(prod_audited_rows) < 2 ->
              prod_gap.(section_key, name, "two audited *_itr_and_financials rows keyed by financial_year", "S4", ref)

            prod_profitable_years < 2 ->
              prod_fail.(section_key, name, "PAT #{prod_inr.(prod_pat)} / prior #{prod_inr.(prod_prior_pat)}", "The Core ITR programme requires two consecutive profitable audited years.", ref)

            is_number(prod_audited_turnover) and is_number(prod_prior_turnover) and prod_audited_turnover < prod_prior_turnover ->
              prod_dev.(section_key, name, "Revenue #{prod_inr.(prod_prior_turnover)} → #{prod_inr.(prod_audited_turnover)}", "9a", "Audited revenue declined year on year", ref)

            true ->
              prod_pass.(section_key, name, "PAT #{prod_inr.(prod_pat)} (prior #{prod_inr.(prod_prior_pat)}); revenue #{prod_inr.(prod_prior_turnover)} → #{prod_inr.(prod_audited_turnover)}", ref)
          end

        # Field IDs: audited *_profit_and_loss_account.profit_after_tax,
        #            *_debits.depreciation_and_amortisation | depreciation_and_amortization,
        #            *_debits.interest_expense,
        #            *_debits.director_remuneration | udfd["Salary to promoter"],
        #            included obligations and proposed EMI
        "Core ITR Programme - DSCR" ->
          cond do
            is_nil(prod_cash_accrual) ->
              prod_gap.(section_key, name, "audited profit_after_tax + depreciation_and_amortisation + interest_expense for cash accrual", "S4", ref)

            is_nil(prod_dscr) ->
              prod_gap.(section_key, name, "included obligations and proposed EMI for the debt-service denominator", "S3/S2", ref)

            prod_dscr >= 1.0 ->
              prod_pass.(section_key, name, "DSCR #{fmt.(prod_dscr)} (floor 1.00) — cash accrual #{prod_inr.(prod_cash_accrual)} ÷ debt service #{prod_inr.(prod_debt_service)}", ref)

            prod_dscr >= 0.90 ->
              prod_dev.(section_key, name, "DSCR #{fmt.(prod_dscr)} — cash accrual #{prod_inr.(prod_cash_accrual)} ÷ debt service #{prod_inr.(prod_debt_service)}", "31", "DSCR is below 1.00 but at or above the 0.90 Director-tier floor", ref)

            prod_dscr >= 0.80 ->
              prod_dev.(section_key, name, "DSCR #{fmt.(prod_dscr)} — cash accrual #{prod_inr.(prod_cash_accrual)} ÷ debt service #{prod_inr.(prod_debt_service)}", "31", "DSCR is below 0.90 but at or above the 0.80 MD-tier floor", ref)

            true ->
              prod_fail.(section_key, name, "DSCR #{fmt.(prod_dscr)}", "DSCR is below the 0.80 MD-tier floor (matrix item 31) and cannot be deviated.", ref)
          end

        # Field IDs: *_balance_sheet.total_liabilities / total_equity / total_assets
        # Matrix item 32 permits deviation to 6.0 under both Director and MD
        # (the matrix lists the same ceiling for both tiers).
        "Core ITR Programme - TOL/TNW" ->
          cond do
            is_nil(prod_tol_tnw) -> prod_gap.(section_key, name, "*_balance_sheet.total_liabilities with total_equity (or total_assets)", "S4", ref)
            prod_tol_tnw < 4 -> prod_pass.(section_key, name, "TOL/TNW #{fmt.(prod_tol_tnw)} = #{prod_inr.(prod_tol)} ÷ #{prod_inr.(prod_tnw)} (hard limit <4)", ref)
            prod_tol_tnw <= 6 -> prod_dev.(section_key, name, "TOL/TNW #{fmt.(prod_tol_tnw)} = #{prod_inr.(prod_tol)} ÷ #{prod_inr.(prod_tnw)}", "32", "TOL/TNW is at or above the 4.0 hard gate but within the matrix's 6.0 deviation ceiling", ref)
            true -> prod_fail.(section_key, name, "TOL/TNW #{fmt.(prod_tol_tnw)}", "TOL/TNW exceeds the matrix's 6.0 deviation ceiling (matrix item 32) and cannot be deviated.", ref)
          end

        # Field IDs: assessed monthly income, included obligations, proposed EMI
        "FOIR Ceiling" ->
          cond do
            is_nil(prod_assessed_monthly_income) and prod_program == "BKP" ->
              prod_pass.(section_key, name, "BKP is assessed on banking conduct; the 150% FOIR ceiling applies to obligations only", ref)

            is_nil(prod_foir) ->
              prod_gap.(section_key, name, "assessed monthly income, included obligations and proposed EMI", "S3/S4", ref)

            prod_foir <= prod_foir_cap ->
              prod_pass.(section_key, name, "FOIR #{prod_pct.(prod_foir)} (ceiling #{fmt.(prod_foir_cap)}%)", ref)

            prod_ruleset == "DST" and prod_foir > 80 ->
              prod_fail.(section_key, name, "FOIR #{prod_pct.(prod_foir)}", "DST FOIR may not exceed 80% even after the +5% deviation.", ref)

            true ->
              prod_dev.(section_key, name, "FOIR #{prod_pct.(prod_foir)} (ceiling #{fmt.(prod_foir_cap)}%)", "18", "FOIR exceeds the #{fmt.(prod_foir_cap)}% ceiling by #{fmt.(prod_foir - prod_foir_cap)} points", ref)
          end

        # Field IDs: adjusted ABB and proposed EMI
        # Matrix item 12 is explicitly "N/A for ABB Program" - BKP is assessed
        # on ABB/EMI capacity alone, so no deviation route exists for it here
        # (mirrors UBL_udc.exs's tier_abb_emi called with deviation_eligible? = false).
        "ABB-to-EMI Ratio" ->
          cond do
            is_nil(prod_required_abb_emi) -> prod_gap.(section_key, name, "the ABB/EMI multiple for #{prod_ruleset} at #{prod_inr.(prod_app_amount)} (uncaptured in the workbook for this band)", "S4", ref)
            is_nil(prod_abb_emi) -> prod_gap.(section_key, name, "adjusted ABB and proposed EMI", "S3/S2", ref)
            prod_abb_emi >= prod_required_abb_emi -> prod_pass.(section_key, name, "#{fmt.(prod_abb_emi)}x (required #{fmt.(prod_required_abb_emi)}x)", ref)
            prod_program == "BKP" -> prod_fail.(section_key, name, "#{fmt.(prod_abb_emi)}x (required #{fmt.(prod_required_abb_emi)}x)", "ABB/EMI shortfall is not deviation-eligible for BKP (matrix item 12: N/A for ABB Program).", ref)
            true -> prod_dev.(section_key, name, "#{fmt.(prod_abb_emi)}x (required #{fmt.(prod_required_abb_emi)}x)", "12", "ABB/EMI falls short by #{fmt.(prod_required_abb_emi - prod_abb_emi)}", ref)
          end

        # Field IDs: loan_requirement.udfd["Facility Type"],
        # loan_requirement.udfd["Existing ACPL / Group Exposure (₹)"],
        # loan_requirement.udfd["Top-up / BT MOB"],
        # loan_requirement.udfd["Top-up / BT Remaining Tenure (Months)"],
        # loan_requirement.udfd["Top-up / BT EMI Bounces"],
        # loan_requirement.udfd["Top-up / BT New Live Loans (Last 6 Months)"],
        # loan_requirement.udfd["Top-up / BT Treatment"]
        "Top-up / Balance Transfer Eligibility" ->
          missing_topup_fields =
            []
            |> then(fn acc -> if is_nil(prod_existing_acpl_group_exposure), do: ["Existing ACPL / Group Exposure (₹)" | acc], else: acc end)
            |> then(fn acc -> if prod_topup_treatment not in ["Net-off", "Parallel"], do: ["Top-up / BT Treatment" | acc], else: acc end)
            |> then(fn acc -> if prod_ruleset == "2L-100L" and is_nil(prod_topup_mob), do: ["Top-up / BT MOB" | acc], else: acc end)
            |> then(fn acc -> if prod_ruleset == "2L-100L" and is_nil(prod_topup_emi_bounces), do: ["Top-up / BT EMI Bounces" | acc], else: acc end)
            |> then(fn acc -> if prod_ruleset == "DST" and is_nil(prod_topup_remaining_tenure), do: ["Top-up / BT Remaining Tenure (Months)" | acc], else: acc end)
            |> then(fn acc -> if prod_ruleset == "DST" and is_nil(prod_topup_emi_bounces), do: ["Top-up / BT EMI Bounces" | acc], else: acc end)
            |> then(fn acc -> if prod_ruleset == "DST" and is_nil(prod_topup_recent_live_loans), do: ["Top-up / BT New Live Loans (Last 6 Months)" | acc], else: acc end)
            |> Enum.reverse()

          cond do
            prod_facility_type not in ["Fresh", "Top-up", "Balance Transfer"] ->
              prod_hold.(section_key, name, "Facility Type", "S2", ref)

            prod_facility_type == "Fresh" ->
              prod_pass.(section_key, name, "Fresh facility — top-up / BT policy is not applicable.", ref)

            prod_ruleset == "Kerala" ->
              prod_hold.(section_key, name, "Top-up / BT availability and terms are not stated for Kerala.", "S4", ref)

            missing_topup_fields != [] ->
              prod_gap.(section_key, name, "loan_requirement.udfd[#{Enum.join(missing_topup_fields, ", ")} ]", "S2", ref)

            prod_existing_acpl_group_exposure <= 0 ->
              prod_fail.(section_key, name, "Existing ACPL / Group Exposure #{prod_inr.(prod_existing_acpl_group_exposure)}", "A top-up / BT needs an existing ACPL exposure.", ref)

            prod_ruleset == "2L-100L" and prod_topup_mob < 9 ->
              prod_fail.(section_key, name, "MOB #{fmt.(prod_topup_mob)}", "Retail top-up / BT requires at least 9 months on book.", ref)

            prod_ruleset == "2L-100L" and prod_topup_emi_bounces > 0 ->
              prod_fail.(section_key, name, "#{fmt.(prod_topup_emi_bounces)} EMI bounce(s) in the last 9 months", "Retail top-up / BT requires no EMI bounce in the last 9 months.", ref)

            prod_ruleset == "DST" and prod_topup_remaining_tenure < 3 ->
              prod_fail.(section_key, name, "Remaining tenure #{fmt.(prod_topup_remaining_tenure)} month(s)", "DST top-up / BT requires at least 3 months' remaining tenure.", ref)

            prod_ruleset == "DST" and prod_topup_emi_bounces > 0 ->
              prod_fail.(section_key, name, "#{fmt.(prod_topup_emi_bounces)} EMI bounce(s)", "DST top-up / BT requires no EMI bounce.", ref)

            prod_ruleset == "DST" and prod_topup_recent_live_loans > 0 ->
              prod_fail.(section_key, name, "#{fmt.(prod_topup_recent_live_loans)} new live loan(s) in 6 months", "DST top-up / BT permits no new live loan availed in the last 6 months.", ref)

            prod_topup_treatment == "Parallel" and (prod_live_loans == [] or is_nil(prod_obligations)) ->
              prod_gap.(section_key, name, "existing_loans.loan_status and monthly_obligations for the parallel ACPL loan", "S3", ref)

            true ->
              prod_pass.(section_key, name, "#{prod_facility_type}; existing exposure #{prod_inr.(prod_existing_acpl_group_exposure)}; #{prod_topup_treatment} treatment.", ref)
          end

        # Field IDs: loan_requirement.applied_loan_amount,
        #            loan_requirement.udfd["Assessment Program*"]
        "Final Sanctioned Amount within Schedule and Assessment-Programme Band" ->
          detail = "#{prod_inr.(prod_app_amount)} (band #{prod_inr.(prod_band_floor)}–#{prod_inr.(prod_band_cap)})"

          cond do
            not prod_program_known? -> prod_gap.(section_key, name, "loan_requirement.udfd[\"Assessment Program*\"]", "S4", ref)
            prod_app_amount >= prod_band_floor and prod_app_amount <= prod_band_cap -> prod_pass.(section_key, name, detail, ref)
            true -> prod_fail.(section_key, name, detail, "The requested amount is outside the #{prod_program} band on the #{prod_ruleset} schedule.", ref)
          end

        # Field IDs: loan_requirement.applied_loan_amount,
        #            loan_requirement.udfd["Existing ACPL / Group Exposure (₹)"]
        "Core Aggregate Group and Top-up Exposure" ->
          cond do
            is_nil(prod_existing_acpl_group_exposure) ->
              prod_hold.(section_key, name, "Existing ACPL / Group Exposure (₹)", "S2", ref)

            prod_existing_acpl_group_exposure + prod_app_amount <= 10_000_000 ->
              prod_pass.(section_key, name, "Existing/group #{prod_inr.(prod_existing_acpl_group_exposure)} + proposed #{prod_inr.(prod_app_amount)} = #{prod_inr.(prod_existing_acpl_group_exposure + prod_app_amount)} (limit ₹100L)", ref)

            true ->
              prod_fail.(section_key, name, "Existing/group #{prod_inr.(prod_existing_acpl_group_exposure)} + proposed #{prod_inr.(prod_app_amount)} = #{prod_inr.(prod_existing_acpl_group_exposure + prod_app_amount)}", "Aggregate borrower/group and post-top-up exposure may not exceed ₹100L.", ref)
          end

        # Field IDs: two-pass caps (FOIR / ABB / DSCR), PV of the binding EMI,
        #            loan_requirement.applied_loan_amount
        "Sanctioned Amount versus Computed Eligibility" ->
          cond do
            prod_missing_caps == [:programme_scope] ->
              prod_gap.(section_key, name, "loan_requirement.udfd[\"Assessment Program*\"] to select the required eligibility caps", "S4", ref)

            prod_missing_caps == [:rate_or_tenure] ->
              prod_gap.(section_key, name, "loan_requirement.applied_loan_interest and applied_loan_tenure for the present-value step", "S2", ref)

            prod_missing_caps != [] ->
              prod_gap.(section_key, name, "the #{prod_missing_caps |> Enum.map(&to_string/1) |> Enum.join(" and ")} cap(s) that #{prod_program} requires — no partial eligibility is published", "S3/S4", ref)

            prod_app_amount <= prod_eligible_amount ->
              prod_pass.(section_key, name, "Requested #{prod_inr.(prod_app_amount)} within eligible #{prod_inr.(prod_eligible_amount)} (binding #{prod_binding})", ref)

            true ->
              prod_dev.(section_key, name, "Requested #{prod_inr.(prod_app_amount)} against eligible #{prod_inr.(prod_eligible_amount)} (binding #{prod_binding})", "19", "Sanction exceeds computed eligibility by #{prod_inr.(prod_app_amount - prod_eligible_amount)}", ref)
          end

        # Field IDs: loan_requirement.applied_loan_tenure,
        #            *_business_info.years_in_business (DST vintage grid)
        "Final Tenure" ->
          {tenure_min, tenure_max} = prod_rs.tenure

          programme_max =
            cond do
              prod_program == "BKP" -> 24.0
              prod_ruleset == "DST" and is_number(prod_vintage) and prod_vintage < 2 -> 12.0
              prod_ruleset == "DST" and is_number(prod_vintage) and prod_vintage < 3 -> 18.0
              true -> tenure_max
            end

          cap = min(tenure_max, programme_max)

          cond do
            is_nil(prod_tenure) -> prod_gap.(section_key, name, "loan_requirement.applied_loan_tenure", "S2", ref)
            prod_ruleset == "DST" and is_nil(prod_vintage) -> prod_gap.(section_key, name, "*_business_info.years_in_business for the DST vintage-to-tenure grid", "S2", ref)
            prod_tenure < tenure_min -> prod_fail.(section_key, name, "#{round(prod_tenure)} months", "Tenure is below the #{round(tenure_min)}-month minimum.", ref)
            prod_tenure > cap -> prod_fail.(section_key, name, "#{round(prod_tenure)} months (maximum #{round(cap)})", "Tenure exceeds the maximum for #{prod_ruleset}#{if prod_program == "BKP", do: " / BKP", else: ""}#{if prod_ruleset == "DST", do: " at #{fmt.(prod_vintage)} years vintage", else: ""}.", ref)
            true -> prod_pass.(section_key, name, "#{round(prod_tenure)} months (permitted #{round(tenure_min)}–#{round(cap)})", ref)
          end

        # Field IDs: loan_requirement.applied_loan_interest
        "Rate of Interest" ->
          cond do
            is_nil(prod_roi) -> prod_gap.(section_key, name, "loan_requirement.applied_loan_interest", "S2", ref)
            prod_roi >= prod_rs.roi_floor -> prod_pass.(section_key, name, "#{fmt.(prod_roi)}% (floor #{fmt.(prod_rs.roi_floor)}%)", ref)
            prod_roi >= 20.0 -> prod_dev.(section_key, name, "#{fmt.(prod_roi)}% (floor #{fmt.(prod_rs.roi_floor)}%)", "30", "ROI is #{fmt.(prod_rs.roi_floor - prod_roi)} points below the floor", ref)
            true -> prod_fail.(section_key, name, "#{fmt.(prod_roi)}%", "ROI below 20% is outside every authority level.", ref)
          end

        # Field IDs: none captured — credit-shield / insurance selection has no
        #            field in UBL_udc or master_schema.
        "Loan Credit Shield Choice and Insurance Readiness" ->
          prod_incomplete_row.(
            section_key,
            name,
            "set credit-shield election / accepted insurance cover",
            nil,
            :sanction,
            ref
          )

        # Field IDs: none captured — sanction acceptance and execution documents
        #            have no field in UBL_udc or master_schema.
        "Sanction Acceptance, Loan Agreement and Authority Documents" ->
          prod_incomplete_row.(
            section_key,
            name,
            "attach signed sanction acceptance, loan agreement and authority documents",
            nil,
            :sanction,
            ref
          )

        # Field IDs: sanction_details.repayment_instrument
        "NACH / e-NACH / ACH Mandate" ->
          instruments = prod_list.(get2.(prod_sanction, :repayment_instrument, "repayment_instrument")) |> Enum.map(&to_string/1)

          cond do
            instruments == [] -> prod_hold.(section_key, name, "sanction_details.repayment_instrument", "S5", ref)
            Enum.any?(instruments, fn i -> i in ["eNACH", "pNACH", "ECS"] end) -> prod_pass.(section_key, name, Enum.join(instruments, ", "), ref)
            true -> prod_hold.(section_key, name, "an eNACH / pNACH / ECS mandate on sanction_details.repayment_instrument (currently #{Enum.join(instruments, ", ")})", "S5", ref)
          end

        # Field IDs: sanction_details.repayment_instrument
        "Security Cheques / PDCs" ->
          instruments = prod_list.(get2.(prod_sanction, :repayment_instrument, "repayment_instrument")) |> Enum.map(&to_string/1)

          if "PDC" in instruments,
            do: prod_pass.(section_key, name, "PDCs recorded on sanction_details.repayment_instrument", ref),
            else: prod_hold.(section_key, name, "three security cheques as PDC on sanction_details.repayment_instrument", "S5", ref)

        # Field IDs: none captured — disbursement checklist and memo have no
        #            field in UBL_udc or master_schema.
        "Disbursement Checklist and Memo Completion" ->
          prod_incomplete_row.(
            section_key,
            name,
            "complete disbursement checklist and memo sign-off",
            nil,
            :sanction,
            ref
          )

        _ when rule_type == :ore ->
          prod_incomplete_row.(
            section_key,
            name,
            "capture required operational evidence",
            nil,
            :sanction,
            ref
          )

        _ ->
          prod_incomplete_row.(
            section_key,
            name,
            "capture required rule input",
            nil,
            :loan,
            ref
          )
      end
  end
end

prod_rules =
  prod_catalog
  |> Enum.map(fn entry ->
    case prod_eval.(entry) do
      nil -> nil
      row -> Map.put(row, :rule_type, elem(entry, 2))
    end
  end)
  |> Enum.reject(&is_nil/1)

prod_bre_rules =
  prod_rules
  |> Enum.filter(&(&1.rule_type == :bre))
  |> Enum.reject(fn row ->
    row.name in [
      "Top-up / Balance Transfer Eligibility",
      "Core Aggregate Group and Top-up Exposure"
    ]
  end)
prod_ore_rules = Enum.filter(prod_rules, &(&1.rule_type == :ore))

prod_raised = Enum.filter(prod_rules, &(&1.status == :dev))
prod_hard_fails = Enum.filter(prod_rules, &(&1.status == :fail))
prod_incomplete = Enum.filter(prod_rules, &(&1.status == :incomplete))

prod_critical_count =
  Enum.count(prod_raised, fn row ->
    item = Map.get(prod_matrix, row.dev_key)
    item && item.class == :critical
  end)

# =============================================================================
# RENDER — 5-column rows, badge triplets, standalone summary() cards
# Incomplete / deviation rows get an inline edit form in Actions/Next Steps.
# =============================================================================
prod_form_catalog = %{
  application: application_overview_encoded,
  applicants: create_sole_prop_encoded,
  kyc: sole_prop_kyc_info_encoded,
  credit: sole_prop_credit_info_encoded,
  existing_loans: sole_prop_existing_loans_encoded,
  banking: sole_prop_bank_info_encoded,
  loan: loan_requirement_info_encoded,
  business: sole_prop_business_info_encoded,
  verification: sole_prop_verification_encoded,
  sanction: sanction_details_encoded,
  deviation: pre_sanction_deviation_raising_encoded
}

prod_badge = fn
  :pass -> badge_pass
  :dev -> badge_dev
  :fail -> badge_fail
  :incomplete -> badge_incomplete
  :na -> ["badge-info", "N/A"]
end

prod_action_cell = fn row ->
  case Map.get(row, :form_key) do
    nil ->
      prod_display_text.(row.action)

    form_key ->
      case Map.get(prod_form_catalog, form_key) do
        nil ->
          prod_display_text.(row.action)

        encoded ->
          # Keep button label short (btn-xs). Long labels render as a blank black button.
          label = prod_form_button.(form_key)
          ["form", label, encoded]
      end
  end
end

prod_5col = fn row ->
  [
    prod_display_text.(row.name),
    prod_display_text.(row.result),
    prod_badge.(row.status),
    prod_action_cell.(row),
    prod_policy
  ]
end
prod_rows_for = fn section -> prod_bre_rules |> Enum.filter(&(&1.section == section)) |> Enum.map(prod_5col) end

prod_abb_kv = [
  ["Key", "Value"],
  ["Monthly breakdown rows", to_string(length(prod_month_abbs))],
  ["ABB", prod_inr.(prod_abb)],
  ["Eligible EMIs ending within 6 months", prod_inr.(prod_addback)],
  ["Adjusted ABB", prod_inr.(prod_adjusted_abb)]
]

prod_churn_kv = [
  ["Key", "Value"],
  ["Eligible business credits (annualised)", prod_inr.(prod_annual_credits)],
  ["Credit months used", to_string(prod_credit_months)],
  ["Policy turnover", prod_inr.(prod_policy_turnover)],
  ["Churn", prod_pct.(prod_formulas.churn_pct.(prod_annual_credits, prod_policy_turnover))],
  ["Floor", if(is_number(prod_rs.churn_floor), do: "#{round(prod_rs.churn_floor)}%", else: "latest-3M vs prior-3M trend")],
  ["Latest 3M / prior 3M credits", "#{prod_inr.(prod_latest3_credits)} / #{prod_inr.(prod_prior3_credits)}"]
]

prod_foir_kv = [
  ["Key", "Value"],
  ["Assessed monthly income", prod_inr.(prod_assessed_monthly_income)],
  ["Included obligations", prod_inr.(prod_obligations)],
  ["Proposed EMI", prod_inr.(prod_proposed_emi)],
  ["FOIR", prod_pct.(prod_foir)],
  ["Ceiling", "#{fmt.(prod_foir_cap)}%"],
  ["Industry Margin % (resolved)", if(is_number(prod_margin), do: "#{fmt.(prod_margin)}%", else: "-")],
  ["Industry Group", if(prod_industry_group in [nil, ""], do: "-", else: to_string(prod_industry_group))]
]

prod_dscr_kv = [
  ["Key", "Value"],
  ["PAT (audited #{prod_audited_fy})", prod_inr.(prod_pat)],
  ["Depreciation and amortisation (combined)", prod_inr.(prod_dep_amort)],
  ["Interest expense", prod_inr.(prod_interest)],
  ["60% of promoter/director salary", prod_inr.(if(is_number(prod_promoter_salary), do: 0.6 * prod_promoter_salary, else: nil))],
  ["Cash accrual", prod_inr.(prod_cash_accrual)],
  ["Debt service (annual)", prod_inr.(prod_debt_service)],
  ["DSCR", if(is_number(prod_dscr), do: fmt.(prod_dscr), else: "Not computed")]
]

prod_abb_emi_kv = [
  ["Key", "Value"],
  ["Adjusted ABB", prod_inr.(prod_adjusted_abb)],
  ["Proposed EMI", prod_inr.(prod_proposed_emi)],
  ["Actual ABB/EMI", if(is_number(prod_abb_emi), do: "#{fmt.(prod_abb_emi)}x", else: "Not computed")],
  ["Required ABB/EMI", if(is_number(prod_required_abb_emi), do: "#{fmt.(prod_required_abb_emi)}x", else: "Not captured")]
]

prod_eligible_kv = [
  ["Key", "Value"],
  ["Pass 1 — requested amount", prod_inr.(prod_app_amount)],
  ["Caps required by #{to_string(prod_program)}", prod_required_caps |> Enum.map(&to_string/1) |> Enum.join(", ")],
  ["FOIR EMI cap", prod_inr.(prod_caps.foir)],
  ["ABB EMI cap", prod_inr.(prod_caps.abb)],
  ["DSCR EMI cap", prod_inr.(prod_caps.dscr)],
  ["Missing required caps", if(prod_missing_caps == [], do: "None", else: prod_missing_caps |> Enum.map(&to_string/1) |> Enum.join(", "))],
  ["Binding constraint", prod_binding],
  ["Programme band cap", prod_inr.(prod_band_cap)],
  ["Pass 2 — eligible amount", prod_inr.(prod_eligible_amount)]
]

prod_action_rows = %{
  demographics: eligibility_assessment_action_rows,
  business: kyc_assessment_action_rows,
  bureau: bureau_assessment_action_rows,
  banking: banking_assessment_action_rows,
  income: banking_assessment_action_rows,
  loan: loan_requirement_assessment_action_rows,
  predisbursement: loan_requirement_assessment_action_rows
}
|> Enum.into(%{}, fn {section_key, rows} ->
  {section_key, Enum.map(rows, fn row -> List.replace_at(row, 4, prod_policy) end)}
end)

prod_rendered_info = bre_base_info

prod_rendered_info =
  Enum.reduce(prod_sections_order, prod_rendered_info, fn section_name, acc ->
    section_key = Map.fetch!(prod_section_key, section_name)
    section_rules = Enum.filter(prod_bre_rules, &(&1.section == section_key))
    # Only show section footer edit forms when something still needs action.
    needs_action? =
      Enum.any?(section_rules, fn row -> row.status in [:incomplete, :dev, :fail] end)

    footer_rows = if needs_action?, do: Map.get(prod_action_rows, section_key, []), else: []
    rows = Enum.map(section_rules, prod_5col) ++ footer_rows

    calc_cards =
      case section_name do
        "Banking & Financials" -> [{"ABB CALCULATION", prod_abb_kv}, {"CHURN CALCULATION", prod_churn_kv}]
        "Income and Eligibility" -> [{"FOIR CALCULATION", prod_foir_kv}, {"DSCR CALCULATION", prod_dscr_kv}, {"ABB/EMI CALCULATION", prod_abb_emi_kv}]
        "Loan Structure" -> [{"ELIGIBLE AMOUNT", prod_eligible_kv}]
        _ -> []
      end

    # Skip BRE-empty sections after ORE rows are relocated (e.g. Pre-disbursement).
    if rows == [] and calc_cards == [] do
      acc
    else
      acc = summary(acc, String.upcase(section_name), :table, [summary_title | rows])
      Enum.reduce(calc_cards, acc, fn {title, calc_rows}, acc2 -> summary(acc2, title, :table, calc_rows) end)
    end
  end)

prod_dev_rows = Enum.map(prod_raised, prod_5col)

prod_critical_row =
  if prod_critical_count <= 4,
    do: ["Critical deviations", "#{prod_critical_count} of 4 at L1", badge_pass, "None", prod_policy],
    else: ["Critical deviations", "#{prod_critical_count} of 4 at L1", badge_fail, prod_dev_action.("24", "The proposal carries more than 4 critical deviations"), prod_policy]

prod_rendered_info =
  summary(prod_rendered_info, "TRIGGERED DEVIATIONS", :table, [summary_title | prod_dev_rows ++ [prod_critical_row]])

prod_rendered_info =
  summary(prod_rendered_info, "OPERATIONAL READINESS (ORE)", :table, [summary_title | Enum.map(prod_ore_rules, prod_5col)])

# Reviewer-facing visual summary. Keep the exact rule rows above as the source
# of truth, then add compact metrics and charts for faster triage in Insights.
prod_status_counts = Enum.frequencies_by(prod_bre_rules, & &1.status)

prod_status_chart_rows =
  [
    ["Status", "Count"],
    ["Pass", Map.get(prod_status_counts, :pass, 0)],
    ["Incomplete", Map.get(prod_status_counts, :incomplete, 0)],
    ["Failed", Map.get(prod_status_counts, :fail, 0)],
    ["Deviation", Map.get(prod_status_counts, :dev, 0)]
  ]
  |> Enum.reject(fn [label, count] -> label != "Status" and count == 0 end)

prod_section_chart_rows =
  prod_sections_order
  |> Enum.map(fn section_name ->
    section_key = Map.fetch!(prod_section_key, section_name)
    [section_name, Enum.count(prod_bre_rules, &(&1.section == section_key))]
  end)
  |> Enum.reject(fn [_section, count] -> count == 0 end)

prod_scorecard_rows = [
  ["Metric", "Count"],
  ["Total BRE rules", length(prod_bre_rules)],
  ["Pass", Map.get(prod_status_counts, :pass, 0)],
  ["Incomplete", Map.get(prod_status_counts, :incomplete, 0)],
  ["Failed", Map.get(prod_status_counts, :fail, 0)],
  ["Deviations", Map.get(prod_status_counts, :dev, 0)]
]

prod_rendered_info =
  prod_rendered_info
  |> summary("BRE STATUS SCORECARD", :table, prod_scorecard_rows)
  |> summary("BRE status mix", :visualization, donut_chart("BRE status mix", prod_status_chart_rows))
  |> summary("Checks by BRE section", :visualization, horizontal_bar_chart("Checks by BRE section", [["Section", "Checks"] | prod_section_chart_rows]))

prod_rendered_info =
  if prod_hard_fails == [] and prod_incomplete == [],
    do: check(prod_rendered_info, "UBL — Eligibility", :passed),
    else: check(prod_rendered_info, "UBL — Eligibility", :failed)

info = prod_rendered_info

# ---- final cleanup (verbatim from reference) --------------------------------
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
      Enum.reduce(value, %{}, fn {k, v}, acc -> Map.put(acc, k, cleanup_fn.(cleanup_fn, v)) end)

    true ->
      value
  end
end

info = final_cleanup.(final_cleanup, info)

info
