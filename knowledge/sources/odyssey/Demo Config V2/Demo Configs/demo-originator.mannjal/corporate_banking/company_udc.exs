alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
import Dash.Automation.Helpers.DocumentExportHelper
import Dash.Automation.Helpers.JqHelper
# Ensure custom demo-layout keys are pre-created as atoms.
# Dynamic form rendering uses `binary_to_existing_atom/1`, which requires
# the atom to already exist in the VM even for demo-only fields.
demo_layout_field_atoms = [
  :summary_note_version,
  :summary_note_executive_summary,
  :summary_note_key_risks,
  :summary_note_decision,
  :summary_note_reviewer_remarks,
  :commercial_doc_type,
  :commercial_doc_version,
  :commercial_doc_negotiation_round,
  :commercial_doc_client_status,
  :commercial_doc_internal_notes,
  :dd_invoice_number,
  :dd_invoice_amount,
  :dd_invoice_due_date,
  :dd_invoice_status,
  :dd_invoice_payment_reference,
  :aml_provider,
  :aml_reference_id,
  :aml_hit_status,
  :pep_match_status,
  :aml_risk_outcome,
  :aml_reviewer_notes,
  :legal_registry_source,
  :legal_registry_status,
  :legal_borrowing_power_status,
  :legal_signoff_status,
  :legal_review_notes,
  :closure_item,
  :closure_owner,
  :closure_due_date,
  :closure_status,
  :closure_blocker,
  :closure_notes,
  :deviation_code,
  :policy_reference,
  :deviation_severity,
  :mitigant_owner,
  :mitigant_due_date,
  :deviation_approval_status,
  :uw_projected_revenue,
  :uw_projected_ebitda,
  :uw_total_debt,
  :uw_annual_debt_obligation,
  :uw_model_owner,
  :uw_notes,
  :cc_meeting_date,
  :cc_decision,
  :cc_conditions_count,
  :cc_query_count,
  :cc_deviation_flag,
  :cc_remarks,
  :cad_artifact_type,
  :cad_document_version,
  :cad_owner,
  :cad_review_status,
  :cad_esign_status,
  :cad_notes,
  :cad_fee_type,
  :cad_fee_amount,
  :cad_fee_due_date,
  :cad_fee_invoice_status,
  :cad_fee_reference,
  :dn_note_number,
  :dn_validation_status,
  :dn_approved_amount,
  :dn_approval_status,
  :dn_disbursement_date,
  :dn_remarks,
  :tranche_number,
  :tranche_amount,
  :tranche_prereq_status,
  :tranche_release_status,
  :tranche_approved_by,
  :tranche_remarks
]

