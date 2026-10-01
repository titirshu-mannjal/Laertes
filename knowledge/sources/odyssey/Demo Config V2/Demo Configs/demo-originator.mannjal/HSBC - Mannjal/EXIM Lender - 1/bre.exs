unified_bank_account_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_bank_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:bank_name, :account_holder_name, :account_number, :account_type, :branch_name, :ifsc_code, :account_age, :repayment_account, :comments_on_banking, :repayment_account],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Repayment Account"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    company_bank_account_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:bank_name, :account_number, :account_holder_name, :account_type],
        message: "This field is required!"
      )
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    partnership_firm_bank_account_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:bank_name, :account_number, :account_holder_name, :account_type],
        message: "This field is required!"
      )
    end

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "—"
        "" -> "—"
        other -> to_string(other)
      end
    end

    # Company Bank Account Tabs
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
            %{} = record -> [record]
            _ -> []
          end

        cond do
          financial_info_id in [nil, ""] -> []
          true ->
            table_form =
              [
                "table_form",
                %{
                  title: "Bank Accounts",
                  records: bank_accounts,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Bank Name", render: fn record ->
                        Map.get(record, :bank_name) ||
                          Map.get(record, "bank_name") ||
                          "—"
                      end},
                    %{label: "Account Number", render: fn record ->
                        Map.get(record, :account_number) ||
                          Map.get(record, "account_number") ||
                          "—"
                      end},
                    %{label: "Account Type", render: fn record ->
                        Map.get(record, :account_type) ||
                          Map.get(record, "account_type") ||
                          "—"
                      end},
                    %{label: "Repayment Account", render: fn record ->
                        value = Map.get(record, :repayment_account) || Map.get(record, "repayment_account")
                        cond do
                          value in [true, "true", "True"] -> "Yes"
                          value in [false, "false", "False"] -> "No"
                          true -> "—"
                        end
                      end},
                    AttachmentHelpers.column("company_bank_accounts")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.Company.CompanyBankAccountLive.FormComponent,
                      inner_id: "company-bank-account-" <> to_string(company_id || :new),
                      layout_key: "company_bank_accounts",
                      module_assigns: %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        company_financial_info_id: financial_info_id,
                        udv: company_bank_account_udv
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          udv: company_bank_account_udv
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_bank_account: record,
                          udv: company_bank_account_udv
                        }
                      }
                    end
                  }
                }
              ]

            [[
              "company-bank-account-" <> to_string(company_id || :new),
              ["text", company_name],
              [
                "multi",
                [
                  ["text", "Manage bank accounts for this company.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]
            ]]
        end
      end)
      |> case do
        [] ->
          [[
            "no-companies-bank-account",
            ["text", "No Financial Information"],
            ["text", "Create company financial information before adding bank accounts."]
          ]]

        data ->
          data
      end

    # Sole Proprietorship Bank Account Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)

        financial_info =
          case Map.get(sp, :sole_proprietorship_financial_info) do
            list when is_list(list) -> List.first(list)
            %{} = info -> info
            _ -> nil
          end

        financial_info_id = financial_info && (Map.get(financial_info, :id) || Map.get(financial_info, "id"))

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
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Bank", render: fn record ->
                    Map.get(record, :bank_name) ||
                      Map.get(record, "bank_name") ||
                      "-"
                  end},
                %{label: "Account Number", render: fn record ->
                    Map.get(record, :account_number) ||
                      Map.get(record, "account_number") ||
                      "-"
                  end},
                %{label: "Type", render: fn record ->
                    Map.get(record, :account_type) ||
                      Map.get(record, "account_type") ||
                      "-"
                  end},
                %{label: "Repayment?", render: fn record ->
                    value = Map.get(record, :repayment_account) || Map.get(record, "repayment_account")
                    cond do
                      value in [true, "true", "True"] -> "Yes"
                      value in [false, "false", "False"] -> "No"
                      true -> "—"
                    end
                  end},
                AttachmentHelpers.column("sole_proprietorship_bank_accounts")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.FormComponent,
                  inner_id: "bank-account-" <> tab_id,
                  layout_key: "sole_proprietorship_bank_accounts",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                    sole_proprietorship_financial_info_id: financial_info_id,
                    udv: sole_prop_bank_info_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      sole_proprietorship_financial_info_id: financial_info_id,
                      udv: sole_prop_bank_info_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      sole_proprietorship_financial_info_id: financial_info_id,
                      sole_proprietorship_bank_account: record,
                      udv: sole_prop_bank_info_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "bank-accounts-" <> tab_id,
          ["text", Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"],
          [
            "multi",
            [
              ["text", "Review and manage bank account details for this sole proprietorship.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-bank-account",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding banking information."]
          ]]

        data ->
          data
      end

    # Partnership Firm Bank Account Tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id")
        pf_name =
          Map.get(pf, :name) ||
            Map.get(pf, "name") ||
            "Partnership Firm"

        financial_info =
          Map.get(pf, :partnership_firm_financial_info) ||
            Map.get(pf, "partnership_firm_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        bank_accounts =
          financial_info
          |> Map.get(:partnership_firm_bank_accounts) ||
            Map.get(financial_info, "partnership_firm_bank_accounts") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        cond do
          financial_info_id in [nil, ""] -> []
          true ->
            table_form =
              [
                "table_form",
                %{
                  title: "Bank Accounts",
                  records: bank_accounts,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Bank Name", render: fn record ->
                        Map.get(record, :bank_name) ||
                          Map.get(record, "bank_name") ||
                          "—"
                      end},
                    %{label: "Account Number", render: fn record ->
                        Map.get(record, :account_number) ||
                          Map.get(record, "account_number") ||
                          "—"
                      end},
                    %{label: "Account Type", render: fn record ->
                        Map.get(record, :account_type) ||
                          Map.get(record, "account_type") ||
                          "—"
                      end},
                    %{label: "Repayment Account", render: fn record ->
                        value = Map.get(record, :repayment_account) || Map.get(record, "repayment_account")
                        cond do
                          value in [true, "true", "True"] -> "Yes"
                          value in [false, "false", "False"] -> "No"
                          true -> "—"
                        end
                      end},
                    AttachmentHelpers.column("partnership_firm_bank_accounts")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.PartnershipFirm.PartnershipFirmBankAccountLive.FormComponent,
                      inner_id: "partnership-firm-bank-account-" <> to_string(pf_id || :new),
                      layout_key: "partnership_firm_bank_accounts",
                      module_assigns: %{
                        application_id: app_id,
                        partnership_firm_id: pf_id,
                        partnership_firm_name: pf_name,
                        partnership_firm_financial_info_id: financial_info_id,
                        udv: partnership_firm_bank_account_udv
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          partnership_firm_id: pf_id,
                          partnership_firm_name: pf_name,
                          partnership_firm_financial_info_id: financial_info_id,
                          udv: partnership_firm_bank_account_udv
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          application_id: app_id,
                          partnership_firm_id: pf_id,
                          partnership_firm_name: pf_name,
                          partnership_firm_financial_info_id: financial_info_id,
                          partnership_firm_bank_account: record,
                          udv: partnership_firm_bank_account_udv
                        }
                      }
                    end
                  }
                }
              ]

            [[
              "partnership-firm-bank-account-" <> to_string(pf_id || :new),
              ["text", pf_name],
              [
                "multi",
                [
                  ["text", "Manage bank accounts for this partnership firm.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]
            ]]
        end
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-bank-account",
            ["text", "No Financial Information"],
            ["text", "Create partnership firm financial information before adding bank accounts."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-bank-account-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-bank-account-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-bank-account-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-bank-account", ["text", "Bank Accounts"], ["tabs", tab_groups]]]
  end
end

unified_bank_account_action_encoded = unified_bank_account_action_ast |> Macro.to_string() |> Base.encode64()

unified_kyc_info_action_ast = quote do
  alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
  alias DashWeb.Utils.Layout, as: LayoutUtils
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_kyc_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:document_type, :document_uid, :verification_status],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Self Attested*", "Document Uploaded*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    company_kyc_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:document_type, :document_uid, :issued_by, :verification_status],
        message: "This field is required!"
      )
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    partnership_firm_kyc_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:document_type, :document_uid, :issued_by, :verification_status],
        message: "This field is required!"
      )
    end

    # Company KYC tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)

        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        kyc_info =
          Map.get(company, :company_kyc_info) ||
            Map.get(company, "company_kyc_info") ||
            []

        kyc_records =
          cond do
            is_list(kyc_info) -> kyc_info
            is_map(kyc_info) -> [kyc_info]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "KYC Information",
              records: kyc_records,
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
                %{label: "Document Type", render: fn record ->
                    Map.get(record, :document_type) ||
                      Map.get(record, "document_type") ||
                      "—"
                  end},
                %{label: "Document UID", render: fn record ->
                    Map.get(record, :document_uid_v1) ||
                      Map.get(record, "document_uid_v1") ||
                      Map.get(record, :document_uid) ||
                      Map.get(record, "document_uid") ||
                      "—"
                  end},
                %{label: "Verification Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      "—"
                  end},
                AttachmentHelpers.column("company_kyc_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.KycInfoLive.FormComponent,
                  inner_id: "company-kyc-info-" <> tab_id,
                  layout_key: "company_kyc_info",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name,
                    udv: company_kyc_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      udv: company_kyc_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      kyc_info: record,
                      udv: company_kyc_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "company-kyc-info-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "Track KYB/KYC documents, statuses, and renewals.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies-kyc",
            ["text", "No Companies"],
            ["text", "Create a company before adding KYC information."]
          ]]

        data ->
          data
      end

    # Sole prop KYC tabs (with full validation logic)
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = sp.id || :new
        tab_id = to_string(sp_id)

        kyc_entries = Map.get(sp, :sole_proprietorship_kyc_info, []) || []

        # Get applicant_type to conditionally show BKYC and Ownership Proof
        applicant_type = Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")
        is_applicant = applicant_type == "Applicant"

        # Check for PAN first
        # From master_schema.json: exact value is "PAN"
        pan_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(["PAN"], to_string(type))
          end)

        # If no PAN, check for Form 60 (declaration that they don't have PAN)
        # From master_schema.json: "Form60" (primary), "Form 60" (alias)
        form_60_aliases = ["Form60", "Form 60"]
        form_60_record =
          if pan_record do
            nil
          else
            Enum.find(kyc_entries, fn entry ->
              type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
              type && Enum.member?(form_60_aliases, to_string(type))
            end)
          end

        # If Form 60 exists, check for actual KYC documents (Voter ID, Driving License, etc.)
        # Note: Aadhaar is NOT included here as it's checked separately as a required document
        # From master_schema.json: exact values are "Voter ID", "Driving License", "Ration Card"
        kyc_document_aliases = [
          "Voter ID",
          "Driving License",
          "Ration Card"
        ]

        kyc_document_record =
          if pan_record || is_nil(form_60_record) do
            nil
          else
            # First, find all valid KYC documents (excluding Aadhaar)
            valid_kyc_docs =
              Enum.filter(kyc_entries, fn entry ->
                type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
                if type do
                  type_str = to_string(type)
                  # Explicitly exclude Aadhaar - it's checked separately as a required document
                  is_not_aadhaar = type_str != "Aadhar"
                  # Check if it matches any allowed KYC document (exact match)
                  is_valid_kyc = Enum.member?(kyc_document_aliases, type_str)
                  # Must be in allowed KYC document list AND not be Aadhaar
                  is_not_aadhaar && is_valid_kyc
                else
                  false
                end
              end)

            # Prioritize documents with attachments
            with_attachments =
              Enum.find(valid_kyc_docs, fn entry ->
                attachments = Map.get(entry, :attachments) || Map.get(entry, "attachments")
                cond do
                  is_map(attachments) -> map_size(attachments) > 0
                  is_list(attachments) -> length(attachments) > 0
                  attachments in [nil, "", %{}] -> false
                  true -> true
                end
              end)

            # If found one with attachments, use it; otherwise use first valid one
            with_attachments || List.first(valid_kyc_docs)
          end

        # PAN is satisfied if:
        # 1. PAN exists, OR
        # 2. Form 60 exists AND a KYC document exists WITH attachments
        kyc_doc_has_attachments =
          if kyc_document_record do
            attachments = Map.get(kyc_document_record, :attachments) || Map.get(kyc_document_record, "attachments")
            cond do
              is_map(attachments) -> map_size(attachments) > 0
              is_list(attachments) -> length(attachments) > 0
              attachments in [nil, "", %{}] -> false
              true -> true
            end
          else
            false
          end

        pan_satisfied = !is_nil(pan_record) || (!is_nil(form_60_record) && !is_nil(kyc_document_record) && kyc_doc_has_attachments)

        # For display and attachment checking:
        # - Use PAN if exists
        # - If Form 60 path, prioritize KYC document's attachments (more important than Form 60 itself)
        pan_display_record =
          cond do
            !is_nil(pan_record) -> pan_record
            !is_nil(kyc_document_record) -> kyc_document_record  # Prioritize KYC doc attachments
            !is_nil(form_60_record) -> form_60_record
            true -> nil
          end

        # Build display label
        # Use exact values from master_schema.json for display
        pan_display_label =
          cond do
            pan_record -> "PAN"
            form_60_record && kyc_document_record ->
              kyc_type = Map.get(kyc_document_record, :document_type) || Map.get(kyc_document_record, "document_type")
              kyc_label = to_string(kyc_type)  # Use exact value from schema
              "PAN (Form 60 + #{kyc_label})"
            form_60_record && is_nil(kyc_document_record) ->
              "PAN (Form 60 - Missing KYC)"
            true -> "PAN"
          end

        # Check for BKYC - Udhyam is mandatory
        # From master_schema.json: exact value is "Udhyam"
        udhyam_aliases = ["Udyam", "Udhyam"]
        udhyam_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(udhyam_aliases, to_string(type))
          end)

        # Check for BKYC - CPV is mandatory (along with Udhyam)
        # Note: CPV is not in master_schema.json, keeping minimal alias for backward compatibility
        cpv_aliases = ["CPV", "Customer Proof Verification"]
        cpv_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(cpv_aliases, to_string(type))
          end)

        # Check for Ownership Proof documents
        # From master_schema.json: exact values are "Electricity Bill", "Telephone Bill", "Water Bill",
        # "Broadband Bill", "Gas Bill", "Certificate from governing body"
        ownership_proof_aliases = [
          "Ownership Proof",
          "Electricity Bill",
          "Telephone Bill",
          "Water Bill",
          "Broadband Bill",
          "Gas Bill",
          "Certificate from governing body"
        ]

        ownership_proof_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(ownership_proof_aliases, to_string(type))
          end)

        # Check for Photo documents
        # From master_schema.json: exact value is "Photo"
        photo_aliases = ["Photo"]

        photo_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(photo_aliases, to_string(type))
          end)

        # Standard document checks (Aadhaar, BKYC/Udhyam, Ownership Proof, etc.)
        # BKYC and Ownership Proof only for Applicants, not Co-Applicants
        # From master_schema.json: "PAN" (exact), "Aadhar" (exact), "Photo" (exact)
        base_documents = [
          {pan_display_label, ["PAN"], pan_satisfied, pan_display_record},
          {"Aadhaar", ["Aadhar"], nil, nil},
          {"Photo", ["Photo"], nil, photo_record}
        ]

        # BKYC requires both Udhyam AND CPV
        bkyc_satisfied = !is_nil(udhyam_record) && !is_nil(cpv_record)

        # Check attachments for both BKYC documents
        udhyam_attachments = case udhyam_record do
          nil -> nil
          rec -> Map.get(rec, :attachments) || Map.get(rec, "attachments")
        end

        cpv_attachments = case cpv_record do
          nil -> nil
          rec -> Map.get(rec, :attachments) || Map.get(rec, "attachments")
        end

        udhyam_attachments_present = cond do
          is_map(udhyam_attachments) -> map_size(udhyam_attachments) > 0
          is_list(udhyam_attachments) -> length(udhyam_attachments) > 0
          udhyam_attachments in [nil, "", %{}] -> false
          true -> true
        end

        cpv_attachments_present = cond do
          is_map(cpv_attachments) -> map_size(cpv_attachments) > 0
          is_list(cpv_attachments) -> length(cpv_attachments) > 0
          cpv_attachments in [nil, "", %{}] -> false
          true -> true
        end

        bkyc_attachments_present = udhyam_attachments_present && cpv_attachments_present

        applicant_only_documents =
          if is_applicant do
            [
              {"BKYC (Udyam + CPV)", udhyam_aliases ++ cpv_aliases, bkyc_satisfied, {udhyam_record, cpv_record}},
              {"Ownership Proof", ownership_proof_aliases, nil, ownership_proof_record}
            ]
          else
            []
          end

        document_statuses =
          (base_documents ++ applicant_only_documents)
          |> Enum.map(fn {doc_label, aliases, satisfied_status, override_record} ->
            # Handle BKYC special case where override_record is a tuple {udhyam_record, cpv_record}
            {record, attachments_present_from_override} =
              case override_record do
                {udhyam_rec, cpv_rec} when is_tuple(override_record) ->
                  # This is BKYC - both records must exist
                  {override_record, bkyc_attachments_present}
                nil ->
                  # Use exact matching from master_schema.json
                  found_record = Enum.find(kyc_entries, fn entry ->
                    type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
                    type && Enum.member?(aliases, to_string(type))
                  end)
                  {found_record, nil}
                rec when not is_nil(rec) ->
                  {rec, nil}
                _ ->
                  {nil, nil}
              end

            # Use satisfied_status if provided, otherwise check record
            is_present =
              if satisfied_status != nil do
                satisfied_status
              else
                case record do
                  {udhyam_rec, cpv_rec} when is_tuple(record) ->
                    # BKYC: both must be present
                    !is_nil(udhyam_rec) && !is_nil(cpv_rec)
                  _ ->
                    !is_nil(record)
                end
              end

            attachments =
              if attachments_present_from_override != nil do
                # Use pre-computed attachment status for BKYC
                attachments_present_from_override
              else
                case record do
                  {udhyam_rec, cpv_rec} when is_tuple(record) ->
                    # BKYC: check attachments for both
                    udhyam_att = case udhyam_rec do
                      nil -> nil
                      r -> Map.get(r, :attachments) || Map.get(r, "attachments")
                    end
                    cpv_att = case cpv_rec do
                      nil -> nil
                      r -> Map.get(r, :attachments) || Map.get(r, "attachments")
                    end
                    udhyam_has_att = cond do
                      is_map(udhyam_att) -> map_size(udhyam_att) > 0
                      is_list(udhyam_att) -> length(udhyam_att) > 0
                      udhyam_att in [nil, "", %{}] -> false
                      true -> true
                    end
                    cpv_has_att = cond do
                      is_map(cpv_att) -> map_size(cpv_att) > 0
                      is_list(cpv_att) -> length(cpv_att) > 0
                      cpv_att in [nil, "", %{}] -> false
                      true -> true
                    end
                    udhyam_has_att && cpv_has_att
                  nil -> false
                  rec ->
                    att = Map.get(rec, :attachments) || Map.get(rec, "attachments")
                    cond do
                      is_map(att) -> map_size(att) > 0
                      is_list(att) -> length(att) > 0
                      att in [nil, "", %{}] -> false
                      true -> true
                    end
                end
              end

            attachments_present = if is_boolean(attachments), do: attachments, else: false

            # Extract Self Attested from UDF
            self_attested_value = case record do
              {udhyam_rec, cpv_rec} when is_tuple(record) ->
                # BKYC: check both records, prefer udhyam if available
                udhyam_udfd = case udhyam_rec do
                  nil -> %{}
                  r -> Map.get(r, :udfd) || Map.get(r, "udfd") || %{}
                end
                cpv_udfd = case cpv_rec do
                  nil -> %{}
                  r -> Map.get(r, :udfd) || Map.get(r, "udfd") || %{}
                end
                # Get from udhyam first, then cpv, then default to "-"
                Map.get(udhyam_udfd, "Self Attested") ||
                Map.get(cpv_udfd, "Self Attested") ||
                "-"
              nil -> "-"
              rec ->
                udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                Map.get(udfd, "Self Attested") || "-"
            end

            present_icon = if is_present, do: "✅", else: "❌"
            attachments_icon = if attachments_present, do: "✅", else: "❌"
            self_attested_display = if self_attested_value in ["Yes", "No"], do: self_attested_value, else: "-"

            {doc_label, present_icon, attachments_icon, self_attested_display}
          end)

        validation_table_rows =
          Enum.map(document_statuses, fn {doc_type, present_icon, attachments_icon, self_attested} ->
            [
              ["text", doc_type],
              ["text", present_icon],
              ["text", attachments_icon],
              ["text", self_attested]
            ]
          end)

        validation_table =
          [
            "table",
            [
              "Document Validation Checklist",
              [
                [
                  ["text", "Document/Proof"],
                  ["text", "Available"],
                  ["text", "Attachments"],
                  ["text", "Self Attested"]
                ] | validation_table_rows
              ]
            ],
            [class: "rounded-lg border border-gray-200 bg-white w-full max-w-sm"]
          ]

        # Check if Aadhaar exists
        # From master_schema.json: exact value is "Aadhar"
        aadhaar_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(["Aadhar"], to_string(type))
          end)

        # Check if there's a valid KYC document but Form 60 is missing (for warning message)
        valid_kyc_without_form60 =
          if is_nil(form_60_record) && is_nil(pan_record) && !is_nil(aadhaar_record) do
            # Check if any valid KYC document exists (using exact values from master_schema.json)
            Enum.find(kyc_entries, fn entry ->
              type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
              if type do
                type_str = to_string(type)
                # Explicitly exclude Aadhaar - it's checked separately
                is_not_aadhaar = type_str != "Aadhar"
                # Check if it matches any allowed KYC document (exact match)
                is_valid_kyc = Enum.member?(kyc_document_aliases, type_str)
                is_not_aadhaar && is_valid_kyc
              else
                false
              end
            end)
          else
            nil
          end

        quick_check_items =
          Enum.map(document_statuses, fn {doc_type, present_icon, attachments_icon, _self_attested_display} ->
            status_text =
              case present_icon do
                "✅" -> "Document captured"
                _ -> "Document pending"
              end

            attachment_text =
              case attachments_icon do
                "✅" -> "Attachments uploaded"
                _ -> "Attachments pending"
              end

            [
              ["text", doc_type],
              ["text", "#{present_icon} #{status_text} • #{attachments_icon} #{attachment_text}"]
            ]
          end)

        # Add informational message about core KYC documents
        # BKYC message only for Applicants
        info_message =
          if is_applicant do
            [
              [
                ["text", "ℹ️ Aadhaar & PAN are mandatory KYC documents & Udyam + CPV are mandatory BKYC documents", [class: "text-xs text-blue-600 font-medium mb-2"]],
                ["text", ""]
              ]
            ]
          else
            [
              [
                ["text", "ℹ️ Aadhaar & PAN are mandatory KYC documents", [class: "text-xs text-blue-600 font-medium mb-2"]],
                ["text", ""]
              ]
            ]
          end

        # Add warning if Form 60 is needed
        warning_message =
          if valid_kyc_without_form60 do
            kyc_type = Map.get(valid_kyc_without_form60, :document_type) || Map.get(valid_kyc_without_form60, "document_type")
            kyc_type_str = String.downcase(to_string(kyc_type))
            kyc_label =
              cond do
                String.contains?(kyc_type_str, "voter") -> "Voter ID"
                String.contains?(kyc_type_str, "driving") || String.contains?(kyc_type_str, "dl") -> "Driving License"
                String.contains?(kyc_type_str, "ration") -> "Ration Card"
                true -> String.replace(to_string(kyc_type), "_", " ") |> String.split() |> Enum.map(&String.capitalize/1) |> Enum.join(" ")
              end
            [
              [
                ["text", "⚠️ Form 60 is needed along with #{kyc_label} to consider it as alternative for PAN", [class: "text-xs text-orange-600 font-medium mb-2"]],
                ["text", ""]
              ]
            ]
          else
            []
          end

        # Combine items with info and warning messages
        all_quick_check_items = info_message ++ warning_message ++ quick_check_items

        quick_check_list =
          [
            "list",
            ["Quick Checklist", all_quick_check_items],
            [class: "rounded-lg border border-gray-200 bg-white"]
          ]

        validation_layout =
          [
            "layout",
            [nil,
             [
               ["column", "Document Validation", [validation_table]],
               ["column", "Quick Checklist", [quick_check_list]]
             ]
            ],
            [class: "grid gap-4 md:grid-cols-2"]
          ]

        table_form =
          [
            "table_form",
            %{
              title: "KYC Records",
              records: kyc_entries,
              row_id: &(&1.id),
              columns: [
                %{label: "Document", render: fn record -> record.document_type || "-" end},
                %{label: "Status", render: fn record -> record.verification_status || "-" end},
                %{label: "Document UID", render: fn record -> record.document_uid || "-" end},
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_kyc_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.KycInfoLive.FormComponent,
                  inner_id: "kyc-" <> tab_id,
                  layout_key: "sole_proprietorship_kyc_info",
                  module_assigns: %{
                    sole_proprietorship_id: sp.id,
                    sole_proprietorship_name: sp.name,
                    udv: sole_prop_kyc_udv
                  }
                ],
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: sp.id,
                      sole_proprietorship_name: sp.name,
                      kyc_info: record,
                      udv: sole_prop_kyc_udv
                    }
                  }
                end
              }
            }
          ]

        [
          tab_id,
          ["text", (sp.name <> " (" <> sp.applicant_type <> ")") || "Sole Proprietor"],
          [
            "multi",
            [
              ["text", "Review KYC & BKYC proofs and ensure attachments are captured before proceeding.", [class: "text-xs text-gray-500 pb-2"]],
              validation_layout,
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-kyc",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding KYC information."]
          ]]

        data ->
          data
      end

    # Partnership firm KYC tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id") || :new
        tab_id = to_string(pf_id)

        kyc_entries = Map.get(pf, :partnership_firm_kyc_info, []) || []

        table_form =
          [
            "table_form",
            %{
              title: "KYC Information",
              records: kyc_entries,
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
                %{label: "Document Type", render: fn record ->
                    Map.get(record, :document_type) ||
                      Map.get(record, "document_type") ||
                      "—"
                  end},
                %{label: "Document UID", render: fn record ->
                    Map.get(record, :document_uid) ||
                      Map.get(record, "document_uid") ||
                      "—"
                  end},
                %{label: "Verification Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      "—"
                  end},
                AttachmentHelpers.column("partnership_firm_kyc_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.KycInfoLive.FormComponent,
                  inner_id: "partnership-firm-kyc-info-" <> tab_id,
                  layout_key: "partnership_firm_kyc_info",
                  module_assigns: %{
                    application_id: app_id,
                    partnership_firm_id: pf_id,
                    partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                    udv: partnership_firm_kyc_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                      udv: partnership_firm_kyc_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                      kyc_info: record,
                      udv: partnership_firm_kyc_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "partnership-firm-kyc-info-" <> tab_id,
          ["text", Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"],
          [
            "multi",
            [
              ["text", "Track KYC documents, statuses, and renewals.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-kyc",
            ["text", "No Partnership Firms"],
            ["text", "Create a partnership firm before adding KYC information."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-kyc-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-kyc-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-kyc-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-kyc-info", ["text", "KYC Information"], ["tabs", tab_groups]]]
  end
end

unified_kyc_info_action_encoded = unified_kyc_info_action_ast |> Macro.to_string() |> Base.encode64()

unified_credit_info_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_credit_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:credit_bureau, :credit_score, :scored_score_date],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Consent to share credit information", "Credit Info and Existing Loans Verified", "Credit History Remarks*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    company_credit_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:credit_bureau, :credit_score, :scored_score_date],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = [
          "Bureau Response*",
          "History*",
          "Write-off / DBT / LSS / settled OR Account is > 90 dpd*",
          "No of times Overdue > 30 dpd < 90 dpd over last 12m*",
          "No of times >0 DPD over last 6 months*",
          "Suite Filed (SF), Willful Default (WD) etc over 36 months*",
          "Overall Grid*",
          "Highest Sanction Limit*",
          "Bureau Score*",
          "Highest Sanctioned Limit Multiplier*",
          "Highest Sanction Limit * Highest Sanctioned Limit Multiplier*",
          "Verification Status*",
          "Verifier Remarks*"
        ]

        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    partnership_firm_credit_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:credit_bureau, :credit_score, :scored_score_date],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = [
          "Bureau Response*",
          "History*",
          "Write-off / DBT / LSS / settled OR Account is > 90 dpd*",
          "No of times Overdue > 30 dpd < 90 dpd over last 12m*",
          "No of times >0 DPD over last 6 months*",
          "Suite Filed (SF), Willful Default (WD) etc over 36 months*",
          "Overall Grid*",
          "Highest Sanction Limit*",
          "Bureau Score*",
          "Highest Sanctioned Limit Multiplier*",
          "Highest Sanction Limit * Highest Sanctioned Limit Multiplier*",
          "Verification Status*",
          "Verifier Remarks*"
        ]

        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    # Company credit info tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)

        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        credit_info =
          Map.get(company, :company_credit_info) ||
            Map.get(company, "company_credit_info") ||
            []

        credit_records =
          cond do
            is_list(credit_info) -> credit_info
            is_map(credit_info) -> [credit_info]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Credit Information",
              records: credit_records,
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
                %{label: "Credit Bureau", render: fn record ->
                    Map.get(record, :credit_bureau) ||
                      Map.get(record, "credit_bureau") ||
                      "—"
                  end},
                %{label: "Credit Score", render: fn record ->
                    value =
                      Map.get(record, :credit_score) ||
                        Map.get(record, "credit_score")

                    cond do
                      value in [nil, ""] -> "—"
                      true -> to_string(value)
                    end
                  end},
                %{label: "Score Date", render: fn record ->
                    case Map.get(record, :scored_score_date) || Map.get(record, "scored_score_date") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "—"
                      other -> to_string(other)
                    end
                  end},
                AttachmentHelpers.column("company_credit_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.CreditInfoLive.FormComponent,
                  inner_id: "company-credit-info-" <> tab_id,
                  layout_key: "company_credit_info",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name,
                    udv: company_credit_info_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      udv: company_credit_info_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      credit_info: record,
                      udv: company_credit_info_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "credit-info-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "Capture bureau pulls, consents, and scores for this company.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies-credit",
            ["text", "No Companies"],
            ["text", "Create a company before adding credit information."]
          ]]

        data ->
          data
      end

    # Sole prop credit info tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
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
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Bureau", render: fn record ->
                    Map.get(record, :credit_bureau) ||
                      Map.get(record, "credit_bureau") ||
                      "-"
                  end},
                %{label: "Score", render: fn record ->
                    Map.get(record, :credit_score) ||
                      Map.get(record, "credit_score") ||
                      "-"
                  end},
                %{label: "Score Date", render: fn record ->
                    case Map.get(record, :scored_score_date) || Map.get(record, "scored_score_date") do
                      nil -> "-"
                      %Date{} = date -> Date.to_iso8601(date)
                      other -> to_string(other)
                    end
                  end},
                %{label: "Consent", render: fn record ->
                    value = case Map.get(record, :udfd) do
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
                AttachmentHelpers.column("sole_proprietorship_credit_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.CreditInfoLive.FormComponent,
                  inner_id: "credit-info-" <> tab_id,
                  layout_key: "sole_proprietorship_credit_info",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                    udv: sole_prop_credit_info_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      udv: sole_prop_credit_info_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      credit_info: record,
                      udv: sole_prop_credit_info_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "credit-info-" <> tab_id,
          ["text", Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"],
          [
            "multi",
            [
              ["text", "Capture bureau pulls, scores, and consent history for this proprietor.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-credit",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding credit information."]
          ]]

        data ->
          data
      end

    # Partnership firm credit info tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id") || :new
        tab_id = to_string(pf_id)

        credit_info =
          Map.get(pf, :partnership_firm_credit_info) ||
            Map.get(pf, "partnership_firm_credit_info") ||
            []

        credit_records =
          cond do
            is_list(credit_info) -> credit_info
            is_map(credit_info) -> [credit_info]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Credit Information",
              records: credit_records,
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
                %{label: "Bureau", render: fn record ->
                    Map.get(record, :bureau) ||
                      Map.get(record, "bureau") ||
                      "—"
                  end},
                %{label: "Score", render: fn record ->
                    value =
                      Map.get(record, :score) ||
                        Map.get(record, "score")

                    cond do
                      value in [nil, ""] -> "—"
                      true -> to_string(value)
                    end
                  end},
                %{label: "Pull Date", render: fn record ->
                    case Map.get(record, :pull_date) || Map.get(record, "pull_date") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "—"
                      other -> to_string(other)
                    end
                  end},
                AttachmentHelpers.column("partnership_firm_credit_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.CreditInfoLive.FormComponent,
                  inner_id: "partnership-firm-credit-info-" <> tab_id,
                  layout_key: "partnership_firm_credit_info",
                  module_assigns: %{
                    application_id: app_id,
                    partnership_firm_id: pf_id,
                    partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                    udv: partnership_firm_credit_info_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                      udv: partnership_firm_credit_info_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                      credit_info: record,
                      udv: partnership_firm_credit_info_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "partnership-firm-credit-info-" <> tab_id,
          ["text", Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"],
          [
            "multi",
            [
              ["text", "Capture bureau pulls, scores, and consent history for this partnership firm.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-credit",
            ["text", "No Partnership Firms"],
            ["text", "Create a partnership firm before adding credit information."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-credit-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-credit-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-credit-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-credit-info", ["text", "Credit Information"], ["tabs", tab_groups]]]
  end
end

unified_credit_info_action_encoded = unified_credit_info_action_ast |> Macro.to_string() |> Base.encode64()
manage_invoices_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias Dash.Repo

    # :invoices is truthy when NotLoaded, so `|| []` is not enough — TableFormComponent calls Enum.map on records.
    invoices =
      case Map.get(application, :invoices) || Map.get(application, "invoices") do
        %Ecto.Association.NotLoaded{} -> []
        nil -> []
        list when is_list(list) and list != [] ->
          # Repayments are often not preloaded on this task; load them so limit math matches saved repayments.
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

    sanction_details_raw =
      case Map.get(application, :sanction_details) || Map.get(application, "sanction_details") do
        %Ecto.Association.NotLoaded{} -> nil
        nil -> nil
        other -> other
      end

    sanction_record =
      case sanction_details_raw do
        nil -> nil
        list when is_list(list) -> List.first(list)
        other -> other
      end

    loan_amount =
      Map.get(sanction_record || %{}, :loan_amount) || Map.get(sanction_record || %{}, "loan_amount")

    invoice_amount_minor = fn inv ->
      amt = Map.get(inv, :invoice_amount_taxable) || Map.get(inv, "invoice_amount_taxable")

      case amt do
        %Money{amount: a} -> a
        %{amount: a} when is_integer(a) -> a
        %{"amount" => a} when is_integer(a) -> a
        _ -> 0
      end
    end

    repayments_for_invoice = fn inv ->
      case Map.get(inv, :repayments) || Map.get(inv, "repayments") do
        %Ecto.Association.NotLoaded{} -> []
        nil -> []
        list when is_list(list) -> list
        _ -> []
      end
    end

    repayment_amount_minor = fn rep ->
      amt =
        Map.get(rep, :repayment_amount) ||
          Map.get(rep, "repayment_amount") ||
          Map.get(rep, :amount) ||
          Map.get(rep, "amount")

      case amt do
        %Money{amount: a} -> a
        %{amount: a} when is_integer(a) -> a
        %{"amount" => a} when is_integer(a) -> a
        %Decimal{} = d ->
          d |> Decimal.round(0) |> Decimal.to_integer()

        n when is_integer(n) ->
          n

        n when is_float(n) ->
          trunc(n)

        s when is_binary(s) ->
          case Decimal.parse(String.trim(s)) do
            {dec, _} -> dec |> Decimal.round(0) |> Decimal.to_integer()
            :error -> 0
          end

        _ ->
          0
      end
    end

    # Only rows that are not clearly draft/pending settlement (stale rows still inflate totals).
    repayment_counts_for_limit? = fn rep ->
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

    repayments_on_invoice_minor = fn inv ->
      repayments_for_invoice.(inv)
      |> Enum.filter(repayment_counts_for_limit?)
      |> Enum.reduce(0, fn rep, acc -> acc + repayment_amount_minor.(rep) end)
    end

    total_repayments_minor =
      Enum.reduce(invoices, 0, fn inv, acc -> acc + repayments_on_invoice_minor.(inv) end)

    sanction_minor =
      case loan_amount do
        %Money{amount: a} -> a
        %{amount: a} when is_integer(a) -> a
        %{"amount" => a} when is_integer(a) -> a
        _ -> nil
      end

    ref_currency =
      case loan_amount do
        %Money{currency: c} -> c
        _ -> :INR
      end

    invoice_label_short = fn inv ->
      Map.get(inv, :invoice_number) ||
        Map.get(inv, "invoice_number") ||
        Map.get(inv, :id) ||
        Map.get(inv, "id") ||
        "—"
    end

    repayment_detail_table_rows =
      invoices
      |> Enum.map(fn inv ->
        label = invoice_label_short.(inv)

        rows =
          repayments_for_invoice.(inv)
          |> Enum.filter(repayment_counts_for_limit?)

        sub =
          Enum.reduce(rows, 0, fn rep, acc -> acc + repayment_amount_minor.(rep) end)

        {label, sub}
      end)
      |> Enum.filter(fn {_label, sub} -> sub > 0 end)
      |> Enum.map(fn {label, sub} ->
        [
          ["text", to_string(label)],
          ["text", Money.new(sub, ref_currency) |> Money.to_string()]
        ]
      end)

    total_invoiced_minor = Enum.reduce(invoices, 0, fn inv, acc -> acc + invoice_amount_minor.(inv) end)

    # Facility utilization net of repayments (cannot be negative for limit headroom).
    utilization_minor = max(0, total_invoiced_minor - total_repayments_minor)

    format_minor_display = fn minor ->
      if minor == nil do
        "—"
      else
        Money.new(minor, ref_currency) |> Money.to_string()
      end
    end

    # Composite key: invoice_number + invoice_date + buyer_gstin + supplier_gstin (case/whitespace-insensitive for text).
    normalize_invoice_date_for_dedupe = fn
      %Date{} = d -> d
      %NaiveDateTime{} = nd -> NaiveDateTime.to_date(nd)
      %DateTime{} = dt -> DateTime.to_date(dt)
      s when is_binary(s) ->
        case String.trim(s) do
          "" ->
            nil

          trimmed ->
            case Date.from_iso8601(trimmed) do
              {:ok, d} -> d
              _ ->
                case NaiveDateTime.from_iso8601(trimmed <> "T00:00:00.000000") do
                  {:ok, ndt} -> NaiveDateTime.to_date(ndt)
                  _ -> nil
                end
            end
        end

      _ ->
        nil
    end

    normalize_dedupe_str = fn v ->
      case v do
        nil -> ""
        s when is_binary(s) -> s |> String.trim() |> String.downcase()
        other -> other |> to_string() |> String.trim() |> String.downcase()
      end
    end

    invoice_dedupe_fingerprint = fn inv ->
      num = Map.get(inv, :invoice_number) || Map.get(inv, "invoice_number")
      d = Map.get(inv, :invoice_date) || Map.get(inv, "invoice_date")
      bg = Map.get(inv, :buyer_gstin) || Map.get(inv, "buyer_gstin")
      sg = Map.get(inv, :supplier_gstin) || Map.get(inv, "supplier_gstin")

      {
        normalize_dedupe_str.(num),
        normalize_invoice_date_for_dedupe.(d),
        normalize_dedupe_str.(bg),
        normalize_dedupe_str.(sg)
      }
    end

    # Proposed taxable amount from the form (same minor-units rule as invoice rows).
    changeset_invoice_amount_minor = fn cs ->
      raw = Ecto.Changeset.get_field(cs, :invoice_amount_taxable)
      invoice_amount_minor.(%{invoice_amount_taxable: raw})
    end

    # Block save when taxable amount would exceed headroom vs sanctioned limit (same math as limit_module_assigns).
    invoices_udv_apply_limit = fn changeset ->
      if sanction_minor == nil do
        changeset
      else
        proposed_m = changeset_invoice_amount_minor.(changeset)

        if proposed_m <= 0 do
          changeset
        else
          current_id = Ecto.Changeset.get_field(changeset, :id)

          current_inv =
            case current_id do
              nil ->
                nil

              id ->
                Enum.find(invoices, fn inv ->
                  oid = Map.get(inv, :id) || Map.get(inv, "id")
                  oid != nil && to_string(oid) == to_string(id)
                end)
            end

          current_m = if current_inv, do: invoice_amount_minor.(current_inv), else: 0
          current_repaid_m = if current_inv, do: repayments_on_invoice_minor.(current_inv), else: 0

          invoiced_excl_current = total_invoiced_minor - current_m
          repayments_excl_current = total_repayments_minor - current_repaid_m
          net_excl_current_minor = invoiced_excl_current - repayments_excl_current
          utilization_excl_current_minor = max(0, net_excl_current_minor)
          available_m = max(0, sanction_minor - utilization_excl_current_minor)

          if proposed_m > available_m do
            avail_str = Money.new(available_m, ref_currency) |> Money.to_string()
            prop_str = Money.new(proposed_m, ref_currency) |> Money.to_string()

            msg =
              "This invoice amount (#{prop_str}) exceeds the available limit (#{avail_str}) under the sanctioned facility. Reduce the amount or adjust other invoices/repayments."

            changeset
            |> Ecto.Changeset.add_error(:invoice_amount_taxable, msg)
            |> Ecto.Changeset.add_error(:base, msg)
          else
            changeset
          end
        end
      end
    end

    invoices_udv = fn changeset ->
      num = Ecto.Changeset.get_field(changeset, :invoice_number)
      d = Ecto.Changeset.get_field(changeset, :invoice_date)
      bg = Ecto.Changeset.get_field(changeset, :buyer_gstin)
      sg = Ecto.Changeset.get_field(changeset, :supplier_gstin)
      current_id = Ecto.Changeset.get_field(changeset, :id)

      key = {
        normalize_dedupe_str.(num),
        normalize_invoice_date_for_dedupe.(d),
        normalize_dedupe_str.(bg),
        normalize_dedupe_str.(sg)
      }

      {n, di, b, s} = key

      all_present? = n != "" and di != nil and b != "" and s != ""

      duplicate? =
        if all_present? do
          Enum.any?(invoices, fn other ->
            oid = Map.get(other, :id) || Map.get(other, "id")

            same_record? =
              case {current_id, oid} do
                {nil, _} -> false
                {_, nil} -> false
                {a, b} -> to_string(a) == to_string(b)
              end

            if same_record? do
              false
            else
              invoice_dedupe_fingerprint.(other) == key
            end
          end)
        else
          false
        end

      cs_dup =
        if !all_present? do
          changeset
        else
          if duplicate? do
            dup_detail =
              "Warning: Duplicate invoice — another row already uses this invoice number, invoice date, buyer GSTIN, and supplier GSTIN together. Change at least one of these before saving."

            dup_short =
              "Warning: Same combination as another invoice"

            # Real fields so LiveView shows inline errors (many UIs omit :base).
            changeset
            |> Ecto.Changeset.add_error(:invoice_number, dup_detail)
            |> Ecto.Changeset.add_error(:invoice_date, dup_short)
            |> Ecto.Changeset.add_error(:buyer_gstin, dup_short)
            |> Ecto.Changeset.add_error(:supplier_gstin, dup_short)
          else
            changeset
          end
        end

      # Run limit check only when duplicate fingerprint did not fire (avoid noisy double errors).
      if duplicate? && all_present? do
        cs_dup
      else
        invoices_udv_apply_limit.(cs_dup)
      end
    end

    limit_module_assigns = fn current_invoice ->
      current_m =
        if current_invoice do
          invoice_amount_minor.(current_invoice)
        else
          0
        end

      current_repaid_m =
        if current_invoice do
          repayments_on_invoice_minor.(current_invoice)
        else
          0
        end

      invoiced_excl_current = total_invoiced_minor - current_m
      repayments_excl_current = total_repayments_minor - current_repaid_m

      net_excl_current_minor = invoiced_excl_current - repayments_excl_current
      utilization_excl_current_minor = max(0, net_excl_current_minor)

      available_m =
        if sanction_minor != nil do
          max(0, sanction_minor - utilization_excl_current_minor)
        else
          nil
        end

      %{
        application_id: application.id,
        sanction_limit_display: format_minor_display.(sanction_minor),
        total_invoiced_display: Money.new(total_invoiced_minor, ref_currency) |> Money.to_string(),
        total_repayments_display: Money.new(total_repayments_minor, ref_currency) |> Money.to_string(),
        net_outstanding_display:
          Money.new(utilization_minor, ref_currency) |> Money.to_string(),
        available_limit_display: format_minor_display.(available_m),
        invoiced_excl_current_display: Money.new(invoiced_excl_current, ref_currency) |> Money.to_string(),
        udv: invoices_udv
      }
    end

    available_for_new_minor =
      if sanction_minor != nil do
        max(0, sanction_minor - utilization_minor)
      else
        nil
      end

    # Table layout (same AST shape as KYC "Document Validation Checklist" in this file).
    limit_summary_table = [
      "table",
      [
        "Facility & limit summary",
        [
          [
            ["text", "Metric"],
            ["text", "Value"]
          ],
          [
            ["text", "Sanctioned limit"],
            ["text", format_minor_display.(sanction_minor)]
          ],
          [
            ["text", "Total invoiced (taxable)"],
            ["text", Money.new(total_invoiced_minor, ref_currency) |> Money.to_string()]
          ],
          [
            ["text", "Repayments (posted)"],
            ["text", Money.new(total_repayments_minor, ref_currency) |> Money.to_string()]
          ],
          [
            ["text", "Net outstanding (invoiced − repayments)"],
            ["text", Money.new(utilization_minor, ref_currency) |> Money.to_string()]
          ],
          [
            ["text", "Available for invoicing"],
            ["text", format_minor_display.(available_for_new_minor)]
          ]
        ]
      ],
      [class: "rounded-lg border border-gray-200 bg-white w-full mt-4"]
    ]

    repayments_by_invoice_table =
      if repayment_detail_table_rows == [] do
        []
      else
        [
          [
            "table",
            [
              "Repayments by invoice (excl. pending / draft settlement)",
              [
                [
                  ["text", "Invoice"],
                  ["text", "Repayments total"]
                ] | repayment_detail_table_rows
              ]
            ],
            [class: "rounded-lg border border-amber-200 bg-amber-50/80 w-full mt-3"]
          ]
        ]
      end

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "—"
        other -> to_string(other)
      end
    end

    table_form = [
      "table_form",
      %{
        title: "Invoices",
        records: invoices,
        row_id: fn record ->
          (Map.get(record, :id) || Map.get(record, "id") || to_string(System.unique_integer([:positive])))
          |> to_string()
        end,
        columns: [
          %{
            label: "Invoice No.",
            render: fn record ->
              Map.get(record, :invoice_number) ||
                Map.get(record, "invoice_number") ||
                "—"
            end
          },
          %{
            label: "Buyer",
            render: fn record ->
              Map.get(record, :buyer_name) ||
                Map.get(record, "buyer_name") ||
                "—"
            end
          },
          %{
            label: "Supplier",
            render: fn record ->
              Map.get(record, :supplier_name) ||
                Map.get(record, "supplier_name") ||
                "—"
            end
          },
          %{
            label: "Amount",
            render: fn record ->
              format_money.(
                Map.get(record, :invoice_amount_taxable) ||
                  Map.get(record, "invoice_amount_taxable")
              )
            end
          },
          AttachmentHelpers.column("invoices")
        ],
        form: %{
          action_form: [
            target_module: DashWeb.InvoiceLive.FormComponent,
            inner_id: "invoice-form-" <> to_string(application.id || :new),
            layout_key: "invoices",
            module_assigns: limit_module_assigns.(nil)
          ],
          on_new: fn _ctx ->
            %{
              action: :new,
              module_assigns: limit_module_assigns.(nil)
            }
          end,
          on_edit: fn record, _ctx ->
            %{
              action: :edit,
              module_assigns:
                Map.merge(limit_module_assigns.(record), %{
                  invoice: record
                })
            }
          end
        }
      }
    ]

    [[
      "manage-invoices",
      ["text", "Manage Invoices"],
      [
        "multi",
        [
          ["text", "Create invoices and keep invoice details up to date.", [class: "text-xs text-gray-500 pb-2"]],
          limit_summary_table
        ] ++
          repayments_by_invoice_table ++
          [
            [
              "text",
              "Warning: Saving is blocked if another invoice in this application already has the same invoice number, invoice date, buyer GSTIN, and supplier GSTIN.",
              [
                class:
                  "text-sm text-amber-900 bg-amber-50 border border-amber-200 rounded-lg px-3 py-2 mb-2 block"
              ]
            ],
            table_form
          ]
      ]
    ]]
  end
end

manage_invoices_encoded = manage_invoices_ast |> Macro.to_string() |> Base.encode64()


################################ BRE LOGIC START #################################
# Same as bre_reference.exs: ApplicationAttachment structs break JSON encoding of
# summary download payloads → empty zips. Clean `info` before reading attachments / calling summary.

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

info = comprehensive_cleanup.(comprehensive_cleanup, info)
info = Map.delete(info, :application_attachments)

info =
  if Map.has_key?(info, :application_attachments) and info.application_attachments != nil do
    safe_application_attachments =
      Enum.map(info.application_attachments, fn attachment ->
        if is_struct(attachment) and attachment.__struct__ == Dash.Applications.ApplicationAttachment do
          %{
            id: Map.get(attachment, :id, ""),
            key: Map.get(attachment, :key, ""),
            attachment: Map.get(attachment, :attachment, %{}),
            marked_for_deletion: Map.get(attachment, :marked_for_deletion, false),
            local_deleted: Map.get(attachment, :local_deleted, false),
            source: Map.get(attachment, :source, ""),
            local_sync_status: Map.get(attachment, :local_sync_status, nil),
            application_id: Map.get(attachment, :application_id, ""),
            inserted_at: Map.get(attachment, :inserted_at, nil),
            updated_at: Map.get(attachment, :updated_at, nil)
          }
        else
          attachment
        end
      end)

    Map.put(info, :application_attachments, safe_application_attachments)
  else
    info
  end

borrowers = Map.get(info.application, :borrowers, []) || []
companies = Map.get(info.application, :companies, []) || []
partnership_firms = Map.get(info.application, :partnership_firms, []) || []
sole_proprietorships = Map.get(info.application, :sole_proprietorships, []) || []

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps"]

# Invoice facility summary: no Status column (values + notes only; pass/fail is in the automated check).
invoice_facility_summary_title = ["BRE/Action", "Result", "Actions/Next Steps"]

# :file_download matches bre_reference / MSME; entries are normalized below for zip ("s3_path" at top level)
application_attachment_export = :file_download

# Initialize files variable as an empty map
files = %{}

app_att =
  cond do
    is_map(info.application) ->
      Map.get(info.application, :attachments) || Map.get(info.application, "attachments") || %{}

    true ->
      %{}
  end

# Loop through all application attachments and merge their attachment maps (same as bre_reference.exs)
files = Enum.reduce(app_att, files, fn {key, attachment_item}, acc ->
  attachment_data = %{
    Map.get(attachment_item, "s3_path", key) => attachment_item
  }

  Map.merge(acc, attachment_data)
end)

# Merge nested "attachment" / application_attachment blob so "s3_path" exists at top level (zip skips otherwise)
normalize_zip_file_map = fn m when is_map(m) ->
  Enum.reduce(m, %{}, fn {k, v}, acc ->
    s3_key = if is_binary(k), do: k, else: inspect(k)

    v =
      cond do
        is_struct(v) -> Map.from_struct(v) |> Map.drop([:__meta__])
        is_map(v) -> v
        true -> %{}
      end

    aa = Map.get(v, "application_attachment") || Map.get(v, :application_attachment)

    v =
      if is_map(aa) or is_struct(aa) do
        aa = if is_struct(aa), do: Map.from_struct(aa) |> Map.drop([:__meta__, :application]), else: aa
        inner = Map.get(aa, :attachment) || Map.get(aa, "attachment") || %{}
        inner = if is_struct(inner), do: Map.from_struct(inner), else: inner

        v
        |> Map.drop(["application_attachment", :application_attachment])
        |> Map.merge(Map.drop(aa, [:attachment, "attachment"]))
        |> Map.merge(if(is_map(inner), do: inner, else: %{}))
      else
        v
      end

    inner2 = Map.get(v, :attachment) || Map.get(v, "attachment")

    v =
      if is_map(inner2) or is_struct(inner2) do
        inner2 = if is_struct(inner2), do: Map.from_struct(inner2), else: inner2
        Map.merge(Map.drop(v, [:attachment, "attachment"]), inner2)
      else
        v
      end

    s3 = Map.get(v, "s3_path") || Map.get(v, :s3_path) || s3_key

    v =
      v
      |> Map.merge(%{"s3_path" => s3})
      |> Enum.reduce(%{}, fn {fk, fv}, a ->
          fk =
            cond do
              is_binary(fk) -> fk
              is_atom(fk) -> Atom.to_string(fk)
              true -> inspect(fk)
            end

          Map.put(a, fk, fv)
        end)

    Map.put(acc, s3, v)
  end)
end

files = normalize_zip_file_map.(files)

as_list = fn
  list when is_list(list) -> list
  nil -> []
  map when is_map(map) -> [map]
  _ -> []
end

get_value = fn data, key ->
  Map.get(data || %{}, key) || Map.get(data || %{}, to_string(key))
end

present_value = fn value ->
  cond do
    value in [nil, ""] -> false
    is_binary(value) -> String.trim(value) != ""
    true -> true
  end
end

to_number = fn value ->
  cond do
    value in [nil, ""] ->
      0.0

    match?(%Money{}, value) ->
      value.amount / 100.0

    is_map(value) and Map.has_key?(value, :amount) ->
      Map.get(value, :amount, 0) / 100.0

    is_map(value) and Map.has_key?(value, "amount") ->
      Map.get(value, "amount", 0) / 100.0

    is_integer(value) or is_float(value) ->
      value * 1.0

    is_binary(value) ->
      case Float.parse(String.trim(value)) do
        {num, _} -> num
        :error -> 0.0
      end

    true ->
      0.0
  end
end

format_num = fn value -> :erlang.float_to_binary(value * 1.0, decimals: 2) end

get_udfd = fn record -> get_value.(record || %{}, :udfd) || %{} end

get_nested = fn data, keys ->
  Enum.reduce(keys, data, fn key, acc ->
    if is_map(acc), do: get_value.(acc, key), else: nil
  end)
end

unsecured_types = MapSet.new([
  "Personal Loan",
  "Business Loan",
  "Credit Card",
  "BNPL",
  "Cash Credit",
  "Overdraft",
  "Mudra Loan",
  "JLG / MFI loan",
  "Consumer Durable loan",
  "Other Unsecured Term loan",
  "Other unsecured loan"
])

entity_records =
  [
    Enum.map(as_list.(companies), fn e -> {"Company", e} end),
    Enum.map(as_list.(partnership_firms), fn e -> {"Partnership Firm", e} end),
    Enum.map(as_list.(sole_proprietorships), fn e -> {"Sole Proprietorship", e} end)
  ]
  |> List.flatten()

# --- Section file maps for :file_download — same as bre_reference.exs: raw Map.merge on .attachments, no reshaping ---
merge_atts = fn acc, record ->
  att = get_value.(record || %{}, :attachments)
  if att && is_map(att), do: Map.merge(acc, att), else: acc
end

merge_maps = &Map.merge/2

# Application-level `files` + section maps; normalize section merges so zip sees "s3_path" on every row
download_bundle = fn section_files_map -> Map.merge(files, normalize_zip_file_map.(section_files_map)) end

financial_info_of = fn entity, entity_type ->
  fi =
    case entity_type do
      "Company" -> get_value.(entity, :company_financial_info)
      "Partnership Firm" -> get_value.(entity, :partnership_firm_financial_info)
      _ -> get_value.(entity, :sole_proprietorship_financial_info)
    end

  case fi do
    list when is_list(list) -> List.first(list) || %{}
    %{} = m -> m
    _ -> %{}
  end
end

bank_accounts_field = fn
  "Company" -> :company_bank_accounts
  "Partnership Firm" -> :partnership_firm_bank_accounts
  _ -> :sole_proprietorship_bank_accounts
end

banking_analysis_field = fn
  "Company" -> :company_banking_analysis
  "Partnership Firm" -> :partnership_firm_banking_analysis
  _ -> :sole_proprietorship_banking_analysis
end

itr_field = fn
  "Company" -> :company_itr_and_financials
  "Partnership Firm" -> :partnership_firm_itr_and_financials
  _ -> :sole_proprietorship_itr_and_financials
end

salary_field = fn
  "Company" -> :company_salary
  "Partnership Firm" -> :partnership_firm_salary
  _ -> :sole_proprietorship_salary
end

other_income_field = fn
  "Company" -> :company_other_income_and_expenses
  "Partnership Firm" -> :partnership_firm_other_income_and_expenses
  _ -> :sole_proprietorship_other_income_and_expenses
end

gst_container_field = fn
  "Company" -> :company_gst
  "Partnership Firm" -> :partnership_firm_gst
  _ -> :sole_proprietorship_gst
end

gst_returns_field = fn
  "Company" -> :company_gst_returns
  "Partnership Firm" -> :partnership_firm_gst_returns
  _ -> :sole_proprietorship_gst_returns
end

verification_field = fn
  "Company" -> :company_verification_details
  "Partnership Firm" -> :partnership_firm_verification_details
  _ -> :sole_proprietorship_verification_details
end

gst_return_records = fn entity, entity_type ->
  fi = financial_info_of.(entity, entity_type)
  gst = get_value.(fi, gst_container_field.(entity_type)) || %{}

  gst =
    case gst do
      list when is_list(list) -> List.first(list) || %{}
      %{} = m -> m
      _ -> %{}
    end

  as_list.(get_value.(gst, gst_returns_field.(entity_type)))
end

collect_bank_and_analysis_files = fn entity, entity_type ->
  fi = financial_info_of.(entity, entity_type)
  banks = as_list.(get_value.(fi, bank_accounts_field.(entity_type)))

  Enum.reduce(banks, %{}, fn ba, acc ->
    acc = merge_atts.(acc, ba)
    analyses = as_list.(get_value.(ba, banking_analysis_field.(entity_type)))
    Enum.reduce(analyses, acc, &merge_atts.(&2, &1))
  end)
end

collect_financial_income_files = fn entity, entity_type ->
  fi = financial_info_of.(entity, entity_type)
  acc = collect_bank_and_analysis_files.(entity, entity_type)
  acc = Enum.reduce(as_list.(get_value.(fi, itr_field.(entity_type))), acc, &merge_atts.(&2, &1))
  acc = Enum.reduce(as_list.(get_value.(fi, salary_field.(entity_type))), acc, &merge_atts.(&2, &1))
  acc = Enum.reduce(as_list.(get_value.(fi, other_income_field.(entity_type))), acc, &merge_atts.(&2, &1))
  Enum.reduce(gst_return_records.(entity, entity_type), acc, &merge_atts.(&2, &1))
end

sanction_record =
  case get_value.(info.application, :sanction_details) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = m -> m
    _ -> %{}
  end

application_sanction_files = merge_atts.(%{}, sanction_record)
application_loan_requirement_files = merge_atts.(%{}, get_value.(info.application, :loan_requirement) || %{})

# --- Application-level invoice facility (same math as Manage Invoices task / udc manage_invoices_ast) ---
bre_invoices =
  case get_value.(info.application, :invoices) do
    %Ecto.Association.NotLoaded{} -> []
    nil -> []
    list when is_list(list) -> list
    _ -> []
  end

loan_amount_sanction =
  get_value.(sanction_record, :loan_amount) || get_value.(sanction_record, "loan_amount")

bre_invoice_amount_minor = fn inv ->
  amt = get_value.(inv, :invoice_amount_taxable) || get_value.(inv, "invoice_amount_taxable")

  case amt do
    %Money{amount: a} -> a
    %{amount: a} when is_integer(a) -> a
    %{"amount" => a} when is_integer(a) -> a
    _ -> 0
  end
end

bre_repayments_for_invoice = fn inv ->
  case get_value.(inv, :repayments) || get_value.(inv, "repayments") do
    %Ecto.Association.NotLoaded{} -> []
    nil -> []
    list when is_list(list) -> list
    _ -> []
  end
end

bre_repayment_amount_minor = fn rep ->
  amt =
    get_value.(rep, :repayment_amount) ||
      get_value.(rep, "repayment_amount") ||
      get_value.(rep, :amount) ||
      get_value.(rep, "amount")

  case amt do
    %Money{amount: a} -> a
    %{amount: a} when is_integer(a) -> a
    %{"amount" => a} when is_integer(a) -> a
    %Decimal{} = d -> d |> Decimal.round(0) |> Decimal.to_integer()
    n when is_integer(n) -> n
    n when is_float(n) -> trunc(n)
    s when is_binary(s) ->
      case Decimal.parse(String.trim(s)) do
        {dec, _} -> dec |> Decimal.round(0) |> Decimal.to_integer()
        :error -> 0
      end

    _ ->
      0
  end
end

bre_repayment_counts_for_limit? = fn rep ->
  status =
    get_value.(rep, :settlement_status) ||
      get_value.(rep, "settlement_status") ||
      get_value.(rep, :repayment_status) ||
      get_value.(rep, "repayment_status")

  case status do
    nil -> true
    "" -> true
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

bre_repayments_on_invoice_minor = fn inv ->
  bre_repayments_for_invoice.(inv)
  |> Enum.filter(bre_repayment_counts_for_limit?)
  |> Enum.reduce(0, fn rep, acc -> acc + bre_repayment_amount_minor.(rep) end)
end

bre_total_repayments_minor =
  Enum.reduce(bre_invoices, 0, fn inv, acc -> acc + bre_repayments_on_invoice_minor.(inv) end)

bre_sanction_minor =
  case loan_amount_sanction do
    %Money{amount: a} -> a
    %{amount: a} when is_integer(a) -> a
    %{"amount" => a} when is_integer(a) -> a
    _ -> nil
  end

bre_ref_currency =
  case loan_amount_sanction do
    %Money{currency: c} -> c
    _ -> :INR
  end

bre_total_invoiced_minor =
  Enum.reduce(bre_invoices, 0, fn inv, acc -> acc + bre_invoice_amount_minor.(inv) end)

bre_utilization_minor = max(0, bre_total_invoiced_minor - bre_total_repayments_minor)

bre_available_for_new_minor =
  if bre_sanction_minor != nil do
    max(0, bre_sanction_minor - bre_utilization_minor)
  else
    nil
  end

bre_format_minor_display = fn minor ->
  if minor == nil do
    "—"
  else
    Money.new(minor, bre_ref_currency) |> Money.to_string()
  end
end

bre_facility_within_sanction? =
  bre_sanction_minor == nil or bre_utilization_minor <= bre_sanction_minor

bre_invoice_label_short = fn inv ->
  get_value.(inv, :invoice_number) ||
    get_value.(inv, "invoice_number") ||
    get_value.(inv, :id) ||
    get_value.(inv, "id") ||
    "—"
end

invoice_facility_repayment_detail_rows =
  bre_invoices
  |> Enum.map(fn inv ->
    label = bre_invoice_label_short.(inv)
    sub = bre_repayments_on_invoice_minor.(inv)
    {label, sub}
  end)
  |> Enum.filter(fn {_label, sub} -> sub > 0 end)
  |> Enum.map(fn {label, sub} ->
    [
      "Repayments by invoice — #{label}",
      Money.new(sub, bre_ref_currency) |> Money.to_string(),
      "Posted repayments for this invoice (excl. pending / draft settlement)"
    ]
  end)

invoice_facility_rows =
  [
    [
      "Sanctioned limit",
      bre_format_minor_display.(bre_sanction_minor),
      "Sanction details loan amount"
    ],
    [
      "Total invoiced (taxable)",
      Money.new(bre_total_invoiced_minor, bre_ref_currency) |> Money.to_string(),
      "Sum of invoice taxable amounts on the application"
    ],
    [
      "Repayments (posted)",
      Money.new(bre_total_repayments_minor, bre_ref_currency) |> Money.to_string(),
      "All posted repayments (excl. pending / draft settlement)"
    ],
    [
      "Net outstanding (invoiced − repayments)",
      Money.new(bre_utilization_minor, bre_ref_currency) |> Money.to_string(),
      "Facility utilization before new invoicing"
    ],
    [
      "Available for invoicing",
      bre_format_minor_display.(bre_available_for_new_minor),
      "Headroom vs sanction; Manage Invoices blocks saves above this"
    ],
    [
      "Validation: facility vs sanction",
      if(bre_sanction_minor == nil,
        do: "No sanction amount — limit check skipped",
        else:
          if(bre_facility_within_sanction?,
            do: "Net outstanding is within sanctioned limit",
            else: "Net outstanding exceeds sanctioned limit"
          )
      ),
      "Same rule as Invoice Processing task (udv on invoice amount)"
    ]
  ] ++
    invoice_facility_repayment_detail_rows ++
    [
      [
        "Manage Invoices (Invoice Processing)",
        "Open the task to add/edit invoices; duplicate and limit validations apply",
        ["form", "Upload", manage_invoices_encoded]
      ]
    ]

files_for_entity_section = fn {entity_type, entity}, section ->
  business_infos =
    case entity_type do
      "Company" -> as_list.(get_value.(entity, :company_business_info))
      "Partnership Firm" -> as_list.(get_value.(entity, :partnership_firm_business_info))
      _ -> as_list.(get_value.(entity, :sole_proprietorship_business_info))
    end

  credit_infos =
    case entity_type do
      "Company" -> as_list.(get_value.(entity, :company_credit_info))
      "Partnership Firm" -> as_list.(get_value.(entity, :partnership_firm_credit_info))
      _ -> as_list.(get_value.(entity, :sole_proprietorship_credit_info))
    end

  existing_loans =
    case entity_type do
      "Company" -> as_list.(get_value.(entity, :company_existing_loans))
      "Partnership Firm" -> as_list.(get_value.(entity, :partnership_firm_existing_loans))
      _ -> as_list.(get_value.(entity, :sole_proprietorship_existing_loans))
    end

  kyc_infos =
    case entity_type do
      "Company" -> as_list.(get_value.(entity, :company_kyc_info))
      "Partnership Firm" -> as_list.(get_value.(entity, :partnership_firm_kyc_info))
      _ -> as_list.(get_value.(entity, :sole_proprietorship_kyc_info))
    end

  verifications = as_list.(get_value.(entity, verification_field.(entity_type)))

  case section do
    :counterparty ->
      %{}
      |> then(fn acc -> Enum.reduce(business_infos, acc, &merge_atts.(&2, &1)) end)
      |> then(fn acc -> Enum.reduce(verifications, acc, &merge_atts.(&2, &1)) end)
      |> then(fn acc -> Enum.reduce(gst_return_records.(entity, entity_type), acc, &merge_atts.(&2, &1)) end)
      |> then(fn acc -> Enum.reduce(existing_loans, acc, &merge_atts.(&2, &1)) end)
      |> then(fn acc -> merge_maps.(acc, collect_bank_and_analysis_files.(entity, entity_type)) end)

    :foundational ->
      %{}
      |> then(fn acc -> Enum.reduce(kyc_infos, acc, &merge_atts.(&2, &1)) end)
      |> then(fn acc -> Enum.reduce(business_infos, acc, &merge_atts.(&2, &1)) end)

    :bureau ->
      Enum.reduce(credit_infos, %{}, &merge_atts.(&2, &1))

    :eligibility ->
      %{}
      |> then(fn acc -> Enum.reduce(business_infos, acc, &merge_atts.(&2, &1)) end)
      |> then(fn acc -> Enum.reduce(credit_infos, acc, &merge_atts.(&2, &1)) end)
      |> then(fn acc -> merge_maps.(acc, application_sanction_files) end)
      |> then(fn acc -> merge_maps.(acc, application_loan_requirement_files) end)

    :banking_sales ->
      collect_financial_income_files.(entity, entity_type)
  end
end

build_rows = fn {entity_type, entity} ->
  entity_name = get_value.(entity, :name) || entity_type

  business_infos =
    case entity_type do
      "Company" -> as_list.(get_value.(entity, :company_business_info))
      "Partnership Firm" -> as_list.(get_value.(entity, :partnership_firm_business_info))
      _ -> as_list.(get_value.(entity, :sole_proprietorship_business_info))
    end

  credit_infos =
    case entity_type do
      "Company" -> as_list.(get_value.(entity, :company_credit_info))
      "Partnership Firm" -> as_list.(get_value.(entity, :partnership_firm_credit_info))
      _ -> as_list.(get_value.(entity, :sole_proprietorship_credit_info))
    end

  existing_loans =
    case entity_type do
      "Company" -> as_list.(get_value.(entity, :company_existing_loans))
      "Partnership Firm" -> as_list.(get_value.(entity, :partnership_firm_existing_loans))
      _ -> as_list.(get_value.(entity, :sole_proprietorship_existing_loans))
    end

  kyc_infos =
    case entity_type do
      "Company" -> as_list.(get_value.(entity, :company_kyc_info))
      "Partnership Firm" -> as_list.(get_value.(entity, :partnership_firm_kyc_info))
      _ -> as_list.(get_value.(entity, :sole_proprietorship_kyc_info))
    end

  bank_accounts =
    case entity_type do
      "Company" -> as_list.(get_nested.(entity, [:company_financial_info, :company_bank_accounts]))
      "Partnership Firm" -> as_list.(get_nested.(entity, [:partnership_firm_financial_info, :partnership_firm_bank_accounts]))
      _ -> as_list.(get_nested.(entity, [:sole_proprietorship_financial_info, :sole_proprietorship_bank_accounts]))
    end

  gst_returns =
    case entity_type do
      "Company" -> as_list.(get_nested.(entity, [:company_financial_info, :company_gst, :company_gst_returns]))
      "Partnership Firm" -> as_list.(get_nested.(entity, [:partnership_firm_financial_info, :partnership_firm_gst, :partnership_firm_gst_returns]))
      _ -> as_list.(get_nested.(entity, [:sole_proprietorship_financial_info, :sole_proprietorship_gst, :sole_proprietorship_gst_returns]))
    end

  business_udfd =
    business_infos
    |> List.first()
    |> get_udfd.()

  relationship_since_raw = Map.get(business_udfd, "Relationship Since (in months)")
  relationship_data_present = present_value.(relationship_since_raw)
  relationship_since = to_number.(relationship_since_raw)
  relationship_pass = relationship_data_present and relationship_since >= 6

  gst_delay_values =
    gst_returns
    |> Enum.map(fn r -> Map.get(get_udfd.(r), "Delay in GST Filing (in days)") end)
  gst_delay_data_present = Enum.any?(gst_delay_values, fn v -> present_value.(v) end)
  gst_delay_days =
    gst_delay_values
    |> Enum.map(&to_number.(&1))
    |> Enum.max(fn -> 0.0 end)
  gst_delay_pass = gst_delay_data_present and gst_delay_days <= 15

  annual_sales_values =
    gst_returns
    |> Enum.map(fn r ->
      analysis =
        case entity_type do
          "Company" -> get_value.(r, :company_gst_analysis)
          "Partnership Firm" -> get_value.(r, :partnership_firm_gst_analysis)
          _ -> get_value.(r, :sole_proprietorship_gst_analysis)
        end

      get_value.(analysis || %{}, :turnover) ||
        get_value.(analysis || %{}, :gross_sales) ||
        get_value.(analysis || %{}, :average_sales_per_customer) ||
        get_value.(analysis || %{}, :average_sales)
    end)
  annual_sales_data_present = Enum.any?(annual_sales_values, fn v -> present_value.(v) end)
  annual_sales = annual_sales_values |> Enum.reduce(0.0, fn v, acc -> acc + to_number.(v) end)

  unsecured_outstanding_values =
    existing_loans
    |> Enum.flat_map(fn loan ->
      loan_type = get_value.(loan, :loan_type) || ""
      outstanding = to_number.(get_value.(loan, :outstanding_amount))
      if MapSet.member?(unsecured_types, loan_type), do: [outstanding], else: []
    end)
  unsecured_data_present = length(unsecured_outstanding_values) > 0
  unsecured_pos = Enum.sum(unsecured_outstanding_values)

  unsecured_threshold = annual_sales * 0.25
  unsecured_rule_pass = unsecured_data_present and annual_sales_data_present and unsecured_pos <= unsecured_threshold

  credit_score_values =
    credit_infos
    |> Enum.map(fn c -> get_value.(c, :credit_score) end)
  credit_score_data_present = Enum.any?(credit_score_values, fn v -> present_value.(v) end)
  credit_score =
    credit_score_values
    |> Enum.map(&to_number.(&1))
    |> Enum.max(fn -> 0.0 end)

  bureau_multiplier = if credit_score < 750, do: 1.0, else: 1.2
  banking_multiplier = 1.0

  sales_multiplier_values =
    gst_returns
    |> Enum.map(fn r -> Map.get(get_udfd.(r), "Sales multiplier") end)
  sales_multiplier_data_present = Enum.any?(sales_multiplier_values, fn v -> present_value.(v) end)
  sales_multiplier =
    sales_multiplier_values
    |> Enum.map(&to_number.(&1))
    |> Enum.max(fn -> 0.0 end)

  avg_purchases_anchor_raw = Map.get(business_udfd, "Average purchases from the Anchor")
  avg_purchases_data_present = present_value.(avg_purchases_anchor_raw)
  avg_purchases_anchor = to_number.(avg_purchases_anchor_raw)

  sanction_details = get_value.(info.application, :sanction_details) || %{}
  sanction_udfd = get_udfd.(sanction_details)
  tranche_days_raw =
    Map.get(sanction_udfd, "Tranche Tenure (in days)") ||
      get_value.(sanction_details, :tenure)
  tranche_data_present = present_value.(tranche_days_raw)
  tranche_days =
    to_number.(
      tranche_days_raw
    )

  limit_required_data_present = avg_purchases_data_present and sales_multiplier_data_present and tranche_data_present
  limit_required = avg_purchases_anchor * sales_multiplier * tranche_days / 360.0
  limit_required_pass = limit_required_data_present and limit_required > 0
  eligible_limit_data_present = limit_required_data_present and credit_score_data_present
  eligible_limit = limit_required * bureau_multiplier * banking_multiplier
  eligible_limit_pass = eligible_limit_data_present and eligible_limit > 0

  kyc_verified_count =
    Enum.count(kyc_infos, fn k ->
      status = get_value.(k, :verification_status)
      status in ["Yes", "Verified", true]
    end)
  kyc_data_present = length(kyc_infos) > 0
  kyc_pass = kyc_data_present and kyc_verified_count == length(kyc_infos)

  business_vintage_years =
    business_infos
    |> Enum.map(fn b -> to_number.(get_value.(b, :years_in_business)) end)
    |> Enum.max(fn -> 0.0 end)
  business_vintage_data_present =
    Enum.any?(business_infos, fn b -> present_value.(get_value.(b, :years_in_business)) end)
  business_vintage_pass = business_vintage_data_present and business_vintage_years >= 3

  avg_bank_balance =
    bank_accounts
    |> Enum.reduce(0.0, fn ba, acc ->
      analyses =
        as_list.(
          get_value.(ba, :company_banking_analysis) ||
            get_value.(ba, :partnership_firm_banking_analysis) ||
            get_value.(ba, :sole_proprietorship_banking_analysis)
        )

      total =
        Enum.reduce(analyses, 0.0, fn an, a ->
          a + to_number.(get_value.(an, :average_bank_balance))
        end)

      acc + total
    end)
  cash_flow_data_present =
    bank_accounts
    |> Enum.any?(fn ba ->
      analyses =
        as_list.(
          get_value.(ba, :company_banking_analysis) ||
            get_value.(ba, :partnership_firm_banking_analysis) ||
            get_value.(ba, :sole_proprietorship_banking_analysis)
        )

      Enum.any?(analyses, fn an -> present_value.(get_value.(an, :average_bank_balance)) end)
    end)
  cash_flow_pass = cash_flow_data_present and avg_bank_balance >= 100_000
  sales_verification_pass = annual_sales_data_present and annual_sales >= 10_000

  monthly_transaction_data_present =
    bank_accounts
    |> Enum.any?(fn ba ->
      analyses =
        as_list.(
          get_value.(ba, :company_banking_analysis) ||
            get_value.(ba, :partnership_firm_banking_analysis) ||
            get_value.(ba, :sole_proprietorship_banking_analysis)
        )

      Enum.any?(analyses, fn an ->
        debit_rec =
          get_value.(an, :company_banking_debit) ||
            get_value.(an, :partnership_firm_banking_debits) ||
            get_value.(an, :sole_proprietorship_banking_debit) ||
            %{}
        credit_rec =
          get_value.(an, :company_banking_credit) ||
            get_value.(an, :partnership_firm_banking_credits) ||
            get_value.(an, :sole_proprietorship_banking_credit) ||
            %{}

        present_value.(get_value.(debit_rec, :no_of_debit_transactions)) and
          present_value.(get_value.(credit_rec, :no_of_credit_transactions))
      end)
    end)

  monthly_transaction_pass =
    bank_accounts
    |> Enum.any?(fn ba ->
      analyses =
        as_list.(
          get_value.(ba, :company_banking_analysis) ||
            get_value.(ba, :partnership_firm_banking_analysis) ||
            get_value.(ba, :sole_proprietorship_banking_analysis)
        )

      Enum.any?(analyses, fn an ->
        debit_rec =
          get_value.(an, :company_banking_debit) ||
            get_value.(an, :partnership_firm_banking_debits) ||
            get_value.(an, :sole_proprietorship_banking_debit) ||
            %{}
        credit_rec =
          get_value.(an, :company_banking_credit) ||
            get_value.(an, :partnership_firm_banking_credits) ||
            get_value.(an, :sole_proprietorship_banking_credit) ||
            %{}

        debits = to_number.(get_value.(debit_rec, :no_of_debit_transactions))
        credits = to_number.(get_value.(credit_rec, :no_of_credit_transactions))
        debits >= 5 and credits >= 10
      end)
    end)
  monthly_transaction_pass = monthly_transaction_data_present and monthly_transaction_pass

  ledger_data_present = length(bank_accounts) > 0
  ledger_bank_statement_pass =
    Enum.any?(bank_accounts, fn ba ->
      account_number = get_value.(ba, :account_number)
      account_number not in [nil, ""]
    end)
  ledger_bank_statement_pass = ledger_data_present and ledger_bank_statement_pass

  credit_history_data_present =
    bank_accounts
    |> Enum.any?(fn ba ->
      present_value.(get_value.(ba, :account_type)) and
        present_value.(get_value.(ba, :account_age)) and
        present_value.(get_value.(ba, :account_balance))
    end)

  credit_history_pass =
    bank_accounts
    |> Enum.any?(fn ba ->
      account_type = get_value.(ba, :account_type) || ""
      account_age = to_number.(get_value.(ba, :account_age))
      account_balance = to_number.(get_value.(ba, :account_balance))
      account_type == "CC/OD" and account_age > 6 and account_balance > 50_000
    end)
  credit_history_pass = credit_history_data_present and credit_history_pass

  credit_score_pass = credit_score_data_present and credit_score >= 725

  write_off_overdue_pass =
    length(credit_infos) > 0 and
      Enum.all?(credit_infos, fn ci ->
        udfd = get_udfd.(ci)
        Map.get(udfd, "Write-off / DBT / LSS / settled OR Account is > 90 dpd") == "Very Low"
      end)
  write_off_data_present =
    length(credit_infos) > 0 and
      Enum.any?(credit_infos, fn ci ->
        present_value.(Map.get(get_udfd.(ci), "Write-off / DBT / LSS / settled OR Account is > 90 dpd"))
      end)
  write_off_overdue_pass = write_off_data_present and write_off_overdue_pass

  overdue_payment_pass =
    length(credit_infos) > 0 and
      Enum.all?(credit_infos, fn ci ->
        udfd = get_udfd.(ci)
        Map.get(udfd, "No of times Overdue > 30 dpd < 90 dpd over last 12m") == "Very Low"
      end)
  overdue_data_present =
    length(credit_infos) > 0 and
      Enum.any?(credit_infos, fn ci ->
        present_value.(Map.get(get_udfd.(ci), "No of times Overdue > 30 dpd < 90 dpd over last 12m"))
      end)
  overdue_payment_pass = overdue_data_present and overdue_payment_pass

  legal_issue_pass =
    length(credit_infos) > 0 and
      Enum.all?(credit_infos, fn ci ->
        udfd = get_udfd.(ci)
        Map.get(udfd, "Suite Filed (SF), Willful Default (WD) etc over 36 months") == "Very Low"
      end)
  legal_data_present =
    length(credit_infos) > 0 and
      Enum.any?(credit_infos, fn ci ->
        present_value.(Map.get(get_udfd.(ci), "Suite Filed (SF), Willful Default (WD) etc over 36 months"))
      end)
  legal_issue_pass = legal_data_present and legal_issue_pass

  counterparty_rows = [
    [
      "Relationship with Counterparty",
      cond do
        not relationship_data_present -> "Relationship tenure data is unavailable"
        relationship_pass -> "Relationship vintage is within policy threshold"
        true -> "Relationship vintage is below policy threshold"
      end,
      if(relationship_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
      if(relationship_data_present, do: "Relationship Since = #{format_num.(relationship_since)} months (required >= 6)", else: "Please capture 'Relationship Since (in months)' in Business Info")
    ],
    [
      "GST Filing Delay",
      cond do
        not gst_delay_data_present -> "GST filing delay data is unavailable"
        gst_delay_pass -> "GST filing delay is within policy threshold"
        true -> "GST filing delay exceeds policy threshold"
      end,
      if(gst_delay_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
      if(gst_delay_data_present, do: "Delay = #{format_num.(gst_delay_days)} days (allowed <= 15)", else: "Please capture 'Delay in GST Filing (in days)' in GST Returns")
    ],
    [
      "Unsecured Loan POS vs Sales",
      cond do
        not (unsecured_data_present and annual_sales_data_present) -> "Required exposure/sales data is unavailable"
        unsecured_rule_pass -> "Unsecured exposure is within policy threshold"
        true -> "Unsecured exposure exceeds policy threshold"
      end,
      if(unsecured_rule_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
      if(unsecured_data_present and annual_sales_data_present, do: "Computed unsecured POS = #{format_num.(unsecured_pos)}; policy cap (25% of annual sales) = #{format_num.(unsecured_threshold)}", else: "Please capture unsecured outstanding amounts and GST sales analysis")
    ],
    [
      "Ledger Checked against Bank Statements",
      cond do
        not ledger_data_present -> "Bank account data is unavailable"
        ledger_bank_statement_pass -> "Ledger verification evidence is available"
        true -> "Ledger verification evidence is not available"
      end,
      if(ledger_bank_statement_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
      if(ledger_data_present, do: "Validation based on presence of Account Number in bank account records", else: "Please add bank account records before ledger validation")
    ]
  ]

  eligibility_rows = [
    [
      "Limit Required for the Anchor",
      format_num.(limit_required),
      if(limit_required_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
      if(limit_required_data_present, do: "Avg Purchases from Anchor (#{format_num.(avg_purchases_anchor)}) * Sales Multiplier (#{format_num.(sales_multiplier)}) * Tranche Period Days (#{format_num.(tranche_days)}) / 360", else: "Please capture average purchases, sales multiplier and tranche tenure")
    ],
    [
      "Eligible Limit for the Anchor",
      format_num.(eligible_limit),
      if(eligible_limit_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
      if(eligible_limit_data_present, do: "Limit Required (#{format_num.(limit_required)}) * Bureau Score Multiplier (#{format_num.(bureau_multiplier)}) * Banking Score Multiplier (#{format_num.(banking_multiplier)})", else: "Please ensure limit-required inputs and credit score are available")
    ]
  ]

  foundational_rows = [
    ["KYC/KYB Verification", cond do not kyc_data_present -> "KYC/KYB records are unavailable"; kyc_pass -> "KYC/KYB verified"; true -> "KYC/KYB verification is incomplete" end, if(kyc_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(kyc_data_present, do: "Verified records #{kyc_verified_count}/#{length(kyc_infos)}", else: "Please upload and verify KYC/KYB records")],
    ["Business Vintage", cond do not business_vintage_data_present -> "Business vintage data is unavailable"; business_vintage_pass -> "Business vintage is within policy threshold"; true -> "Business vintage is below policy threshold" end, if(business_vintage_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(business_vintage_data_present, do: "Years in business = #{format_num.(business_vintage_years)} (required >= 3)", else: "Please capture years in business in Business Info")]
  ]

  bureau_rows = [
    ["Credit History Check", cond do not credit_history_data_present -> "Credit history inputs are unavailable"; credit_history_pass -> "Credit history evidence is satisfactory"; true -> "Credit history evidence is not satisfactory" end, if(credit_history_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(credit_history_data_present, do: "Requires at least one CC/OD account with age > 6 months and balance > 50,000", else: "Please capture account type, age and balance in Bank Accounts")],
    ["Credit Score", cond do not credit_score_data_present -> "Credit score data is unavailable"; credit_score_pass -> "Credit score is within policy threshold"; true -> "Credit score is below policy threshold" end, if(credit_score_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(credit_score_data_present, do: "Observed credit score = #{format_num.(credit_score)} (minimum required 725)", else: "Please capture credit score in Credit Information")],
    ["Write-Off/Overdue Check", cond do not write_off_data_present -> "Write-off / severe overdue marker is unavailable"; write_off_overdue_pass -> "No adverse write-off/90+ DPD signals observed"; true -> "Adverse write-off/90+ DPD signals observed" end, if(write_off_overdue_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(write_off_data_present, do: "Evaluated from bureau UDF marker: 'Write-off / DBT / LSS / settled OR Account is > 90 dpd'", else: "Please capture write-off / 90+ DPD marker in Credit Information UDF")],
    ["Overdue Payment Check", cond do not overdue_data_present -> "Overdue frequency marker is unavailable"; overdue_payment_pass -> "Overdue behaviour is within acceptable range"; true -> "Overdue behaviour is outside acceptable range" end, if(overdue_payment_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(overdue_data_present, do: "Evaluated from bureau UDF marker: 'No of times Overdue > 30 dpd < 90 dpd over last 12m'", else: "Please capture overdue frequency marker in Credit Information UDF")],
    ["Legal Issue Check", cond do not legal_data_present -> "Legal issue marker is unavailable"; legal_issue_pass -> "No adverse legal bureau flags observed"; true -> "Adverse legal bureau flags observed" end, if(legal_issue_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(legal_data_present, do: "Evaluated from bureau UDF marker: 'Suite Filed (SF), Willful Default (WD) etc over 36 months'", else: "Please capture legal issue marker in Credit Information UDF")]
  ]

  banking_sales_rows = [
    ["Cash Flow Validation", cond do not cash_flow_data_present -> "Cash flow data is unavailable"; cash_flow_pass -> "Cash flow is within policy threshold"; true -> "Cash flow is below policy threshold" end, if(cash_flow_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(cash_flow_data_present, do: "Aggregate average bank balance = #{format_num.(avg_bank_balance)} (required >= 100000)", else: "Please capture average bank balance in Banking Analysis")],
    ["Sales Verification", cond do not annual_sales_data_present -> "Sales data is unavailable"; sales_verification_pass -> "Sales threshold is met"; true -> "Sales threshold is not met" end, if(sales_verification_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(annual_sales_data_present, do: "Annual sales from GST analysis = #{format_num.(annual_sales)}", else: "Please capture GST sales analysis values")],
    ["Monthly Transaction Check", cond do not monthly_transaction_data_present -> "Monthly transaction data is unavailable"; monthly_transaction_pass -> "Transaction behaviour is within policy threshold"; true -> "Transaction behaviour is below policy threshold" end, if(monthly_transaction_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(monthly_transaction_data_present, do: "Requires >= 5 debits and >= 10 credits in monthly banking analysis", else: "Please capture debit and credit transaction counts in Banking Analysis")]
  ]

  {entity_name, counterparty_rows, eligibility_rows, foundational_rows, bureau_rows, banking_sales_rows}
end

info =
  if length(entity_records) == 0 do
    info
    |> check("SUPPLY CHAIN - OVERALL", :failed)
    |> summary(["SUPPLY CHAIN - OVERALL", "", [application_attachment_export, "Download", [files]]], :table, [
      summary_title |
        [["Entities", "No applicant entities found", ["badge-warning", "Deviation"], "Create company / partnership / sole proprietorship details first"]]
    ])
  else
    Enum.reduce(entity_records, info, fn rec, acc ->
      {name, counterparty_rows, eligibility_rows, foundational_rows, bureau_rows, banking_sales_rows} = build_rows.(rec)

      counterparty_failed = Enum.any?(counterparty_rows, fn [_, _, status, _] -> status == ["badge-warning", "Deviation"] end)
      foundational_failed = Enum.any?(foundational_rows, fn [_, _, status, _] -> status == ["badge-warning", "Deviation"] end)
      bureau_failed = Enum.any?(bureau_rows, fn [_, _, status, _] -> status == ["badge-warning", "Deviation"] end)
      eligibility_failed = Enum.any?(eligibility_rows, fn [_, _, status, _] -> status == ["badge-warning", "Deviation"] end)
      banking_sales_failed = Enum.any?(banking_sales_rows, fn [_, _, status, _] -> status == ["badge-warning", "Deviation"] end)

      # Action rows (bre_reference.exs 4180–4194): badge + form upload + encoded AST
      foundational_with_action =
        foundational_rows ++
          [
            [
              "Manage KYC / KYB",
              "Add/Edit KYC information",
              ["badge-info", "Action"],
              ["form", "Upload", unified_kyc_info_action_encoded]
            ]
          ]

      bureau_with_action =
        bureau_rows ++
          [
            [
              "Manage Credit Info",
              "Add/Edit Credit Information",
              ["badge-info", "Action"],
              ["form", "Upload", unified_credit_info_action_encoded]
            ]
          ]

      banking_sales_with_action =
        banking_sales_rows ++
          [
            [
              "Manage Bank Accounts",
              "Add/Edit Bank Account Information",
              ["badge-info", "Action"],
              ["form", "Upload", unified_bank_account_action_encoded]
            ]
          ]

      acc
      |> check("COUNTERPARTY CHECKS - " <> name, if(counterparty_failed, do: :failed, else: :passed))
      |> check("FOUNDATIONAL CHECKS - " <> name, if(foundational_failed, do: :failed, else: :passed))
      |> check("BUREAU CHECKS - " <> name, if(bureau_failed, do: :failed, else: :passed))
      |> check("ELIGIBILITY CHECK - " <> name, if(eligibility_failed, do: :failed, else: :passed))
      |> check("BANKING & SALES CHECKS - " <> name, if(banking_sales_failed, do: :failed, else: :passed))
      |> summary(["COUNTERPARTY CHECKS - " <> name, "", [application_attachment_export, "Download", [download_bundle.(files_for_entity_section.(rec, :counterparty))]]], :table, [summary_title | counterparty_rows])
      |> summary(["FOUNDATIONAL CHECKS - " <> name, "", [application_attachment_export, "Download", [download_bundle.(files_for_entity_section.(rec, :foundational))]]], :table, [summary_title | foundational_with_action])
      |> summary(["BUREAU CHECKS - " <> name, "", [application_attachment_export, "Download", [download_bundle.(files_for_entity_section.(rec, :bureau))]]], :table, [summary_title | bureau_with_action])
      |> summary(["ELIGIBILITY CHECK - " <> name, "", [application_attachment_export, "Download", [download_bundle.(files_for_entity_section.(rec, :eligibility))]]], :table, [summary_title | eligibility_rows])
      |> summary(["BANKING & SALES CHECKS - " <> name, "", [application_attachment_export, "Download", [download_bundle.(files_for_entity_section.(rec, :banking_sales))]]], :table, [summary_title | banking_sales_with_action])
    end)
  end

info =
  info
  |> check(
    "Overall SOA",
    if(bre_sanction_minor == nil or bre_facility_within_sanction?, do: :passed, else: :failed)
  )
  |> summary("Overall SOA", :table, [invoice_facility_summary_title | invoice_facility_rows])