create_company_action_ast = quote do
  fn application, _user ->
    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    # Generate unique ID for table_form to avoid duplicate ID errors when same action is used multiple times
    app_id = Map.get(application, :id) || Map.get(application, "id") || :new
    unique_id = "table_form_company_#{app_id}_#{System.unique_integer([:positive])}"
    create_company_layout = [
      ["name", "Name", "string"],
      ["email", "Email", "string"],
      ["alternate_mobile_number", "Alternate mobile number", "string"],
      ["applicant_type", "Applicant Type", ["options", ["Applicant", "CoApplicant", "Guarnator"]]],
      ["mobile_number", "Mobile number", "string"],
      ["registration_date", "Registration date", "date"],
      ["attachments", "Attachments", "files"]
    ]

    table_form =
      [
        "table_form",
        %{
          id: unique_id,
          title: "Companies",
          records: companies,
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
            %{label: "Name", render: fn record ->
                Map.get(record, :name) ||
                  Map.get(record, "name") ||
                  "—"
              end},
            %{label: "Applicant Type", render: fn record ->
                Map.get(record, :applicant_type) ||
                  Map.get(record, "applicant_type") ||
                  "—"
              end},
            %{label: "Date of Incorporation", render: fn record ->
                case Map.get(record, :registration_date) || Map.get(record, "registration_date") do
                  %Date{} = date -> Date.to_iso8601(date)
                  %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                  nil -> "—"
                  other -> to_string(other)
                end
              end},
            %{label: "Mobile", render: fn record ->
                Map.get(record, :mobile_number) ||
                  Map.get(record, "mobile_number") ||
                  "—"
              end},
            %{label: "Email", render: fn record ->
                Map.get(record, :email) ||
                  Map.get(record, "email") ||
                  "—"
              end},
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("companies")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.Company.CompanyLive.FormComponent,
              inner_id: "company-" <> to_string((Map.get(application, :id) || Map.get(application, "id")) || :new),
              layout_key: "companies",
              layout: create_company_layout,
              module_assigns: %{
                application_id: Map.get(application, :id) || Map.get(application, "id")
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: Map.get(application, :id) || Map.get(application, "id")
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: Map.get(application, :id) || Map.get(application, "id"),
                  company: record
                }
              }
            end
          }
        }
      ]

    [
      [
        "create_company",
        ["text", "Create Company"],
        [
          "multi",
          [
            ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
            ["text", "Review existing companies and add or edit records.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

application_source_contact_info_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    product = Map.get(application, :product) || Map.get(application, "product")
    records = [application]

    format_text = fn value ->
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
          title: "Application Source and Contact Information",
          records: records,
          row_id: fn rec ->
            rec_id = Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])
            to_string(rec_id)
          end,
          columns: [
            %{
              label: "Lender Unique ID",
              render: fn rec -> format_text.(Map.get(rec, :lender_unique_id) || Map.get(rec, "lender_unique_id")) end
            },
            %{
              label: "Application Type",
              render: fn rec -> format_text.(Map.get(rec, :primary_borrower) || Map.get(rec, "primary_borrower")) end
            },
            %{
              label: "Primary Borrower Phone",
              render: fn rec ->
                format_text.(Map.get(rec, :primary_borrower_phone_number) || Map.get(rec, "primary_borrower_phone_number"))
              end
            },
            %{
              label: "Branch Name",
              render: fn rec -> format_text.(Map.get(rec, :branch_name) || Map.get(rec, "branch_name")) end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("application")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.ProductApplicationLive.FormComponent,
              inner_id: "application-source-contact-" <> to_string(app_id || :new),
              layout_key: "application",
              module_assigns: %{
                application_id: app_id,
                product: product
              }
            ],
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  application: rec,
                  product: product
                }
              }
            end
          }
        }
      ]

    [
      [
        "application_source_and_contact_information",
        ["text", "Application Source and Contact Information"],
        [
          "multi",
          [
            ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
            ["text", "Review and update all fields under the application section.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

meeting_metadata_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    records =
      case companies do
        [] -> [%{}]
        data -> data
      end

    meeting_metadata_layout = [
      ["meeting_date", "Meeting Date", "date"],
      ["meeting_time", "Meeting Time", "time"],
      ["meeting_link", "Meeting Link", "string"],
      ["invitees", "Invitees", ["options", ["this will contain options"]]]
    ]

    format_text = fn value ->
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
          title: "Meeting Metadata",
          records: records,
          row_id: fn rec ->
            rec_id = Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])
            to_string(rec_id)
          end,
          columns: [
            %{
              label: "Company",
              render: fn rec -> format_text.(Map.get(rec, :name) || Map.get(rec, "name")) end
            },
            %{
              label: "Meeting Date",
              render: fn rec -> format_text.(Map.get(rec, :meeting_date) || Map.get(rec, "meeting_date")) end
            },
            %{
              label: "Meeting Time",
              render: fn rec -> format_text.(Map.get(rec, :meeting_time) || Map.get(rec, "meeting_time")) end
            },
            %{
              label: "Meeting Link",
              render: fn rec -> format_text.(Map.get(rec, :meeting_link) || Map.get(rec, "meeting_link")) end
            },
            %{
              label: "Invitees",
              render: fn rec -> format_text.(Map.get(rec, :invitees) || Map.get(rec, "invitees")) end
            }
          ],
          form: %{
            action_form: [
              target_module: DashWeb.Company.CompanyLive.FormComponent,
              inner_id: "meeting-metadata-" <> to_string(app_id || :new),
              layout_key: "companies",
              layout: meeting_metadata_layout,
              module_assigns: %{
                application_id: app_id
              }
            ],
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  company: rec
                }
              }
            end
          }
        }
      ]

    [
      [
        "meeting_metadata",
        ["text", "Meeting Metadata"],
        [
          "multi",
          [
            ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
            ["text", "Capture meeting date, time, link and invitees.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

preliminary_observations_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    records =
      case companies do
        [] -> [%{}]
        data -> data
      end

    preliminary_layout = [
      ["preliminary_observations", "Preliminary Observations", "string"],
      ["attachments", "Attachments", "files"]
    ]

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_attachments = fn value ->
      cond do
        is_map(value) and map_size(value) > 0 -> "#{map_size(value)} file(s)"
        is_list(value) and length(value) > 0 -> "#{length(value)} file(s)"
        true -> "-"
      end
    end

    table_form =
      [
        "table_form",
        %{
          title: "Preliminary Observations",
          records: records,
          row_id: fn rec ->
            rec_id = Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])
            to_string(rec_id)
          end,
          columns: [
            %{
              label: "Company",
              render: fn rec -> format_text.(Map.get(rec, :name) || Map.get(rec, "name")) end
            },
            %{
              label: "Preliminary Observations",
              render: fn rec -> format_text.(Map.get(rec, :preliminary_observations) || Map.get(rec, "preliminary_observations")) end
            },
            %{
              label: "Attachments",
              render: fn rec -> format_attachments.(Map.get(rec, :attachments) || Map.get(rec, "attachments")) end
            }
          ],
          form: %{
            action_form: [
              target_module: DashWeb.Company.CompanyLive.FormComponent,
              inner_id: "preliminary-observations-" <> to_string(app_id || :new),
              layout_key: "companies",
              layout: preliminary_layout,
              module_assigns: %{
                application_id: app_id
              }
            ],
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  company: rec
                }
              }
            end
          }
        }
      ]

    [
      [
        "preliminary_observations",
        ["text", "Preliminary Observations"],
        [
          "multi",
          [
            ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
            ["text", "Capture preliminary observations and upload supporting files.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

loan_requirement_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    loan_requirement = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement")

    records =
      cond do
        is_map(loan_requirement) and map_size(loan_requirement) > 0 -> [loan_requirement]
        is_list(loan_requirement) -> loan_requirement
        true -> []
      end

    loan_requirement_layout =
      DashWeb.LoanRequirementLive.Utils.default_layout()
      |> Enum.filter(fn
        ["affordable_emi" | _] -> false
        _ -> true
      end)

    format_text = fn value ->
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
          title: "Funding Requirement",
          records: records,
          row_id: fn rec ->
            rec_id = Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])
            to_string(rec_id)
          end,
          columns: [
            %{
              label: "Applied Loan Amount",
              render: fn rec -> format_text.(Map.get(rec, :applied_loan_amount) || Map.get(rec, "applied_loan_amount")) end
            },
            %{
              label: "Applied Loan Tenure",
              render: fn rec -> format_text.(Map.get(rec, :applied_loan_tenure) || Map.get(rec, "applied_loan_tenure")) end
            },
            %{
              label: "Applied Loan Interest",
              render: fn rec -> format_text.(Map.get(rec, :applied_loan_interest) || Map.get(rec, "applied_loan_interest")) end
            },
            %{
              label: "End Use",
              render: fn rec -> format_text.(Map.get(rec, :end_use) || Map.get(rec, "end_use")) end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("loan_requirement")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.LoanRequirementLive.FormComponent,
              inner_id: "loan-requirement-" <> to_string(app_id || :new),
              layout_key: "loan_requirement",
              layout: loan_requirement_layout,
              module_assigns: %{
                application_id: app_id
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: app_id
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  loan_requirement: rec
                }
              }
            end
          }
        }
      ]

    [
      [
        "loan_requirement",
        ["text", "Funding Requirement"],
        [
          "multi",
          [
            ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
            ["text", "Capture loan requirement fields excluding Affordable EMI.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

company_business_info_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)

        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        business_info =
          Map.get(company, :company_business_info) ||
            Map.get(company, "company_business_info") ||
            []

        business_records =
          cond do
            is_list(business_info) -> business_info
            is_map(business_info) -> [business_info]
            true -> []
          end

        # Get attachments from ALL possible locations - SIMPLIFIED approach
        # CRITICAL: Attachments uploaded via AttachmentHelpers.column("company_business_info")
        # are stored in application.attachments["company_business_info"] as a nested map

        company_attachments = Map.get(company, :attachments) || Map.get(company, "attachments") || %{}
        application_attachments_raw = Map.get(application, :attachments) || Map.get(application, "attachments") || %{}

        # Extract business_info attachments from application.attachments - THIS IS WHERE THEY ARE STORED
        app_business_attachments = case application_attachments_raw do
          atts when is_map(atts) ->
            Map.get(atts, "company_business_info") ||
            Map.get(atts, :company_business_info) ||
            %{}
          _ -> %{}
        end

        # Get direct attachments from business_info records
        direct_business_attachments = business_records
        |> Enum.reduce(%{}, fn bi, acc ->
          bi_att = Map.get(bi, :attachments) || Map.get(bi, "attachments") || %{}
          case bi_att do
            map when is_map(map) -> Map.merge(acc, map)
            list when is_list(list) ->
              list
              |> Enum.with_index()
              |> Enum.reduce(acc, fn {item, idx}, acc2 ->
                case item do
                  att_map when is_map(att_map) -> Map.put(acc2, to_string(idx), att_map)
                  filename when is_binary(filename) -> Map.put(acc2, to_string(idx), %{"client_name" => filename})
                  _ -> acc2
                end
              end)
            _ -> acc
          end
        end)

        # Combine business_info attachments - app_business_attachments is PRIMARY source
        business_info_attachments = app_business_attachments
        |> Map.merge(direct_business_attachments)

        # Get attachments from company_financial_info and all nested financial records
        financial_info = Map.get(company, :company_financial_info) || Map.get(company, "company_financial_info") || %{}
        financial_info_list = cond do
          is_list(financial_info) -> financial_info
          is_map(financial_info) -> [financial_info]
          true -> []
        end
        financial_info_attachments = financial_info_list
        |> Enum.reduce(%{}, fn fi, acc ->
          # Get direct attachments from financial_info
          fi_att = Map.get(fi, :attachments) || Map.get(fi, "attachments") || %{}
          acc1 = case fi_att do
            map when is_map(map) -> Map.merge(acc, map)
            _ -> acc
          end

          # Get attachments from nested ITR records
          itr_records = Map.get(fi, :company_itr_and_financials) || Map.get(fi, "company_itr_and_financials") || []
          itr_list = cond do
            is_list(itr_records) -> itr_records
            is_map(itr_records) -> [itr_records]
            true -> []
          end
          itr_attachments = itr_list
          |> Enum.map(fn itr ->
            Map.get(itr, :attachments) || Map.get(itr, "attachments") || %{}
          end)
          |> Enum.reduce(acc1, fn att_map, acc2 ->
            case att_map do
              map when is_map(map) -> Map.merge(acc2, map)
              _ -> acc2
            end
          end)

          # Get attachments from nested P&L, Balance Sheet, Assets, Liabilities, GST records
          nested_sections = [
            Map.get(fi, :company_profit_and_loss_accounts) || Map.get(fi, "company_profit_and_loss_accounts") || [],
            Map.get(fi, :company_balance_sheets) || Map.get(fi, "company_balance_sheets") || [],
            Map.get(fi, :company_assets) || Map.get(fi, "company_assets") || [],
            Map.get(fi, :company_liabilities) || Map.get(fi, "company_liabilities") || [],
            Map.get(fi, :company_gst_returns) || Map.get(fi, "company_gst_returns") || []
          ]

          Enum.reduce(nested_sections, itr_attachments, fn section, acc3 ->
            section_list = cond do
              is_list(section) -> section
              is_map(section) -> [section]
              true -> []
            end
            section_attachments = section_list
            |> Enum.map(fn rec ->
              Map.get(rec, :attachments) || Map.get(rec, "attachments") || %{}
            end)
            |> Enum.reduce(acc3, fn att_map, acc4 ->
              case att_map do
                map when is_map(map) -> Map.merge(acc4, map)
                _ -> acc4
              end
            end)
            section_attachments
          end)
        end)

        # Get attachments from company_kyc_info
        kyc_info = Map.get(company, :company_kyc_info) || Map.get(company, "company_kyc_info") || []
        kyc_info_list = cond do
          is_list(kyc_info) -> kyc_info
          is_map(kyc_info) -> [kyc_info]
          true -> []
        end
        kyc_info_attachments = kyc_info_list
        |> Enum.map(fn ki ->
          Map.get(ki, :attachments) || Map.get(ki, "attachments") || %{}
        end)
        |> Enum.reduce(%{}, fn att_map, acc ->
          case att_map do
            map when is_map(map) -> Map.merge(acc, map)
            _ -> acc
          end
        end)

        # Get attachments from company_credit_info
        credit_info = Map.get(company, :company_credit_info) || Map.get(company, "company_credit_info") || []
        credit_info_list = cond do
          is_list(credit_info) -> credit_info
          is_map(credit_info) -> [credit_info]
          true -> []
        end
        credit_info_attachments = credit_info_list
        |> Enum.map(fn ci ->
          Map.get(ci, :attachments) || Map.get(ci, "attachments") || %{}
        end)
        |> Enum.reduce(%{}, fn att_map, acc ->
          case att_map do
            map when is_map(map) -> Map.merge(acc, map)
            _ -> acc
          end
        end)

        # Get attachments from company_verification_details
        verification_details = Map.get(company, :company_verification_details) || Map.get(company, "company_verification_details") || []
        verification_details_list = cond do
          is_list(verification_details) -> verification_details
          is_map(verification_details) -> [verification_details]
          true -> []
        end
        verification_details_attachments = verification_details_list
        |> Enum.map(fn vd ->
          Map.get(vd, :attachments) || Map.get(vd, "attachments") || %{}
        end)
        |> Enum.reduce(%{}, fn att_map, acc ->
          case att_map do
            map when is_map(map) -> Map.merge(acc, map)
            _ -> acc
          end
        end)

        # Get attachments from company_bank_account (if exists)
        bank_accounts = Map.get(company, :company_bank_account) || Map.get(company, "company_bank_account") || []
        bank_accounts_list = cond do
          is_list(bank_accounts) -> bank_accounts
          is_map(bank_accounts) -> [bank_accounts]
          true -> []
        end
        bank_accounts_attachments = bank_accounts_list
        |> Enum.map(fn ba ->
          Map.get(ba, :attachments) || Map.get(ba, "attachments") || %{}
        end)
        |> Enum.reduce(%{}, fn att_map, acc ->
          case att_map do
            map when is_map(map) -> Map.merge(acc, map)
            _ -> acc
          end
        end)

        # Combine ALL attachments from all sections
        # CRITICAL: application.attachments["company_business_info"] contains business_info attachments
        # We need to ensure this nested structure is properly extracted
        all_attachments = company_attachments
        |> Map.merge(application_attachments_raw)  # Contains application.attachments["company_business_info"] as nested key
        |> Map.merge(business_info_attachments)  # Explicitly add business_info attachments (from app_business_attachments)
        |> Map.merge(financial_info_attachments)
        |> Map.merge(kyc_info_attachments)
        |> Map.merge(credit_info_attachments)
        |> Map.merge(verification_details_attachments)
        |> Map.merge(bank_accounts_attachments)

        # DEBUG: Ensure business_info attachments are in all_attachments
        # The structure should be: all_attachments["company_business_info"] = %{...} OR
        # all_attachments directly contains the business_info attachments if merged from business_info_attachments

        # Flatten attachment names - EXACT NDC PATTERN
        # This extracts ALL client_name values from ALL nested structures
        # Wrapped in try-catch to prevent any evaluation errors
        attachment_names = try do
          case all_attachments do
            at when is_map(at) ->
              Enum.reduce(at, [], fn {_k, v}, acc ->
                cond do
                  # Direct client_name (PRIMARY case - matches NDC exactly)
                  is_map(v) and Map.has_key?(v, "client_name") ->
                    name = String.downcase(Map.get(v, "client_name") || "")
                    if name != "", do: [name | acc], else: acc
                  is_map(v) and Map.has_key?(v, :client_name) ->
                    name = String.downcase(Map.get(v, :client_name) || "")
                    if name != "", do: [name | acc], else: acc

                  # Nested application_attachment structure
                  is_map(v) and Map.has_key?(v, "application_attachment") ->
                    nested = get_in(v, ["application_attachment", "attachment"]) || %{}
                    nested_names =
                      nested
                      |> Map.values()
                      |> Enum.map(fn att -> String.downcase(Map.get(att, "client_name") || Map.get(att, :client_name) || "") end)
                      |> Enum.filter(fn n -> n != "" end)
                    nested_names ++ acc

                  # Nested attachment structure
                  is_map(v) and Map.has_key?(v, :attachment) ->
                    nested = Map.get(v, :attachment) || %{}
                    nested_names =
                      nested
                      |> Map.values()
                      |> Enum.map(fn att -> String.downcase(Map.get(att, "client_name") || Map.get(att, :client_name) || "") end)
                      |> Enum.filter(fn n -> n != "" end)
                    nested_names ++ acc

                  # Recursively process nested maps WITHOUT client_name (for business_info nested structure)
                  # This handles application.attachments["company_business_info"] = %{"uuid" => %{"client_name" => "file.pdf"}}
                  is_map(v) ->
                    # Extract from all values in the nested map
                    nested_values = Map.values(v)
                    nested_result = Enum.reduce(nested_values, acc, fn nested_val, nested_acc ->
                      case nested_val do
                        nested_map when is_map(nested_map) ->
                          # Check if nested map has client_name
                          client_name = Map.get(nested_map, "client_name") || Map.get(nested_map, :client_name)
                          case client_name do
                            name when is_binary(name) and name != "" ->
                              [String.downcase(name) | nested_acc]
                            _ ->
                              # No client_name, go one level deeper
                              deeper_values = Map.values(nested_map)
                              Enum.reduce(deeper_values, nested_acc, fn deeper_val, deeper_acc ->
                                case deeper_val do
                                  deeper_map when is_map(deeper_map) ->
                                    deeper_name = Map.get(deeper_map, "client_name") || Map.get(deeper_map, :client_name)
                                    case deeper_name do
                                      name when is_binary(name) and name != "" ->
                                        [String.downcase(name) | deeper_acc]
                                      _ -> deeper_acc
                                    end
                                  _ -> deeper_acc
                                end
                              end)
                          end
                        _ -> nested_acc
                      end
                    end)
                    nested_result

                  # String value (filename)
                  is_binary(v) ->
                    [String.downcase(v) | acc]

                  true ->
                    acc
                end
              end)
            _ -> []
          end
          |> Enum.uniq()
          |> Enum.filter(fn n -> n != "" end)
        rescue
          _ -> []
        end

        # Function to check if attachment exists for given keywords (NDC style)
        has_attachment_for = fn keywords ->
          kw = Enum.map(keywords, &String.downcase/1)
          Enum.any?(attachment_names, fn name ->
            Enum.any?(kw, fn k -> String.contains?(name, k) end)
          end)
        end

        # Document checklist with keywords for each document (NDC style)
        # Keywords are designed to match common filename patterns
        document_checklist_with_keywords = [
          {"Audited Financials for last 3 years along with audit report (Standalone & Consolidated if applicable)", ["audited", "financial", "audit", "financ"]},
          {"Provisional Financials for FY25", ["provisional", "financial", "fy25", "financ"]},
          {"Projected Financials for the next 3 Years", ["projected", "financial", "projection", "financ"]},
          {"Brief background of Directors and Promoters/Partners / Business Model – write up", ["background", "director", "promoter", "business", "model"]},
          {"Details of company products, revenue channel and month wise/geography wise sale details – Write up", ["product", "revenue", "sale", "geography"]},
          {"Operational figures (Branch matrix / segment matrix / sale count etc.) – FY25", ["operational", "branch", "segment", "matrix"]},
          {"Month on Month debtor, creditor figures and Inventory figures along with ageing – For previous 6 months", ["debtor", "creditor", "inventory", "ageing"]},
          {"Stock statement for previous 6 months (if shared with other bankers)", ["stock", "statement"]},
          {"Bank statements for FY25 of all the banks where turnover of the company and repayment is routed", ["bank", "statement", "fy25", "stat"]},
          {"GST returns for FY25 (GSTR-3B)", ["gst", "gstr", "return", "returns", "fy25", "gstr3b"]},
          {"Shareholding Pattern on fully diluted basis – latest", ["shareholding", "pattern", "share"]},
          {"Details for TOP 10 customers and Suppliers and nature and amount of transaction with them during FY25", ["customer", "supplier", "top", "transaction"]},
          {"Details for TOP 10 Debtors and Creditors O/s as of June-25", ["debtor", "creditor", "top", "june"]},
          {"UDYAM Registration certificate, if registered", ["udyam", "registration", "certificate"]},
          {"Fund Raised in FY25 (Investors name and valuation details), and Fund raise plan for FY26 and Investors details", ["fund", "raise", "investor", "valuation", "fy25", "fy26"]},
          {"Break up of Cash and Cash equivalents as of June-25 – Lien and on-lien details", ["cash", "equivalent", "lien", "june"]},
          {"Latest debt profile of the company along with sanction letters and repayment schedule", ["debt", "profile", "sanction", "repayment", "schedule"]}
        ]

        # Update document_checklist to use the new structure
        document_checklist = Enum.map(document_checklist_with_keywords, fn {doc_name, _keywords} -> doc_name end)


        # Merge existing checklist with document list (using NDC-style keyword matching)
        final_checklist_records = document_checklist_with_keywords
        |> Enum.with_index(1)
        |> Enum.map(fn {{doc_name, keywords}, index} ->
          # Check document presence using NDC-style keyword matching
          status = if has_attachment_for.(keywords), do: "Present", else: "Not Present"

          # Create a unique ID for the record
          record_id = "checklist-#{company_id}-#{index}"

          %{
            "sr_no" => index,
            "document_name" => doc_name,
            "status" => status,
            "id" => record_id,
            "udf_key" => "operational_doc_#{index}_status"
          }
        end)

        # Document checklist summary table (read-only, status auto-determined)
        # Convert records to table format
        checklist_headers = ["Sr. No.", "Document Name", "Status"]

        checklist_rows = final_checklist_records
        |> Enum.map(fn record ->
          sr_no = Map.get(record, "sr_no") || Map.get(record, :sr_no) || "—"
          doc_name = Map.get(record, "document_name") || Map.get(record, :document_name) || "—"

          # Get and clean status
          raw_status = Map.get(record, "status") || Map.get(record, :status) || "Not Present"

          # Clean status - remove any badge prefixes
          clean_status = raw_status
          |> to_string()
          |> String.replace(~r/^badge-\w+\s*/i, "")
          |> String.replace("badge-success", "")
          |> String.replace("badge-error", "")
          |> String.replace("badge-info", "")
          |> String.replace(",", "")
          |> String.trim()

          # Determine final status
          normalized_status = cond do
            clean_status == "Present" -> "Present"
            clean_status == "Not Present" -> "Not Present"
            String.contains?(clean_status, "Not Present") -> "Not Present"
            String.contains?(clean_status, "Present") -> "Present"
            true -> "Not Present"
          end

          # Format status with badge
          status_display = case normalized_status do
            "Present" -> ["badge-success", "Present"]
            "Not Present" -> ["badge-error", "Not Present"]
            _ -> ["badge-info", normalized_status]
          end

          [sr_no, doc_name, status_display]
        end)

        checklist_table = ["table", ["Operational Documents Checklist", [checklist_headers | checklist_rows]]]

        table_form =
          [
            "table_form",
            %{
              title: "Business Information",
              records: business_records,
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
                %{label: "Business Name", render: fn record ->
                    Map.get(record, :business_name) ||
                      Map.get(record, "business_name") ||
                      "—"
                  end},
                %{label: "Nature of Business", render: fn record ->
                    Map.get(record, :nature_of_business) ||
                      Map.get(record, "nature_of_business") ||
                      "—"
                  end},
                %{label: "Years In Business", render: fn record ->
                    value =
                      Map.get(record, :years_in_business) ||
                        Map.get(record, "years_in_business")

                    cond do
                      value in [nil, ""] -> "—"
                      true -> to_string(value)
                    end
                  end},
                %{label: "Employees", render: fn record ->
                    value =
                      Map.get(record, :number_of_employees) ||
                        Map.get(record, "number_of_employees")

                    cond do
                      value in [nil, ""] -> "—"
                      true -> to_string(value)
                    end
                  end},
                %{label: "Office Type", render: fn record ->
                    Map.get(record, :office_type) ||
                      Map.get(record, "office_type") ||
                      "—"
                  end},
                %{label: "Sub Profile", render: fn record ->
                    Map.get(record, :subprofile) ||
                      Map.get(record, "subprofile") ||
                      "—"
                  end},
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("company_business_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.BusinessInfoLive.FormComponent,
                  inner_id: "company-business-info-" <> tab_id,
                  layout_key: "company_business_info",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name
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
                      business_info: record
                    }
                  }
                end
              }
            }
          ]

        [
          "business-info-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
              ["text", "Capture the business profile for this borrower.", [class: "text-xs text-gray-500 pb-2"]],
              ["text", "Business Information", [class: "text-sm font-semibold mb-2"]],
              table_form,
              checklist_table
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies",
            ["text", "No Companies"],
            ["text", "Create a company before adding business information."]
          ]]

        data ->
          data
      end

    [["company-business-info", ["text", "Company Business Information"], ["tabs", tabs]]]
  end
end

company_credit_info_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    tabs =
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
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("company_credit_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.CreditInfoLive.FormComponent,
                  inner_id: "company-credit-info-" <> tab_id,
                  layout_key: "company_credit_info",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name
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
                      credit_info: record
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
              ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
              ["text", "Capture bureau pulls, consents, and scores for this company.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies",
            ["text", "No Companies"],
            ["text", "Create a company before adding credit information."]
          ]]

        data ->
          data
      end

    [["company-credit-info", ["text", "Company Credit Information"], ["tabs", tabs]]]
  end
end

company_existing_loans_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    tabs =
      companies
      |> Enum.flat_map(fn company ->
        credit_infos =
          case Map.get(company, :company_credit_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        credit_infos
        |> Enum.map(fn info ->
          credit_info_id = Map.get(info, :id) || Map.get(info, "id")

          loans =
            case Map.get(info, :company_existing_loans) do
              list when is_list(list) -> list
              %{} = loan -> [loan]
              _ -> []
            end

          company_name =
            Map.get(company, :name) ||
              Map.get(company, "name") ||
              "Company"

          credit_bureau =
            Map.get(info, :credit_bureau) ||
              Map.get(info, "credit_bureau") ||
              "Bureau"

          label =
            [company_name, credit_bureau]
            |> Enum.reject(&is_nil/1)
            |> Enum.join(" • ")

          content =
            [
              "multi",
              [
                ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
                ["text", "Document active obligations and their repayment details.", [class: "text-xs text-gray-500 pb-2"]],
                [
                  "table_form",
                  %{
                    title: "Existing Loans",
                    records: loans,
                    row_id: &(&1.id || Map.get(&1, "id") || to_string(System.unique_integer([:positive]))),
                    columns: [
                      %{label: "Lender", render: fn record -> Map.get(record, :lender_name) || Map.get(record, "lender_name") || "—" end},
                      %{label: "Loan Amount", render: fn record ->
                          case Map.get(record, :loan_amount) || Map.get(record, "loan_amount") do
                            %Money{} = money -> Money.to_string(money)
                            %{amount: amount} -> to_string(amount)
                            nil -> "—"
                            other -> to_string(other)
                          end
                        end},
                      %{label: "Outstanding", render: fn record ->
                          case Map.get(record, :outstanding_amount) || Map.get(record, "outstanding_amount") do
                            %Money{} = money -> Money.to_string(money)
                            %{amount: amount} -> to_string(amount)
                            nil -> "—"
                            other -> to_string(other)
                          end
                        end},
                      %{label: "Status", render: fn record -> Map.get(record, :loan_status) || Map.get(record, "loan_status") || "—" end},
                      %{label: "Monthly EMI", render: fn record ->
                          case Map.get(record, :monthly_obligations) || Map.get(record, "monthly_obligations") do
                            %Money{} = money -> Money.to_string(money)
                            %{amount: amount} -> to_string(amount)
                            nil -> "—"
                            other -> to_string(other)
                          end
                        end},
                      Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("company_existing_loans")
                    ],
                    form: %{
                      action_form: [
                        target_module: DashWeb.Company.ExistingLoansLive.FormComponent,
                        inner_id: "existing-loans-" <> to_string(credit_info_id || :new),
                        layout_key: "company_existing_loans",
                        module_assigns: %{
                          application_id: app_id,
                          company_id: Map.get(company, :id) || Map.get(company, "id"),
                          company_name: company_name,
                          company_credit_info_id: credit_info_id,
                          company_credit_bureau: credit_bureau
                        }
                      ],
                      on_new: fn _ctx ->
                        %{
                          action: :new,
                          module_assigns: %{
                            application_id: app_id,
                            company_id: Map.get(company, :id) || Map.get(company, "id"),
                            company_name: company_name,
                            company_credit_info_id: credit_info_id,
                            company_credit_bureau: credit_bureau
                          }
                        }
                      end,
                      on_edit: fn record, _ctx ->
                        %{
                          action: :edit,
                          module_assigns: %{
                            application_id: app_id,
                            existing_loans: record
                          }
                        }
                      end
                    }
                  }
                ]
              ]
            ]

          [
            "existing-loans-" <> to_string(credit_info_id || :new),
            ["text", label],
            content
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-existing-loans",
            ["text", "No Credit Information"],
            ["text", "Add credit information before recording existing loans."]
          ]]

        data ->
          data
      end

    [["company-existing-loans", ["text", "Existing Loans"], ["tabs", tabs]]]
  end
end

company_kyc_info_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    tabs =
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
                %{label: "Issued By", render: fn record ->
                    Map.get(record, :issued_by) ||
                      Map.get(record, "issued_by") ||
                      "—"
                  end},
                %{label: "Issue Date", render: fn record ->
                    case Map.get(record, :issuing_date) || Map.get(record, "issuing_date") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "—"
                      other -> to_string(other)
                    end
                  end},
                %{label: "Verification Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      "—"
                  end},
                %{label: "Valid Till", render: fn record ->
                    case Map.get(record, :valid_till) || Map.get(record, "valid_till") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "—"
                      other -> to_string(other)
                    end
                  end},
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("company_kyc_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.KycInfoLive.FormComponent,
                  inner_id: "company-kyc-info-" <> tab_id,
                  layout_key: "company_kyc_info",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name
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
                      kyc_info: record
                    }
                  }
                end
              }
            }
          ]

        [
          "kyc-info-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
              ["text", "Track KYB/KYC documents, statuses, and renewals.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies",
            ["text", "No Companies"],
            ["text", "Create a company before adding KYC information."]
          ]]

        data ->
          data
      end

    [["company-kyc-info", ["text", "Company KYC Information"], ["tabs", tabs]]]
  end
end

company_verification_details_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)

        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        verification_details =
          Map.get(company, :company_verification_details) ||
            Map.get(company, "company_verification_details") ||
            []

        verification_records =
          cond do
            is_list(verification_details) -> verification_details
            is_map(verification_details) -> [verification_details]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Verification Details",
              records: verification_records,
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
                %{label: "Type Of Verification", render: fn record ->
                    Map.get(record, :type_of_verification) ||
                      Map.get(record, "type_of_verification") ||
                      "—"
                  end},
                %{label: "Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      "—"
                  end},
                %{label: "Verification On", render: fn record ->
                    case Map.get(record, :verification_on) || Map.get(record, "verification_on") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "—"
                      other -> to_string(other)
                    end
                  end},
                %{label: "Verification By", render: fn record ->
                    Map.get(record, :verification_by) ||
                      Map.get(record, "verification_by") ||
                      "—"
                  end},
                %{label: "Person Contacted", render: fn record ->
                    Map.get(record, :name_of_person_contacted) ||
                      Map.get(record, "name_of_person_contacted") ||
                      "—"
                  end},
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("company_verification_details")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.VerificationDetailsLive.FormComponent,
                  inner_id: "company-verification-details-" <> tab_id,
                  layout_key: "company_verification_details",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name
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
                      verification_details: record
                    }
                  }
                end
              }
            }
          ]

        [
          "verification-details-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
              ["text", "Record field visits, tele-verifications, and comments.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies",
            ["text", "No Companies"],
            ["text", "Create a company before capturing verification details."]
          ]]

        data ->
          data
      end

    [["company-verification-details", ["text", "Company Verification Details"], ["tabs", tabs]]]
  end
end

company_gst_analysis_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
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

    tabs =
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

        gst =
          Map.get(financial_info, :company_gst) ||
            Map.get(financial_info, "company_gst") ||
            %{}

        gst_returns =
          gst
          |> Map.get(:company_gst_returns) ||
            Map.get(gst, "company_gst_returns") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        Enum.flat_map(gst_returns, fn gst_return ->
          return_id = Map.get(gst_return, :id) || Map.get(gst_return, "id")
          gstin = Map.get(gst_return, :gstin) || Map.get(gst_return, "gstin") || "GST"

          analysis =
            Map.get(gst_return, :company_gst_analysis) ||
              Map.get(gst_return, "company_gst_analysis")

          records =
            cond do
              is_list(analysis) -> analysis
              is_map(analysis) -> [analysis]
              true -> []
            end

          if financial_info_id in [nil, ""] or return_id in [nil, ""] do
            []
          else
            table_form =
              [
                "table_form",
                %{
                  title: "GST Analysis",
                  records: records,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Gross Sales", render: fn record ->
                        format_money.(Map.get(record, :gross_sales) || Map.get(record, "gross_sales"))
                      end},
                    %{label: "Gross Purchases", render: fn record ->
                        format_money.(Map.get(record, :gross_purchases) || Map.get(record, "gross_purchases"))
                      end},
                    %{label: "Total GST Liability", render: fn record ->
                        format_money.(Map.get(record, :total_gst_liability) || Map.get(record, "total_gst_liability"))
                      end},
                    %{label: "Profit After GST %", render: fn record ->
                        Map.get(record, :profit_after_gst_percentage) ||
                          Map.get(record, "profit_after_gst_percentage") ||
                          "—"
                      end},
                    Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("company_gst_analysis")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.Company.CompanyGSTAnalysisLive.FormComponent,
                      inner_id: "company-gst-analysis-" <> to_string(return_id),
                      layout_key: "company_gst_analysis",
                      module_assigns: %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        company_gst_return_id: return_id
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_gst_return_id: return_id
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
                          company_gst_return_id: return_id,
                          company_gst_analysis: record
                        }
                      }
                    end
                  }
                }
              ]

            [[
              "company-gst-analysis-" <> to_string(return_id),
              ["text", Enum.join([company_name, gstin, "GST Analysis"], " • ")],
              [
                "multi",
                [
                  ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
                  ["text", "Review sales, purchases, and liability insights derived from GST data.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]
            ]]
          end
        end)
      end)
      |> case do
        [] ->
          [[
            "no-company-gst-analysis",
            ["text", "No GST Analysis"],
            ["text", "Log GST returns with analysis to review trends and liabilities."],
          ]]

        tabs ->
          tabs
      end

    [["company-gst-analysis", ["text", "Company GST Analysis"], ["tabs", tabs]]]
  end
end

company_financial_info_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      (Map.get(application, :companies) ||
         Map.get(application, "companies") || [])
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end
      |> Enum.reject(fn company ->
        (Map.get(company, :id) || Map.get(company, "id")) in [nil, ""]
      end)

    current_year = Date.utc_today().year

    year_options =
      (current_year - 3)..(current_year + 1)
      |> Enum.map(&to_string/1)

    tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)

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

        itr_records =
          (Map.get(financial_info, :company_itr_and_financials) ||
             Map.get(financial_info, "company_itr_and_financials") || [])
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        company_itr_and_financials_layout =
          DashWeb.Company.CompanyITRAndFinancialsLive.Utils.default_layout()
          |> Enum.map(fn
            ["finance_type" = f, l, _] ->
              [f, l, ["options", ["Audited Financials", "Provisional Financials", "Projected Financials"]]]

            ["financial_year" = f, l, _] ->
              [f, l, ["options", year_options]]

            x ->
              x
          end)
          |> LayoutUtils.attachments_at_bottom()

        content =
          if financial_info_id in [nil, ""] do
            [
              ["text", "Financial Information Required", [class: "text-sm font-semibold text-amber-600 mb-2"]],
              [
                "text",
                "Create company financial information before adding ITR and financials records.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              [
                "table_form",
                %{
                  title: "Company Financial Information",
                  records: [%{}],
                  row_id: fn _ -> to_string(System.unique_integer([:positive])) end,
                  columns: [
                    %{label: "Action", render: fn _ -> "Create financial information" end}
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.Company.CompanyFinancialInfoLive.FormComponent,
                      inner_id: "company-financial-info-" <> tab_id,
                      layout_key: "company_financial_info",
                      module_assigns: %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name
                        }
                      }
                    end,
                    on_edit: fn _record, _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name
                        }
                      }
                    end
                  }
                }
              ]
            ]
          else
            table_form =
              [
                "table_form",
                %{
                  title: "ITR & Financials",
                  records: itr_records,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Financial Year", render: fn record ->
                        Map.get(record, :financial_year) ||
                          Map.get(record, "financial_year") ||
                          "-"
                      end},
                    %{label: "Finance Type", render: fn record ->
                        Map.get(record, :finance_type) ||
                          Map.get(record, "finance_type") ||
                          "-"
                      end},
                    AttachmentHelpers.column("company_itr_and_financials")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.Company.CompanyITRAndFinancialsLive.FormComponent,
                      inner_id: "itr-financials-" <> tab_id,
                      layout_key: "company_itr_and_financials",
                      layout: company_itr_and_financials_layout,
                      module_assigns: %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        company_financial_info_id: financial_info_id
                      }
                    ],
                    on_new: fn _context ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id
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
                          company_financial_info_id:
                            Map.get(record, :company_financial_info_id) ||
                              Map.get(record, "company_financial_info_id") ||
                              financial_info_id,
                          company_itr_and_financials: record
                        }
                      }
                    end
                  }
                }
              ]

            [
              ["text", "Summarise income tax returns and key financial figures.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          end

        [
          "itr-financials-" <> tab_id,
          ["text", company_name],
          ["multi", content]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-itr-financials",
            ["text", "No Companies"],
            ["text", "Create a company before adding ITR and financials."]
          ]]

        data ->
          data
      end

    [["company-itr-financials", ["text", "ITR & Financials"], ["tabs", tabs]]]
  end
end


company_document_esign_action_ast = quote do
  fn application, user ->
    alias Dash.Integrations
    alias Dash.Repo

    # Template configuration
    template_name = "Company Document.docx"
    workflow_name = "#{application.id}-#{template_name}"

    # Fetch workflow status for inline summary display
    {esign_status, workflow_details} =
      case Integrations.get_workflow_details_by_type_and_stub("esign", workflow_name) do
        %{details: details} -> {Map.get(details, "status", "NOT_STARTED"), details}
        _ -> {"NOT_STARTED", %{}}
      end

    contract_name = Map.get(workflow_details, "Document Type", "Company Document")

    status_badge =
      case esign_status do
        "NOT_STARTED" -> ["badge-info", "Not Started"]
        "IN_PROGRESS" -> ["badge-warning", "In Progress"]
        "COMPLETED" -> ["badge-success", "Completed"]
        "FAILED" -> ["badge-error", "Failed"]
        "CANCELLED" -> ["badge-warning", "Cancelled"]
        _ -> ["badge-info", "Unknown"]
      end

    action_text =
      case esign_status do
        "NOT_STARTED" -> "Initiate E-Sign"
        "IN_PROGRESS" -> "View Status"
        "COMPLETED" -> "Download Documents"
        "FAILED" -> "Retry E-Sign"
        "CANCELLED" -> "Restart E-Sign"
        _ -> "Manage Signing"
      end

    # SAFE TEMPLATE EXTRACTION
    template_attachment = try do
      (application.product.export_application_templates || [])
      |> Enum.find_value(fn {key, attachment} ->
        case attachment do
          %{"client_name" => ^template_name} = data -> {key, data}
          _ -> nil
        end
      end)
      |> case do
        {key, data} -> %{key => data}
        nil -> %{}
      end
    rescue
      _ -> %{}
    end

    # Check if template document is present
    if map_size(template_attachment) == 0 do
      [
        [
          "esign_error",
          "Document Template Missing",
          [
            "multi",
            [
              ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
              ["text", "Document template is not present", [class: "text-red-600 font-semibold text-base mb-2"]],
              ["text", "Please ensure the template document '#{template_name}' is configured in the product export templates.", [class: "text-sm text-gray-600"]]
            ]
          ]
        ]
      ]
    else
      # Get companies for signers
      companies =
        Map.get(application, :companies) ||
          Map.get(application, "companies") ||
          []
        |> case do
          list when is_list(list) -> list
          nil -> []
          other -> [other]
        end

      # Helper function to safely extract and validate Aadhar UID from company KYC
      get_aadhar_uid = fn company ->
        kyc_info = Map.get(company, :company_kyc_info) || Map.get(company, "company_kyc_info") || []
        kyc_list = case kyc_info do
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end

        case Enum.find(kyc_list, fn ki ->
          (Map.get(ki, :document_type) || Map.get(ki, "document_type")) == "Aadhar"
        end) do
          nil ->
            {:error, "Aadhar document not found for #{Map.get(company, :name, "company")}"}
          aadhar_doc ->
            case Map.get(aadhar_doc, :document_uid) || Map.get(aadhar_doc, "document_uid") do
              nil ->
                {:error, "Aadhar UID not found for #{Map.get(company, :name, "company")}"}
              uid when is_binary(uid) and byte_size(uid) >= 4 ->
                {:ok, String.slice(uid, -4, 4)}
              uid ->
                {:error, "Invalid Aadhar UID format for #{Map.get(company, :name, "company")}: #{inspect(uid)}"}
            end
        end
      end

      # Helper function to create signer object with validation
      create_signer = fn company, signer_type, x_coordinate, y_coordinate ->
        case get_aadhar_uid.(company) do
          {:ok, last_four_digits} ->
            {:ok, %{
              "signerName" => company |> Map.get(:name) || Map.get(company, "name"),
              "signerEmail" => company |> Map.get(:email) || Map.get(company, "email"),
              "signerMobile" => company |> Map.get(:mobile_number) || Map.get(company, "mobile_number"),
              "signatureType" => "AADHAARESIGN-OTP",
              "cancelBySigner" => true,
              "signerType" => signer_type,
              "uidLastFourDigits" => last_four_digits,
              "signatures" => [
                %{
                  "pageNo" => ["all"],
                  "signaturePosition" => ["customize"],
                  "xCoordinate" => [x_coordinate],
                  "yCoordinate" => [y_coordinate]
                }
              ]
            }}
          {:error, error_msg} ->
            {:error, error_msg}
        end
      end

      # Collect validation errors and valid signers
      validation_errors = []
      valid_signers = []

      # Create signers from companies (limit to first 3 companies)
      {signer_1, validation_errors} = case Enum.at(companies, 0) do
        nil -> {nil, validation_errors}
        company ->
          case create_signer.(company, "company", 236, 60) do
            {:ok, signer} -> {signer, validation_errors}
            {:error, error_msg} -> {nil, [error_msg | validation_errors]}
          end
      end

      {signer_2, validation_errors} = case Enum.at(companies, 1) do
        nil -> {nil, validation_errors}
        company ->
          case create_signer.(company, "company", 431, 80) do
            {:ok, signer} -> {signer, validation_errors}
            {:error, error_msg} -> {nil, [error_msg | validation_errors]}
          end
      end

      {signer_3, validation_errors} = case Enum.at(companies, 2) do
        nil -> {nil, validation_errors}
        company ->
          case create_signer.(company, "company", 435, 29) do
            {:ok, signer} -> {signer, validation_errors}
            {:error, error_msg} -> {nil, [error_msg | validation_errors]}
          end
      end

      # Lender signers configuration
      lender_signers = [
        %{
          "signerName" => "Lender1",
          "signerEmail" => "lender1@gmail.com",
          "signerMobile" => "1234567890",
          "signatureType" => "AADHAARESIGN-OTP",
          "cancelBySigner" => false,
          "signerType" => "Lender",
          "uidLastFourDigits" => "1234",
          "signatures" => [
            %{
              "pageNo" => [7],
              "signaturePosition" => ["customize"],
              "xCoordinate" => [64],
              "yCoordinate" => [60]
            }
          ]
        },
        %{
          "signerName" => "Lender2",
          "signerEmail" => "lender2@gmail.com",
          "signerMobile" => "0987654321",
          "signatureType" => "AADHAARESIGN-OTP",
          "cancelBySigner" => false,
          "signerType" => "Lender",
          "uidLastFourDigits" => "4321",
          "signatures" => [
            %{
              "pageNo" => [7],
              "signaturePosition" => ["customize"],
              "xCoordinate" => [92],
              "yCoordinate" => [370]
            }
          ]
        }
      ]

      # If there are validation errors, return an error action instead
      if length(validation_errors) > 0 do
        error_message = "E-Sign Setup Issues: " <> Enum.join(validation_errors, "; ")
        [
          [
            "esign_error",
            "E-Sign Configuration Error",
            ["text", error_message]
          ]
        ]
      else
        # Proceed with normal signer setup
        signers = [signer_1, signer_2, signer_3]
        |> Enum.filter(&(!is_nil(&1)))
        |> Kernel.++(lender_signers)

        # Build contract details
        contract_details = %{
          "signerDetails" => signers,
          "contractName" => "Company Document",
          "contractExecuterName" => "Mannjal",
          "successRedirectUrl" => "https://samfin.mannjal.com/success",
          "failureRedirectUrl" => "https://samfin.mannjal.com/failure",
          "contractTtl" => 525600
        }

        document_details = %{
          "type" => "template",
          "attachment" => template_attachment
        }

        status_rows = [
          [
            ["text", "Document Type"],
            ["text", contract_name]
          ],
          [
            ["text", "Status"],
            status_badge
          ],
          [
            ["text", "Recommended Action"],
            ["text", action_text]
          ]
        ]

        summary_list =
          [
            "list",
            ["E-SIGN Status", status_rows],
            [class: "rounded-lg border border-gray-200 bg-white text-sm"]
          ]

        workflow_components =
          [
            ["text", "Manage signing progress using the workflow panel.", [class: "text-xs text-gray-500 pb-2"]],
            [
              "live_component",
              %{
                module: Dash.Workflows.Esign.ShowComponent,
                id: "esign-workflow-#{application.id}-company-doc-#{Ecto.UUID.generate()}",
                contract_details: contract_details,
                document_details: document_details,
                stamp_details: nil,
                workflow_name: workflow_name
              }
            ]
          ]

        layout_content =
          [
            "layout",
            [
              nil,
              [
                ["column", "Status Overview", [summary_list]],
                ["column", "Workflow", workflow_components]
              ]
            ],
            [class: "grid gap-4 md:grid-cols-2"]
          ]

        [
          [
            "esign_workflow",
            ["text", "Manage E-Sign"],
            layout_content
          ]
        ]
      end
    end
  end
end

summary_note_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    summary_note_layout = [
      ["summary_note_version", "Summary Note Version", "string"],
      ["summary_note_executive_summary", "Executive Summary", "string"],
      ["summary_note_key_risks", "Key Risks", "string"],
      ["summary_note_decision", "Recommendation", ["options", ["Go", "Defer", "Reject"]]],
      ["summary_note_reviewer_remarks", "Reviewer Remarks", "string"]
    ]

    table_form = [
      "table_form",
      %{
        title: "Summary Note Workspace",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "Version", render: fn rec -> Map.get(rec, :summary_note_version) || Map.get(rec, "summary_note_version") || "—" end},
          %{label: "Recommendation", render: fn rec -> Map.get(rec, :summary_note_decision) || Map.get(rec, "summary_note_decision") || "—" end},
          %{label: "Key Risks", render: fn rec -> Map.get(rec, :summary_note_key_risks) || Map.get(rec, "summary_note_key_risks") || "—" end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "summary-note-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: summary_note_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "summary_note_action",
      ["text", "Summary Note"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Capture recommendation, risks, and approval remarks for the summary note.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

commercial_doc_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    commercial_doc_layout = [
      ["commercial_doc_type", "Document Type", ["options", ["Term Sheet", "NDA"]]],
      ["commercial_doc_version", "Document Version", "string"],
      ["commercial_doc_negotiation_round", "Negotiation Round", "string"],
      ["commercial_doc_client_status", "Client Status", ["options", ["Draft", "Shared", "Under Review", "Accepted", "Rejected"]]],
      ["commercial_doc_internal_notes", "Internal Notes", "string"]
    ]

    table_form = [
      "table_form",
      %{
        title: "Commercial Document Tracker",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "Type", render: fn rec -> Map.get(rec, :commercial_doc_type) || Map.get(rec, "commercial_doc_type") || "—" end},
          %{label: "Version", render: fn rec -> Map.get(rec, :commercial_doc_version) || Map.get(rec, "commercial_doc_version") || "—" end},
          %{label: "Client Status", render: fn rec -> Map.get(rec, :commercial_doc_client_status) || Map.get(rec, "commercial_doc_client_status") || "—" end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "commercial-doc-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: commercial_doc_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "commercial_doc_action",
      ["text", "Commercial Documents"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Track drafting, negotiation, and client acceptance for term sheet/NDA documents.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

dd_invoice_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    dd_invoice_layout = [
      ["dd_invoice_number", "Invoice Number", "string"],
      ["dd_invoice_amount", "Invoice Amount", "string"],
      ["dd_invoice_due_date", "Due Date", "date"],
      ["dd_invoice_status", "Invoice Status", ["options", ["Generated", "Uploaded", "Paid", "On Hold"]]],
      ["dd_invoice_payment_reference", "Payment Reference", "string"]
    ]

    table_form = [
      "table_form",
      %{
        title: "DD Invoice Tracker",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "Invoice No.", render: fn rec -> Map.get(rec, :dd_invoice_number) || Map.get(rec, "dd_invoice_number") || "—" end},
          %{label: "Amount", render: fn rec -> Map.get(rec, :dd_invoice_amount) || Map.get(rec, "dd_invoice_amount") || "—" end},
          %{label: "Status", render: fn rec -> Map.get(rec, :dd_invoice_status) || Map.get(rec, "dd_invoice_status") || "—" end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "dd-invoice-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: dd_invoice_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "dd_invoice_action",
      ["text", "DD Invoice Process"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Capture invoice lifecycle from generation to payment closure.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

aml_pep_screening_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    aml_pep_layout = [
      ["aml_provider", "Screening Provider", "string"],
      ["aml_reference_id", "Screening Reference ID", "string"],
      ["aml_hit_status", "AML Hit Status", ["options", ["No Hit", "Potential Hit", "Confirmed Hit"]]],
      ["pep_match_status", "PEP Match Status", ["options", ["No Match", "Potential Match", "Confirmed Match"]]],
      ["aml_risk_outcome", "Risk Outcome", ["options", ["Proceed", "Escalate", "Reject"]]],
      ["aml_reviewer_notes", "Reviewer Notes", "string"]
    ]

    table_form = [
      "table_form",
      %{
        title: "AML / PEP Screening Log",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "Reference", render: fn rec -> Map.get(rec, :aml_reference_id) || Map.get(rec, "aml_reference_id") || "—" end},
          %{label: "AML", render: fn rec -> Map.get(rec, :aml_hit_status) || Map.get(rec, "aml_hit_status") || "—" end},
          %{label: "PEP", render: fn rec -> Map.get(rec, :pep_match_status) || Map.get(rec, "pep_match_status") || "—" end},
          %{label: "Outcome", render: fn rec -> Map.get(rec, :aml_risk_outcome) || Map.get(rec, "aml_risk_outcome") || "—" end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "aml-pep-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: aml_pep_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "aml_pep_screening_action",
      ["text", "AML / PEP Screening"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Record screening references, hit status, and risk outcome with clear review notes.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

legal_registry_review_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    legal_registry_layout = [
      ["legal_registry_source", "Registry Source", ["options", ["MCA", "External Registry", "Internal Legal"]]],
      ["legal_registry_status", "Registry Validation Status", ["options", ["Matched", "Mismatch", "Pending"]]],
      ["legal_borrowing_power_status", "Borrowing Power Status", ["options", ["Clear", "Conditional", "Not Clear"]]],
      ["legal_signoff_status", "Company Secretary Sign-off", ["options", ["Pending", "Completed", "Not Required"]]],
      ["legal_review_notes", "Legal Review Notes", "string"]
    ]

    table_form = [
      "table_form",
      %{
        title: "Legal and Registry Review",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "Source", render: fn rec -> Map.get(rec, :legal_registry_source) || Map.get(rec, "legal_registry_source") || "—" end},
          %{label: "Registry Status", render: fn rec -> Map.get(rec, :legal_registry_status) || Map.get(rec, "legal_registry_status") || "—" end},
          %{label: "Borrowing Power", render: fn rec -> Map.get(rec, :legal_borrowing_power_status) || Map.get(rec, "legal_borrowing_power_status") || "—" end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "legal-registry-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: legal_registry_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "legal_registry_review_action",
      ["text", "Legal and Registry Review"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Capture legal checks, registry validation, and sign-off status.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

closure_checklist_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    closure_checklist_layout = [
      ["closure_item", "Checklist Item", "string"],
      ["closure_owner", "Owner", "string"],
      ["closure_due_date", "Due Date", "date"],
      ["closure_status", "Closure Status", ["options", ["Open", "In Progress", "Closed", "Waived"]]],
      ["closure_blocker", "Blocker", ["options", ["Yes", "No"]]],
      ["closure_notes", "Closure Notes", "string"]
    ]

    table_form = [
      "table_form",
      %{
        title: "Closure Checklist",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "Item", render: fn rec -> Map.get(rec, :closure_item) || Map.get(rec, "closure_item") || "—" end},
          %{label: "Owner", render: fn rec -> Map.get(rec, :closure_owner) || Map.get(rec, "closure_owner") || "—" end},
          %{label: "Status", render: fn rec -> Map.get(rec, :closure_status) || Map.get(rec, "closure_status") || "—" end},
          %{label: "Blocker", render: fn rec -> Map.get(rec, :closure_blocker) || Map.get(rec, "closure_blocker") || "—" end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "closure-checklist-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: closure_checklist_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "closure_checklist_action",
      ["text", "Checklist and Closure Controls"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Use this checklist to track owners, blockers, and closure readiness.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

risk_deviation_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    risk_deviation_layout = [
      ["deviation_code", "Deviation Code", "string"],
      ["policy_reference", "Policy Reference", "string"],
      ["deviation_severity", "Severity", ["options", ["Low", "Medium", "High"]]],
      ["mitigant_owner", "Mitigant Owner", "string"],
      ["mitigant_due_date", "Mitigant Due Date", "date"],
      ["deviation_approval_status", "Approval Status", ["options", ["Draft", "Pending Approval", "Approved", "Rejected"]]]
    ]

    table_form = [
      "table_form",
      %{
        title: "Risk Deviation Register",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "Deviation", render: fn rec -> Map.get(rec, :deviation_code) || Map.get(rec, "deviation_code") || "—" end},
          %{label: "Severity", render: fn rec -> Map.get(rec, :deviation_severity) || Map.get(rec, "deviation_severity") || "—" end},
          %{label: "Approval", render: fn rec -> Map.get(rec, :deviation_approval_status) || Map.get(rec, "deviation_approval_status") || "—" end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "risk-deviation-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: risk_deviation_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "risk_deviation_action",
      ["text", "Risk Deviation Register"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Tag policy deviations, severity, and mitigation ownership.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

underwriting_pack_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    parse_number = fn value ->
      cond do
        is_number(value) -> value * 1.0
        is_binary(value) ->
          case Float.parse(String.replace(value, ",", "")) do
            {num, _} -> num
            :error -> 0.0
          end
        true -> 0.0
      end
    end

    underwriting_pack_layout = [
      ["uw_projected_revenue", "Projected Annual Revenue", "string"],
      ["uw_projected_ebitda", "Projected Annual EBITDA", "string"],
      ["uw_total_debt", "Total Debt", "string"],
      ["uw_annual_debt_obligation", "Annual Debt Obligation", "string"],
      ["uw_model_owner", "Model Owner", "string"],
      ["uw_notes", "Underwriting Notes", "string"]
    ]

    table_form = [
      "table_form",
      %{
        title: "Underwriting Pack and Ratio Preview",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "Revenue", render: fn rec -> Map.get(rec, :uw_projected_revenue) || Map.get(rec, "uw_projected_revenue") || "—" end},
          %{label: "EBITDA", render: fn rec -> Map.get(rec, :uw_projected_ebitda) || Map.get(rec, "uw_projected_ebitda") || "—" end},
          %{label: "EBITDA Margin %", render: fn rec ->
              revenue = parse_number.(Map.get(rec, :uw_projected_revenue) || Map.get(rec, "uw_projected_revenue"))
              ebitda = parse_number.(Map.get(rec, :uw_projected_ebitda) || Map.get(rec, "uw_projected_ebitda"))
              if revenue > 0, do: :erlang.float_to_binary(ebitda * 100 / revenue, decimals: 2), else: "—"
            end},
          %{label: "DSCR", render: fn rec ->
              ebitda = parse_number.(Map.get(rec, :uw_projected_ebitda) || Map.get(rec, "uw_projected_ebitda"))
              obligation = parse_number.(Map.get(rec, :uw_annual_debt_obligation) || Map.get(rec, "uw_annual_debt_obligation"))
              if obligation > 0, do: :erlang.float_to_binary(ebitda / obligation, decimals: 2), else: "—"
            end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "underwriting-pack-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: underwriting_pack_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "underwriting_pack_action",
      ["text", "Underwriting Pack"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Capture assumptions and review quick ratio indicators (EBITDA Margin and DSCR).", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

credit_committee_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    cc_layout = [
      ["cc_meeting_date", "CC Meeting Date", "date"],
      ["cc_decision", "CC Decision", ["options", ["Approve", "Approve with Conditions", "Query", "Reject"]]],
      ["cc_conditions_count", "Conditions Count", "string"],
      ["cc_query_count", "Query Count", "string"],
      ["cc_deviation_flag", "Deviation Required", ["options", ["Yes", "No"]]],
      ["cc_remarks", "CC Remarks", "string"]
    ]

    table_form = [
      "table_form",
      %{
        title: "Credit Committee Workflow",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "Decision", render: fn rec -> Map.get(rec, :cc_decision) || Map.get(rec, "cc_decision") || "—" end},
          %{label: "Conditions", render: fn rec -> Map.get(rec, :cc_conditions_count) || Map.get(rec, "cc_conditions_count") || "—" end},
          %{label: "Queries", render: fn rec -> Map.get(rec, :cc_query_count) || Map.get(rec, "cc_query_count") || "—" end},
          %{label: "Deviation", render: fn rec -> Map.get(rec, :cc_deviation_flag) || Map.get(rec, "cc_deviation_flag") || "—" end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "cc-workflow-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: cc_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "credit_committee_action",
      ["text", "Credit Committee"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Capture committee decisions, conditions, and query/deviation counts.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

cad_document_control_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    cad_document_layout = [
      ["cad_artifact_type", "Artifact Type", ["options", ["KFS", "Sanction Letter", "CP Documents", "Physical/Digital Pack", "Credit Opinion"]]],
      ["cad_document_version", "Document Version", "string"],
      ["cad_owner", "Document Owner", "string"],
      ["cad_review_status", "Review Status", ["options", ["Draft", "Under Review", "Approved", "Send Back", "Rejected"]]],
      ["cad_esign_status", "E-Sign Status", ["options", ["Not Initiated", "In Progress", "Completed"]]],
      ["cad_notes", "Notes", "string"]
    ]

    table_form = [
      "table_form",
      %{
        title: "CAD Document Control",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "Artifact", render: fn rec -> Map.get(rec, :cad_artifact_type) || Map.get(rec, "cad_artifact_type") || "—" end},
          %{label: "Version", render: fn rec -> Map.get(rec, :cad_document_version) || Map.get(rec, "cad_document_version") || "—" end},
          %{label: "Review Status", render: fn rec -> Map.get(rec, :cad_review_status) || Map.get(rec, "cad_review_status") || "—" end},
          %{label: "E-Sign", render: fn rec -> Map.get(rec, :cad_esign_status) || Map.get(rec, "cad_esign_status") || "—" end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "cad-document-control-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: cad_document_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "cad_document_control_action",
      ["text", "CAD Document Control"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Track CAD document lifecycle, ownership, and review state.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

cad_fee_stamp_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    cad_fee_layout = [
      ["cad_fee_type", "Fee Type", ["options", ["Processing Fee", "Stamp Duty", "Legal Fee", "Documentation Charges"]]],
      ["cad_fee_amount", "Amount", "string"],
      ["cad_fee_due_date", "Due Date", "date"],
      ["cad_fee_invoice_status", "Invoice Status", ["options", ["Pending", "Raised", "Paid", "Waived"]]],
      ["cad_fee_reference", "Payment / Invoice Reference", "string"]
    ]

    table_form = [
      "table_form",
      %{
        title: "CAD Fee and Stamp Tracking",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "Fee Type", render: fn rec -> Map.get(rec, :cad_fee_type) || Map.get(rec, "cad_fee_type") || "—" end},
          %{label: "Amount", render: fn rec -> Map.get(rec, :cad_fee_amount) || Map.get(rec, "cad_fee_amount") || "—" end},
          %{label: "Invoice Status", render: fn rec -> Map.get(rec, :cad_fee_invoice_status) || Map.get(rec, "cad_fee_invoice_status") || "—" end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "cad-fee-stamp-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: cad_fee_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "cad_fee_stamp_action",
      ["text", "Fee and Stamp Process"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Track invoices, due dates, and payment references for CAD charges.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

disbursement_note_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    disbursement_note_layout = [
      ["dn_note_number", "Disbursement Note Number", "string"],
      ["dn_validation_status", "Validation Status", ["options", ["Pending", "Passed", "Failed"]]],
      ["dn_approved_amount", "Approved Amount", "string"],
      ["dn_approval_status", "Approval Status", ["options", ["Draft", "Under Approval", "Approved", "Rejected"]]],
      ["dn_disbursement_date", "Planned Disbursement Date", "date"],
      ["dn_remarks", "Remarks", "string"]
    ]

    table_form = [
      "table_form",
      %{
        title: "Disbursement Note Management",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "DN Number", render: fn rec -> Map.get(rec, :dn_note_number) || Map.get(rec, "dn_note_number") || "—" end},
          %{label: "Validation", render: fn rec -> Map.get(rec, :dn_validation_status) || Map.get(rec, "dn_validation_status") || "—" end},
          %{label: "Approval", render: fn rec -> Map.get(rec, :dn_approval_status) || Map.get(rec, "dn_approval_status") || "—" end},
          %{label: "Approved Amount", render: fn rec -> Map.get(rec, :dn_approved_amount) || Map.get(rec, "dn_approved_amount") || "—" end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "disbursement-note-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: disbursement_note_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "disbursement_note_action",
      ["text", "Disbursement Note"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Capture validation, approval status, and release planning for disbursement notes.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

tranche_workflow_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []
    records = case companies do [] -> [%{}]; data -> data end

    tranche_workflow_layout = [
      ["tranche_number", "Tranche Number", "string"],
      ["tranche_amount", "Tranche Amount", "string"],
      ["tranche_prereq_status", "Prerequisite Status", ["options", ["Pending", "Completed", "Waived"]]],
      ["tranche_release_status", "Release Status", ["options", ["Not Started", "In Progress", "Released", "On Hold"]]],
      ["tranche_approved_by", "Approved By", "string"],
      ["tranche_remarks", "Remarks", "string"]
    ]

    table_form = [
      "table_form",
      %{
        title: "Tranche Workflow",
        records: records,
        row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
        columns: [
          %{label: "Company", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "—" end},
          %{label: "Tranche", render: fn rec -> Map.get(rec, :tranche_number) || Map.get(rec, "tranche_number") || "—" end},
          %{label: "Amount", render: fn rec -> Map.get(rec, :tranche_amount) || Map.get(rec, "tranche_amount") || "—" end},
          %{label: "Prerequisite", render: fn rec -> Map.get(rec, :tranche_prereq_status) || Map.get(rec, "tranche_prereq_status") || "—" end},
          %{label: "Release", render: fn rec -> Map.get(rec, :tranche_release_status) || Map.get(rec, "tranche_release_status") || "—" end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "tranche-workflow-" <> to_string(app_id || :new),
            layout_key: "companies",
            layout: tranche_workflow_layout,
            module_assigns: %{application_id: app_id}
          ],
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company: rec}} end
        }
      }
    ]

    [[
      "tranche_workflow_action",
      ["text", "Tranche Workflow"],
      ["multi", [
        ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
        ["text", "Track tranche prerequisites, approvals, and release status.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]]
    ]]
  end
end

make_company_sanction_details_action = fn id_suffix, description ->
  section_id = "company-sanction-details-" <> id_suffix
  inner_id_prefix = "sanction-details-" <> id_suffix <> "-"

  quote do
    fn application, _user ->
      sanction_details =
        Map.get(application, :sanction_details) ||
          Map.get(application, "sanction_details")

      records =
        case sanction_details do
          nil -> []
          list when is_list(list) -> list
          record -> [record]
        end

      sanction_details_layout =
        DashWeb.SanctionDetailsLive.Utils.default_layout()
        |> Enum.map(fn
          ["sanction_letter_fees" = f, l, ["assoc", t]] ->
            [
              f,
              l,
              [
                "assoc",
                Enum.map(t, fn
                  ["fee_type" = ff, _, ft] ->
                    [
                      ff,
                      "Fee Type*",
                      [
                        "options",
                        [
                          "CERSAI",
                          "Bounce",
                          "Cash Collection",
                          "Collection Visit",
                          "Foreclosure",
                          "Part Payment",
                          "Rate Revision",
                          "Repayment A/C Swapping",
                          "Delayed Payment In Grace Period",
                          "Processing",
                          "Due Diligence"
                        ]
                      ]
                    ]

                  entry ->
                    entry
                end)
              ]
            ]

          row ->
            row
        end)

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

      table_form = [
        "table_form",
        %{
          title: "Sanction Details",
          records: records,
          row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
          columns: [
            %{label: "Loan Amount", render: fn rec -> format_money.(Map.get(rec, :loan_amount) || Map.get(rec, "loan_amount")) end},
            %{label: "Loan Type", render: fn rec -> format_text.(Map.get(rec, :loan_type) || Map.get(rec, "loan_type")) end},
            %{label: "Tenure", render: fn rec -> format_text.(Map.get(rec, :tenure) || Map.get(rec, "tenure")) end},
            %{label: "ROI", render: fn rec -> format_text.(Map.get(rec, :rate_of_interest) || Map.get(rec, "rate_of_interest")) end},
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sanction_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SanctionDetailsLive.FormComponent,
              inner_id: unquote(inner_id_prefix) <> to_string(Map.get(application, :id) || Map.get(application, "id") || :new),
              layout_key: "sanction_details",
              layout: sanction_details_layout,
              module_assigns: %{application_id: Map.get(application, :id) || Map.get(application, "id")}
            ],
            on_new: fn _ctx ->
              %{action: :new, module_assigns: %{application_id: Map.get(application, :id) || Map.get(application, "id")}}
            end,
            on_edit: fn rec, _ctx ->
              %{action: :edit, module_assigns: %{application_id: Map.get(application, :id) || Map.get(application, "id"), sanction_details: rec}}
            end
          }
        }
      ]

      [[
        unquote(section_id),
        ["text", "Sanction Details"],
        ["multi", [
          ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
          ["text", unquote(description), [class: "text-xs text-gray-500 pb-2"]],
          table_form
        ]]
      ]]
    end
  end
end

make_company_disbursal_details_action = fn id_suffix, description ->
  section_id = "company-disbursal-details-" <> id_suffix
  inner_id_prefix = "disbursal-details-" <> id_suffix <> "-"

  quote do
    fn application, _user ->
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

      disbursal_details_layout = DashWeb.DisbursalDetailsLive.Utils.default_layout()

      table_form = [
        "table_form",
        %{
          title: "Disbursal Details",
          records: records,
          row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
          columns: [
            %{label: "Loan Category", render: fn rec -> Map.get(rec, :loan_category) || Map.get(rec, "loan_category") || "-" end},
            %{label: "Tranche", render: fn rec -> Map.get(rec, :disbursal_tranche_number) || Map.get(rec, "disbursal_tranche_number") || "-" end},
            %{label: "Disbursal Date", render: fn rec -> format_date.(Map.get(rec, :disbursal_date) || Map.get(rec, "disbursal_date")) end},
            %{label: "Amount", render: fn rec -> format_money.(Map.get(rec, :disbursal_amount) || Map.get(rec, "disbursal_amount")) end},
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("disbursal_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DisbursalDetailsLive.FormComponent,
              inner_id: unquote(inner_id_prefix) <> to_string(Map.get(application, :id) || Map.get(application, "id") || :new),
              layout_key: "disbursal_details",
              layout: disbursal_details_layout,
              module_assigns: %{application_id: Map.get(application, :id) || Map.get(application, "id")}
            ],
            on_new: fn _ctx ->
              %{action: :new, module_assigns: %{application_id: Map.get(application, :id) || Map.get(application, "id")}}
            end,
            on_edit: fn rec, _ctx ->
              %{action: :edit, module_assigns: %{application_id: Map.get(application, :id) || Map.get(application, "id"), disbursal_details: rec}}
            end
          }
        }
      ]

      [[
        unquote(section_id),
        ["text", "Disbursal Details"],
        ["multi", [
          ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
          ["text", unquote(description), [class: "text-xs text-gray-500 pb-2"]],
          table_form
        ]]
      ]]
    end
  end
end

company_profit_and_loss_review_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []

    tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)
        company_name = Map.get(company, :name) || Map.get(company, "name") || "Company"
        financial_info = Map.get(company, :company_financial_info) || Map.get(company, "company_financial_info") || %{}
        financial_info_id = Map.get(financial_info, :id) || Map.get(financial_info, "id")

        itr_records =
          (Map.get(financial_info, :company_itr_and_financials) ||
             Map.get(financial_info, "company_itr_and_financials") || [])
          |> case do
            list when is_list(list) -> list
            %{} = rec -> [rec]
            _ -> []
          end

        year_forms =
          itr_records
          |> Enum.reject(fn itr -> (Map.get(itr, :id) || Map.get(itr, "id")) in [nil, ""] end)
          |> Enum.map(fn itr ->
            itr_id = Map.get(itr, :id) || Map.get(itr, "id")
            period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

            pnl =
              Map.get(itr, :company_profit_and_loss_account) ||
                Map.get(itr, "company_profit_and_loss_account")

            records =
              cond do
                is_list(pnl) -> pnl
                is_map(pnl) -> [pnl]
                true -> []
              end

            [
              "table_form",
              %{
                title: "Profit and Loss Review • " <> to_string(period),
                records: records,
                row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
                columns: [
                  %{label: "Total Revenue", render: fn rec -> Map.get(rec, :total_revenue) || Map.get(rec, "total_revenue") || "—" end},
                  %{label: "Cash Profit", render: fn rec -> Map.get(rec, :cash_profit) || Map.get(rec, "cash_profit") || "—" end},
                  %{label: "Net Profit", render: fn rec -> Map.get(rec, :profit_after_tax) || Map.get(rec, "profit_after_tax") || "—" end},
                  Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("company_profit_and_loss_accounts")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.Company.CompanyProfitAndLossAccountLive.FormComponent,
                    inner_id: "company-pnl-" <> to_string(itr_id),
                    layout_key: "company_profit_and_loss_accounts",
                    module_assigns: %{application_id: app_id, company_id: company_id, company_name: company_name, company_financial_info_id: financial_info_id, company_itr_and_financials_id: itr_id}
                  ],
                  on_new: fn _ctx -> %{action: :new, module_assigns: %{application_id: app_id, company_id: company_id, company_name: company_name, company_financial_info_id: financial_info_id, company_itr_and_financials_id: itr_id}} end,
                  on_edit: fn record, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company_id: company_id, company_name: company_name, company_financial_info_id: financial_info_id, company_itr_and_financials_id: itr_id, company_profit_and_loss_account: record}} end
                }
              }
            ]
          end)

        content =
          case year_forms do
            [] -> [["text", "No ITR & Financials records found for this company. Add them under \"ITR and Financials\" first.", [class: "text-xs text-gray-500"]]]
            forms -> forms
          end

        ["pnl-review-" <> tab_id, ["text", company_name], ["multi", [
          ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
          ["text", "Review P&L trends for CAM and underwriting notes.", [class: "text-xs text-gray-500 pb-2"]]
          | content
        ]]]
      end)
      |> case do
        [] -> [["no-companies", ["text", "No Companies"], ["text", "Create a company before reviewing P&L."]]]
        data -> data
      end

    [["company-pnl-review", ["text", "Company Profit and Loss Review"], ["tabs", tabs]]]
  end
end

company_balance_sheet_review_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []

    tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)
        company_name = Map.get(company, :name) || Map.get(company, "name") || "Company"
        financial_info = Map.get(company, :company_financial_info) || Map.get(company, "company_financial_info") || %{}
        financial_info_id = Map.get(financial_info, :id) || Map.get(financial_info, "id")

        itr_records =
          (Map.get(financial_info, :company_itr_and_financials) ||
             Map.get(financial_info, "company_itr_and_financials") || [])
          |> case do
            list when is_list(list) -> list
            %{} = rec -> [rec]
            _ -> []
          end

        year_forms =
          itr_records
          |> Enum.reject(fn itr -> (Map.get(itr, :id) || Map.get(itr, "id")) in [nil, ""] end)
          |> Enum.map(fn itr ->
            itr_id = Map.get(itr, :id) || Map.get(itr, "id")
            period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

            bs =
              Map.get(itr, :company_balance_sheet) ||
                Map.get(itr, "company_balance_sheet")

            records =
              cond do
                is_list(bs) -> bs
                is_map(bs) -> [bs]
                true -> []
              end

            [
              "table_form",
              %{
                title: "Balance Sheet Review • " <> to_string(period),
                records: records,
                row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
                columns: [
                  %{label: "Total Assets", render: fn rec -> Map.get(rec, :total_assets) || Map.get(rec, "total_assets") || "—" end},
                  %{label: "Total Liabilities", render: fn rec -> Map.get(rec, :total_liabilities) || Map.get(rec, "total_liabilities") || "—" end},
                  %{label: "Net Worth", render: fn rec -> Map.get(rec, :net_worth) || Map.get(rec, "net_worth") || "—" end},
                  Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("company_balance_sheet")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.Company.CompanyBalanceSheetLive.FormComponent,
                    inner_id: "company-bs-" <> to_string(itr_id),
                    layout_key: "company_balance_sheet",
                    module_assigns: %{application_id: app_id, company_id: company_id, company_name: company_name, company_financial_info_id: financial_info_id, company_itr_and_financials_id: itr_id}
                  ],
                  on_new: fn _ctx -> %{action: :new, module_assigns: %{application_id: app_id, company_id: company_id, company_name: company_name, company_financial_info_id: financial_info_id, company_itr_and_financials_id: itr_id}} end,
                  on_edit: fn record, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, company_id: company_id, company_name: company_name, company_financial_info_id: financial_info_id, company_itr_and_financials_id: itr_id, company_balance_sheet: record}} end
                }
              }
            ]
          end)

        content =
          case year_forms do
            [] -> [["text", "No ITR & Financials records found for this company. Add them under \"ITR and Financials\" first.", [class: "text-xs text-gray-500"]]]
            forms -> forms
          end

        ["bs-review-" <> tab_id, ["text", company_name], ["multi", [
          ["text", "This form is configured for demonstration purposes. The production workflow will be finalized based on the client's approved process flow, including required API credentials, access setup, and authorization controls.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
          ["text", "Review balance sheet positions and key solvency indicators.", [class: "text-xs text-gray-500 pb-2"]]
          | content
        ]]]
      end)
      |> case do
        [] -> [["no-companies", ["text", "No Companies"], ["text", "Create a company before reviewing balance sheet."]]]
        data -> data
      end

    [["company-balance-sheet-review", ["text", "Company Balance Sheet Review"], ["tabs", tabs]]]
  end
end

application_stage_export_ast = quote do
  fn application, user ->
    [
      [
        "export_application",
        ["text", "Export CLient MOM, SN, TS and NDA"],
        [
          "multi",
          [
            [
              "text",
              "Compressed zip file containing the client MOM, Summary Note, Term Sheet and NDA documents.",
              [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
            ],
            [
              "live_component",
              %{
                module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                id: "application-doc-export-#{application.id}-#{Ecto.UUID.generate()}",
                export_documents_config:
                  [
                    "download_link",
                    [
                      [
                        "zip",
                        {:jq, "\"\\(.application.primary_borrower)_\\(.application.id).zip\""},
                        [
                          [
                            "folder",
                            "Exported Templates",
                            [
                              [
                                "for_each",
                                [
                                  {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Inprinciple Term Sheet sample.docx\")]"},
                                  "template"
                                ],
                                [
                                  [
                                    "pipe",
                                    [
                                      ["export_template", {:jq, ".template"}],
                                      ["convert_to_pdf", {:jq, ".output"}],
                                      ["rename", {:jq, ".output"}, "Inprinciple Term Sheet sample.pdf"]
                                    ]
                                  ]
                                ]
                              ],
                              [
                                "for_each",
                                [
                                  {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"NOC Sample.docx\")]"},
                                  "template"
                                ],
                                [
                                  [
                                    "pipe",
                                    [
                                      ["export_template", {:jq, ".template"}],
                                      ["convert_to_pdf", {:jq, ".output"}],
                                      ["rename", {:jq, ".output"}, "NOC Sample.pdf"]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            "folder",
                            "Loan Requirement",
                            [
                              [
                                "for_each",
                                [
                                  {:jq, "[.application.loan_requirement.attachments // {} | to_entries[] | .value]"},
                                  "attachment"
                                ],
                                [["download_attachment", {:jq, ".attachment"}]]
                              ]
                            ]
                          ],
                          [
                            "folder",
                            "Queries",
                            [
                              [
                                "for_each",
                                [
                                  {:jq, "[.application.queries // [] | to_entries[] | {idx: .key, value: .value}]"},
                                  "query"
                                ],
                                [
                                  [
                                    "folder",
                                    {:jq, "(.query.value.title // (\"Query_\" + ((.query.value.id // .query.idx)|tostring)))"},
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.query.value.attachments // {} | to_entries[] | .value]"},
                                          "attachment"
                                        ],
                                        [["download_attachment", {:jq, ".attachment"}]]
                                      ],
                                      [
                                        "folder",
                                        "Comments",
                                        [
                                          [
                                            "for_each",
                                            [
                                              {:jq, "[.query.value.query_comments // [] | to_entries[] | {idx: .key, value: .value}]"},
                                              "comment"
                                            ],
                                            [
                                              [
                                                "folder",
                                                {:jq, "(\"Comment_\" + ((.comment.value.id // .comment.idx)|tostring))"},
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.comment.value.attachments // {} | to_entries[] | .value]"},
                                                      "attachment"
                                                    ],
                                                    [["download_attachment", {:jq, ".attachment"}]]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            "folder",
                            "Workflow Details",
                            [
                              [
                                "for_each",
                                [
                                  {:jq, "[.application.workflow_details // [] | to_entries[] | {idx: .key, value: .value}]"},
                                  "workflow"
                                ],
                                [
                                  [
                                    "folder",
                                    {:jq, "((.workflow.value.type // \"Workflow\") + \"_\" + ((.workflow.value.stub // (.workflow.value.id // .workflow.idx))|tostring))"},
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.workflow.value.attachments // {} | to_entries[] | .value]"},
                                          "attachment"
                                        ],
                                        [["download_attachment", {:jq, ".attachment"}]]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            "folder",
                            "Messages",
                            [
                              [
                                "for_each",
                                [
                                  {:jq, "[.application.messages // [] | to_entries[] | {idx: .key, value: .value}]"},
                                  "message"
                                ],
                                [
                                  [
                                    "folder",
                                    {:jq, "(\"Message_\" + (.message.value.fragment // ((.message.value.id // .message.idx)|tostring)))"},
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.message.value.attachments // {} | to_entries[] | .value]"},
                                          "attachment"
                                        ],
                                        [["download_attachment", {:jq, ".attachment"}]]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            "for_each",
                            [
                              {:jq, "[.application.companies // [] | to_entries[] | {idx: .key, value: .value}]"},
                              "company"
                            ],
                            [
                              [
                                "folder",
                                {:jq, "((.company.value.name // (\"Company_\" + ((.company.value.id // .company.idx)|tostring))) + \"_\" + (.company.value.applicant_type // \"company\"))"},
                                [
                                  [
                                    "folder",
                                    "Company KYC Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.company.value.company_kyc_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "company_kyc"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"CompanyKYC_\" + (.company_kyc.value.document_type // ((.company_kyc.value.id // .company_kyc.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.company_kyc.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "Company Business Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.company.value.company_business_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "business_info"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"BusinessInfo_\" + (.business_info.value.business_name // ((.business_info.value.id // .business_info.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.business_info.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ],
                                              [
                                                "folder",
                                                "Office Address",
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.business_info.value.company_office_address // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                      "office_address"
                                                    ],
                                                    [
                                                      [
                                                        "folder",
                                                        {:jq, "(\"OfficeAddress_\" + (.office_address.value.address_type // (.office_address.value.city // ((.office_address.value.id // .office_address.idx)|tostring))))"},
                                                        [
                                                          [
                                                            "for_each",
                                                            [
                                                              {:jq, "[.office_address.value.attachments // {} | to_entries[] | .value]"},
                                                              "attachment"
                                                            ],
                                                            [["download_attachment", {:jq, ".attachment"}]]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "Company Credit Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.company.value.company_credit_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "company_credit"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"CompanyCredit_\" + (.company_credit.value.credit_bureau // ((.company_credit.value.id // .company_credit.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.company_credit.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ],
                                              [
                                                "folder",
                                                "Existing Loans",
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.company_credit.value.company_existing_loans // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                      "existing_loan"
                                                    ],
                                                    [
                                                      [
                                                        "folder",
                                                        {:jq, "(\"ExistingLoan_\" + (.existing_loan.value.lender_name // ((.existing_loan.value.id // .existing_loan.idx)|tostring)))"},
                                                        [
                                                          [
                                                            "for_each",
                                                            [
                                                              {:jq, "[.existing_loan.value.attachments // {} | to_entries[] | .value]"},
                                                              "attachment"
                                                            ],
                                                            [["download_attachment", {:jq, ".attachment"}]]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ]
                        ],
                        []
                      ]
                    ],
                    [ttl_minutes: 15]
                  ]
              }
            ]
          ]
        ]
      ]
    ]
  end
end
application_stage_export_encoded = application_stage_export_ast |> Macro.to_string() |> Base.encode64()

due_diligence_stage_export_ast = quote do
  fn application, user ->
    [
      [
        "export_application",
        ["text", "Export DD KYC, Business and Credit Info"],
        [
          "multi",
          [
            [
              "text",
              "Compressed zip file containing company KYC, Business and Credit Info documents from Due Diligence.",
              [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
            ],
            [
              "live_component",
              %{
                module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                id: "dd-doc-export-#{application.id}-#{Ecto.UUID.generate()}",
                export_documents_config:
                  [
                    "download_link",
                    [
                      [
                        "zip",
                        {:jq, "\"\\(.application.primary_borrower)_\\(.application.id)_DD.zip\""},
                        [
                          [
                            "for_each",
                            [
                              {:jq, "[.application.companies // [] | to_entries[] | {idx: .key, value: .value}]"},
                              "company"
                            ],
                            [
                              [
                                "folder",
                                {:jq, "((.company.value.name // (\"Company_\" + ((.company.value.id // .company.idx)|tostring))) + \"_\" + (.company.value.applicant_type // \"company\"))"},
                                [
                                  [
                                    "folder",
                                    "Company KYC Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.company.value.company_kyc_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "company_kyc"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"CompanyKYC_\" + (.company_kyc.value.document_type // ((.company_kyc.value.id // .company_kyc.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.company_kyc.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "Company Business Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.company.value.company_business_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "business_info"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"BusinessInfo_\" + (.business_info.value.business_name // ((.business_info.value.id // .business_info.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.business_info.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "Company Credit Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.company.value.company_credit_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "company_credit"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"CompanyCredit_\" + (.company_credit.value.credit_bureau // ((.company_credit.value.id // .company_credit.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.company_credit.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ],
                                              [
                                                "folder",
                                                "Existing Loans",
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.company_credit.value.company_existing_loans // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                      "existing_loan"
                                                    ],
                                                    [
                                                      [
                                                        "folder",
                                                        {:jq, "(\"ExistingLoan_\" + (.existing_loan.value.lender_name // ((.existing_loan.value.id // .existing_loan.idx)|tostring)))"},
                                                        [
                                                          [
                                                            "for_each",
                                                            [
                                                              {:jq, "[.existing_loan.value.attachments // {} | to_entries[] | .value]"},
                                                              "attachment"
                                                            ],
                                                            [["download_attachment", {:jq, ".attachment"}]]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ]
                        ],
                        []
                      ]
                    ],
                    [ttl_minutes: 15]
                  ]
              }
            ]
          ]
        ]
      ]
    ]
  end
end
due_diligence_stage_export_encoded = due_diligence_stage_export_ast |> Macro.to_string() |> Base.encode64()

full_application_export_ast = quote do
  fn application, user ->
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
                export_documents_config: Dash.Automation.Helpers.DocumentExportHelper.export_documents_config(application, user, [])
              }
            ]
          ]
        ]
      ]
    ]
  end
end
full_application_export_encoded = full_application_export_ast |> Macro.to_string() |> Base.encode64()


create_company_action_encoded = create_company_action_ast |> Macro.to_string() |> Base.encode64()
application_source_contact_info_action_encoded = application_source_contact_info_action_ast |> Macro.to_string() |> Base.encode64()
meeting_metadata_action_encoded = meeting_metadata_action_ast |> Macro.to_string() |> Base.encode64()
preliminary_observations_action_encoded = preliminary_observations_action_ast |> Macro.to_string() |> Base.encode64()
loan_requirement_action_encoded = loan_requirement_action_ast |> Macro.to_string() |> Base.encode64()
company_business_info_action_encoded = company_business_info_action_ast |> Macro.to_string() |> Base.encode64()
company_credit_info_action_encoded = company_credit_info_action_ast |> Macro.to_string() |> Base.encode64()
company_existing_loans_action_encoded = company_existing_loans_action_ast |> Macro.to_string() |> Base.encode64()
company_kyc_info_action_encoded = company_kyc_info_action_ast |> Macro.to_string() |> Base.encode64()
company_verification_details_action_encoded = company_verification_details_action_ast |> Macro.to_string() |> Base.encode64()
company_gst_analysis_action_encoded = company_gst_analysis_action_ast |> Macro.to_string() |> Base.encode64()
company_financial_info_action_encoded = company_financial_info_action_ast |> Macro.to_string() |> Base.encode64()
company_document_esign_action_encoded = company_document_esign_action_ast |> Macro.to_string() |> Base.encode64()
summary_note_action_encoded = summary_note_action_ast |> Macro.to_string() |> Base.encode64()
commercial_doc_action_encoded = commercial_doc_action_ast |> Macro.to_string() |> Base.encode64()
dd_invoice_action_encoded = dd_invoice_action_ast |> Macro.to_string() |> Base.encode64()
aml_pep_screening_action_encoded = aml_pep_screening_action_ast |> Macro.to_string() |> Base.encode64()
legal_registry_review_action_encoded = legal_registry_review_action_ast |> Macro.to_string() |> Base.encode64()
closure_checklist_action_encoded = closure_checklist_action_ast |> Macro.to_string() |> Base.encode64()
risk_deviation_action_encoded = risk_deviation_action_ast |> Macro.to_string() |> Base.encode64()
underwriting_pack_action_encoded = underwriting_pack_action_ast |> Macro.to_string() |> Base.encode64()
credit_committee_action_encoded = credit_committee_action_ast |> Macro.to_string() |> Base.encode64()
cad_document_control_action_encoded = cad_document_control_action_ast |> Macro.to_string() |> Base.encode64()
cad_fee_stamp_action_encoded = cad_fee_stamp_action_ast |> Macro.to_string() |> Base.encode64()
disbursement_note_action_encoded = disbursement_note_action_ast |> Macro.to_string() |> Base.encode64()
tranche_workflow_action_encoded = tranche_workflow_action_ast |> Macro.to_string() |> Base.encode64()
sanction_kfs_action_encoded = make_company_sanction_details_action.("kfs", "Prepare the KFS draft and capture sanction terms.") |> Macro.to_string() |> Base.encode64()
sanction_generate_action_encoded = make_company_sanction_details_action.("generate", "Generate the sanction letter and capture sanction terms.") |> Macro.to_string() |> Base.encode64()
sanction_validate_action_encoded = make_company_sanction_details_action.("validate", "Validate the sanction letter and confirm approved terms.") |> Macro.to_string() |> Base.encode64()
sanction_credit_opinion_action_encoded = make_company_sanction_details_action.("credit-opinion", "Prepare the credit opinion pack based on sanction terms.") |> Macro.to_string() |> Base.encode64()
disbursal_validation_action_encoded = make_company_disbursal_details_action.("validation", "Run disbursement validation checks and confirm readiness for release.") |> Macro.to_string() |> Base.encode64()
disbursal_dn_action_encoded = make_company_disbursal_details_action.("dn", "Review the disbursement note and approve tranche-level release details.") |> Macro.to_string() |> Base.encode64()
disbursal_tranche_workflow_action_encoded = make_company_disbursal_details_action.("tranche-workflow", "Manage the tranche lifecycle and update release details.") |> Macro.to_string() |> Base.encode64()
disbursal_tranche_approval_action_encoded = make_company_disbursal_details_action.("tranche-approval", "Approve the tranche and finalise disbursal details.") |> Macro.to_string() |> Base.encode64()
company_profit_and_loss_review_action_encoded = company_profit_and_loss_review_action_ast |> Macro.to_string() |> Base.encode64()
company_balance_sheet_review_action_encoded = company_balance_sheet_review_action_ast |> Macro.to_string() |> Base.encode64()

stages = [
  ["Application Creation", []],
  ["Application Stage", [
    [0, "client_institution_creation", "Client / Institution Creation", "Capture and verify core entity details, deduplicate against existing UCIC records, classify the client and product segment, generate or link the application ID, and route the case to the correct team based on profile and location.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Collect entity details", create_company_action_encoded], ["Application Source and Contact Information", application_source_contact_info_action_encoded]], [], "8h"],
    [1, "first_interaction_mom", "First Interaction[MOM]", "Document the first client discussion in a standard MOM, capture funding context and early risk flags, record a clear Go/Defer/Reject recommendation with rationale, and preserve an audit-ready version history.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Meeting Metadata", meeting_metadata_action_encoded],["Business Overview", company_business_info_action_encoded], ["Funding Requirement", loan_requirement_action_encoded], ["Preliminary Observations", preliminary_observations_action_encoded], ["Draft MOM - Standard Template", preliminary_observations_action_encoded]], [], "8h"],
    [2, "resource_allocation", "Resource Allocation", "If MOM outcome is Go, assign RM and analyst ownership and lock accountability for downstream data collection and coordination.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [], [], "8h"],
    [3, "summary_note", "Summary Note", "For Go cases, prepare the Summary Note and checklist, run credit norms eligibility checks, and submit for MD review; outcomes are Approve (unlock Term Sheet), Query (revise and resubmit), or Reject (close with reason).", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Draft Summary Note", summary_note_action_encoded], ["Credit Norms Determination", company_credit_info_action_encoded], ["Review and Approve Summary Note", summary_note_action_encoded]], [], "8h"],
    [4, "term_sheet", "Term Sheet", "After Summary Note approval, draft and internally approve the Term Sheet with commercial terms, then share it with the client for acceptance, negotiation with controlled revision, or rejection; accepted cases move to DD.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Draft Term Sheet", commercial_doc_action_encoded], ["Review and Approve Term Sheet", commercial_doc_action_encoded], ["Share with Client / Negotiate / Accept", commercial_doc_action_encoded]], [], "8h"],
    [5, "non_disclosure_agreement", "Non-Disclosure Agreement (NDA)", "When confidentiality is requested, generate and finalize the NDA (including Legal review for any clause changes), execute with client e-sign, and allow controlled data sharing only after completion.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Draft NDA (Standard / Unedited)", commercial_doc_action_encoded], ["Negotiate / Revise NDA", commercial_doc_action_encoded], ["Approve and Execute NDA", commercial_doc_action_encoded], ["Export Docs", application_stage_export_encoded]], [], "8h"]
  ]],
  ["Due Diligence & KYC", [
    [0, "dd_invoice_process", "DD Invoice Process", "Create, upload, and track due diligence invoices and payment status through closure.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Generate DD Invoice", dd_invoice_action_encoded], ["Upload DD Invoice", dd_invoice_action_encoded], ["Mark DD Invoice Paid", dd_invoice_action_encoded]], [], "8h"],
    [1, "ckyc_data_extraction_company_individuals", "CKYC Data Extraction (Company & Individuals)", "Run CKYC extraction for the company and relevant individuals with mandatory OTP validation, then compare extracted and submitted KYC data and flag mismatches for review.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Extract Company CKYC", company_kyc_info_action_encoded], ["Extract Individual CKYC (OTP-based)", company_kyc_info_action_encoded], ["Compare CKYC vs Submitted Docs", company_kyc_info_action_encoded]], [], "8h"],
    [2, "aml_pep_screening_api_based", "AML / PEP Screening (API Based)", "Perform API-based AML/PEP checks for company and individuals, auto-clear no-hit cases, and escalate hit cases to Risk Head with mandatory visibility and no silent override.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Run AML / PEP API Check", aml_pep_screening_action_encoded], ["Raise AML / PEP Flag", aml_pep_screening_action_encoded], ["Risk Decision (Proceed / Reject)", aml_pep_screening_action_encoded]], [], "8h"],
    [3, "bureau_data_extraction_cibil", "Bureau Data Extraction (CIBIL)", "Extract and store CIBIL bureau data with consent and timestamp, while deferring detailed credit analysis to underwriting.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Extract CIBIL Report", company_credit_info_action_encoded], ["Store Bureau Snapshot", company_credit_info_action_encoded]], [], "8h"],
    [4, "mca_external_registry_verification", "MCA & External Registry Verification", "Fetch MCA and registry records, validate key legal profile details against submitted data, and flag mismatches for resolution.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Pull MCA Data", legal_registry_review_action_encoded], ["Validate Registry Data", legal_registry_review_action_encoded]], [], "8h"],
    [5, "legal_authority_borrowing_power_check", "Legal Authority & Borrowing Power Check", "Validate MOA/AOA borrowing authority, object clause fit, required board or shareholder approvals, and alignment with the proposed loan purpose.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Execute Legal Checklist", legal_registry_review_action_encoded], ["Company Secretary Sign-off", legal_registry_review_action_encoded]], [], "8h"],
    [6, "kyc_validation_risk_grading", "KYC Validation & Risk Grading", "Validate KYC document completeness and authenticity, assign Low/Medium/High risk grade, and persist the grade for underwriting and monitoring use.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Validate KYC Documents", company_kyc_info_action_encoded], ["Assign KYC Risk Grade", company_kyc_info_action_encoded]], [], "8h"],
    [7, "missing_documents_management", "Missing Documents Management", "Maintain a missing-documents register with owner, SLA, and dependency tracking, and enforce a hard stop until all mandatory documents are resolved.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Create Missing Docs List", closure_checklist_action_encoded], ["Track Document SLA", closure_checklist_action_encoded]], [], "8h"],
    [8, "field_visit_osv_conditional", "Field Visit & OSV (Conditional)", "Trigger OSV when policy or risk conditions apply, then capture field-visit evidence including physical documents, geotagged photos, and visit observations.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Trigger OSV", company_verification_details_action_encoded], ["Upload Visit Report", company_verification_details_action_encoded]], [], "8h"],
    [9, "loan_application_data_digitization", "Loan Application Data Digitization", "Digitize required loan application details into LOS (amount, purpose, applicant details, and signatories); file upload alone does not complete this step.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Digitize Application Data", create_company_action_encoded]], [], "8h"],
    [10, "moa_aoa_vetting", "MOA-AOA Vetting", "Review MOA/AOA clauses for borrowing and security enforceability, and capture restrictions, prerequisites, or conflicts with the proposed facility structure.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Review MOA / AOA", legal_registry_review_action_encoded], ["Capture Vetting Remarks", legal_registry_review_action_encoded]], [], "8h"],
    [11, "dd_scheduling_and_field_visit", "DD Scheduling and Field Visit", "Plan and track the DD field-visit schedule with clear owner, timing, scope, and stakeholder communication.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Schedule DD Visit", company_verification_details_action_encoded], ["Capture Visit Plan", company_verification_details_action_encoded]], [], "8h"],
    [12, "dd_completion_freeze", "DD Completion & Freeze", "Confirm all DD preconditions are complete (CKYC, AML/PEP, bureau, legal checks, and document closure), then freeze DD output and hand it off to underwriting.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Freeze DD Data", closure_checklist_action_encoded], ["Proceed", closure_checklist_action_encoded], ["Block Decision", closure_checklist_action_encoded], ["Export DD Documents", due_diligence_stage_export_encoded]], [], "8h"]
  ]],
  ["Underwriting", [
    [0, "underwriting_process_initiation", "1. Underwriting Process Initiation", "If DD can be proceeded, Business Head will capture whether the case is New Loan, Enhancement, or Rollover to apply correct underwriting logic. Task manager will assign RM and Sr.A again.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Identify case type", company_credit_info_action_encoded]], [], "8h"],
    [1, "pre_analysis_readiness_check", "2. Pre-Analysis Readiness Check", "Validate DD freeze, KYC, AML/PEP, bureau, and legal artefacts before starting analysis.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Validate DD Readiness", closure_checklist_action_encoded]], [], "8h"],
    [2, "field_visit_process_flow", "3. Field Visit Process Flow", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [], [], "8h"],
    [3, "kyc_verification", "4. KYC Verification", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [], [], "8h"],
    [4, "cibil_bureau_analysis", "CIBIL / Bureau Analysis", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [], [], "8h"],
    [5, "bank_statement_analysis", "6. Bank Statement Analysis", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [], [], "8h"],
    [6, "financial_analysis", "7. Financial Analysis", "Perform financial assessment using audited FS, GST and MIS. Analyse MIS 1. 3 Year Projections 2. Cash Flow Analysis 3. Ratio Analysis 4. ALM", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["ITR and Financials", company_financial_info_action_encoded], ["Profit and Loss Review", company_profit_and_loss_review_action_encoded], ["Balance Sheet Review", company_balance_sheet_review_action_encoded]], [], "8h"],
    [7, "comparison_gst_bank_stmt_mis", "8. Comparison -GSTBank Stmt- MIS", "Compare GST - Banking - MIS", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Prepare Analysis", company_gst_analysis_action_encoded]], [], "8h"],
    [8, "existing_credit_analysis", "9. Existing Credit Analysis", "Existing Loan Analysis(Charges + Lenders) and Credit Opinion", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Existing Loans Scetion", company_existing_loans_action_encoded]], [], "8h"],
    [9, "risk_assessment_deviation_identification", "Risk Assessment & Deviation Identification", "Identify deviations from credit policy and document mitigants.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Tag Deviations", risk_deviation_action_encoded]], [], "8h"],
    [10, "underwriting_notes_internal", "Underwriting Notes (Internal)", "Prepare internal underwriting notes for audit and internal reasoning (not CC facing).", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Create UW Notes", underwriting_pack_action_encoded], ["Profit and Loss Review", company_profit_and_loss_review_action_encoded]], [], "8h"],
    [11, "credit_appraisal_cam_preparation", "Credit Appraisal (CAM) Preparation", "Prepare CAM by consolidating financial, business, bureau and risk assessments. Query play: if there are any exceptions or aberrations assign to RM. RM will prepare appraisal note draft for submission and CAM report appraisal note.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Draft CAM", underwriting_pack_action_encoded], ["Balance Sheet Review", company_balance_sheet_review_action_encoded]], [], "8h"],
    [12, "review_finalize_cam", "Review & Finalize CAM", "Review CAM, raise queries, revise and finalize for CC submission.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Approve CAM", underwriting_pack_action_encoded], ["Financial Summary Review", company_financial_info_action_encoded]], [], "8h"],
    [13, "pre_cc_validation_checklist", "Pre-CC Validation Checklist", "Ensure all mandatory artefacts and approvals are in place before CC.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Run Validation Checklist", closure_checklist_action_encoded]], [], "8h"],
    [14, "lock_underwriting_data_submit_to_cc", "Lock Underwriting Data & Submit to CC", "Freeze underwriting data and submit the case to Credit Committee.", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Lock UW Data / Submit to CC", closure_checklist_action_encoded]], [], "8h"]
  ]],
  ["Credit Committee Process", [
    [0, "appraisal_note_finalisation", "Appraisal Note Finalisation", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Finalise Credit Note", credit_committee_action_encoded]], [], "8h"],
    [1, "select_credit_committee", "Select Credit Committee", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [], [], "8h"],
    [2, "cc_docket_preparation", "CC Docket Preparation", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Prepare CC Docket", credit_committee_action_encoded]], [], "8h"],
    [3, "schedule_credit_committee", "Schedule Credit Committee", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Schedule CC", credit_committee_action_encoded]], [], "8h"],
    [4, "credit_committee_review", "Credit Committee Review", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Review Proposal", credit_committee_action_encoded]], [], "8h"],
    [5, "cc_decision_capture", "CC Decision Capture", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Record Decision", credit_committee_action_encoded]], [], "8h"],
    [6, "conditions_definition", "Conditions Definition", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Define Conditions", credit_committee_action_encoded]], [], "8h"],
    [7, "query_resolution", "Query Resolution", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Query modal", credit_committee_action_encoded]], [], "8h"],
    [8, "deviation_approval_if_any", "Deviation Approval (if any)", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Approve Deviations", credit_committee_action_encoded]], [], "8h"],
    [9, "cc_approval", "CC Approval", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [], [], "8h"]
  ]],
  ["Credit Admin Process (CAD)", [
    [0, "kfs_preparation", "KFS Preparation", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Prepare KFS Draft", sanction_kfs_action_encoded]], [], "8h"],
    [1, "generation_validation_sanction_letter", "Generation and Validation of Sanction Letter", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Generate Sanction Letter", sanction_generate_action_encoded], ["Validate Sanction Letter", sanction_validate_action_encoded]], [], "8h"],
    [2, "generation_validation_sanction_letter_repeat", "Generation and Validation of Sanction Letter (Repeated for Four Actors)", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Actor-wise Validation", cad_document_control_action_encoded]], [], "8h"],
    [3, "share_sanction_letter_client_esign", "Share Sanction Letter with Client and E-sign [If Finalized]", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Initiate E-Sign Flow", company_document_esign_action_encoded]], [], "8h"],
    [4, "cp_doc_process", "C.P. Doc Process (Condition Precedent Documents)", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Capture CP Document Checklist", cad_document_control_action_encoded]], [], "8h"],
    [5, "esign_cp_docs", "E-sign - CP Docs", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Run CP E-Sign", company_document_esign_action_encoded]], [], "8h"],
    [6, "physical_and_digital_documents", "Physical and Digital Documents", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Track Physical and Digital Pack", cad_document_control_action_encoded]], [], "8h"],
    [7, "stamp_paper_process", "Stamp Paper Process", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Track Stamp Charges", cad_fee_stamp_action_encoded]], [], "8h"],
    [8, "pf_stamp_duty_invoice_raising_process", "PF / Stamp Duty Invoice Raising Process", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Raise Fee/Stamp Invoice", cad_fee_stamp_action_encoded]], [], "8h"],
    [9, "preparation_credit_opinion_doc", "Preparation of Credit Opinion Doc - Collect Feedback from Borrower's Other Lenders", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Prepare Credit Opinion Pack", sanction_credit_opinion_action_encoded]], [], "8h"],
    [10, "legal_validation_process", "Legal Validation Process (Including Send Back / Reject)", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Record Legal Validation Decision", legal_registry_review_action_encoded]], [], "8h"]
  ]],
  ["Disbursement Note Generation", [
    [0, "validation_checks", "VALIDATION CHECKS", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Run Disbursement Validation", disbursal_validation_action_encoded]], [], "8h"],
    [1, "dn_approval", "DN Approval", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Approve Disbursement Note", disbursal_dn_action_encoded]], [], "8h"],
    [2, "tranche_workflow", "Tranche Workflow", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Manage Tranche Lifecycle", disbursal_tranche_workflow_action_encoded]], [], "8h"],
    [3, "tranche_approval", "Tranche Approval", "", "data_capture", ["maker:role:maker_role", "checker:role:checker_role"], [["Approve Tranche", disbursal_tranche_approval_action_encoded], ["Export Full Application", full_application_export_encoded]], [], "8h"]
  ]],
  ["Document Vetting Process Flow", []]
]

# No dependencies, ASTs, UDFs, or UDLs yet (to be added iteratively)
uds = %{}
udf = %{}

company_business_info_udf = %{
  "company_business_info" => [
    %{"name" => "Comments on Business", "type" => "textarea"},
    %{"name" => "Products", "type" => "text"},
    %{"name" => "Services", "type" => "text"},
    %{"name" => "Comments on Products & Services", "type" => "textarea"}
  ]
}

company_ownership_info_udf = %{
  "ownership_info" => [
    %{"name" => "Comments on ownership", "type" => "textarea"},
    %{"name" => "Type of Shares", "type" => "text"},
    %{"name" => "Number of shares", "type" => "number"},
    %{"name" => "is Guarantor", "type" => "boolean"},
    %{"name" => "PAN Number", "type" => "text"},
  ]
}

# BS Current Assets fields
company_current_asset_udf = %{
  "company_current_asset" => [
    %{"name" => "Investment in Govt and other Trustee Securities", "type" => "text"},
    %{"name" => "Investment in Fixed Deposits", "type" => "text"},
    %{"name" => "Export receivables", "type" => "text"},
    %{"name" => "Instalments of deferred receivables", "type" => "text"},
    %{"name" => "Raw materials (imported)", "type" => "text"},
    %{"name" => "Raw materials (indigenious)", "type" => "text"},
    %{"name" => "Consumable spares (imported)", "type" => "text"},
    %{"name" => "Consumable spares (indigenious)", "type" => "text"},
    %{"name" => "Advance payments to suppliers", "type" => "text"},
    %{"name" => "Advance payment of taxes", "type" => "text"},
    %{"name" => "Other assets name 1", "type" => "text"},
    %{"name" => "Other assets amount 1", "type" => "text"},
    %{"name" => "Other assets name 2", "type" => "text"},
    %{"name" => "Other assets amount 2", "type" => "text"},
    %{"name" => "Other assets name 3", "type" => "text"},
    %{"name" => "Other assets amount 3", "type" => "text"},
  ]
}

# BS Non Current Assets fields
company_non_current_asset_udf = %{
  "company_non_current_asset" => [
    %{"name" => "Accumulated Depreciation", "type" => "text"},
    %{"name" => "Investment in Subsidiary/Affiliates", "type" => "text"},
    %{"name" => "Other Non current Investments", "type" => "text"},
    %{"name" => "Advance payments to Suppliers", "type" => "text"},
    %{"name" => "Deferred Receivables", "type" => "text"},
    %{"name" => "Non Consumable Spares", "type" => "text"},
    %{"name" => "Other Assets Name 1", "type" => "text"},
    %{"name" => "Other Assets Amount 1", "type" => "text"},
    %{"name" => "Other Assets Name 2", "type" => "text"},
    %{"name" => "Other Assets Amount 2", "type" => "text"},
    %{"name" => "Other Assets Name 3", "type" => "text"},
    %{"name" => "Other Assets Amount 3", "type" => "text"},
  ]
}

# BS Current Liabilities fields
company_current_liabilities_udf = %{
  "company_current_liabilities" => [
    %{"name" => "Short term borrowings from applicant bank", "type" => "text"},
    %{"name" => "Short term borrowings from other banks", "type" => "text"},
    %{"name" => "Other short term borrowings", "type" => "text"},
    %{"name" => "Dividend payable", "type" => "text"},
    %{"name" => "Other statutory liabilities", "type" => "text"},
    %{"name" => "Installments of term loans", "type" => "text"},
    %{"name" => "Other liabilities name 1", "type" => "text"},
    %{"name" => "Other liabilities amount 1", "type" => "text"},
    %{"name" => "Other liabilities name 2", "type" => "text"},
    %{"name" => "Other liabilities amount 2", "type" => "text"},
    %{"name" => "Other liabilities name 3", "type" => "text"},
    %{"name" => "Other liabilities amount 3", "type" => "text"},
  ]
}

# BS Non Current Liabilities fields
company_non_current_liabilities_udf = %{
  "company_non_current_liabilities" => [
    %{"name" => "Debentures", "type" => "text"},
    %{"name" => "Preference Shares (redeemable)", "type" => "text"},
    %{"name" => "Term Deposits", "type" => "text"},
  ]
}

# P&L Debits fields
company_debits_udf = %{
  "company_debits" => [
    %{"name" => "Number of Days", "type" => "number"},
    %{"name" => "Indigenous Spares", "type" => "text"},
  ]
}

sanction_details_udf = %{
  "sanction_letter_fees" => [
    %{"name" => "Fee Amount in Words", "type" => "text"}
  ]
}

companies_udf = %{
  "companies" => [
    %{"name" => "Meeting Date", "type" => "date"},
    %{"name" => "Meeting Time", "type" => "time"},
    %{"name" => "Meeting Link", "type" => "text"},
    %{
      "name" => "Invitees",
      "type" => "options",
      "prompt" => "Select Invitees",
      "options" => ["this will contain options"]
    },
    %{"name" => "Preliminary Observations", "type" => "text"}
  ]
}

application_udf = %{
  "application" => [
    %{
      "name" => "Application Type",
      "type" => "options",
      "prompt" => "Select Application Type",
      "options" => [
        "Working Capital [CC/OD]",
        "Term Loan",
        "Project Finance",
        "Syndicated Loan",
        "Revolving Credit Facility [RCF]",
        "Bank Guarantee [BG]",
        "Equipment/Machinery Loan",
        "Loan Against Property [LAP]",
        "Supply Chain Finance/Reverse Factoring",
        "MSME Working Capital",
        "Letter of Credit [LC]",
        "Invoice Discounting/Factoring"
      ]
    }
  ]
}

udf = udf
  |> Map.merge(company_current_asset_udf)
  |> Map.merge(company_non_current_asset_udf)
  |> Map.merge(company_current_liabilities_udf)
  |> Map.merge(company_non_current_liabilities_udf)
  |> Map.merge(company_debits_udf)
  |> Map.merge(sanction_details_udf)
  |> Map.merge(companies_udf)
  |> Map.merge(application_udf)
  |> Map.merge(company_business_info_udf)
  |> Map.merge(company_ownership_info_udf)



company_balance_sheet_udl =  DashWeb.Company.CompanyBalanceSheetLive.Utils.default_layout()
 |> Enum.map( fn
    ["comments_on_balance_sheet" = a, l, _] -> [a, l, "textarea"]
    ["total_investments" = a, _l, t] -> [a, "Investments", t]
    ["total_non_current_assets" = a, _l, t] -> [a, "Other Non-Current Assets", t]
    ["minority_interest" = a, _l, t] -> [a, "Deferred Tax Asset/(Liability)", t]
    ["company_current_asset" = field, label, ["assoc", asset_fields]] ->
      [
        field,
        label,
        [
          "assoc",
          Enum.map(asset_fields, fn
            ["short_term_investments" = af, _al, at] -> [af, "Short-Term loans and advances", at]
            entry -> entry
          end)
        ]
      ]
    ["company_non_current_asset" = field, label, ["assoc", asset_fields]] ->
      [
        field,
        label,
        [
          "assoc",
          Enum.map(asset_fields, fn
            ["total_non_current_assets" = af, _al, at] -> [af, "Other Non-Current Assets", at]
            entry -> entry
          end)
        ]
      ]
        x -> x
  end)

company_profit_and_loss_udl = DashWeb.Company.CompanyProfitAndLossAccountLive.Utils.default_layout()
 |> Enum.map( fn
    ["comments_on_profit_and_loss_account" = a, l, _] -> [a, l, "textarea"]
    ["gross_profit_ratio" = a, _l, t] -> [a, "Gross Margin Percentage", t]
    ["operating_income_ratio" = a, _l, t] -> [a, "Operating Profit", t]
    ["company_credits" = field, label, ["assoc", credit_fields]] ->
      [
        field,
        label,
        [
          "assoc",
          Enum.map(credit_fields, fn
            ["operating_income" = cf, _cl, ct] -> [cf, "Revenue from Operations", ct]
            ["total_other_income" = cf, _cl, ct] -> [cf, "Other Income", ct]
            ["exchange_fluctuation" = cf, _cl, ct] -> [cf, "PBDIT", ct]
            ["research_and_development_expenses" = cf, _cl, ct] -> [cf, "PBDT", ct]
            entry -> entry
          end)
        ]
      ]

    ["company_debits" = field, label, ["assoc", debit_fields]] ->
      [
        field,
        label,
        [
          "assoc",
          Enum.map(debit_fields, fn
            ["cost_and_expenses" = df, _dl, dt] -> [df, "Cost of Goods Sold", dt]
            ["admin_expenses" = df, _dl, dt] -> [df, "Employee Benefit Expenses", dt]
            ["operating_expenses" = df, _dl, dt] -> [df, "Finance Cost", dt]
            ["depreciation_and_amortisation" = df, _dl, dt] -> [df, "Depreciation", dt]
            ["tax_paid" = df, _dl, dt] -> [df, "Current Tax", dt]
            ["indirect_taxes_gst" = df, _dl, dt] -> [df, "Deferred Tax", dt]
            ["provision_for_taxation" = df, _dl, dt] -> [df, "Prior Period Tax", dt]
            entry -> entry
          end)
        ]
      ]
        x -> x
  end)

  sanction_details_udl = DashWeb.SanctionDetailsLive.Utils.default_layout()
  |> Enum.map(fn
    ["sanction_letter_fees" = f, l, ["assoc", t]] ->
      [
        f,
        l,
        ["assoc", t |> Enum.map(fn
          ["fee_type" = f, _, t] -> [f, "Fee Type*", ["options", ["CERSAI", "Bounce", "Cash Collection", "Collection Visit", "Foreclosure", "Part Payment", "Rate Revision", "Repayment A/C Swapping", "Delayed Payment In Grace Period", "Processing", "Due Diligence"]]]
            x -> x
          end)
        ]
      ]
    x -> x
  end)

application_udl =
    DashWeb.ProductApplicationLive.Utils.default_layout()
    |> Enum.map(fn
      ["lender_unique_id" = field, _label, type] -> [field, "Unique Identifier", type]
      ["primary_borrower" = field, _label, type] -> [field, "Legal Entity Name", type]
      ["branch_name" = field, l, type] -> [field, l, type]
      other -> other
    end)
    |> Enum.filter(fn
      ["primary_borrower_phone_number" | _] -> false
      _ -> true
    end)


  disbursal_details_udl = DashWeb.DisbursalDetailsLive.Utils.default_layout()

  udl = %{
    "application" => application_udl,
    "sanction_details" => sanction_details_udl,
    "disbursal_details" => disbursal_details_udl,
    "company_balance_sheet" => company_balance_sheet_udl,
    "company_profit_and_loss_accounts" => company_profit_and_loss_udl
  }
