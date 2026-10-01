# =============================================================================
# ACPL UBL - UBL_udc.exs
# Roles: ["maker:role:ubl_maker", "checker:role:ubl_checker"]
# OSP: Dash evaluates & RECORDS; credit decision / deviations / funds stay with Ardent (+ partner).
#
# -----------------------------------------------------------------------------
# VOCABULARY TABLE (UDF labels - BRE/RBAC/Extraction MUST match these strings exactly)
# Format: Label | Entity key | Read by (prompt / task)
# -----------------------------------------------------------------------------
# Sourcing Channel                          | application.udfd (Overview form)      | Banking ABB-window advisory (P3); Disbursal EMI-date advisory (P7). NOT used for entity routing.
# Constitution                               | loan_requirement.udfd (Loan Requirement form); synced to application.udfd on Loan Requirement save (loan_requirement_udv) | Entity/form routing (allowed_entities); coarse-type derivation (post_sanction_docs, assessment_program)
# Assessment Program*                       | loan_requirement.udfd (edited on Eligibility Check Programs tab only - not on Loan Requirement intake) | P4 Eligibility Check; P3/P4 financials_income** tab gating; BRE post-selection
# System Surrogate                          | loan_requirement.udfd (BRE)           | BRE-authored - not on Loan Requirement intake form
# FOIR %                                    | loan_requirement.udfd (BRE/system)    | System-calculated - not on Loan Requirement intake form
# Eligible EMI                              | loan_requirement.udfd (BRE)           | BRE-authored - not on Loan Requirement intake form
# Eligible Loan Amount                      | loan_requirement.udfd (BRE)           | BRE-authored - not on Loan Requirement intake form
# Band Migration Note                       | loan_requirement.udfd (BRE)           | BRE-authored - not on Loan Requirement intake form
# Catchment Distance (km)                   | loan_requirement                      | P2 fos_prescreen / validate_crm_data**
# Facility Type                              | loan_requirement.udfd                 | BRE top-up / BT applicability
# Existing ACPL / Group Exposure (₹)         | loan_requirement.udfd                 | BRE aggregate exposure and top-up / BT validation
# Top-up / BT* fields                        | loan_requirement.udfd                 | BRE policy checks for Retail and DST top-up / BT
# Negative-List Activity*                   | loan_requirement (+ business_info)     | P2 fos_prescreen; business_info capture
# Audited Financials + UDIN (2y)            | loan_requirement                      | P3 document_checklist**
# ITR (2y)                                  | loan_requirement                      | P3 document_checklist**
# GSTR (12M)                                | loan_requirement                      | P3 document_checklist**
# Bank Statement 12M                        | loan_requirement                      | P3 document_checklist**
# Bank Statement 6M (DST)                   | loan_requirement                      | P3 document_checklist**
# Business Registration Proof               | loan_requirement                      | P3 document_checklist**
# Ownership Proof (sale deed + EB bill)     | loan_requirement                      | P3 document_checklist**
# Rent Agreement                            | loan_requirement                      | P3 document_checklist**
# Cash-Sales Ledger/Bills (DST)             | loan_requirement                      | P3 document_checklist**
# CPV Reports                               | loan_requirement                      | P3 document_checklist**
# FI Report                                 | loan_requirement                      | P3 document_checklist**
# Loan Details, Tenure & ROI Verified       | loan_requirement                      | P3 document_checklist** (extended)
# Loan Application Form                     | loan_requirement                      | P3 document_checklist** (extended)
# (Per-entity Constitution* removed - constitution is captured once on loan_requirement.udfd["Constitution"]
# on the Loan Requirement form, then synced to application.udfd["Constitution"] by
# loan_requirement_udv on save, so downstream entity/document/bureau routing that reads
# application.udfd keeps working unchanged.)
# Constitution options map to system forms: Proprietorship / Self Employed professional -> Sole Prop; Partnerships / Limited liability partnerships -> Partnership; One person / Private limited / Public limited companies -> Company
# Is SEP (Self-Employed Professional)?      | sole_proprietorships                  | P2 validate_crm_data**; P3 KYC SEP docs
# Profession                                | sole_proprietorships                  | P2 validate_crm_data**
# Professional Qualification Certificate    | sole_proprietorships                  | P2 validate_crm_data**; P3 KYC document_type
# Occupation*                               | sole_proprietorships                  | P2 validate_crm_data** (UDV)
# Company Sub-Type*                         | companies (+ company_business_info)   | P2 validate_crm_data**; P3 KYC LLP branch; P6 Board Resolution gate
# Declare Sister Concern                    | *_business_info (Band D) | P2 validate_crm_data** only (hidden on main Business Details)
# Sister Concern ID                         | *_business_info (Band D) | Auto-stamped on entry; registry linkage key
# sister_concerns (list)                    | *_business_info.udfd | Registry spine on SP / PF / Company business info
# SC Banking / ITR slice fields             | *_business_info.udfd | Form stubs on banking_analysis** / financials_income** (stub-local UDFs)
# Assessed Annual Turnover                  | sole_proprietorship_business_info / partnership_firm_business_info / company_business_info | P2 validate_crm_data**
# Industry Margin %                         | loan_requirement (Eligibility Check override) | P4 run_eligibility_bre**; Manual-source lever for GTP/GST
# Industry Classification                   | *_business_info                       | Eligibility Check (drives default Industry-sourced Industry Margin %)
# USL from promoters / USL to promoters     | *_business_info                       | Eligibility Check ITR
# Positive PAT/TNW last 2 years             | *_business_info                       | Eligibility Check ITR/GST
# GTP/GST Margin Source                     | loan_requirement (Eligibility Check)  | P4 run_eligibility_bre**
# Business Growth                            | *_business_info                       | Eligibility Check GTP/GST
# Tangible Net Worth                        | *_balance_sheet                       | Eligibility Check ITR
# GST Turnover 12M / Cash Sales Validated   | *_gst_analysis                        | Eligibility Check GST (cash sales moved from GRP to GST in Phase 3)
# (GTP Turnover Basis removed in Phase 3 - turnover is now auto-selected as
#  the higher of Financials/Banking credit per policy, not maker-chosen.)
# Requested Loan Amount (applied_loan_amount)| loan_requirement (core)               | Eligibility Check - shared input for all 5 program calculators
# PF GST %                                  | loan_application_fee                  | Eligibility Check Disbursement Preview
# Total Repayment P and I / Overall         | disbursal_details                     | Eligibility Check Disbursement Preview
# Negative-List Activity*                   | *_business_info (see also loan_requirement) | P2 validate_crm_data**
# Female Member Present                     | *_business_info                       | DST-only ⚑ visibility gated by Sourcing Channel (P2 validate_crm_data**)
# CMR Rank (1-10)                           | sole_proprietorship_credit_info / partnership_firm_credit_info / company_credit_info | P3 bureau_pull**
# Live Private Funding Accounts (count)     | sole_proprietorship_banking_analysis (+ firm/company) | P3 banking_analysis**
# Deviation Type (type)                     | deviations                            | P4 deviation_entry**; P5 credit_review**
# Deviation Related to (reason)             | deviations                            | P4 deviation_entry**
# Deviation Description (comments)          | deviations                            | P4 deviation_entry**
# Level                                     | deviations                            | P4 deviation_entry**
# Status                                    | disbursal_details (PDD)                | P6 pdd_tracking**
# Partner / Program Share % / Partner Decision / Partner Reference | an ction_details (inline in partner_gate_ast, not Band D) | P5 partner_sanction_gate**
# Co-Lending Split - Partner Share Amount   | disbursal_details                     | P6 disbursal**
# PDD Item                                  | disbursal_details                     | P6 pdd_tracking**
# OTC Approval Level                        | disbursal_details                     | P6 pdd_tracking**
# Due Date                                  | disbursal_details                     | P6 pdd_tracking**
# Received Date                             | disbursal_details                     | P6 pdd_tracking**
# -----------------------------------------------------------------------------
# Band D = `udf` Map.merge section - Band E = `udl` map - exactly one canonical place each.
# =============================================================================
alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
alias DashWeb.Utils.Layout, as: LayoutUtils

# Unified Create Entities Action
create_entities_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    # Entity routing - driven by application.udfd["Constitution"]. Constitution is
    # captured on the Loan Requirement form and synced here by loan_requirement_udv
    # on save (see loan_requirements_ast).
    app_udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}
    loan_requirement = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") || %{}
    selected_constitution =
      Map.get(app_udfd, "Constitution") ||
        Map.get(Map.get(loan_requirement, :udfd) || Map.get(loan_requirement, "udfd") || %{}, "Constitution")

    allowed =
      case selected_constitution do
        c when c in ["Proprietorship", "Self Employed professional"] -> [:sole_proprietorship]
        c when c in ["Partnerships", "Limited liability partnerships"] -> [:sole_proprietorship, :partnership_firm]
        c when c in ["One person companies", "Private limited companies", "Public limited companies"] -> [:sole_proprietorship, :company]
        _ -> [:sole_proprietorship, :company, :partnership_firm]
      end
      |> MapSet.new()

    companies =
      if MapSet.member?(allowed, :company) do
        Map.get(application, :companies) || Map.get(application, "companies") || []
      else
        []
      end

    sole_props =
      if MapSet.member?(allowed, :sole_proprietorship) do
        Map.get(application, :sole_proprietorships, []) || Map.get(application, "sole_proprietorships") || []
      else
        []
      end

    partnership_firms =
      if MapSet.member?(allowed, :partnership_firm) do
        Map.get(application, :partnership_firms, []) || Map.get(application, "partnership_firms") || []
      else
        []
      end

    udfd_of = fn record ->
      Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
    end

    sep_truthy? = fn value ->
      value in [true, "true", "True", "Yes", "yes", 1, "1"]
    end

    sole_prop_udf_defs = [
      %{
        "name" => "Caste",
        "type" => "options",
        "prompt" => "Select caste",
        "options" => ["OC", "BC", "ScheduledCaste", "ScheduledTribes", "OBC", "General", "Minority", "Other"]
      },
      %{"name" => "Is SEP (Self-Employed Professional)?", "type" => "boolean"},
      %{
        "name" => "Profession",
        "type" => "options",
        "prompt" => "Select profession (SEP)",
        "options" => ["CA", "CMA", "CFA", "Architect", "BDS/MDS", "BAMS/BHMS", "CS", "MBBS/MD/DNB"]
      },
      %{"name" => "Professional Qualification Certificate", "type" => "boolean"},
      %{
        "name" => "Occupation*",
        "type" => "options",
        "prompt" => "Select occupation",
        "options" => ["Salaried", "SelfEmployed", "Professional", "Business", "GovernmentEmployee", "NRI", "Other"]
      }
    ]

    company_udf_defs = [
      %{
        "name" => "Company Sub-Type*",
        "type" => "options",
        "prompt" => "Select company sub-type",
        "options" => ["OPC", "Private Limited", "Public Limited"]
      }
    ]

    partnership_udf_defs = [
      %{"name" => "Partnership Firm Registration Number", "type" => "text"},
      %{"name" => "LLP Registration Number", "type" => "text"}
    ]

    require_udfd_fields = fn cs, fields ->
      udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

      Enum.reduce(fields, cs, fn field_name, acc ->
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

    # UDF errors land on :udfd and often look like a silent save failure in the UI.
    sole_prop_udv = fn changeset ->
      changeset
      |> Ecto.Changeset.validate_required(
        [:name, :dob, :mobile_number, :email, :gender, :applicant_type],
        message: "This field is required!"
      )
      |> then(fn cs -> require_udfd_fields.(cs, ["Occupation*"]) end)
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        if sep_truthy?.(Map.get(udfd, "Is SEP (Self-Employed Professional)?")) do
          Enum.reduce(
            ["Profession", "Professional Qualification Certificate"],
            cs,
            fn field_name, acc ->
              case Map.fetch(Ecto.Changeset.get_field(acc, :udfd) || %{}, field_name) do
                {:ok, value} when value in [nil, "", [], false] ->
                  Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required when SEP")

                :error ->
                  Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required when SEP")

                _ ->
                  acc
              end
            end
          )
        else
          cs
        end
      end)
    end

    company_udv = fn changeset ->
      changeset
      |> Ecto.Changeset.validate_required(
        [:name, :registration_date, :applicant_type, :mobile_number, :email],
        message: "This field is required!"
      )
      |> then(fn cs -> require_udfd_fields.(cs, ["Company Sub-Type*"]) end)
    end

    partnership_firm_udv = fn changeset ->
      changeset
      |> Ecto.Changeset.validate_required(
        [:name, :registration_date, :applicant_type, :mobile_number, :email],
        message: "This field is required!"
      )
    end

    company_table_form =
      [
        "table_form",
        %{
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
            %{
              label: "Company Name",
              render: fn record ->
                Map.get(record, :name) || Map.get(record, "name") || "-"
              end
            },
            %{
              label: "Constitution",
              render: fn record ->
                Map.get(app_udfd, "Constitution") || "-"
              end
            },
            %{
              label: "Company Sub-Type",
              render: fn record ->
                Map.get(udfd_of.(record), "Company Sub-Type*") || "-"
              end
            },
            %{
              label: "Date of Incorporation",
              render: fn record ->
                case Map.get(record, :registration_date) || Map.get(record, "registration_date") do
                  %Date{} = date -> Date.to_iso8601(date)
                  %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                  nil -> "-"
                  other -> to_string(other)
                end
              end
            },
            AttachmentHelpers.column("companies")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.Company.CompanyLive.FormComponent,
              inner_id: "company-" <> to_string(app_id || :new),
              layout_key: "companies",
              module_assigns: %{
                application_id: app_id,
                udv: company_udv,
                udf: company_udf_defs
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: app_id,
                  udv: company_udv,
                  udf: company_udf_defs
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  company: record,
                  udv: company_udv,
                  udf: company_udf_defs
                }
              }
            end
          }
        }
      ]

    sole_prop_table_form =
      [
        "table_form",
        %{
          title: (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop"),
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
              label: "Constitution",
              render: fn record ->
                Map.get(app_udfd, "Constitution") || "-"
              end
            },
            %{
              label: "Is SEP",
              render: fn record ->
                case Map.get(udfd_of.(record), "Is SEP (Self-Employed Professional)?") do
                  true -> "Yes"
                  false -> "No"
                  nil -> "-"
                  other -> to_string(other)
                end
              end
            },
            %{
              label: "Profession",
              render: fn record ->
                Map.get(udfd_of.(record), "Profession") || "-"
              end
            },
            %{
              label: "Mobile",
              render: fn record ->
                Map.get(record, :mobile_number) || Map.get(record, "mobile_number") || "-"
              end
            },
            AttachmentHelpers.column("sole_proprietorships")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SoleProprietorship.SoleProprietorshipLive.FormComponent,
              inner_id: "sole-proprietorship-" <> to_string(app_id || :new),
              layout_key: "sole_proprietorships",
              module_assigns: %{
                application_id: app_id,
                udv: sole_prop_udv,
                udf: sole_prop_udf_defs
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: app_id,
                  udv: sole_prop_udv,
                  udf: sole_prop_udf_defs
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  sole_proprietorship: record,
                  udv: sole_prop_udv,
                  udf: sole_prop_udf_defs
                }
              }
            end
          }
        }
      ]

    partnership_firm_table_form =
      [
        "table_form",
        %{
          title: "Partnership Firms",
          records: partnership_firms,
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
            %{
              label: "Name",
              render: fn record ->
                Map.get(record, :name) || Map.get(record, "name") || "-"
              end
            },
            %{
              label: "Constitution",
              render: fn record ->
                Map.get(app_udfd, "Constitution") || "-"
              end
            },
            %{
              label: "Applicant Type",
              render: fn record ->
                Map.get(record, :applicant_type) || Map.get(record, "applicant_type") || "-"
              end
            },
            %{
              label: "Mobile",
              render: fn record ->
                Map.get(record, :mobile_number) || Map.get(record, "mobile_number") || "-"
              end
            },
            AttachmentHelpers.column("partnership_firms")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.PartnershipFirm.PartnershipFirmLive.FormComponent,
              inner_id: "partnership-firm-" <> to_string(app_id || :new),
              layout_key: "partnership_firms",
              module_assigns: %{
                application_id: app_id,
                udv: partnership_firm_udv,
                udf: partnership_udf_defs
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: app_id,
                  udv: partnership_firm_udv,
                  udf: partnership_udf_defs
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  partnership_firm: record,
                  udv: partnership_firm_udv,
                  udf: partnership_udf_defs
                }
              }
            end
          }
        }
      ]

    has_sep? =
      Enum.any?(sole_props, fn record ->
        sep_truthy?.(Map.get(udfd_of.(record), "Is SEP (Self-Employed Professional)?"))
      end)

    sep_attachment_rows =
      if has_sep? do
        [
          [
            "text",
            "SEP selected: upload Professional Qualification Certificate on the sole-proprietorship attachments and complete Profession."
          ]
        ]
      else
        []
      end

    sole_prop_tab =
      [
        "sole-props-tab",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        [
          "multi",
          [
            [
              "text",
              "Constitution is set on the application (Overview). If Is SEP (Self-Employed Professional)? is true, Profession and Professional Qualification Certificate are required."
            ]
          ] ++ sep_attachment_rows ++ [sole_prop_table_form]
        ]
      ]

    partnership_tab =
      [
        "partnership-firms-tab",
        ["text", "Partnership Firms"],
        [
          "multi",
          [
            [
              "text",
              "Partnership entity. HUF-partner firms are not eligible (advisory - BRE enforces later)."
            ],
            partnership_firm_table_form
          ]
        ]
      ]

    companies_tab =
      [
        "companies-tab",
        ["text", "Companies"],
        [
          "multi",
          [
            [
              "text",
              "Company entity. Capture Company Sub-Type* (OPC / Private Limited / Public Limited)."
            ],
            company_table_form
          ]
        ]
      ]

    # Entity routing: show only the entity tabs permitted by application.udfd["Constitution"].
    # Sole Proprietorship is always available; Partnerships/LLP add Partnership;
    # One person/Private/Public companies add Company; unset shows all three.
    tabs =
      [sole_prop_tab] ++
        (if MapSet.member?(allowed, :partnership_firm), do: [partnership_tab], else: []) ++
        (if MapSet.member?(allowed, :company), do: [companies_tab], else: [])

    [
      [
        "create_entities",
        ["text", "Create Entities"],
        ["tabs", tabs]
      ]
    ]
  end
end


# Unified Ownership/Dependent Info Action
unified_ownership_info_action_ast = quote do
  fn application, _user ->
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

    sole_props = (Map.get(application, :sole_proprietorships, []) || [])
      |> Enum.filter(fn sp ->
        applicant_type = Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")
        applicant_type == "Applicant"
      end)

    sole_prop_dependent_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:age_in_years, :is_earning, :is_student, :occupation, :relationship_with_borrower, :name, :gender, :martial_status],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Occupation*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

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

    # Company ownership tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)

        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        ownership_info =
          Map.get(company, :ownership_info) ||
            Map.get(company, "ownership_info") ||
            []

        ownership_records =
          cond do
            is_list(ownership_info) -> ownership_info
            is_map(ownership_info) -> [ownership_info]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Ownership Info",
              records: ownership_records,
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
                %{label: "Name", render: fn record ->
                    Map.get(record, :name) ||
                      Map.get(record, "name") ||
                      "-"
                  end},
                %{label: "Owner Type", render: fn record ->
                    Map.get(record, :owner_type) ||
                      Map.get(record, "owner_type") ||
                      "-"
                  end},
                %{label: "Share In Profit", render: fn record ->
                    value =
                      Map.get(record, :share_in_profit) ||
                        Map.get(record, "share_in_profit")

                    cond do
                      value in [nil, ""] -> "-"
                      true -> to_string(value)
                    end
                  end},
                AttachmentHelpers.column("ownership_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.OwnershipInfoLive.FormComponent,
                  inner_id: "company-ownership-info-" <> tab_id,
                  layout_key: "ownership_info",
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
                      ownership_info: record
                    }
                  }
                end
              }
            }
          ]

        [
          "ownership-info-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "Review owners, roles, and share in profit for this company."],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies-ownership",
            ["text", "No Companies"],
            ["text", "Create a company before adding ownership information."]
          ]]

        data ->
          data
      end

    # Sole prop dependent info tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)

        dependent_info_entries =
          Map.get(sp, :sole_proprietorship_dependent_info, []) || []

        table_form =
          [
            "table_form",
            %{
              title: "Dependent Information",
              records: dependent_info_entries,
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
                            _ -> nil
                          end
                        _ -> nil
                      end
                    end

                    dob = Map.get(record, :dob) ||
                          Map.get(record, "dob") ||
                          Map.get(record, :date_of_birth) ||
                          Map.get(record, "date_of_birth")

                    case dob do
                      nil ->
                        Map.get(record, :age_in_years) ||
                          Map.get(record, "age_in_years") ||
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
                %{label: "Gender", render: fn record ->
                    Map.get(record, :gender) ||
                      Map.get(record, "gender") ||
                      "-"
                  end},
                %{label: "Relationship", render: fn record ->
                    Map.get(record, :relationship_with_borrower) ||
                      Map.get(record, "relationship_with_borrower") ||
                      Map.get(record, :relationship) ||
                      Map.get(record, "relationship") ||
                      Map.get(record, :relationship_with_applicant) ||
                      Map.get(record, "relationship_with_applicant") ||
                      "-"
                end},
                AttachmentHelpers.column("sole_proprietorship_dependent_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.DependentInfoLive.FormComponent,
                  inner_id: "dependent-info-" <> tab_id,
                  layout_key: "sole_proprietorship_dependent_info",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                    udv: sole_prop_dependent_info_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      udv: sole_prop_dependent_info_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      dependent_info: record,
                      udv: sole_prop_dependent_info_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "dependent-info-" <> tab_id,
          ["text", Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"],
          [
            "multi",
            [
              ["text", "Capture and maintain dependent family member information."],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-dependent",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before capturing dependent information."]
          ]]

        data ->
          data
      end

    # Partnership firm ownership info tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id")
        tab_id = to_string(pf_id || :new)

        pf_name =
          Map.get(pf, :name) ||
            Map.get(pf, "name") ||
            "Partnership Firm"

        ownership_info =
          Map.get(pf, :partnership_firm_ownership_info) ||
            Map.get(pf, "partnership_firm_ownership_info") ||
            []

        ownership_records =
          cond do
            is_list(ownership_info) -> ownership_info
            is_map(ownership_info) -> [ownership_info]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Ownership Info",
              records: ownership_records,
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
                %{label: "Name", render: fn record ->
                    Map.get(record, :name) ||
                      Map.get(record, "name") ||
                      "-"
                  end},
                %{label: "Owner Type", render: fn record ->
                    Map.get(record, :owner_type) ||
                      Map.get(record, "owner_type") ||
                      "-"
                  end},
                %{label: "Share In Profit", render: fn record ->
                    value =
                      Map.get(record, :share_in_profit) ||
                        Map.get(record, "share_in_profit")

                    cond do
                      value in [nil, ""] -> "-"
                      true -> to_string(value)
                    end
                  end},
                AttachmentHelpers.column("partnership_firm_ownership_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.OwnershipInfoLive.FormComponent,
                  inner_id: "partnership-firm-ownership-info-" <> tab_id,
                  layout_key: "partnership_firm_ownership_info",
                  module_assigns: %{
                    application_id: app_id,
                    partnership_firm_id: pf_id,
                    partnership_firm_name: pf_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name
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
                      ownership_info: record
                    }
                  }
                end
              }
            }
          ]

        [
          "partnership-firm-ownership-info-" <> tab_id,
          ["text", pf_name],
          [
            "multi",
            [
              ["text", "Review owners, roles, and share in profit for this partnership firm."],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-ownership",
            ["text", "No Partnership Firms"],
            ["text", "Create a partnership firm before adding ownership information."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-ownership-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-dependent-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-ownership-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-ownership-info", ["text", "Ownership / Dependent Information"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

create_entities_action_encoded = create_entities_action_ast |> Macro.to_string() |> Base.encode64()

unified_ownership_info_action_encoded = unified_ownership_info_action_ast |> Macro.to_string() |> Base.encode64()

loan_requirements_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    loan_requirement =
      Map.get(application, :loan_requirement) ||
        Map.get(application, "loan_requirement")

    loan_requirement_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:applied_loan_amount, :applied_loan_tenure],
        message: "This field is required!"
      )
        |> then(fn cs ->
          udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
          udf_required_fields = []

          Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
            case Map.fetch(udfd, field_name) do
              {:ok, value} when value in [nil, "", []] ->
                Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

              _ ->
                acc
            end
          end)
        end)
        |> then(fn cs ->
          # Constitution is captured here (Loan Requirement) but drives entity/document/
          # bureau routing everywhere via application.udfd["Constitution"]. Sync it into
          # the application on a clean save so downstream reads keep working unchanged.
          if cs.errors == [] do
            lr_udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
            lr_constitution = Map.get(lr_udfd, "Constitution")
            app_udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}

            if not is_nil(lr_constitution) and Map.get(app_udfd, "Constitution") != lr_constitution do
              synced_udfd = Map.put(app_udfd, "Constitution", lr_constitution)

              try do
                application
                |> Ecto.Changeset.change(%{udfd: synced_udfd})
                |> Dash.Repo.update()
              rescue
                _ -> :ok
              end
            end
          end

          cs
        end)

    end

    records =
      case loan_requirement do
        nil -> []
        record -> [record]
      end

    # Helper function to calculate EMI
    calculate_emi = fn rec ->
      # Extract values for EMI calculation
      loan_amount = Map.get(rec, :applied_loan_amount) || Map.get(rec, "applied_loan_amount")
      interest_rate = Map.get(rec, :applied_loan_interest) || Map.get(rec, "applied_loan_interest")
      tenure = Map.get(rec, :applied_loan_tenure) || Map.get(rec, "applied_loan_tenure")

      # Convert loan_amount to numeric value (handle Money struct)
      principal = case loan_amount do
        %Money{} = money -> money.amount / 100.0  # Convert from paise to rupees
        %{amount: amount} ->
          case Map.get(loan_amount, :currency) do
            :INR -> amount / 100.0
            _ -> amount
          end
        %{"amount" => amount} -> amount / 100.0
        amount when is_number(amount) -> amount
        _ -> nil
      end

      # Convert interest rate to decimal (handle percentage)
      monthly_rate = case interest_rate do
        rate when is_number(rate) -> rate / 12.0 / 100.0  # Convert annual percentage to monthly decimal
        _ -> nil
      end

      # Tenure is captured in months on applied_loan_tenure.
      months = case tenure do
        months_val when is_integer(months_val) -> months_val
        months_val when is_binary(months_val) ->
          case Integer.parse(months_val) do
            {int_val, _} -> int_val
            :error -> nil
          end
        months_val when is_number(months_val) -> trunc(months_val)
        _ -> nil
      end

      # Calculate EMI if all values are present
      case {principal, monthly_rate, months} do
        {p, r, n} when is_number(p) and is_number(r) and is_integer(n) and p > 0 and r > 0 and n > 0 ->
          # EMI formula: (P * r * (1 + r)^n) / ((1 + r)^n - 1)
          one_plus_r_power_n = :math.pow(1 + r, n)
          numerator = p * r * one_plus_r_power_n
          denominator = one_plus_r_power_n - 1
          if denominator > 0 do
            emi_amount = numerator / denominator
            # Convert to Money struct (in paise)
            %Money{amount: trunc(emi_amount * 100), currency: :INR}
          else
            nil
          end
        _ -> nil
      end
    end

    # Process records to populate calculated affordable_emi
    records_with_calculated_emi = Enum.map(records, fn rec ->
      calculated_emi = calculate_emi.(rec)
      case calculated_emi do
        %Money{} = emi ->
          # Populate affordable_emi with calculated value
          rec
          |> Map.put(:affordable_emi, emi)
          |> Map.put("affordable_emi", emi)
        _ -> rec
      end
    end)

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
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

    format_integer = fn value ->
      case value do
        nil -> "-"
        value when is_integer(value) -> to_string(value)
        value when is_binary(value) -> value
        other -> to_string(other)
      end
    end

    # LoanRequirement FormComponent does NOT expand ["udfd", label, ["map", ...]] the way
    # FOS does - that becomes a blank text box. Match EPL/HF: layout_key only; Band D
    # option UDFs (Negative-List Activity*, ...) expand via bare udfd.
    # Assessment Program* is NOT in Band D here - selected on Eligibility Check only.

    table_form =
      [
        "table_form",
        %{
          title: "Loan Requirements",
          records: records_with_calculated_emi,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Requested Loan Amount*",
              render: fn rec -> format_money.(Map.get(rec, :applied_loan_amount) || Map.get(rec, "applied_loan_amount")) end
            },
            %{
              label: "Tenure (months)",
              render: fn rec ->
                t = Map.get(rec, :applied_loan_tenure) || Map.get(rec, "applied_loan_tenure")
                if t in [nil, ""], do: "-", else: "#{t} months"
              end
            },
            %{
              label: "ROI (%)*",
              render: fn rec -> format_percent.(Map.get(rec, :applied_loan_interest) || Map.get(rec, "applied_loan_interest")) end
            },
            %{
              label: "Affordable EMI",
              render: fn rec ->
                format_money.(Map.get(rec, :affordable_emi) || Map.get(rec, "affordable_emi"))
              end
            },
            %{
              label: "End Use",
              render: fn rec -> Map.get(rec, :end_use) || Map.get(rec, "end_use") || "-" end
            },
            %{
              label: "Constitution",
              render: fn _rec ->
                app_udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}
                lr = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") || %{}
                lr_udfd = Map.get(lr, :udfd) || Map.get(lr, "udfd") || %{}
                Map.get(app_udfd, "Constitution") || Map.get(lr_udfd, "Constitution") || "-"
              end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("loan_requirement")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.LoanRequirementLive.FormComponent,
              inner_id: "loan-requirement-" <> to_string(application.id || :new),
              layout_key: "loan_requirement",
              module_assigns: %{
                application_id: application.id,
                udv: loan_requirement_udv
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id,
                  udv: loan_requirement_udv
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  loan_requirement: rec,
                  udv: loan_requirement_udv
                }
              }
            end
          }
        }
      ]

    content_items =
      [
        ["text", "Enter loan amount, tenure, ROI, affordable EMI, end use and constitution. Assessment Program* is selected later on Eligibility Check."],
        table_form,
        ["text", "Tick Loan Details, Tenure & ROI Verified after confirming the captured terms."],
      ]

    [
      [
        "loan_requirement",
        ["text", "Loan Requirement"],
        [
          "multi",
          content_items
        ]
      ]
    ]
  end
end

loan_requirements_encoded = loan_requirements_ast |> Macro.to_string() |> Base.encode64()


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

# Unified KYC Info Action
unified_kyc_info_action_ast = quote do
  alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
  alias DashWeb.Utils.Layout, as: LayoutUtils
  fn application, _user ->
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

    partnership_firm_kyc_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:document_type, :document_uid, :issued_by, :verification_status],
        message: "This field is required!"
      )
    end

    # Document-type options per constitution / entity tree
    individual_doc_types = [
      "PAN", "Aadhar", "Passport", "Voter ID", "Driving License", "Photo", "Form 60"
    ]

    sole_prop_doc_types =
      individual_doc_types ++ [
        "Udyam", "Udhyam", "Registration Certificate", "GST", "Shop & Establishment", "MSME", "Trade License"
      ]

    sole_prop_sep_doc_types =
      sole_prop_doc_types ++ ["Professional Qualification Certificate"]

    partnership_doc_types =
      individual_doc_types ++ [
        "Partnership Deed", "Firm PAN", "Letter of Partnership",
        "Registration Certificate", "Udyam", "Udhyam", "GST",
        "Shop & Establishment", "MSME", "Trade License"
      ]

    company_doc_types =
      individual_doc_types ++ [
        "MoA & AoA (certified)", "Certificate of Incorporation",
        "Commencement Certificate", "Board Resolution",
        "Udyam", "Udhyam", "GST", "Shop & Establishment", "MSME", "Trade License"
      ]

    company_llp_doc_types =
      company_doc_types ++ ["LLP Agreement", "Form 2"]

    pan_policy_text = [
      "text",
      "PAN mandatory for entity AND individuals (ACPL policy)."
    ]

    reshape_kyc_layout = fn default_layout, doc_types ->
      default_layout
      |> Enum.map(fn
        ["document_type" = f, _, _] -> [f, "Document Type", ["options", doc_types]]
        other -> other
      end)
      |> LayoutUtils.attachments_at_bottom()
    end

    sep_truthy? = fn value ->
      value in [true, "true", "True", "Yes", "yes", 1, "1"]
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

        company_udfd = Map.get(company, :udfd) || Map.get(company, "udfd") || %{}
        company_sub_type = Map.get(company_udfd, "Company Sub-Type*")

        company_kyc_layout =
          reshape_kyc_layout.(
            DashWeb.Company.KycInfoLive.Utils.default_layout(),
            if(company_sub_type == "LLP", do: company_llp_doc_types, else: company_doc_types)
          )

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
                      "-"
                  end},
                %{label: "Document UID", render: fn record ->
                    Map.get(record, :document_uid_v1) ||
                      Map.get(record, "document_uid_v1") ||
                      Map.get(record, :document_uid) ||
                      Map.get(record, "document_uid") ||
                      "-"
                  end},
                %{label: "Verification Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      "-"
                  end},
                AttachmentHelpers.column("company_kyc_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.KycInfoLive.FormComponent,
                  inner_id: "company-kyc-info-" <> tab_id,
                  layout_key: "company_kyc_info",
                  layout: company_kyc_layout,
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
              pan_policy_text,
              ["text", "Track KYB/KYC documents, statuses, and renewals."],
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
                Map.get(udhyam_udfd, "Self Attested*") ||
                Map.get(cpv_udfd, "Self Attested*") ||
                "-"
              nil -> "-"
              rec ->
                udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                Map.get(udfd, "Self Attested*") || "-"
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
                  ["text", "Self Attested*"]
                ] | validation_table_rows
              ]
            ]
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
                ["text", "ℹ️ Aadhaar & PAN are mandatory KYC documents & Udyam + CPV are mandatory BKYC documents"],
                ["text", ""]
              ]
            ]
          else
            [
              [
                ["text", "ℹ️ Aadhaar & PAN are mandatory KYC documents"],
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
                ["text", "⚠️ Form 60 is needed along with #{kyc_label} to consider it as alternative for PAN"],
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
            ["Quick Checklist", all_quick_check_items]
          ]

        _validation_layout =
          [
            "layout",
            [nil,
             [
               ["column", "Document Validation", [validation_table]],
               ["column", "Quick Checklist", [quick_check_list]]
             ]
            ]
          ]

        sp_udfd = Map.get(sp, :udfd) || Map.get(sp, "udfd") || %{}
        is_sep = sep_truthy?.(Map.get(sp_udfd, "Is SEP (Self-Employed Professional)?"))

        sole_prop_kyc_layout =
          reshape_kyc_layout.(
            DashWeb.SoleProprietorship.KycInfoLive.Utils.default_layout(),
            if(is_sep, do: sole_prop_sep_doc_types, else: sole_prop_doc_types)
          )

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
                  layout: sole_prop_kyc_layout,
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
          ["text", "#{Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"} (#{Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type") || "-"})"],
          [
            "multi",
            [
              pan_policy_text,
              ["text", "Review KYC & BKYC proofs and ensure attachments are captured before proceeding."],
              ["text", "Use the KYC Records table below to add PAN, Aadhaar, and other required documents."],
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

        partnership_kyc_layout =
          reshape_kyc_layout.(
            DashWeb.PartnershipFirm.KycInfoLive.Utils.default_layout(),
            partnership_doc_types
          )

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
                      "-"
                  end},
                %{label: "Document UID", render: fn record ->
                    Map.get(record, :document_uid) ||
                      Map.get(record, "document_uid") ||
                      "-"
                  end},
                %{label: "Verification Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      "-"
                  end},
                AttachmentHelpers.column("partnership_firm_kyc_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.KycInfoLive.FormComponent,
                  inner_id: "partnership-firm-kyc-info-" <> tab_id,
                  layout_key: "partnership_firm_kyc_info",
                  layout: partnership_kyc_layout,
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
              pan_policy_text,
              ["text", "Track KYC documents, statuses, and renewals."],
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
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-kyc-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    _ = pan_policy_text

    [
      [
        "unified-kyc-info",
        ["text", "KYC Information"],
        ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]
      ]
    ]
  end
end

unified_kyc_info_action_encoded = unified_kyc_info_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Bank Account Action
unified_bank_account_action_ast = quote do
  fn application, _user ->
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
      changeset
      |> Ecto.Changeset.validate_required(
        [:bank_name, :account_number, :account_holder_name, :account_type],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        Enum.reduce(["Branch Name", "IFSC Code"], cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

            :error ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

            _ ->
              acc
          end
        end)
      end)
    end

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

    partnership_firm_bank_account_udv = fn changeset ->
      changeset
      |> Ecto.Changeset.validate_required(
        [:bank_name, :account_number, :account_holder_name, :account_type],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        Enum.reduce(["Branch Name", "IFSC Code"], cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

            :error ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

            _ ->
              acc
          end
        end)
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
                          "-"
                      end},
                    %{label: "Account Number", render: fn record ->
                        Map.get(record, :account_number) ||
                          Map.get(record, "account_number") ||
                          "-"
                      end},
                    %{label: "Account Type", render: fn record ->
                        Map.get(record, :account_type) ||
                          Map.get(record, "account_type") ||
                          "-"
                      end},
                    %{label: "Repayment Account", render: fn record ->
                        value = Map.get(record, :repayment_account) || Map.get(record, "repayment_account")
                        cond do
                          value in [true, "true", "True"] -> "Yes"
                          value in [false, "false", "False"] -> "No"
                          true -> "-"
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
                  ["text", "Manage bank accounts for this company."],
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
                      true -> "-"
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
              ["text", "Review and manage bank account details for this sole proprietorship."],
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
                          "-"
                      end},
                    %{label: "Account Number", render: fn record ->
                        Map.get(record, :account_number) ||
                          Map.get(record, "account_number") ||
                          "-"
                      end},
                    %{label: "Account Type", render: fn record ->
                        Map.get(record, :account_type) ||
                          Map.get(record, "account_type") ||
                          "-"
                      end},
                    %{label: "Repayment Account", render: fn record ->
                        value = Map.get(record, :repayment_account) || Map.get(record, "repayment_account")
                        cond do
                          value in [true, "true", "True"] -> "Yes"
                          value in [false, "false", "False"] -> "No"
                          true -> "-"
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
                  ["text", "Manage bank accounts for this partnership firm."],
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
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-bank-account-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    nach_helper =
      [
        "text",
        "NACH/e-NACH on PRIMARY account only (no deviation)."
      ]

    _ = nach_helper

    [
      [
        "unified-bank-account",
        ["text", "Bank Accounts"],
        ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]
      ]
    ]
  end
end

unified_bank_account_action_encoded = unified_bank_account_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Banking Analysis Action
unified_banking_analysis_action_ast = quote do
  fn application, _user ->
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

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    # Banking Analysis required set is identical across SP / PF / Company:
    # core statement window + ABB, ABB-multiplier / verification UDFs,
    # and hygiene no_of_emi_bounces + no_of_iw_cheque_returns.
    banking_analysis_udf_required = ["ABB Multiplier*", "ABB * Multiplier (Amt)*", "Verification Status*"]
    banking_analysis_hygiene_required = [
      {:no_of_emi_bounces, "No of EMI Bounces*"},
      {:no_of_iw_cheque_returns, "No of IW Cheque Returns*"}
    ]

    require_banking_udfs = fn cs, udf_required_fields ->
      udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

      Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
        case Map.fetch(udfd, field_name) do
          {:ok, value} when value in [nil, "", []] ->
            Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

          _ ->
            acc
        end
      end)
    end

    # The hygiene association is has_one on some entities and has_many on others
    # (partnership_firm_hygiene_checks), and is NotLoaded on a fresh record - so
    # normalise to a list before checking. Zero is a valid count, not a blank.
    require_hygiene_fields = fn cs, assoc_key, fields ->
      records =
        case Ecto.Changeset.get_field(cs, assoc_key) do
          nil -> []
          %Ecto.Association.NotLoaded{} -> []
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end

      Enum.reduce(fields, cs, fn {field_name, label}, acc ->
        filled? =
          Enum.any?(records, fn record ->
            value =
              case Map.get(record, field_name) do
                nil -> Map.get(record, Atom.to_string(field_name))
                found -> found
              end

            value not in [nil, "", []]
          end)

        if filled? do
          acc
        else
          Ecto.Changeset.add_error(acc, assoc_key, "#{label} is required")
        end
      end)
    end

    sole_prop_banking_analysis_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:statement_from, :statement_to, :average_bank_balance],
        message: "This field is required!"
      )
      |> then(fn cs -> require_banking_udfs.(cs, banking_analysis_udf_required) end)
      |> then(fn cs ->
        require_hygiene_fields.(cs, :sole_proprietorship_hygiene_check, banking_analysis_hygiene_required)
      end)
    end

    partnership_firm_banking_analysis_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:statement_from, :statement_to, :average_bank_balance],
        message: "This field is required!"
      )
      |> then(fn cs -> require_banking_udfs.(cs, banking_analysis_udf_required) end)
      |> then(fn cs ->
        require_hygiene_fields.(cs, :partnership_firm_hygiene_checks, banking_analysis_hygiene_required)
      end)
    end

    company_banking_analysis_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:statement_from, :statement_to, :average_bank_balance],
        message: "This field is required!"
      )
      |> then(fn cs -> require_banking_udfs.(cs, banking_analysis_udf_required) end)
      |> then(fn cs ->
        require_hygiene_fields.(cs, :company_hygiene_check, banking_analysis_hygiene_required)
      end)
    end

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
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    format_date = fn value ->
      case value do
        %Date{} = date -> Date.to_iso8601(date)
        %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    # Company Banking Analysis Tabs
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

        Enum.flat_map(bank_accounts, fn bank_account ->
          bank_account_id = Map.get(bank_account, :id) || Map.get(bank_account, "id")
          account_number = Map.get(bank_account, :account_number) || Map.get(bank_account, "account_number") || "Account"
          bank_name = Map.get(bank_account, :bank_name) || Map.get(bank_account, "bank_name") || "Bank"

          banking_analyses =
            bank_account
            |> Map.get(:company_banking_analysis) ||
              Map.get(bank_account, "company_banking_analysis") ||
              []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          analysis_id = banking_analyses |> Enum.find_value(fn r -> Map.get(r, :id) || Map.get(r, "id") end)

          cond do
            financial_info_id in [nil, ""] -> []
            bank_account_id in [nil, ""] -> []
            true ->
              table_form =
                [
                  "table_form",
                  %{
                    title: "Banking Analysis",
                    records: banking_analyses,
                    row_id: fn record ->
                      Map.get(record, :id) ||
                        Map.get(record, "id") ||
                        to_string(System.unique_integer([:positive]))
                    end,
                    columns: [
                      %{label: "Statement Period", render: fn record ->
                          from = format_date.(Map.get(record, :statement_from) || Map.get(record, "statement_from"))
                          to = format_date.(Map.get(record, :statement_to) || Map.get(record, "statement_to"))
                          cond do
                            from == "-" and to == "-" -> "-"
                            true -> Enum.join(Enum.reject([from, to], &(&1 == "-")), " → ")
                          end
                        end},
                      %{label: "Average Balance", render: fn record ->
                          format_money.(Map.get(record, :average_bank_balance) || Map.get(record, "average_bank_balance"))
                        end},
                      %{label: "Last Transaction", render: fn record ->
                          format_date.(Map.get(record, :last_transaction_date) || Map.get(record, "last_transaction_date"))
                        end},
                      AttachmentHelpers.column("company_banking_analysis")
                    ],
                    form: %{
                      action_form: [
                        target_module: DashWeb.Company.CompanyBankingAnalysisLive.FormComponent,
                        inner_id: "company-banking-analysis-" <> to_string(bank_account_id || :new) <> (if analysis_id, do: "-" <> to_string(analysis_id), else: "-new"),
                        layout_key: "company_banking_analysis",
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_bank_account_id: bank_account_id,
                        company_bank_name: bank_name,
                        udv: company_banking_analysis_udv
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
                            company_bank_account_id: bank_account_id,
                          company_bank_name: bank_name,
                          udv: company_banking_analysis_udv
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
                            company_bank_account_id: bank_account_id,
                            company_bank_name: bank_name,
                          company_banking_analysis: record,
                          udv: company_banking_analysis_udv
                          }
                        }
                      end
                    }
                  }
                ]

              [[
                "company-banking-analysis-" <> to_string(bank_account_id || :new) <> (if analysis_id, do: "-" <> to_string(analysis_id), else: "-new"),
                ["text", Enum.join([company_name, bank_name], " • ")],
                [
                  "multi",
                  [
                    ["text", "Analyze banking activity including average balances, CC/OD utilization, and statement periods."],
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
            "no-companies-banking-analysis",
            ["text", "No Bank Accounts"],
            ["text", "Add company bank accounts before performing banking analysis."]
          ]]

        data ->
          data
      end

    # Sole Proprietorship Banking Analysis Tabs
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

          bank_accounts
          |> Enum.map(fn account ->
            account_id = Map.get(account, :id) || Map.get(account, "id") || :new
            label = [Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor", Map.get(account, :bank_name) || Map.get(account, "bank_name") || "Bank"] |> Enum.reject(&is_nil/1) |> Enum.join(" • ")
            analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []

            analysis_id = analyses |> Enum.find_value(fn r -> Map.get(r, :id) || Map.get(r, "id") end)

            table_form =
              [
                "table_form",
                %{
                  title: "Banking Analysis",
                  records: analyses,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Statement From", render: fn record ->
                        case Map.get(record, :statement_from) || Map.get(record, "statement_from") do
                          nil -> "-"
                          %Date{} = date -> Date.to_string(date)
                          date_str when is_binary(date_str) -> date_str
                          other -> to_string(other)
                        end
                      end},
                    %{label: "Statement To", render: fn record ->
                        case Map.get(record, :statement_to) || Map.get(record, "statement_to") do
                          nil -> "-"
                          %Date{} = date -> Date.to_string(date)
                          date_str when is_binary(date_str) -> date_str
                          other -> to_string(other)
                        end
                      end},
                    %{label: "Last Txn", render: fn record ->
                        case Map.get(record, :last_transaction_date) || Map.get(record, "last_transaction_date") do
                          nil -> "-"
                          %Date{} = date -> Date.to_string(date)
                          date_str when is_binary(date_str) -> date_str
                          other -> to_string(other)
                        end
                      end},
                    %{label: "Avg Balance", render: fn record ->
                        case Map.get(record, :average_bank_balance) || Map.get(record, "average_bank_balance") do
                          %Money{} = money -> Money.to_string(money)
                          %{amount: amount} -> to_string(amount)
                          nil -> "-"
                          other -> to_string(other)
                        end
                      end},
                    AttachmentHelpers.column("sole_proprietorship_banking_analysis")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.SoleProprietorship.SoleProprietorshipBankingAnalysisLive.FormComponent,
                      inner_id: "bank-analysis-" <> to_string(account_id || :new) <> (if analysis_id, do: "-" <> to_string(analysis_id), else: "-new"),
                      layout_key: "sole_proprietorship_banking_analysis",
                      module_assigns: %{
                        sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                        sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                        sole_proprietorship_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                        sole_proprietorship_bank_account_id: Map.get(account, :id) || Map.get(account, "id"),
                      sole_proprietorship_bank_name: Map.get(account, :bank_name) || Map.get(account, "bank_name"),
                      udv: sole_prop_banking_analysis_udv
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                          sole_proprietorship_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                          sole_proprietorship_bank_account_id: Map.get(account, :id) || Map.get(account, "id"),
                        sole_proprietorship_bank_name: Map.get(account, :bank_name) || Map.get(account, "bank_name"),
                        udv: sole_prop_banking_analysis_udv
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                          sole_proprietorship_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                          sole_proprietorship_bank_account_id: Map.get(account, :id) || Map.get(account, "id"),
                          sole_proprietorship_bank_name: Map.get(account, :bank_name) || Map.get(account, "bank_name"),
                        sole_proprietorship_banking_analysis: record,
                        udv: sole_prop_banking_analysis_udv
                        }
                      }
                    end
                  }
                }
              ]

            [
              "bank-analysis-" <> to_string(account_id || :new) <> (if analysis_id, do: "-" <> to_string(analysis_id), else: "-new"),
              ["text", label],
              [
                "multi",
                [
                  ["text", "Evaluate statement periods and utilisation metrics captured for this bank account."],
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
            "no-sole-props-banking-analysis",
            ["text", "No Bank Accounts"],
            ["text", "Add sole proprietorship banking information before recording analysis details."]
          ]]

        data ->
          data
      end

    # Partnership firm banking analysis tabs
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
          |> Enum.map(fn account ->
            account_id = Map.get(account, :id) || Map.get(account, "id")
            bank_name = Map.get(account, :bank_name) || Map.get(account, "bank_name") || "Bank"
            pf_name = Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"
            label = "#{pf_name} - #{bank_name}"

            analysis =
              Map.get(account, :partnership_firm_banking_analysis) ||
                Map.get(account, "partnership_firm_banking_analysis")

            analysis_record =
              case analysis do
                list when is_list(list) -> List.first(list) || %{}
                %{} = record -> record
                _ -> %{}
              end

            form_action = if analysis_record in [nil, %{}], do: :new, else: :edit
            analysis_id = if form_action == :edit do
              case analysis_record do
                %{} = a -> Map.get(a, :id) || Map.get(a, "id")
                _ -> nil
              end
            else
              nil
            end

            financial_info_id = Map.get(info, :id) || Map.get(info, "id")

            analysis_form =
              [
                "action_form",
                [
                  target_module: DashWeb.PartnershipFirm.PartnershipFirmBankingAnalysisLive.FormComponent,
                  inner_id: "partnership-firm-banking-analysis-" <> to_string(account_id || :new) <> (if form_action == :new, do: "-new", else: "-" <> to_string(analysis_id)),
                  layout_key: "partnership_firm_banking_analysis",
                  action: form_action,
                  module_assigns:
                    if form_action == :edit do
                      %{
                        application_id: app_id,
                        partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                        partnership_firm_name: pf_name,
                        partnership_firm_financial_info_id: financial_info_id,
                        partnership_firm_bank_account_id: account_id,
                        partnership_firm_bank_name: bank_name,
                        partnership_firm_banking_analysis: analysis_record,
                        assoc_udf_schemas: %{},
                        udv: partnership_firm_banking_analysis_udv
                      }
                    else
                      %{
                        application_id: app_id,
                        partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                        partnership_firm_name: pf_name,
                        partnership_firm_financial_info_id: financial_info_id,
                        partnership_firm_bank_account_id: account_id,
                        partnership_firm_bank_name: bank_name,
                        assoc_udf_schemas: %{},
                        udv: partnership_firm_banking_analysis_udv
                      }
                    end
                ]
              ]

            [
              "partnership-firm-bank-analysis-" <> to_string(account_id || :new) <> (if form_action == :new, do: "-new", else: "-" <> to_string(analysis_id)),
              ["text", label],
              [
                "multi",
                [
                  ["text", "Evaluate statement periods and utilisation metrics captured for this bank account."],
                  analysis_form
                ]
              ]
            ]
          end)
        end)
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-banking-analysis",
            ["text", "No Bank Accounts"],
            ["text", "Add partnership firm banking information before recording analysis details."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-banking-analysis-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-banking-analysis-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-banking-analysis-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    lr = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement")
    lr_udfd =
      case lr do
        nil -> %{}
        rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
      end

    sourcing_channel = Map.get(Map.get(application, :udfd) || Map.get(application, "udfd") || %{}, "Sourcing Channel")

    abb_window_text =
      if sourcing_channel == "DST" do
        "6-month ABB window"
      else
        "12-month ABB window"
      end

    abb_method_text =
      [
        "text",
        "ABB method: average of EOD balances on 5/10/15/20/25/last day; adjust for cheque returns; strip loan credits, inter-group and non-business credits. Window: #{abb_window_text}."
      ]

    _ = abb_method_text

    [
      [
        "unified-banking-analysis",
        ["text", "Banking Analysis"],
        ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]
      ]
    ]
  end
end

unified_banking_analysis_action_encoded = unified_banking_analysis_action_ast |> Macro.to_string() |> Base.encode64()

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
unified_credit_info_action_ast = quote do
  fn application, _user ->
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
          "Write-off / DBT / LSS / settled OR Account is > 90 dpd*",
          "No of times Overdue > 30 dpd < 90 dpd over last 12m*",
          "No of times >0 DPD over last 6 months*"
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
          "Write-off / DBT / LSS / settled OR Account is > 90 dpd*",
          "No of times Overdue > 30 dpd < 90 dpd over last 12m*",
          "No of times >0 DPD over last 6 months*"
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
                      "-"
                  end},
                %{label: "Credit Score", render: fn record ->
                    value =
                      Map.get(record, :credit_score) ||
                        Map.get(record, "credit_score")

                    cond do
                      value in [nil, ""] -> "-"
                      true -> to_string(value)
                    end
                  end},
                %{label: "Score Date", render: fn record ->
                    case Map.get(record, :scored_score_date) || Map.get(record, "scored_score_date") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "-"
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
              ["text", "Capture bureau pulls, consents, and scores for this company."],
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
              ["text", "Capture bureau pulls, scores, and consent history for this proprietor."],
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
                      "-"
                  end},
                %{label: "Score", render: fn record ->
                    value =
                      Map.get(record, :score) ||
                        Map.get(record, "score")

                    cond do
                      value in [nil, ""] -> "-"
                      true -> to_string(value)
                    end
                  end},
                %{label: "Pull Date", render: fn record ->
                    case Map.get(record, :pull_date) || Map.get(record, "pull_date") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "-"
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
              ["text", "Capture bureau pulls, scores, and consent history for this partnership firm."],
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
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-credit-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-credit-info", ["text", "Credit Information"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_credit_info_action_encoded = unified_credit_info_action_ast |> Macro.to_string() |> Base.encode64()

# Sister-concern election - Band D on *_business_info;
# visible only on validate_crm_data** (filtered out of main Business Details / other BI forms).
# Business name comes from core `business_name`; Declare is the elective trigger; ID is auto-stamped.
sister_concern_election_udf_names = [
  "Declare Sister Concern",
  "Sister Concern ID"
]

sister_concern_election_udf_defs = [
  %{"name" => "Declare Sister Concern", "type" => "boolean", "prompt" => "Elective - declare another business concern to enhance eligibility"},
  %{"name" => "Sister Concern ID", "type" => "text", "prompt" => "Auto-generated linkage key (do not edit)"}
]

# DST-only business_info UDFs - Band D storage retained; UI only when
# application.udfd["Sourcing Channel"] == "DST" (filtered out for Retail/Kerela).
dst_only_business_info_udf_names = [
  "Female Member Present",
  "Number of Customers",
  "Number of Suppliers",
  "Business/Income Info",
  "Locality Type*",
  "Type of Structure*",
  "Income Comments"
]

# Unified Business Info Action
unified_business_info_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    app_udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}
    sourcing_channel = Map.get(app_udfd, "Sourcing Channel")
    is_dst = sourcing_channel == "DST"

    sc_election_hide = unquote(Macro.escape(sister_concern_election_udf_names))
    dst_only_hide = unquote(Macro.escape(dst_only_business_info_udf_names))

    # Band D includes sister election + DST-only UDFs; hide on main Business Details as needed.
    bi_udf_for_form = fn layout_key ->
      case Map.get(application, :product) || Map.get(application, "product") do
        nil ->
          nil

        product ->
          reqs =
            Map.get(product, :application_requirements) ||
              Map.get(product, "application_requirements") || %{}

          udf_map = Map.get(reqs, :udf) || Map.get(reqs, "udf") || %{}

          list =
            case layout_key do
              "sole_proprietorship_business_info" ->
                Map.get(udf_map, "sole_proprietorship_business_info") ||
                  Map.get(udf_map, :sole_proprietorship_business_info) || []

              "partnership_firm_business_info" ->
                Map.get(udf_map, "partnership_firm_business_info") ||
                  Map.get(udf_map, :partnership_firm_business_info) || []

              "company_business_info" ->
                Map.get(udf_map, "company_business_info") ||
                  Map.get(udf_map, :company_business_info) || []

              _ ->
                Map.get(udf_map, layout_key) || []
            end

          Enum.reject(list, fn d ->
            name = Map.get(d, "name")
            name in sc_election_hide or (not is_dst and name in dst_only_hide)
          end)
      end
    end

    sp_bi_udf_without_sister = bi_udf_for_form.("sole_proprietorship_business_info")
    pf_bi_udf_without_sister = bi_udf_for_form.("partnership_firm_business_info")
    co_bi_udf_without_sister = bi_udf_for_form.("company_business_info")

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

    sole_props = (Map.get(application, :sole_proprietorships, []) || [])
      |> Enum.filter(fn sp ->
        applicant_type = Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")
        applicant_type == "Applicant"
      end)

    sole_prop_business_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:business_name, :nature_of_business, :date_of_incorporation, :years_in_business, :office_type],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        # Locality / Structure are DST-only UI fields; only require them for DST.
        udf_required_fields =
          ["Business Remarks*"] ++
            if(is_dst, do: ["Locality Type*", "Type of Structure*"], else: [])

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
      if MapSet.member?(allowed_entities, :partnership_firm) do
        Map.get(application, :partnership_firms, []) || Map.get(application, "partnership_firms") || []
      else
        []
      end

    # Company business info tabs
    company_tabs =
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
                      "-"
                  end},
                %{label: "Nature of Business", render: fn record ->
                    Map.get(record, :nature_of_business) ||
                      Map.get(record, "nature_of_business") ||
                      "-"
                  end},
                %{label: "Years In Business", render: fn record ->
                    value =
                      Map.get(record, :years_in_business) ||
                        Map.get(record, "years_in_business")

                    cond do
                      value in [nil, ""] -> "-"
                      true -> to_string(value)
                    end
                  end},
                %{label: "Employees", render: fn record ->
                    value =
                      Map.get(record, :number_of_employees) ||
                        Map.get(record, "number_of_employees")

                    cond do
                      value in [nil, ""] -> "-"
                      true -> to_string(value)
                    end
                  end},
                AttachmentHelpers.column("company_business_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.BusinessInfoLive.FormComponent,
                  inner_id: "company-business-info-" <> tab_id,
                  layout_key: "company_business_info",
                  module_assigns:
                    %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name
                    }
                    |> then(fn m ->
                      if is_list(co_bi_udf_without_sister), do: Map.put(m, :udf, co_bi_udf_without_sister), else: m
                    end)
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns:
                      %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name
                      }
                      |> then(fn m ->
                        if is_list(co_bi_udf_without_sister), do: Map.put(m, :udf, co_bi_udf_without_sister), else: m
                      end)
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns:
                      %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        business_info: record
                      }
                      |> then(fn m ->
                        if is_list(co_bi_udf_without_sister), do: Map.put(m, :udf, co_bi_udf_without_sister), else: m
                      end)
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
              ["text", "Capture the business profile for this company."],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies-business",
            ["text", "No Companies"],
            ["text", "Create a company before adding business information."]
          ]]

        data ->
          data
      end

    # Sole prop business info tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)

        business_info =
          Map.get(sp, :sole_proprietorship_business_info, [])

        form_records =
          case business_info do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        udyam_aliases = ["Udyam", "Udhyam"]
        gst_aliases = ["GST", "GST Certificate"]

        parse_extraction_date = fn value ->
          case value do
            %Date{} = d ->
              {:ok, d}

            v when is_binary(v) ->
              trimmed = String.trim(v)

              cond do
                trimmed == "" ->
                  {:error, :invalid}

                match = Regex.run(~r/^(\d{1,2})\/(\d{1,2})\/(\d{4})$/, trimmed) ->
                  [_, d, m, y] = match

                  case Date.new(String.to_integer(y), String.to_integer(m), String.to_integer(d)) do
                    {:ok, date} -> {:ok, date}
                    _ -> {:error, :invalid}
                  end

                match = Regex.run(~r/^(\d{4})-(\d{2})-(\d{2})$/, trimmed) ->
                  [_, y, m, d] = match

                  case Date.new(String.to_integer(y), String.to_integer(m), String.to_integer(d)) do
                    {:ok, date} -> {:ok, date}
                    _ -> {:error, :invalid}
                  end

                true ->
                  {:error, :invalid}
              end

            _ ->
              {:error, :invalid}
          end
        end

        # Nature of Business is free text - compare Signzy majorActivity as-is.
        normalize_udyam_nature = fn major_activity ->
          trimmed =
            major_activity
            |> to_string()
            |> String.trim()

          key = String.upcase(trimmed)

          if key in ["", "NA", "N/A", "OTHERS", "OTHER"] do
            {:skip, :no_usable_value}
          else
            {:ok, trimmed}
          end
        end

        find_kyc_by_aliases = fn aliases ->
          kyc_entries = Map.get(sp, :sole_proprietorship_kyc_info, []) || []

          Enum.find(kyc_entries, fn k ->
            type = to_string(Map.get(k, :document_type) || Map.get(k, "document_type") || "")
            type in aliases
          end)
        end

        resolve_udyam_suggestions = fn business_record ->
          bi_udfd =
            case business_record do
              nil -> %{}
              rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            end

          case Map.get(bi_udfd, "udyam_autofill_suggestions") do
            s when is_map(s) and map_size(s) > 0 ->
              s

            _ ->
              case find_kyc_by_aliases.(udyam_aliases) do
                nil ->
                  nil

                k ->
                  k_udfd = Map.get(k, :udfd) || Map.get(k, "udfd") || %{}
                  Map.get(k_udfd, "udyam_extracted_fields") || Map.get(k_udfd, "udyam_autofill_suggestions")
              end
          end
        end

        resolve_gst_suggestions = fn business_record ->
          bi_udfd =
            case business_record do
              nil -> %{}
              rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            end

          case Map.get(bi_udfd, "gst_autofill_suggestions") do
            s when is_map(s) and map_size(s) > 0 ->
              s

            _ ->
              case find_kyc_by_aliases.(gst_aliases) do
                nil ->
                  nil

                k ->
                  k_udfd = Map.get(k, :udfd) || Map.get(k, "udfd") || %{}

                  case Map.get(k_udfd, "gst_extracted_fields") do
                    fields when is_map(fields) ->
                      preferred =
                        Map.get(fields, "tradeName") || Map.get(fields, "legalName")

                      %{
                        "preferredBusinessName" => preferred,
                        "tradeName" => Map.get(fields, "tradeName"),
                        "legalName" => Map.get(fields, "legalName"),
                        "registrationDate" => Map.get(fields, "registrationDate"),
                        "gstin" => Map.get(fields, "gstin")
                      }

                    _ ->
                      Map.get(k_udfd, "gst_autofill_suggestions")
                  end
              end
          end
        end

        display_value = fn
          nil -> "-"
          "" -> "-"
          %Date{} = d -> Date.to_iso8601(d)
          v -> to_string(v)
        end

        get_field = fn rec, key ->
          if is_nil(rec), do: nil, else: Map.get(rec, key) || Map.get(rec, to_string(key))
        end

        business_record = List.first(form_records)

        udyam_validation_table =
          case resolve_udyam_suggestions.(business_record) do
            suggestions when is_map(suggestions) ->
              has_suggestions? =
                Enum.any?(["enterpriseName", "majorActivity", "dateOfIncorporation"], fn key ->
                  Map.get(suggestions, key) not in [nil, ""]
                end)

              if has_suggestions? do
                stored_name = get_field.(business_record, :business_name)
                stored_nature = get_field.(business_record, :nature_of_business)
                stored_date = get_field.(business_record, :date_of_incorporation)

                fetched_name = Map.get(suggestions, "enterpriseName")
                fetched_nature = Map.get(suggestions, "majorActivity")
                fetched_date = Map.get(suggestions, "dateOfIncorporation")

                name_result =
                  cond do
                    is_nil(business_record) ->
                      "Create BI row to store"

                    stored_name in [nil, ""] or (is_binary(stored_name) and String.trim(stored_name) == "") ->
                      "Missing stored"

                    fetched_name in [nil, ""] ->
                      "Missing fetched"

                    String.downcase(String.trim(to_string(stored_name))) ==
                        String.downcase(String.trim(to_string(fetched_name))) ->
                      "Match"

                    true ->
                      "Mismatch"
                  end

                nature_fetched_display =
                  case fetched_nature do
                    nil ->
                      "-"

                    v ->
                      trimmed = String.trim(to_string(v))

                      if trimmed == "" do
                        "-"
                      else
                        case normalize_udyam_nature.(trimmed) do
                          {:ok, label} -> label
                          {:skip, _} -> "-"
                        end
                      end
                  end

                nature_result =
                  (fn ->
                    raw =
                      case fetched_nature do
                        nil -> ""
                        v -> String.trim(to_string(v))
                      end

                    stored_s =
                      case stored_nature do
                        nil -> ""
                        v -> String.trim(to_string(v))
                      end

                    cond do
                      is_nil(business_record) ->
                        "Create BI row to store"

                      raw == "" or raw in ["NA", "N/A"] ->
                        "Not comparable"

                      stored_s == "" ->
                        "Missing stored"

                      String.downcase(stored_s) == String.downcase(raw) ->
                        "Match"

                      true ->
                        "Mismatch"
                    end
                  end).()

                date_result =
                  (fn ->
                    stored_iso =
                      case stored_date do
                        %Date{} = d ->
                          Date.to_iso8601(d)

                        v when is_binary(v) ->
                          case parse_extraction_date.(v) do
                            {:ok, d} -> Date.to_iso8601(d)
                            _ -> String.trim(v)
                          end

                        _ ->
                          ""
                      end

                    raw =
                      case fetched_date do
                        nil -> ""
                        v -> String.trim(to_string(v))
                      end

                    cond do
                      is_nil(business_record) ->
                        "Create BI row to store"

                      stored_iso == "" and (raw == "" or raw in ["NA", "N/A"]) ->
                        "Not comparable"

                      stored_iso == "" ->
                        "Missing stored"

                      raw == "" or raw in ["NA", "N/A"] ->
                        "Missing fetched"

                      true ->
                        case parse_extraction_date.(raw) do
                          {:ok, fetched_d} ->
                            if stored_iso == Date.to_iso8601(fetched_d), do: "Match", else: "Mismatch"

                          {:error, _} ->
                            "Not comparable"
                        end
                    end
                  end).()

                comparison_rows = [
                  ["Business Name", display_value.(stored_name), display_value.(fetched_name), name_result],
                  ["Nature of Business", display_value.(stored_nature), nature_fetched_display, nature_result],
                  [
                    "Incorporation Date",
                    display_value.(stored_date),
                    display_value.(fetched_date),
                    date_result
                  ]
                ]

                [
                  "table",
                  [
                    "Udyam Validation - Stored vs Fetched",
                    [["Field", "Stored Data", "Udyam Response", "Result"] | comparison_rows]
                  ],
                  [class: "rounded-lg border border-gray-200 bg-white text-sm mt-4"]
                ]
              else
                nil
              end

            _ ->
              nil
          end

        gst_validation_table =
          case resolve_gst_suggestions.(business_record) do
            suggestions when is_map(suggestions) ->
              preferred =
                Map.get(suggestions, "preferredBusinessName") ||
                  Map.get(suggestions, "tradeName") ||
                  Map.get(suggestions, "legalName")

              reg_date = Map.get(suggestions, "registrationDate")
              gstin = Map.get(suggestions, "gstin")

              has_suggestions? =
                Enum.any?([preferred, reg_date, gstin], fn v -> v not in [nil, ""] end)

              if has_suggestions? do
                stored_name = get_field.(business_record, :business_name)
                stored_date = get_field.(business_record, :date_of_incorporation)

                name_result =
                  cond do
                    is_nil(business_record) ->
                      "Create BI row to store"

                    stored_name in [nil, ""] or (is_binary(stored_name) and String.trim(stored_name) == "") ->
                      "Missing stored"

                    preferred in [nil, ""] ->
                      "Missing fetched"

                    String.downcase(String.trim(to_string(stored_name))) ==
                        String.downcase(String.trim(to_string(preferred))) ->
                      "Match"

                    true ->
                      "Mismatch"
                  end

                date_result =
                  (fn ->
                    stored_iso =
                      case stored_date do
                        %Date{} = d ->
                          Date.to_iso8601(d)

                        v when is_binary(v) ->
                          case parse_extraction_date.(v) do
                            {:ok, d} -> Date.to_iso8601(d)
                            _ -> String.trim(v)
                          end

                        _ ->
                          ""
                      end

                    raw =
                      case reg_date do
                        nil -> ""
                        v -> String.trim(to_string(v))
                      end

                    cond do
                      is_nil(business_record) ->
                        "Create BI row to store"

                      stored_iso == "" and (raw == "" or raw in ["NA", "N/A"]) ->
                        "Not comparable"

                      stored_iso == "" ->
                        "Missing stored"

                      raw == "" or raw in ["NA", "N/A"] ->
                        "Missing fetched"

                      true ->
                        case parse_extraction_date.(raw) do
                          {:ok, fetched_d} ->
                            if stored_iso == Date.to_iso8601(fetched_d), do: "Match", else: "Mismatch"

                          {:error, _} ->
                            "Not comparable"
                        end
                    end
                  end).()

                comparison_rows = [
                  ["Business Name", display_value.(stored_name), display_value.(preferred), name_result],
                  [
                    "Incorporation / Registration Date",
                    display_value.(stored_date),
                    display_value.(reg_date),
                    date_result
                  ],
                  ["GSTIN (reference)", "-", display_value.(gstin), if(gstin in [nil, ""], do: "-", else: "From GST cert")]
                ]

                [
                  "table",
                  [
                    "GST Validation - Stored vs Fetched",
                    [["Field", "Stored Data", "GST Response", "Result"] | comparison_rows]
                  ],
                  [class: "rounded-lg border border-gray-200 bg-white text-sm mt-4"]
                ]
              else
                nil
              end

            _ ->
              nil
          end

        no_bi_hint =
          if form_records == [] do
            [
              "text",
              "No Business Info row yet. Create one here (or set Business Name on the Udyam extraction form). Comparison tables below show KYC extraction data when available.",
              [class: "text-xs text-amber-700 pb-2"]
            ]
          else
            nil
          end

        table_form =
          [
            "table_form",
            %{
              title: "Business Information",
              records: form_records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Business Name", render: fn record ->
                    Map.get(record, :business_name) ||
                      Map.get(record, "business_name") ||
                      "-"
                  end},
                %{label: "Business Type", render: fn record ->
                    Map.get(record, :nature_of_business) ||
                      Map.get(record, "nature_of_business") ||
                      "-"
                  end},
                %{label: "Incorporation Date[as per Udhyam]", render: fn record ->
                    Map.get(record, :date_of_incorporation) ||
                      Map.get(record, "date_of_incorporation") ||
                      "-"
                  end},
                %{label: "Years In Business", render: fn record ->
                    value =
                      Map.get(record, :years_in_business) ||
                        Map.get(record, "years_in_business")

                    if value in [nil, ""] do
                      "-"
                    else
                      to_string(value)
                    end
                  end},
                AttachmentHelpers.column("sole_proprietorship_business_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent,
                  inner_id: "business-info-" <> tab_id,
                  layout_key: "sole_proprietorship_business_info",
                  module_assigns:
                    %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      udv: sole_prop_business_info_udv
                    }
                    |> then(fn m ->
                      if is_list(sp_bi_udf_without_sister), do: Map.put(m, :udf, sp_bi_udf_without_sister), else: m
                    end)
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns:
                      %{
                        sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                        sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                        udv: sole_prop_business_info_udv
                      }
                      |> then(fn m ->
                        if is_list(sp_bi_udf_without_sister), do: Map.put(m, :udf, sp_bi_udf_without_sister), else: m
                      end)
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns:
                      %{
                        sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                        sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                        business_info: record,
                        udv: sole_prop_business_info_udv
                      }
                      |> then(fn m ->
                        if is_list(sp_bi_udf_without_sister), do: Map.put(m, :udf, sp_bi_udf_without_sister), else: m
                      end)
                  }
                end
              }
            }
          ]

        content_children =
          [
            ["text", "Capture and maintain the core business profile.", [class: "text-xs text-gray-500 pb-2"]],
            no_bi_hint,
            table_form,
            udyam_validation_table,
            gst_validation_table
          ]
          |> Enum.reject(&is_nil/1)

        [
          "business-info-" <> tab_id,
          ["text", Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"],
          ["multi", content_children]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-business",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before capturing business information."]
          ]]

        data ->
          data
      end

    # Partnership firm business info tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id")
        tab_id = to_string(pf_id || :new)

        pf_name =
          Map.get(pf, :name) ||
            Map.get(pf, "name") ||
            "Partnership Firm"

        business_info =
          Map.get(pf, :partnership_firm_business_info, [])

        form_records =
          case business_info do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Business Information",
              records: form_records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Business Name", render: fn record ->
                    Map.get(record, :business_name) ||
                      Map.get(record, "business_name") ||
                      "-"
                  end},
                %{label: "Business Type", render: fn record ->
                    Map.get(record, :nature_of_business) ||
                      Map.get(record, "nature_of_business") ||
                      "-"
                  end},
                %{label: "Registration Date", render: fn record ->
                    Map.get(record, :date_of_incorporation) ||
                      Map.get(record, "date_of_incorporation") ||
                      "-"
                  end},
                %{label: "Years In Business", render: fn record ->
                    value =
                      Map.get(record, :years_in_business) ||
                        Map.get(record, "years_in_business")

                    if value in [nil, ""] do
                      "-"
                    else
                      to_string(value)
                    end
                  end},
                AttachmentHelpers.column("partnership_firm_business_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.BusinessInfoLive.FormComponent,
                  inner_id: "partnership-firm-business-info-" <> tab_id,
                  layout_key: "partnership_firm_business_info",
                  module_assigns:
                    %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name
                    }
                    |> then(fn m ->
                      if is_list(pf_bi_udf_without_sister), do: Map.put(m, :udf, pf_bi_udf_without_sister), else: m
                    end)
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns:
                      %{
                        application_id: app_id,
                        partnership_firm_id: pf_id,
                        partnership_firm_name: pf_name
                      }
                      |> then(fn m ->
                        if is_list(pf_bi_udf_without_sister), do: Map.put(m, :udf, pf_bi_udf_without_sister), else: m
                      end)
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns:
                      %{
                        application_id: app_id,
                        partnership_firm_id: pf_id,
                        partnership_firm_name: pf_name,
                        business_info: record
                      }
                      |> then(fn m ->
                        if is_list(pf_bi_udf_without_sister), do: Map.put(m, :udf, pf_bi_udf_without_sister), else: m
                      end)
                  }
                end
              }
            }
          ]

        [
          "partnership-firm-business-info-" <> tab_id,
          ["text", pf_name],
          [
            "multi",
            [
              ["text", "Capture and maintain the core business profile for this partnership firm."],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-business",
            ["text", "No Partnership Firms"],
            ["text", "Create a partnership firm before capturing business information."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-business-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-business-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-business-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-business-info", ["text", "Business Information"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_business_info_action_encoded = unified_business_info_action_ast |> Macro.to_string() |> Base.encode64()

indian_state_options = [
  "AndhraPradesh",
  "ArunachalPradesh",
  "Assam",
  "Bihar",
  "Chhattisgarh",
  "Goa",
  "Gujarat",
  "Haryana",
  "HimachalPradesh",
  "JammuKashmir",
  "Jharkhand",
  "Karnataka",
  "Kerala",
  "MadhyaPradesh",
  "Maharashtra",
  "Manipur",
  "Meghalaya",
  "Mizoram",
  "Nagaland",
  "Odisha",
  "Punjab",
  "Rajasthan",
  "Sikkim",
  "TamilNadu",
  "Telangana",
  "Tripura",
  "UttarPradesh",
  "Uttarakhand",
  "WestBengal"
]

bank_account_type_options = [
  "SavingsAccount",
  "CurrentAccount",
  "RecurringDepositAccount",
  "FixedDepositAccount",
  "OverdraftAccount",
  "CashCreditAccount"
]

business_category_options = [
  "MSME",
  "SME",
  "Micro",
  "Small",
  "Medium",
  "Large",
  "Others"
]

# Unified Office Address Action
unified_office_address_action_ast = quote do
  fn application, _user ->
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

    sole_props = (Map.get(application, :sole_proprietorships, []) || [])
      |> Enum.filter(fn sp ->
        applicant_type = Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")
        applicant_type == "Applicant"
      end)

    sole_prop_office_address_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:address, :city, :state, :pincode, :district],
        message: "This field is required!"
      )
    end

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

    office_address_type_options = [
      "Operating address",
      "Registered office",
      "Corporate office",
      "Factory",
      "Godown",
      "Resi-cum-office"
    ]

    company_office_address_layout =
      DashWeb.Company.CompanyOfficeAddressLive.Utils.default_layout()
      |> Enum.map(fn
        ["address_type" = f, _, _t] -> [f, "Address Type", ["options", office_address_type_options]]
        ["state" = f, _, _t] -> [f, "State*", ["options", unquote(Macro.escape(indian_state_options))]]
        x -> x
      end)
      |> Enum.filter(fn
        [x | _] -> x not in ["lat_long"]
        _ -> true
      end)
      |> LayoutUtils.attachments_at_bottom()

    partnership_firm_office_address_layout =
      DashWeb.PartnershipFirm.PartnershipFirmOfficeAddressLive.Utils.default_layout()
      |> Enum.map(fn
        ["address_type" = f, _, _t] -> [f, "Address Type", ["options", office_address_type_options]]
        ["state" = f, _, _t] -> [f, "State*", ["options", unquote(Macro.escape(indian_state_options))]]
        x -> x
      end)
      |> Enum.filter(fn
        [x | _] -> x not in ["lat_long"]
        _ -> true
      end)
      |> LayoutUtils.attachments_at_bottom()

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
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

    # Company office address tabs
    company_tabs =
      companies
      |> Enum.flat_map(fn company ->
        business_infos =
          case Map.get(company, :company_business_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        business_infos
        |> Enum.map(fn business_info ->
          business_info_id = Map.get(business_info, :id) || Map.get(business_info, "id") || :new

          office_addresses =
            case Map.get(business_info, :company_office_address) do
              list when is_list(list) -> list
              %{} = address -> [address]
              _ -> []
            end

          company_name = Map.get(company, :name) || Map.get(company, "name") || "Company"
          business_name = Map.get(business_info, :business_name) || Map.get(business_info, "business_name") || "Business"

          label = [company_name, business_name] |> Enum.reject(&is_nil/1) |> Enum.join(" • ")

          table_form =
            [
              "table_form",
              %{
                title: "Office Addresses",
                records: office_addresses,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{label: "Address Type", render: fn record ->
                      format_text.(Map.get(record, :address_type) || Map.get(record, "address_type"))
                    end},
                  %{label: "Address", render: fn record ->
                      format_text.(Map.get(record, :address) || Map.get(record, "address"))
                    end},
                  %{label: "City", render: fn record ->
                      format_text.(Map.get(record, :city) || Map.get(record, "city"))
                    end},
                  %{label: "State", render: fn record ->
                      format_text.(Map.get(record, :state) || Map.get(record, "state"))
                    end},
                  %{label: "Pincode", render: fn record ->
                      format_integer.(Map.get(record, :pincode) || Map.get(record, "pincode"))
                    end},
                  %{label: "District", render: fn record ->
                      format_text.(Map.get(record, :district) || Map.get(record, "district"))
                    end},
                  AttachmentHelpers.column("company_office_address")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.Company.CompanyOfficeAddressLive.FormComponent,
                    inner_id: "company-office-address-" <> to_string(business_info_id),
                    layout_key: "company_office_address",
                    layout: company_office_address_layout,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: Map.get(company, :id) || Map.get(company, "id"),
                      company_name: company_name,
                      company_business_info_id: business_info_id,
                      company_business_info_name: business_name
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      layout_key: "company_office_address",
                      layout: company_office_address_layout,
                      module_assigns: %{
                        application_id: app_id,
                        company_id: Map.get(company, :id) || Map.get(company, "id"),
                        company_name: company_name,
                        company_business_info_id: business_info_id,
                        company_business_info_name: business_name
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      layout_key: "company_office_address",
                      layout: company_office_address_layout,
                      module_assigns: %{
                        application_id: app_id,
                        company_id: Map.get(company, :id) || Map.get(company, "id"),
                        company_name: company_name,
                        company_business_info_id: business_info_id,
                        company_business_info_name: business_name,
                        company_office_address: record
                      }
                    }
                  end
                }
              }
            ]

          [
            "office-address-" <> to_string(business_info_id),
            ["text", label],
            [
              "multi",
              [
                ["text", "Record and manage office addresses for this business location."],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-companies-office-address",
            ["text", "No Business Information"],
            ["text", "Add business information before recording office addresses."]
          ]]

        data ->
          data
      end

    # Sole prop office address tabs
    sole_prop_tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        business_infos =
          case Map.get(sp, :sole_proprietorship_business_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        business_infos
        |> Enum.map(fn business_info ->
          business_info_id = Map.get(business_info, :id) || Map.get(business_info, "id") || :new

          office_addresses =
            case Map.get(business_info, :sole_proprietorship_office_address) do
              list when is_list(list) -> list
              %{} = address -> [address]
              _ -> []
            end

          business_name = Map.get(business_info, :business_name) || Map.get(business_info, "business_name") || "Business"

          label =
            [Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor", business_name]
            |> Enum.reject(&is_nil/1)
            |> Enum.join(" • ")

          table_form =
            [
              "table_form",
              %{
                title: "Office Addresses",
                records: office_addresses,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{label: "Address Type", render: fn record ->
                      format_text.(Map.get(record, :address_type) || Map.get(record, "address_type"))
                    end},
                  %{label: "Address", render: fn record ->
                      format_text.(Map.get(record, :address) || Map.get(record, "address"))
                    end},
                  %{label: "City", render: fn record ->
                      format_text.(Map.get(record, :city) || Map.get(record, "city"))
                    end},
                  %{label: "State", render: fn record ->
                      format_text.(Map.get(record, :state) || Map.get(record, "state"))
                    end},
                  %{label: "Pincode", render: fn record ->
                      format_integer.(Map.get(record, :pincode) || Map.get(record, "pincode"))
                    end},
                  %{label: "District", render: fn record ->
                      format_text.(Map.get(record, :district) || Map.get(record, "district"))
                    end},
                  AttachmentHelpers.column("sole_proprietorship_office_address")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.SoleProprietorship.SoleProprietorshipOfficeAddressLive.FormComponent,
                    inner_id: "office-address-" <> to_string(business_info_id),
                    layout_key: "sole_proprietorship_office_address",
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      sole_proprietorship_business_info_id: business_info_id,
                    sole_proprietorship_business_info_name: business_name,
                    udv: sole_prop_office_address_udv
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                        sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                        sole_proprietorship_business_info_id: business_info_id,
                      sole_proprietorship_business_info_name: business_name,
                      udv: sole_prop_office_address_udv
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                        sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                        sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                        sole_proprietorship_business_info_id: business_info_id,
                        sole_proprietorship_business_info_name: business_name,
                      sole_proprietorship_office_address: record,
                      udv: sole_prop_office_address_udv
                      }
                    }
                  end
                }
              }
            ]

          [
            "office-address-" <> to_string(business_info_id),
            ["text", label],
            [
              "multi",
              [
                ["text", "Record and manage office addresses for this business location."],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-office-address",
            ["text", "No Business Information"],
            ["text", "Add business information before recording office addresses."]
          ]]

        data ->
          data
      end

    # Partnership firm office address tabs (nested under business_info)
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        business_infos =
          case Map.get(pf, :partnership_firm_business_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        business_infos
        |> Enum.map(fn business_info ->
          business_info_id = Map.get(business_info, :id) || Map.get(business_info, "id")

          office_addresses =
            case Map.get(business_info, :partnership_firm_business_info_office_address) do
              list when is_list(list) -> list
              %{} = addr -> [addr]
              _ -> []
            end

          pf_name =
            Map.get(pf, :name) ||
              Map.get(pf, "name") ||
              "Partnership Firm"

          business_name =
            Map.get(business_info, :business_name) ||
              Map.get(business_info, "business_name") ||
              "Business"

          label = "#{pf_name} - #{business_name}"

          table_form =
            [
              "table_form",
              %{
                title: "Office Addresses",
                records: office_addresses,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{label: "Address Type", render: fn record ->
                      format_text.(Map.get(record, :address_type) || Map.get(record, "address_type"))
                    end},
                  %{label: "Address", render: fn record ->
                      format_text.(Map.get(record, :address) || Map.get(record, "address"))
                    end},
                  %{label: "City", render: fn record ->
                      format_text.(Map.get(record, :city) || Map.get(record, "city"))
                    end},
                  %{label: "State", render: fn record ->
                      format_text.(Map.get(record, :state) || Map.get(record, "state"))
                    end},
                  %{label: "Pincode", render: fn record ->
                      format_integer.(Map.get(record, :pincode) || Map.get(record, "pincode"))
                    end},
                  %{label: "District", render: fn record ->
                      format_text.(Map.get(record, :district) || Map.get(record, "district"))
                    end},
                  AttachmentHelpers.column("partnership_firm_business_info_office_address")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.PartnershipFirm.PartnershipFirmOfficeAddressLive.FormComponent,
                    inner_id: "partnership-firm-office-address-" <> to_string(business_info_id),
                    layout_key: "partnership_firm_business_info_office_address",
                    layout: partnership_firm_office_address_layout,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                      partnership_firm_name: pf_name,
                      partnership_firm_business_info_id: business_info_id,
                      partnership_firm_business_info_name: business_name
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      layout_key: "partnership_firm_business_info_office_address",
                      layout: partnership_firm_office_address_layout,
                      module_assigns: %{
                        application_id: app_id,
                        partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                        partnership_firm_name: pf_name,
                        partnership_firm_business_info_id: business_info_id,
                        partnership_firm_business_info_name: business_name
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      layout_key: "partnership_firm_business_info_office_address",
                      layout: partnership_firm_office_address_layout,
                      module_assigns: %{
                        application_id: app_id,
                        partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                        partnership_firm_name: pf_name,
                        partnership_firm_business_info_id: business_info_id,
                        partnership_firm_business_info_name: business_name,
                        partnership_firm_office_address: record
                      }
                    }
                  end
                }
              }
            ]

          [
            "partnership-firm-office-address-" <> to_string(business_info_id || :new),
            ["text", label],
            [
              "multi",
              [
                ["text", "Record and manage office addresses for this business location."],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-office-address",
            ["text", "No Business Information"],
            ["text", "Add business information before recording office addresses."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-office-address-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-office-address-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-office-address-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-office-address", ["text", "Office Addresses"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_office_address_action_encoded = unified_office_address_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Existing Loans Action
unified_existing_loans_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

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

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_existing_loans_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:loan_amount, :outstanding_amount, :loan_status, :loan_type, :loan_start_date],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = []
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    company_existing_loans_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:loan_amount, :loan_type, :loan_start_date, :loan_status, :outstanding_amount],
        message: "This field is required!"
      )
    end

    partnership_firm_existing_loans_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:loan_amount, :loan_type, :loan_start_date, :loan_status, :outstanding_amount],
        message: "This field is required!"
      )
    end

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
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    # Company existing loans tabs
    company_tabs =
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

          table_form =
            [
              "table_form",
              %{
                title: "Existing Loans",
                records: loans,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{label: "Lender", render: fn record ->
                      Map.get(record, :lender_name) ||
                        Map.get(record, "lender_name") ||
                        "-"
                    end},
                  %{label: "Loan Amount", render: fn record ->
                      format_money.(Map.get(record, :loan_amount) || Map.get(record, "loan_amount"))
                    end},
                  %{label: "Outstanding", render: fn record ->
                      format_money.(Map.get(record, :outstanding_amount) || Map.get(record, "outstanding_amount"))
                    end},
                  %{label: "Status", render: fn record ->
                      Map.get(record, :loan_status) ||
                        Map.get(record, "loan_status") ||
                        "-"
                    end},
                  %{label: "Monthly EMI", render: fn record ->
                      format_money.(Map.get(record, :monthly_obligations) || Map.get(record, "monthly_obligations"))
                    end},
                  AttachmentHelpers.column("company_existing_loans")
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
                      company_credit_bureau: credit_bureau,
                      udv: company_existing_loans_udv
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
                        company_credit_bureau: credit_bureau,
                        udv: company_existing_loans_udv
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                        application_id: app_id,
                        existing_loans: record,
                        udv: company_existing_loans_udv
                      }
                    }
                  end
                }
              }
            ]

          [
            "existing-loans-" <> to_string(credit_info_id || :new),
            ["text", label],
            [
              "multi",
              [
                ["text", "Document active obligations and their repayment details."],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-companies-loans",
            ["text", "No Credit Information"],
            ["text", "Add credit information before recording existing loans."]
          ]]

        data ->
          data
      end

    # Sole prop existing loans tabs
    sole_prop_tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        credit_infos =
          case Map.get(sp, :sole_proprietorship_credit_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        credit_infos
        |> Enum.map(fn info ->
          credit_info_id = Map.get(info, :id) || Map.get(info, "id")

          loans =
            case Map.get(info, :sole_proprietorship_existing_loans) do
              list when is_list(list) -> list
              %{} = loan -> [loan]
              _ -> []
            end

          label =
            [Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor",
             Map.get(info, :credit_bureau) || Map.get(info, "credit_bureau") || "Bureau"]
            |> Enum.reject(&is_nil/1)
            |> Enum.join(" • ")

          table_form =
            [
              "table_form",
              %{
                title: "Existing Loans",
                records: loans,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{label: "Lender", render: fn record ->
                      Map.get(record, :lender_name) ||
                        Map.get(record, "lender_name") ||
                        "-"
                    end},
                  %{label: "Loan Amount", render: fn record ->
                      format_money.(Map.get(record, :loan_amount) || Map.get(record, "loan_amount"))
                    end},
                  %{label: "Outstanding", render: fn record ->
                      format_money.(Map.get(record, :outstanding_amount) || Map.get(record, "outstanding_amount"))
                    end},
                  %{label: "Status", render: fn record ->
                      Map.get(record, :loan_status) ||
                        Map.get(record, "loan_status") ||
                        "-"
                    end},
                  %{label: "Monthly EMI", render: fn record ->
                      format_money.(Map.get(record, :monthly_obligations) || Map.get(record, "monthly_obligations"))
                    end},
                  AttachmentHelpers.column("sole_proprietorship_existing_loans")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.SoleProprietorship.ExistingLoansLive.FormComponent,
                    inner_id: "existing-loans-" <> to_string(credit_info_id || :new),
                    layout_key: "sole_proprietorship_existing_loans",
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      sole_proprietorship_credit_info_id: credit_info_id,
                    sole_proprietorship_credit_bureau: Map.get(info, :credit_bureau) || Map.get(info, "credit_bureau"),
                    udv: sole_prop_existing_loans_udv
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                        sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                        sole_proprietorship_credit_info_id: credit_info_id,
                      sole_proprietorship_credit_bureau: Map.get(info, :credit_bureau) || Map.get(info, "credit_bureau"),
                      udv: sole_prop_existing_loans_udv
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                      existing_loans: record,
                      udv: sole_prop_existing_loans_udv
                      }
                    }
                  end
                }
              }
            ]

          [
            "existing-loans-" <> to_string(credit_info_id || :new),
            ["text", label],
            [
              "multi",
              [
                ["text", "Document active obligations and their repayment details."],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-loans",
            ["text", "No Credit Information"],
            ["text", "Add credit information before recording existing loans."]
          ]]

        data ->
          data
      end

    # Partnership firm existing loans tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        credit_infos =
          case Map.get(pf, :partnership_firm_credit_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        credit_infos
        |> Enum.map(fn info ->
          credit_info_id = Map.get(info, :id) || Map.get(info, "id")

          loans =
            case Map.get(info, :partnership_firm_existing_loans) do
              list when is_list(list) -> list
              %{} = loan -> [loan]
              _ -> []
            end

          pf_name =
            Map.get(pf, :name) ||
              Map.get(pf, "name") ||
              "Partnership Firm"

          bureau = Map.get(info, :credit_bureau) || Map.get(info, "credit_bureau") || "-"
          label = "#{pf_name} - #{bureau}"

          table_form =
            [
              "table_form",
              %{
                title: "Existing Loans",
                records: loans,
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
                  %{label: "Lender", render: fn record ->
                      Map.get(record, :lender_name) ||
                        Map.get(record, "lender_name") ||
                        "-"
                    end},
                  %{label: "Loan Type", render: fn record ->
                      Map.get(record, :loan_type) ||
                        Map.get(record, "loan_type") ||
                        "-"
                    end},
                  %{label: "Outstanding Amount", render: fn record ->
                      format_money.(Map.get(record, :outstanding_amount) || Map.get(record, "outstanding_amount"))
                    end},
                  %{label: "Status", render: fn record ->
                      Map.get(record, :loan_status) ||
                        Map.get(record, "loan_status") ||
                        "-"
                    end},
                  %{label: "Monthly EMI", render: fn record ->
                      format_money.(Map.get(record, :monthly_obligations) || Map.get(record, "monthly_obligations"))
                    end},
                  AttachmentHelpers.column("partnership_firm_existing_loans")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.PartnershipFirm.ExistingLoansLive.FormComponent,
                    inner_id: "partnership-firm-existing-loans-" <> to_string(credit_info_id || :new),
                    layout_key: "partnership_firm_existing_loans",
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                      partnership_firm_name: pf_name,
                      partnership_firm_credit_info_id: credit_info_id,
                      partnership_firm_credit_bureau: bureau,
                      udv: partnership_firm_existing_loans_udv
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        application_id: app_id,
                        partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                        partnership_firm_name: pf_name,
                        partnership_firm_credit_info_id: credit_info_id,
                        partnership_firm_credit_bureau: bureau,
                        udv: partnership_firm_existing_loans_udv
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                        application_id: app_id,
                        partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                        partnership_firm_name: pf_name,
                        partnership_firm_credit_info_id: credit_info_id,
                        partnership_firm_credit_bureau: bureau,
                        existing_loans: record,
                        udv: partnership_firm_existing_loans_udv
                      }
                    }
                  end
                }
              }
            ]

          [
            "partnership-firm-existing-loans-" <> to_string(credit_info_id || :new),
            ["text", label],
            [
              "multi",
              [
                ["text", "Document active obligations and their repayment details."],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-loans",
            ["text", "No Credit Information"],
            ["text", "Add credit information before recording existing loans."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-loans-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-loans-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-loans-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-existing-loans", ["text", "Existing Loans"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_existing_loans_action_encoded = unified_existing_loans_action_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# Business PD / Verification Details UDF defs (shared)
# Source of truth for GST Registered, Main Product, Turnover, Collateral, etc.
# Used by:
#   1. Verification Details forms (sole_prop / company / partnership) via module_assigns
#   2. PD → Business PD forms (business_info) via module_assigns
#   3. Band D udf maps so Overview/default forms also render them
# Colleague previously copy-pasted these only inside the PD quote without wiring
# them into verification_details module_assigns / Band D — so Dash never showed them.
# =============================================================================
pd_business_udf_defs = [
  %{"name" => "GST Registered", "type" => "options", "prompt" => "Select", "options" => ["Yes", "No"]},
  %{"name" => "Main Product", "type" => "text"},
  %{"name" => "Principal Manufacturer Reference Check", "type" => "options", "prompt" => "Applicable when Main Activity = Job Work", "options" => ["Yes", "No"]},
  %{"name" => "Business Ownership Document Name", "type" => "text"},
  %{"name" => "Business Started By - Relation", "type" => "text"},
  %{"name" => "Geographic Spread of Business", "type" => "options", "prompt" => "Select geographic spread", "options" => ["In the Locality", "Whole City", "Whole District", "Whole State", "Few States", "Pan India"]},
  %{"name" => "Investment in Plant and/or Machinery", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "PSL Proof Nature", "type" => "options", "prompt" => "Select PSL proof nature", "options" => ["Invoice", "Audited Financials", "CA Certification"]},
  %{"name" => "Business Facility Type", "type" => "options", "prompt" => "Select facility type", "options" => ["Tin Shed", "RCC Roofed", "Asbestos Roof", "In a Building", "Others"]},
  %{"name" => "Business / Shop Area", "type" => "options", "prompt" => "Select shop area", "options" => ["Slum", "Main Road", "Developed Market Area", "Colony", "Marketing Complex", "City Outskirts", "Others"]},
  %{"name" => "Shop Size", "type" => "number", "prompt" => "Size in feet"},
  %{"name" => "Business Area Status", "type" => "options", "prompt" => "Select status", "options" => ["Positive", "Negative"]},
  %{"name" => "Branch-to-Business Distance", "type" => "number", "prompt" => "Distance value"},
  %{"name" => "Stock Observed", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Receivables", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Creditors / Payables", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Average Monthly Sales", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Average Monthly Purchases", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Customer Business Margin", "type" => "number", "prompt" => "Percentage value"},
  %{"name" => "Turnover (Annual)", "type" => "number", "prompt" => "Annual amount in INR"},
  %{"name" => "Net Worth Apart from Business", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Business Transaction Type", "type" => "options", "prompt" => "Select transaction type", "options" => ["Cash", "Cheque/Card/Online", "Both"]},
  %{"name" => "Business Transaction Verified By", "type" => "options", "prompt" => "Select verification source", "options" => ["Sales/Purchase Invoice", "Register Book", "Diary Maintained (Khata)"]},
  %{"name" => "Supplier Reference Check", "type" => "options", "prompt" => "Select", "options" => ["Yes", "No"]},
  %{"name" => "Buyer Reference Check", "type" => "options", "prompt" => "Select", "options" => ["Yes", "No"]},
  %{"name" => "Asset Created", "type" => "text", "prompt" => "Free-text description of the asset"},
  %{"name" => "Amount Invested", "type" => "number", "prompt" => "Amount invested in INR"},
  %{"name" => "Proof Collected", "type" => "options", "prompt" => "Select", "options" => ["Yes", "No"]},
  %{"name" => "Branch-to-Collateral Distance", "type" => "number", "prompt" => "Distance value"},
  %{"name" => "Collateral Area Status", "type" => "options", "prompt" => "Select status", "options" => ["Positive", "Negative"]},
  %{"name" => "Collateral Area", "type" => "options", "prompt" => "Select collateral area", "options" => ["Slum", "Main Road", "Developed Market Area", "Colony", "Marketing Complex", "City Outskirts", "Others"]},
  %{"name" => "Collateral Condition", "type" => "options", "prompt" => "Select collateral condition", "options" => ["Tin Shed", "Asbestos Roof", "In a Building", "RCC Roofed", "Others"]}
]

# Unified Verification Details Action
unified_verification_details_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    app_id = Map.get(application, :id) || Map.get(application, "id")

    # Injected from outer UDC binding (Macro.escape) so fields render on every
    # Verification Details form for sole_prop / company / partnership.
    verification_business_udf_defs = unquote(Macro.escape(pd_business_udf_defs))

    sole_prop_verification_udf_defs =
      [
        %{"name" => "Verification Remarks", "type" => "textarea"},
        %{"name" => "Credit Manager Name*", "type" => "text"},
        %{"name" => "Credit Manager Mobile No*", "type" => "text"},
        %{"name" => "Branch Manager Name*", "type" => "text"},
        %{"name" => "Branch Manager Mobile No*", "type" => "text"}
      ] ++ verification_business_udf_defs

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

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_verification_details_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = []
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
      if MapSet.member?(allowed_entities, :partnership_firm) do
        Map.get(application, :partnership_firms, []) || Map.get(application, "partnership_firms") || []
      else
        []
      end

    # Company verification tabs
    company_tabs =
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

        company_vd_extra = %{
          application_id: app_id,
          company_id: company_id,
          company_name: company_name,
          udf: verification_business_udf_defs
        }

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
                      "-"
                  end},
                %{label: "Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      "-"
                  end},
                %{label: "Verification On", render: fn record ->
                    case Map.get(record, :verification_on) || Map.get(record, "verification_on") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "-"
                      other -> to_string(other)
                    end
                  end},
                %{label: "Verification By", render: fn record ->
                    Map.get(record, :verification_by) ||
                      Map.get(record, "verification_by") ||
                      "-"
                  end},
                %{label: "Person Contacted", render: fn record ->
                    Map.get(record, :name_of_person_contacted) ||
                      Map.get(record, "name_of_person_contacted") ||
                      "-"
                  end},
                %{label: "GST Registered", render: fn record ->
                    u = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
                    Map.get(u, "GST Registered") || "-"
                  end},
                AttachmentHelpers.column("company_verification_details")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.VerificationDetailsLive.FormComponent,
                  inner_id: "company-verification-details-" <> tab_id,
                  layout_key: "company_verification_details",
                  module_assigns: company_vd_extra
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: company_vd_extra
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: Map.put(company_vd_extra, :verification_details, record)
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
              ["text", "Record field visits, tele-verifications, business observation UDFs, and comments."],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies-verification",
            ["text", "No Companies"],
            ["text", "Create a company before capturing verification details."]
          ]]

        data ->
          data
      end

    # Sole prop verification tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)

        verification_details =
          case Map.get(sp, :sole_proprietorship_verification_details, []) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        sole_prop_vd_extra = %{
          sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
          udv: sole_prop_verification_details_udv,
          udf: sole_prop_verification_udf_defs
        }

        table_form =
          [
            "table_form",
            %{
              title: "Verification Details",
              records: verification_details,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Visit By", render: fn record ->
                    Map.get(record, :visit_by) ||
                      Map.get(record, "verification_by") ||
                      Map.get(record, "visit_by") ||
                      "-"
                  end},
                %{label: "Verification Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      "-"
                  end},
                %{label: "Visit On", render: fn record ->
                    case Map.get(record, :visit_on) ||
                         Map.get(record, "verification_on") ||
                         Map.get(record, "visit_on") do
                      nil -> "-"
                      %Date{} = date -> Date.to_iso8601(date)
                      other -> to_string(other)
                    end
                  end},
                %{label: "Remarks", render: fn record ->
                    Map.get(record, :verification_comments) ||
                      Map.get(record, "verification_comments") ||
                      "-"
                  end},
                %{label: "GST Registered", render: fn record ->
                    u = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
                    Map.get(u, "GST Registered") || "-"
                  end},
                AttachmentHelpers.column("sole_proprietorship_verification_details")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.VerificationDetailsLive.FormComponent,
                  inner_id: "verification-details-" <> tab_id,
                  layout_key: "sole_proprietorship_verification_details",
                  module_assigns: sole_prop_vd_extra
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: sole_prop_vd_extra
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: Map.put(sole_prop_vd_extra, :verification_details, record)
                  }
                end
              }
            }
          ]

        [
          "verification-details-" <> tab_id,
          ["text", Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"],
          [
            "multi",
            [
              ["text", "Track verification progress, business observation UDFs, dates, and remarks."],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-verification",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding verification details."]
          ]]

        data ->
          data
      end

    # Partnership firm verification tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id") || :new
        tab_id = to_string(pf_id)

        verification_details =
          case Map.get(pf, :partnership_firm_verification_details, []) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        pf_vd_extra = %{
          application_id: app_id,
          partnership_firm_id: pf_id,
          partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
          udf: verification_business_udf_defs
        }

        table_form =
          [
            "table_form",
            %{
              title: "Verification Details",
              records: verification_details,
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
                %{label: "Verification Type", render: fn record ->
                    Map.get(record, :type_of_verification) ||
                      Map.get(record, "type_of_verification") ||
                      Map.get(record, :verification_type) ||
                      Map.get(record, "verification_type") ||
                      "-"
                  end},
                %{label: "Verification Date", render: fn record ->
                    case Map.get(record, :verification_on) ||
                           Map.get(record, "verification_on") ||
                           Map.get(record, :visit_on) ||
                           Map.get(record, "visit_on") ||
                           Map.get(record, :verification_date) ||
                           Map.get(record, "verification_date") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "-"
                      other -> to_string(other)
                    end
                  end},
                %{label: "Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      Map.get(record, :status) ||
                      Map.get(record, "status") ||
                      "-"
                  end},
                %{label: "GST Registered", render: fn record ->
                    u = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
                    Map.get(u, "GST Registered") || "-"
                  end},
                AttachmentHelpers.column("partnership_firm_verification_details")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.VerificationDetailsLive.FormComponent,
                  inner_id: "partnership-firm-verification-details-" <> tab_id,
                  layout_key: "partnership_firm_verification_details",
                  module_assigns: pf_vd_extra
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: pf_vd_extra
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: Map.put(pf_vd_extra, :verification_details, record)
                  }
                end
              }
            }
          ]

        [
          "partnership-firm-verification-details-" <> tab_id,
          ["text", Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"],
          [
            "multi",
            [
              ["text", "Track verification progress, business observation UDFs, dates, and remarks."],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-verification",
            ["text", "No Partnership Firms"],
            ["text", "Create a partnership firm before capturing verification details."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-verification-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-verification-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-verification-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    judgment_banner =
      [
        "text",
        "Judgment inputs only (CPV-Business, CPV-Residence, FI Agency, PD, RCU, Reference Checks). No pass/fail in UDC - credit decision stays with Ardent."
      ]

    _ = judgment_banner

    [
      [
        "unified-verification-details",
        ["text", "Verification Details"],
        ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]
      ]
    ]
  end
end

unified_verification_details_action_encoded = unified_verification_details_action_ast |> Macro.to_string() |> Base.encode64()


# =============================================================================
# PD (Physical Due Diligence) Action - sibling of Verification Details
# Ported from fos.exs `build_pd_tab`. Self-contained (all defs inline) because the
# quote is Base64-serialized; it cannot reference outer bindings.
# PD field lists ride on each form via module_assigns `udf:` (the assessment_program
# override pattern) - they are intentionally NOT registered on the shared Band D maps,
# so PD fields never leak into the main Overview / Business Details / Dependent forms.
# =============================================================================
pd_action_ast = quote do
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")
    app_udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}

    product = Map.get(application, :product) || Map.get(application, "product")

    product_name =
      cond do
        is_map(product) -> Map.get(product, :name) || Map.get(product, "name") || "-"
        true -> "-"
      end

    branch_name = Map.get(application, :branch_name) || Map.get(application, "branch_name") || "-"

    assigned_to_meta =
      Map.get(application, :assigned_to_meta) || Map.get(application, "assigned_to_meta") || %{}

    assigned_to_fe =
      if is_map(assigned_to_meta) do
        Map.get(assigned_to_meta, "name") || Map.get(assigned_to_meta, :name) ||
          Map.get(assigned_to_meta, "email") || Map.get(assigned_to_meta, :email) || "-"
      else
        "-"
      end

    loan_requirement = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement")

    # ---- Option sets ----
    pd_main_activity_options = ["Manufacturing", "Trading (Wholesale)", "Trading (Retail)", "Job Work", "Service"]
    pd_business_ownership_options = ["Own Shop", "Rented Shop"]
    pd_residence_ownership_options = ["Own House", "Rented House"]

    pd_loan_end_use_options = [
      "Working Capital",
      "CI - New/Old Machine Purchase",
      "Debt Consolidation",
      "CI - Renovation",
      "CI & Working Capital",
      "New Dealership",
      "CI - Construction",
      "CI and Debt Consolidation"
    ]

    # ---- UDF defs ----
    pd_header_udf_defs = [
      %{"name" => "PD Date", "type" => "date"},
      %{"name" => "Case Type", "type" => "options", "prompt" => "Select case type", "options" => ["Fresh", "Top-up", "Balance Transfer (BL)"]},
      %{"name" => "Previous Ardent Loanee", "type" => "options", "prompt" => "Select", "options" => ["Yes", "No"]}
    ]

    pd_loan_requirement_udf_defs = [
      %{"name" => "Loan End Use", "type" => "options", "prompt" => "Select loan end use", "options" => pd_loan_end_use_options},
      %{"name" => "Loan End Use - Others", "type" => "text", "prompt" => "Free-text specification"}
    ]

    pd_residence_application_udf_defs = [
      %{"name" => "Applicant's Education Level", "type" => "options", "prompt" => "Select education level", "options" => ["Can write name & sign", "Illiterate", "7th pass", "10th pass", "12th pass", "Graduate", "Post-graduate", "Doctorate"]},
      %{"name" => "Customer Profile", "type" => "options", "prompt" => "Select customer profile", "options" => ["Unmarried, not with parents", "Unmarried, with parents", "Married, with family", "Married, with joint family"]},
      %{"name" => "Number of Dependants - Applicant", "type" => "number", "prompt" => "Whole number; minimum 0"},
      %{"name" => "Number of Dependants - Co-applicant", "type" => "number", "prompt" => "Whole number; minimum 0"},
      %{"name" => "Residence Ownership Document Name", "type" => "text"},
      %{"name" => "Branch-to-Residence Distance", "type" => "number", "prompt" => "Distance value"},
      %{"name" => "Residence Area Status", "type" => "options", "prompt" => "Select status", "options" => ["Positive", "Negative"]},
      %{"name" => "Additional Family Income", "type" => "number", "prompt" => "Amount in INR"},
      %{"name" => "Neighbour Reference Check", "type" => "options", "prompt" => "Select", "options" => ["Yes", "No"]}
    ]

    pd_residence_ownership_udf = %{"name" => "Residence Ownership Type", "type" => "options", "prompt" => "Select residence ownership", "options" => ["Own House", "Rented House"]}
    pd_total_earning_members_udf = %{"name" => "Total Earning Members", "type" => "number", "prompt" => "Whole number; minimum 0"}

    # Shared outer binding — same list wired into Verification Details for all entities.
    pd_business_udf_defs = unquote(Macro.escape(pd_business_udf_defs))

    pd_business_numeric_udf_names = [
      "Investment in Plant and/or Machinery", "Shop Size", "Stock Observed", "Receivables",
      "Creditors / Payables", "Average Monthly Sales", "Average Monthly Purchases",
      "Branch-to-Business Distance", "Branch-to-Collateral Distance", "Turnover (Annual)",
      "Net Worth Apart from Business", "Amount Invested"
    ]

    pd_family_member_udf_defs = [
      %{"name" => "Monthly Income", "type" => "number", "prompt" => "Monthly income amount in INR"}
    ]

    # ---- Parse helpers ----
    parse_pd_date = fn
      %Date{} = d -> {:ok, d}
      %NaiveDateTime{} = ndt -> {:ok, NaiveDateTime.to_date(ndt)}
      %DateTime{} = dt -> {:ok, DateTime.to_date(dt)}
      v when v in [nil, ""] -> :empty
      s when is_binary(s) ->
        case Date.from_iso8601(String.trim(s)) do
          {:ok, d} -> {:ok, d}
          _ -> :error
        end
      _ -> :error
    end

    parse_pd_non_negative_int = fn
      v when v in [nil, ""] -> :empty
      n when is_integer(n) -> {:ok, n}
      n when is_float(n) -> if n == Float.floor(n), do: {:ok, trunc(n)}, else: :not_whole
      s when is_binary(s) ->
        trimmed = String.trim(s)
        cond do
          trimmed == "" -> :empty
          true ->
            case Integer.parse(trimmed) do
              {n, ""} -> {:ok, n}
              _ ->
                case Float.parse(trimmed) do
                  {f, ""} -> if f == Float.floor(f), do: {:ok, trunc(f)}, else: :not_whole
                  _ -> :error
                end
            end
        end
      _ -> :error
    end

    # ---- UDVs ----
    pd_header_udv = fn changeset ->
      udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}
      case parse_pd_date.(Map.get(udfd, "PD Date")) do
        {:ok, d} ->
          if Date.compare(d, Date.utc_today()) == :gt do
            Ecto.Changeset.add_error(changeset, :udfd, "PD Date should not be a future date")
          else
            changeset
          end
        :empty -> changeset
        :error -> Ecto.Changeset.add_error(changeset, :udfd, "PD Date must be a valid date")
      end
    end

    pd_residence_application_udv = fn changeset ->
      udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

      changeset =
        Enum.reduce(["Number of Dependants - Applicant", "Number of Dependants - Co-applicant", "Total Earning Members"], changeset, fn field_name, acc ->
          case parse_pd_non_negative_int.(Map.get(udfd, field_name)) do
            :empty -> acc
            {:ok, n} when n >= 0 -> acc
            {:ok, _} -> Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be greater than or equal to 0")
            :not_whole -> Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a whole number")
            :error -> Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a whole number")
          end
        end)

      Enum.reduce(["Branch-to-Residence Distance", "Additional Family Income"], changeset, fn field_name, acc ->
        case Map.get(udfd, field_name) do
          v when v in [nil, ""] -> acc
          n when is_number(n) and n >= 0 -> acc
          s when is_binary(s) ->
            case Float.parse(String.trim(s)) do
              {f, ""} when f >= 0 -> acc
              _ -> Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a number >= 0")
            end
          _ -> Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a number >= 0")
        end
      end)
    end

    pd_loan_requirement_udv = fn changeset ->
      amount = Ecto.Changeset.get_field(changeset, :applied_loan_amount)
      numeric =
        case amount do
          %{amount: a} when is_integer(a) -> a
          %{"amount" => a} when is_integer(a) -> a
          n when is_number(n) -> n
          _ -> nil
        end
      cond do
        is_nil(numeric) -> changeset
        numeric < 0 -> Ecto.Changeset.add_error(changeset, :applied_loan_amount, "Total Loan Requirement must be greater than or equal to 0")
        true -> changeset
      end
    end

    pd_business_info_udv = fn changeset ->
      nature = Ecto.Changeset.get_field(changeset, :nature_of_business)
      udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

      changeset =
        if nature == "Job Work" do
          case Map.get(udfd, "Principal Manufacturer Reference Check") do
            v when v in [nil, "", []] ->
              Ecto.Changeset.add_error(changeset, :udfd, "Principal Manufacturer Reference Check is required when Main Activity is Job Work")
            _ -> changeset
          end
        else
          changeset
        end

      changeset =
        Enum.reduce(pd_business_numeric_udf_names, changeset, fn field_name, acc ->
          case parse_pd_non_negative_int.(Map.get(udfd, field_name)) do
            :empty -> acc
            {:ok, n} when n >= 0 -> acc
            {:ok, _} -> Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be greater than or equal to 0")
            :not_whole ->
              if field_name == "Shop Size" do
                Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a whole number")
              else
                case Map.get(udfd, field_name) do
                  n when is_number(n) and n >= 0 -> acc
                  s when is_binary(s) ->
                    case Float.parse(String.trim(s)) do
                      {f, ""} when f >= 0 -> acc
                      _ -> Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a number >= 0")
                    end
                  _ -> Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a number >= 0")
                end
              end
            :error -> Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a number >= 0")
          end
        end)

      case Map.get(udfd, "Customer Business Margin") do
        v when v in [nil, ""] -> changeset
        n when is_number(n) and n >= 0 and n <= 100 -> changeset
        s when is_binary(s) ->
          case Float.parse(String.trim(s)) do
            {f, ""} when f >= 0 and f <= 100 -> changeset
            _ -> Ecto.Changeset.add_error(changeset, :udfd, "Customer Business Margin must be between 0 and 100")
          end
        _ -> Ecto.Changeset.add_error(changeset, :udfd, "Customer Business Margin must be between 0 and 100")
      end
    end

    pd_family_member_udv = fn changeset ->
      udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}
      changeset =
        case Ecto.Changeset.get_field(changeset, :age_in_years) do
          nil -> changeset
          age when is_integer(age) and age >= 0 -> changeset
          _ -> Ecto.Changeset.add_error(changeset, :age_in_years, "Age must be a whole number >= 0")
        end

      case Map.get(udfd, "Monthly Income") do
        v when v in [nil, ""] -> changeset
        n when is_number(n) and n >= 0 -> changeset
        s when is_binary(s) ->
          case Float.parse(String.trim(s)) do
            {f, ""} when f >= 0 -> changeset
            _ -> Ecto.Changeset.add_error(changeset, :udfd, "Monthly Income must be a number >= 0")
          end
        _ -> Ecto.Changeset.add_error(changeset, :udfd, "Monthly Income must be a number >= 0")
      end
    end

    # ---- Entity tagging + resolution (list-origin type tags; no struct matching) ----
    sole_props = Map.get(application, :sole_proprietorships, []) || []
    companies = Map.get(application, :companies, []) || []
    partnership_firms = Map.get(application, :partnership_firms, []) || []

    all_tagged =
      Enum.map(sole_props, fn e -> {e, :sp} end) ++
        Enum.map(companies, fn e -> {e, :co} end) ++
        Enum.map(partnership_firms, fn e -> {e, :pf} end)

    bi_field_for = fn
      :sp -> :sole_proprietorship_business_info
      :co -> :company_business_info
      :pf -> :partnership_firm_business_info
    end

    bi_records_for = fn {e, type} ->
      raw = Map.get(e, bi_field_for.(type), []) || []
      cond do
        is_list(raw) -> raw
        is_map(raw) and map_size(raw) > 0 -> [raw]
        true -> []
      end
    end

    business_info_filled? = fn tagged ->
      Enum.any?(bi_records_for.(tagged), fn rec ->
        id = Map.get(rec, :id) || Map.get(rec, "id")
        name = Map.get(rec, :business_name) || Map.get(rec, "business_name")
        not is_nil(id) or (is_binary(name) and String.trim(name) != "")
      end)
    end

    sorted_tagged =
      Enum.sort_by(all_tagged, fn {e, _} -> if Map.get(e, :applicant_type, "") == "Applicant", do: 0, else: 1 end)

    applicants_tagged = Enum.filter(sorted_tagged, fn {e, _} -> Map.get(e, :applicant_type, "") == "Applicant" end)

    pd_entity_tagged =
      case Enum.find(applicants_tagged, business_info_filled?) do
        nil ->
          case Enum.find(sorted_tagged, business_info_filled?) do
            nil -> List.first(applicants_tagged) || List.first(sorted_tagged)
            bi -> bi
          end
        bi -> bi
      end

    entity_type_display_for = fn
      :sp -> "Individual/Sole Proprietorship"
      :co -> "Authorized Signatory/Company"
      :pf -> "Authorized Signatory/Partnership Firm"
    end

    family_entity =
      Enum.find(sole_props, fn sp -> Map.get(sp, :applicant_type, "") == "Applicant" end) ||
        List.first(sole_props)

    # ------------------------------------------------------------------
    # A. Common PD Header
    # ------------------------------------------------------------------
    common_header_context =
      [
        "table",
        [
          "PD Header (auto-populated)",
          [
            ["Field", "Value"],
            [["text", "Product Name"], ["text", product_name]],
            [["text", "Branch Name"], ["text", branch_name]],
            [["text", "Assigned to FE"], ["text", assigned_to_fe]]
          ]
        ]
      ]

    # NOTE: `application.udfd` cannot be edited via ProductApplicationLive.FormComponent
    # in a post-creation stage - that component renders the full create form and calls
    # create_application (duplicate-id constraint). `loan_requirement` is the only
    # per-application child with a proven later-stage editor (see assessment_program).
    # So the PD Header UDFs (PD Date / Case Type / Previous Ardent Loanee) are folded
    # into the Loan Requirement form and persist on `loan_requirement.udfd` alongside
    # Loan End Use. (Storage-key deviation from the FOS handover, which uses
    # application.udfd - noted because the UDC has no working application.udfd editor.)
    pd_loan_requirement_layout =
      DashWeb.LoanRequirementLive.Utils.default_layout()
      |> Enum.filter(fn
        ["applied_loan_amount" | _] -> true
        ["udfd" | _] -> true
        _ -> false
      end)
      |> Enum.map(fn
        ["applied_loan_amount", _, t] -> ["applied_loan_amount", "Total Loan Requirement", t]
        ["udfd", _, t] -> ["udfd", "PD Header & Loan", t]
        x -> x
      end)

    pd_header_loan_udf_defs = pd_header_udf_defs ++ pd_loan_requirement_udf_defs

    pd_header_loan_udv = fn changeset -> changeset |> pd_loan_requirement_udv.() |> pd_header_udv.() end

    loan_requirement_form =
      [
        "table_form",
        %{
          title: "PD Header & Loan Requirement",
          records: (if loan_requirement, do: [loan_requirement], else: []),
          row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || :new) end,
          columns: [
            %{label: "PD Date", render: fn rec ->
                u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                to_string(Map.get(u, "PD Date") || "-")
              end},
            %{label: "Case Type", render: fn rec ->
                u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                to_string(Map.get(u, "Case Type") || "-")
              end},
            %{label: "Loan End Use", render: fn rec ->
                u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                Map.get(u, "Loan End Use") || "-"
              end}
          ],
          form: %{
            action_form: [
              target_module: DashWeb.LoanRequirementLive.FormComponent,
              inner_id: "pd-loan-requirement-" <> to_string(app_id || :new),
              layout_key: "loan_requirement",
              module_assigns: %{application_id: app_id, udf: pd_header_loan_udf_defs, user_layout: pd_loan_requirement_layout, udv: pd_header_loan_udv}
            ],
            on_new: fn _ctx ->
              %{action: :new, module_assigns: %{application_id: app_id, udf: pd_header_loan_udf_defs, user_layout: pd_loan_requirement_layout, udv: pd_header_loan_udv}}
            end,
            on_edit: fn rec, _ctx ->
              %{action: :edit, module_assigns: %{application_id: app_id, loan_requirement: rec, udf: pd_header_loan_udf_defs, user_layout: pd_loan_requirement_layout, udv: pd_header_loan_udv}}
            end
          }
        }
      ]

    common_header = ["multi", [common_header_context, loan_requirement_form]]

    # ------------------------------------------------------------------
    # B. Business PD
    # ------------------------------------------------------------------
    business_pd_content =
      if is_nil(pd_entity_tagged) do
        ["multi", [["text", "Add an applicant to capture Business PD details."]]]
      else
        {pd_e, pd_type} = pd_entity_tagged
        pd_entity_id = Map.get(pd_e, :id) || Map.get(pd_e, "id")
        pd_entity_name = Map.get(pd_e, :name) || "Unknown"
        entity_type_display = entity_type_display_for.(pd_type)
        bi_records = bi_records_for.(pd_entity_tagged)
        bi_record = List.first(bi_records)

        bi_utils_mod =
          case pd_type do
            :sp -> DashWeb.SoleProprietorship.BusinessInfoLive.Utils
            :co -> DashWeb.Company.BusinessInfoLive.Utils
            :pf -> DashWeb.PartnershipFirm.BusinessInfoLive.Utils
          end

        core_fields = if pd_type == :sp, do: ["nature_of_business", "office_type", "date_of_incorporation"], else: ["nature_of_business", "office_type"]

        bi_cores =
          bi_utils_mod.default_layout()
          |> Enum.filter(fn [f | _] -> f in core_fields end)
          |> Enum.map(fn
            ["nature_of_business", _, _] -> ["nature_of_business", "Main Activity", ["options", pd_main_activity_options]]
            ["office_type", _, _] -> ["office_type", "Business Ownership Type", ["options", pd_business_ownership_options]]
            ["date_of_incorporation", _, t] -> ["date_of_incorporation", "Business Registration Date", t]
            x -> x
          end)

        bi_layout = bi_cores ++ [["udfd", "Business PD fields", "udf"]]

        bi_target_module =
          case pd_type do
            :sp -> DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent
            :co -> DashWeb.Company.BusinessInfoLive.FormComponent
            :pf -> DashWeb.PartnershipFirm.BusinessInfoLive.FormComponent
          end

        bi_layout_key =
          case pd_type do
            :sp -> "sole_proprietorship_business_info"
            :co -> "company_business_info"
            :pf -> "partnership_firm_business_info"
          end

        bi_id_assigns =
          case pd_type do
            :sp -> %{sole_proprietorship_id: pd_entity_id, sole_proprietorship_name: pd_entity_name, application_id: app_id}
            :co -> %{company_id: pd_entity_id, company_name: pd_entity_name, application_id: app_id}
            :pf -> %{partnership_firm_id: pd_entity_id, partnership_firm_name: pd_entity_name, application_id: app_id}
          end

        bi_extra = %{udf: pd_business_udf_defs, user_layout: bi_layout, udv: pd_business_info_udv}

        bi_form =
          [
            "table_form",
            %{
              title: "Business PD",
              records: bi_records,
              row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || :new) end,
              columns: [
                %{label: "Main Activity", render: fn rec -> Map.get(rec, :nature_of_business) || Map.get(rec, "nature_of_business") || "-" end},
                %{label: "GST Registered", render: fn rec ->
                    u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                    Map.get(u, "GST Registered") || "-"
                  end},
                %{label: "Turnover (Annual)", render: fn rec ->
                    u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                    to_string(Map.get(u, "Turnover (Annual)") || "-")
                  end}
              ],
              form: %{
                action_form: [
                  target_module: bi_target_module,
                  inner_id: "pd-business-" <> to_string(pd_entity_id || :new),
                  layout_key: bi_layout_key,
                  module_assigns: Map.merge(bi_id_assigns, bi_extra)
                ],
                on_new: fn _ctx -> %{action: :new, module_assigns: Map.merge(bi_id_assigns, bi_extra)} end,
                on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: Map.merge(bi_id_assigns, Map.put(bi_extra, :business_info, rec))} end
              }
            }
          ]

        # Business Registration Date: SP captures it via the BI core `date_of_incorporation`
        # (already in bi_layout). For Co/PF it lives on the entity (`registration_date`), but
        # editing the entity here would go through the create-oriented entity FormComponent
        # (same create-duplicate risk as ProductApplicationLive), so it is intentionally not
        # mounted in the PD tab - capture it in the Borrower Details stage instead.
        registration_form = nil

        bi_udfd = if is_map(bi_record), do: (Map.get(bi_record, :udfd) || Map.get(bi_record, "udfd") || %{}), else: %{}

        assets_preview =
          if Map.get(bi_udfd, "Asset Created") in [nil, ""] and
               Map.get(bi_udfd, "Amount Invested") in [nil, ""] and
               Map.get(bi_udfd, "Proof Collected") in [nil, ""] do
            ["text", "Assets Created - capture Asset Created / Amount Invested / Proof Collected in the Business form below (single row until a dedicated assets association exists)."]
          else
            [
              "table",
              [
                "Assets Created",
                [
                  ["Asset Created", "Amount Invested", "Proof Collected"],
                  [
                    ["text", to_string(Map.get(bi_udfd, "Asset Created") || "-")],
                    ["text", to_string(Map.get(bi_udfd, "Amount Invested") || "-")],
                    ["text", to_string(Map.get(bi_udfd, "Proof Collected") || "-")]
                  ]
                ]
              ]
            ]
          end

        entity_target_list =
          [
            "table",
            [
              "Business PD target",
              [
                ["Field", "Value"],
                [["text", "Editing business info for"], ["text", "#{entity_type_display} - #{pd_entity_name}"]]
              ]
            ]
          ]

        parts = [entity_target_list, assets_preview, bi_form, registration_form] |> Enum.reject(&is_nil/1)
        ["multi", parts]
      end

    # ------------------------------------------------------------------
    # C. Residence PD
    # ------------------------------------------------------------------
    # Residence Ownership Type + Total Earning Members are captured on loan_requirement.udfd
    # for all constitutions. (FOS puts these on SP `family_info` cores, but that would require
    # editing the SP entity via its create-oriented FormComponent - same duplicate risk - so
    # they ride on loan_requirement.udfd here regardless of constitution.)
    residence_app_defs =
      pd_residence_application_udf_defs ++ [pd_residence_ownership_udf, pd_total_earning_members_udf]

    # Residence PD application-level UDFs also persist on `loan_requirement.udfd`
    # (same reason as the header - no working application.udfd editor in the UDC).
    # LoanRequirementLive merges udfd per submitted field set, so the header form and
    # this form edit disjoint keys on the same record without wiping each other.
    residence_application_form =
      [
        "table_form",
        %{
          title: "Residence / Household",
          records: (if loan_requirement, do: [loan_requirement], else: []),
          row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || :new) end,
          columns: [
            %{label: "Education Level", render: fn rec ->
                u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                to_string(Map.get(u, "Applicant's Education Level") || "-")
              end},
            %{label: "Customer Profile", render: fn rec ->
                u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                to_string(Map.get(u, "Customer Profile") || "-")
              end}
          ],
          form: %{
            action_form: [
              target_module: DashWeb.LoanRequirementLive.FormComponent,
              inner_id: "pd-residence-" <> to_string(app_id || :new),
              layout_key: "loan_requirement",
              module_assigns: %{application_id: app_id, udf: residence_app_defs, user_layout: [["udfd", "Residence / Household", "udf"]], udv: pd_residence_application_udv}
            ],
            on_new: fn _ctx ->
              %{action: :new, module_assigns: %{application_id: app_id, udf: residence_app_defs, user_layout: [["udfd", "Residence / Household", "udf"]], udv: pd_residence_application_udv}}
            end,
            on_edit: fn rec, _ctx ->
              %{action: :edit, module_assigns: %{application_id: app_id, loan_requirement: rec, udf: residence_app_defs, user_layout: [["udfd", "Residence / Household", "udf"]], udv: pd_residence_application_udv}}
            end
          }
        }
      ]

    # Residence Ownership Type / Total Earning Members now ride on loan_requirement.udfd
    # (see residence_app_defs), so no separate SP-entity family_info form is mounted here.
    sp_family_form = nil

    family_section =
      if is_nil(family_entity) do
        [["text", "Add an individual/sole proprietor applicant to capture family member details."]]
      else
        fam_id = Map.get(family_entity, :id) || Map.get(family_entity, "id")
        fam_name = Map.get(family_entity, :name)
        family_members = Map.get(family_entity, :sole_proprietorship_dependent_info, []) || []

        pd_family_member_layout =
          DashWeb.SoleProprietorship.DependentInfoLive.Utils.default_layout()
          |> Enum.filter(fn [f | _] -> f in ["name", "relationship_with_borrower", "age_in_years", "occupation", "udfd"] end)
          |> Enum.map(fn
            ["name", _, t] -> ["name", "Family Member Name", t]
            ["relationship_with_borrower", _, t] -> ["relationship_with_borrower", "Relation to Applicant", t]
            ["age_in_years", _, t] -> ["age_in_years", "Age", t]
            ["occupation", _, t] -> ["occupation", "Occupation", t]
            x -> x
          end)

        fam_extra = %{sole_proprietorship_id: fam_id, sole_proprietorship_name: fam_name, udf: pd_family_member_udf_defs, user_layout: pd_family_member_layout, udv: pd_family_member_udv}

        family_form =
          [
            "table_form",
            %{
              title: "Family Members",
              records: family_members,
              row_id: fn rec -> to_string(Map.get(rec, :id) || Map.get(rec, "id") || System.unique_integer([:positive])) end,
              columns: [
                %{label: "Family Member Name", render: fn rec -> Map.get(rec, :name) || Map.get(rec, "name") || "-" end},
                %{label: "Relation to Applicant", render: fn rec -> to_string(Map.get(rec, :relationship_with_borrower) || Map.get(rec, "relationship_with_borrower") || "-") end},
                %{label: "Age", render: fn rec -> to_string(Map.get(rec, :age_in_years) || Map.get(rec, "age_in_years") || "-") end},
                %{label: "Occupation", render: fn rec -> Map.get(rec, :occupation) || Map.get(rec, "occupation") || "-" end},
                %{label: "Monthly Income", render: fn rec ->
                    u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                    to_string(Map.get(u, "Monthly Income") || "-")
                  end}
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.DependentInfoLive.FormComponent,
                  inner_id: "pd-family-" <> to_string(fam_id || :new),
                  layout_key: "sole_proprietorship_dependent_info",
                  module_assigns: fam_extra
                ],
                on_new: fn _ctx -> %{action: :new, module_assigns: fam_extra} end,
                on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: Map.put(fam_extra, :dependent_info, rec)} end
              }
            }
          ]

        [family_form]
      end

    residence_pd_content =
      ["multi", ([residence_application_form, sp_family_form] ++ family_section) |> Enum.reject(&is_nil/1)]

    # NOTE: a "multi" node must not contain "tabs"/"multi" children (the renderer
    # forwards unknown structural children to Phoenix.HTML and crashes). So PD is
    # expressed as sibling tabs - header as its own tab - each leaf tab content is
    # a flat "multi" of leaf nodes (table / table_form / text), mirroring the
    # unified_verification_details tab structure.
    [
      [
        "pd",
        ["text", "PD"],
        [
          "tabs",
          [
            ["pd_header", ["text", "PD Header"], common_header],
            ["business_pd", ["text", "Business PD"], business_pd_content],
            ["residence_pd", ["text", "Residence PD"], residence_pd_content]
          ]
        ]
      ]
    ]
  end
end

pd_action_encoded = pd_action_ast |> Macro.to_string() |> Base.encode64()



# Unified Financial Info/ITR Action
unified_financial_info_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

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

    # Company ITR & Financials tabs
    company_tabs =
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
          financial_info
          |> Map.get(:company_itr_and_financials) ||
            Map.get(financial_info, "company_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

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
                %{label: "ITR Form", render: fn record ->
                    itr = Map.get(record, :company_itr) ||
                      Map.get(record, "company_itr") ||
                      %{}

                    Map.get(itr, :itr_form) ||
                      Map.get(itr, "itr_form") ||
                      "-"
                  end},
                %{label: "ITR Filing Date", render: fn record ->
                    itr = Map.get(record, :company_itr) ||
                      Map.get(record, "company_itr") ||
                      %{}

                    case Map.get(itr, :itr_filing_date) || Map.get(itr, "itr_filing_date") do
                      nil -> "-"
                      %Date{} = date -> Date.to_iso8601(date)
                      date when is_binary(date) -> date
                      other -> to_string(other)
                    end
                  end},
                %{label: "Total Tax Liability", render: fn record ->
                    itr = Map.get(record, :company_itr) ||
                      Map.get(record, "company_itr") ||
                      %{}

                    case Map.get(itr, :total_tax_liability) || Map.get(itr, "total_tax_liability") do
                      %Money{} = money -> Money.to_string(money)
                      %{amount: amount} -> to_string(amount)
                      %{"amount" => amount} -> to_string(amount)
                      nil -> "-"
                      other -> to_string(other)
                    end
                  end},
                AttachmentHelpers.column("company_itr_and_financials")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.CompanyITRAndFinancialsLive.FormComponent,
                  inner_id: "itr-financials-" <> tab_id,
                  layout_key: "company_itr_and_financials",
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
                      company_financial_info_id: financial_info_id,
                      company_itr_and_financials: record
                    }
                  }
                end
              }
            }
          ]

        [
          "itr-financials-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "Summarise income tax returns and key financial figures."],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies-itr-financials",
            ["text", "No Companies"],
            ["text", "Create a company before adding ITR and financials."]
          ]]

        data ->
          data
      end

    # Sole prop ITR & Financials tabs - same table_form + full layout as company/partnership
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id")
        tab_id = to_string(sp_id || :new)

        sp_name =
          Map.get(sp, :name) ||
            Map.get(sp, "name") ||
            "Sole Proprietor"

        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_records =
          financial_info
          |> Map.get(:sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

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
                %{label: "ITR Form", render: fn record ->
                    itr =
                      Map.get(record, :sole_proprietorship_itr) ||
                        Map.get(record, "sole_proprietorship_itr") ||
                        %{}

                    Map.get(itr, :itr_form) ||
                      Map.get(itr, "itr_form") ||
                      "-"
                  end},
                %{label: "ITR Filing Date", render: fn record ->
                    itr =
                      Map.get(record, :sole_proprietorship_itr) ||
                        Map.get(record, "sole_proprietorship_itr") ||
                        %{}

                    case Map.get(itr, :itr_filing_date) || Map.get(itr, "itr_filing_date") do
                      nil -> "-"
                      %Date{} = date -> Date.to_iso8601(date)
                      date when is_binary(date) -> date
                      other -> to_string(other)
                    end
                  end},
                %{label: "Total Tax Liability", render: fn record ->
                    itr =
                      Map.get(record, :sole_proprietorship_itr) ||
                        Map.get(record, "sole_proprietorship_itr") ||
                        %{}

                    case Map.get(itr, :total_tax_liability) || Map.get(itr, "total_tax_liability") do
                      %Money{} = money -> Money.to_string(money)
                      %{amount: amount} -> to_string(amount)
                      %{"amount" => amount} -> to_string(amount)
                      nil -> "-"
                      other -> to_string(other)
                    end
                  end},
                AttachmentHelpers.column("sole_proprietorship_itr_and_financials")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.SoleProprietorshipITRAndFinancialsLive.FormComponent,
                  inner_id: "itr-financials-" <> tab_id,
                  layout_key: "sole_proprietorship_itr_and_financials",
                  module_assigns: %{
                    application_id: app_id,
                    sole_proprietorship_id: sp_id,
                    sole_proprietorship_name: sp_name,
                    sole_proprietorship_financial_info_id: financial_info_id
                  }
                ],
                on_new: fn _context ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      sole_proprietorship_id: sp_id,
                      sole_proprietorship_name: sp_name,
                      sole_proprietorship_financial_info_id: financial_info_id
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      sole_proprietorship_id: sp_id,
                      sole_proprietorship_name: sp_name,
                      sole_proprietorship_financial_info_id: financial_info_id,
                      sole_proprietorship_itr_and_financials: record
                    }
                  }
                end
              }
            }
          ]

        [
          "itr-financials-" <> tab_id,
          ["text", sp_name],
          [
            "multi",
            [
              ["text", "Summarise income tax returns and key financial figures."],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-itr-financials",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding ITR and financials."]
          ]]

        data ->
          data
      end

    # Partnership firm financial info tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id")
        tab_id = to_string(pf_id || :new)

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

        itr_records =
          financial_info
          |> Map.get(:partnership_firm_itr_and_financials) ||
            Map.get(financial_info, "partnership_firm_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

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
                      Map.get(record, :assessment_year) ||
                      Map.get(record, "assessment_year") ||
                      "-"
                  end},
                %{label: "Total Income", render: fn record ->
                    value =
                      Map.get(record, :total_income) ||
                        Map.get(record, "total_income")

                    cond do
                      value in [nil, ""] -> "-"
                      true -> to_string(value)
                    end
                  end},
                AttachmentHelpers.column("partnership_firm_itr_and_financials")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.PartnershipFirmITRAndFinancialLive.FormComponent,
                  inner_id: "partnership-firm-itr-financials-" <> tab_id,
                  layout_key: "partnership_firm_itr_and_financials",
                  module_assigns: %{
                    application_id: app_id,
                    partnership_firm_id: pf_id,
                    partnership_firm_name: pf_name,
                    partnership_firm_financial_info_id: financial_info_id
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id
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
                      partnership_firm_itr_and_financial: record
                    }
                  }
                end
              }
            }
          ]

        [
          "partnership-firm-itr-financials-" <> tab_id,
          ["text", pf_name],
          [
            "multi",
            [
              ["text", "Summarise income tax returns and key financial figures."],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-financial",
            ["text", "No Partnership Firms"],
            ["text", "Create a partnership firm before adding ITR and financials."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-financial-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-financial-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-financial-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    lr = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement")
    lr_udfd =
      case lr do
        nil -> %{}
        rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
      end

    assessment_program = Map.get(lr_udfd, "Assessment Program*")
    sourcing_channel = Map.get(Map.get(application, :udfd) || Map.get(application, "udfd") || %{}, "Sourcing Channel")

    program_banners =
      cond do
        assessment_program == "BKP" ->
          [
            [
              "text",
              "Asset creation + owned premises mandatory (BKP)"
            ]
          ]

        assessment_program == "GTP" ->
          [
            [
              "text",
              "GTP: turnover basis is the higher of audited financials and banking credits - complete Banking Analysis in parallel."
            ]
          ]

        true ->
          []
      end

    # Always show - no Assessment Program* gate (optional program banners kept for UX only).
    _ = program_banners
    _ = sourcing_channel

    [
      [
        "unified-financial-info",
        ["text", "Financial Information / ITR"],
        ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]
      ]
    ]
  end
end

unified_financial_info_action_encoded = unified_financial_info_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Profit & Loss Action
unified_profit_loss_action_ast = quote do
  fn application, _user ->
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

    sole_prop_income_sources_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:income_source_type, :entity_type, :entity_name],
        message: "This field is required!"
      )
    end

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
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    get2 = fn rec, k ->
      Map.get(rec, k) || Map.get(rec, to_string(k))
    end

    money_to_paise = fn value ->
      case value do
        %Money{amount: amount} when is_integer(amount) -> amount
        %{amount: amount} when is_integer(amount) -> amount
        %{"amount" => amount} when is_integer(amount) -> amount
        nil -> 0
        v when is_integer(v) -> v * 100
        v when is_float(v) -> round(v * 100)
        v when is_binary(v) ->
          case Float.parse(String.trim(v)) do
            {n, _} -> round(n * 100)
            :error -> 0
          end

        _ ->
          0
      end
    end

    fmt_paise = fn paise -> format_money.(%Money{amount: paise, currency: :INR}) end

    udfd_money = fn rec, name ->
      udfd = get2.(rec, :udfd) || %{}
      Map.get(udfd, name)
    end

    pnl_validation_table = fn account, opts ->
      credits_key = Keyword.fetch!(opts, :credits_key)
      debits_key = Keyword.fetch!(opts, :debits_key)
      rental_native = Keyword.get(opts, :rental_native)
      salary_native = Keyword.get(opts, :salary_native)

      if account in [nil, %{}] do
        ["text", "Save P&L to see validation totals."]
      else
        credits = get2.(account, credits_key) || %{}
        debits = get2.(account, debits_key) || %{}

        sales = money_to_paise.(get2.(credits, :revenue))

        rental =
          if rental_native do
            money_to_paise.(get2.(credits, rental_native))
          else
            money_to_paise.(udfd_money.(credits, "Rental Income"))
          end

        other_income = money_to_paise.(get2.(credits, :non_operating_income))
        cogs = money_to_paise.(get2.(debits, :cogs))

        salary =
          if salary_native do
            money_to_paise.(get2.(debits, salary_native))
          else
            money_to_paise.(udfd_money.(debits, "Salary to promoter"))
          end

        other_exp = money_to_paise.(get2.(debits, :other_expenses))
        interest = money_to_paise.(get2.(debits, :interest_expense))
        depreciation =
          case money_to_paise.(get2.(debits, :depreciation_and_amortization)) do
            0 -> money_to_paise.(udfd_money.(debits, "Depreciation"))
            paise -> paise
          end

        amortisation =
          money_to_paise.(
            get2.(debits, :depreciation_and_amortisation) ||
              get2.(debits, :depreciation_and_amortization)
          )

        tax_paid = money_to_paise.(get2.(debits, :tax_paid))
        tax = if tax_paid != 0, do: tax_paid, else: money_to_paise.(get2.(debits, :income_tax_expense))

        total_income = sales + rental + other_income
        total_expenses = cogs + salary + other_exp
        pbdita = total_income - total_expenses
        pbt = pbdita - interest - depreciation - amortisation
        pat = pbt - tax
        cash_profits = pat + depreciation + amortisation

        rows = [
          ["Sales", fmt_paise.(sales)],
          ["Rental Income", fmt_paise.(rental)],
          ["Other Income", fmt_paise.(other_income)],
          ["Total Income", fmt_paise.(total_income)],
          ["Cost of Goods sold", fmt_paise.(cogs)],
          ["Salary to promoter/partner/director", fmt_paise.(salary)],
          ["Other Expenses", fmt_paise.(other_exp)],
          ["Total Expenses", fmt_paise.(total_expenses)],
          ["PBDITA", fmt_paise.(pbdita)],
          ["Interest", fmt_paise.(interest)],
          ["Depreciation", fmt_paise.(depreciation)],
          ["Amortisation", fmt_paise.(amortisation)],
          ["PBT", fmt_paise.(pbt)],
          ["Tax", fmt_paise.(tax)],
          ["PAT", fmt_paise.(pat)],
          ["Cash Profits", fmt_paise.(cash_profits)]
        ]

        [
          "table",
          [
            "P&L Validation (CAM)",
            [["Field", "Value"] | rows]
          ]
        ]
      end
    end

    pnl_panel = fn intro, form, account, opts ->
      [
        "multi",
        [
          ["text", intro],
          form,
          pnl_validation_table.(account, opts)
        ]
      ]
    end

    # Company Profit & Loss Tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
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

        itr_records =
          financial_info
          |> Map.get(:company_itr_and_financials) ||
            Map.get(financial_info, "company_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_tabs =
        itr_records
        |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id")
          period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

          account =
            Map.get(itr, :company_profit_and_loss_account) ||
              Map.get(itr, "company_profit_and_loss_account")

            form_action = if account in [nil, %{}], do: :new, else: :edit

            profit_loss_form =
              [
                "action_form",
                [
                        target_module: DashWeb.Company.CompanyProfitAndLossAccountLive.FormComponent,
                        inner_id: "company-profit-loss-" <> to_string(itr_id),
                        layout_key: "company_profit_and_loss_accounts",
                  action: form_action,
                  module_assigns:
                    if form_action == :edit do
                      %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_itr_and_financials_id: itr_id,
                        company_itr_and_financial_year: period,
                        company_profit_and_loss_account: account
                        }
                    else
                        %{
                            application_id: app_id,
                            company_id: company_id,
                            company_name: company_name,
                            company_financial_info_id: financial_info_id,
                            company_itr_and_financials_id: itr_id,
                            company_itr_and_financial_year: period
                          }
                    end
                ]
              ]

            [
              "itr-" <> to_string(itr_id),
              ["text", period],
              [
                "tabs",
                [
                  [
                    "profit-loss-" <> to_string(itr_id),
                    ["text", "Profit and Loss"],
                    pnl_panel.(
                      "Track profitability metrics for each filing period.",
                      profit_loss_form,
                      account,
                      credits_key: :company_credits,
                      debits_key: :company_debits,
                      rental_native: :other_operating_revenue_income,
                      salary_native: :director_remuneration
                    )
                  ]
                ]
              ]
            ]
          end)

        if financial_info_id in [nil, ""] or itr_tabs == [] do
          []
        else
          [
            "company-" <> to_string(company_id || :new),
            ["text", company_name],
            ["tabs", itr_tabs]
          ]
          end
        end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-companies-profit-loss",
            ["text", "No Profit and Loss Data"],
            ["text", "Create company ITR records before capturing profit and loss information."]
          ]]

        tabs ->
          tabs
      end

    # Sole Proprietorship Profit & Loss Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_entries =
          financial_info
          |> Map.get(:sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_tabs =
          itr_entries
          |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

          financial_year =
            Map.get(itr, :financial_year) ||
              Map.get(itr, "financial_year") ||
              Map.get(itr, :assessment_year) ||
                Map.get(itr, "assessment_year") ||
                "Period"

          account_data =
            itr
            |> Map.get(:sole_proprietorship_profit_and_loss_account) ||
              Map.get(itr, "sole_proprietorship_profit_and_loss_account")

            form_action = if account_data in [nil, %{}], do: :new, else: :edit

            profit_loss_form =
              [
                "action_form",
                [
                    target_module: DashWeb.SoleProprietorship.SoleProprietorshipProfitAndLossAccountLive.FormComponent,
                    inner_id: "profit-loss-" <> to_string(itr_id),
                    layout_key: "sole_proprietorship_profit_and_loss_accounts",
                  action: form_action,
                  module_assigns:
                    if form_action == :edit do
                      %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_financial_info_id: financial_info_id,
                      sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                        sole_proprietorship_itr_and_financial_year: financial_year,
                        sole_proprietorship_profit_and_loss_account: account_data
                      }
                    else
                    %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_financial_info_id: financial_info_id,
                        sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                        sole_proprietorship_itr_and_financial_year: financial_year
                      }
                    end
                ]
              ]

            [
              "itr-" <> to_string(itr_id),
              ["text", financial_year],
              [
                "tabs",
                [
          [
            "profit-loss-" <> to_string(itr_id),
            ["text", "Profit and Loss"],
            pnl_panel.(
              "Review revenue, profit, and margin values for this filing year.",
              profit_loss_form,
              account_data,
              credits_key: :sole_proprietorship_credits,
              debits_key: :sole_proprietorship_debits
            )
          ]
              ]
            ]
          ]
        end)

        if financial_info_id in [nil, ""] or itr_tabs == [] do
          []
        else
          [
            "sole-prop-" <> to_string(sp_id),
            ["text", sp_name],
            ["tabs", itr_tabs]
          ]
        end
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-sole-props-profit-loss",
            ["text", "No Profit & Loss Accounts"],
            ["text", "Add ITR and financial information before recording profit and loss accounts."]
          ]]

        data ->
          data
      end

    # Partnership firm profit & loss tabs (nested under itr_and_financials)
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id")
        pf_name = Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"

        financial_info =
          Map.get(pf, :partnership_firm_financial_info) ||
            Map.get(pf, "partnership_firm_financial_info") ||
            %{}

        financial_info_id = Map.get(financial_info, :id) || Map.get(financial_info, "id")

        itr_records =
          financial_info
          |> Map.get(:partnership_firm_itr_and_financials) ||
            Map.get(financial_info, "partnership_firm_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_records
        |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id")
          period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

          profit_loss =
            Map.get(itr, :partnership_firm_profit_and_loss_accounts) ||
              Map.get(itr, "partnership_firm_profit_and_loss_accounts")

          form_action = if profit_loss in [nil, %{}], do: :new, else: :edit

          profit_loss_form =
            [
              "action_form",
              [
                target_module: DashWeb.PartnershipFirm.PartnershipFirmProfitAndLossAccountLive.FormComponent,
                inner_id: "partnership-firm-profit-loss-" <> to_string(itr_id),
                layout_key: "partnership_firm_profit_and_loss_accounts",
                action: form_action,
                module_assigns:
                  if form_action == :edit do
                    %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id,
                      partnership_firm_itr_and_financial_id: itr_id,
                      partnership_firm_itr_and_financial_year: period,
                      partnership_firm_profit_and_loss_accounts: profit_loss
                    }
                  else
                    %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id,
                      partnership_firm_itr_and_financial_id: itr_id,
                      partnership_firm_itr_and_financial_year: period
                    }
                  end
              ]
            ]

          [
            "partnership-firm-profit-loss-" <> to_string(itr_id),
            ["text", "#{pf_name} - #{period}"],
            pnl_panel.(
              "Record revenue, expenses, and net profit for the selected period.",
              profit_loss_form,
              profit_loss,
              credits_key: :partnership_firm_credits,
              debits_key: :partnership_firm_debits,
              salary_native: :director_remuneration
            )
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-profit-loss",
            ["text", "No Profit & Loss Accounts"],
            ["text", "Add ITR and financial information before recording profit and loss accounts."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-profit-loss-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-profit-loss-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-profit-loss-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    # Always show - no Assessment Program* gate.
    [["unified-profit-loss", ["text", "Profit & Loss"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_profit_loss_action_encoded = unified_profit_loss_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Balance Sheet Action
unified_balance_sheet_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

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
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    get2 = fn rec, k ->
      Map.get(rec, k) || Map.get(rec, to_string(k))
    end

    money_to_paise = fn value ->
      case value do
        %Money{amount: amount} when is_integer(amount) -> amount
        %{amount: amount} when is_integer(amount) -> amount
        %{"amount" => amount} when is_integer(amount) -> amount
        nil -> 0
        v when is_integer(v) -> v * 100
        v when is_float(v) -> round(v * 100)
        v when is_binary(v) ->
          case Float.parse(String.trim(v)) do
            {n, _} -> round(n * 100)
            :error -> 0
          end

        _ ->
          0
      end
    end

    fmt_paise = fn paise -> format_money.(%Money{amount: paise, currency: :INR}) end

    udfd_money = fn rec, name ->
      udfd = get2.(rec, :udfd) || %{}
      Map.get(udfd, name)
    end

    bs_validation_table = fn sheet, opts ->
      equity_key = Keyword.fetch!(opts, :equity_key)
      current_liabilities_key = Keyword.fetch!(opts, :current_liabilities_key)
      non_current_liabilities_key = Keyword.fetch!(opts, :non_current_liabilities_key)
      non_current_asset_key = Keyword.fetch!(opts, :non_current_asset_key)
      current_asset_key = Keyword.fetch!(opts, :current_asset_key)
      reserves_field = Keyword.fetch!(opts, :reserves_field)
      st_debt_field = Keyword.fetch!(opts, :st_debt_field)
      lt_provisions_field = Keyword.fetch!(opts, :lt_provisions_field)
      include_dta? = Keyword.fetch!(opts, :include_dta)
      include_oca? = Keyword.fetch!(opts, :include_oca)

      if sheet in [nil, %{}] do
        ["text", "Save Balance Sheet to see validation totals."]
      else
        equity = get2.(sheet, equity_key) || %{}
        cl = get2.(sheet, current_liabilities_key) || %{}
        ncl = get2.(sheet, non_current_liabilities_key) || %{}
        nca = get2.(sheet, non_current_asset_key) || %{}
        ca = get2.(sheet, current_asset_key) || %{}

        share_capital = money_to_paise.(get2.(equity, :share_capital))
        reserves = money_to_paise.(get2.(equity, reserves_field))
        tnw_computed = share_capital + reserves

        tnw_udf = money_to_paise.(udfd_money.(sheet, "Tangible Net Worth"))
        tnw = if tnw_udf != 0, do: tnw_udf, else: tnw_computed

        st_debt = money_to_paise.(get2.(cl, st_debt_field))
        lt_debt = money_to_paise.(get2.(ncl, :long_term_borrowings))
        total_debt = st_debt + lt_debt

        sundry_creditors = money_to_paise.(get2.(cl, :trade_payables))
        prov_st = money_to_paise.(get2.(cl, :short_term_provision))
        prov_lt = money_to_paise.(get2.(ncl, lt_provisions_field))
        provisions = prov_st + prov_lt
        tcl_cam = sundry_creditors + provisions
        total_liabilities = tcl_cam + total_debt + tnw

        nfa = money_to_paise.(get2.(nca, :tangible_fixed_assets))
        investments = money_to_paise.(get2.(nca, :non_current_investments))

        dta =
          if include_dta? do
            money_to_paise.(get2.(nca, :tax_assets))
          else
            0
          end

        intangible = money_to_paise.(get2.(nca, :intangible_assets))
        loans_advances = money_to_paise.(get2.(nca, :long_term_loans_and_advances))
        debtors = money_to_paise.(get2.(ca, :trade_receivables))
        inventory = money_to_paise.(get2.(ca, :inventory))
        cash = money_to_paise.(get2.(ca, :cash_and_cash_equivalents))

        oca =
          if include_oca? do
            money_to_paise.(get2.(ca, :other_current_assets))
          else
            0
          end

        tca = loans_advances + debtors + inventory + cash + oca
        total_assets = nfa + investments + dta + intangible + tca
        debt_repayment = money_to_paise.(udfd_money.(sheet, "Debt Repayment during the year"))

        rows = [
          ["Total Liabilities", fmt_paise.(total_liabilities)],
          ["Equity Share Capital", fmt_paise.(share_capital)],
          ["Reserves (Excl. revaluation reserves)", fmt_paise.(reserves)],
          ["Tangible Networth", fmt_paise.(tnw)],
          ["Short Term Debt", fmt_paise.(st_debt)],
          ["Long Term Debt", fmt_paise.(lt_debt)],
          ["Total Debt", fmt_paise.(total_debt)],
          ["Sundry Creditors", fmt_paise.(sundry_creditors)],
          ["Provisions (long+short term)", fmt_paise.(provisions)],
          ["Total Current Liabilities", fmt_paise.(tcl_cam)],
          ["Total Assets", fmt_paise.(total_assets)],
          ["Net Fixed Assets", fmt_paise.(nfa)],
          ["Investments", fmt_paise.(investments)],
          ["Deferred Tax assets", fmt_paise.(dta)],
          ["Intangible Assets", fmt_paise.(intangible)],
          ["Loans & Advances (short+long term)", fmt_paise.(loans_advances)],
          ["Sundry Debtors", fmt_paise.(debtors)],
          ["Inventories", fmt_paise.(inventory)],
          ["Cash & Bank balances", fmt_paise.(cash)],
          ["Other Current Assets", fmt_paise.(oca)],
          ["Total Current Assets", fmt_paise.(tca)],
          ["Debt Repayment during the year", fmt_paise.(debt_repayment)]
        ]

        [
          "table",
          [
            "Balance Sheet Validation (CAM)",
            [["Field", "Value"] | rows]
          ]
        ]
      end
    end

    bs_panel = fn intro, form, sheet, opts ->
      [
        "multi",
        [
          ["text", intro],
          form,
          bs_validation_table.(sheet, opts)
        ]
      ]
    end

    company_bs_opts = [
      equity_key: :company_equity,
      current_liabilities_key: :company_current_liabilities,
      non_current_liabilities_key: :company_non_current_liabilities,
      non_current_asset_key: :company_non_current_asset,
      current_asset_key: :company_current_asset,
      reserves_field: :other_reserves_excluding_provisions,
      st_debt_field: :short_term_debt,
      lt_provisions_field: :long_term_proivisions,
      include_dta: true,
      include_oca: true
    ]

    sole_prop_bs_opts = [
      equity_key: :sole_proprietorship_equity,
      current_liabilities_key: :sole_proprietorship_current_liabilities,
      non_current_liabilities_key: :sole_proprietorship_non_current_liabilities,
      non_current_asset_key: :sole_proprietorship_non_current_asset,
      current_asset_key: :sole_proprietorship_current_asset,
      reserves_field: :reserves_and_surplus,
      st_debt_field: :short_term_debt,
      lt_provisions_field: :long_term_proivisions,
      include_dta: true,
      include_oca: true
    ]

    partnership_bs_opts = [
      equity_key: :partnership_firm_equity,
      current_liabilities_key: :partnership_firm_current_liabilities,
      non_current_liabilities_key: :partnership_firm_non_current_liabilities,
      non_current_asset_key: :partnership_firm_non_current_asset,
      current_asset_key: :partnership_firm_current_asset,
      reserves_field: :reserves_and_surplus,
      st_debt_field: :short_term_borrowings,
      lt_provisions_field: :long_term_provisions,
      include_dta: false,
      include_oca: false
    ]

    # Company Balance Sheet Tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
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

        itr_records =
          financial_info
          |> Map.get(:company_itr_and_financials) ||
            Map.get(financial_info, "company_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_tabs =
          itr_records
          |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id")
          period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

          balance_sheet =
            Map.get(itr, :company_balance_sheet) ||
              Map.get(itr, "company_balance_sheet")

            form_action = if balance_sheet in [nil, %{}], do: :new, else: :edit

            balance_sheet_form =
              [
                "action_form",
                [
                      target_module: DashWeb.Company.CompanyBalanceSheetLive.FormComponent,
                      inner_id: "company-balance-sheet-" <> to_string(itr_id),
                      layout_key: "company_balance_sheet",
                  action: form_action,
                  module_assigns:
                    if form_action == :edit do
                      %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        company_financial_info_id: financial_info_id,
                        company_itr_and_financials_id: itr_id,
                        company_itr_and_financial_year: period,
                        company_balance_sheet: balance_sheet
                      }
                    else
                      %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_itr_and_financials_id: itr_id,
                          company_itr_and_financial_year: period
                        }
                    end
                ]
              ]

            [
              "itr-" <> to_string(itr_id),
              ["text", period],
              [
                "tabs",
                [
                  [
                    "balance-sheet-" <> to_string(itr_id),
                    ["text", "Balance Sheet"],
                    bs_panel.(
                      "Summarise assets, liabilities, and reviewer comments for the selected period.",
                      balance_sheet_form,
                      balance_sheet,
                      company_bs_opts
                    )
                  ]
                ]
              ]
            ]
          end)

        if financial_info_id in [nil, ""] or itr_tabs == [] do
          []
        else
          [
            "company-" <> to_string(company_id || :new),
            ["text", company_name],
            ["tabs", itr_tabs]
          ]
          end
        end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-companies-balance-sheet",
            ["text", "No Balance Sheet Data"],
            ["text", "Create company ITR records before capturing balance sheet information."]
          ]]

        tabs ->
          tabs
      end

    # Sole Proprietorship Balance Sheet Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_entries =
          financial_info
          |> Map.get(:sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_tabs =
          itr_entries
          |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

            financial_year =
              Map.get(itr, :financial_year) ||
            Map.get(itr, "financial_year") ||
            Map.get(itr, :assessment_year) ||
                Map.get(itr, "assessment_year") ||
                "Period"

          balance_sheet =
            Map.get(itr, :sole_proprietorship_balance_sheet) ||
              Map.get(itr, "sole_proprietorship_balance_sheet")

            form_action = if balance_sheet in [nil, %{}], do: :new, else: :edit

            balance_sheet_form =
              [
                "action_form",
                [
                    target_module: DashWeb.SoleProprietorship.SoleProprietorshipBalanceSheetLive.FormComponent,
                    inner_id: "balance-sheet-" <> to_string(itr_id),
                    layout_key: "sole_proprietorship_balance_sheet",
                  action: form_action,
                  module_assigns:
                    if form_action == :edit do
                      %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                      sole_proprietorship_financial_info_id: financial_info_id,
                      sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                        sole_proprietorship_itr_and_financial_year: financial_year,
                        sole_proprietorship_balance_sheet: balance_sheet
                      }
                    else
                    %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_financial_info_id: financial_info_id,
                        sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                        sole_proprietorship_itr_and_financial_year: financial_year
                      }
                    end
                ]
              ]

            [
              "itr-" <> to_string(itr_id),
              ["text", financial_year],
              [
                "tabs",
                [
          [
            "balance-sheet-" <> to_string(itr_id),
                    ["text", "Balance Sheet"],
            bs_panel.(
              "Summarise assets, liabilities, and comments for the selected period.",
              balance_sheet_form,
              balance_sheet,
              sole_prop_bs_opts
            )
                  ]
              ]
            ]
          ]
        end)

        if financial_info_id in [nil, ""] or itr_tabs == [] do
          []
        else
          [
            "sole-prop-" <> to_string(sp_id),
            ["text", sp_name],
            ["tabs", itr_tabs]
          ]
        end
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-sole-props-balance-sheet",
            ["text", "No Balance Sheet data"],
            ["text", "Add ITR and financial information before recording balance sheet details."]
          ]]

        data ->
          data
      end

    # Partnership firm balance sheet tabs (nested under itr_and_financials)
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id")
        pf_name = Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"

        financial_info =
          Map.get(pf, :partnership_firm_financial_info) ||
            Map.get(pf, "partnership_firm_financial_info") ||
            %{}

        financial_info_id = Map.get(financial_info, :id) || Map.get(financial_info, "id")

        itr_records =
          financial_info
          |> Map.get(:partnership_firm_itr_and_financials) ||
            Map.get(financial_info, "partnership_firm_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_records
        |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id")
          period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

          balance_sheet =
            Map.get(itr, :partnership_firm_balance_sheet) ||
              Map.get(itr, "partnership_firm_balance_sheet")

          form_action = if balance_sheet in [nil, %{}], do: :new, else: :edit

          balance_sheet_form =
            [
              "action_form",
              [
                target_module: DashWeb.PartnershipFirm.PartnershipFirmBalanceSheetLive.FormComponent,
                inner_id: "partnership-firm-balance-sheet-" <> to_string(itr_id),
                layout_key: "partnership_firm_balance_sheet",
                action: form_action,
                module_assigns:
                  if form_action == :edit do
                    %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id,
                      partnership_firm_itr_and_financial_id: itr_id,
                      partnership_firm_itr_and_financial_year: period,
                      partnership_firm_balance_sheet: balance_sheet
                    }
                  else
                    %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id,
                      partnership_firm_itr_and_financial_id: itr_id,
                      partnership_firm_itr_and_financial_year: period
                    }
                  end
              ]
            ]

          [
            "partnership-firm-balance-sheet-" <> to_string(itr_id),
            ["text", "#{pf_name} - #{period}"],
            [
              "tabs",
              [
                [
                  "balance-sheet-" <> to_string(itr_id),
                  ["text", "Balance Sheet"],
                  bs_panel.(
                    "Summarise assets, liabilities, and reviewer comments for the selected period.",
                    balance_sheet_form,
                    balance_sheet,
                    partnership_bs_opts
                  )
                ]
              ]
            ]
          ]
        end)
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-partnership-firms-balance-sheet",
            ["text", "No Balance Sheet Data"],
            ["text", "Create partnership firm ITR records before capturing balance sheet information."]
          ]]

        tabs ->
          tabs
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-balance-sheet-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-balance-sheet-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-balance-sheet-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    # Always show - no Assessment Program* gate.
    [["unified-balance-sheet", ["text", "Balance Sheet"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_balance_sheet_action_encoded = unified_balance_sheet_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Cash Flow Statement Action (Sole Prop Specific, Company has empty tab)
unified_cash_flow_statement_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    app_id = Map.get(application, :id) || Map.get(application, "id")

    # Empty company tabs for this sole prop specific action
    company_tabs = [[
      "no-companies-cash-flow-statement",
      ["text", "No Companies"],
      ["text", "Cash flow statements are not applicable for companies."]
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

    # Sole Proprietorship Cash Flow Statement Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_entries =
          financial_info
          |> Map.get(:sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_tabs =
          itr_entries
          |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

            financial_year =
              Map.get(itr, :financial_year) ||
            Map.get(itr, "financial_year") ||
            Map.get(itr, :assessment_year) ||
                Map.get(itr, "assessment_year") ||
                "Period"

          cash_flow_statement =
            Map.get(itr, :sole_proprietorship_cash_flow_statement) ||
              Map.get(itr, "sole_proprietorship_cash_flow_statement")

            form_action = if cash_flow_statement in [nil, %{}], do: :new, else: :edit

            cash_flow_form =
              [
                "action_form",
                [
                    target_module: DashWeb.SoleProprietorship.SoleProprietorshipCashFlowStatementLive.FormComponent,
                    inner_id: "cash-flow-statement-" <> to_string(itr_id),
                    layout_key: "sole_proprietorship_cash_flow_statement",
                  action: form_action,
                  module_assigns:
                    if form_action == :edit do
                      %{
                      application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                      sole_proprietorship_financial_info_id: financial_info_id,
                      sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                        sole_proprietorship_itr_and_financial_year: financial_year,
                        sole_proprietorship_cash_flow_statement: cash_flow_statement
                    }
                    else
                    %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_financial_info_id: financial_info_id,
                        sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                        sole_proprietorship_itr_and_financial_year: financial_year
                      }
                    end
                ]
              ]

            [
              "itr-" <> to_string(itr_id),
              ["text", financial_year],
              [
                "tabs",
                [
          [
            "cash-flow-statement-" <> to_string(itr_id),
                    ["text", "Cash Flow Statement"],
            [
              "multi",
              [
                ["text", "Review cash flow from operations, investing, and financing activities for the selected period."],
                        cash_flow_form
                      ]
                    ]
                  ]
              ]
            ]
          ]
        end)

        if financial_info_id in [nil, ""] or itr_tabs == [] do
          []
        else
          [
            "sole-prop-" <> to_string(sp_id),
            ["text", sp_name],
            ["tabs", itr_tabs]
          ]
        end
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-sole-props-cash-flow-statement",
            ["text", "No Cash Flow Statement data"],
            ["text", "Add ITR and financial information before recording cash flow statement details."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-cash-flow-statement-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-cash-flow-statement-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ]
    ]

    [["unified-cash-flow-statement", ["text", "Cash Flow Statement"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_cash_flow_statement_action_encoded = unified_cash_flow_statement_action_ast |> Macro.to_string() |> Base.encode64()

unified_assets_action_ast = quote do
  fn application, _user ->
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
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    # Company Assets Tabs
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

        itr_records =
          financial_info
          |> Map.get(:company_itr_and_financials) ||
            Map.get(financial_info, "company_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        Enum.flat_map(itr_records, fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id")
          period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

          assets =
            Map.get(itr, :company_assets) ||
              Map.get(itr, "company_assets") ||
              []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          if financial_info_id in [nil, ""] or itr_id in [nil, ""] do
            []
          else
            table_form =
              [
                "table_form",
                %{
                  title: "Assets",
                  records: assets,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Name", render: fn record ->
                        Map.get(record, :name) || Map.get(record, "name") || "-"
                      end},
                    %{label: "Type", render: fn record ->
                        Map.get(record, :type) || Map.get(record, "type") || "-"
                      end},
                    %{label: "Vintage", render: fn record ->
                        Map.get(record, :vintage) || Map.get(record, "vintage") || "-"
                      end},
                    %{label: "Market Value", render: fn record ->
                        format_money.(Map.get(record, :market_value) || Map.get(record, "market_value"))
                      end},
                    AttachmentHelpers.column("company_assets")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.Company.CompanyAssetsLive.FormComponent,
                      inner_id: "company-assets-" <> to_string(itr_id),
                      layout_key: "company_assets",
                      module_assigns: %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        company_financial_info_id: financial_info_id,
                        company_itr_and_financials_id: itr_id,
                        company_itr_and_financial_year: period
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
                          company_itr_and_financials_id: itr_id,
                          company_itr_and_financial_year: period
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
                          company_itr_and_financials_id: itr_id,
                          company_itr_and_financial_year: period,
                          company_assets: record
                        }
                      }
                    end
                  }
                }
              ]

            [[
              "company-assets-" <> to_string(itr_id),
              ["text", Enum.join([company_name, period, "Assets"], " • ")],
              [
                "multi",
                [
                  ["text", "Catalog current and non-current assets supporting the business."],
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
            "no-companies-assets",
            ["text", "No Assets"],
            ["text", "Create company ITR records before cataloguing assets."]
          ]]

        tabs ->
          tabs
      end

    # Sole Proprietorship Assets Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_entries =
          financial_info
          |> Map.get(:sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        Enum.map(itr_entries, fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

          financial_year = Map.get(itr, :financial_year) ||
            Map.get(itr, "financial_year") ||
            Map.get(itr, :assessment_year) ||
            Map.get(itr, "assessment_year")

          label =
            [
              Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor",
              financial_year,
              "Assets"
            ]
            |> Enum.reject(&(&1 in [nil, ""]))
            |> Enum.join(" - ")

          assets =
            Map.get(itr, :sole_proprietorship_assets) ||
              Map.get(itr, "sole_proprietorship_assets") ||
              []

          records =
            case assets do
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

              format_text = fn value ->
          case value do
            nil -> "-"
                  "" -> "-"
                  other when is_binary(other) -> String.trim(other)
            other -> to_string(other)
          end
        end

          content =
              [
                "multi",
                [
                  [
                    "text",
                  "Record assets including name, vintage, market value, and additional details for the selected period."
                    ],
              [
                "table_form",
                %{
                    title: "Assets",
                    records: records,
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
                            label: "Name",
                      render: fn record ->
                              format_text.(Map.get(record, :name) || Map.get(record, "name"))
                      end
                    },
                    %{
                        label: "Vintage",
                      render: fn record ->
                          purchase_year = Map.get(record, :vintage) || Map.get(record, "vintage")

                          case purchase_year do
                            nil -> "-"
                            "" -> "-"
                            year_str when is_binary(year_str) ->
                              case Integer.parse(String.trim(year_str)) do
                                {year, _} when is_integer(year) and year > 1900 and year <= 2100 ->
                                  current_year = Date.utc_today().year
                                  vintage = current_year - year
                                  if vintage >= 0, do: to_string(vintage) <> " years", else: "-"
                                _ -> "-"
                              end
                            year when is_integer(year) and year > 1900 and year <= 2100 ->
                              current_year = Date.utc_today().year
                              vintage = current_year - year
                              if vintage >= 0, do: to_string(vintage) <> " years", else: "-"
                            _ -> "-"
                          end
                      end
                    },
                    %{
                        label: "Market Value",
                      render: fn record ->
                          format_money.(Map.get(record, :market_value) || Map.get(record, "market_value"))
                      end
                    },
                    %{
                        label: "Asset Type",
                      render: fn record ->
                          format_text.(Map.get(record, :field_1) || Map.get(record, "field_1"))
                      end
                    },
                    %{
                        label: "Description",
                      render: fn record ->
                          format_text.(Map.get(record, :value_1) || Map.get(record, "value_1"))
                      end
                    },
                    Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_assets")
                  ],
                  form: %{
                    action_form: [
                        target_module: DashWeb.SoleProprietorship.SoleProprietorshipAssetsLive.FormComponent,
                        inner_id: "assets-" <> to_string(itr_id),
                        layout_key: "sole_proprietorship_assets",
                      module_assigns: %{
                              sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                              sole_proprietorship_financial_info_id: financial_info_id,
                              sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                              sole_proprietorship_itr_and_financial_year: financial_year
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                                sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                                sole_proprietorship_financial_info_id: financial_info_id,
                                sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                                sole_proprietorship_itr_and_financial_year: financial_year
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
                                sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                                sole_proprietorship_itr_and_financial_year: financial_year,
                            sole_proprietorship_assets: record
                        }
                      }
                    end
                  }
                }
              ]
                  ]
                ]

          [
            "assets-" <> to_string(itr_id),
            ["text", if(label == "", do: "Assets", else: label)],
            content
              ]
            end)
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-assets",
            ["text", "No Assets data"],
            ["text", "Add ITR and financial information before recording assets details."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-assets-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-assets-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ]
    ]

    # Always show - no Assessment Program* gate.
    [["unified-assets", ["text", "Assets"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_assets_action_encoded = unified_assets_action_ast |> Macro.to_string() |> Base.encode64()

unified_liabilities_action_ast = quote do
  fn application, _user ->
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
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    # Company Liabilities Tabs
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

        itr_records =
          financial_info
          |> Map.get(:company_itr_and_financials) ||
            Map.get(financial_info, "company_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        Enum.flat_map(itr_records, fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id")
          period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

          liabilities =
            Map.get(itr, :company_liabilities) ||
              Map.get(itr, "company_liabilities") ||
              []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          if financial_info_id in [nil, ""] or itr_id in [nil, ""] do
            []
          else
            table_form =
              [
                "table_form",
                %{
                  title: "Liabilities",
                  records: liabilities,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Name", render: fn record ->
                        Map.get(record, :name) || Map.get(record, "name") || "-"
                      end},
                    %{label: "Type", render: fn record ->
                        Map.get(record, :type) || Map.get(record, "type") || "-"
                      end},
                    %{label: "Value", render: fn record ->
                        format_money.(Map.get(record, :value) || Map.get(record, "value"))
                      end},
                    AttachmentHelpers.column("company_liabilities")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.Company.CompanyLiabilitiesLive.FormComponent,
                      inner_id: "company-liabilities-" <> to_string(itr_id),
                      layout_key: "company_liabilities",
                      module_assigns: %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        company_financial_info_id: financial_info_id,
                        company_itr_and_financials_id: itr_id,
                        company_itr_and_financial_year: period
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
                          company_itr_and_financials_id: itr_id,
                          company_itr_and_financial_year: period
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
                          company_itr_and_financials_id: itr_id,
                          company_itr_and_financial_year: period,
                          company_liabilities: record
                        }
                      }
                    end
                  }
                }
              ]

            [[
              "company-liabilities-" <> to_string(itr_id),
              ["text", Enum.join([company_name, period, "Liabilities"], " • ")],
              [
                "multi",
                [
                  ["text", "Track statutory and operating liabilities tied to the period."],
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
            "no-companies-liabilities",
            ["text", "No Liabilities"],
            ["text", "Create company ITR records before tracking liabilities."]
          ]]

        tabs ->
          tabs
      end

    # Sole Proprietorship Liabilities Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_entries =
          financial_info
          |> Map.get(:sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

            Enum.map(itr_entries, fn itr ->
              itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

          financial_year = Map.get(itr, :financial_year) ||
                  Map.get(itr, "financial_year") ||
            Map.get(itr, :assessment_year) ||
            Map.get(itr, "assessment_year")

          label =
            [
              Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor",
              financial_year,
              "Liabilities"
            ]
            |> Enum.reject(&(&1 in [nil, ""]))
            |> Enum.join(" - ")

          liabilities =
            Map.get(itr, :sole_proprietorship_liabilities) ||
              Map.get(itr, "sole_proprietorship_liabilities") ||
              []

              records =
            case liabilities do
                  nil -> []
                  list when is_list(list) -> list
                  %{} = record -> [record]
                  _ -> []
              end

              format_text = fn value ->
                case value do
                  nil -> "-"
                  "" -> "-"
                  other when is_binary(other) -> String.trim(other)
                  other -> to_string(other)
                end
              end

          content =
                [
                  "multi",
                  [
                    [
                      "text",
                  "Record liabilities including name and additional details for the selected period."
                    ],
                    [
                      "table_form",
                      %{
                    title: "Liabilities",
                        records: records,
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
                            label: "Name",
                            render: fn record ->
                              format_text.(Map.get(record, :name) || Map.get(record, "name"))
                            end
                          },
                          %{
                              label: "Type",
                              render: fn record ->
                                format_text.(Map.get(record, :type) || Map.get(record, "type"))
                                  end
                                },
                                %{
                              label: "Value",
                                  render: fn record ->
                                format_text.(Map.get(record, :value) || Map.get(record, "value"))
                                  end
                                },
                        Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_prop_liabilities_ast")
                        ],
                        form: %{
                          action_form: [
                        target_module: DashWeb.SoleProprietorship.SoleProprietorshipLiabilitiesLive.FormComponent,
                        inner_id: "liabilities-" <> to_string(itr_id),
                        layout_key: "sole_proprietorship_liabilities",
                            module_assigns: %{
                              sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                              sole_proprietorship_financial_info_id: financial_info_id,
                              sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                              sole_proprietorship_itr_and_financial_year: financial_year
                            }
                          ],
                          on_new: fn _ctx ->
                            %{
                              action: :new,
                              module_assigns: %{
                                sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                                sole_proprietorship_financial_info_id: financial_info_id,
                                sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                                sole_proprietorship_itr_and_financial_year: financial_year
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
                                sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                                sole_proprietorship_itr_and_financial_year: financial_year,
                            sole_proprietorship_liabilities: record
                              }
                            }
                          end
                        }
                      }
                    ]
                  ]
                ]

          [
            "liabilities-" <> to_string(itr_id),
            ["text", if(label == "", do: "Liabilities", else: label)],
            content
              ]
            end)
        end)
      |> case do
        [] ->
          [[
            "no-sole-props-liabilities",
            ["text", "No Liabilities data"],
            ["text", "Add ITR and financial information before recording liabilities details."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-liabilities-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-liabilities-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ]
    ]

    # Always show - no Assessment Program* gate.
    [["unified-liabilities", ["text", "Liabilities"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_liabilities_action_encoded = unified_liabilities_action_ast |> Macro.to_string() |> Base.encode64()

sole_prop_other_income_and_expenses_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    sole_props =
      application
      |> then(fn app ->
        Map.get(app, :sole_proprietorships) ||
          Map.get(app, "sole_proprietorships") ||
          []
      end)
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    sole_prop_other_income_and_expenses_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:income_document_type],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Month 1 Revenue*", "Month 2 Revenue*", "Month 3 Revenue*"]

        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

            _ ->
              acc
          end
        end)
      end)
      |> then(fn cs ->
        sole_proprietorship_personal_expenses =
          Ecto.Changeset.get_field(cs, :sole_proprietorship_personal_expenses) || %{}

        personal_expenses_fields = [
          :house_rent_per_month,
          :children_education_per_month,
          :medical_cost_per_month,
          :other_personal_expense_per_month
        ]

        Enum.reduce(personal_expenses_fields, cs, fn field_name, acc ->
          case Map.fetch(sole_proprietorship_personal_expenses, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(
                acc,
                :sole_proprietorship_personal_expenses,
                "#{field_name} is required"
              )
              |> then(fn next_cs ->
                udfd = Ecto.Changeset.get_field(next_cs, :udfd) || %{}
                udf_required_fields = [
                  "Chit fund*",
                  "Electricity*",
                  "Groceries*",
                  "Health Insurance*",
                  "Life Insurance*"
                ]

                Enum.reduce(udf_required_fields, next_cs, fn field, udf_acc ->
                  case Map.fetch(udfd, field) do
                    {:ok, value} when value in [nil, "", []] ->
                      Ecto.Changeset.add_error(udf_acc, :udfd, "#{field} is required")

                    _ ->
                      udf_acc
                  end
                end)
              end)

            _ ->
              acc
          end
        end)
      end)
    end


    tabs =
      sole_props
      |> Enum.map(fn sp ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        tab_label =
          Map.get(sp, :name) ||
            Map.get(sp, "name") ||
            "Sole Proprietor"

        tab_id =
          Map.get(sp, :id) ||
            Map.get(sp, "id") ||
            to_string(System.unique_integer([:positive]))

        cond do
          is_nil(financial_info_id) ->
            [
              "other-income-" <> to_string(tab_id),
                ["text", tab_label],
                [
                  "multi",
                  [
                    [
                      "text",
                    "Set up financial information before adding other income or expense records."
                  ]
                ]
              ]
            ]

          true ->
              # Fetch all other_income_and_expenses records across all businesses for calculations
              all_other_income_records =
                financial_info
                |> Map.get(:sole_proprietorship_other_income_and_expenses) ||
                  Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
                  []
              |> case do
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

            format_percent = fn value ->
              cond do
                value in [nil, ""] -> "-"
                is_number(value) -> :erlang.float_to_binary(value * 1.0, decimals: 2)
                true -> to_string(value)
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

              # Helper function to calculate summary for a single record
              calculate_record_summary = fn record, record_idx ->
                # Get business name for the summary title
                udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
                business_name = Map.get(udfd, "Business Name") ||
                  Map.get(udfd, "Business Name") ||
                  Map.get(record, :business_name) ||
                  Map.get(record, "business_name") ||
                  "Business"

                # Get Month 1, Month 2, and Month 3 Revenue (UDF fields)
                month1_revenue = Map.get(udfd, "Month 1 Revenue*") ||
                  Map.get(udfd, "Month 1 Revenue*") ||
                  Map.get(record, :month_1_revenue) ||
                  Map.get(record, "month_1_revenue") ||
                  Map.get(record, :month1_revenue) ||
                  Map.get(record, "month1_revenue")

                month2_revenue = Map.get(udfd, "Month 2 Revenue*") ||
                  Map.get(record, :month_2_revenue) ||
                  Map.get(record, "month_2_revenue") ||
                  Map.get(record, :month2_revenue) ||
                  Map.get(record, "month2_revenue")

                month3_revenue = Map.get(udfd, "Month 3 Revenue*") ||
                  Map.get(record, :month_3_revenue) ||
                  Map.get(record, "month_3_revenue") ||
                  Map.get(record, :month3_revenue) ||
                  Map.get(record, "month3_revenue")

                # Helper function to extract amount from various formats (keeps in rupees)
                extract_amount = fn value ->
                  case value do
                    %Money{} = money ->
                      # Convert from paise to rupees
                      div(money.amount, 100)
                    %{amount: amount} = map ->
                      case Map.get(map, :currency) do
                        :INR -> div(amount, 100)  # Convert paise to rupees
                        _ -> amount  # Assume rupees
                      end
                    amount when is_integer(amount) -> amount  # Keep as rupees
                    amount when is_float(amount) -> trunc(amount)  # Keep as rupees
                    amount when is_binary(amount) ->
                      # Parse string values - keep as rupees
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

                # Extract amounts (all in rupees)
                amount1 = extract_amount.(month1_revenue)
                amount2 = extract_amount.(month2_revenue)
                amount3 = extract_amount.(month3_revenue)

                # Calculate Average Net Monthly Revenue = average of Month 1, 2, 3 Revenue (always divide by 3)
                total = amount1 + amount2 + amount3
                average_amount_rupees = div(total, 3)

                average_net_monthly_revenue_money = case average_amount_rupees do
                  0 -> nil
                  _ ->
                    # Convert rupees to paise for Money struct
                    %Money{amount: average_amount_rupees * 100, currency: :INR}
                end

                # Calculate Operating Expenses = sum of Monthly expense amount 1, 2, 3 (UDC fields, in rupees)
                extract_expense_amount = fn field_name ->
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

                expense1 = extract_expense_amount.("Monthly Expense Amount 1")
                expense2 = extract_expense_amount.("Monthly Expense Amount 2")
                expense3 = extract_expense_amount.("Monthly Expense Amount 3")

                # Sum expenses (in rupees), convert to paise for Money struct
                total_expenses_rupees = expense1 + expense2 + expense3
                operating_expenses_money = case total_expenses_rupees do
                  0 -> nil
                  _ -> %Money{amount: total_expenses_rupees * 100, currency: :INR}
                end

                # Calculate Net Monthly Income (before factoring) = Average Net Monthly Revenue - Operating Expenses
                # Work in rupees, then convert to paise for Money struct
                net_monthly_income_before_factoring_money =
                  case {average_net_monthly_revenue_money, operating_expenses_money} do
                    {nil, _} -> nil
                    {_, nil} -> average_net_monthly_revenue_money
                    {%Money{amount: avg_amount_paise}, %Money{amount: exp_amount_paise}} ->
                      # Convert to rupees for calculation
                      avg_amount_rupees = div(avg_amount_paise, 100)
                      exp_amount_rupees = div(exp_amount_paise, 100)
                      net_amount_rupees = avg_amount_rupees - exp_amount_rupees
                      # Convert back to paise for Money struct
                      %Money{amount: net_amount_rupees * 100, currency: :INR}
                  end

                {business_name, average_net_monthly_revenue_money, operating_expenses_money, net_monthly_income_before_factoring_money}
              end


              # Calculate Personal Liabilities Validation values
              # Get all sole proprietorships to count applicants and co-applicants
              all_sole_props = Map.get(application, :sole_proprietorships, []) || []

              # Count applicants and co-applicants
              applicant_count = Enum.count(all_sole_props, fn sp ->
                applicant_type = Map.get(sp, :applicant_type, "") || Map.get(sp, "applicant_type", "")
                applicant_type == "Applicant"
              end)

              co_applicant_count = Enum.count(all_sole_props, fn sp ->
                applicant_type = Map.get(sp, :applicant_type, "") || Map.get(sp, "applicant_type", "")
                applicant_type == "Co-Applicant"
              end)

              # Get dependents from ALL sole proprietorships (all applicants and co-applicants)
              dependent_info_entries = all_sole_props
                |> Enum.flat_map(fn sp_entry ->
                  deps = Map.get(sp_entry, :sole_proprietorship_dependent_info, []) ||
                    Map.get(sp_entry, "sole_proprietorship_dependent_info", []) ||
                    []
                  case deps do
                    list when is_list(list) -> list
                    %{} = record -> [record]
                    _ -> []
                  end
                end)

              # Children Education: Count is_student = true, multiply by 500
              children_education_count = Enum.count(dependent_info_entries, fn dep ->
                is_student = Map.get(dep, :is_student, false) || Map.get(dep, "is_student", false)
                is_student == true
              end)
              children_education_amount = children_education_count * 500

              # Medical: Count dependents over 60 years old, multiply by 500
              medical_count = Enum.count(dependent_info_entries, fn dep ->
                age_in_years = Map.get(dep, :age_in_years) || Map.get(dep, "age_in_years")
                case age_in_years do
                  age when is_integer(age) -> age > 60
                  age when is_binary(age) ->
                    case Integer.parse(String.trim(age)) do
                      {int_age, _} -> int_age > 60
                      _ -> false
                    end
                  _ -> false
                end
              end)
              medical_amount = medical_count * 500

              # Essentials: Count total (applicants + co-applicants + dependents), multiply by lifestyle category multiplier
              total_people_count = applicant_count + co_applicant_count + length(dependent_info_entries)

              # Get lifestyle category from sp UDF
              sp_udf = Map.get(sp, :udfd) || Map.get(sp, "udfd") || %{}
              lifestyle_category = Map.get(sp_udf, "Lifestyle Category", "") || ""

              essentials_multiplier = case String.downcase(String.trim(lifestyle_category)) do
                "essential" -> 700
                "comfort" -> 1000
                "luxury" -> 1500
                _ -> 700  # Default to Essential if not specified
              end
              essentials_amount = total_people_count * essentials_multiplier

              # Create Personal Liabilities Validation table
              personal_liabilities_table = [
                [
                  "text",
                  "Minimum Required Expenses"
                ],
                [
                  "list",
                  ["Personal Expenses Validation", [
                    [
                      ["text", "Children Education"],
                      ["text", format_money.(%Money{amount: children_education_amount * 100, currency: :INR})]
                    ],
                    [
                      ["text", "Medical"],
                      ["text", format_money.(%Money{amount: medical_amount * 100, currency: :INR})]
                    ],
                    [
                      ["text", "Essentials"],
                      ["text", format_money.(%Money{amount: essentials_amount * 100, currency: :INR})]
                    ]
                  ]]
                ]
              ]

              # Generate summary sections for each record
              summary_sections = all_other_income_records
                |> Enum.with_index()
                |> Enum.map(fn {record, record_idx} ->
                  {business_name, avg_revenue, operating_expenses, net_income} = calculate_record_summary.(record, record_idx)

                  [
                    "list",
                    ["Income Summary - #{format_text.(business_name)}", [
                      [
                        ["text", "Average Net Monthly Revenue"],
                        ["text", case avg_revenue do
                          %Money{} = money -> format_money.(money)
                          nil -> "-"
                          _ -> "-"
                        end]
                      ],
                      [
                        ["text", "Operating Expenses"],
                        ["text", case operating_expenses do
                          %Money{} = money -> format_money.(money)
                          nil -> "-"
                          _ -> "-"
                        end]
                      ],
                      [
                        ["text", "Net Monthly Income (before factoring)"],
                        ["text", case net_income do
                          %Money{} = money -> format_money.(money)
                          nil -> "-"
                          _ -> "-"
                        end]
                      ]
                    ]]
                  ]
                end)

            assoc_udf_schemas = %{
              "sole_proprietorship_business_expenses" => Map.get(application.product.application_requirements.udf || %{}, "sole_proprietorship_business_expenses", []),
              "sole_proprietorship_personal_expenses" => Map.get(application.product.application_requirements.udf || %{}, "sole_proprietorship_personal_expenses", [])
            }
            [
              "other-income-" <> to_string(tab_id),
              ["text", tab_label],
                [
                  "multi",
                  [
                    [
                      "text",
                    "Capture supplemental income streams and expense margins for this proprietor."
                    ],
                  ] ++ personal_liabilities_table ++ summary_sections ++ [
                    [
                      "table_form",
                      %{
                      title: "Other Income & Expenses",
                        records: all_other_income_records,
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
                          %{
                            label: "Business Name",
                            render: fn record ->
                              # Get business name from UDF field
                              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
                              business_name = Map.get(udfd, "Business Name") ||
                                Map.get(udfd, "Business Name") ||
                                Map.get(record, :business_name) ||
                                Map.get(record, "business_name") ||
                                "-"
                              format_text.(business_name)
                            end
                          },
                          %{
                            label: "Document Type",
                            render: fn record ->
                              format_text.(Map.get(record, :income_document_type) ||
                                Map.get(record, "income_document_type"))
                            end
                          },
                          %{
                            label: "Net Monthly Revenue",
                            render: fn record ->
                              # Get Month 1, Month 2, and Month 3 Revenue
                              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

                              # Try multiple field name variations
                              month1_revenue = Map.get(udfd, "Month 1 Revenue*") ||
                                Map.get(record, :month_1_revenue) ||
                                Map.get(record, "month_1_revenue") ||
                                Map.get(record, :month1_revenue) ||
                                Map.get(record, "month1_revenue")

                              month2_revenue = Map.get(udfd, "Month 2 Revenue*") ||
                                Map.get(record, :month_2_revenue) ||
                                Map.get(record, "month_2_revenue") ||
                                Map.get(record, :month2_revenue) ||
                                Map.get(record, "month2_revenue")

                              month3_revenue = Map.get(udfd, "Month 3 Revenue*") ||
                                Map.get(record, :month_3_revenue) ||
                                Map.get(record, "month_3_revenue") ||
                                Map.get(record, :month3_revenue) ||
                                Map.get(record, "month3_revenue")

                              # Helper function to extract amount from various formats (keeps in rupees)
                              extract_amount = fn value ->
                                case value do
                                  %Money{} = money ->
                                    # Convert from paise to rupees
                                    div(money.amount, 100)
                                  %{amount: amount} = map ->
                                    case Map.get(map, :currency) do
                                      :INR -> div(amount, 100)  # Convert paise to rupees
                                      _ -> amount  # Assume rupees
                                    end
                                  amount when is_integer(amount) -> amount  # Keep as rupees
                                  amount when is_float(amount) -> trunc(amount)  # Keep as rupees
                                  amount when is_binary(amount) ->
                                    # Parse string values - keep as rupees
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

                              # Extract amounts (all in rupees)
                              amount1 = extract_amount.(month1_revenue)
                              amount2 = extract_amount.(month2_revenue)
                              amount3 = extract_amount.(month3_revenue)

                              # Sum the three months (all in rupees)
                              total_amount_rupees = amount1 + amount2 + amount3

                              case total_amount_rupees do
                                0 -> "-"
                                _ ->
                                  # Convert rupees to paise for Money struct
                                  format_money.(%Money{amount: total_amount_rupees * 100, currency: :INR})
                              end
                            end
                          },
                          Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_other_income_and_expenses")
                        ],
                        form: %{
                          action_form: [
                          target_module: DashWeb.SoleProprietorship.SoleProprietorshipOtherIncomeAndExpensesLive.FormComponent,
                          inner_id: "other-income-form-" <> to_string(tab_id),
                          layout_key: "sole_proprietorship_other_income_and_expenses",
                            module_assigns: %{
                            sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: tab_label,
                            sole_proprietorship_financial_info_id: financial_info_id,
                            assoc_udf_schemas: assoc_udf_schemas,
                            udv: sole_prop_other_income_and_expenses_udv
                            }
                          ],
                          on_new: fn _ctx ->
                            %{
                              action: :new,
                              module_assigns: %{
                              sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                              sole_proprietorship_name: tab_label,
                              sole_proprietorship_financial_info_id: financial_info_id,
                              assoc_udf_schemas: assoc_udf_schemas,
                              udv: sole_prop_other_income_and_expenses_udv
                              }
                            }
                          end,
                          on_edit: fn record, _ctx ->
                            %{
                              action: :edit,
                              module_assigns: %{
                              sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                              sole_proprietorship_name: tab_label,
                              sole_proprietorship_financial_info_id: financial_info_id,
                              sole_proprietorship_other_income_and_expenses: record,
                              assoc_udf_schemas: assoc_udf_schemas,
                              udv: sole_prop_other_income_and_expenses_udv
                              }
                            }
                          end
                        }
                      }
                    ]
                  ]
                ]
              ]
          end
        end)
      |> case do
        [] ->
          [[
            "no-other-income",
            ["text", "No Other Income & Expenses"],
            ["text", "Add sole proprietorship financial info before recording other income or expense details."]
          ]]

        data ->
          data
      end

    # Always show - no Assessment Program* / DST gate.
    [
      [
        "sole-prop-other-income",
        ["text", "Other Income & Expenses"],
        ["tabs", tabs]
      ]
    ]
  end
end

sole_prop_other_income_and_expenses_encoded = sole_prop_other_income_and_expenses_ast |> Macro.to_string() |> Base.encode64()

unified_gst_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        number when is_integer(number) or is_float(number) -> to_string(number)
        binary when is_binary(binary) ->
          trimmed = String.trim(binary)
          if trimmed == "", do: "-", else: trimmed
        _ -> "-"
      end
    end

    format_date = fn value ->
      cond do
        match?(%Date{}, value) -> Date.to_iso8601(value)
        match?(%NaiveDateTime{}, value) -> NaiveDateTime.to_string(value)
        is_binary(value) ->
          trimmed = String.trim(value)
          if trimmed == "", do: "-", else: trimmed
        true -> "-"
      end
    end

    format_period = fn from_value, to_value ->
      from_text = format_date.(from_value)
      to_text = format_date.(to_value)

      cond do
        from_text == "-" and to_text == "-" -> "-"
        from_text == "-" -> to_text
        to_text == "-" -> from_text
        true -> from_text <> " → " <> to_text
      end
    end

    to_list = fn
      nil -> []
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end

    get2 = fn rec, k ->
      Map.get(rec, k) || Map.get(rec, to_string(k))
    end

    money_to_paise = fn value ->
      case value do
        %Money{amount: amount} when is_integer(amount) -> amount
        %{amount: amount} when is_integer(amount) -> amount
        %{"amount" => amount} when is_integer(amount) -> amount
        nil -> 0
        v when is_integer(v) -> v * 100
        v when is_float(v) -> round(v * 100)
        v when is_binary(v) ->
          case Float.parse(String.trim(v)) do
            {n, _} -> round(n * 100)
            :error -> 0
          end

        _ ->
          0
      end
    end

    fmt_paise = fn paise -> format_money.(%Money{amount: paise, currency: :INR}) end

    format_month_year = fn value ->
      case value do
        %Date{year: year, month: month} when month in 1..12 ->
          month_abbr = Enum.at(~w(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec), month - 1)
          month_abbr <> "-" <> String.slice(to_string(year), 2, 2)

        value when is_binary(value) ->
          trimmed = String.trim(value)
          if trimmed == "", do: "-", else: trimmed

        _ ->
          "-"
      end
    end

    monthly_turnover_paise = fn record, analysis_key, turnover_field ->
      analysis = get2.(record, analysis_key) || %{}
      native = money_to_paise.(get2.(analysis, turnover_field))

      if native != 0 do
        native
      else
        udfd = get2.(record, :udfd) || %{}
        money_to_paise.(Map.get(udfd, "Turnover"))
      end
    end

    gst_validation_summary = fn records, opts ->
      analysis_key = Keyword.fetch!(opts, :analysis_key)
      turnover_field = Keyword.fetch!(opts, :turnover_field)

      if records == [] do
        ["text", "Add monthly GST return rows to see turnover validation."]
      else
        total =
          Enum.reduce(records, 0, fn rec, acc ->
            acc + monthly_turnover_paise.(rec, analysis_key, turnover_field)
          end)

        transacting =
          Enum.count(records, fn rec ->
            monthly_turnover_paise.(rec, analysis_key, turnover_field) > 0
          end)

        average = if transacting > 0, do: div(total, transacting), else: 0

        gst_12m_udf =
          records
          |> Enum.find_value(fn rec ->
            analysis = get2.(rec, analysis_key) || %{}
            udfd = get2.(analysis, :udfd) || %{}

            case Map.get(udfd, "GST Turnover 12M") do
              nil -> nil
              v -> money_to_paise.(v)
            end
          end) || 0

        turnover_12m = if gst_12m_udf != 0, do: gst_12m_udf, else: total

        rows = [
          ["Turnover as per GST (Last 12 month)", fmt_paise.(turnover_12m)],
          ["Total (sum of monthly T/O filed)", fmt_paise.(total)],
          ["Average (monthly)", fmt_paise.(average)],
          ["Transacting months (rows with T/O)", to_string(transacting)],
          ["Turnover as per Banking (Last 12m)", "See Banking Analysis tab"]
        ]

        [
          "table",
          [
            "GST Validation (CAM)",
            [["Field", "Value"] | rows]
          ]
        ]
      end
    end

    gst_panel = fn intro, table_form, records, opts ->
      [
        "multi",
        [
          ["text", intro],
          table_form,
          gst_validation_summary.(records, opts)
        ]
      ]
    end

    company_gst_opts = [analysis_key: :company_gst_analysis, turnover_field: :gross_sales]
    sole_prop_gst_opts = [analysis_key: :sole_proprietorship_gst_analysis, turnover_field: :turnover]
    partnership_gst_opts = [analysis_key: :partnership_firm_gst_analysis, turnover_field: :turnover]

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

    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id") || :new
        company_name = Map.get(company, :name) || Map.get(company, "name") || "Company"

        financial_info =
          Map.get(company, :company_financial_info) ||
            Map.get(company, "company_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        gst_info =
          Map.get(financial_info, :company_gst) ||
            Map.get(financial_info, "company_gst") ||
            %{}

        company_gst_id = Map.get(gst_info, :id) || Map.get(gst_info, "id")

        records =
          gst_info
          |> Map.get(:company_gst_returns) ||
            Map.get(gst_info, "company_gst_returns") ||
            []
          |> to_list.()

        table_form =
          [
            "table_form",
            %{
              title: "GST Turnover (CAM)",
              records: records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  Map.get(record, :uuid) ||
                  Map.get(record, "uuid") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{
                  label: "Month - Year",
                  render: fn record ->
                    format_month_year.(
                      Map.get(record, :return_period_from) || Map.get(record, "return_period_from")
                    )
                  end
                },
                %{
                  label: "T/O filed",
                  render: fn record ->
                    monthly_turnover_paise.(record, :company_gst_analysis, :gross_sales)
                    |> fmt_paise.()
                  end
                },
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("company_gst_returns")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.CompanyGSTReturnLive.FormComponent,
                  inner_id: "company-gst-return-" <> to_string(company_id),
                  layout_key: "company_gst_returns",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name,
                    company_financial_info_id: financial_info_id,
                    company_gst_id: company_gst_id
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
                      company_gst_id: company_gst_id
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
                      company_gst_id: company_gst_id,
                      company_gst_return: record
                    }
                  }
                end
              }
            }
          ]

        if financial_info_id in [nil, ""] do
          []
        else
          [
            "company-gst-" <> to_string(company_id),
            ["text", company_name],
            gst_panel.(
              "Enter one row per month (Apr-Mar). Use New to add monthly GST turnover filings.",
              table_form,
              records,
              company_gst_opts
            )
          ]
        end
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-companies-gst",
            ["text", "No Company GST Data"],
            ["text", "Add company GST details before capturing return information."]
          ]]

        data ->
          data
      end

    sole_prop_tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

        financial_infos =
          case Map.get(sp, :sole_proprietorship_financial_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        financial_infos
        |> Enum.map(fn info ->
          financial_info_id = Map.get(info, :id) || Map.get(info, "id")

          gst_info =
            Map.get(info, :sole_proprietorship_gst) ||
              Map.get(info, "sole_proprietorship_gst") ||
              %{}

          gst_id = Map.get(gst_info, :id) || Map.get(gst_info, "id")

          records =
            gst_info
            |> Map.get(:sole_proprietorship_gst_returns) ||
              Map.get(gst_info, "sole_proprietorship_gst_returns") ||
              []
            |> to_list.()

          table_form =
            [
              "table_form",
              %{
                title: "GST Turnover (CAM)",
                records: records,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{
                    label: "Month - Year",
                    render: fn record ->
                      format_month_year.(
                        Map.get(record, :return_period_from) || Map.get(record, "return_period_from")
                      )
                    end
                  },
                  %{
                    label: "T/O filed",
                    render: fn record ->
                      monthly_turnover_paise.(record, :sole_proprietorship_gst_analysis, :turnover)
                      |> fmt_paise.()
                    end
                  },
                  AttachmentHelpers.column("sole_proprietorship_gst_returns")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.SoleProprietorship.SoleProprietorshipGSTReturnLive.FormComponent,
                    inner_id: "sole-prop-gst-" <> to_string(financial_info_id || sp_id),
                    layout_key: "sole_proprietorship_gst_returns",
                    module_assigns: %{
                      application_id: app_id,
                      sole_proprietorship_id: sp_id,
                      sole_proprietorship_name: sp_name,
                      sole_proprietorship_financial_info_id: financial_info_id,
                      sole_proprietorship_gst_id: gst_id
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_financial_info_id: financial_info_id,
                        sole_proprietorship_gst_id: gst_id
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_financial_info_id: financial_info_id,
                        sole_proprietorship_gst_id: gst_id,
                        sole_proprietorship_gst_return: record
                      }
                    }
                  end
                }
              }
            ]

          if financial_info_id in [nil, ""] do
            []
          else
            [
              "sole-prop-gst-" <> to_string(financial_info_id || sp_id),
              ["text", sp_name],
              gst_panel.(
                "Enter one row per month (Apr-Mar). Use New to add monthly GST turnover filings.",
                table_form,
                records,
                sole_prop_gst_opts
              )
            ]
          end
        end)
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-sole-prop-gst",
            ["text", "No Sole Proprietorship GST Data"],
            ["text", "Capture sole proprietorship GST information before validating returns."]
          ]]

        data ->
          data
      end

    partnership_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id") || :new
        pf_name = Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"

        financial_infos =
          case Map.get(pf, :partnership_firm_financial_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        financial_infos
        |> Enum.map(fn info ->
          financial_info_id = Map.get(info, :id) || Map.get(info, "id")

          gst_info =
            Map.get(info, :partnership_firm_gst) ||
              Map.get(info, "partnership_firm_gst") ||
              %{}

          gst_id = Map.get(gst_info, :id) || Map.get(gst_info, "id")

          records =
            gst_info
            |> Map.get(:partnership_firm_gst_returns) ||
              Map.get(gst_info, "partnership_firm_gst_returns") ||
              []
            |> to_list.()

          table_form =
            [
              "table_form",
              %{
                title: "GST Turnover (CAM)",
                records: records,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{
                    label: "Month - Year",
                    render: fn record ->
                      format_month_year.(
                        Map.get(record, :return_period_from) || Map.get(record, "return_period_from")
                      )
                    end
                  },
                  %{
                    label: "T/O filed",
                    render: fn record ->
                      monthly_turnover_paise.(record, :partnership_firm_gst_analysis, :turnover)
                      |> fmt_paise.()
                    end
                  },
                  AttachmentHelpers.column("partnership_firm_gst_returns")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.PartnershipFirm.PartnershipFirmGSTReturnLive.FormComponent,
                    inner_id: "partnership-gst-" <> to_string(financial_info_id || pf_id),
                    layout_key: "partnership_firm_gst_returns",
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id,
                      partnership_firm_gst_id: gst_id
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
                        partnership_firm_gst_id: gst_id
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
                        partnership_firm_gst_id: gst_id,
                        partnership_firm_gst_return: record
                      }
                    }
                  end
                }
              }
            ]

          if financial_info_id in [nil, ""] do
            []
          else
            [
              "partnership-gst-" <> to_string(financial_info_id || pf_id),
              ["text", pf_name],
              gst_panel.(
                "Enter one row per month (Apr-Mar). Use New to add monthly GST turnover filings.",
                table_form,
                records,
                partnership_gst_opts
              )
            ]
          end
        end)
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-partnership-gst",
            ["text", "No Partnership Firm GST Data"],
            ["text", "Add partnership firm GST details to proceed."]
          ]]

        data ->
          data
      end

    tab_groups = [
      [
        "company-gst-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-prop-gst-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-gst-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_tabs]
      ]
    ]

    # Always show - no Assessment Program* gate.
    [["unified-gst-returns", ["text", "GST Returns"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_gst_action_encoded = unified_gst_action_ast |> Macro.to_string() |> Base.encode64()

unified_income_sources_action_ast = quote do
  alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
  alias DashWeb.Utils.Layout, as: LayoutUtils
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")

    # Empty company tabs for this sole prop specific action
    company_tabs = [[
      "no-companies-income-sources",
      ["text", "No Companies"],
      ["text", "Income sources are not applicable for companies."]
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

    sole_prop_income_sources_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:income_source_type, :entity_type, :entity_name],
        message: "This field is required!"
      )
    end

    # Sole Proprietorship Income Sources Tabs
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
          itr_entries =
            case Map.get(info, :sole_proprietorship_itr_and_financials) do
              list when is_list(list) -> list
              %{} = itr -> [itr]
              _ -> []
            end

          itr_entries
          |> Enum.map(fn itr ->
            itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

            financial_year = Map.get(itr, :financial_year) ||
              Map.get(itr, "financial_year") ||
              Map.get(itr, :assessment_year) ||
              Map.get(itr, "assessment_year")

            label =
              [
                Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor",
                financial_year,
                "Income Sources"
              ]
              |> Enum.reject(&(&1 in [nil, ""]))
              |> Enum.join(" • ")

            income_sources =
              Map.get(itr, :sole_proprietorship_income_sources) ||
                Map.get(itr, "sole_proprietorship_income_sources") ||
                []

            records =
              case income_sources do
                nil -> []
                list when is_list(list) -> list
                %{} = record -> [record]
                _ -> []
              end

            table_form =
              [
                "table_form",
                %{
                  title: "Income Sources",
                  records: records,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Source", render: fn record ->
                        Map.get(record, :source) || Map.get(record, "source") || "-"
                      end},
                    %{label: "Amount", render: fn record ->
                        format_money.(Map.get(record, :amount) || Map.get(record, "amount"))
                      end},
                    %{label: "Percentage", render: fn record ->
                        percentage = Map.get(record, :percentage) || Map.get(record, "percentage")
                        cond do
                          percentage in [nil, ""] -> "-"
                          true -> to_string(percentage) <> "%"
                        end
                      end},
                    AttachmentHelpers.column("sole_proprietorship_income_sources")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.SoleProprietorship.SoleProprietorshipIncomeSourcesLive.FormComponent,
                      inner_id: "income-sources-" <> to_string(itr_id),
                      layout_key: "sole_proprietorship_income_sources",
                      module_assigns: %{
                        application_id: app_id,
                        sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                        sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                        sole_proprietorship_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                        sole_proprietorship_itr_and_financials_id: itr_id,
                        sole_proprietorship_itr_and_financial_year: financial_year,
                        udv: sole_prop_income_sources_udv
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                          sole_proprietorship_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                          sole_proprietorship_itr_and_financials_id: itr_id,
                          sole_proprietorship_itr_and_financial_year: financial_year,
                          udv: sole_prop_income_sources_udv
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          application_id: app_id,
                          sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                          sole_proprietorship_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                          sole_proprietorship_itr_and_financials_id: itr_id,
                          sole_proprietorship_itr_and_financial_year: financial_year,
                          sole_proprietorship_income_sources: record,
                          udv: sole_prop_income_sources_udv
                        }
                      }
                    end
                  }
                }
              ]

            [
              "income-sources-" <> to_string(itr_id),
              ["text", if(label == "", do: "Income Sources", else: label)],
              [
                "multi",
                [
                  ["text", "Document income sources, amounts, and percentage breakdowns for the selected period."],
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
            "no-sole-props-income-sources",
            ["text", "No ITR Records"],
            ["text", "Add ITR and financial information before recording income sources."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-income-sources-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-income-sources-group",
        ["text", (if Map.get(app_udfd, "Constitution") in ["Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"], do: "Authorized Signatory", else: "Individual/Sole Prop")],
        ["tabs", sole_prop_tabs]
      ]
    ]

    [["unified-income-sources", ["text", "Income Sources"], ["tabs", Enum.filter(tab_groups, fn
      ["companies-" <> _rest | _] -> MapSet.member?(allowed_entities, :company)
      ["partnership-firms-" <> _rest | _] -> MapSet.member?(allowed_entities, :partnership_firm)
      _ -> true
    end)]]]
  end
end

unified_income_sources_action_encoded = unified_income_sources_action_ast |> Macro.to_string() |> Base.encode64()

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


loan_application_fee_ast = quote do
  alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
  alias DashWeb.Utils.Layout, as: LayoutUtils
  fn application, _user ->
    loan_application_fees =
      application
      |> then(fn app ->
        Map.get(app, :loan_application_fee) ||
          Map.get(app, "loan_application_fee") ||
          []
      end)
      |> case do
        list when is_list(list) -> list
        nil -> []
        %{} = record -> [record]
        _ -> []
      end

    loan_application_fee_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:fee_type, :fee_amount, :fee_waiver, :payment_status, :payment_mode, :payment_date, :payment_transaction_id],
        message: "This field is required!"
      )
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

    table_form =
      [
        "table_form",
        %{
          title: "Loan Application Fees",
          records: loan_application_fees,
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
              label: "Transaction Ref No",
              render: fn record ->
                format_text.(Map.get(record, :transaction_ref_no) || Map.get(record, "transaction_ref_no"))
              end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("loan_application_fee")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.LoanApplicationFeeLive.FormComponent,
              inner_id: "loan-application-fee-" <> to_string(application.id || :new),
              layout_key: "loan_application_fee",
              module_assigns: %{
                application_id: application.id || Map.get(application, "id"),
                udv: loan_application_fee_udv
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  udv: loan_application_fee_udv
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  loan_application_fee: record,
                  udv: loan_application_fee_udv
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
          ["text", "Record and manage loan application fees including fee type, amount, waivers, and payment details."],
          table_form
        ]
      ]

    [
      [
        "loan-application-fee",
        ["text", "Loan Application Fees"],
        section
      ]
    ]
  end
end

loan_application_fee_encoded = loan_application_fee_ast |> Macro.to_string() |> Base.encode64()

disbursal_details_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    disbursal_details =
      Map.get(application, :disbursal_details) ||
        Map.get(application, "disbursal_details")

    disbursal_esign_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:disbursal_amount],
        message: "This field is required!"
      )
    end

    disbursal_details_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:disbursal_amount, :disbursal_date, :disbursal_tranche_number],
        message: "This field is required!"
      )
    end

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

    table_form =
      [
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
              label: "Loan Category",
              render: fn rec -> Map.get(rec, :loan_category) || Map.get(rec, "loan_category") || "-" end
            },
            %{
              label: "Tranche",
              render: fn rec -> Map.get(rec, :disbursal_tranche_number) || Map.get(rec, "disbursal_tranche_number") || "-" end
            },
            %{
              label: "Disbursal Date",
              render: fn rec -> format_date.(Map.get(rec, :disbursal_date) || Map.get(rec, "disbursal_date")) end
            },
            %{
              label: "Amount",
              render: fn rec -> format_money.(Map.get(rec, :disbursal_amount) || Map.get(rec, "disbursal_amount")) end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("disbursal_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DisbursalDetailsLive.FormComponent,
              inner_id: "disbursal-details-" <> to_string(application.id || :new),
              layout_key: "disbursal_details",
              module_assigns: %{
                application_id: application.id,
                udv: disbursal_details_udv
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id,
                  udv: disbursal_details_udv
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  disbursal_details: rec,
                  udv: disbursal_details_udv
                }
              }
            end
          }
        }
      ]

    lr = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement")
    lr_udfd =
      case lr do
        nil -> %{}
        rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
      end

    sourcing_channel = Map.get(Map.get(application, :udfd) || Map.get(application, "udfd") || %{}, "Sourcing Channel")

    emi_date_helper =
      if sourcing_channel == "DST" do
        [
          "text",
          "EMI date: 4th of every month (DST policy)"
        ]
      else
        [
          "text",
          "Disbursed 1-10 → 5th; 11-20 → 10th; 21-31 → 15th of next month"
        ]
      end

    content_items =
      [
        [
          "text",
          "Dash records; funds move outside the system."
        ],
        emi_date_helper,
        ["text", "Review disbursal instructions and update tranche level details."],
        table_form
      ]

    [
      [
        "disbursal-details",
        ["text", "Disbursal Details"],
        [
          "multi",
          content_items
        ]
      ]
    ]
  end
end

disbursal_details_encoded = disbursal_details_ast |> Macro.to_string() |> Base.encode64()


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

sanction_capture_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.SanctionDetailsLive.Utils
    alias DashWeb.Utils.Layout, as: LayoutUtils

    sanction_details_required_fields = [:loan_amount, :loan_type, :tenure_type, :rate_of_interest, :tenure]

    # Note: "Code & Mail ID" fields are required in the form UI, but are not validated here.
    sanction_details_required_udf_fields = [
      "Credit Approved Date*"
    ]


    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

    sanction_capture_udv = fn changeset ->
      changeset = changeset
      |> Ecto.Changeset.validate_required(
        sanction_details_required_fields,
          message: "This field is required!"
        )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        Enum.reduce(sanction_details_required_udf_fields, cs, fn field_name, acc ->
        case Map.fetch(udfd, field_name) do
          {:ok, value} when value in [nil, "", []] ->
            Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
          :error ->
            Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
          _ ->
            acc
        end
        end)
      end)
    end

    records =
      case sanction_details do
        nil -> []
        list when is_list(list) -> list
        %{} = rec ->
          id = Map.get(rec, :id) || Map.get(rec, "id")
          udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}

          if id || map_size(udfd) > 0 do
            [rec]
          else
            []
          end

        _ ->
          []
      end


    sanction_capture_udf_defs = [
      %{"name" => "Credit Approved Date*", "type" => "date"},
      %{"name" => "Agreement Number", "type" => "text"},
      %{"name" => "Asset ID", "type" => "text"},
      %{"name" => "CIF ID", "type" => "text"}
    ]

    sanction_capture_layout =
      DashWeb.SanctionDetailsLive.Utils.default_layout()
      |> Enum.filter(fn [field | _] ->
        field in [
          "loan_amount",
          "loan_type",
          "tenure_type",
          "rate_of_interest",
          "tenure",
          "repayment_instrument",
          "udfd",
          "attachments"
        ]
      end)
      |> LayoutUtils.attachments_at_bottom()

    format_value = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    [
      [
        "sanction-details-capture",
        ["text", "Sanction Details"],
        [
          "multi",
          [
            ["text", "All fields marked in red with asterisk symbols are mandatory"],
        [
          "table_form",
          %{
            title: "Sanction Details",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
              |> to_string()
            end,
            # Show a concise validation table (original fields only)
            columns: [
              %{label: "Loan Amount", render: fn rec -> format_value.(Map.get(rec, :loan_amount) || Map.get(rec, "loan_amount")) end},
              %{label: "Loan Type", render: fn rec -> format_value.(Map.get(rec, :loan_type) || Map.get(rec, "loan_type")) end},
              %{label: "Loan Tenure Type", render: fn rec -> format_value.(Map.get(rec, :tenure_type) || Map.get(rec, "tenure_type")) end},
              %{label: "Rate of Interest", render: fn rec -> format_value.(Map.get(rec, :rate_of_interest) || Map.get(rec, "rate_of_interest")) end},
              %{
                label: "Credit Approved Date",
                render: fn rec ->
                  udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                  format_value.(Map.get(udfd, "Credit Approved Date*"))
                end
              },
              AttachmentHelpers.column("sanction_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.SanctionDetailsLive.FormComponent,
                inner_id: "sanction-details-" <> to_string(application.id || Map.get(application, "id") || :new),
                layout_key: "sanction_capture_layout",
                layout: sanction_capture_layout,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                      udv: sanction_capture_udv,
                      udf: sanction_capture_udf_defs
                }
              ],
              on_new: fn _ctx ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application.id || Map.get(application, "id"),
                        udv: sanction_capture_udv,
                        udf: sanction_capture_udf_defs
                  }
                }
              end,
              on_edit: fn rec, _ctx ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application.id || Map.get(application, "id"),
                    sanction_details: rec,
                        udv: sanction_capture_udv,
                        udf: sanction_capture_udf_defs
                  }
                }
              end
            }
          }
            ]
          ]
        ]
      ]
    ]
  end
end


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

sanction_capture_encoded = sanction_capture_ast |> Macro.to_string() |> Base.encode64()

# Sanction Details FormComponent — CIF ID field only (Contact Reference Export task).
# Same FormComponent as full Sanction Details; layout maps only CIF ID (partner_gate pattern).
# Unique inner_id so it never clashes with sanction_capture / readonly views.
sanction_cif_id_capture_ast = quote do
  fn application, _user ->
    # Same pattern as Eligibility "Assessment Program*" (see comment there):
    # SanctionDetails FormComponent does NOT support ["udfd", label, ["map", ...]] —
    # that dumps the whole udfd Map into Phoenix.HTML (Protocol.UndefinedError).
    # Use bare udfd from default_layout + udf limited to CIF ID only.
    cif_udf_defs = [
      %{"name" => "CIF ID", "type" => "text"}
    ]

    cif_layout =
      DashWeb.SanctionDetailsLive.Utils.default_layout()
      |> Enum.filter(fn
        ["udfd" | _] -> true
        _ -> false
      end)

    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

    records =
      case sanction_details do
        nil -> []
        list when is_list(list) -> Enum.reject(list, &is_nil/1)
        %{} = rec -> [rec]
        _ -> []
      end

    app_id = application.id || Map.get(application, "id")
    udfd_of = fn r -> Map.get(r, :udfd) || Map.get(r, "udfd") || %{} end

    form_assigns = %{
      application_id: app_id,
      udf: cif_udf_defs,
      user_layout: cif_layout
    }

    [
      [
        "sanction-cif-id",
        ["text", "CIF ID"],
        [
          "multi",
          [
            [
              "text",
              "Sanction Details form — CIF ID field only. Click the row to open the form.",
              [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
            ],
            [
              "table_form",
              %{
                title: "Sanction Details (CIF ID)",
                records: records,
                row_id: fn rec ->
                  (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
                  |> to_string()
                end,
                columns: [
                  %{
                    label: "CIF ID",
                    render: fn rec -> Map.get(udfd_of.(rec), "CIF ID") || "-" end
                  }
                ],
                show_actions: records == [],
                form: %{
                  action_form: [
                    target_module: DashWeb.SanctionDetailsLive.FormComponent,
                    inner_id: "sanction-details-cif-id-" <> to_string(app_id || :new),
                    layout_key: "sanction_cif_id_layout",
                    layout: cif_layout,
                    module_assigns: form_assigns
                  ],
                  on_new: fn _ctx ->
                    %{action: :new, module_assigns: form_assigns}
                  end,
                  on_edit: fn rec, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: Map.put(form_assigns, :sanction_details, rec)
                    }
                  end
                }
              }
            ]
          ]
        ]
      ]
    ]
  end
end

sanction_cif_id_capture_encoded = sanction_cif_id_capture_ast |> Macro.to_string() |> Base.encode64()

# BL Finance Upload — Agreement Number + Asset ID in one Sanction Details form.
# Distinct from CIF ID (contact_reference_export**) via action key / inner_id / layout_key.
sanction_bl_finance_ids_capture_ast = quote do
  fn application, _user ->
    # Bare udfd from default_layout + limited udf list (same safe pattern as CIF ID /
    # Assessment Program*). Do not use ["map", ...] — dumps whole udfd into HTML.
    udf_defs = [
      %{"name" => "Agreement Number", "type" => "text"},
      %{"name" => "Asset ID", "type" => "text"}
    ]

    layout =
      DashWeb.SanctionDetailsLive.Utils.default_layout()
      |> Enum.filter(fn
        ["udfd" | _] -> true
        _ -> false
      end)

    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

    records =
      case sanction_details do
        nil -> []
        list when is_list(list) -> Enum.reject(list, &is_nil/1)
        %{} = rec -> [rec]
        _ -> []
      end

    app_id = application.id || Map.get(application, "id")
    udfd_of = fn r -> Map.get(r, :udfd) || Map.get(r, "udfd") || %{} end

    form_assigns = %{
      application_id: app_id,
      udf: udf_defs,
      user_layout: layout
    }

    [
      [
        "sanction-bl-finance-ids",
        ["text", "Agreement Number & Asset ID"],
        [
          "multi",
          [
            [
              "text",
              "Sanction Details form — Agreement Number and Asset ID only. Click the row to open the form.",
              [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
            ],
            [
              "table_form",
              %{
                title: "Sanction Details (Agreement Number & Asset ID)",
                records: records,
                row_id: fn rec ->
                  (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
                  |> to_string()
                end,
                columns: [
                  %{
                    label: "Agreement Number",
                    render: fn rec -> Map.get(udfd_of.(rec), "Agreement Number") || "-" end
                  },
                  %{
                    label: "Asset ID",
                    render: fn rec -> Map.get(udfd_of.(rec), "Asset ID") || "-" end
                  }
                ],
                show_actions: records == [],
                form: %{
                  action_form: [
                    target_module: DashWeb.SanctionDetailsLive.FormComponent,
                    inner_id: "sanction-details-bl-finance-ids-" <> to_string(app_id || :new),
                    layout_key: "sanction_bl_finance_ids_layout",
                    layout: layout,
                    module_assigns: form_assigns
                  ],
                  on_new: fn _ctx ->
                    %{action: :new, module_assigns: form_assigns}
                  end,
                  on_edit: fn rec, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: Map.put(form_assigns, :sanction_details, rec)
                    }
                  end
                }
              }
            ]
          ]
        ]
      ]
    ]
  end
end

sanction_bl_finance_ids_capture_encoded =
  sanction_bl_finance_ids_capture_ast |> Macro.to_string() |> Base.encode64()

sanction_checklist_form_docgen_encoded = sanction_checklist_form_docgen_ast |> Macro.to_string() |> Base.encode64()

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



# Financials & Income - conditional tabs by Assessment Program* / DST (hide, don't delete modules)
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


# =============================================================================
# Eligibility Check - Industry Classification vocab (646 CAM rows)
# Generated from industry_margin_table.csv. Existing industry_margin_table (U/R)
# (legacy banking FOIR helpers removed - Assessment Program FOIR lives in Eligibility/BRE).
# =============================================================================
# AUTO-GENERATED from a fuller industry_margin_table.csv (replaces the prior
# 646-row table) - do not hand-edit. One excluded row: "Storage & Warehousing1"
# (Service > Warehouse) carried a malformed, unformatted margin value ("0.16",
# no % sign, inconsistent with every other row) in the source paste and could
# not be resolved - confirm the intended value if this entry needs restoring.
# 645 composite Industry Classification labels for Eligibility Check UDFs
eligibility_industry_classification_options = [
  "Wholesale and retail trade > Sale and maintenance of motor vehicle and motorcycles > Sale of all kinds of parts and accessories of motor vehicles",
  "Wholesale and retail trade > wholesale trade and commision trade > Textile , clothing and footwear and other household goods",
  "Wholesale and retail trade > Retail Trade > Retail shops, kiranas, bakery and general merchandise shops",
  "Wholesale and retail trade > Retail Trade > Any Specialized shops: Medical shops, stationery, appliance",
  "Manufacturing > Food products and beverages > Meat; slaughtering , preparation and preservation and refining",
  "Manufacturing > Food products and beverages > Fish; procesing , canning , freezing , preservation,crustacean",
  "Manufacturing > Food products and beverages > Fruits and vegetables; processing canning and preservation of fruits and vegatables (includes juice, concentrates, squashes, pickles,chutneys, murabbas)",
  "Manufacturing > Food products and beverages > Oil and Fats; manufacture of vegetable / animal oil and fats (incudes hydrogenated oils, vanaspathi, ghee, mustard oil,sesame seed oil,sunflower oil)",
  "Manufacturing > Food products and beverages > Dairy products; milk powder, ice cream powder, condensed milk, baby milk foods, butter, ghee, cream,cheese, khoya, ice cream, kulfi, chilling of milk etc.,)",
  "Manufacturing > Food products and beverages > Grain mill products; rice , flour and dal milling , husking , flour chakkies,girinding of grains, cornflakes, bread making, cake making",
  "Manufacturing > Food products and beverages > Animal feed",
  "Manufacturing > Food products and beverages > Manufacture of confectionary, bakery products, biscuits,cakes, pastries, cocoa and chocolates, sugar candies,chewing gums",
  "Manufacturing > Food products and beverages > Manufacture of indigenous sugar, boora, gur, khandsari",
  "Manufacturing > Food products and beverages > Tea processing and blending",
  "Manufacturing > Food products and beverages > Coffee curing, roasting,grinding and blending",
  "Manufacturing > Food products and beverages > Processing of edible nuts",
  "Manufacturing > Food products and beverages > Grinding / mixing of spices, papads, appalam, egg powder, sambar powder, bisibelebath powder etc.,",
  "Manufacturing > Manufacture of Textiles > Cotton textile; Preparation and spinning of cotton fibre, weaving, yan making (includes bleaching , dyeing, calendaring, napping, shrinking and printing etc)",
  "Manufacturing > Manufacture of Textiles > Jute and nature fibre; Preparation , pressing, bailing, spinning and weaving",
  "Manufacturing > Manufacture of Textiles > Silk and synthetic tectile; Preparation and spinning of silk, rayon, nylon, terene, artsilk etc.",
  "Manufacturing > Manufacture of Textiles > Woolen textiles; Cleaning , bailing , processing , spinning, finishing, blending and manufacture of wool fabrics",
  "Manufacturing > Manufacture of Textiles > Handloom and khadi",
  "Manufacturing > Manufacture of Textiles > Manufacture of other textile and textile goods, please specify",
  "Manufacturing > Manufacture of wearing apparel > Manufacture of wearing apparel, ready made garments",
  "Manufacturing > Manufacture of wearing apparel > Manufacture of khadi garments",
  "Manufacturing > Manufacture of wearing apparel > Other types of wea wearing apparel, please specify",
  "Manufacturing > Manufacture of leather and Leather products > Tanning, curing , finishing, embossing and dressing of leather",
  "Manufacturing > Manufacture of leather and Leather products > Manufacture of leather and leather products (Except foodwear)",
  "Manufacturing > Manufacture of footwear > Manufacture of leather food wear",
  "Manufacturing > Manufacture of footwear > Manufacture of all other types of footwear saw milling and planking of wood, wood flooring , plywood, wooden",
  "Manufacturing > Manufacture of wood and products > containers (including cane , bamboo, willow) etc",
  "Manufacturing > Manufacture of paper and paper products > Corrugated paper and paper board, paper cups, saucers, plates etc",
  "Manufacturing > Manufacture of plastic and plastic products > Manufacture of plastic and plastic items, synthetic rubbers, polyurethene, polvmers",
  "Manufacturing > Manufacture of chemical and chemical products > Manufacture of Soaps, detergents,dental hygeine, toiletries,shampoo",
  "Manufacturing > Manufacture of chemical and chemical products > Manufacture of matches, fireworks,agarbattis,beedi rollers",
  "Manufacturing > Manufacture of rubber and rubber products > Manufacture of rubber tyres, tubes, tyre parts",
  "Manufacturing > Manufacture of rubber and rubber products > Manufacture of other rubber products like plates, sheets, strips, rods, tubes, conveyor, baloons, hot water bags etc",
  "Manufacturing > Manufacture of mineral products > Manufacture of ceramic ware - procetain, earthen ware, tableware, sanitaryware",
  "Manufacturing > Manufacture of mineral products > Cutting, shiaping and finishing of stone",
  "Manufacturing > Manufacture of metal products > Manufacture of cutlery, hand tools, small tools, general and domestic harware",
  "Manufacturing > Manufacture of machinery > Manufacture of machine tools",
  "Manufacturing > Manufacture of machinery > Manufacture of machinery for food and beverage processing",
  "Manufacturing > Manufacture of machinery > Manufacture of machinery for textile, apparel and leather production",
  "Manufacturing > Manufacture of machinery > Manufacture of light agricultural machinery (ploughs, harrows, weeders, hoes, spreader etc)",
  "Manufacturing > Manufacture of electrical machinery > Manufacture of electric motors , generators and transformers",
  "Manufacturing > Manufacture of electrical machinery > Manufacture of electricity distribution and control apparatus, board, panels,consoles, cabinets",
  "Manufacturing > Manufacture of electrical machinery > Manufacture of insulated wire and cables, optical fibre cables",
  "Manufacturing > Manufacture of electrical machinery > Manufacture of accumulators, primary cells and primary batteries",
  "Manufacturing > Manufacture of electrical machinery > Manufacture of electric lamps and lighting equipments",
  "Manufacturing > Manufacture of electrical machinery > Manufacture of other electrical equipments, please specify",
  "Manufacturing > Manufacture of communication equipments > Electronic goods and components, communication recievers etc",
  "Manufacturing > Manufacture of vehicle parts > Manufacture of parts and accessories(Brakers,gearbox, axles, road wheels,suspensions, absorbersetc)",
  "Manufacturing > Manufacture of vehicle parts > Manufacture of bullock carts,pushcarts, tongas and hand craft",
  "Manufacturing > Other Manufacturing > Manufacture of furniture and fixtures of wood,cane etc.,",
  "Manufacturing > Other Manufacturing > Manufacture of sports and athietic goods",
  "Manufacturing > Other Manufacturing > Manufacture of games and toys",
  "Manufacturing > Other Manufacturing > Manufacture of stationery articles like pens, pencils, stamps, printer ribbons, etc",
  "Manufacturing > Other Manufacturing > Brooms,brushes, floor sweepers,mops,feather dusters,umbrellas, walking sticks,whips,riding crops,buttons,fasteners,combs,hair slides,flasks and articles of personaluse",
  "Manufacturing > Other Manufacturing > others, please specify",
  "Manufacturing > Recycling > Recycling of metal and non metal waste and scrap",
  "Construction > Construction > General residential construction (including contractors)",
  "Construction > Construction > General Non residential construction (including contractors)",
  "Construction > Construction > Specialised construction(including contractors)",
  "Electricity, Gas and Water > Collection, purification and distribution > Collection, purification and distribution of water",
  "Wholesale and Retail > Sale and maintenance of motor vehicle > sale of all kinds of motor vehicels",
  "Wholesale and Retail > Sale and maintenance of motor vehicle > sale of all kinds of parts and accessories of motor vehicles (Wholesale)",
  "Wholesale and Retail > Sale and maintenance of motor vehicle > sale of all kinds of parts and accessories of motor vehicles (Retail)",
  "Wholesale and Retail > Sale and maintenance of motor vehicle > Retail sale of automotive fuel",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Commision agents, brokers (excluding House broker)",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Food procurement",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Food Grains",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Food and beverages (includes fruits and vegetables, dairy products, eggs, meat, fish, sugar, bakery producrts, coffee, tea",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Seeds, agricultural raw material and live animals",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Diamonds, Gems and Jewellery",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Pharmaceutical and medical goods",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Textile, clothing and footwear and other household goods (wholesale)",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Textile, clothing and footwear and other household goods (retailers)",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Textile, clothing and footwear and other household goods (Stockist)",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Cotton",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Jute and Mesta",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Fertilizers and pesticides",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Wholesale of solid, liquid and gaseous related products (includes petrol pumps and LPG gas agency",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Wholesale of metals and metal ores",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > wholesale of construction materials, hardware, plumbing and heating equipments and suppliers",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Wholesale of other intermediate products, waste and scrap dealers",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Agricultural machinery and equipment",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Machinery, Equipment and Supplies",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Leather, Carpets",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Other wholesale goods: please specify",
  "Wholesale and Retail > Retail Trade > Retail shops, kiranas, bakery and general merchandise shops (wholesale)",
  "Wholesale and Retail > Retail Trade > Retail shops, kiranas, bakery and general merchandise shops (Retailers)",
  "Wholesale and Retail > Retail Trade > Retail shops, kiranas, bakery and general merchandise shops (Stockist)",
  "Wholesale and Retail > Retail Trade > Sale of fertilizers and pesticides",
  "Wholesale and Retail > Retail Trade > Retail sale of seeds",
  "Wholesale and Retail > Retail Trade > Retail sale of agricultural implements and machinery",
  "Wholesale and Retail > Retail Trade > Retail sale of diamonds, gems and jewellery",
  "Wholesale and Retail > Retail Trade > Retail sale of construction materials, hardware paints and glass",
  "Wholesale and Retail > Retail Trade > Any specialized shops: Medical shops, stationery, appliance shop, bookstores, games and toys, textiles etc (wholesale)",
  "Wholesale and Retail > Retail Trade > Any specialized shops: Medical shops, stationery, appliance shop, bookstores, games and toys, textiles etc (Retailers)",
  "Wholesale and Retail > Retail Trade > Any specialized shops: Medical shops, stationery, appliance shop, bookstores, games and toys, textiles etc (Stockist)",
  "Wholesale and Retail > Retail Trade > Retail sale of agricultural produce (coconut, flowers, fruits and vegetables, meat etc)",
  "Tourism, Hotels and Tourism > Tourism, Hotels and Restaurants > Hotels, Motels and Resorts",
  "Tourism, Hotels and Tourism > Tourism, Hotels and Restaurants > Restaurants and canteens",
  "Tourism, Hotels and Tourism > Tourism, Hotels and Restaurants > Travel agencies and tour operators",
  "Transport, Storage > Land Transport > Bus Operator",
  "Transport, Storage > Water Transport > Sea and coastal water transport",
  "Transport, Storage > Water Transport > Inland water transport",
  "Post and Telecommunications > Post and Telecommunications > Post and courier services",
  "Post and Telecommunications > Post and Telecommunications > Internet cafes, TV cable operators, internet service providers",
  "Post and Telecommunications > Post and Telecommunications > Cellular phones, SIM card dealers",
  "Real Estate > Real Estate Activities > Real Estate agents and brokers",
  "Information and Technology > IT and IT related > IT hardware manufacture",
  "Information and Technology > IT and IT related > Software publishing",
  "Information and Technology > IT and IT related > Software consultancy and supply",
  "Information and Technology > IT and IT related > IT placement services",
  "Information and Technology > IT and IT related > Other computer related activities",
  "Information and Technology > IT and IT related > BPO, call centre, IT enabled services",
  "Other Business Activities > Other Business Activities > Professional services (chartered accountants, cost accountants, company secretaries",
  "Other Business Activities > Other Business Activities > Architectural, engineering and other technical activities",
  "Other Business Activities > Other Business Activities > Advertising, pblicity agents, news reporter",
  "Other Business Activities > Other Business Activities > Labour recruitment services (Maid, security guard etc)",
  "Other Business Activities > Other Business Activities > Investigation and security activities (FCU check personnel)",
  "Other Business Activities > Other Business Activities > Bank collection agents",
  "Education > Education > Primary and Secondary Education",
  "Education > Education > Higher Education",
  "Education > Education > Technical and Vocational Education",
  "Health social welfare > Medical and Health services > Hospital and Clinics (Include asylums, sanatories rehab centres etc)",
  "Health social welfare > Medical and Health services > Doctors, Surgeons, medical Practioners, Nurses, ambulance services (Alopathy, Ayurveda, Homeopathy, Unani)",
  "Health social welfare > Medical and Health services > Veterinary doctors and activities",
  "Health social welfare > Medical and Health services > Others: please specify",
  "Other Service Activities > Artisans and Craftman > Carpenters",
  "Other Service Activities > Artisans and Craftman > Masons and contruction labour and painter",
  "Other Service Activities > Artisans and Craftman > Brickmaker",
  "Other Service Activities > Artisans and Craftman > Potter",
  "Other Service Activities > Artisans and Craftman > Trailor",
  "Other Service Activities > Artisans and Craftman > Jewellers",
  "Other Service Activities > Artisans and Craftman > Hair-dressers",
  "Other Service Activities > Artisans and Craftman > Black-Smith",
  "Other Service Activities > Artisans and Craftman > Cobbler",
  "Other Service Activities > Artisans and Craftman > Waherman and Laundry",
  "Other Service Activities > Artisans and Craftman > Plumber",
  "Other Service Activities > Artisans and Craftman > Electrician",
  "Other Service Activities > Artisans and Craftman > Weaver",
  "Other Service Activities > Artisans and Craftman > Handicrafts",
  "Other Service Activities > Personal Services > Saloon and Beauty Parlor",
  "Other Service Activities > Personal Services > Photographer and photo studios",
  "Other Service Activities > Personal Services > Purohits and religious practitioners",
  "Other Service Activities > Personal Services > child care services, creche",
  "Repair and Maintenance Services > Repair and Maintenance Services > Maintenance and repair of motor vehicles",
  "Repair and Maintenance Services > Repair and Maintenance Services > Repair of personal and household goods (TV, Fridge, AC, Washing machine etc.,)",
  "Repair and Maintenance Services > Repair and Maintenance Services > Repair of office, accounting and computer machinery (Hardware and software)",
  "Repair and Maintenance Services > Repair and Maintenance Services > Maintenance and repair of mobiles, telephones and other communication equipment",
  "Wholesale and Retail > Retail Trade > Retail sale of plywoods",
  "Wholesale and Retail > Retail Trade > Retail sale",
  "Manufacturing > Abrasives & Grinding > Abrasives & Grinding",
  "Manufacturing > Agricultural Corp > Coffee - Curing Works",
  "Manufacturing > Agricultural Corp > Coffee - Trader",
  "Manufacturing > Agricultural Corp > Floriculture",
  "Manufacturing > Agricultural Corp > Spices/Dry Fruits - Spices",
  "Manufacturing > Agricultural Corp > Starches",
  "Manufacturing > Agricultural Corp > Sugar -Distributor",
  "Manufacturing > Agricultural Corp > Tea",
  "Manufacturing > Agricultural Corp > Tobacco Tob Products",
  "Manufacturing > Agricultural Corp > Other Agricultural Corp",
  "Manufacturing > Agricultural Corp > Bio-Fuel",
  "Manufacturing > Agricultural Corp > Rice",
  "Manufacturing > Agricultural Corp > Seeds",
  "Manufacturing > Agricultural Corp > Vegetables & Others",
  "Manufacturing > Automobiles > Auto Ancillaries -Axies",
  "Manufacturing > Automobiles > Auto Ancillaries -Clutches, Gears & Brakes",
  "Manufacturing > Automobiles > Auto Ancillaries -General",
  "Manufacturing > Automobiles > Auto Ancillaries -Lighting",
  "Manufacturing > Automobiles > Auto Ancillaries -Rubber",
  "Manufacturing > Bakery Products > Bakery Sweets - No Retail Shop",
  "Manufacturing > Bakery Products > Bakery Sweets - With Own Retail Shop",
  "Manufacturing > Bakery Products > Bakery Sweets - With Rented Retail Shop",
  "Manufacturing > Bathroom Fittings > Bathroom Fittings- Branded",
  "Manufacturing > Bathroom Fittings > Bathroom Fittings- Unbranded",
  "Manufacturing > Bicycles > Cycle & Accessories",
  "Manufacturing > Books,Newspapers,Periodicals & Cards > Publishing",
  "Manufacturing > Breweries > Breweries",
  "Manufacturing > Breweries > Distilleries",
  "Manufacturing > Cement & Cement Products > Cement",
  "Manufacturing > Cement & Cement Products > Cement Sheet",
  "Manufacturing > Ceramics Tiles & Sanitary Wares > Ceramics Tiles & Sanitary Wares",
  "Manufacturing > Chemicals > Fertilizers",
  "Manufacturing > Chemicals > Organic & Inorganic Chemicals",
  "Manufacturing > Chemicals > Pesticides",
  "Manufacturing > Chemicals > Polymers",
  "Manufacturing > Chemicals > Refractories & Intermediates",
  "Manufacturing > Chemicals > Specialty Chemicals",
  "Manufacturing > Chemicals > Adhesive",
  "Manufacturing > Chemicals > Rectified Spirit",
  "Manufacturing > Cocoa Products & Confectionery > Confectionery· Branded",
  "Manufacturing > Cocoa Products & Confectionery > Confectionery· Unbranded",
  "Manufacturing > Communication Equipment > Communication & Broadcasting",
  "Manufacturing > Construction > Construction Equipment",
  "Manufacturing > Domestic Appliances > Consumer Electronics - Unbranded Goods",
  "Manufacturing > Domestic Appliances > Air-Conditioners & Refrigerators",
  "Manufacturing > Drugs & Pharmaceuticals > Biotech",
  "Manufacturing > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals . Bulk Drug/Apl",
  "Manufacturing > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Composite",
  "Manufacturing > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Formulation",
  "Manufacturing > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Research",
  "Manufacturing > Drugs & Pharmaceuticals > Medical Equipment",
  "Manufacturing > Drugs & Pharmaceuticals > Medical Supplies - Disposables",
  "Manufacturing > Drugs & Pharmaceuticals > Medical Supplies - Sl",
  "Manufacturing > Drugs & Pharmaceuticals > Pharma Machinery",
  "Manufacturing > Drugs & Pharmaceuticals > Ayurvedic & Unani Herbs",
  "Manufacturing > Dyes & Pigments > Dyes & Pigments",
  "Manufacturing > Electrical Goods > Electrical Appliances/Components - Branded",
  "Manufacturing > Electrical Goods > Electrical Appliances/Components - Unbranded",
  "Manufacturing > Electrical Goods > Electrical Appliances/Components- Components Spare Part Dealer",
  "Manufacturing > Electrical Goods > Insect Repellers",
  "Manufacturing > Electrical Goods > Meter Electricity",
  "Manufacturing > Electrical Goods > Electrical Machinery",
  "Manufacturing > Exhibition Of Films > Motion Picture",
  "Manufacturing > Fmcg > Fmcg Food Product",
  "Manufacturing > Fmcg > Fmcg Toileteries",
  "Manufacturing > Food & Beverages > Bottled Water",
  "Manufacturing > Food & Beverages > Non Alcoholic Beverages",
  "Manufacturing > Food Processing > Food Processing",
  "Manufacturing > Food Products > Dairy",
  "Manufacturing > Food Products > Editable Oils &. Solvent Extracts",
  "Manufacturing > Food Products > Milling Products",
  "Manufacturing > Food Products > Poultry & Meat Products -Hatchery",
  "Manufacturing > Food Products > Poultry & Meat Products -Poultry Farm",
  "Manufacturing > Food Products > Soya Bean Products",
  "Manufacturing > Food Products > Bone Meal",
  "Manufacturing > Food Products > Fats & Oils And Derived Products",
  "Manufacturing > Food Products > Food Products",
  "Manufacturing > Food Products > Salt",
  "Manufacturing > Footwear > Footwear",
  "Manufacturing > Furniture & Fixtures > Home Furniture & Furnishing - Manufacture",
  "Manufacturing > Furniture & Fixtures > Home Furniture & Furnishing - Manufacture And Retailer",
  "Manufacturing > Gems & Jewellery > Gems & Jew Ellery",
  "Manufacturing > Glass & Glass Products > Glass & Glass Products - Lab Ware",
  "Manufacturing > Glass & Glass Products > Glass & Glass Products -Tableware",
  "Manufacturing > Hardware Items > Kitchen & Sanitary Items",
  "Manufacturing > Hardware Items > Screws, Bolts, Nuts Etc",
  "Manufacturing > Domestic Appliances > Consumer Electronics -Components Spare Part Dealer",
  "Manufacturing > Household Products > Inverter",
  "Manufacturing > Household Products > Solar Appliances",
  "Manufacturing > Industrial Equipement & Machinery > Bearings",
  "Manufacturing > Industrial Equipement & Machinery > Compressors & Pump",
  "Manufacturing > Industrial Equipement & Machinery > Fasteners",
  "Manufacturing > Industrial Equipement & Machinery > Industrial Furnaces",
  "Manufacturing > Industrial Equipement & Machinery > Machine Tools",
  "Manufacturing > Industrial Equipement & Machinery > Material Handling Equipments",
  "Manufacturing > Industrial Equipement & Machinery > Motors & Generators",
  "Manufacturing > Industrial Equipement & Machinery > Packaging - Machine Mfg",
  "Manufacturing > Industrial Equipement & Machinery > Precision Dies & Parts",
  "Manufacturing > Industrial Equipement & Machinery > Storage Batteries",
  "Manufacturing > Industrial Equipement & Machinery > Textiles Machinery",
  "Manufacturing > Industrial Equipement & Machinery > Transformers",
  "Manufacturing > Industrial Equipement & Machinery > Welding Electrodes & Machinery- Machines",
  "Manufacturing > Industrial Equipement & Machinery > Welding Electrodes &. Machinery–Electrodes",
  "Manufacturing > Industrial Equipement & Machinery > Agricultural Implements",
  "Manufacturing > Industrial Equipement & Machinery > Boilers & Turbines",
  "Manufacturing > Industrial Equipement & Machinery > Brewery Machinery",
  "Manufacturing > Industrial Equipement & Machinery > Caps & Lids",
  "Manufacturing > Industrial Equipement & Machinery > Dairy Machinery",
  "Manufacturing > Industrial Equipement & Machinery > Dusters / Sprayer",
  "Manufacturing > Industrial Equipement & Machinery > Engines",
  "Manufacturing > Industrial Equipement & Machinery > Gears",
  "Manufacturing > Industrial Equipement & Machinery > Generators, Transformers & Switchgears - Parts",
  "Manufacturing > Industrial Equipement & Machinery > Hand Pump",
  "Manufacturing > Industrial Equipement & Machinery > Hand Tools",
  "Manufacturing > Industrial Equipement & Machinery > Industrial Machinery - Others",
  "Manufacturing > Industrial Equipement & Machinery > Instrument Cooling Fans",
  "Manufacturing > Industrial Equipement & Machinery > Machinery Used In Food & Beverage Industries",
  "Manufacturing > Industrial Equipement & Machinery > Mechinical & Electrical Equipement",
  "Manufacturing > Industrial Equipement & Machinery > Metal Rolling Machines",
  "Manufacturing > Industrial Equipement & Machinery > Mining, Construction & Earth Moving Machinery",
  "Manufacturing > Industrial Equipement & Machinery > Non-Electrical Machinery",
  "Manufacturing > Industrial Equipement & Machinery > Power Tillers",
  "Manufacturing > Industrial Equipement & Machinery > Pressure Vessels",
  "Manufacturing > Industrial Equipement & Machinery > Printing Machinery",
  "Manufacturing > Industrial Equipement & Machinery > Rice Mill Machinery",
  "Manufacturing > Industrial Equipement & Machinery > Rubber & Plastic Products Machinery",
  "Manufacturing > Industrial Equipement & Machinery > Rubber Manufacturing Machinery",
  "Manufacturing > Industrial Equipement & Machinery > Saw Blades",
  "Manufacturing > Industrial Equipement & Machinery > Sewing Machines",
  "Manufacturing > Industrial Equipement & Machinery > Sugar Manufacturing Machinery",
  "Manufacturing > Industrial Equipement & Machinery > Transmission Towers & Structurals",
  "Manufacturing > Industrial Equipement & Machinery > Transport Equipment",
  "Manufacturing > Industrial Equipement & Machinery > Valves",
  "Manufacturing > Industrial Equipement & Machinery > Weaving Machines",
  "Manufacturing > Industrial Gases & Oil > Industrial Gases",
  "Manufacturing > Industrial Gases & Oil > Refinery",
  "Manufacturing > Leather > Leather & Leather Product",
  "Manufacturing > Metal Products > Aluminum & Aluminum Products - Extruded Products",
  "Manufacturing > Metal Products > Aluminum & Aluminum Products - Wires & Foils",
  "Manufacturing > Metal Products > Castings & Forgings",
  "Manufacturing > Metal Products > Copper & Copper Products",
  "Manufacturing > Metal Products > Iron And Steel",
  "Manufacturing > Metal Products > Aluminum & Aluminum Products - Others",
  "Manufacturing > Metal Products > Ferro Alloys Products",
  "Manufacturing > Metal Products > Metalloys Products",
  "Manufacturing > Metal Products > Non Metallic Mineral Products",
  "Manufacturing > Metal Products > Non-Ferrous Metals",
  "Manufacturing > Mining > Marble & Granite",
  "Manufacturing > Mining > Marble & Granite-Gang Saw Units",
  "Manufacturing > Mining > Coal & Lignite",
  "Manufacturing > Mining > Metallic Minerals",
  "Manufacturing > Mining > Non Metallic Minerals",
  "Manufacturing > Other Industries > Other Industries",
  "Manufacturing > Packaging > Packaging - Foil Packaging",
  "Manufacturing > Packaging > Packaging - Glass Container",
  "Manufacturing > Packaging > Packaging - Paper Packaging",
  "Manufacturing > Packaging > Packaging- Plastic Containers",
  "Manufacturing > Packaging > Gas Cylinders / Containers",
  "Manufacturing > Paints & Varnishes > Paints & Varnishes",
  "Manufacturing > Paper & Paper Products > Paper & Paper Products",
  "Manufacturing > Petrolium Products > Lubricants - Branded",
  "Manufacturing > Petrolium Products > Lubricants -Unbranded",
  "Manufacturing > Plastic > Plastic & Plastic Products - Commercial",
  "Manufacturing > Plastic > Plastic & Plastic Products - Engineering",
  "Manufacturing > Plastic > Film",
  "Manufacturing > Plastic > Plastic & Plastic Products - Household",
  "Manufacturing > Plastic > Polyester Film",
  "Manufacturing > Readymade Garments > Apparels",
  "Manufacturing > Rubber > Rubber Industry",
  "Manufacturing > Specialty > Clocks &Watches",
  "Manufacturing > Specialty > Luggage - Branded",
  "Manufacturing > Specialty > Luggage - Unbranded",
  "Manufacturing > Specialty > Opticians",
  "Manufacturing > Specialty > Photographic And Allied Products",
  "Manufacturing > Specialty > Pollution Control",
  "Manufacturing > Specialty > Dry Cells",
  "Manufacturing > Specialty > Razors & Blades",
  "Manufacturing > Specialty > Reservoirs & Tanks",
  "Manufacturing > Sports Goods > Sports Goods",
  "Manufacturing > Stationery > Office Stationery - Exports",
  "Manufacturing > Stationery > Office Stationery –Domestic",
  "Manufacturing > Textiles & Textile Products > Cotton Textiles",
  "Manufacturing > Textiles & Textile Products > Jute Textiles",
  "Manufacturing > Textiles & Textile Products > Textiles - Synthetic",
  "Manufacturing > Textiles & Textile Products > Woolen Textiles",
  "Manufacturing > Textiles & Textile Products > Bed & Table Linen",
  "Manufacturing > Textiles & Textile Products > Blankets, Carpets, Rugs & Mats",
  "Manufacturing > Textiles & Textile Products > Other Textiles",
  "Manufacturing > Textiles & Textile Products > Other Textiles Products",
  "Manufacturing > Textiles & Textile Products > Sacks & Bags",
  "Manufacturing > Textiles & Textile Products > Sanitary Towels",
  "Manufacturing > Textiles & Textile Products > Silk Textiles",
  "Manufacturing > Textiles & Textile Products > Textured Yarn",
  "Manufacturing > Transport Equipments > Locomotives",
  "Manufacturing > Transport Equipments > Railway Wagons",
  "Manufacturing > Transport Equipments > Ships, Boats Etc",
  "Manufacturing > Wires & Cables > Optical Fibres",
  "Manufacturing > Wires & Cables > Wires & Cables",
  "Manufacturing > Wood > Wood",
  "Manufacturing > Wood > Wood & Wood Products",
  "Trading > Abrasives & Grinding > Abrasives & Grinding",
  "Trading > Agricultural Corp > Coffee - Curing Works",
  "Trading > Agricultural Corp > Coffee - Trader",
  "Trading > Agricultural Corp > Floriculture",
  "Trading > Agricultural Corp > Spices/ Dry Fruits - Packaged Spices",
  "Trading > Agricultural Corp > Spices/Dry Fruits - Dry Fruits",
  "Trading > Agricultural Corp > Spices/Dry Fruits - Spices",
  "Trading > Agricultural Corp > Sugar - Wholesaler",
  "Trading > Agricultural Corp > Sugar -Distributor",
  "Trading > Agricultural Corp > Tea",
  "Trading > Agricultural Corp > Tobacco Tob Products",
  "Trading > Agricultural Corp > Other Agricultural Corp",
  "Trading > Agricultural Corp > Bio-Fuel",
  "Trading > Agricultural Corp > Rice",
  "Trading > Agricultural Corp > Seeds",
  "Trading > Agricultural Corp > Vegetables & Others",
  "Trading > Automobiles > 2 & 3 Wheelers",
  "Trading > Automobiles > Auto Ancillaries -Axies",
  "Trading > Automobiles > Auto Ancillaries -Clutches, Gears & Brakes",
  "Trading > Automobiles > Auto Ancillaries -General",
  "Trading > Automobiles > Auto Ancillaries -Lighting",
  "Trading > Automobiles > Auto Ancillaries -Rubber",
  "Trading > Bakery Products > Bakery Sweets - No Retail Shop",
  "Trading > Bakery Products > Bakery Sweets - With Own Retail Shop",
  "Trading > Bakery Products > Bakery Sweets - With Rented Retail Shop",
  "Trading > Bathroom Fittings > Bathroom Fittings- Branded",
  "Trading > Bathroom Fittings > Bathroom Fittings- Unbranded",
  "Trading > Bicycles > Cycle & Accessories",
  "Trading > Books,Newspapers,Periodicals & Cards > Publishing",
  "Trading > Breweries > Breweries",
  "Trading > Breweries > Distilleries",
  "Trading > Cement & Cement Products > Cement",
  "Trading > Cement & Cement Products > Cement Sheet",
  "Trading > Ceramics Tiles & Sanitary Wares > Ceramics Tiles & Sanitary Wares",
  "Trading > Chemicals > Fertilizers",
  "Trading > Chemicals > Organic & Inorganic Chemicals",
  "Trading > Chemicals > Pesticides",
  "Trading > Chemicals > Polymers",
  "Trading > Chemicals > Refractories & Intermediates",
  "Trading > Chemicals > Specialty Chemicals",
  "Trading > Chemicals > Adhesive",
  "Trading > Chemicals > Rectified Spirit",
  "Trading > Cocoa Products & Confectionery > Confectionery· Branded",
  "Trading > Cocoa Products & Confectionery > Confectionery· Unbranded",
  "Trading > Communication Equipment > Communication & Broadcasting",
  "Trading > Computer - Software & Hardware > Computer Hardware - Assembler",
  "Trading > Computer - Software & Hardware > Computer Hardware - Components/Spare Parts Dealer",
  "Trading > Computer - Software & Hardware > Computer Hardware - Retailer",
  "Trading > Computer - Software & Hardware > Computer Hardware - Unbranded Hardware",
  "Trading > Computer - Software & Hardware > Software & Erp",
  "Trading > Construction > Construction Equipment",
  "Trading > Domestic Appliances > Consumer Electronics - Unbranded Goods",
  "Trading > Domestic Appliances > Air-Conditioners & Refrigerators",
  "Trading > Drugs & Pharmaceuticals > Biotech",
  "Trading > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals . Bulk Drug/Apl",
  "Trading > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Composite",
  "Trading > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Exporter",
  "Trading > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Formulation",
  "Trading > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Research",
  "Trading > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Retailer",
  "Trading > Drugs & Pharmaceuticals > Medical Equipment",
  "Trading > Drugs & Pharmaceuticals > Medical Supplies - Disposables",
  "Trading > Drugs & Pharmaceuticals > Medical Supplies - Sl",
  "Trading > Drugs & Pharmaceuticals > Ayurvedic & Unani Herbs",
  "Trading > Dyes & Pigments > Dyes & Pigments",
  "Trading > Electrical Goods > Electrical Appliances/Components - Branded",
  "Trading > Electrical Goods > Electrical Appliances/Components - Unbranded",
  "Trading > Electrical Goods > Electrical Appliances/Components- Components Spare Part Dealer",
  "Trading > Electrical Goods > Insect Repellers",
  "Trading > Electrical Goods > Meter Electricity",
  "Trading > Electrical Goods > Electrical Machinery",
  "Trading > Entertainment & Refreshment > Cassettes & Cd",
  "Trading > Fmcg > Fmcg Food Product",
  "Trading > Fmcg > Fmcg Toileteries",
  "Trading > Food & Beverages > Bottled Water",
  "Trading > Food & Beverages > Non Alcoholic Beverages",
  "Trading > Food Processing > Food Processing",
  "Trading > Food Products > Dairy",
  "Trading > Food Products > Editable Oils &. Solvent Extracts",
  "Trading > Food Products > Marine Foods",
  "Trading > Food Products > Milling Products",
  "Trading > Food Products > Poultry & Meat Products -Hatchery",
  "Trading > Food Products > Poultry & Meat Products -Poultry Farm",
  "Trading > Food Products > Soya Bean Products",
  "Trading > Food Products > Bone Meal",
  "Trading > Food Products > Fats & Oils And Derived Products",
  "Trading > Food Products > Food Products",
  "Trading > Food Products > Salt",
  "Trading > Footwear > Footwear",
  "Trading > Fuel Dealers > Fuel Dealers",
  "Trading > Furniture & Fixtures > Home Furniture & Furnishing - Manufacture",
  "Trading > Furniture & Fixtures > Home Furniture & Furnishing - Manufacture And Retailer",
  "Trading > Gems & Jewellery > Gems & Jew Ellery",
  "Trading > Glass & Glass Products > Glass & Glass Products - Lab Ware",
  "Trading > Glass & Glass Products > Glass & Glass Products -Tableware",
  "Trading > Hardware Items > Kitchen & Sanitary Items",
  "Trading > Hardware Items > Screws, Bolts, Nuts Etc",
  "Trading > Domestic Appliances > Consumer Electronics -Components Spare Part Dealer",
  "Trading > Domestic Appliances > Consumer Electronics - Branded Goods",
  "Trading > Household Products > Inverter",
  "Trading > Household Products > Solar Appliances",
  "Trading > Industrial Equipement & Machinery > Bearings",
  "Trading > Industrial Equipement & Machinery > Compressors & Pump",
  "Trading > Industrial Equipement & Machinery > Fasteners",
  "Trading > Industrial Equipement & Machinery > Machine Tools",
  "Trading > Industrial Equipement & Machinery > Material Handling Equipments",
  "Trading > Industrial Equipement & Machinery > Motors & Generators",
  "Trading > Industrial Equipement & Machinery > Packaging - Machine Mfg",
  "Trading > Industrial Equipement & Machinery > Storage Batteries",
  "Trading > Industrial Equipement & Machinery > Tractors Dealers",
  "Trading > Industrial Equipement & Machinery > Welding Electrodes & Machinery- Machines",
  "Trading > Industrial Equipement & Machinery > Welding Electrodes &. Machinery–Electrodes",
  "Trading > Industrial Equipement & Machinery > Agricultural Implements",
  "Trading > Industrial Equipement & Machinery > Boilers & Turbines",
  "Trading > Industrial Equipement & Machinery > Brewery Machinery",
  "Trading > Industrial Equipement & Machinery > Caps & Lids",
  "Trading > Industrial Equipement & Machinery > Dairy Machinery",
  "Trading > Industrial Equipement & Machinery > Dusters / Sprayer",
  "Trading > Industrial Equipement & Machinery > Engines",
  "Trading > Industrial Equipement & Machinery > Gears",
  "Trading > Industrial Equipement & Machinery > Generators, Transformers & Switchgears - Parts",
  "Trading > Industrial Equipement & Machinery > Hand Pump",
  "Trading > Industrial Equipement & Machinery > Hand Tools",
  "Trading > Industrial Equipement & Machinery > Industrial Machinery - Others",
  "Trading > Industrial Equipement & Machinery > Instrument Cooling Fans",
  "Trading > Industrial Equipement & Machinery > Machinery Used In Food & Beverage Industries",
  "Trading > Industrial Equipement & Machinery > Mechinical & Electrical Equipement",
  "Trading > Industrial Equipement & Machinery > Metal Rolling Machines",
  "Trading > Industrial Equipement & Machinery > Mining, Construction & Earth Moving Machinery",
  "Trading > Industrial Equipement & Machinery > Non-Electrical Machinery",
  "Trading > Industrial Equipement & Machinery > Power Tillers",
  "Trading > Industrial Equipement & Machinery > Pressure Vessels",
  "Trading > Industrial Equipement & Machinery > Printing Machinery",
  "Trading > Industrial Equipement & Machinery > Rice Mill Machinery",
  "Trading > Industrial Equipement & Machinery > Rubber & Plastic Products Machinery",
  "Trading > Industrial Equipement & Machinery > Rubber Manufacturing Machinery",
  "Trading > Industrial Equipement & Machinery > Saw Blades",
  "Trading > Industrial Equipement & Machinery > Sewing Machines",
  "Trading > Industrial Equipement & Machinery > Sugar Manufacturing Machinery",
  "Trading > Industrial Equipement & Machinery > Transmission Towers & Structurals",
  "Trading > Industrial Equipement & Machinery > Transport Equipment",
  "Trading > Industrial Equipement & Machinery > Valves",
  "Trading > Industrial Equipement & Machinery > Weaving Machines",
  "Trading > Industrial Gases & Oil > Industrial Gases",
  "Trading > Leather > Leather & Leather Product",
  "Trading > Metal Products > Aluminum & Aluminum Products - Extruded Products",
  "Trading > Metal Products > Aluminum & Aluminum Products - Wires & Foils",
  "Trading > Metal Products > Copper & Copper Products",
  "Trading > Metal Products > Iron And Steel",
  "Trading > Metal Products > Aluminum & Aluminum Products - Others",
  "Trading > Metal Products > Ferro Alloys Products",
  "Trading > Metal Products > Metalloys Products",
  "Trading > Metal Products > Non Metallic Mineral Products",
  "Trading > Metal Products > Non-Ferrous Metals",
  "Trading > Mining > Coal & Lignite",
  "Trading > Mining > Metallic Minerals",
  "Trading > Mining > Minerals & Energy Sources",
  "Trading > Mining > Non Metallic Minerals",
  "Trading > Other Industries > Other Industries",
  "Trading > Packaging > Packaging - Foil Packaging",
  "Trading > Packaging > Packaging - Glass Container",
  "Trading > Packaging > Packaging - Paper Packaging",
  "Trading > Packaging > Packaging- Plastic Containers",
  "Trading > Packaging > Gas Cylinders / Containers",
  "Trading > Paints & Varnishes > Paints & Varnishes",
  "Trading > Paper & Paper Products > Paper & Paper Products",
  "Trading > Petrolium Products > Lubricants - Branded",
  "Trading > Petrolium Products > Lubricants -Unbranded",
  "Trading > Plastic > Plastic & Plastic Products - Branded",
  "Trading > Plastic > Plastic & Plastic Products - Commercial",
  "Trading > Plastic > Plastic & Plastic Products - Engineering",
  "Trading > Plastic > Plastic & Plastic Products - Unbranded",
  "Trading > Plastic > Film",
  "Trading > Plastic > Plastic & Plastic Products - Household",
  "Trading > Plastic > Polyester Film",
  "Trading > Readymade Garments > Apparels",
  "Trading > Rubber > Rubber Industry",
  "Trading > Specialty > Clocks &Watches",
  "Trading > Specialty > Luggage - Branded",
  "Trading > Specialty > Luggage - Unbranded",
  "Trading > Specialty > Opticians",
  "Trading > Specialty > Photographic And Allied Products",
  "Trading > Specialty > Pollution Control",
  "Trading > Specialty > Dry Cells",
  "Trading > Specialty > Razors & Blades",
  "Trading > Specialty > Reservoirs & Tanks",
  "Trading > Sports Goods > Sports Goods",
  "Trading > Stationery > Office Stationery - Exports",
  "Trading > Stationery > Office Stationery –Domestic",
  "Trading > Telecommunication Services > Telecom Distributor - Accessories",
  "Trading > Telecommunication Services > Telecom Distributor - Handsets",
  "Trading > Telecommunication Services > Telecom Networking Equipment",
  "Trading > Textiles & Textile Products > Cotton Textiles",
  "Trading > Textiles & Textile Products > Jute Textiles",
  "Trading > Textiles & Textile Products > Textiles - Synthetic",
  "Trading > Textiles & Textile Products > Woolen Textiles",
  "Trading > Textiles & Textile Products > Bed & Table Linen",
  "Trading > Textiles & Textile Products > Blankets, Carpets, Rugs & Mats",
  "Trading > Textiles & Textile Products > Other Textiles",
  "Trading > Textiles & Textile Products > Other Textiles Products",
  "Trading > Textiles & Textile Products > Sacks & Bags",
  "Trading > Textiles & Textile Products > Sanitary Towels",
  "Trading > Textiles & Textile Products > Silk Textiles",
  "Trading > Textiles & Textile Products > Textured Yarn",
  "Trading > Transport Equipments > Locomotives",
  "Trading > Transport Equipments > Railway Wagons",
  "Trading > Transport Equipments > Ships, Boats Etc",
  "Trading > Tyres & Tubes > Tyres",
  "Trading > Wires & Cables > Optical Fibres",
  "Trading > Wires & Cables > Wires & Cables",
  "Trading > Wood > Wood",
  "Trading > Wood > Wood & Wood Products",
  "Service > Animation > Animation",
  "Service > Automobiles > Car Rental Services",
  "Service > Automobiles > Lcvs Hcvs - Commercial Vehicles Dealer",
  "Service > Automobiles > Passenger Car Dealers",
  "Service > Bathroom Fittings > Bathroom Fittings- Branded",
  "Service > Bathroom Fittings > Bathroom Fittings- Unbranded",
  "Service > Books,Newspapers,Periodicals & Cards > Publishing",
  "Service > Business Consultancy > Brokerage Houses",
  "Service > Business Consultancy > Ites/ Call Centers - Kpo",
  "Service > Business Consultancy > Ites/ Call. Center- Bpo",
  "Service > Business Consultancy > Assets Financing Services",
  "Service > Business Consultancy > Business & Assets Management Services",
  "Service > Business Consultancy > Database Services",
  "Service > Business Consultancy > Event Managemennt Services",
  "Service > Business Consultancy > Financial & Leasing Services",
  "Service > Business Consultancy > Housing Finance Services",
  "Service > Business Consultancy > Management Consultancy Services",
  "Service > Business Consultancy > Market Research & Public Opinion Polling",
  "Service > Business Consultancy > Medical Transcription",
  "Service > Business Consultancy > Membership Organisation",
  "Service > Business Consultancy > Nbfs",
  "Service > Business Consultancy > Other Communication Services",
  "Service > Business Consultancy > Placement & Requipment",
  "Service > Business Consultancy > R&D Services",
  "Service > Computer - Software & Hardware > Computer - Education",
  "Service > Computer - Software & Hardware > Computer Hardware - Assembler",
  "Service > Computer - Software & Hardware > Computer Hardware - Components/Spare Parts Dealer",
  "Service > Computer - Software & Hardware > Computer Hardware - Retailer",
  "Service > Construction > Construction",
  "Service > Education > Education Consulting",
  "Service > Electricity Distribution > Power Transmission Line Services",
  "Service > Electricity Generation > Electricity Energy",
  "Service > Electricity Generation > Solar Energy",
  "Service > Electricity Generation > Thermal Electricity",
  "Service > Electricity Generation > Wind Energy",
  "Service > Entertainment & Refreshment > Recreation & Amusement Parks",
  "Service > Exhibition Of Films > Marketing Of Telefilms/Serials/Tv Programme",
  "Service > Exhibition Of Films > Motion Picture",
  "Service > Fooding & Lodging > Hotel & Restaurants",
  "Service > Gems & Jewellery > Gems & Jew Ellery",
  "Service > Health Services > Health Centers/ Hospitals - Primary",
  "Service > Health Services > Health Centers/ Hospitals - Secondary",
  "Service > Health Services > Health Centre/Hospitals Tertiary",
  "Service > Health Services > Hospital & Diagnostic Centers",
  "Service > Media > Advertising",
  "Service > Media > Media",
  "Service > Mining > Marble & Granite - Import/ Export",
  "Service > Mining > Marble & Granite -Domestic",
  "Service > Other Industries > Other Industries",
  "Service > Other Services > Renting Services",
  "Service > Petrolium Products > Lpg Storage & Distribution",
  "Service > Professional Services > Architect Firms",
  "Service > Professional Services > Legal Services",
  "Service > Professional Services > Other Professionals",
  "Service > Professional Services > Tax & Audit",
  "Service > Professional Services > Technical Consultancy & Engineering Services",
  "Service > Repair & Maintenance > Maintenance Of Buildings",
  "Service > Repair & Maintenance > Plumbing & Allied Services",
  "Service > Repair & Maintenance > Repair Services",
  "Service > Specialty > Oil Drilling & Allied Services",
  "Service > Specialty > Photographic And Allied Products",
  "Service > Specialty > Public Relations",
  "Service > Specialty > Photocopiers & Services",
  "Service > Telecommunication Services > Cellular Mobile Phone Services",
  "Service > Telecommunication Services > Communicaton Services",
  "Service > Telecommunication Services > Internet Services",
  "Service > Telecommunication Services > Wireless Infrastructure Services",
  "Service > Tourism > Tours & Travel Services - Package Tours",
  "Service > Tourism > Tours & Travel Services -Iata Commission",
  "Service > Transport & Logistics Services > Courier",
  "Service > Transport & Logistics Services > Courier - Domestic & International.",
  "Service > Transport & Logistics Services > Good Transport Services -Hire Vehicles",
  "Service > Transport & Logistics Services > Good Transport Services -Owns Vehicles",
  "Service > Transport & Logistics Services > Airline Tranport Services – Freight",
  "Service > Transport & Logistics Services > Airline Tranport Services – Passenger",
  "Service > Transport & Logistics Services > Good Transport Services –Air",
  "Service > Transport & Logistics Services > Railway Transport",
  "Service > Transport & Logistics Services > Shipping Transport Services",
  "Service > Warehouse > Storage & Warehousing",
]

# AUTO-GENERATED from industry_margin_table.csv - do not hand-edit
# Composite label => margin % (0-100). Used by Eligibility Check AST only.
# (legacy banking FOIR helpers removed - Assessment Program FOIR lives in Eligibility/BRE).
eligibility_industry_margin_pct_by_label = %{
  "Wholesale and retail trade > Sale and maintenance of motor vehicle and motorcycles > Sale of all kinds of parts and accessories of motor vehicles" => 15,
  "Wholesale and retail trade > wholesale trade and commision trade > Textile , clothing and footwear and other household goods" => 8,
  "Wholesale and retail trade > Retail Trade > Retail shops, kiranas, bakery and general merchandise shops" => 14,
  "Wholesale and retail trade > Retail Trade > Any Specialized shops: Medical shops, stationery, appliance" => 12,
  "Manufacturing > Food products and beverages > Meat; slaughtering , preparation and preservation and refining" => 8,
  "Manufacturing > Food products and beverages > Fish; procesing , canning , freezing , preservation,crustacean" => 8,
  "Manufacturing > Food products and beverages > Fruits and vegetables; processing canning and preservation of fruits and vegatables (includes juice, concentrates, squashes, pickles,chutneys, murabbas)" => 10,
  "Manufacturing > Food products and beverages > Oil and Fats; manufacture of vegetable / animal oil and fats (incudes hydrogenated oils, vanaspathi, ghee, mustard oil,sesame seed oil,sunflower oil)" => 6.5,
  "Manufacturing > Food products and beverages > Dairy products; milk powder, ice cream powder, condensed milk, baby milk foods, butter, ghee, cream,cheese, khoya, ice cream, kulfi, chilling of milk etc.,)" => 10,
  "Manufacturing > Food products and beverages > Grain mill products; rice , flour and dal milling , husking , flour chakkies,girinding of grains, cornflakes, bread making, cake making" => 7,
  "Manufacturing > Food products and beverages > Animal feed" => 6,
  "Manufacturing > Food products and beverages > Manufacture of confectionary, bakery products, biscuits,cakes, pastries, cocoa and chocolates, sugar candies,chewing gums" => 9.5,
  "Manufacturing > Food products and beverages > Manufacture of indigenous sugar, boora, gur, khandsari" => 7.5,
  "Manufacturing > Food products and beverages > Tea processing and blending" => 9,
  "Manufacturing > Food products and beverages > Coffee curing, roasting,grinding and blending" => 9,
  "Manufacturing > Food products and beverages > Processing of edible nuts" => 7,
  "Manufacturing > Food products and beverages > Grinding / mixing of spices, papads, appalam, egg powder, sambar powder, bisibelebath powder etc.," => 7,
  "Manufacturing > Manufacture of Textiles > Cotton textile; Preparation and spinning of cotton fibre, weaving, yan making (includes bleaching , dyeing, calendaring, napping, shrinking and printing etc)" => 8,
  "Manufacturing > Manufacture of Textiles > Jute and nature fibre; Preparation , pressing, bailing, spinning and weaving" => 10,
  "Manufacturing > Manufacture of Textiles > Silk and synthetic tectile; Preparation and spinning of silk, rayon, nylon, terene, artsilk etc." => 8,
  "Manufacturing > Manufacture of Textiles > Woolen textiles; Cleaning , bailing , processing , spinning, finishing, blending and manufacture of wool fabrics" => 8,
  "Manufacturing > Manufacture of Textiles > Handloom and khadi" => 8,
  "Manufacturing > Manufacture of Textiles > Manufacture of other textile and textile goods, please specify" => 8,
  "Manufacturing > Manufacture of wearing apparel > Manufacture of wearing apparel, ready made garments" => 11.5,
  "Manufacturing > Manufacture of wearing apparel > Manufacture of khadi garments" => 9.5,
  "Manufacturing > Manufacture of wearing apparel > Other types of wea wearing apparel, please specify" => 10,
  "Manufacturing > Manufacture of leather and Leather products > Tanning, curing , finishing, embossing and dressing of leather" => 8,
  "Manufacturing > Manufacture of leather and Leather products > Manufacture of leather and leather products (Except foodwear)" => 9.5,
  "Manufacturing > Manufacture of footwear > Manufacture of leather food wear" => 7.5,
  "Manufacturing > Manufacture of footwear > Manufacture of all other types of footwear saw milling and planking of wood, wood flooring , plywood, wooden" => 9.5,
  "Manufacturing > Manufacture of wood and products > containers (including cane , bamboo, willow) etc" => 12,
  "Manufacturing > Manufacture of paper and paper products > Corrugated paper and paper board, paper cups, saucers, plates etc" => 6,
  "Manufacturing > Manufacture of plastic and plastic products > Manufacture of plastic and plastic items, synthetic rubbers, polyurethene, polvmers" => 7.5,
  "Manufacturing > Manufacture of chemical and chemical products > Manufacture of Soaps, detergents,dental hygeine, toiletries,shampoo" => 5.5,
  "Manufacturing > Manufacture of chemical and chemical products > Manufacture of matches, fireworks,agarbattis,beedi rollers" => 7.5,
  "Manufacturing > Manufacture of rubber and rubber products > Manufacture of rubber tyres, tubes, tyre parts" => 6.5,
  "Manufacturing > Manufacture of rubber and rubber products > Manufacture of other rubber products like plates, sheets, strips, rods, tubes, conveyor, baloons, hot water bags etc" => 7.5,
  "Manufacturing > Manufacture of mineral products > Manufacture of ceramic ware - procetain, earthen ware, tableware, sanitaryware" => 9.5,
  "Manufacturing > Manufacture of mineral products > Cutting, shiaping and finishing of stone" => 10,
  "Manufacturing > Manufacture of metal products > Manufacture of cutlery, hand tools, small tools, general and domestic harware" => 7.5,
  "Manufacturing > Manufacture of machinery > Manufacture of machine tools" => 7.5,
  "Manufacturing > Manufacture of machinery > Manufacture of machinery for food and beverage processing" => 7.5,
  "Manufacturing > Manufacture of machinery > Manufacture of machinery for textile, apparel and leather production" => 8,
  "Manufacturing > Manufacture of machinery > Manufacture of light agricultural machinery (ploughs, harrows, weeders, hoes, spreader etc)" => 7.5,
  "Manufacturing > Manufacture of electrical machinery > Manufacture of electric motors , generators and transformers" => 6.5,
  "Manufacturing > Manufacture of electrical machinery > Manufacture of electricity distribution and control apparatus, board, panels,consoles, cabinets" => 7.5,
  "Manufacturing > Manufacture of electrical machinery > Manufacture of insulated wire and cables, optical fibre cables" => 8.5,
  "Manufacturing > Manufacture of electrical machinery > Manufacture of accumulators, primary cells and primary batteries" => 7.5,
  "Manufacturing > Manufacture of electrical machinery > Manufacture of electric lamps and lighting equipments" => 7.5,
  "Manufacturing > Manufacture of electrical machinery > Manufacture of other electrical equipments, please specify" => 6.5,
  "Manufacturing > Manufacture of communication equipments > Electronic goods and components, communication recievers etc" => 10,
  "Manufacturing > Manufacture of vehicle parts > Manufacture of parts and accessories(Brakers,gearbox, axles, road wheels,suspensions, absorbersetc)" => 7.5,
  "Manufacturing > Manufacture of vehicle parts > Manufacture of bullock carts,pushcarts, tongas and hand craft" => 7.5,
  "Manufacturing > Other Manufacturing > Manufacture of furniture and fixtures of wood,cane etc.," => 9.5,
  "Manufacturing > Other Manufacturing > Manufacture of sports and athietic goods" => 7.5,
  "Manufacturing > Other Manufacturing > Manufacture of games and toys" => 9.5,
  "Manufacturing > Other Manufacturing > Manufacture of stationery articles like pens, pencils, stamps, printer ribbons, etc" => 5.5,
  "Manufacturing > Other Manufacturing > Brooms,brushes, floor sweepers,mops,feather dusters,umbrellas, walking sticks,whips,riding crops,buttons,fasteners,combs,hair slides,flasks and articles of personaluse" => 10,
  "Manufacturing > Other Manufacturing > others, please specify" => 8,
  "Manufacturing > Recycling > Recycling of metal and non metal waste and scrap" => 10,
  "Construction > Construction > General residential construction (including contractors)" => 15,
  "Construction > Construction > General Non residential construction (including contractors)" => 15,
  "Construction > Construction > Specialised construction(including contractors)" => 15,
  "Electricity, Gas and Water > Collection, purification and distribution > Collection, purification and distribution of water" => 15,
  "Wholesale and Retail > Sale and maintenance of motor vehicle > sale of all kinds of motor vehicels" => 4,
  "Wholesale and Retail > Sale and maintenance of motor vehicle > sale of all kinds of parts and accessories of motor vehicles (Wholesale)" => 8,
  "Wholesale and Retail > Sale and maintenance of motor vehicle > sale of all kinds of parts and accessories of motor vehicles (Retail)" => 12,
  "Wholesale and Retail > Sale and maintenance of motor vehicle > Retail sale of automotive fuel" => 3,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Commision agents, brokers (excluding House broker)" => 1,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Food procurement" => 7,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Food Grains" => 7,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Food and beverages (includes fruits and vegetables, dairy products, eggs, meat, fish, sugar, bakery producrts, coffee, tea" => 10,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Seeds, agricultural raw material and live animals" => 8,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Diamonds, Gems and Jewellery" => 5,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Pharmaceutical and medical goods" => 8,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Textile, clothing and footwear and other household goods (wholesale)" => 8,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Textile, clothing and footwear and other household goods (retailers)" => 15,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Textile, clothing and footwear and other household goods (Stockist)" => 6,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Cotton" => 8,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Jute and Mesta" => 8,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Fertilizers and pesticides" => 8,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Wholesale of solid, liquid and gaseous related products (includes petrol pumps and LPG gas agency" => 3,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Wholesale of metals and metal ores" => 7,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > wholesale of construction materials, hardware, plumbing and heating equipments and suppliers" => 7,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Wholesale of other intermediate products, waste and scrap dealers" => 6,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Agricultural machinery and equipment" => 8,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Machinery, Equipment and Supplies" => 8,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Leather, Carpets" => 10,
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Other wholesale goods: please specify" => 5,
  "Wholesale and Retail > Retail Trade > Retail shops, kiranas, bakery and general merchandise shops (wholesale)" => 10,
  "Wholesale and Retail > Retail Trade > Retail shops, kiranas, bakery and general merchandise shops (Retailers)" => 13,
  "Wholesale and Retail > Retail Trade > Retail shops, kiranas, bakery and general merchandise shops (Stockist)" => 7,
  "Wholesale and Retail > Retail Trade > Sale of fertilizers and pesticides" => 12,
  "Wholesale and Retail > Retail Trade > Retail sale of seeds" => 10,
  "Wholesale and Retail > Retail Trade > Retail sale of agricultural implements and machinery" => 10,
  "Wholesale and Retail > Retail Trade > Retail sale of diamonds, gems and jewellery" => 10,
  "Wholesale and Retail > Retail Trade > Retail sale of construction materials, hardware paints and glass" => 12,
  "Wholesale and Retail > Retail Trade > Any specialized shops: Medical shops, stationery, appliance shop, bookstores, games and toys, textiles etc (wholesale)" => 8,
  "Wholesale and Retail > Retail Trade > Any specialized shops: Medical shops, stationery, appliance shop, bookstores, games and toys, textiles etc (Retailers)" => 12,
  "Wholesale and Retail > Retail Trade > Any specialized shops: Medical shops, stationery, appliance shop, bookstores, games and toys, textiles etc (Stockist)" => 8,
  "Wholesale and Retail > Retail Trade > Retail sale of agricultural produce (coconut, flowers, fruits and vegetables, meat etc)" => 15,
  "Tourism, Hotels and Tourism > Tourism, Hotels and Restaurants > Hotels, Motels and Resorts" => 18,
  "Tourism, Hotels and Tourism > Tourism, Hotels and Restaurants > Restaurants and canteens" => 20,
  "Tourism, Hotels and Tourism > Tourism, Hotels and Restaurants > Travel agencies and tour operators" => 15,
  "Transport, Storage > Land Transport > Bus Operator" => 15,
  "Transport, Storage > Water Transport > Sea and coastal water transport" => 10,
  "Transport, Storage > Water Transport > Inland water transport" => 10,
  "Post and Telecommunications > Post and Telecommunications > Post and courier services" => 8,
  "Post and Telecommunications > Post and Telecommunications > Internet cafes, TV cable operators, internet service providers" => 10,
  "Post and Telecommunications > Post and Telecommunications > Cellular phones, SIM card dealers" => 8,
  "Real Estate > Real Estate Activities > Real Estate agents and brokers" => 10,
  "Information and Technology > IT and IT related > IT hardware manufacture" => 9.5,
  "Information and Technology > IT and IT related > Software publishing" => 12,
  "Information and Technology > IT and IT related > Software consultancy and supply" => 15,
  "Information and Technology > IT and IT related > IT placement services" => 15,
  "Information and Technology > IT and IT related > Other computer related activities" => 12,
  "Information and Technology > IT and IT related > BPO, call centre, IT enabled services" => 15,
  "Other Business Activities > Other Business Activities > Professional services (chartered accountants, cost accountants, company secretaries" => 20,
  "Other Business Activities > Other Business Activities > Architectural, engineering and other technical activities" => 20,
  "Other Business Activities > Other Business Activities > Advertising, pblicity agents, news reporter" => 18,
  "Other Business Activities > Other Business Activities > Labour recruitment services (Maid, security guard etc)" => 50,
  "Other Business Activities > Other Business Activities > Investigation and security activities (FCU check personnel)" => 15,
  "Other Business Activities > Other Business Activities > Bank collection agents" => 15,
  "Education > Education > Primary and Secondary Education" => 18,
  "Education > Education > Higher Education" => 19,
  "Education > Education > Technical and Vocational Education" => 20,
  "Health social welfare > Medical and Health services > Hospital and Clinics (Include asylums, sanatories rehab centres etc)" => 15,
  "Health social welfare > Medical and Health services > Doctors, Surgeons, medical Practioners, Nurses, ambulance services (Alopathy, Ayurveda, Homeopathy, Unani)" => 20,
  "Health social welfare > Medical and Health services > Veterinary doctors and activities" => 15,
  "Health social welfare > Medical and Health services > Others: please specify" => 10,
  "Other Service Activities > Artisans and Craftman > Carpenters" => 15,
  "Other Service Activities > Artisans and Craftman > Masons and contruction labour and painter" => 15,
  "Other Service Activities > Artisans and Craftman > Brickmaker" => 10,
  "Other Service Activities > Artisans and Craftman > Potter" => 15,
  "Other Service Activities > Artisans and Craftman > Trailor" => 18,
  "Other Service Activities > Artisans and Craftman > Jewellers" => 15,
  "Other Service Activities > Artisans and Craftman > Hair-dressers" => 20,
  "Other Service Activities > Artisans and Craftman > Black-Smith" => 18,
  "Other Service Activities > Artisans and Craftman > Cobbler" => 18,
  "Other Service Activities > Artisans and Craftman > Waherman and Laundry" => 15,
  "Other Service Activities > Artisans and Craftman > Plumber" => 18,
  "Other Service Activities > Artisans and Craftman > Electrician" => 18,
  "Other Service Activities > Artisans and Craftman > Weaver" => 15,
  "Other Service Activities > Artisans and Craftman > Handicrafts" => 12,
  "Other Service Activities > Personal Services > Saloon and Beauty Parlor" => 12,
  "Other Service Activities > Personal Services > Photographer and photo studios" => 10,
  "Other Service Activities > Personal Services > Purohits and religious practitioners" => 15,
  "Other Service Activities > Personal Services > child care services, creche" => 18,
  "Repair and Maintenance Services > Repair and Maintenance Services > Maintenance and repair of motor vehicles" => 20,
  "Repair and Maintenance Services > Repair and Maintenance Services > Repair of personal and household goods (TV, Fridge, AC, Washing machine etc.,)" => 18,
  "Repair and Maintenance Services > Repair and Maintenance Services > Repair of office, accounting and computer machinery (Hardware and software)" => 15,
  "Repair and Maintenance Services > Repair and Maintenance Services > Maintenance and repair of mobiles, telephones and other communication equipment" => 18,
  "Wholesale and Retail > Retail Trade > Retail sale of plywoods" => 13,
  "Wholesale and Retail > Retail Trade > Retail sale" => 12,
  "Manufacturing > Abrasives & Grinding > Abrasives & Grinding" => 12.7,
  "Manufacturing > Agricultural Corp > Coffee - Curing Works" => 11.85,
  "Manufacturing > Agricultural Corp > Coffee - Trader" => 1.75,
  "Manufacturing > Agricultural Corp > Floriculture" => 8.75,
  "Manufacturing > Agricultural Corp > Spices/Dry Fruits - Spices" => 7.51,
  "Manufacturing > Agricultural Corp > Starches" => 13.12,
  "Manufacturing > Agricultural Corp > Sugar -Distributor" => 10.24,
  "Manufacturing > Agricultural Corp > Tea" => 13.83,
  "Manufacturing > Agricultural Corp > Tobacco Tob Products" => 7.82,
  "Manufacturing > Agricultural Corp > Other Agricultural Corp" => 6.7,
  "Manufacturing > Agricultural Corp > Bio-Fuel" => 9.16,
  "Manufacturing > Agricultural Corp > Rice" => 12.24,
  "Manufacturing > Agricultural Corp > Seeds" => 6.38,
  "Manufacturing > Agricultural Corp > Vegetables & Others" => 5.97,
  "Manufacturing > Automobiles > Auto Ancillaries -Axies" => 6.5,
  "Manufacturing > Automobiles > Auto Ancillaries -Clutches, Gears & Brakes" => 11.7,
  "Manufacturing > Automobiles > Auto Ancillaries -General" => 11.72,
  "Manufacturing > Automobiles > Auto Ancillaries -Lighting" => 8.6,
  "Manufacturing > Automobiles > Auto Ancillaries -Rubber" => 3.16,
  "Manufacturing > Bakery Products > Bakery Sweets - No Retail Shop" => 5.62,
  "Manufacturing > Bakery Products > Bakery Sweets - With Own Retail Shop" => 5.62,
  "Manufacturing > Bakery Products > Bakery Sweets - With Rented Retail Shop" => 5.62,
  "Manufacturing > Bathroom Fittings > Bathroom Fittings- Branded" => 10,
  "Manufacturing > Bathroom Fittings > Bathroom Fittings- Unbranded" => 10,
  "Manufacturing > Bicycles > Cycle & Accessories" => 10.7,
  "Manufacturing > Books,Newspapers,Periodicals & Cards > Publishing" => 10,
  "Manufacturing > Breweries > Breweries" => 9.09,
  "Manufacturing > Breweries > Distilleries" => 9.09,
  "Manufacturing > Cement & Cement Products > Cement" => 14.09,
  "Manufacturing > Cement & Cement Products > Cement Sheet" => 9.92,
  "Manufacturing > Ceramics Tiles & Sanitary Wares > Ceramics Tiles & Sanitary Wares" => 12.87,
  "Manufacturing > Chemicals > Fertilizers" => 11.31,
  "Manufacturing > Chemicals > Organic & Inorganic Chemicals" => 12.47,
  "Manufacturing > Chemicals > Pesticides" => 10.44,
  "Manufacturing > Chemicals > Polymers" => 8.61,
  "Manufacturing > Chemicals > Refractories & Intermediates" => 14.23,
  "Manufacturing > Chemicals > Specialty Chemicals" => 12.8,
  "Manufacturing > Chemicals > Adhesive" => 8.38,
  "Manufacturing > Chemicals > Rectified Spirit" => 5.67,
  "Manufacturing > Cocoa Products & Confectionery > Confectionery· Branded" => 3,
  "Manufacturing > Cocoa Products & Confectionery > Confectionery· Unbranded" => 3,
  "Manufacturing > Communication Equipment > Communication & Broadcasting" => 4.76,
  "Manufacturing > Construction > Construction Equipment" => 13.16,
  "Manufacturing > Domestic Appliances > Consumer Electronics - Unbranded Goods" => 10.22,
  "Manufacturing > Domestic Appliances > Air-Conditioners & Refrigerators" => 11.84,
  "Manufacturing > Drugs & Pharmaceuticals > Biotech" => 27.37,
  "Manufacturing > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals . Bulk Drug/Apl" => 13.5,
  "Manufacturing > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Composite" => 12.28,
  "Manufacturing > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Formulation" => 14.98,
  "Manufacturing > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Research" => 14.98,
  "Manufacturing > Drugs & Pharmaceuticals > Medical Equipment" => 14.95,
  "Manufacturing > Drugs & Pharmaceuticals > Medical Supplies - Disposables" => 7.5,
  "Manufacturing > Drugs & Pharmaceuticals > Medical Supplies - Sl" => 10,
  "Manufacturing > Drugs & Pharmaceuticals > Pharma Machinery" => 8.32,
  "Manufacturing > Drugs & Pharmaceuticals > Ayurvedic & Unani Herbs" => 10.54,
  "Manufacturing > Dyes & Pigments > Dyes & Pigments" => 8.98,
  "Manufacturing > Electrical Goods > Electrical Appliances/Components - Branded" => 6.62,
  "Manufacturing > Electrical Goods > Electrical Appliances/Components - Unbranded" => 10.92,
  "Manufacturing > Electrical Goods > Electrical Appliances/Components- Components Spare Part Dealer" => 11.44,
  "Manufacturing > Electrical Goods > Insect Repellers" => 19.07,
  "Manufacturing > Electrical Goods > Meter Electricity" => 11.19,
  "Manufacturing > Electrical Goods > Electrical Machinery" => 12.9,
  "Manufacturing > Exhibition Of Films > Motion Picture" => 10.45,
  "Manufacturing > Fmcg > Fmcg Food Product" => 7,
  "Manufacturing > Fmcg > Fmcg Toileteries" => 11.82,
  "Manufacturing > Food & Beverages > Bottled Water" => 11.89,
  "Manufacturing > Food & Beverages > Non Alcoholic Beverages" => 15.1,
  "Manufacturing > Food Processing > Food Processing" => 9.24,
  "Manufacturing > Food Products > Dairy" => 5.12,
  "Manufacturing > Food Products > Editable Oils &. Solvent Extracts" => 4.27,
  "Manufacturing > Food Products > Milling Products" => 5.74,
  "Manufacturing > Food Products > Poultry & Meat Products -Hatchery" => 9.78,
  "Manufacturing > Food Products > Poultry & Meat Products -Poultry Farm" => 9.78,
  "Manufacturing > Food Products > Soya Bean Products" => 3.36,
  "Manufacturing > Food Products > Bone Meal" => 10.51,
  "Manufacturing > Food Products > Fats & Oils And Derived Products" => 3.09,
  "Manufacturing > Food Products > Food Products" => 20.01,
  "Manufacturing > Food Products > Salt" => 9.84,
  "Manufacturing > Footwear > Footwear" => 10.78,
  "Manufacturing > Furniture & Fixtures > Home Furniture & Furnishing - Manufacture" => 10.98,
  "Manufacturing > Furniture & Fixtures > Home Furniture & Furnishing - Manufacture And Retailer" => 10.98,
  "Manufacturing > Gems & Jewellery > Gems & Jew Ellery" => 7.36,
  "Manufacturing > Glass & Glass Products > Glass & Glass Products - Lab Ware" => 10.96,
  "Manufacturing > Glass & Glass Products > Glass & Glass Products -Tableware" => 12.57,
  "Manufacturing > Hardware Items > Kitchen & Sanitary Items" => 11.99,
  "Manufacturing > Hardware Items > Screws, Bolts, Nuts Etc" => 14.64,
  "Manufacturing > Domestic Appliances > Consumer Electronics -Components Spare Part Dealer" => 12.97,
  "Manufacturing > Household Products > Inverter" => 5.84,
  "Manufacturing > Household Products > Solar Appliances" => 13.28,
  "Manufacturing > Industrial Equipement & Machinery > Bearings" => 15.47,
  "Manufacturing > Industrial Equipement & Machinery > Compressors & Pump" => 14.29,
  "Manufacturing > Industrial Equipement & Machinery > Fasteners" => 10.58,
  "Manufacturing > Industrial Equipement & Machinery > Industrial Furnaces" => 26.12,
  "Manufacturing > Industrial Equipement & Machinery > Machine Tools" => 13.31,
  "Manufacturing > Industrial Equipement & Machinery > Material Handling Equipments" => 8.55,
  "Manufacturing > Industrial Equipement & Machinery > Motors & Generators" => 12.15,
  "Manufacturing > Industrial Equipement & Machinery > Packaging - Machine Mfg" => 8.49,
  "Manufacturing > Industrial Equipement & Machinery > Precision Dies & Parts" => 10,
  "Manufacturing > Industrial Equipement & Machinery > Storage Batteries" => 11.48,
  "Manufacturing > Industrial Equipement & Machinery > Textiles Machinery" => 13.27,
  "Manufacturing > Industrial Equipement & Machinery > Transformers" => 8.31,
  "Manufacturing > Industrial Equipement & Machinery > Welding Electrodes & Machinery- Machines" => 17.26,
  "Manufacturing > Industrial Equipement & Machinery > Welding Electrodes &. Machinery–Electrodes" => 11.4,
  "Manufacturing > Industrial Equipement & Machinery > Agricultural Implements" => 8.85,
  "Manufacturing > Industrial Equipement & Machinery > Boilers & Turbines" => 11.99,
  "Manufacturing > Industrial Equipement & Machinery > Brewery Machinery" => 13.42,
  "Manufacturing > Industrial Equipement & Machinery > Caps & Lids" => 16.53,
  "Manufacturing > Industrial Equipement & Machinery > Dairy Machinery" => 8.73,
  "Manufacturing > Industrial Equipement & Machinery > Dusters / Sprayer" => 7.58,
  "Manufacturing > Industrial Equipement & Machinery > Engines" => 14.97,
  "Manufacturing > Industrial Equipement & Machinery > Gears" => 10.8,
  "Manufacturing > Industrial Equipement & Machinery > Generators, Transformers & Switchgears - Parts" => 9.81,
  "Manufacturing > Industrial Equipement & Machinery > Hand Pump" => 12.47,
  "Manufacturing > Industrial Equipement & Machinery > Hand Tools" => 10.54,
  "Manufacturing > Industrial Equipement & Machinery > Industrial Machinery - Others" => 11.97,
  "Manufacturing > Industrial Equipement & Machinery > Instrument Cooling Fans" => 7.23,
  "Manufacturing > Industrial Equipement & Machinery > Machinery Used In Food & Beverage Industries" => 17.43,
  "Manufacturing > Industrial Equipement & Machinery > Mechinical & Electrical Equipement" => 1.26,
  "Manufacturing > Industrial Equipement & Machinery > Metal Rolling Machines" => 20.69,
  "Manufacturing > Industrial Equipement & Machinery > Mining, Construction & Earth Moving Machinery" => 15.6,
  "Manufacturing > Industrial Equipement & Machinery > Non-Electrical Machinery" => 12.75,
  "Manufacturing > Industrial Equipement & Machinery > Power Tillers" => 17.18,
  "Manufacturing > Industrial Equipement & Machinery > Pressure Vessels" => 17.13,
  "Manufacturing > Industrial Equipement & Machinery > Printing Machinery" => 17.74,
  "Manufacturing > Industrial Equipement & Machinery > Rice Mill Machinery" => 17.64,
  "Manufacturing > Industrial Equipement & Machinery > Rubber & Plastic Products Machinery" => 11.56,
  "Manufacturing > Industrial Equipement & Machinery > Rubber Manufacturing Machinery" => 13.35,
  "Manufacturing > Industrial Equipement & Machinery > Saw Blades" => 5.9,
  "Manufacturing > Industrial Equipement & Machinery > Sewing Machines" => 5.7,
  "Manufacturing > Industrial Equipement & Machinery > Sugar Manufacturing Machinery" => 12.01,
  "Manufacturing > Industrial Equipement & Machinery > Transmission Towers & Structurals" => 12.81,
  "Manufacturing > Industrial Equipement & Machinery > Transport Equipment" => 4.13,
  "Manufacturing > Industrial Equipement & Machinery > Valves" => 15.78,
  "Manufacturing > Industrial Equipement & Machinery > Weaving Machines" => 16.04,
  "Manufacturing > Industrial Gases & Oil > Industrial Gases" => 17.12,
  "Manufacturing > Industrial Gases & Oil > Refinery" => 10.57,
  "Manufacturing > Leather > Leather & Leather Product" => 12.01,
  "Manufacturing > Metal Products > Aluminum & Aluminum Products - Extruded Products" => 8.26,
  "Manufacturing > Metal Products > Aluminum & Aluminum Products - Wires & Foils" => 12.95,
  "Manufacturing > Metal Products > Castings & Forgings" => 12.68,
  "Manufacturing > Metal Products > Copper & Copper Products" => 5.86,
  "Manufacturing > Metal Products > Iron And Steel" => 8.32,
  "Manufacturing > Metal Products > Aluminum & Aluminum Products - Others" => 9.07,
  "Manufacturing > Metal Products > Ferro Alloys Products" => 13.45,
  "Manufacturing > Metal Products > Metalloys Products" => 11.12,
  "Manufacturing > Metal Products > Non Metallic Mineral Products" => 12.74,
  "Manufacturing > Metal Products > Non-Ferrous Metals" => 8.57,
  "Manufacturing > Mining > Marble & Granite" => 10.27,
  "Manufacturing > Mining > Marble & Granite-Gang Saw Units" => 9,
  "Manufacturing > Mining > Coal & Lignite" => 11.9,
  "Manufacturing > Mining > Metallic Minerals" => 10.97,
  "Manufacturing > Mining > Non Metallic Minerals" => 11.37,
  "Manufacturing > Other Industries > Other Industries" => 10,
  "Manufacturing > Packaging > Packaging - Foil Packaging" => 11.83,
  "Manufacturing > Packaging > Packaging - Glass Container" => 24.32,
  "Manufacturing > Packaging > Packaging - Paper Packaging" => 7.86,
  "Manufacturing > Packaging > Packaging- Plastic Containers" => 11.18,
  "Manufacturing > Packaging > Gas Cylinders / Containers" => 16.07,
  "Manufacturing > Paints & Varnishes > Paints & Varnishes" => 8.97,
  "Manufacturing > Paper & Paper Products > Paper & Paper Products" => 8.48,
  "Manufacturing > Petrolium Products > Lubricants - Branded" => 13.61,
  "Manufacturing > Petrolium Products > Lubricants -Unbranded" => 9.73,
  "Manufacturing > Plastic > Plastic & Plastic Products - Commercial" => 10.42,
  "Manufacturing > Plastic > Plastic & Plastic Products - Engineering" => 10.42,
  "Manufacturing > Plastic > Film" => 16.68,
  "Manufacturing > Plastic > Plastic & Plastic Products - Household" => 18.62,
  "Manufacturing > Plastic > Polyester Film" => 6.89,
  "Manufacturing > Readymade Garments > Apparels" => 11.28,
  "Manufacturing > Rubber > Rubber Industry" => 12.1,
  "Manufacturing > Specialty > Clocks &Watches" => 16.34,
  "Manufacturing > Specialty > Luggage - Branded" => 12.93,
  "Manufacturing > Specialty > Luggage - Unbranded" => 12.93,
  "Manufacturing > Specialty > Opticians" => 12.13,
  "Manufacturing > Specialty > Photographic And Allied Products" => 12.31,
  "Manufacturing > Specialty > Pollution Control" => 16.91,
  "Manufacturing > Specialty > Dry Cells" => 7.9,
  "Manufacturing > Specialty > Razors & Blades" => 12.58,
  "Manufacturing > Specialty > Reservoirs & Tanks" => 11.69,
  "Manufacturing > Sports Goods > Sports Goods" => 9.35,
  "Manufacturing > Stationery > Office Stationery - Exports" => 5.79,
  "Manufacturing > Stationery > Office Stationery –Domestic" => 5.79,
  "Manufacturing > Textiles & Textile Products > Cotton Textiles" => 13.15,
  "Manufacturing > Textiles & Textile Products > Jute Textiles" => 3.64,
  "Manufacturing > Textiles & Textile Products > Textiles - Synthetic" => 9.33,
  "Manufacturing > Textiles & Textile Products > Woolen Textiles" => 8.1,
  "Manufacturing > Textiles & Textile Products > Bed & Table Linen" => 9.52,
  "Manufacturing > Textiles & Textile Products > Blankets, Carpets, Rugs & Mats" => 4.59,
  "Manufacturing > Textiles & Textile Products > Other Textiles" => 13.84,
  "Manufacturing > Textiles & Textile Products > Other Textiles Products" => 10.85,
  "Manufacturing > Textiles & Textile Products > Sacks & Bags" => 12.64,
  "Manufacturing > Textiles & Textile Products > Sanitary Towels" => 11.06,
  "Manufacturing > Textiles & Textile Products > Silk Textiles" => 1.26,
  "Manufacturing > Textiles & Textile Products > Textured Yarn" => 8.66,
  "Manufacturing > Transport Equipments > Locomotives" => 24.87,
  "Manufacturing > Transport Equipments > Railway Wagons" => 13.65,
  "Manufacturing > Transport Equipments > Ships, Boats Etc" => 17.76,
  "Manufacturing > Wires & Cables > Optical Fibres" => 4.91,
  "Manufacturing > Wires & Cables > Wires & Cables" => 7.35,
  "Manufacturing > Wood > Wood" => 8.76,
  "Manufacturing > Wood > Wood & Wood Products" => 8.76,
  "Trading > Abrasives & Grinding > Abrasives & Grinding" => 7,
  "Trading > Agricultural Corp > Coffee - Curing Works" => 3,
  "Trading > Agricultural Corp > Coffee - Trader" => 3,
  "Trading > Agricultural Corp > Floriculture" => 10,
  "Trading > Agricultural Corp > Spices/ Dry Fruits - Packaged Spices" => 10,
  "Trading > Agricultural Corp > Spices/Dry Fruits - Dry Fruits" => 3.5,
  "Trading > Agricultural Corp > Spices/Dry Fruits - Spices" => 10,
  "Trading > Agricultural Corp > Sugar - Wholesaler" => 3,
  "Trading > Agricultural Corp > Sugar -Distributor" => 1.4,
  "Trading > Agricultural Corp > Tea" => 6.29,
  "Trading > Agricultural Corp > Tobacco Tob Products" => 5.17,
  "Trading > Agricultural Corp > Other Agricultural Corp" => 6.27,
  "Trading > Agricultural Corp > Bio-Fuel" => 3,
  "Trading > Agricultural Corp > Rice" => 3,
  "Trading > Agricultural Corp > Seeds" => 3,
  "Trading > Agricultural Corp > Vegetables & Others" => 3,
  "Trading > Automobiles > 2 & 3 Wheelers" => 6.74,
  "Trading > Automobiles > Auto Ancillaries -Axies" => 10,
  "Trading > Automobiles > Auto Ancillaries -Clutches, Gears & Brakes" => 10,
  "Trading > Automobiles > Auto Ancillaries -General" => 12.56,
  "Trading > Automobiles > Auto Ancillaries -Lighting" => 10,
  "Trading > Automobiles > Auto Ancillaries -Rubber" => 3.53,
  "Trading > Bakery Products > Bakery Sweets - No Retail Shop" => 10,
  "Trading > Bakery Products > Bakery Sweets - With Own Retail Shop" => 10,
  "Trading > Bakery Products > Bakery Sweets - With Rented Retail Shop" => 10,
  "Trading > Bathroom Fittings > Bathroom Fittings- Branded" => 7.5,
  "Trading > Bathroom Fittings > Bathroom Fittings- Unbranded" => 10,
  "Trading > Bicycles > Cycle & Accessories" => 6,
  "Trading > Books,Newspapers,Periodicals & Cards > Publishing" => 10.92,
  "Trading > Breweries > Breweries" => 7.5,
  "Trading > Breweries > Distilleries" => 7.5,
  "Trading > Cement & Cement Products > Cement" => 12.62,
  "Trading > Cement & Cement Products > Cement Sheet" => 12.62,
  "Trading > Ceramics Tiles & Sanitary Wares > Ceramics Tiles & Sanitary Wares" => 12.61,
  "Trading > Chemicals > Fertilizers" => 8,
  "Trading > Chemicals > Organic & Inorganic Chemicals" => 5,
  "Trading > Chemicals > Pesticides" => 3.03,
  "Trading > Chemicals > Polymers" => 7,
  "Trading > Chemicals > Refractories & Intermediates" => 5,
  "Trading > Chemicals > Specialty Chemicals" => 5.44,
  "Trading > Chemicals > Adhesive" => 8.38,
  "Trading > Chemicals > Rectified Spirit" => 5.67,
  "Trading > Cocoa Products & Confectionery > Confectionery· Branded" => 2,
  "Trading > Cocoa Products & Confectionery > Confectionery· Unbranded" => 5,
  "Trading > Communication Equipment > Communication & Broadcasting" => 4.76,
  "Trading > Computer - Software & Hardware > Computer Hardware - Assembler" => 7.06,
  "Trading > Computer - Software & Hardware > Computer Hardware - Components/Spare Parts Dealer" => 9.33,
  "Trading > Computer - Software & Hardware > Computer Hardware - Retailer" => 2.64,
  "Trading > Computer - Software & Hardware > Computer Hardware - Unbranded Hardware" => 10,
  "Trading > Computer - Software & Hardware > Software & Erp" => 13.5,
  "Trading > Construction > Construction Equipment" => 4,
  "Trading > Domestic Appliances > Consumer Electronics - Unbranded Goods" => 3,
  "Trading > Domestic Appliances > Air-Conditioners & Refrigerators" => 11.64,
  "Trading > Drugs & Pharmaceuticals > Biotech" => 10,
  "Trading > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals . Bulk Drug/Apl" => 5.42,
  "Trading > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Composite" => 4.5,
  "Trading > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Exporter" => 4.5,
  "Trading > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Formulation" => 4.5,
  "Trading > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Research" => 4.5,
  "Trading > Drugs & Pharmaceuticals > Drugs & Pharmaceuticals Retailer" => 4.5,
  "Trading > Drugs & Pharmaceuticals > Medical Equipment" => 10,
  "Trading > Drugs & Pharmaceuticals > Medical Supplies - Disposables" => 10,
  "Trading > Drugs & Pharmaceuticals > Medical Supplies - Sl" => 10,
  "Trading > Drugs & Pharmaceuticals > Ayurvedic & Unani Herbs" => 4.5,
  "Trading > Dyes & Pigments > Dyes & Pigments" => 5,
  "Trading > Electrical Goods > Electrical Appliances/Components - Branded" => 3.5,
  "Trading > Electrical Goods > Electrical Appliances/Components - Unbranded" => 3.5,
  "Trading > Electrical Goods > Electrical Appliances/Components- Components Spare Part Dealer" => 3.5,
  "Trading > Electrical Goods > Insect Repellers" => 3.5,
  "Trading > Electrical Goods > Meter Electricity" => 3.5,
  "Trading > Electrical Goods > Electrical Machinery" => 6.59,
  "Trading > Entertainment & Refreshment > Cassettes & Cd" => 22.16,
  "Trading > Fmcg > Fmcg Food Product" => 5.68,
  "Trading > Fmcg > Fmcg Toileteries" => 9.31,
  "Trading > Food & Beverages > Bottled Water" => 7.5,
  "Trading > Food & Beverages > Non Alcoholic Beverages" => 10,
  "Trading > Food Processing > Food Processing" => 4.82,
  "Trading > Food Products > Dairy" => 4,
  "Trading > Food Products > Editable Oils &. Solvent Extracts" => 4.3,
  "Trading > Food Products > Marine Foods" => 6.46,
  "Trading > Food Products > Milling Products" => 3,
  "Trading > Food Products > Poultry & Meat Products -Hatchery" => 7.5,
  "Trading > Food Products > Poultry & Meat Products -Poultry Farm" => 7.5,
  "Trading > Food Products > Soya Bean Products" => 9,
  "Trading > Food Products > Bone Meal" => 10.51,
  "Trading > Food Products > Fats & Oils And Derived Products" => 4.82,
  "Trading > Food Products > Food Products" => 4.82,
  "Trading > Food Products > Salt" => 9.84,
  "Trading > Footwear > Footwear" => 6,
  "Trading > Fuel Dealers > Fuel Dealers" => 1,
  "Trading > Furniture & Fixtures > Home Furniture & Furnishing - Manufacture" => 10,
  "Trading > Furniture & Fixtures > Home Furniture & Furnishing - Manufacture And Retailer" => 10,
  "Trading > Gems & Jewellery > Gems & Jew Ellery" => 10,
  "Trading > Glass & Glass Products > Glass & Glass Products - Lab Ware" => 10,
  "Trading > Glass & Glass Products > Glass & Glass Products -Tableware" => 4.75,
  "Trading > Hardware Items > Kitchen & Sanitary Items" => 1.9,
  "Trading > Hardware Items > Screws, Bolts, Nuts Etc" => 1.9,
  "Trading > Domestic Appliances > Consumer Electronics -Components Spare Part Dealer" => 3,
  "Trading > Domestic Appliances > Consumer Electronics - Branded Goods" => 3,
  "Trading > Household Products > Inverter" => 5.84,
  "Trading > Household Products > Solar Appliances" => 13.28,
  "Trading > Industrial Equipement & Machinery > Bearings" => 6.5,
  "Trading > Industrial Equipement & Machinery > Compressors & Pump" => 5,
  "Trading > Industrial Equipement & Machinery > Fasteners" => 7.5,
  "Trading > Industrial Equipement & Machinery > Machine Tools" => 10,
  "Trading > Industrial Equipement & Machinery > Material Handling Equipments" => 10,
  "Trading > Industrial Equipement & Machinery > Motors & Generators" => 6,
  "Trading > Industrial Equipement & Machinery > Packaging - Machine Mfg" => 6,
  "Trading > Industrial Equipement & Machinery > Storage Batteries" => 7.5,
  "Trading > Industrial Equipement & Machinery > Tractors Dealers" => 10.17,
  "Trading > Industrial Equipement & Machinery > Welding Electrodes & Machinery- Machines" => 9,
  "Trading > Industrial Equipement & Machinery > Welding Electrodes &. Machinery–Electrodes" => 6,
  "Trading > Industrial Equipement & Machinery > Agricultural Implements" => 6.65,
  "Trading > Industrial Equipement & Machinery > Boilers & Turbines" => 6.65,
  "Trading > Industrial Equipement & Machinery > Brewery Machinery" => 6.65,
  "Trading > Industrial Equipement & Machinery > Caps & Lids" => 6.65,
  "Trading > Industrial Equipement & Machinery > Dairy Machinery" => 6.65,
  "Trading > Industrial Equipement & Machinery > Dusters / Sprayer" => 6.65,
  "Trading > Industrial Equipement & Machinery > Engines" => 6.65,
  "Trading > Industrial Equipement & Machinery > Gears" => 6.65,
  "Trading > Industrial Equipement & Machinery > Generators, Transformers & Switchgears - Parts" => 6.65,
  "Trading > Industrial Equipement & Machinery > Hand Pump" => 6.65,
  "Trading > Industrial Equipement & Machinery > Hand Tools" => 6.65,
  "Trading > Industrial Equipement & Machinery > Industrial Machinery - Others" => 6.65,
  "Trading > Industrial Equipement & Machinery > Instrument Cooling Fans" => 6.65,
  "Trading > Industrial Equipement & Machinery > Machinery Used In Food & Beverage Industries" => 6.65,
  "Trading > Industrial Equipement & Machinery > Mechinical & Electrical Equipement" => 6.65,
  "Trading > Industrial Equipement & Machinery > Metal Rolling Machines" => 6.65,
  "Trading > Industrial Equipement & Machinery > Mining, Construction & Earth Moving Machinery" => 6.65,
  "Trading > Industrial Equipement & Machinery > Non-Electrical Machinery" => 6.65,
  "Trading > Industrial Equipement & Machinery > Power Tillers" => 6.65,
  "Trading > Industrial Equipement & Machinery > Pressure Vessels" => 6.65,
  "Trading > Industrial Equipement & Machinery > Printing Machinery" => 6.65,
  "Trading > Industrial Equipement & Machinery > Rice Mill Machinery" => 6.65,
  "Trading > Industrial Equipement & Machinery > Rubber & Plastic Products Machinery" => 6.65,
  "Trading > Industrial Equipement & Machinery > Rubber Manufacturing Machinery" => 6.65,
  "Trading > Industrial Equipement & Machinery > Saw Blades" => 6.65,
  "Trading > Industrial Equipement & Machinery > Sewing Machines" => 6.65,
  "Trading > Industrial Equipement & Machinery > Sugar Manufacturing Machinery" => 6.65,
  "Trading > Industrial Equipement & Machinery > Transmission Towers & Structurals" => 6.65,
  "Trading > Industrial Equipement & Machinery > Transport Equipment" => 6.65,
  "Trading > Industrial Equipement & Machinery > Valves" => 6.65,
  "Trading > Industrial Equipement & Machinery > Weaving Machines" => 6.65,
  "Trading > Industrial Gases & Oil > Industrial Gases" => 10,
  "Trading > Leather > Leather & Leather Product" => 3.21,
  "Trading > Metal Products > Aluminum & Aluminum Products - Extruded Products" => 4,
  "Trading > Metal Products > Aluminum & Aluminum Products - Wires & Foils" => 10,
  "Trading > Metal Products > Copper & Copper Products" => 4,
  "Trading > Metal Products > Iron And Steel" => 6.75,
  "Trading > Metal Products > Aluminum & Aluminum Products - Others" => 9.07,
  "Trading > Metal Products > Ferro Alloys Products" => 13.45,
  "Trading > Metal Products > Metalloys Products" => 4.74,
  "Trading > Metal Products > Non Metallic Mineral Products" => 12.74,
  "Trading > Metal Products > Non-Ferrous Metals" => 8.57,
  "Trading > Mining > Coal & Lignite" => 11.9,
  "Trading > Mining > Metallic Minerals" => 10.97,
  "Trading > Mining > Minerals & Energy Sources" => 5.73,
  "Trading > Mining > Non Metallic Minerals" => 11.37,
  "Trading > Other Industries > Other Industries" => 6,
  "Trading > Packaging > Packaging - Foil Packaging" => 6,
  "Trading > Packaging > Packaging - Glass Container" => 6,
  "Trading > Packaging > Packaging - Paper Packaging" => 6,
  "Trading > Packaging > Packaging- Plastic Containers" => 6,
  "Trading > Packaging > Gas Cylinders / Containers" => 16.07,
  "Trading > Paints & Varnishes > Paints & Varnishes" => 5.12,
  "Trading > Paper & Paper Products > Paper & Paper Products" => 3.5,
  "Trading > Petrolium Products > Lubricants - Branded" => 2.5,
  "Trading > Petrolium Products > Lubricants -Unbranded" => 4.5,
  "Trading > Plastic > Plastic & Plastic Products - Branded" => 6,
  "Trading > Plastic > Plastic & Plastic Products - Commercial" => 6,
  "Trading > Plastic > Plastic & Plastic Products - Engineering" => 6,
  "Trading > Plastic > Plastic & Plastic Products - Unbranded" => 6,
  "Trading > Plastic > Film" => 6,
  "Trading > Plastic > Plastic & Plastic Products - Household" => 6,
  "Trading > Plastic > Polyester Film" => 6,
  "Trading > Readymade Garments > Apparels" => 3.37,
  "Trading > Rubber > Rubber Industry" => 10,
  "Trading > Specialty > Clocks &Watches" => 5,
  "Trading > Specialty > Luggage - Branded" => 2.5,
  "Trading > Specialty > Luggage - Unbranded" => 6.5,
  "Trading > Specialty > Opticians" => 10,
  "Trading > Specialty > Photographic And Allied Products" => 10,
  "Trading > Specialty > Pollution Control" => 16.91,
  "Trading > Specialty > Dry Cells" => 7.9,
  "Trading > Specialty > Razors & Blades" => 12.58,
  "Trading > Specialty > Reservoirs & Tanks" => 11.69,
  "Trading > Sports Goods > Sports Goods" => 7.5,
  "Trading > Stationery > Office Stationery - Exports" => 0.17,
  "Trading > Stationery > Office Stationery –Domestic" => 0.17,
  "Trading > Telecommunication Services > Telecom Distributor - Accessories" => 10,
  "Trading > Telecommunication Services > Telecom Distributor - Handsets" => 2.5,
  "Trading > Telecommunication Services > Telecom Networking Equipment" => 9,
  "Trading > Textiles & Textile Products > Cotton Textiles" => 4.32,
  "Trading > Textiles & Textile Products > Jute Textiles" => 4.32,
  "Trading > Textiles & Textile Products > Textiles - Synthetic" => 4.32,
  "Trading > Textiles & Textile Products > Woolen Textiles" => 4.32,
  "Trading > Textiles & Textile Products > Bed & Table Linen" => 4.32,
  "Trading > Textiles & Textile Products > Blankets, Carpets, Rugs & Mats" => 4.32,
  "Trading > Textiles & Textile Products > Other Textiles" => 4.32,
  "Trading > Textiles & Textile Products > Other Textiles Products" => 4.32,
  "Trading > Textiles & Textile Products > Sacks & Bags" => 4.32,
  "Trading > Textiles & Textile Products > Sanitary Towels" => 4.32,
  "Trading > Textiles & Textile Products > Silk Textiles" => 4.32,
  "Trading > Textiles & Textile Products > Textured Yarn" => 4.32,
  "Trading > Transport Equipments > Locomotives" => 24.87,
  "Trading > Transport Equipments > Railway Wagons" => 13.65,
  "Trading > Transport Equipments > Ships, Boats Etc" => 17.76,
  "Trading > Tyres & Tubes > Tyres" => 9.57,
  "Trading > Wires & Cables > Optical Fibres" => 4.91,
  "Trading > Wires & Cables > Wires & Cables" => 7.35,
  "Trading > Wood > Wood" => 2.16,
  "Trading > Wood > Wood & Wood Products" => 2.16,
  "Service > Animation > Animation" => 10,
  "Service > Automobiles > Car Rental Services" => 10,
  "Service > Automobiles > Lcvs Hcvs - Commercial Vehicles Dealer" => 4.43,
  "Service > Automobiles > Passenger Car Dealers" => 5.6,
  "Service > Bathroom Fittings > Bathroom Fittings- Branded" => 10,
  "Service > Bathroom Fittings > Bathroom Fittings- Unbranded" => 10,
  "Service > Books,Newspapers,Periodicals & Cards > Publishing" => 17.22,
  "Service > Business Consultancy > Brokerage Houses" => 15.06,
  "Service > Business Consultancy > Ites/ Call Centers - Kpo" => 9.83,
  "Service > Business Consultancy > Ites/ Call. Center- Bpo" => 9.83,
  "Service > Business Consultancy > Assets Financing Services" => 9.17,
  "Service > Business Consultancy > Business & Assets Management Services" => 10.76,
  "Service > Business Consultancy > Database Services" => 7.41,
  "Service > Business Consultancy > Event Managemennt Services" => 13.32,
  "Service > Business Consultancy > Financial & Leasing Services" => 11.32,
  "Service > Business Consultancy > Housing Finance Services" => 22.96,
  "Service > Business Consultancy > Management Consultancy Services" => 20.49,
  "Service > Business Consultancy > Market Research & Public Opinion Polling" => 13.77,
  "Service > Business Consultancy > Medical Transcription" => 16.53,
  "Service > Business Consultancy > Membership Organisation" => 11.77,
  "Service > Business Consultancy > Nbfs" => 22.22,
  "Service > Business Consultancy > Other Communication Services" => 5.25,
  "Service > Business Consultancy > Placement & Requipment" => 8,
  "Service > Business Consultancy > R&D Services" => 14.56,
  "Service > Computer - Software & Hardware > Computer - Education" => 17.83,
  "Service > Computer - Software & Hardware > Computer Hardware - Assembler" => 7.05,
  "Service > Computer - Software & Hardware > Computer Hardware - Components/Spare Parts Dealer" => 9.33,
  "Service > Computer - Software & Hardware > Computer Hardware - Retailer" => 2.64,
  "Service > Construction > Construction" => 11.1,
  "Service > Education > Education Consulting" => 13.94,
  "Service > Electricity Distribution > Power Transmission Line Services" => 10.37,
  "Service > Electricity Generation > Electricity Energy" => 12.46,
  "Service > Electricity Generation > Solar Energy" => 9.3,
  "Service > Electricity Generation > Thermal Electricity" => 17.49,
  "Service > Electricity Generation > Wind Energy" => 9.3,
  "Service > Entertainment & Refreshment > Recreation & Amusement Parks" => 16.85,
  "Service > Exhibition Of Films > Marketing Of Telefilms/Serials/Tv Programme" => 2.46,
  "Service > Exhibition Of Films > Motion Picture" => 15.85,
  "Service > Fooding & Lodging > Hotel & Restaurants" => 17.33,
  "Service > Gems & Jewellery > Gems & Jew Ellery" => 10,
  "Service > Health Services > Health Centers/ Hospitals - Primary" => 13.67,
  "Service > Health Services > Health Centers/ Hospitals - Secondary" => 12.99,
  "Service > Health Services > Health Centre/Hospitals Tertiary" => 10,
  "Service > Health Services > Hospital & Diagnostic Centers" => 13.67,
  "Service > Media > Advertising" => 14.14,
  "Service > Media > Media" => 9.94,
  "Service > Mining > Marble & Granite - Import/ Export" => 10,
  "Service > Mining > Marble & Granite -Domestic" => 10,
  "Service > Other Industries > Other Industries" => 12,
  "Service > Other Services > Renting Services" => 10.32,
  "Service > Petrolium Products > Lpg Storage & Distribution" => 15.96,
  "Service > Professional Services > Architect Firms" => 9.71,
  "Service > Professional Services > Legal Services" => 10,
  "Service > Professional Services > Other Professionals" => 10,
  "Service > Professional Services > Tax & Audit" => 16.34,
  "Service > Professional Services > Technical Consultancy & Engineering Services" => 18.24,
  "Service > Repair & Maintenance > Maintenance Of Buildings" => 2.7,
  "Service > Repair & Maintenance > Plumbing & Allied Services" => 7.15,
  "Service > Repair & Maintenance > Repair Services" => 14.12,
  "Service > Specialty > Oil Drilling & Allied Services" => 13.65,
  "Service > Specialty > Photographic And Allied Products" => 10,
  "Service > Specialty > Public Relations" => 10,
  "Service > Specialty > Photocopiers & Services" => 5.17,
  "Service > Telecommunication Services > Cellular Mobile Phone Services" => 23.2,
  "Service > Telecommunication Services > Communicaton Services" => 28.58,
  "Service > Telecommunication Services > Internet Services" => 16.51,
  "Service > Telecommunication Services > Wireless Infrastructure Services" => 14.31,
  "Service > Tourism > Tours & Travel Services - Package Tours" => 18.64,
  "Service > Tourism > Tours & Travel Services -Iata Commission" => 6.63,
  "Service > Transport & Logistics Services > Courier" => 1.66,
  "Service > Transport & Logistics Services > Courier - Domestic & International." => 10,
  "Service > Transport & Logistics Services > Good Transport Services -Hire Vehicles" => 9,
  "Service > Transport & Logistics Services > Good Transport Services -Owns Vehicles" => 10.06,
  "Service > Transport & Logistics Services > Airline Tranport Services – Freight" => 4.36,
  "Service > Transport & Logistics Services > Airline Tranport Services – Passenger" => 9.67,
  "Service > Transport & Logistics Services > Good Transport Services –Air" => 11.13,
  "Service > Transport & Logistics Services > Railway Transport" => 14.57,
  "Service > Transport & Logistics Services > Shipping Transport Services" => 16.61,
  "Service > Warehouse > Storage & Warehousing" => 15.5,
}

eligibility_industry_group_by_label = %{
  "Wholesale and retail trade > Sale and maintenance of motor vehicle and motorcycles > Sale of all kinds of parts and accessories of motor vehicles" => "50002",
  "Wholesale and retail trade > wholesale trade and commision trade > Textile , clothing and footwear and other household goods" => "51303",
  "Wholesale and retail trade > Retail Trade > Retail shops, kiranas, bakery and general merchandise shops" => "52101",
  "Wholesale and retail trade > Retail Trade > Any Specialized shops: Medical shops, stationery, appliance" => "52313",
  "Manufacturing > Food products and beverages > Meat; slaughtering , preparation and preservation and refining" => "15101",
  "Manufacturing > Food products and beverages > Fish; procesing , canning , freezing , preservation,crustacean" => "15102",
  "Manufacturing > Food products and beverages > Fruits and vegetables; processing canning and preservation of fruits and vegatables (includes juice, concentrates, squashes, pickles,chutneys, murabbas)" => "15103",
  "Manufacturing > Food products and beverages > Oil and Fats; manufacture of vegetable / animal oil and fats (incudes hydrogenated oils, vanaspathi, ghee, mustard oil,sesame seed oil,sunflower oil)" => "15104",
  "Manufacturing > Food products and beverages > Dairy products; milk powder, ice cream powder, condensed milk, baby milk foods, butter, ghee, cream,cheese, khoya, ice cream, kulfi, chilling of milk etc.,)" => "15201",
  "Manufacturing > Food products and beverages > Grain mill products; rice , flour and dal milling , husking , flour chakkies,girinding of grains, cornflakes, bread making, cake making" => "15301",
  "Manufacturing > Food products and beverages > Animal feed" => "15303",
  "Manufacturing > Food products and beverages > Manufacture of confectionary, bakery products, biscuits,cakes, pastries, cocoa and chocolates, sugar candies,chewing gums" => "15401",
  "Manufacturing > Food products and beverages > Manufacture of indigenous sugar, boora, gur, khandsari" => "15403",
  "Manufacturing > Food products and beverages > Tea processing and blending" => "15406",
  "Manufacturing > Food products and beverages > Coffee curing, roasting,grinding and blending" => "15407",
  "Manufacturing > Food products and beverages > Processing of edible nuts" => "15408",
  "Manufacturing > Food products and beverages > Grinding / mixing of spices, papads, appalam, egg powder, sambar powder, bisibelebath powder etc.," => "15409",
  "Manufacturing > Manufacture of Textiles > Cotton textile; Preparation and spinning of cotton fibre, weaving, yan making (includes bleaching , dyeing, calendaring, napping, shrinking and printing etc)" => "17101",
  "Manufacturing > Manufacture of Textiles > Jute and nature fibre; Preparation , pressing, bailing, spinning and weaving" => "17102",
  "Manufacturing > Manufacture of Textiles > Silk and synthetic tectile; Preparation and spinning of silk, rayon, nylon, terene, artsilk etc." => "17103",
  "Manufacturing > Manufacture of Textiles > Woolen textiles; Cleaning , bailing , processing , spinning, finishing, blending and manufacture of wool fabrics" => "17104",
  "Manufacturing > Manufacture of Textiles > Handloom and khadi" => "17105",
  "Manufacturing > Manufacture of Textiles > Manufacture of other textile and textile goods, please specify" => "17209",
  "Manufacturing > Manufacture of wearing apparel > Manufacture of wearing apparel, ready made garments" => "18101",
  "Manufacturing > Manufacture of wearing apparel > Manufacture of khadi garments" => "18102",
  "Manufacturing > Manufacture of wearing apparel > Other types of wea wearing apparel, please specify" => "18201",
  "Manufacturing > Manufacture of leather and Leather products > Tanning, curing , finishing, embossing and dressing of leather" => "19101",
  "Manufacturing > Manufacture of leather and Leather products > Manufacture of leather and leather products (Except foodwear)" => "19102",
  "Manufacturing > Manufacture of footwear > Manufacture of leather food wear" => "19102",
  "Manufacturing > Manufacture of footwear > Manufacture of all other types of footwear saw milling and planking of wood, wood flooring , plywood, wooden" => "19102",
  "Manufacturing > Manufacture of wood and products > containers (including cane , bamboo, willow) etc" => "20101",
  "Manufacturing > Manufacture of paper and paper products > Corrugated paper and paper board, paper cups, saucers, plates etc" => "21003",
  "Manufacturing > Manufacture of plastic and plastic products > Manufacture of plastic and plastic items, synthetic rubbers, polyurethene, polvmers" => "24104",
  "Manufacturing > Manufacture of chemical and chemical products > Manufacture of Soaps, detergents,dental hygeine, toiletries,shampoo" => "24204",
  "Manufacturing > Manufacture of chemical and chemical products > Manufacture of matches, fireworks,agarbattis,beedi rollers" => "24211",
  "Manufacturing > Manufacture of rubber and rubber products > Manufacture of rubber tyres, tubes, tyre parts" => "25101",
  "Manufacturing > Manufacture of rubber and rubber products > Manufacture of other rubber products like plates, sheets, strips, rods, tubes, conveyor, baloons, hot water bags etc" => "25102",
  "Manufacturing > Manufacture of mineral products > Manufacture of ceramic ware - procetain, earthen ware, tableware, sanitaryware" => "26901",
  "Manufacturing > Manufacture of mineral products > Cutting, shiaping and finishing of stone" => "26904",
  "Manufacturing > Manufacture of metal products > Manufacture of cutlery, hand tools, small tools, general and domestic harware" => "28901",
  "Manufacturing > Manufacture of machinery > Manufacture of machine tools" => "29202",
  "Manufacturing > Manufacture of machinery > Manufacture of machinery for food and beverage processing" => "29204",
  "Manufacturing > Manufacture of machinery > Manufacture of machinery for textile, apparel and leather production" => "29205",
  "Manufacturing > Manufacture of machinery > Manufacture of light agricultural machinery (ploughs, harrows, weeders, hoes, spreader etc)" => "29206",
  "Manufacturing > Manufacture of electrical machinery > Manufacture of electric motors , generators and transformers" => "31101",
  "Manufacturing > Manufacture of electrical machinery > Manufacture of electricity distribution and control apparatus, board, panels,consoles, cabinets" => "31201",
  "Manufacturing > Manufacture of electrical machinery > Manufacture of insulated wire and cables, optical fibre cables" => "31301",
  "Manufacturing > Manufacture of electrical machinery > Manufacture of accumulators, primary cells and primary batteries" => "31401",
  "Manufacturing > Manufacture of electrical machinery > Manufacture of electric lamps and lighting equipments" => "31501",
  "Manufacturing > Manufacture of electrical machinery > Manufacture of other electrical equipments, please specify" => "31901",
  "Manufacturing > Manufacture of communication equipments > Electronic goods and components, communication recievers etc" => "32101",
  "Manufacturing > Manufacture of vehicle parts > Manufacture of parts and accessories(Brakers,gearbox, axles, road wheels,suspensions, absorbersetc)" => "34301",
  "Manufacturing > Manufacture of vehicle parts > Manufacture of bullock carts,pushcarts, tongas and hand craft" => "35909",
  "Manufacturing > Other Manufacturing > Manufacture of furniture and fixtures of wood,cane etc.," => "36101",
  "Manufacturing > Other Manufacturing > Manufacture of sports and athietic goods" => "36904",
  "Manufacturing > Other Manufacturing > Manufacture of games and toys" => "36905",
  "Manufacturing > Other Manufacturing > Manufacture of stationery articles like pens, pencils, stamps, printer ribbons, etc" => "36906",
  "Manufacturing > Other Manufacturing > Brooms,brushes, floor sweepers,mops,feather dusters,umbrellas, walking sticks,whips,riding crops,buttons,fasteners,combs,hair slides,flasks and articles of personaluse" => "36907",
  "Manufacturing > Other Manufacturing > others, please specify" => "36908",
  "Manufacturing > Recycling > Recycling of metal and non metal waste and scrap" => "37001",
  "Construction > Construction > General residential construction (including contractors)" => "45001",
  "Construction > Construction > General Non residential construction (including contractors)" => "45002",
  "Construction > Construction > Specialised construction(including contractors)" => "45003",
  "Electricity, Gas and Water > Collection, purification and distribution > Collection, purification and distribution of water" => "41001",
  "Wholesale and Retail > Sale and maintenance of motor vehicle > sale of all kinds of motor vehicels" => "50001",
  "Wholesale and Retail > Sale and maintenance of motor vehicle > sale of all kinds of parts and accessories of motor vehicles (Wholesale)" => "50002",
  "Wholesale and Retail > Sale and maintenance of motor vehicle > sale of all kinds of parts and accessories of motor vehicles (Retail)" => "50002",
  "Wholesale and Retail > Sale and maintenance of motor vehicle > Retail sale of automotive fuel" => "50005",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Commision agents, brokers (excluding House broker)" => "51101",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Food procurement" => "51201",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Food Grains" => "51202",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Food and beverages (includes fruits and vegetables, dairy products, eggs, meat, fish, sugar, bakery producrts, coffee, tea" => "51204",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Seeds, agricultural raw material and live animals" => "51205",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Diamonds, Gems and Jewellery" => "21301",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Pharmaceutical and medical goods" => "51302",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Textile, clothing and footwear and other household goods (wholesale)" => "51303",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Textile, clothing and footwear and other household goods (retailers)" => "51303",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Textile, clothing and footwear and other household goods (Stockist)" => "51303",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Cotton" => "51401",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Jute and Mesta" => "51402",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Fertilizers and pesticides" => "51403",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Wholesale of solid, liquid and gaseous related products (includes petrol pumps and LPG gas agency" => "51404",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Wholesale of metals and metal ores" => "51405",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > wholesale of construction materials, hardware, plumbing and heating equipments and suppliers" => "51406",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Wholesale of other intermediate products, waste and scrap dealers" => "51409",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Agricultural machinery and equipment" => "51501",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Machinery, Equipment and Supplies" => "51502",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Leather, Carpets" => "51902",
  "Wholesale and Retail > Wholesale Trade and Commision Trade > Other wholesale goods: please specify" => "51909",
  "Wholesale and Retail > Retail Trade > Retail shops, kiranas, bakery and general merchandise shops (wholesale)" => "52101",
  "Wholesale and Retail > Retail Trade > Retail shops, kiranas, bakery and general merchandise shops (Retailers)" => "52101",
  "Wholesale and Retail > Retail Trade > Retail shops, kiranas, bakery and general merchandise shops (Stockist)" => "52101",
  "Wholesale and Retail > Retail Trade > Sale of fertilizers and pesticides" => "52301",
  "Wholesale and Retail > Retail Trade > Retail sale of seeds" => "52302",
  "Wholesale and Retail > Retail Trade > Retail sale of agricultural implements and machinery" => "52303",
  "Wholesale and Retail > Retail Trade > Retail sale of diamonds, gems and jewellery" => "52311",
  "Wholesale and Retail > Retail Trade > Retail sale of construction materials, hardware paints and glass" => "52312",
  "Wholesale and Retail > Retail Trade > Any specialized shops: Medical shops, stationery, appliance shop, bookstores, games and toys, textiles etc (wholesale)" => "52313",
  "Wholesale and Retail > Retail Trade > Any specialized shops: Medical shops, stationery, appliance shop, bookstores, games and toys, textiles etc (Retailers)" => "52313",
  "Wholesale and Retail > Retail Trade > Any specialized shops: Medical shops, stationery, appliance shop, bookstores, games and toys, textiles etc (Stockist)" => "52313",
  "Wholesale and Retail > Retail Trade > Retail sale of agricultural produce (coconut, flowers, fruits and vegetables, meat etc)" => "52314",
  "Tourism, Hotels and Tourism > Tourism, Hotels and Restaurants > Hotels, Motels and Resorts" => "55101",
  "Tourism, Hotels and Tourism > Tourism, Hotels and Restaurants > Restaurants and canteens" => "55201",
  "Tourism, Hotels and Tourism > Tourism, Hotels and Restaurants > Travel agencies and tour operators" => "55301",
  "Transport, Storage > Land Transport > Bus Operator" => "60201",
  "Transport, Storage > Water Transport > Sea and coastal water transport" => "61101",
  "Transport, Storage > Water Transport > Inland water transport" => "61201",
  "Post and Telecommunications > Post and Telecommunications > Post and courier services" => "64101",
  "Post and Telecommunications > Post and Telecommunications > Internet cafes, TV cable operators, internet service providers" => "64201",
  "Post and Telecommunications > Post and Telecommunications > Cellular phones, SIM card dealers" => "64202",
  "Real Estate > Real Estate Activities > Real Estate agents and brokers" => "70001",
  "Information and Technology > IT and IT related > IT hardware manufacture" => "72101",
  "Information and Technology > IT and IT related > Software publishing" => "72201",
  "Information and Technology > IT and IT related > Software consultancy and supply" => "72209",
  "Information and Technology > IT and IT related > IT placement services" => "72901",
  "Information and Technology > IT and IT related > Other computer related activities" => "72909",
  "Information and Technology > IT and IT related > BPO, call centre, IT enabled services" => "93003",
  "Other Business Activities > Other Business Activities > Professional services (chartered accountants, cost accountants, company secretaries" => "74101",
  "Other Business Activities > Other Business Activities > Architectural, engineering and other technical activities" => "74201",
  "Other Business Activities > Other Business Activities > Advertising, pblicity agents, news reporter" => "74301",
  "Other Business Activities > Other Business Activities > Labour recruitment services (Maid, security guard etc)" => "749011",
  "Other Business Activities > Other Business Activities > Investigation and security activities (FCU check personnel)" => "749012",
  "Other Business Activities > Other Business Activities > Bank collection agents" => "749012",
  "Education > Education > Primary and Secondary Education" => "80001",
  "Education > Education > Higher Education" => "80002",
  "Education > Education > Technical and Vocational Education" => "80003",
  "Health social welfare > Medical and Health services > Hospital and Clinics (Include asylums, sanatories rehab centres etc)" => "85101",
  "Health social welfare > Medical and Health services > Doctors, Surgeons, medical Practioners, Nurses, ambulance services (Alopathy, Ayurveda, Homeopathy, Unani)" => "85102",
  "Health social welfare > Medical and Health services > Veterinary doctors and activities" => "85201",
  "Health social welfare > Medical and Health services > Others: please specify" => "85202",
  "Other Service Activities > Artisans and Craftman > Carpenters" => "930011",
  "Other Service Activities > Artisans and Craftman > Masons and contruction labour and painter" => "930012",
  "Other Service Activities > Artisans and Craftman > Brickmaker" => "930013",
  "Other Service Activities > Artisans and Craftman > Potter" => "930014",
  "Other Service Activities > Artisans and Craftman > Trailor" => "930015",
  "Other Service Activities > Artisans and Craftman > Jewellers" => "930016",
  "Other Service Activities > Artisans and Craftman > Hair-dressers" => "930017",
  "Other Service Activities > Artisans and Craftman > Black-Smith" => "930018",
  "Other Service Activities > Artisans and Craftman > Cobbler" => "930019",
  "Other Service Activities > Artisans and Craftman > Waherman and Laundry" => "930020",
  "Other Service Activities > Artisans and Craftman > Plumber" => "930021",
  "Other Service Activities > Artisans and Craftman > Electrician" => "930022",
  "Other Service Activities > Artisans and Craftman > Weaver" => "930023",
  "Other Service Activities > Artisans and Craftman > Handicrafts" => "930024",
  "Other Service Activities > Personal Services > Saloon and Beauty Parlor" => "9300212",
  "Other Service Activities > Personal Services > Photographer and photo studios" => "9300213",
  "Other Service Activities > Personal Services > Purohits and religious practitioners" => "9300214",
  "Other Service Activities > Personal Services > child care services, creche" => "9300214",
  "Repair and Maintenance Services > Repair and Maintenance Services > Maintenance and repair of motor vehicles" => "93101",
  "Repair and Maintenance Services > Repair and Maintenance Services > Repair of personal and household goods (TV, Fridge, AC, Washing machine etc.,)" => "93102",
  "Repair and Maintenance Services > Repair and Maintenance Services > Repair of office, accounting and computer machinery (Hardware and software)" => "93103",
  "Repair and Maintenance Services > Repair and Maintenance Services > Maintenance and repair of mobiles, telephones and other communication equipment" => "93106",
  "Manufacturing > Agricultural Corp > Rice" => "56291",
}


# Eligibility Check - 5 program calculators + compare + disbursement preview
# Phase 2: derived results recompute on render; inputs persist via Band-D UDFs.
# selected = Assessment Program* (BRE still runs post-selection; unchanged).
# =============================================================================
# Eligibility Check - render-time AST (Phases 2-4)
# Spliced into UBL_udc.exs as run_eligibility_bre_ast.
# Phase 2 storage: inputs persist via Band-D UDFs; derived rows recompute on render.
# selected program = existing "Assessment Program*" (triggers BRE post-selection).
# Form preview amounts MUST NOT overwrite BRE outcome UDFs.
# =============================================================================
run_eligibility_bre_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    # Injected at encode-time from Band-D eligibility_industry_margin_pct_by_label
    eligibility_industry_margin_pct_by_label =
      unquote(Macro.escape(eligibility_industry_margin_pct_by_label))

    as_map = fn
      %{} = m -> m
      other when is_struct(other) -> Map.from_struct(other)
      _ -> %{}
    end

    as_list = fn
      list when is_list(list) -> list
      nil -> []
      other -> [other]
    end

    get2 = fn map, a, b ->
      m = as_map.(map)
      Map.get(m, a) || Map.get(m, b)
    end

    udf_map = fn entity ->
      m = as_map.(entity)
      as_map.(Map.get(m, :udfd) || Map.get(m, "udfd") || %{})
    end

    to_num = fn
      nil -> nil
      "" -> nil
      v when is_number(v) -> v * 1.0
      v when is_binary(v) ->
        case Float.parse(String.replace(v, ",", "")) do
          {n, _} -> n
          :error -> nil
        end
      _ -> nil
    end

    # normalize_money: core Money (paise) → rupees; UDF numbers already rupees
    normalize_money = fn v ->
      case v do
        %{amount: a} when is_number(a) -> a / 100.0
        %{"amount" => a} when is_number(a) -> a / 100.0
        %Money{amount: a} -> a / 100.0
        other -> to_num.(other)
      end
    end

    inr = fn
      nil -> "-"
      n when is_number(n) ->
        "₹" <> (:erlang.float_to_binary(n * 1.0, decimals: 2) |> then(fn s ->
          # light thousands grouping omitted - keep simple
          s
        end))
      other -> to_string(other)
    end

    fmt = fn
      nil -> "-"
      n when is_number(n) -> :erlang.float_to_binary(n * 1.0, decimals: 2)
      other -> to_string(other)
    end

    loan_req =
      get2.(application, :loan_requirement, "loan_requirement")
      |> as_map.()

    lr_udf = udf_map.(loan_req)

    entities =
      as_list.(get2.(application, :sole_proprietorships, "sole_proprietorships")) ++
        as_list.(get2.(application, :partnership_firms, "partnership_firms")) ++
        as_list.(get2.(application, :companies, "companies"))

    first_entity = List.first(entities) || %{}

    business_info =
      as_map.(
        get2.(first_entity, :sole_proprietorship_business_info, "sole_proprietorship_business_info") ||
          get2.(first_entity, :partnership_firm_business_info, "partnership_firm_business_info") ||
          get2.(first_entity, :company_business_info, "company_business_info")
      )

    bi_udf = udf_map.(business_info)

    constitution =
      case Map.get(Map.get(application, :udfd) || Map.get(application, "udfd") || %{}, "Constitution") do
        c when c in ["Proprietorship", "Self Employed professional"] -> "Sole Proprietorship"
        c when c in ["Partnerships", "Limited liability partnerships"] -> "Partnership"
        c when c in ["One person companies", "Private limited companies", "Public limited companies"] -> "Company"
        _ ->
          cond do
            length(as_list.(get2.(application, :sole_proprietorships, "sole_proprietorships"))) > 0 ->
              "Sole Proprietorship"
            length(as_list.(get2.(application, :companies, "companies"))) > 0 ->
              "Company"
            true ->
              "Partnership"
          end
      end

    # ---------- Phase 0: policy-variant resolution ----------
    # "Sourcing Channel" is a single-select UDF on the application with exact
    # option values ["DST", "Retail(2-100L)", "Kerela"] (see the udf def near
    # the workflow registration below). Everything channel/state-specific in
    # this task must branch off this one resolved value - do not infer the
    # variant from office-address state or any other proxy.
    sourcing_channel_raw = Map.get(Map.get(application, :udfd) || Map.get(application, "udfd") || %{}, "Sourcing Channel")

    policy_variant =
      case sourcing_channel_raw do
        "DST" -> :dst
        "Kerela" -> :kerala
        _ -> :main
      end

    # Policy config per channel variant. Source: ACPL Policy Note (LA 2L-100L)
    # v1.1, ACPL UBL Policy Note DST v1.1, Policy Note Kerala v1.1 (all dated
    # 21-07-2026). Only branching-scaffold fields (program menu, loan band,
    # doc charge) are consumed by this task yet - FOIR/ABB/CIBIL/churn/margin
    # enforcement per variant lands in later phases. Items marked PARKED are
    # not explicitly confirmed in the policy text read and are pending
    # clarification with Ardent - tracked for the Phase 8 sign-off, not
    # blocking this scaffold.
    policy_config = %{
      main: %{
        programs_offered: ["ITR", "GTP", "GRP", "GST", "BKP"],
        band: %{
          "ITR" => {200_000.0, 10_000_000.0},
          "GTP" => {200_000.0, 10_000_000.0},
          "GRP" => {200_000.0, 5_000_000.0},
          "GST" => {200_000.0, 7_500_000.0},
          "BKP" => {200_000.0, 5_000_000.0}
        },
        doc_charge: 2_500.0,
        bank_stmt_window_months: 12,
        bkp_min_vintage_months: 24,
        min_turnover: 10_000_000.0,
        min_turnover_sep: 4_000_000.0,
        cibil_general: 650,
        cibil_bkp: 680,
        cmr_threshold: 6,
        churn_floor_pct: 60.0,
        # FOIR: {breakpoint, low% at-or-below breakpoint, high% above it}.
        # breakpoint: nil means flat (same % regardless of amount).
        foir: %{
          "GTP" => %{breakpoint: 5_000_000.0, low: 65.0, high: 60.0},
          "GRP" => %{breakpoint: 2_500_000.0, low: 65.0, high: 60.0},
          "GST" => %{breakpoint: 5_000_000.0, low: 65.0, high: 60.0}
        },
        # ABB/EMI: {breakpoint, low ratio at-or-below breakpoint, high ratio above}.
        abb_emi: %{
          "GTP" => %{breakpoint: 5_000_000.0, low: 1.2, high: 1.5},
          "GRP" => %{breakpoint: nil, low: 1.2, high: 1.2}
        }
      },
      dst: %{
        programs_offered: ["GTP", "BKP"],
        band: %{
          "GTP" => {200_000.0, 1_000_000.0},
          "BKP" => {200_000.0, 1_000_000.0}
        },
        doc_charge: 3_000.0,
        bank_stmt_window_months: 6,
        bkp_min_vintage_months: 12,
        min_turnover: 2_500_000.0,
        min_turnover_sep: 1_000_000.0,
        cibil_general: 680,
        cibil_bkp: 680,
        cmr_threshold: 6,
        # PARKED: DST policy pages provided do not state a churn-of-turnover
        # requirement anywhere. Defaulting to the Main/Kerala 60% floor -
        # confirm with Ardent whether DST carries this check at all.
        churn_floor_pct: 60.0,
        # DST GTP: flat 75% FOIR (+5% AGM deviation per Deviation Matrix item
        # 18, still handled generically by tier_foir), flat 1.5 ABB/EMI.
        foir: %{
          "GTP" => %{breakpoint: nil, low: 75.0, high: 75.0}
        },
        abb_emi: %{
          "GTP" => %{breakpoint: nil, low: 1.5, high: 1.5}
        }
      },
      kerala: %{
        programs_offered: ["GTP", "GRP", "GST", "BKP"],
        band: %{
          "GTP" => {500_000.0, 10_000_000.0},
          "GRP" => {500_000.0, 10_000_000.0},
          "GST" => {500_000.0, 10_000_000.0},
          "BKP" => {500_000.0, 10_000_000.0}
        },
        doc_charge: 2_500.0,
        bank_stmt_window_months: 12,
        bkp_min_vintage_months: 24,
        min_turnover: 40_000_000.0,
        min_turnover_sep: 40_000_000.0,
        cibil_general: 650,
        # PARKED: Kerala policy pages restate the general Credit Bureau check
        # (650) but do not separately restate a BKP-specific CIBIL threshold
        # the way the Main policy does (680). Defaulting to the Main policy's
        # BKP split - confirm with Ardent.
        cibil_bkp: 680,
        cmr_threshold: 6,
        churn_floor_pct: 60.0,
        # Kerala GTP/GRP/GST: flat 65% FOIR (no amount tiering per the policy
        # pages read). ABB/EMI shares one table across GTP/BKP/GRP (unlike
        # Main, where GRP is a flat 1.2): Rs.5-10L -> 1.2, Rs.10-20L -> 1.5.
        # PARKED: no tier above Rs.20L was shown in the pages read; defaulting
        # to 1.5 up to the Rs.100L ceiling - confirm with Ardent.
        foir: %{
          "GTP" => %{breakpoint: nil, low: 65.0, high: 65.0},
          "GRP" => %{breakpoint: nil, low: 65.0, high: 65.0},
          "GST" => %{breakpoint: nil, low: 65.0, high: 65.0}
        },
        abb_emi: %{
          "GTP" => %{breakpoint: 1_000_000.0, low: 1.2, high: 1.5},
          "GRP" => %{breakpoint: 1_000_000.0, low: 1.2, high: 1.5}
        }
      }
    }

    variant_config = Map.get(policy_config, policy_variant)
    programs_offered = variant_config.programs_offered

    variant_label =
      case policy_variant do
        :dst -> "DST"
        :kerala -> "Kerela (Kerala)"
        :main -> "Retail (2L-100L)"
      end

    # DST vintage-gated amount/tenure ceiling (DST pg.4): 1yr -> Rs.3L/12mo,
    # 2yr -> Rs.5L/18mo, above 2yr -> Rs.10L/24mo. Only applies to the DST
    # channel - Main/Kerala have no such vintage-tiered ceiling. Boundary
    # reading: <2yr -> tier 1, 2-<3yr -> tier 2, >=3yr -> tier 3 (the source
    # table uses "1 year"/"2 years"/"Above 2 years" as row labels without
    # exact boundary wording - this is the most defensible reading, flagged
    # for Ardent confirmation).
    vintage_years = to_num.(get2.(business_info, :years_in_business, "years_in_business"))

    dst_vintage_cap =
      cond do
        policy_variant != :dst -> nil
        is_nil(vintage_years) -> nil
        vintage_years < 2 -> %{amount: 300_000.0, tenure_months: 12}
        vintage_years < 3 -> %{amount: 500_000.0, tenure_months: 18}
        true -> %{amount: 1_000_000.0, tenure_months: 24}
      end

    canonical_program_order = ["ITR", "GTP", "BKP", "GRP", "GST"]

    assessment_program_options =
      canonical_program_order
      |> Enum.filter(&(&1 in programs_offered))
      |> Enum.map(fn
        "GRP" -> "GRP-SEP"
        p -> p
      end)

    selected_program = Map.get(lr_udf, "Assessment Program*")

    assessed_turnover = to_num.(Map.get(bi_udf, "Assessed Annual Turnover"))

    industry_class = Map.get(bi_udf, "Industry Classification")

    resolved_industry_margin =
      case industry_class do
        nil -> nil
        "" -> nil
        label -> Map.get(eligibility_industry_margin_pct_by_label, label)
      end

    # Margin-source overrides now live on loan_requirement.udfd (Eligibility
    # Check), not business_info - business_info only captures Industry
    # Classification, which drives the default (Industry-sourced) margin.
    manual_margin = to_num.(Map.get(lr_udf, "Industry Margin %"))

    # Prefer Industry Classification lookup; fall back to manual Industry Margin % UDF
    industry_margin_pct = resolved_industry_margin || manual_margin

    gtp_margin_source = Map.get(lr_udf, "GTP Margin Source") || "Industry"
    gst_margin_source = Map.get(lr_udf, "GST Margin Source") || "Industry"

    # G-05: financial_margin is passed in by the caller (computed from
    # latest_fy, which isn't bound yet at this point in the function) rather
    # than closed over here. Also: never propagate a zero/negative margin -
    # the CAM's GST tab has shipped a margin of 0, which zeroes assessed
    # income outright.
    considered_margin = fn source, financial_margin ->
      raw =
        case source do
          "Manual" -> manual_margin
          "Financial" -> financial_margin || manual_margin || industry_margin_pct
          _ -> industry_margin_pct || manual_margin
        end

      if is_number(raw) and raw > 0, do: raw, else: nil
    end

    # ---- Financial / ITR rows (latest + previous by financial_year when present)
    fi =
      as_map.(
        get2.(first_entity, :sole_proprietorship_financial_info, "sole_proprietorship_financial_info") ||
          get2.(first_entity, :company_financial_info, "company_financial_info") ||
          get2.(first_entity, :partnership_firm_financial_info, "partnership_firm_financial_info")
      )

    itr_fin_rows =
      as_list.(
        get2.(fi, :sole_proprietorship_itr_and_financials, "sole_proprietorship_itr_and_financials") ||
          get2.(fi, :company_itr_and_financials, "company_itr_and_financials") ||
          get2.(fi, :partnership_firm_itr_and_financials, "partnership_firm_itr_and_financials")
      )

    itr_rows =
      Enum.map(itr_fin_rows, fn row ->
        r = as_map.(row)
        pl =
          as_map.(
            get2.(r, :sole_proprietorship_profit_and_loss_account, "sole_proprietorship_profit_and_loss_account") ||
              get2.(r, :company_profit_and_loss_account, "company_profit_and_loss_account") ||
              get2.(r, :partnership_firm_profit_and_loss_account, "partnership_firm_profit_and_loss_account")
          )
        bs =
          as_map.(
            get2.(r, :sole_proprietorship_balance_sheet, "sole_proprietorship_balance_sheet") ||
              get2.(r, :company_balance_sheet, "company_balance_sheet") ||
              get2.(r, :partnership_firm_balance_sheet, "partnership_firm_balance_sheet")
          )
        itr =
          as_map.(
            get2.(r, :sole_proprietorship_itr, "sole_proprietorship_itr") ||
              get2.(r, :company_itr, "company_itr") ||
              get2.(r, :partnership_firm_itr, "partnership_firm_itr")
          )
        debits =
          as_map.(
            get2.(pl, :sole_proprietorship_debits, "sole_proprietorship_debits") ||
              get2.(pl, :company_debits, "company_debits") ||
              get2.(pl, :partnership_firm_debits, "partnership_firm_debits") ||
              pl
          )
        %{
          fy: get2.(r, :financial_year, "financial_year"),
          total_revenue: normalize_money.(get2.(pl, :total_revenue, "total_revenue")),
          cogs: normalize_money.(get2.(debits, :cogs, "cogs")),
          pat: normalize_money.(get2.(pl, :profit_after_tax, "profit_after_tax")),
          cash_profit: normalize_money.(get2.(pl, :cash_profit, "cash_profit")),
          ebidta: normalize_money.(get2.(debits, :ebidta, "ebidta") || get2.(debits, :ebitda, "ebitda")),
          interest: normalize_money.(get2.(debits, :interest_expense, "interest_expense")),
          dep_amort: normalize_money.(
            get2.(debits, :depreciation_and_amortisation, "depreciation_and_amortisation") ||
              get2.(debits, :depreciation_and_amortization, "depreciation_and_amortization")
          ),
          director_rem: normalize_money.(get2.(debits, :director_remuneration, "director_remuneration")),
          total_debt: normalize_money.(get2.(bs, :total_debt, "total_debt")),
          total_liabilities: normalize_money.(get2.(bs, :total_liabilities, "total_liabilities")),
          tnw: to_num.(Map.get(udf_map.(bs), "Tangible Net Worth")) ||
            normalize_money.(get2.(bs, :total_equity, "total_equity")),
          itr_filing_date: get2.(itr, :itr_filing_date, "itr_filing_date"),
          house_property: normalize_money.(get2.(itr, :house_property, "house_property")),
          other_income: normalize_money.(get2.(itr, :income_from_other_sources, "income_from_other_sources")),
          finance_type: get2.(r, :finance_type, "finance_type")
        }
      end)
      # Audited-only, mirroring bre.exs's prod_audited_rows - an Unaudited or
      # Projected row with a later-sorting financial_year string must not win
      # "latest FY" over an actual audited one.
      |> Enum.filter(fn r -> to_string(r.finance_type) == "Audited" end)
      # G-07: parse the leading year to an integer before sorting - a raw
      # string sort mis-ranks any financial_year format that isn't a
      # zero-padded, equal-length "YYYY-YY" string across every row.
      |> Enum.sort_by(
        fn r ->
          case Integer.parse(to_string(r.fy || "")) do
            {year, _} -> year
            :error -> -1
          end
        end,
        :desc
      )

    latest_fy = List.first(itr_rows) || %{}
    prev_fy = Enum.at(itr_rows, 1) || %{}

    # ---- Banking
    banking_analyses =
      entities
      |> Enum.flat_map(fn e ->
        as_list.(
          get2.(e, :sole_proprietorship_banking_analysis, "sole_proprietorship_banking_analysis") ||
            get2.(e, :company_banking_analysis, "company_banking_analysis") ||
            get2.(e, :partnership_firm_banking_analysis, "partnership_firm_banking_analysis")
        )
      end)

    # TODO(BRE-phase): confirm churn numerator - using business_credits (Money→₹) per Decisions #2
    # G-12b: business_credits has been observed carrying the CAM's raw
    # unsplit total inflow (identical to total_credits). Where total_credits
    # is separately populated alongside contra_credits/non_business_credits/
    # loan_disbursals, net them out per K11's spec; otherwise fall back to
    # business_credits as-is (today's CAM reality - no behaviour change
    # until the CAM template starts populating the breakdown fields).
    banking_credit_amount =
      banking_analyses
      |> Enum.reduce(nil, fn a, acc ->
        c =
          as_map.(
            get2.(a, :sole_proprietorship_banking_credit, "sole_proprietorship_banking_credit") ||
              get2.(a, :company_banking_credit, "company_banking_credit") ||
              get2.(a, :partnership_firm_banking_credits, "partnership_firm_banking_credits")
          )

        total = normalize_money.(get2.(c, :total_credits, "total_credits"))
        contra = normalize_money.(get2.(c, :contra_credits, "contra_credits"))
        non_business = normalize_money.(get2.(c, :non_business_credits, "non_business_credits"))
        loan_disbursals = normalize_money.(get2.(c, :loan_disbursals, "loan_disbursals"))
        business = normalize_money.(get2.(c, :business_credits, "business_credits"))

        amt =
          if is_number(total),
            do: total - (contra || 0.0) - (non_business || 0.0) - (loan_disbursals || 0.0),
            else: business

        if is_nil(amt), do: acc, else: (acc || 0.0) + amt
      end)

    # credit_txn_count = total_credits - contra_credits (COUNTS - BKP window check only)
    credit_txn_count =
      banking_analyses
      |> Enum.reduce(nil, fn a, acc ->
        c =
          as_map.(
            get2.(a, :sole_proprietorship_banking_credit, "sole_proprietorship_banking_credit") ||
              get2.(a, :company_banking_credit, "company_banking_credit") ||
              get2.(a, :partnership_firm_banking_credits, "partnership_firm_banking_credits")
          )
        total = to_num.(get2.(c, :total_credits, "total_credits"))
        contra = to_num.(get2.(c, :contra_credits, "contra_credits")) || 0.0
        if is_nil(total), do: acc, else: (acc || 0.0) + (total - contra)
      end)

    abb =
      banking_analyses
      |> Enum.map(fn a -> normalize_money.(get2.(a, :average_bank_balance, "average_bank_balance")) end)
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> nil
        nums -> Enum.sum(nums) / length(nums)
      end

    # G-09: matrix items 13/14 are a 6-month window, but this summed every
    # banking_analyses row present (a 12-month CAM silently doubles the real
    # figure). banking_analyses is not date-sorted, so sort most-recent-first
    # (mirrors bre.exs's prod_bd_key) and take only the last 6 months before
    # summing - scoped to a local list so ABB/credits/account-age, which
    # correctly use the full period elsewhere in this function, are untouched.
    banking_analyses_last6 =
      banking_analyses
      |> Enum.sort_by(
        fn a ->
          date =
            get2.(a, :statement_to, "statement_to") || get2.(a, :statement_from, "statement_from") ||
              get2.(a, :last_transaction_date, "last_transaction_date")

          if match?(%Date{}, date), do: Date.to_erl(date), else: {0, 0, 0}
        end,
        :desc
      )
      |> Enum.take(6)

    iw_returns =
      banking_analyses_last6
      |> Enum.flat_map(fn a ->
        hy =
          as_list.(
            get2.(a, :sole_proprietorship_hygiene_check, "sole_proprietorship_hygiene_check") ||
              get2.(a, :company_hygiene_check, "company_hygiene_check") ||
              get2.(a, :partnership_firm_hygiene_checks, "partnership_firm_hygiene_checks")
          )
        Enum.map(hy, fn h -> to_num.(get2.(h, :no_of_iw_cheque_returns, "no_of_iw_cheque_returns")) end)
      end)
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> nil
        nums -> Enum.sum(nums)
      end

    ow_returns =
      banking_analyses_last6
      |> Enum.flat_map(fn a ->
        hy =
          as_list.(
            get2.(a, :sole_proprietorship_hygiene_check, "sole_proprietorship_hygiene_check") ||
              get2.(a, :company_hygiene_check, "company_hygiene_check") ||
              get2.(a, :partnership_firm_hygiene_checks, "partnership_firm_hygiene_checks")
          )
        Enum.map(hy, fn h -> to_num.(get2.(h, :no_of_ow_cheque_returns, "no_of_ow_cheque_returns")) end)
      end)
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> nil
        nums -> Enum.sum(nums)
      end

    account_ages =
      entities
      |> Enum.flat_map(fn e ->
        as_list.(
          get2.(e, :sole_proprietorship_bank_accounts, "sole_proprietorship_bank_accounts") ||
            get2.(e, :company_bank_accounts, "company_bank_accounts") ||
            get2.(e, :partnership_firm_bank_accounts, "partnership_firm_bank_accounts")
        )
      end)
      |> Enum.map(fn acct -> to_num.(get2.(acct, :account_age, "account_age")) end)
      |> Enum.reject(&is_nil/1)

    # G-10: prefer a derived vintage over the manually-typed account_age - a
    # hand-entered figure sitting exactly on the BKP vintage floor is
    # unverifiable. No existing_loans/lender-name join exists in this
    # function (unlike bre.exs's fuller fix), so this only derives from the
    # earliest banking statement on file - understates vintage whenever the
    # collected statement window is shorter than the account's real age, but
    # that direction is safer than trusting an unverified manual figure.
    earliest_statement =
      banking_analyses
      |> Enum.map(fn a ->
        get2.(a, :statement_from, "statement_from") || get2.(a, :statement_to, "statement_to")
      end)
      |> Enum.filter(fn d -> match?(%Date{}, d) end)
      |> case do
        [] -> nil
        dates -> Enum.min_by(dates, &Date.to_erl/1)
      end

    derived_account_age =
      if match?(%Date{}, earliest_statement),
        do: Date.diff(Date.utc_today(), earliest_statement) / 30.44,
        else: nil

    max_account_age = derived_account_age || if(account_ages == [], do: nil, else: Enum.max(account_ages))

    credit_txn_single =
      banking_analyses
      |> Enum.map(fn a ->
        c =
          as_map.(
            get2.(a, :sole_proprietorship_banking_credit, "sole_proprietorship_banking_credit") ||
              get2.(a, :company_banking_credit, "company_banking_credit") ||
              get2.(a, :partnership_firm_banking_credits, "partnership_firm_banking_credits")
          )
        to_num.(get2.(c, :no_of_credit_transactions, "no_of_credit_transactions"))
      end)
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> nil
        nums -> Enum.sum(nums)
      end

    # ---- Existing EMI (FOIR): only sum when obligated_for_foir true; if none flagged, sum all
    # TODO(confirm): nil obligated_for_foir treatment when some loans are flagged
    loans_all_raw =
      entities
      |> Enum.flat_map(fn e ->
        cis =
          as_list.(
            get2.(e, :sole_proprietorship_credit_info, "sole_proprietorship_credit_info") ||
              get2.(e, :company_credit_info, "company_credit_info") ||
              get2.(e, :partnership_firm_credit_info, "partnership_firm_credit_info")
          )
        Enum.flat_map(cis, fn ci ->
          as_list.(
            get2.(ci, :sole_proprietorship_existing_loans, "sole_proprietorship_existing_loans") ||
              get2.(ci, :company_existing_loans, "company_existing_loans") ||
              get2.(ci, :partnership_firm_existing_loans, "partnership_firm_existing_loans")
          )
        end)
      end)

    # Obligations excluded from FOIR/DSCR per policy (Main pg.6/7/9/10, Kerala
    # pg.4, DST pg.6): KCC / Credit Card / Gold loan interest, and any loan
    # closing within 6 months of disbursement. Applied before the
    # obligated_for_foir flag so these are excluded regardless of how that
    # flag was set.
    to_date_loose = fn
      %Date{} = d -> d
      %DateTime{} = dt -> DateTime.to_date(dt)
      %NaiveDateTime{} = ndt -> NaiveDateTime.to_date(ndt)
      s when is_binary(s) ->
        case Date.from_iso8601(s) do
          {:ok, d} -> d
          _ -> nil
        end
      _ -> nil
    end

    loan_closing_within_6_months? = fn loan ->
      lm = as_map.(loan)
      start_date = to_date_loose.(get2.(lm, :loan_start_date, "loan_start_date"))
      tenure_months = to_num.(get2.(lm, :repayment_tenure, "repayment_tenure"))

      case {start_date, tenure_months} do
        {%Date{} = sd, t} when is_number(t) and t > 0 ->
          # Calendar-independent approximation (avg 30.44 days/month) - adequate
          # for a 6-month administrative carve-out, not a financial calculation.
          maturity = Date.add(sd, round(t * 30.44))
          Date.diff(maturity, Date.utc_today()) <= 183

        _ ->
          false
      end
    end

    # PARKED: "KCC" (Kisan Credit Card) has no exact match in the current
    # loan_type option set (only "Cash Credit", "Business Loan", etc. exist -
    # see the Loan Type UDF options). Excluding exact matches only for now;
    # confirm with Ardent how KCC facilities are tagged in this schema before
    # extending this match (e.g. to "Cash Credit").
    foir_excluded_loan_type? = fn loan ->
      get2.(as_map.(loan), :loan_type, "loan_type") in ["Credit Card", "Gold Loan"]
    end

    loans_all =
      Enum.reject(loans_all_raw, fn loan ->
        foir_excluded_loan_type?.(loan) or loan_closing_within_6_months?.(loan)
      end)

    flagged_loans =
      Enum.filter(loans_all, fn loan ->
        get2.(as_map.(loan), :obligated_for_foir, "obligated_for_foir") in [true, "true", "True", "Yes", "yes", 1, "1"]
      end)

    existing_emi_source = if flagged_loans == [], do: loans_all, else: flagged_loans

    existing_emi =
      Enum.reduce(existing_emi_source, 0.0, fn loan, sum ->
        sum + (normalize_money.(get2.(as_map.(loan), :monthly_obligations, "monthly_obligations")) || 0.0)
      end)

    # ---- Sister-concern FOIR-always obligations + completeness-gated income uplift
    # Mirrors bre.exs prod_sister_concerns_* (registry on sole_proprietorship_business_info.udfd).
    sc_yes? = fn v -> v in [true, "true", "True", "Yes", "yes", 1, "1"] end
    sc_uploaded? = fn status -> to_string(status || "") == "Uploaded" end

    sc_slice_complete? = fn concern, slice ->
      block = as_map.(Map.get(concern, slice) || %{})

      case slice do
        "businfo" ->
          sc_uploaded?.(Map.get(block, "business_proof_status")) or sc_yes?.(Map.get(block, "complete"))

        "banking" ->
          (sc_uploaded?.(Map.get(block, "statement_status")) and
             is_number(to_num.(Map.get(block, "monthly_inflow")))) or sc_yes?.(Map.get(block, "complete"))

        "itr" ->
          (sc_uploaded?.(Map.get(block, "itr_status")) and
             is_number(to_num.(Map.get(block, "declared_annual_income")))) or sc_yes?.(Map.get(block, "complete"))

        _ ->
          false
      end
    end

    sc_complete? = fn concern ->
      Enum.all?(["businfo", "banking", "itr"], fn s -> sc_slice_complete?.(concern, s) end)
    end

    sister_concerns_all =
      entities
      |> Enum.flat_map(fn e ->
        infos =
          as_list.(
            get2.(e, :sole_proprietorship_business_info, "sole_proprietorship_business_info")
          )

        Enum.flat_map(infos, fn bi ->
          u = udf_map.(bi)
          registry = as_list.(Map.get(u, "sister_concerns"))

          if registry != [] do
            registry
          else
            if sc_yes?.(Map.get(u, "Declare Sister Concern")) and
                 Map.get(u, "Sister Concern ID") not in [nil, "", []] do
              [
                %{
                  "concern_id" => Map.get(u, "Sister Concern ID"),
                  "status" => "active",
                  "businfo" => %{
                    "business_proof_status" => Map.get(u, "SC Business Proof Status"),
                    "complete" => Map.get(u, "SC Business Proof Status") == "Uploaded"
                  },
                  "banking" => %{
                    "statement_status" => Map.get(u, "SC Banking Statement Status"),
                    "monthly_inflow" => Map.get(u, "SC Monthly Inflow"),
                    "monthly_obligations" => Map.get(u, "SC Monthly Obligations"),
                    "complete" =>
                      Map.get(u, "SC Banking Statement Status") == "Uploaded" and
                        Map.get(u, "SC Monthly Inflow") not in [nil, "", []]
                  },
                  "itr" => %{
                    "itr_status" => Map.get(u, "SC ITR Status"),
                    "declared_annual_income" => Map.get(u, "SC Declared Annual Income"),
                    "declared_monthly_liabilities" => Map.get(u, "SC Declared Monthly Liabilities"),
                    "complete" =>
                      Map.get(u, "SC ITR Status") == "Uploaded" and
                        Map.get(u, "SC Declared Annual Income") not in [nil, "", []]
                  }
                }
              ]
            else
              []
            end
          end
        end)
      end)

    sister_concerns_active =
      Enum.filter(sister_concerns_all, fn c ->
        to_string(Map.get(c, "status") || "active") != "void"
      end)

    sister_concerns_complete = Enum.filter(sister_concerns_active, sc_complete?)

    sc_monthly_income =
      sister_concerns_complete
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
      |> Enum.sum()

    sc_obligations =
      sister_concerns_active
      |> Enum.map(fn c ->
        banking = as_map.(Map.get(c, "banking"))
        itr = as_map.(Map.get(c, "itr"))
        (to_num.(Map.get(banking, "monthly_obligations")) || 0.0) +
          (to_num.(Map.get(itr, "declared_monthly_liabilities")) || 0.0)
      end)
      |> Enum.sum()

    # FOIR-always: sister obligations count even when docs incomplete.
    existing_emi = existing_emi + sc_obligations

    # ---- Bureau (constitution-driven)
    credit_infos =
      entities
      |> Enum.flat_map(fn e ->
        as_list.(
          get2.(e, :sole_proprietorship_credit_info, "sole_proprietorship_credit_info") ||
            get2.(e, :company_credit_info, "company_credit_info") ||
            get2.(e, :partnership_firm_credit_info, "partnership_firm_credit_info")
        )
      end)

    cibil_scores =
      credit_infos
      |> Enum.map(fn ci -> to_num.(get2.(ci, :credit_score, "credit_score")) end)
      |> Enum.reject(&is_nil/1)

    cmr_ranks =
      credit_infos
      |> Enum.map(fn ci -> to_num.(Map.get(udf_map.(ci), "CMR Rank (1-10)")) end)
      |> Enum.reject(&is_nil/1)

    # bureau_ok?/single-threshold check replaced in Phase 2 by bureau_deviation_for/1
    # below, which is program-aware (BKP uses variant_config.cibil_bkp = 680,
    # other programs use variant_config.cibil_general = 650 for Main/Kerala,
    # both 680 for DST) and tier-aware (CIBIL/CMR breaches route to Director/MD
    # per the Deviation Matrix instead of being an automatic hard fail).
    # TODO(confirm): Partnership still follows the Sole-Prop CIBIL path here -
    # unconfirmed with Ardent whether partner-level aggregation should apply.

    bureau_display =
      cond do
        String.contains?(to_string(constitution), "Company") ->
          "CMR " <> (if cmr_ranks == [], do: "-", else: fmt.(Enum.max(cmr_ranks)))
        true ->
          "CIBIL " <> (if cibil_scores == [], do: "-", else: fmt.(Enum.min(cibil_scores)))
      end

    # ---- GST analysis
    gst_analyses =
      entities
      |> Enum.flat_map(fn e ->
        gst =
          as_map.(
            get2.(e, :sole_proprietorship_gst, "sole_proprietorship_gst") ||
              get2.(e, :company_gst, "company_gst") ||
              get2.(e, :partnership_firm_gst, "partnership_firm_gst")
          )
        returns =
          as_list.(
            get2.(gst, :sole_proprietorship_gst_returns, "sole_proprietorship_gst_returns") ||
              get2.(gst, :company_gst_returns, "company_gst_returns") ||
              get2.(gst, :partnership_firm_gst_returns, "partnership_firm_gst_returns")
          )
        Enum.map(returns, fn ret ->
          as_map.(
            get2.(ret, :sole_proprietorship_gst_analysis, "sole_proprietorship_gst_analysis") ||
              get2.(ret, :company_gst_analysis, "company_gst_analysis") ||
              get2.(ret, :partnership_firm_gst_analysis, "partnership_firm_gst_analysis")
          )
        end)
      end)

    gst_turnover_12m =
      gst_analyses
      |> Enum.map(fn ga ->
        to_num.(Map.get(udf_map.(ga), "GST Turnover 12M")) ||
          normalize_money.(get2.(ga, :gross_sales, "gross_sales"))
      end)
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> nil
        nums -> Enum.sum(nums)
      end

    # G-02: policy requires signed-off bill/ledger evidence before cash sales
    # can be considered at all ("mandatory... otherwise cash sales cannot be
    # considered") - an unsupported figure must not be considered, so zero it
    # out rather than let a mis-sourced CAM value flow into assessed income.
    cash_sales_truthy? = fn value -> value in [true, "true", "True", "Yes", "yes", 1, "1"] end

    cash_sales_supported? =
      gst_analyses
      |> Enum.any?(fn ga -> cash_sales_truthy?.(Map.get(udf_map.(ga), "Cash Sales Supported")) end)

    cash_sales_validated =
      if cash_sales_supported? do
        gst_analyses
        |> Enum.map(fn ga -> to_num.(Map.get(udf_map.(ga), "Cash Sales Validated")) end)
        |> Enum.reject(&is_nil/1)
        |> case do
          [] -> nil
          nums -> Enum.sum(nums)
        end
      end

    # DST-only capture surface for the GTP cash-sales uplift: three separate
    # monthly totals on *_other_income_and_expenses (sole_proprietorship only -
    # no PF/Company form exists for this). This replaces the old
    # cash_sales_validated x (2/3) approach, which assumed the single GST-
    # analysis field already held a raw 3-month total; per-month capture
    # removes that assumption and matches bre.exs and the DST policy's own
    # worked example (10,000/15,000/25,000 -> avg 16,667 -> considered 33,333).
    dst_cash_sales_months =
      entities
      |> Enum.flat_map(fn e ->
        fin =
          as_map.(
            get2.(e, :sole_proprietorship_financial_info, "sole_proprietorship_financial_info") ||
              get2.(e, :partnership_firm_financial_info, "partnership_firm_financial_info") ||
              get2.(e, :company_financial_info, "company_financial_info")
          )

        records =
          as_list.(
            get2.(fin, :sole_proprietorship_other_income_and_expenses, "sole_proprietorship_other_income_and_expenses")
          )

        Enum.flat_map(records, fn rec ->
          udfd = udf_map.(rec)

          [
            to_num.(Map.get(udfd, "Month 1 Revenue*")),
            to_num.(Map.get(udfd, "Month 2 Revenue*")),
            to_num.(Map.get(udfd, "Month 3 Revenue*"))
          ]
        end)
      end)
      |> Enum.reject(&is_nil/1)

    # ---- Shared loan terms (monthly only)
    # G-22: reject a probable-fraction ROI (e.g. 0.28 instead of 28) - the CAM
    # stores it percent-formatted (a fraction); no real ROI is below 1%.
    roi_pct_raw = to_num.(get2.(loan_req, :applied_loan_interest, "applied_loan_interest"))
    roi_pct = if is_number(roi_pct_raw) and roi_pct_raw > 0 and roi_pct_raw < 1, do: nil, else: roi_pct_raw
    tenure_m =
      case get2.(loan_req, :applied_loan_tenure, "applied_loan_tenure") do
        v when is_integer(v) -> v
        v when is_binary(v) ->
          case Integer.parse(v) do
            {i, _} -> i
            _ -> nil
          end
        v when is_number(v) -> trunc(v)
        _ -> nil
      end

    # emi = PMT(ROI/12, tenure, amount)
    calc_emi = fn amount ->
      p = to_num.(amount)
      r = if roi_pct, do: roi_pct / 12.0 / 100.0, else: nil
      n = tenure_m
      cond do
        is_nil(p) or is_nil(r) or is_nil(n) or p <= 0 or r <= 0 or n <= 0 -> nil
        true ->
          pow = :math.pow(1 + r, n)
          (p * r * pow) / (pow - 1)
      end
    end

    # eligibility_pv = PV(ROI/12, tenure, -net_disposable)
    calc_pv = fn net_disposable ->
      pmt = to_num.(net_disposable)
      r = if roi_pct, do: roi_pct / 12.0 / 100.0, else: nil
      n = tenure_m
      cond do
        is_nil(pmt) or is_nil(r) or is_nil(n) or pmt <= 0 or r <= 0 or n <= 0 -> nil
        true ->
          pow = :math.pow(1 + r, n)
          pmt * (pow - 1) / (r * pow)
      end
    end

    foir_fixed = fn program, amount ->
      a = to_num.(amount) || 0.0

      case Map.get(variant_config.foir || %{}, program) do
        nil -> nil
        %{breakpoint: nil, low: v} -> v
        %{breakpoint: bp, low: lo, high: hi} -> if a <= bp, do: lo, else: hi
      end
    end

    abb_emi_required = fn program, amount ->
      a = to_num.(amount) || 0.0

      case Map.get(variant_config.abb_emi || %{}, program) do
        nil -> nil
        %{breakpoint: nil, low: v} -> v
        %{breakpoint: bp, low: lo, high: hi} -> if a <= bp, do: lo, else: hi
      end
    end

    # Churn in bank account to be minimum churn_floor_pct of turnover - a single
    # flat floor per policy (Main/Kerala confirmed 60%; DST PARKED at the same
    # default pending Ardent confirmation - see policy_config above), applied
    # identically across all programs including BKP. Previously this was five
    # different hardcoded per-program thresholds (80/80/50/90/50) matching no
    # policy document; now sourced from variant_config so it also flexes by
    # channel once Phase 5/6 populate channel-specific values.
    churn_floor = variant_config.churn_floor_pct

    calc_churn = fn _program ->
      to = assessed_turnover || latest_fy[:total_revenue]

      if to && to > 0 && banking_credit_amount,
        do: banking_credit_amount / to * 100.0,
        else: nil
    end

    band = variant_config.band

    # Shared requested amount for ALL 5 programs (core money → rupees).
    # Maker checks which Assessment Program* that single amount can pass.
    requested_amount =
      normalize_money.(get2.(loan_req, :applied_loan_amount, "applied_loan_amount"))

    proposed_for = fn _program -> requested_amount end

    usl_from = to_num.(Map.get(bi_udf, "USL from promoters")) || 0.0
    usl_to = to_num.(Map.get(bi_udf, "USL to promoters")) || 0.0
    positive_pat = Map.get(bi_udf, "Positive PAT last 2 years")
    positive_tnw = Map.get(bi_udf, "Positive TNW last 2 years")
    business_growth = Map.get(bi_udf, "Business Growth")

    # ---------- Phase 2: deviation / DOA model ----------
    # Structured deviation replacing the old {message, "Managing Director"}
    # tuples and the string-matched hard_fails check. Tiers sourced from the
    # "Empowerment & Deviation Matrix - UBL" (ACPL_UBL, 24-07-2026). Only
    # deviations already present in the code are retiered here - existing
    # numeric thresholds are untouched except bureau (pulled forward from
    # Phase 3 since it shares this exact code surface - see cibil_threshold_for
    # below). New checks from the matrix with no existing computation
    # (industry margin uplift, banking turnover dip) are deferred to Phase 4.
    #
    # authority is one of :agm | :director | :md | :not_allowed.
    # :not_allowed means the breach exceeds even MD's ceiling - nobody in
    # this workflow may approve it.
    mk_dev = fn code, message, authority ->
      %{code: code, message: message, authority: authority}
    end

    tier_label = fn
      :agm -> "AGM - Credit & Ops"
      :director -> "Director (<= Rs.20L)"
      :md -> "Managing Director (<= Rs.100L)"
      :not_allowed -> "Not allowed"
      :none -> "No approval required"
      _ -> "-"
    end

    # DSCR: base 1.0. Director covers 0.9-1.0, MD covers 0.8-0.9, below 0.8
    # nobody may approve (Deviation Matrix item 31).
    tier_dscr = fn dscr ->
      cond do
        is_nil(dscr) -> nil
        dscr >= 1.0 -> nil
        dscr >= 0.9 -> :director
        dscr >= 0.8 -> :md
        true -> :not_allowed
      end
    end

    # Leverage TOL/(TNW+USL from-to). Base 4.0; matrix item 32 lists the same
    # "Maximum 6" ceiling under both Director and MD (transcribed as given -
    # this duplication looks like it may be a matrix authoring error, flag to
    # Ardent). Previously this was an automatic hard fail at >=4.0 with no
    # deviation route at all - that contradicts this matrix and has been
    # corrected here.
    tier_leverage = fn leverage ->
      cond do
        is_nil(leverage) -> nil
        leverage < 4.0 -> nil
        leverage <= 6.0 -> :director
        true -> :not_allowed
      end
    end

    # Commercial CIBIL / CMR rank. Base 6; Director up to 7, MD up to 8
    # (Deviation Matrix item 17c). Previously an automatic hard fail at >6
    # with no deviation route - corrected here.
    tier_cmr = fn cmr ->
      cond do
        is_nil(cmr) -> nil
        cmr <= 6 -> nil
        cmr <= 7 -> :director
        cmr <= 8 -> :md
        true -> :not_allowed
      end
    end

    # Consumer CIBIL score below the applicable threshold. Director covers a
    # further 10-point shortfall, MD a further 50-point shortfall (Deviation
    # Matrix item 17a). Previously an automatic hard fail below threshold -
    # corrected here.
    tier_cibil = fn score, threshold ->
      cond do
        is_nil(score) -> nil
        score >= threshold -> nil
        score >= threshold - 10 -> :director
        score >= threshold - 50 -> :md
        true -> :not_allowed
      end
    end

    cibil_threshold_for = fn program ->
      if program == "BKP", do: variant_config.cibil_bkp, else: variant_config.cibil_general
    end

    bureau_deviation_for = fn program ->
      cond do
        String.contains?(to_string(constitution), "Company") ->
          case cmr_ranks do
            [] -> mk_dev.("BUREAU", "No CMR rank on file", :not_allowed)
            nums ->
              cmr = Enum.max(nums)
              case tier_cmr.(cmr) do
                nil -> nil
                tier -> mk_dev.("BUREAU", "CMR #{fmt.(cmr)} > #{variant_config.cmr_threshold}", tier)
              end
          end

        true ->
          threshold = cibil_threshold_for.(program)

          case cibil_scores do
            [] -> mk_dev.("BUREAU", "No CIBIL score on file", :not_allowed)
            nums ->
              score = Enum.min(nums)
              case tier_cibil.(score, threshold) do
                nil -> nil
                tier -> mk_dev.("BUREAU", "CIBIL #{fmt.(score)} < #{threshold}", tier)
              end
          end
      end
    end

    # FOIR breach over the fixed ceiling. AGM +5pp, Director +15pp, MD +25pp
    # (Deviation Matrix item 18 - explicitly "for all business and ABB
    # Program also allowed", i.e. applies to BKP's 150% FOIR ceiling too,
    # distinct from the ABB/EMI ratio which has its own rule below and is
    # NOT deviation-eligible for BKP).
    tier_foir = fn actual_pct, ceiling_pct ->
      cond do
        is_nil(actual_pct) or is_nil(ceiling_pct) -> nil
        actual_pct <= ceiling_pct -> nil
        actual_pct <= ceiling_pct + 5.0 -> :agm
        actual_pct <= ceiling_pct + 15.0 -> :director
        actual_pct <= ceiling_pct + 25.0 -> :md
        true -> :not_allowed
      end
    end

    # ABB/EMI ratio shortfall. Deviation Matrix item 12 is explicitly marked
    # "Not applicable for ABB Program" (BKP) - no deviation route there at
    # all, matching the Policy Note's "No ABB/EMI deviation will be allowed"
    # for BKP. For other programs, Director/MD tolerate a shortfall of
    # "upto 0.5%"/"upto 0.8%" per the matrix; the raw text does not make the
    # units unambiguous against a ratio expressed as a decimal multiplier
    # (e.g. 1.2) rather than a percentage - interpreted here as ratio-point
    # shortfall (0.5 / 0.8), not percent-of-ratio. PARKED: confirm with Ardent.
    tier_abb_emi = fn actual, required, deviation_eligible? ->
      cond do
        is_nil(actual) or is_nil(required) -> nil
        actual >= required -> nil
        not deviation_eligible? -> :not_allowed
        actual >= required - 0.5 -> :director
        actual >= required - 0.8 -> :md
        true -> :not_allowed
      end
    end

    # Inward/outward cheque returns, count-only interpretation (Deviation
    # Matrix items 13-14 also offer a %-of-debit-transactions alternative,
    # but no debit-transaction-count field exists in the current banking
    # data to evaluate that branch - PARKED).
    tier_cheque_inward = fn count ->
      cond do
        is_nil(count) -> nil
        count <= 10 -> nil
        count <= 15 -> :director
        count <= 20 -> :md
        true -> :not_allowed
      end
    end

    tier_cheque_outward = fn count ->
      cond do
        is_nil(count) -> nil
        count <= 15 -> nil
        count <= 20 -> :director
        count <= 25 -> :md
        true -> :not_allowed
      end
    end

    # Revenue growth below the 10% minimum. Director tolerates down to flat
    # (0%) growth, MD down to a 10% decline (Deviation Matrix item 9a,
    # interpreted as shortfall-from-the-10%-requirement banding - PARKED,
    # confirm banding interpretation with Ardent).
    tier_revenue_growth = fn growth ->
      cond do
        is_nil(growth) -> nil
        growth >= 10.0 -> nil
        growth >= 0.0 -> :director
        growth >= -10.0 -> :md
        true -> :not_allowed
      end
    end

    # Banking turnover 6m-to-6m dip - tier resolver defined here for Phase 4
    # to consume once the underlying trend metric is computed; not wired
    # into any program yet (Deviation Matrix item 11: Director 15%, MD 25%).
    tier_banking_dip = fn dip_pct ->
      cond do
        is_nil(dip_pct) -> nil
        dip_pct <= 0.0 -> nil
        dip_pct <= 15.0 -> :director
        dip_pct <= 25.0 -> :md
        true -> :not_allowed
      end
    end

    # Minimum turnover / gross receipts not met (Deviation Matrix item 1).
    # Both Director and MD relief are capped at Rs.80L actual turnover; the
    # tier reached depends on the requested loan amount, not the shortfall
    # itself. Phase 3 corrects the underlying turnover threshold each
    # program tests against (currently a flat, policy-mismatched Rs.3 Cr in
    # ITR/GTP/GST) - this resolver only assigns authority once a shortfall
    # is flagged by that (still-to-be-corrected) check.
    tier_turnover_shortfall = fn turnover, loan_amount ->
      cond do
        is_nil(turnover) -> :not_allowed
        turnover > 8_000_000.0 -> :not_allowed
        is_nil(loan_amount) -> :not_allowed
        loan_amount <= 2_000_000.0 -> :director
        loan_amount <= 10_000_000.0 -> :md
        true -> :not_allowed
      end
    end

    # Deviation Matrix item 35: anything not explicitly named in items 1-34
    # is an "Out of Policy Deviation" - AGM/Credit Manager may NOT approve,
    # Director and MD may. Used below for program-specific gates (GRP
    # receipts/PAT floors, BKP vintage/credit-txn-count, positive-PAT/TNW,
    # business growth, program band fit) that have no dedicated matrix row.
    generic_out_of_policy_tier = :director

    # Per-proposal deviation count cap (Deviation Matrix item 24): a
    # Director-tier proposal may carry at most 3 deviations, an MD-tier
    # proposal at most 4 - regardless of what each individual deviation's
    # own tier would otherwise allow.
    required_tier = fn deviations ->
      authorities = Enum.map(deviations, & &1.authority)

      cond do
        :not_allowed in authorities -> :not_allowed
        :md in authorities -> :md
        :director in authorities -> :director
        :agm in authorities -> :agm
        true -> :none
      end
    end

    tier_deviation_cap = fn
      :director -> 3
      :md -> 4
      _ -> nil
    end

    # ---------- Phase 4: universal checks (apply to every program) ----------
    enquiry_count =
      credit_infos
      |> Enum.map(fn ci -> to_num.(get2.(ci, :number_of_enquiries, "number_of_enquiries")) end)
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> nil
        nums -> Enum.max(nums)
      end

    private_funding_accounts =
      banking_analyses
      |> Enum.map(fn a -> to_num.(Map.get(udf_map.(a), "Live Private Funding Accounts (count)")) end)
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> nil
        nums -> Enum.max(nums)
      end

    # G-15b: mirrors the same narrow derivation in bre.exs - only the one
    # mapping confirmed against a real case. An unmatched industry stays nil
    # rather than default to "None"; full coverage needs the policy-approved
    # Industry Classification -> Negative-List Activity table (646 labels).
    negative_list_from_industry = %{
      "Manufacturing > Manufacture of paper and paper products > Corrugated paper and paper board, paper cups, saucers, plates etc" => "Paper Product"
    }

    negative_list_activity =
      Map.get(bi_udf, "Negative-List Activity*") || Map.get(negative_list_from_industry, industry_class)

    # Commercial/Consumer CIBIL enquiry against unsecured business loan not
    # more than 7 in last 3 months (Main pg.5, Kerala pg.4). Director +3,
    # MD +5 (Deviation Matrix item 17G).
    # G-25: DST's own rule splits this into <=5 business-loan / <=3
    # personal-loan enquiries over a 2-month window (DST pg.5) - the CAM
    # doesn't supply this split today, so these are manual-capture UDFs
    # until the extractor can. DST is still evaluated against this rule
    # when the UDFs are absent (fallback), same as before.
    business_enquiries_2m =
      credit_infos
      |> Enum.map(fn ci -> to_num.(Map.get(udf_map.(ci), "Business Loan Enquiries (2M)")) end)
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> nil
        nums -> Enum.max(nums)
      end

    personal_enquiries_2m =
      credit_infos
      |> Enum.map(fn ci -> to_num.(Map.get(udf_map.(ci), "Personal Loan Enquiries (2M)")) end)
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> nil
        nums -> Enum.max(nums)
      end

    tier_enquiry = fn count ->
      cond do
        is_nil(count) -> nil
        count <= 7 -> nil
        count <= 10 -> :director
        count <= 12 -> :md
        true -> :not_allowed
      end
    end

    # Deviation Matrix item 20 (Funding under Negative list): Director up to
    # Rs.20L, MD up to Rs.25L. Kerala's fuller Negative/High-Risk-Profile
    # list (33 categories, split into two rule sets - item 21's "High Risk
    # Profile" additionally requires CIBIL > 740 and zero bounces in 12
    # months) is NOT captured by the existing "Negative-List Activity*" UDF
    # (8 generic options, no Negative/High-Risk split) - PARKED, treating any
    # non-"None" selection under this simpler item-20 ladder only.
    tier_negative_list = fn activity, loan_amount ->
      cond do
        is_nil(activity) or activity == "None" -> nil
        is_nil(loan_amount) -> :not_allowed
        loan_amount <= 2_000_000.0 -> :director
        loan_amount <= 2_500_000.0 -> :md
        true -> :not_allowed
      end
    end

    # PARKED: banking turnover 6m-to-6m (3m-to-3m DST) trend/dip check
    # (Deviation Matrix item 11, tier_banking_dip defined in Phase 2) is not
    # wired in - it needs trailing-window banking-credit sums that only a
    # monthly banking-analysis-breakdown schema could provide, and this task
    # has no visibility into that schema (same limitation as BKP's 3-window
    # credit-transaction check in Phase 3).
    universal_deviations =
      []
      |> then(fn d ->
        if policy_variant == :dst and business_enquiries_2m && personal_enquiries_2m do
          if business_enquiries_2m > 5 or personal_enquiries_2m > 3 do
            d ++ [mk_dev.("ENQUIRY_COUNT", "DST enquiries (2M): #{fmt.(business_enquiries_2m)} business / #{fmt.(personal_enquiries_2m)} personal > 5/3", :director)]
          else
            d
          end
        else
          case tier_enquiry.(enquiry_count) do
            nil -> d
            tier -> d ++ [mk_dev.("ENQUIRY_COUNT", "Bureau enquiries (3M) #{fmt.(enquiry_count)} > 7", tier)]
          end
        end
      end)
      |> then(fn d -> if private_funding_accounts && private_funding_accounts > 4, do: d ++ [mk_dev.("PRIVATE_FUNDING", "Live private funding accounts #{fmt.(private_funding_accounts)} > 4", generic_out_of_policy_tier)], else: d end)
      |> then(fn d -> case tier_negative_list.(negative_list_activity, requested_amount) do nil -> d; tier -> d ++ [mk_dev.("NEGATIVE_LIST", "Negative-list activity: #{negative_list_activity}", tier)] end end)
      |> then(fn d -> case tier_cheque_inward.(iw_returns) do nil -> d; tier -> d ++ [mk_dev.("CHEQUE_INWARD", "I/W returns in the last 6 months #{fmt.(iw_returns)} > 10", tier)] end end)
      |> then(fn d -> case tier_cheque_outward.(ow_returns) do nil -> d; tier -> d ++ [mk_dev.("CHEQUE_OUTWARD", "O/W returns in the last 6 months #{fmt.(ow_returns)} > 15", tier)] end end)
      |> then(fn d -> if dst_vintage_cap && tenure_m && tenure_m > dst_vintage_cap.tenure_months, do: d ++ [mk_dev.("DST_VINTAGE_TENURE", "Tenure #{tenure_m}mo exceeds #{dst_vintage_cap.tenure_months}mo cap for #{fmt.(vintage_years)}yr vintage (DST)", :not_allowed)], else: d end)
      # G-05: a Manual Industry Margin % override that exceeds the
      # Classification lookup has no approval trail today.
      |> then(fn d ->
        manual_override? =
          (gtp_margin_source == "Manual" or gst_margin_source == "Manual") and
            is_number(manual_margin) and is_number(industry_margin_pct) and manual_margin > industry_margin_pct

        if manual_override?,
          do: d ++ [mk_dev.("MARGIN_OVERRIDE", "Manual margin #{fmt.(manual_margin)}% vs classification lookup #{fmt.(industry_margin_pct)}%", generic_out_of_policy_tier)],
          else: d
      end)

    # ---------- per-program compute ----------
    compute_program = fn program ->
      {min_loan, max_loan_raw} = Map.get(band, program)
      max_loan = if dst_vintage_cap, do: min(max_loan_raw, dst_vintage_cap.amount), else: max_loan_raw
      proposed = proposed_for.(program)
      deviations = []

      {eligible, foir_or_cov, emi, extra_rows, deviations} =
        case program do
          "ITR" ->
            salary = latest_fy[:director_rem] || 0.0
            profit_dscr =
              (latest_fy[:pat] || 0.0) +
                (latest_fy[:dep_amort] || 0.0) +
                (latest_fy[:interest] || 0.0) +
                0.6 * salary

            emi_val = calc_emi.(proposed)
            annual_existing = existing_emi * 12.0
            annual_proposed = (emi_val || 0.0) * 12.0
            dscr_denom = annual_existing + annual_proposed
            dscr = if dscr_denom > 0, do: profit_dscr / dscr_denom, else: nil

            rev_l = latest_fy[:total_revenue]
            rev_p = prev_fy[:total_revenue]
            growth =
              if rev_l && rev_p && rev_p > 0, do: (rev_l / rev_p - 1.0) * 100.0, else: nil

            tnw = latest_fy[:tnw]

            # G-06: total_liabilities is populated with the full balance-sheet
            # footing (= Total Assets, includes net worth), not TOL - correct
            # to TOL = footing - TNW. total_debt remains the fallback when the
            # footing itself is absent (per F15's original intent).
            tol =
              if latest_fy[:total_liabilities] && tnw,
                do: latest_fy[:total_liabilities] - tnw,
                else: latest_fy[:total_liabilities] || latest_fy[:total_debt]
            leverage =
              if tnw && (tnw + usl_from - usl_to) != 0 && tol,
                do: tol / (tnw + usl_from - usl_to),
                else: nil

            churn = calc_churn.("ITR")

            deviations =
              []
              |> then(fn d -> if assessed_turnover && assessed_turnover < variant_config.min_turnover, do: d ++ [mk_dev.("TURNOVER", "Turnover #{inr.(assessed_turnover)} below policy minimum", tier_turnover_shortfall.(assessed_turnover, proposed))], else: d end)
              |> then(fn d -> case tier_dscr.(dscr) do nil -> d; tier -> d ++ [mk_dev.("DSCR", "DSCR #{fmt.(dscr)} < 1.00", tier)] end end)
              |> then(fn d -> case tier_revenue_growth.(growth) do nil -> d; tier -> d ++ [mk_dev.("REVENUE_GROWTH", "Revenue growth #{fmt.(growth)}% < 10%", tier)] end end)
              |> then(fn d -> case tier_leverage.(leverage) do nil -> d; tier -> d ++ [mk_dev.("LEVERAGE", "TOL/(TNW+USL) #{fmt.(leverage)} >= 4.0", tier)] end end)
              |> then(fn d -> if churn && churn < churn_floor, do: d ++ [mk_dev.("CHURN", "Churn #{fmt.(churn)}% < #{fmt.(churn_floor)}%", generic_out_of_policy_tier)], else: d end)
              # Cheque-return checks moved to universal_deviations (Phase 4) -
              # applied to every program now, not just ITR.
              |> then(fn d -> if positive_pat in [false, "false", "False", "No", "no"], do: d ++ [mk_dev.("POSITIVE_PAT", "Positive PAT 2 yrs = No", generic_out_of_policy_tier)], else: d end)
              |> then(fn d -> if positive_tnw in [false, "false", "False", "No", "no"], do: d ++ [mk_dev.("POSITIVE_TNW", "Positive TNW 2 yrs = No", generic_out_of_policy_tier)], else: d end)
              |> then(fn d -> if proposed && (proposed < min_loan or proposed > max_loan), do: d ++ [mk_dev.("BAND", "Amount outside program band", :not_allowed)], else: d end)
              |> then(fn d -> case bureau_deviation_for.(program) do nil -> d; dev -> d ++ [dev] end end)
              |> then(fn d -> d ++ universal_deviations end)

            # ITR = gate model: eligible echoes proposed amount regardless of
            # DSCR tier - the DSCR deviation above (Director 0.9-1.0, MD
            # 0.8-0.9, hard fail below 0.8) is what actually gates the
            # program, not a reduced eligible amount. Previously written as
            # a 3-branch cond that returned `proposed` in every branch
            # (dead/misleading); collapsed here since that is the confirmed
            # intended behavior, not an oversight.
            eligible_amt = proposed

            extra = [
              ["Profit for DSCR", inr.(profit_dscr)],
              ["DSCR (post-disb)", if(dscr, do: fmt.(dscr), else: "-")],
              ["Revenue growth YoY %", if(growth, do: fmt.(growth) <> "%", else: "-")],
              ["TNW", inr.(tnw)],
              ["TOL/(TNW+USL-USLto)", if(leverage, do: fmt.(leverage), else: "-")],
              ["Churn %", if(churn, do: fmt.(churn) <> "%", else: "-")],
              ["I/W / O/W returns", "#{fmt.(iw_returns)} / #{fmt.(ow_returns)}"]
            ]

            {eligible_amt, if(dscr, do: "DSCR " <> fmt.(dscr), else: "-"), emi_val, extra, deviations}

          "GTP" ->
            # Turnover to be taken from latest audit Financials or 12-month
            # Banking credit, WHICHEVER IS HIGHER (Main pg.6, DST pg.6) - no
            # longer a maker-selected toggle (see removed "GTP Turnover
            # Basis" UDF).
            financials_turnover = assessed_turnover || latest_fy[:total_revenue]

            turnover_considered =
              cond do
                financials_turnover && banking_credit_amount ->
                  max(financials_turnover, banking_credit_amount)

                financials_turnover -> financials_turnover
                banking_credit_amount -> banking_credit_amount
                true -> nil
              end

            gtp_financial_margin =
              if latest_fy[:total_revenue] && latest_fy[:cogs] && latest_fy[:total_revenue] > 0,
                do: (latest_fy[:total_revenue] - latest_fy[:cogs]) / latest_fy[:total_revenue] * 100.0,
                else: nil

            margin = considered_margin.(gtp_margin_source, gtp_financial_margin) || 0.0
            biz_income = if turnover_considered, do: turnover_considered * margin / 100.0, else: nil
            rental = latest_fy[:house_property] || 0.0
            other = latest_fy[:other_income] || 0.0
            # Other income (rental + other) capped at 50% of Total Income
            # (Business income + other income) - algebraically equivalent to
            # capping other income at biz_income itself (Main pg.6/10).
            other_income_raw = rental + other
            other_income_capped =
              if biz_income, do: min(other_income_raw, biz_income), else: other_income_raw

            # DST-only: cash sales considered inside GTP itself (DST has no
            # GST program - Main channel's cash-sales addback lives in GST
            # instead, see that branch). DST pg.6 illustration: verify last
            # 3 months, considered value = (3-month average) * 2 - sourced
            # from the per-month Month 1/2/3 Revenue* UDFs (dst_cash_sales_months
            # above), matching bre.exs's prod_dst_cash_months. Falls back to no
            # uplift when fewer than 3 monthly figures have been captured.
            dst_cash_sales_component =
              if policy_variant == :dst and length(dst_cash_sales_months) >= 3,
                do: 2.0 * (Enum.take(dst_cash_sales_months, 3) |> Enum.sum()) / 3.0,
                else: 0.0

            # Completeness-gated sister-concern income uplift (annualised)
            annual_disp =
              if biz_income,
                do: biz_income + other_income_capped + dst_cash_sales_component + sc_monthly_income * 12.0,
                else: nil

            amount_for_foir = proposed || max_loan
            ff = foir_fixed.("GTP", amount_for_foir)
            net_disp =
              if annual_disp && ff,
                do: annual_disp * ff / 100.0 / 12.0 - existing_emi,
                else: nil

            eligible_amt = calc_pv.(net_disp)
            emi_val = calc_emi.(proposed || eligible_amt)
            actual_foir =
              if annual_disp && annual_disp > 0 && emi_val,
                do: (existing_emi + emi_val) / (annual_disp / 12.0) * 100.0,
                else: nil

            abb_emi =
              if abb && emi_val && emi_val > 0, do: abb / emi_val, else: nil

            gtp_amt_for_abb = proposed || eligible_amt || 0.0
            req_abb = abb_emi_required.("GTP", gtp_amt_for_abb)

            churn = calc_churn.("GTP")

            # Drop in latest-year turnover vs previous year - current year
            # figure is still used for eligibility (per turnover_considered
            # above) up to a 10% dip; beyond that, deviation approval
            # (Deviation Matrix item 9a - same ladder as ITR's revenue growth).
            gtp_growth =
              if latest_fy[:total_revenue] && prev_fy[:total_revenue] && prev_fy.total_revenue > 0,
                do: (latest_fy.total_revenue / prev_fy.total_revenue - 1.0) * 100.0,
                else: nil

            deviations =
              []
              |> then(fn d -> if assessed_turnover && assessed_turnover < variant_config.min_turnover, do: d ++ [mk_dev.("TURNOVER", "Turnover #{inr.(assessed_turnover)} below policy minimum", tier_turnover_shortfall.(assessed_turnover, proposed))], else: d end)
              |> then(fn d -> case tier_revenue_growth.(gtp_growth) do nil -> d; tier -> d ++ [mk_dev.("TURNOVER_DIP", "Turnover dip YoY #{fmt.(gtp_growth)}%", tier)] end end)
              |> then(fn d -> case tier_foir.(actual_foir, ff) do nil -> d; tier -> d ++ [mk_dev.("FOIR", "Actual FOIR #{fmt.(actual_foir)}% > #{fmt.(ff)}%", tier)] end end)
              |> then(fn d -> case tier_abb_emi.(abb_emi, req_abb, true) do nil -> d; tier -> d ++ [mk_dev.("ABB_EMI", "ABB/EMI #{fmt.(abb_emi)} < #{fmt.(req_abb)}", tier)] end end)
              |> then(fn d -> if churn && churn < churn_floor, do: d ++ [mk_dev.("CHURN", "Churn #{fmt.(churn)}% < #{fmt.(churn_floor)}%", generic_out_of_policy_tier)], else: d end)
              |> then(fn d -> if proposed && (proposed < min_loan or proposed > max_loan), do: d ++ [mk_dev.("BAND", "Amount outside program band", :not_allowed)], else: d end)
              |> then(fn d -> case bureau_deviation_for.(program) do nil -> d; dev -> d ++ [dev] end end)
              |> then(fn d -> d ++ universal_deviations end)

            extra = [
              ["Turnover basis", "Auto: higher of Financials / Banking credit"],
              ["Turnover considered", inr.(turnover_considered)],
              ["Margin source / %", "#{gtp_margin_source} / #{fmt.(margin)}%"],
              ["Business income", inr.(biz_income)],
              ["Cash sales (DST, Month 1/2/3 Revenue* avg x2)", inr.(dst_cash_sales_component)],
              ["Annual disposable", inr.(annual_disp)],
              ["Sister-concern income (mo)", inr.(sc_monthly_income)],
              ["Sister-concern obligations (mo)", inr.(sc_obligations)],
              ["Revenue growth YoY %", if(gtp_growth, do: fmt.(gtp_growth) <> "%", else: "-")],
              ["Fixed FOIR %", if(ff, do: fmt.(ff) <> "%", else: "-")],
              ["Actual FOIR %", if(actual_foir, do: fmt.(actual_foir) <> "%", else: "-")],
              ["Net disposable (mo)", inr.(net_disp)],
              ["ABB", inr.(abb)],
              ["ABB/EMI", if(abb_emi, do: fmt.(abb_emi), else: "-")],
              ["Required ABB/EMI", fmt.(req_abb)],
              ["Churn %", if(churn, do: fmt.(churn) <> "%", else: "-")]
            ]

            {eligible_amt, if(actual_foir, do: "FOIR " <> fmt.(actual_foir) <> "%", else: "-"), emi_val, extra, deviations}

          "GRP" ->
            # Gross Receipt Program is SEP-only (Main pg.9, Kerala pg.4) -
            # degree-gated, ITR-receipts based. Rebuilt in Phase 3: this
            # branch previously computed "business revenue + cash sales" for
            # any business owner, which does not match policy - cash sales
            # belongs to the GST program instead (moved there below).
            entity_udf = udf_map.(first_entity)
            is_sep? = Map.get(entity_udf, "Is SEP (Self-Employed Professional)?") in [true, "true", "True", "Yes", "yes", 1, "1"]
            profession = Map.get(entity_udf, "Profession")
            qualifying_professions = ["CA", "CMA", "CFA", "Architect", "BDS/MDS", "BAMS/BHMS", "CS", "MBBS/MD/DNB"]
            degree_qualified? = is_sep? and profession in qualifying_professions

            rev_l_grp = latest_fy[:total_revenue]
            rev_p_grp = prev_fy[:total_revenue]

            # Increase in current-year receipt capped at 50% of last year's
            # receipt; a dip is still used for eligibility (deviation beyond
            # a 10% dip - same ladder as ITR/GTP's revenue-growth check).
            receipts =
              cond do
                rev_l_grp && rev_p_grp && rev_p_grp > 0 -> min(rev_l_grp, rev_p_grp * 1.5)
                rev_l_grp -> rev_l_grp
                true -> 0.0
              end

            grp_growth =
              if rev_l_grp && rev_p_grp && rev_p_grp > 0, do: (rev_l_grp / rev_p_grp - 1.0) * 100.0, else: nil

            annual_disp = receipts + sc_monthly_income * 12.0
            amount_for_foir = proposed || max_loan
            ff = foir_fixed.("GRP", amount_for_foir)
            net_disp = if ff, do: annual_disp * ff / 100.0 / 12.0 - existing_emi, else: nil
            eligible_amt = calc_pv.(net_disp)
            emi_val = calc_emi.(proposed || eligible_amt)
            actual_foir =
              if annual_disp > 0 && emi_val,
                do: (existing_emi + emi_val) / (annual_disp / 12.0) * 100.0,
                else: nil
            req_abb = abb_emi_required.("GRP", proposed || eligible_amt || 0.0)
            abb_emi = if abb && emi_val && emi_val > 0, do: abb / emi_val, else: nil
            churn = calc_churn.("GRP")

            deviations =
              []
              |> then(fn d -> if not degree_qualified?, do: d ++ [mk_dev.("DEGREE_GATE", "Not a qualifying SEP profession (#{profession || "not set"})", :not_allowed)], else: d end)
              |> then(fn d -> if rev_l_grp && rev_l_grp < 250_000, do: d ++ [mk_dev.("INCOME_FLOOR", "ITR income < Rs.2.5 L", generic_out_of_policy_tier)], else: d end)
              |> then(fn d -> if (latest_fy[:pat] && latest_fy.pat <= 0) || (prev_fy[:pat] && prev_fy.pat <= 0), do: d ++ [mk_dev.("PROFITABILITY", "Not profitable in both of the last 2 years", generic_out_of_policy_tier)], else: d end)
              |> then(fn d -> case tier_revenue_growth.(grp_growth) do nil -> d; tier -> d ++ [mk_dev.("RECEIPT_DIP", "Receipt dip YoY #{fmt.(grp_growth)}%", tier)] end end)
              |> then(fn d -> case tier_foir.(actual_foir, ff) do nil -> d; tier -> d ++ [mk_dev.("FOIR", "Actual FOIR #{fmt.(actual_foir)}% > #{fmt.(ff)}%", tier)] end end)
              |> then(fn d -> case tier_abb_emi.(abb_emi, req_abb, true) do nil -> d; tier -> d ++ [mk_dev.("ABB_EMI", "ABB/EMI #{fmt.(abb_emi)} < #{fmt.(req_abb)}", tier)] end end)
              # Kerala-only: bank statement to reflect >=50% of gross receipts (Kerala pg.4).
              |> then(fn d -> if policy_variant == :kerala and banking_credit_amount && receipts > 0 && banking_credit_amount / receipts < 0.5, do: d ++ [mk_dev.("BANKING_VS_RECEIPTS", "Banking credit #{fmt.(banking_credit_amount / receipts * 100.0)}% of receipts < 50%", generic_out_of_policy_tier)], else: d end)
              |> then(fn d -> if churn && churn < churn_floor, do: d ++ [mk_dev.("CHURN", "Churn #{fmt.(churn)}% < #{fmt.(churn_floor)}%", generic_out_of_policy_tier)], else: d end)
              |> then(fn d -> if proposed && (proposed < min_loan or proposed > max_loan), do: d ++ [mk_dev.("BAND", "Amount outside program band", :not_allowed)], else: d end)
              |> then(fn d -> case bureau_deviation_for.(program) do nil -> d; dev -> d ++ [dev] end end)
              |> then(fn d -> d ++ universal_deviations end)

            extra = [
              ["Profession", to_string(profession || "-")],
              ["Receipts considered", inr.(receipts)],
              ["Revenue growth YoY %", if(grp_growth, do: fmt.(grp_growth) <> "%", else: "-")],
              ["Fixed FOIR %", if(ff, do: fmt.(ff) <> "%", else: "-")],
              ["Actual FOIR %", if(actual_foir, do: fmt.(actual_foir) <> "%", else: "-")],
              ["Net disposable (mo)", inr.(net_disp)],
              ["ABB/EMI", if(abb_emi, do: fmt.(abb_emi), else: "-")],
              ["Required ABB/EMI", fmt.(req_abb)],
              ["Churn %", if(churn, do: fmt.(churn) <> "%", else: "-")],
              ["ITR filing L/P", "#{to_string(latest_fy[:itr_filing_date] || "-")} / #{to_string(prev_fy[:itr_filing_date] || "-")}"]
            ]

            {eligible_amt, if(actual_foir, do: "FOIR " <> fmt.(actual_foir) <> "%", else: "-"), emi_val, extra, deviations}

          "GST" ->
            gst_to = gst_turnover_12m

            gst_financial_margin =
              if latest_fy[:total_revenue] && latest_fy[:cogs] && latest_fy[:total_revenue] > 0,
                do: (latest_fy[:total_revenue] - latest_fy[:cogs]) / latest_fy[:total_revenue] * 100.0,
                else: nil

            margin = considered_margin.(gst_margin_source, gst_financial_margin) || 0.0
            max_assessed = if gst_to, do: gst_to * margin / 100.0, else: nil

            # Policy base formula caps margin x turnover at 150% of audited
            # PAT when PAT is known (Main pg.10-11); uncapped when it isn't.
            # Mirrors bre.exs's gst_monthly_income - previously this branch
            # had no PAT term at all.
            capped_assessed =
              if max_assessed && is_number(latest_fy[:pat]), do: min(max_assessed, latest_fy.pat * 1.5), else: max_assessed

            # Cash sales - verified last-6-months purchase/sales bills or
            # ledger, 75% of the verified total considered for assessment
            # (Main pg.10-11). Moved here from GRP in Phase 3 - it is a
            # GST-program addback, not a GRP one. PARKED: assumes
            # cash_sales_validated stores the raw verified 6-month total, not
            # an already-haircut figure - confirm the UDF's exact semantics
            # with Ardent/product before relying on this in production.
            # Residual: bre.exs has no equivalent cash-sales term in GST at
            # all (see punch-list item 8 / §6.6 - correct program placement
            # for this clause is still an open question) - not ported there yet.
            cash_sales_component = (cash_sales_validated || 0.0) * 0.75

            assessed_income = if capped_assessed, do: capped_assessed + cash_sales_component, else: nil

            rental = latest_fy[:house_property] || 0.0
            other = latest_fy[:other_income] || 0.0
            # Other income (rental + other) capped at 50% of Total Income
            # (Assessed income + other income) - same derivation as GTP:
            # capping other-income's share at 50% of total is algebraically
            # equivalent to capping it at assessed_income itself.
            other_income_raw = rental + other
            other_income_capped =
              if assessed_income, do: min(other_income_raw, assessed_income), else: other_income_raw

            annual_disp =
              if assessed_income, do: assessed_income + other_income_capped + sc_monthly_income * 12.0, else: nil

            amount_for_foir = proposed || max_loan
            ff = foir_fixed.("GST", amount_for_foir)
            net_disp =
              if annual_disp && ff,
                do: annual_disp * ff / 100.0 / 12.0 - existing_emi,
                else: nil
            eligible_amt = calc_pv.(net_disp)
            emi_val = calc_emi.(proposed || eligible_amt)
            actual_foir =
              if annual_disp && annual_disp > 0 && emi_val,
                do: (existing_emi + emi_val) / (annual_disp / 12.0) * 100.0,
                else: nil
            churn = calc_churn.("GST")

            deviations =
              []
              |> then(fn d -> if gst_to && gst_to < variant_config.min_turnover, do: d ++ [mk_dev.("TURNOVER", "GST turnover #{inr.(gst_to)} below policy minimum", tier_turnover_shortfall.(gst_to, proposed))], else: d end)
              |> then(fn d -> case tier_foir.(actual_foir, ff) do nil -> d; tier -> d ++ [mk_dev.("FOIR", "Actual FOIR #{fmt.(actual_foir)}% > #{fmt.(ff)}%", tier)] end end)
              |> then(fn d -> if churn && churn < churn_floor, do: d ++ [mk_dev.("CHURN", "Churn #{fmt.(churn)}% < #{fmt.(churn_floor)}%", generic_out_of_policy_tier)], else: d end)
              # Kerala-only: banking turnover >=80% of GST turnover; PARKED:
              # "Nil inward cheque return in last 3 months" is stricter than
              # the general cheque-bounce rule but needs a 3-month-windowed
              # count this task's data does not provide - not implemented.
              |> then(fn d -> if policy_variant == :kerala and gst_to && gst_to > 0 && banking_credit_amount && banking_credit_amount / gst_to < 0.8, do: d ++ [mk_dev.("BANKING_VS_GST", "Banking turnover #{fmt.(banking_credit_amount / gst_to * 100.0)}% of GST turnover < 80%", generic_out_of_policy_tier)], else: d end)
              # Kerala-only: business must have cash profit in the latest FY.
              # PARKED: "No DPD in last 12 months" needs a DPD-history field
              # this task has no visibility into - not implemented.
              |> then(fn d -> if policy_variant == :kerala and latest_fy[:cash_profit] && latest_fy.cash_profit <= 0, do: d ++ [mk_dev.("CASH_PROFIT", "Cash profit not positive in latest FY", generic_out_of_policy_tier)], else: d end)
              |> then(fn d -> if business_growth == "Negative", do: d ++ [mk_dev.("BUSINESS_GROWTH", "Business Growth = Negative", generic_out_of_policy_tier)], else: d end)
              |> then(fn d -> if positive_pat in [false, "false", "False", "No", "no"], do: d ++ [mk_dev.("POSITIVE_PAT", "Positive PAT 2 yrs = No", generic_out_of_policy_tier)], else: d end)
              |> then(fn d -> if proposed && (proposed < min_loan or proposed > max_loan), do: d ++ [mk_dev.("BAND", "Amount outside program band", :not_allowed)], else: d end)
              |> then(fn d -> case bureau_deviation_for.(program) do nil -> d; dev -> d ++ [dev] end end)
              |> then(fn d -> d ++ universal_deviations end)

            extra = [
              ["GST turnover 12M", inr.(gst_to)],
              ["Margin source / %", "#{gst_margin_source} / #{fmt.(margin)}%"],
              ["Margin x turnover (pre-cap)", inr.(max_assessed)],
              ["PAT x 150% cap", if(is_number(latest_fy[:pat]), do: inr.(latest_fy.pat * 1.5), else: "- (PAT unknown, uncapped)")],
              ["Cash sales (75% of verified)", inr.(cash_sales_component)],
              ["Assessed income", inr.(assessed_income)],
              ["Fixed FOIR %", if(ff, do: fmt.(ff) <> "%", else: "-")],
              ["Actual FOIR %", if(actual_foir, do: fmt.(actual_foir) <> "%", else: "-")],
              ["Net disposable (mo)", inr.(net_disp)],
              ["Churn %", if(churn, do: fmt.(churn) <> "%", else: "-")],
              ["Business growth", to_string(business_growth || "-")]
            ]

            {eligible_amt, if(actual_foir, do: "FOIR " <> fmt.(actual_foir) <> "%", else: "-"), emi_val, extra, deviations}

          "BKP" ->
            emi_val = calc_emi.(proposed)
            bkp_amt = proposed || 0.0
            req_abb =
              cond do
                bkp_amt <= 1_000_000 -> 1.2
                bkp_amt <= 1_500_000 -> 1.5
                true -> 2.0
              end
            abb_emi = if abb && emi_val && emi_val > 0, do: abb / emi_val, else: nil
            elig_emi =
              if abb && req_abb > 0, do: abb / req_abb, else: nil
            eligible_amt = calc_pv.(elig_emi)
            churn = calc_churn.("BKP")

            # G-26: matrix item 19 (sanction > computed eligibility) never
            # fires under BKP because it only compares against BKP's own
            # (typically much larger) eligible amount - check independently
            # against what ITR alone would support on the same figures,
            # mirroring bre.exs's prod_itr_eligible_amount.
            itr_cash_accrual =
              if is_number(latest_fy[:pat]) and is_number(latest_fy[:dep_amort]) and is_number(latest_fy[:interest]),
                do: latest_fy[:pat] + latest_fy[:dep_amort] + latest_fy[:interest] + 0.6 * (latest_fy[:director_rem] || 0.0),
                else: nil

            itr_eligible_emi = if itr_cash_accrual, do: itr_cash_accrual / 12.0 - existing_emi, else: nil
            itr_eligible_amount = if itr_eligible_emi, do: calc_pv.(itr_eligible_emi), else: nil

            # PARKED (2 items, not implemented - see Phase 3 notes):
            # 1. Policy states "FOIR should not be breached more than 150%"
            #    for BKP, but neither the Main nor Kerala policy text gives a
            #    formula for BKP's FOIR denominator (BKP has no independent
            #    assessed-income figure the way GTP/GRP/GST do - it is a
            #    pure ABB/banking method). Implementing a guessed income
            #    proxy risks stating a materially wrong ratio in a credit
            #    decision; deferred pending an explicit formula from Ardent.
            # 2. The 3-window credit-transaction check (>=5/quarter OR
            #    >=8/6mo OR >=15/year, Main pg.8) needs trailing-window
            #    transaction counts. Only a single unwindowed lifetime sum
            #    (credit_txn_single) is available from this task's data -
            #    a monthly banking-analysis-breakdown schema may exist
            #    elsewhere in this app that could support real windowing,
            #    but that needs its own investigation before wiring it in.
            #    Left as the pre-existing unwindowed check below.
            deviations =
              []
              |> then(fn d -> if churn && churn < churn_floor, do: d ++ [mk_dev.("CHURN", "Churn #{fmt.(churn)}% < #{fmt.(churn_floor)}%", generic_out_of_policy_tier)], else: d end)
              |> then(fn d -> if max_account_age && max_account_age < variant_config.bkp_min_vintage_months, do: d ++ [mk_dev.("VINTAGE", "Account vintage #{fmt.(max_account_age)} mo < #{variant_config.bkp_min_vintage_months}", generic_out_of_policy_tier)], else: d end)
              |> then(fn d ->
                # TODO(confirm): window for credit count - using raw no_of_credit_transactions vs 15 (12m floor)
                if credit_txn_single && credit_txn_single < 15,
                  do: d ++ [mk_dev.("CREDIT_TXN_COUNT", "Credit txn count #{fmt.(credit_txn_single)} < 15 (12m floor)", generic_out_of_policy_tier)],
                  else: d
              end)
              |> then(fn d -> case tier_abb_emi.(abb_emi, req_abb, false) do nil -> d; tier -> d ++ [mk_dev.("ABB_EMI", "ABB/EMI #{fmt.(abb_emi)} < #{fmt.(req_abb)} (no deviation allowed for BKP)", tier)] end end)
              |> then(fn d -> if proposed && (proposed < min_loan or proposed > max_loan), do: d ++ [mk_dev.("BAND", "Amount outside program band", :not_allowed)], else: d end)
              |> then(fn d -> case bureau_deviation_for.(program) do nil -> d; dev -> d ++ [dev] end end)
              |> then(fn d -> d ++ universal_deviations end)
              |> then(fn d ->
                if itr_eligible_amount && proposed && proposed > itr_eligible_amount,
                  do: d ++ [mk_dev.("SANCTION_VS_ITR_ELIGIBLE", "Requested #{inr.(proposed)} against ITR-only eligible #{inr.(itr_eligible_amount)}", :md)],
                  else: d
              end)

            extra = [
              ["ABB", inr.(abb)],
              ["Banking credit amount", inr.(banking_credit_amount)],
              ["Credit txn count (net)", fmt.(credit_txn_count)],
              ["Account vintage (mo)", fmt.(max_account_age)],
              ["Required ABB/EMI", fmt.(req_abb)],
              ["Actual ABB/EMI", if(abb_emi, do: fmt.(abb_emi), else: "-")],
              ["Eligible EMI (ABB/req)", inr.(elig_emi)],
              ["Churn %", if(churn, do: fmt.(churn) <> "%", else: "-")]
            ]

            {eligible_amt, if(abb_emi, do: "ABB/EMI " <> fmt.(abb_emi), else: "-"), emi_val, extra, deviations}

          _ ->
            {nil, "-", nil, [], []}
        end

      # Deviation Matrix item 24: the proposal's overall approval tier is the
      # highest tier any single deviation requires; that tier's own
      # deviation-count cap (Director <= 3, MD <= 4) then applies to the
      # WHOLE proposal, not just to deviations at that tier.
      approval_tier = required_tier.(deviations)
      deviation_cap = tier_deviation_cap.(approval_tier)
      over_deviation_cap? = deviation_cap && length(deviations) > deviation_cap
      hard_fail? = approval_tier == :not_allowed or over_deviation_cap?

      verdict =
        cond do
          deviations == [] and not is_nil(eligible) -> "Pass"
          hard_fail? -> "Fail"
          deviations != [] -> "Pass-with-dev (#{tier_label.(approval_tier)})"
          true -> "Fail"
        end

      # Map program UI key GRP → Assessment Program* value GRP-SEP
      program_key = if program == "GRP", do: "GRP-SEP", else: program
      selected? = selected_program == program_key or selected_program == program

      %{
        program: program,
        program_key: program_key,
        min_loan: min_loan,
        max_loan: max_loan,
        eligible_amount: eligible,
        proposed_amount: proposed,
        roi: roi_pct,
        tenure: tenure_m,
        emi: emi,
        foir_or_coverage: foir_or_cov,
        verdict: verdict,
        deviations: deviations,
        approval_tier: approval_tier,
        deviation_count: length(deviations),
        over_deviation_cap: over_deviation_cap?,
        selected: selected?,
        extra_rows: extra_rows
      }
    end

    results =
      programs_offered
      |> Enum.map(compute_program)

    # Keep the comparison view compact. The detailed, program-specific rows
    # are shown below only for the program selected for BRE. This prevents the
    # five program calculators from becoming one long ~51-row screen while
    # retaining the same underlying calculations and verdicts.
    eligibility_row_labels = [
      "Min band",
      "Max band",
      "Requested amount",
      "Eligible amount (preview)",
      "EMI",
      "FOIR / Coverage",
      "VERDICT",
      "Selected for BRE?",
      "Approval tier required",
      "Deviation count"
    ]

    build_program_metrics = fn result ->
      extra =
        result.extra_rows
        |> Enum.reduce(%{}, fn
          [k, v], acc -> Map.put(acc, k, v)
          _, acc -> acc
        end)

      dev_summary =
        result.deviations
        |> Enum.map(fn dev -> "#{dev.message} → #{tier_label.(dev.authority)}" end)
        |> case do
          [] -> "-"
          msgs -> Enum.join(msgs, "; ")
        end

      base = %{
        "Min band" => inr.(result.min_loan),
        "Max band" => inr.(result.max_loan),
        "Requested amount" => inr.(result.proposed_amount),
        "Eligible amount (preview)" => inr.(result.eligible_amount),
        "ROI %" => if(result.roi, do: fmt.(result.roi) <> "%", else: "-"),
        "Tenure (months)" => to_string(result.tenure || "-"),
        "EMI" => inr.(result.emi),
        "FOIR / Coverage" => to_string(result.foir_or_coverage),
        "Bureau" => bureau_display,
        "Existing EMI (mo)" => inr.(existing_emi),
        "I/W / O/W returns" => "#{fmt.(iw_returns)} / #{fmt.(ow_returns)}",
        "Bureau enquiries (3M)" => fmt.(enquiry_count),
        "Live private funding accounts" => fmt.(private_funding_accounts),
        "Negative-list activity" => to_string(negative_list_activity || "None"),
        "VERDICT" => result.verdict,
        "Selected for BRE?" => if(result.selected, do: "YES", else: "no"),
        "Approval tier required" => tier_label.(result.approval_tier),
        "Deviation count" => "#{result.deviation_count}" <> if(result.over_deviation_cap, do: " (exceeds cap)", else: ""),
        "Deviations" => dev_summary
      }

      blank = Map.new(eligibility_row_labels, fn label -> {label, "-"} end)
      blank |> Map.merge(extra) |> Map.merge(base)
    end

    results = Enum.map(results, fn r -> Map.put(r, :metrics, build_program_metrics.(r)) end)

    kv_table = fn title, rows ->
      ["table", [title, [["Field", "Value"] | rows]]]
    end

    eligibility_summary_cell = fn
        "VERDICT", result ->
          badge = fn style, text -> ["text", text, [class: "badge #{style} text-white p-2"]] end

          case result.verdict do
            "Pass" -> badge.("badge-success", "Pass")
            verdict when is_binary(verdict) ->
              if String.starts_with?(verdict, "Pass-with-dev"),
                do: badge.("badge-warning", verdict),
                else: badge.("badge-info", verdict)
            "Fail" -> badge.("badge-error", "Fail")
            verdict -> badge.("badge-info", to_string(verdict))
          end

        "Selected for BRE?", result ->
          if result.selected,
            do: ["text", "YES", [class: "badge badge-success text-white p-2"]],
            else: "no"

        label, result -> Map.get(result.metrics, label, "-")
      end

    eligibility_compare_table =
      [
        "table",
        [
          "Eligibility Summary (#{variant_label} - programs offered under this channel)",
          [
            ["Field" | programs_offered]
            | Enum.map(eligibility_row_labels, fn label ->
                [label | Enum.map(results, fn r -> eligibility_summary_cell.(label, r) end)]
              end)
          ]
        ]
      ]

    # Split Loan Requirement form - Assessment Program* only. GTP Turnover
    # Basis was removed in Phase 3: turnover is now auto-selected as the
    # higher of Financials/Banking credit per policy, not maker-chosen.
    # LoanRequirement FormComponent does NOT support ["udfd", label, ["map", ...]]
    # (that dumps the whole udfd Map into Phoenix.HTML - Protocol.UndefinedError).
    # Use bare udfd from default_layout (filtered to drop amount/tenure/ROI) + udf:
    # limited to this one option UDF so only that dropdown expands.
    assessment_program_udf_defs = [
      %{
        "name" => "Assessment Program*",
        "type" => "options",
        "prompt" => "Select assessment program (#{variant_label} channel)",
        "options" => assessment_program_options
      },
      # Margin-source overrides moved here from *_business_info - business_info
      # now only captures Industry Classification, which drives the default
      # (Industry-sourced) margin. These fields are always visible regardless
      # of the selected Assessment Program; the calc logic only reads them for
      # GTP/GST respectively - inert otherwise. Also fixes a pre-existing gap
      # where sole-proprietorship business_info never had a GST Margin Source
      # field at all (this is a single shared loan_requirement resource, not
      # per-constitution, so the fix applies uniformly).
      %{"name" => "GTP Margin Source", "type" => "options", "prompt" => "Considered-margin source (GTP)", "options" => ["Industry", "Financial", "Manual"]},
      %{"name" => "GST Margin Source", "type" => "options", "prompt" => "Considered-margin source (GST)", "options" => ["Industry", "Financial", "Manual"]},
      %{"name" => "Industry Margin %", "type" => "number", "prompt" => "Manual override margin % (used only when the relevant Margin Source above = Manual)"}
    ]

    assessment_program_layout =
      DashWeb.LoanRequirementLive.Utils.default_layout()
      |> Enum.filter(fn
        ["udfd" | _] -> true
        _ -> false
      end)

    lr_records =
      case loan_req do
        m when map_size(m) == 0 -> []
        nil -> []
        rec -> [rec]
      end

    assessment_program_form = [
      "table_form",
      %{
        title: "Select Assessment Program*",
        records: lr_records,
        row_id: fn rec ->
          (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
          |> to_string()
        end,
        columns: [
          %{
            label: "Assessment Program",
            render: fn rec ->
              u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
              Map.get(u, "Assessment Program*") || "-"
            end
          }
        ],
        form: %{
          action_form: [
            target_module: DashWeb.LoanRequirementLive.FormComponent,
            inner_id: "eligibility-assessment-program-" <> to_string(application.id || :new),
            layout_key: "loan_requirement",
            layout: assessment_program_layout,
            module_assigns: %{
              application_id: application.id,
              udf: assessment_program_udf_defs,
              user_layout: assessment_program_layout
            }
          ],
          on_new: fn _context ->
            %{
              action: :new,
              module_assigns: %{
                application_id: application.id,
                udf: assessment_program_udf_defs,
                user_layout: assessment_program_layout
              }
            }
          end,
          on_edit: fn rec, _ctx ->
            %{
              action: :edit,
              module_assigns: %{
                application_id: application.id,
                loan_requirement: rec,
                udf: assessment_program_udf_defs,
                user_layout: assessment_program_layout
              }
            }
          end
        }
      }
    ]

    # ---- Disbursement Preview (selected program)
    selected_result =
      Enum.find(results, & &1.selected) || List.first(results)

    selected_program_input_guidance = fn program, label ->
      case label do
        "Program" -> "Not required - selected by the maker in Eligibility Check > Assessment Program*."
        "Requested amount" -> "Required input - Loan Requirement > Requested Loan Amount (core field)."
        "ROI %" -> "Required input - Loan Requirement > ROI (%)."
        "Tenure (months)" -> "Required input - Loan Requirement > Tenure (months)."
        "GST turnover 12M" -> "Required input for GST - Financials & Income > GST Returns > monthly GST Turnover (CAM) rows for Apr-Mar."
        "Margin source / %" -> "Margin Source is required in Eligibility Check > Assessment Program settings. Manual margin % is required only when source = Manual; otherwise not required (Industry default)."
        "Business growth" -> "Required input for GTP/GST - Business Information > Business Growth."
        "Profession" -> "Required input for GRP-SEP only - Borrower Details > Profession. Not required for other programs."
        "ABB" -> "Required input for GTP/GRP/BKP where applicable - Banking Analysis > Average Bank Balance (ABB)."
        "Banking credit amount" -> "Required input for GTP/GST/BKP where applicable - Banking Analysis > Business Credits / Total Credits."
        "Credit txn count (net)" -> "Required input for BKP - Banking Analysis > Credit transaction count. Not required for other programs."
        "Account vintage (mo)" -> "Required input for BKP - Banking Details > Account Age/Vintage. Not required for other programs."
        "I/W / O/W returns" -> "Required input - Banking Analysis > Hygiene Check > inward/outward cheque returns."
        "Bureau" -> "Required input - Bureau Pull & Credit History > CMR/CIBIL score."
        "Bureau enquiries (3M)" -> "Required input - Bureau Pull & Credit History > recent enquiries."
        "Existing EMI (mo)" -> "Required input - Existing Loans > monthly EMI/obligation. Enter 0 when none."
        "Live private funding accounts" -> "Required input - Banking Analysis > live private funding account count. Enter 0 when none."
        "Negative-list activity" -> "Required input - Business Information > Negative-List Activity. Select None when not applicable."
        "TNW" -> "Required input for ITR - Financials & Income > Balance Sheet > Tangible Net Worth. Not required for other programs."
        "ITR filing L/P" -> "Required input for ITR/GRP-SEP - Financials & Income > ITR & Financials > latest and previous FY filing dates. Not required for other programs."
        "Cash sales (75% of verified)" -> "Optional input for GST - Financials & Income > Other Income / Cash Sales > Cash Sales Validated. Not required when there are no validated cash sales; use 0."
        "Cash sales (DST, 3mo avg x2)" -> "Optional input for DST/GTP - Financials & Income > Other Income / Cash Sales > last 3 months. Not required for other programs."
        "PAT x 150% cap" -> "Optional supporting input - Financials & Income > P&L/ITR > latest FY PAT. If unavailable, the cap is not applied."
        "Sister-concern income (mo)" -> "Optional - Sister Concern Banking > monthly business inflow. Not required when no sister concern is declared."
        "Sister-concern obligations (mo)" -> "Optional - Sister Concern Banking > monthly obligations. Not required when no sister concern is declared."
        label when label in ["Eligible amount (preview)", "EMI", "FOIR / Coverage", "Margin x turnover (pre-cap)", "Turnover considered", "Receipts considered", "Assessed income", "Annual disposable", "Fixed FOIR %", "Actual FOIR %", "Net disposable (mo)", "ABB/EMI", "Required ABB/EMI", "Actual ABB/EMI", "Eligible EMI (ABB/req)", "Churn %", "Deviation count", "Deviations", "Approval tier required"] ->
          "Not required - calculated by BRE from the inputs above."
        "VERDICT" -> "Not required - calculated by BRE from policy checks and deviations."
        _ -> "Not required for this program view unless the corresponding source field is applicable."
      end
    end

    selected_program_needs_guidance = fn value ->
      text = value |> to_string() |> String.trim()
      normalized = text |> String.replace("₹", "") |> String.replace(",", "") |> String.replace(" ", "")

      text in ["", "-"] or
        String.starts_with?(text, "- (") or
        normalized in ["0", "0.0", "0.00", "0.000", "₹0.00"] or
        String.contains?(text, "/ 0.00%")
    end

    selected_program_detail_row = fn result, label, value ->
      guidance =
        if selected_program_needs_guidance.(value),
          do: selected_program_input_guidance.(result.program_key, label),
          else: ""

      [label, value, guidance]
    end

    selected_program_detail_table =
      case selected_result do
        nil -> ["text", "Select an Assessment Program* to view program-specific validation details."]
        result ->
          extra_rows = result.extra_rows
          |> Enum.filter(fn
            [label, _value] -> label not in ["I/W / O/W returns"]
            _ -> false
          end)

          detail_rows = [
            selected_program_detail_row.(result, "Program", result.program_key),
            selected_program_detail_row.(result, "Requested amount", inr.(result.proposed_amount)),
            selected_program_detail_row.(result, "Eligible amount (preview)", inr.(result.eligible_amount)),
            selected_program_detail_row.(result, "ROI %", if(result.roi, do: fmt.(result.roi) <> "%", else: "-")),
            selected_program_detail_row.(result, "Tenure (months)", to_string(result.tenure || "-")),
            selected_program_detail_row.(result, "EMI", inr.(result.emi)),
            selected_program_detail_row.(result, "FOIR / Coverage", to_string(result.foir_or_coverage)),
            selected_program_detail_row.(result, "VERDICT", result.verdict),
            selected_program_detail_row.(result, "Approval tier required", tier_label.(result.approval_tier)),
            selected_program_detail_row.(result, "Deviation count", "#{result.deviation_count}"),
            selected_program_detail_row.(result, "Deviations", if(result.deviations == [], do: "-", else: Enum.map(result.deviations, fn d -> "#{d.message} → #{tier_label.(d.authority)}" end) |> Enum.join("; ")))
          ] ++ Enum.map(extra_rows, fn [label, value] -> selected_program_detail_row.(result, label, value) end)

          ["table", ["Selected Program Details (#{result.program_key})", [["Field", "Value", "Input required / source"] | detail_rows]]]
      end

    fees =
      as_list.(get2.(application, :loan_application_fee, "loan_application_fee") ||
        get2.(application, :loan_application_fees, "loan_application_fees"))

    fee_amt = fn type_name ->
      fees
      |> Enum.find_value(fn f ->
        ft = to_string(get2.(f, :fee_type, "fee_type") || "")
        if String.contains?(ft, type_name), do: normalize_money.(get2.(f, :fee_amount, "fee_amount")), else: nil
      end)
    end

    fee_pct =
      fees
      |> Enum.find_value(fn f ->
        ft = to_string(get2.(f, :fee_type, "fee_type") || "")
        if String.contains?(ft, "Processing"), do: to_num.(get2.(f, :fee_loan_percentage, "fee_loan_percentage")), else: nil
      end)

    pf_gst_pct =
      fees
      |> Enum.find_value(fn f -> to_num.(Map.get(udf_map.(f), "PF GST %")) end) || 18.0

    loan_amt = (selected_result && (selected_result.proposed_amount || selected_result.eligible_amount)) || 0.0
    insurance = fee_amt.("Insurance") || 0.0
    doc_charge = fee_amt.("Documentation") || fee_amt.("Document") || variant_config.doc_charge
    pf_amount = fee_amt.("Processing") || (if fee_pct, do: loan_amt * fee_pct / 100.0, else: 0.0)
    pf_gst_amt = pf_amount * pf_gst_pct / 100.0
    total_pf = pf_amount + pf_gst_amt
    net_disb = loan_amt - insurance - doc_charge - total_pf
    emi_sel = (selected_result && selected_result.emi) || calc_emi.(loan_amt)
    tenure_sel = (selected_result && selected_result.tenure) || tenure_m || 0
    repay_pi = if emi_sel, do: emi_sel * tenure_sel, else: nil
    repay_overall = if repay_pi, do: repay_pi + pf_amount + doc_charge + insurance, else: nil

    disb_content =
      [
        "multi",
        [
          ["text", "Loan Details / Disbursement Preview - uses SELECTED program (Assessment Program*)."],
          kv_table.("Disbursement Preview", [
            ["CMR / Bureau", bureau_display],
            ["Selected program", to_string((selected_result && selected_result.program) || "-")],
            ["Loan Amount", inr.(loan_amt)],
            ["ROI %", if(roi_pct, do: fmt.(roi_pct) <> "%", else: "-")],
            ["Tenure (months)", to_string(tenure_sel)],
            ["Loan EMI", inr.(emi_sel)],
            ["Insurance Amount", inr.(insurance)],
            ["Document Charge", inr.(doc_charge)],
            ["Processing Fee %", if(fee_pct, do: fmt.(fee_pct) <> "%", else: "-")],
            ["Processing Fee amount", inr.(pf_amount)],
            ["PF GST %", fmt.(pf_gst_pct) <> "%"],
            ["PF GST amount", inr.(pf_gst_amt)],
            ["Total Processing Fees", inr.(total_pf)],
            ["Net Disbursement Amount", inr.(net_disb)],
            ["Total Repayment (P+I)", inr.(repay_pi)],
            ["Total Repayment (Overall)", inr.(repay_overall)]
          ]),
          ["text", "Fee inputs: edit Fees (loan_application_fee) - PF GST % UDF default 18. Totals above are render-time; Total Repayment UDFs on disbursal_details are optional persist."]
        ]
      ]

    selected_label = selected_program || "- (not set)"

    # Known limitations, scoped to the active channel - surfaced so makers/
    # checkers see what this task does NOT evaluate, rather than assuming
    # silence means "checked and clean." Update this list as parked items
    # in the code comments above get resolved or new gaps are found.
    parked_items_for_variant =
      case policy_variant do
        :dst ->
          [
            "DST churn-of-turnover requirement not confirmed in policy text (defaulted to 60%)",
            "BKP FOIR<=150% ceiling not evaluated (no formula given for BKP's income denominator)",
            "BKP credit-transaction count uses an unwindowed lifetime figure, not the policy's quarter/6-month windows",
            "DST's own CIBIL/bureau enquiry split (5 business-loan / 3 personal-loan over 2 months) not evaluated - using the combined 7-in-3-months rule instead"
          ]

        :kerala ->
          [
            "Kerala ABB/EMI above Rs.20L follows the confirmed 2L-100L continuation: 1.5x above Rs.10L.",
            "Kerala's 'No DPD in last 12 months' GST check is not evaluated (no DPD-history field available here)",
            "Kerala's 'Nil inward cheque return in last 3 months' (GST) is not evaluated (no 3-month-windowed count available)",
            "BKP FOIR<=150% ceiling not evaluated (no formula given for BKP's income denominator)",
            "BKP credit-transaction count uses an unwindowed lifetime figure, not the policy's quarter/6-month/12-month windows",
            "Kerala's Negative/High-Risk-Profile 33-category list and item 21's extra CIBIL/bounce conditions are not captured by the current Negative-List UDF"
          ]

        :main ->
          [
            "BKP FOIR<=150% ceiling not evaluated (no formula given for BKP's income denominator)",
            "BKP credit-transaction count uses an unwindowed lifetime figure, not the policy's quarter/6-month/12-month windows",
            "Banking turnover 6-month-to-6-month trend/dip check is not evaluated (no windowed banking data available here)",
            "GST cash-sales 75% haircut assumes cash_sales_validated stores a raw 6-month total (unconfirmed)",
            "Partnership bureau gate follows the Sole Proprietorship CIBIL path (unconfirmed with Ardent)"
          ]
      end

    programs_tab =
      [
        "multi",
        [
          ["text", "Policy channel: #{variant_label} (from Sourcing Channel = #{inspect(sourcing_channel_raw)}). Programs offered under this channel: #{Enum.join(programs_offered, ", ")}."],
          ["text", "Assessment Program* (currently: #{selected_label}) - edit the row below to pick which program to book for BRE. GTP's turnover basis is now automatic (higher of Financials / Banking credit). Amount / ROI / Tenure stay on the Loan Requirement task."],
          assessment_program_form,
          ["text", "Program calculators (read-only previews). The summary below compares only the key decision outputs; detailed validation is shown for the selected program."],
          eligibility_compare_table,
          selected_program_detail_table,
          ["text", "Edit inputs on Loan Requirement / Business Info / Financials / Banking (Credit Assessment), then reopen this task to recompute."],
          ["text", "Form eligible amounts are PREVIEW only - they do not overwrite BRE outcome UDFs."]
        ]
      ]

    tabs = [
      ["programs", ["text", "Programs"], programs_tab],
      ["disbursement", ["text", "Disbursement Preview"], disb_content]
    ]

    [
      [
        "eligibility_check",
        ["text", "Eligibility Check"],
        ["tabs", tabs]
      ]
    ]
  end
end

run_eligibility_bre_encoded = run_eligibility_bre_ast |> Macro.to_string() |> Base.encode64()

# Deviations section - native fields on `deviations` (not sanction_details UDFs)
deviation_entry_field_names = [
  :type,
  :reason,
  :comments,
  :level
]

deviation_entry_udf_defs = [
  %{"name" => "type", "type" => "text"},
  %{"name" => "reason", "type" => "text"},
  %{"name" => "comments", "type" => "text"},
  %{
    "name" => "level",
    "type" => "options",
    "prompt" => "Select level",
    "options" => [
      "L1 - AGM",
      "L2 - Director",
      "L3 - MD"
    ]
  }
]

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

# =============================================================================
# Sister Concern - form-only capture (all constitutions)
#   1) Band D election on *_business_info (Declare + auto ID); name = core business_name
#   2) Visible only on validate_crm_data**; Banking/ITR via form stubs under Credit Assessment
#   3) events/sister_concern_handling_event.exs retained but unused this pass
# Registry: *_business_info.udfd["sister_concerns"] on SP / PF / Company
# =============================================================================

sister_concern_businfo_udf_defs = sister_concern_election_udf_defs

sister_concern_banking_udf_defs = [
  %{"name" => "SC Banking Statement Status", "type" => "options", "prompt" => "1-year banking statement", "options" => ["Uploaded", "Not uploaded"]},
  %{"name" => "SC Monthly Inflow", "type" => "number", "prompt" => "Sister-concern average monthly business inflow (₹)"},
  %{"name" => "SC Monthly Obligations", "type" => "number", "prompt" => "Sister-concern monthly EMI / obligations (₹) - feeds FOIR always"}
]

sister_concern_itr_udf_defs = [
  %{"name" => "SC ITR Status", "type" => "options", "prompt" => "1-year ITR", "options" => ["Uploaded", "Not uploaded"]},
  %{"name" => "SC Declared Annual Income", "type" => "number", "prompt" => "Sister-concern declared annual income from ITR (₹)"},
  %{"name" => "SC Declared Monthly Liabilities", "type" => "number", "prompt" => "Sister-concern declared monthly liabilities (₹) - feeds FOIR always"}
]

# Entity routing mirrors the rest of the UDC: Constitution decides which entity
# types are in play, and Partnership / Company cases also carry sole-proprietorship
# rows for the individual parties. Sister concern renders a tab per available entity.
sister_concern_entity_routing = quote do
  fn application ->
    app_udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}

    allowed =
      case Map.get(app_udfd, "Constitution") do
        c when c in ["Proprietorship", "Self Employed professional"] -> [:sole_proprietorship]
        c when c in ["Partnerships", "Limited liability partnerships"] -> [:sole_proprietorship, :partnership_firm]
        c when c in ["One person companies", "Private limited companies", "Public limited companies"] -> [:sole_proprietorship, :company]
        _ -> [:sole_proprietorship, :company, :partnership_firm]
      end
      |> MapSet.new()

    sole_props =
      (Map.get(application, :sole_proprietorships) || Map.get(application, "sole_proprietorships") || [])
      |> Enum.filter(fn sp ->
        (Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")) == "Applicant"
      end)

    [
      %{
        kind: :sole_proprietorship,
        label: "Proprietorship",
        entities: sole_props,
        bi_assoc: :sole_proprietorship_business_info,
        target_module: DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent,
        layout_key: "sole_proprietorship_business_info",
        id_assign: :sole_proprietorship_id,
        name_assign: :sole_proprietorship_name,
        bi_utils: DashWeb.SoleProprietorship.BusinessInfoLive.Utils,
        fallback_name: "Sole Proprietor"
      },
      %{
        kind: :partnership_firm,
        label: "Partnership Firm",
        entities: Map.get(application, :partnership_firms) || Map.get(application, "partnership_firms") || [],
        bi_assoc: :partnership_firm_business_info,
        target_module: DashWeb.PartnershipFirm.BusinessInfoLive.FormComponent,
        layout_key: "partnership_firm_business_info",
        id_assign: :partnership_firm_id,
        name_assign: :partnership_firm_name,
        bi_utils: DashWeb.PartnershipFirm.BusinessInfoLive.Utils,
        fallback_name: "Partnership Firm"
      },
      %{
        kind: :company,
        label: "Company",
        entities: Map.get(application, :companies) || Map.get(application, "companies") || [],
        bi_assoc: :company_business_info,
        target_module: DashWeb.Company.BusinessInfoLive.FormComponent,
        layout_key: "company_business_info",
        id_assign: :company_id,
        name_assign: :company_name,
        bi_utils: DashWeb.Company.BusinessInfoLive.Utils,
        fallback_name: "Company"
      }
    ]
    |> Enum.filter(fn spec -> MapSet.member?(allowed, spec.kind) end)
    |> Enum.reject(fn spec -> spec.entities == [] end)
  end
end

sister_concern_businfo_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    app_id = Map.get(application, :id) || Map.get(application, "id")
    sc_truthy? = fn value -> value in [true, "true", "True", "Yes", "yes", 1, "1"] end
    udf_defs = unquote(Macro.escape(sister_concern_businfo_udf_defs))

    entity_specs = unquote(sister_concern_entity_routing).(application)

    layout_for = fn spec ->
      core_fields =
        if spec.kind == :sole_proprietorship do
          ["business_name", "nature_of_business", "number_of_employees", "office_type", "years_in_business", "date_of_incorporation"]
        else
          ["business_name", "nature_of_business", "number_of_employees", "office_type", "years_in_business"]
        end

      spec.bi_utils.default_layout()
      |> Enum.filter(fn
        [field | _] -> field in core_fields
        _ -> false
      end)
      |> Enum.map(fn
        ["business_name", _, t] -> ["business_name", "Business Name", t]
        ["nature_of_business", _, t] -> ["nature_of_business", "Nature of Business", t]
        ["number_of_employees", _, t] -> ["number_of_employees", "Number of Employees", t]
        ["office_type", _, _] -> ["office_type", "Office Type", ["options", ["Rented", "Own", "Leased"]]]
        ["years_in_business", _, t] -> ["years_in_business", "Business Vintage (Years)*", t]
        ["date_of_incorporation", _, t] -> ["date_of_incorporation", "Incorporation Date", t]
        x -> x
      end)
      |> Kernel.++([["udfd", "Sister Concern Details", "udf"]])
    end

    udv_for = fn spec ->
      required_fields =
        if spec.kind == :sole_proprietorship do
          [:business_name, :nature_of_business, :office_type, :years_in_business, :date_of_incorporation]
        else
          [:business_name, :nature_of_business, :office_type, :years_in_business]
        end

      fn changeset ->
        udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}
        declared? = sc_truthy?.(Map.get(udfd, "Declare Sister Concern"))
        business_name =
          Ecto.Changeset.get_field(changeset, :business_name) ||
            Map.get(changeset.changes, :business_name) ||
            Map.get(changeset.data, :business_name)

        cond do
          declared? ->
            existing_id =
              case Map.get(udfd, "Sister Concern ID") do
                nil -> nil
                "" -> nil
                v -> to_string(v) |> String.trim()
              end

            concern_id =
              if existing_id not in [nil, ""] do
                existing_id
              else
                Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
              end

            changeset =
              Ecto.Changeset.validate_required(
                changeset,
                required_fields,
                message: "This field is required for a declared sister concern"
              )

            entity_id =
              if Map.has_key?(changeset.data, spec.id_assign) do
                Ecto.Changeset.get_field(changeset, spec.id_assign)
              else
                Map.get(udfd, Atom.to_string(spec.id_assign))
              end

            registry =
              case Map.get(udfd, "sister_concerns") do
                list when is_list(list) -> list
                m when is_map(m) -> [m]
                _ -> []
              end

            entry = %{
              "concern_id" => concern_id,
              "status" => "active",
              "business_name" => to_string(business_name || ""),
              "entity_kind" => Atom.to_string(spec.kind),
              "entity_id" => entity_id && to_string(entity_id),
              "businfo" => %{},
              "banking" => %{},
              "itr" => %{}
            }

            registry =
              case Enum.find_index(registry, fn row ->
                     to_string(Map.get(row, "concern_id") || "") == concern_id
                   end) do
                nil ->
                  registry ++ [entry]

                idx ->
                  List.update_at(registry, idx, fn row ->
                    row
                    |> Map.put("status", "active")
                    |> Map.put("business_name", to_string(business_name || ""))
                    |> Map.put("entity_kind", Atom.to_string(spec.kind))
                    |> Map.put("entity_id", entity_id && to_string(entity_id))
                  end)
              end

            new_udfd =
              udfd
              |> Map.put("Sister Concern ID", concern_id)
              |> Map.put("sister_concerns", registry)

            Ecto.Changeset.put_change(changeset, :udfd, new_udfd)

          true ->
            existing_id =
              case Map.get(udfd, "Sister Concern ID") do
                nil -> nil
                "" -> nil
                v -> to_string(v) |> String.trim()
              end

            registry =
              case Map.get(udfd, "sister_concerns") do
                list when is_list(list) -> list
                m when is_map(m) -> [m]
                _ -> []
              end
              |> Enum.map(fn row ->
                row_id = to_string(Map.get(row, "concern_id") || "")

                if existing_id not in [nil, ""] and row_id == existing_id do
                  Map.put(row, "status", "void")
                else
                  if existing_id in [nil, ""], do: Map.put(row, "status", "void"), else: row
                end
              end)

            Ecto.Changeset.put_change(changeset, :udfd, Map.put(udfd, "sister_concerns", registry))
        end
      end
    end

    field_val = fn rec, key ->
      u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}

      case Map.get(u, key) do
        nil -> "-"
        "" -> "-"
        v -> to_string(v)
      end
    end

    tabs =
      entity_specs
      |> Enum.flat_map(fn spec ->
        bi_assoc_s = Atom.to_string(spec.bi_assoc)
        spec_layout = layout_for.(spec)
        spec_udv = udv_for.(spec)

        Enum.map(spec.entities, fn entity ->
          entity_id = Map.get(entity, :id) || Map.get(entity, "id")
          entity_name = Map.get(entity, :name) || Map.get(entity, "name") || spec.fallback_name
          tab_id = Atom.to_string(spec.kind) <> "-" <> to_string(entity_id || :new)

          infos =
            case Map.get(entity, spec.bi_assoc) || Map.get(entity, bi_assoc_s) do
              nil -> []
              list when is_list(list) -> list
              m when is_map(m) -> [m]
              _ -> []
            end

          assigns = fn extras ->
            %{
              application_id: app_id,
              udv: spec_udv,
              udf: udf_defs,
              user_layout: spec_layout
            }
            |> Map.put(spec.id_assign, entity_id)
            |> Map.put(spec.name_assign, entity_name)
            |> Map.merge(extras)
          end

          table_form = [
            "table_form",
            %{
              title: "Sister Concern Business Info",
              records: infos,
              row_id: fn record ->
                (Map.get(record, :id) || Map.get(record, "id") ||
                   to_string(System.unique_integer([:positive])))
                |> to_string()
              end,
              columns: [
                %{label: "Business Name", render: fn rec ->
                    Map.get(rec, :business_name) || Map.get(rec, "business_name") || "-"
                  end},
                %{label: "Nature of Business", render: fn rec ->
                    Map.get(rec, :nature_of_business) || Map.get(rec, "nature_of_business") || "-"
                  end},
                %{label: "Declared", render: fn rec -> field_val.(rec, "Declare Sister Concern") end},
                %{label: "Concern ID", render: fn rec -> field_val.(rec, "Sister Concern ID") end}
              ],
              form: %{
                action_form: [
                  target_module: spec.target_module,
                  inner_id: "sister-concern-businfo-" <> tab_id,
                  layout_key: spec.layout_key,
                  module_assigns: assigns.(%{})
                ],
                on_new: fn _ctx -> %{action: :new, module_assigns: assigns.(%{})} end,
                on_edit: fn record, _ctx ->
                  %{action: :edit, module_assigns: assigns.(%{business_info: record})}
                end
              }
            }
          ]

          [
            "sister-concern-businfo-" <> tab_id,
            ["text", "#{spec.label} • #{entity_name}"],
            [
              "multi",
              [
                [
                  "text",
                  "Declaring Sister concern: Click New, fill Business Name and other details, check Declare Sister Concern, then save. Complete Sister Concern Banking (under Banking Analysis) and Sister Concern ITR (under Financials).",
                  [class: "text-xs text-red-500 pb-2"]
                ],
                table_form
              ]
            ]
          ]
        end)
      end)

    case tabs do
      [] ->
        [
          [
            "sister-concern-businfo-empty",
            ["text", "Sister Concern Business Info"],
            ["text", "Select Entity to add Sister-concern."]
          ]
        ]

      data ->
        [["sister-concern-businfo", ["text", "Sister Concern Business Info"], ["tabs", data]]]
    end
  end
end

sister_concern_businfo_encoded = sister_concern_businfo_ast |> Macro.to_string() |> Base.encode64()

sister_concern_slice_ast = fn slice_key, slice_title, slice_hint, slice_section, slice_udf_defs, slice_columns_ast ->
  quote do
    fn application, _user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

      app_id = Map.get(application, :id) || Map.get(application, "id")
      slice = unquote(slice_key)
      udf_defs = unquote(Macro.escape(slice_udf_defs))
      sc_truthy? = fn value -> value in [true, "true", "True", "Yes", "yes", 1, "1"] end

      entity_specs = unquote(sister_concern_entity_routing).(application)

      slice_layout = [
        ["udfd", unquote(slice_section), "udf"],
        ["attachments", "Attachments", "files"]
      ]

      required =
        case slice do
          "banking" -> ["SC Banking Statement Status", "SC Monthly Inflow", "SC Monthly Obligations"]
          _ -> ["SC ITR Status", "SC Declared Annual Income", "SC Declared Monthly Liabilities"]
        end

      slice_map_of = fn udfd ->
        case slice do
          "banking" ->
            %{
              "statement_status" => Map.get(udfd, "SC Banking Statement Status"),
              "monthly_inflow" => Map.get(udfd, "SC Monthly Inflow"),
              "monthly_obligations" => Map.get(udfd, "SC Monthly Obligations"),
              "complete" =>
                Map.get(udfd, "SC Banking Statement Status") == "Uploaded" and
                  Map.get(udfd, "SC Monthly Inflow") not in [nil, "", []]
            }

          _ ->
            %{
              "itr_status" => Map.get(udfd, "SC ITR Status"),
              "declared_annual_income" => Map.get(udfd, "SC Declared Annual Income"),
              "declared_monthly_liabilities" => Map.get(udfd, "SC Declared Monthly Liabilities"),
              "complete" =>
                Map.get(udfd, "SC ITR Status") == "Uploaded" and
                  Map.get(udfd, "SC Declared Annual Income") not in [nil, "", []]
            }
        end
      end

      slice_udv = fn changeset ->
        udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}
        declared? = sc_truthy?.(Map.get(udfd, "Declare Sister Concern"))

        concern_id =
          case Map.get(udfd, "Sister Concern ID") do
            nil -> nil
            "" -> nil
            v -> to_string(v) |> String.trim()
          end

        if not declared? or concern_id in [nil, ""] do
          changeset
        else
          cs =
            Enum.reduce(required, changeset, fn field_name, acc ->
              case Map.fetch(Ecto.Changeset.get_field(acc, :udfd) || %{}, field_name) do
                {:ok, value} when value in [nil, "", []] ->
                  Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

                :error ->
                  Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

                _ ->
                  acc
              end
            end)

          if cs.errors != [] do
            cs
          else
            slice_map = slice_map_of.(udfd)

            registry =
              case Map.get(udfd, "sister_concerns") do
                list when is_list(list) -> list
                m when is_map(m) -> [m]
                _ -> []
              end

            registry =
              case Enum.find_index(registry, fn row ->
                     to_string(Map.get(row, "concern_id") || "") == concern_id
                   end) do
                nil ->
                  registry ++
                    [
                      %{
                        "concern_id" => concern_id,
                        "status" => "active",
                        "business_name" =>
                          Ecto.Changeset.get_field(changeset, :business_name) ||
                            Map.get(udfd, "business_name"),
                        "businfo" => %{},
                        "banking" => %{},
                        "itr" => %{}
                      }
                      |> Map.put(slice, slice_map)
                    ]

                idx ->
                  List.update_at(registry, idx, fn row ->
                    Map.put(row, slice, Map.merge(Map.get(row, slice) || %{}, slice_map))
                  end)
              end

            Ecto.Changeset.put_change(cs, :udfd, Map.put(udfd, "sister_concerns", registry))
          end
        end
      end

      field_val = fn rec, key ->
        u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}

        case Map.get(u, key) do
          nil -> "-"
          "" -> "-"
          v -> to_string(v)
        end
      end

      tabs =
        entity_specs
        |> Enum.flat_map(fn spec ->
          bi_assoc_s = Atom.to_string(spec.bi_assoc)

          Enum.map(spec.entities, fn entity ->
            entity_id = Map.get(entity, :id) || Map.get(entity, "id")
            entity_name = Map.get(entity, :name) || Map.get(entity, "name") || spec.fallback_name
            tab_id = Atom.to_string(spec.kind) <> "-" <> to_string(entity_id || :new)

            infos =
              case Map.get(entity, spec.bi_assoc) || Map.get(entity, bi_assoc_s) do
                nil -> []
                list when is_list(list) -> list
                m when is_map(m) -> [m]
                _ -> []
              end
              |> Enum.filter(fn rec ->
                u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                sc_truthy?.(Map.get(u, "Declare Sister Concern"))
              end)

            assigns = fn extras ->
              %{
                application_id: app_id,
                udv: slice_udv,
                udf: udf_defs,
                user_layout: slice_layout
              }
              |> Map.put(spec.id_assign, entity_id)
              |> Map.put(spec.name_assign, entity_name)
              |> Map.merge(extras)
            end

            table_form = [
              "table_form",
              %{
                title: unquote(slice_title),
                records: infos,
                row_id: fn record ->
                  (Map.get(record, :id) || Map.get(record, "id") ||
                     to_string(System.unique_integer([:positive])))
                  |> to_string()
                end,
                columns: unquote(slice_columns_ast),
                form: %{
                  action_form: [
                    target_module: spec.target_module,
                    inner_id: "sister-concern-" <> slice <> "-" <> tab_id,
                    layout_key: spec.layout_key,
                    module_assigns: assigns.(%{})
                  ],
                  on_edit: fn record, _ctx ->
                    %{action: :edit, module_assigns: assigns.(%{business_info: record})}
                  end
                }
              }
            ]

            [
              "sister-concern-" <> slice <> "-" <> tab_id,
              ["text", "#{spec.label} • #{entity_name}"],
              [
                "multi",
                [
                  ["text", unquote(slice_hint), [class: "text-xs text-gray-500 pb-2"]],
                  if infos == [] do
                    [
                      "text",
                      "No declared sister concern yet. Open Sister Concern Business Info and set Declare Sister Concern.",
                      [class: "text-xs text-amber-700 pb-2"]
                    ]
                  else
                    table_form
                  end
                ]
              ]
            ]
          end)
        end)

      case tabs do
        [] ->
          [
            [
              "sister-concern-" <> slice <> "-empty",
              ["text", unquote(slice_title)],
              ["text", "Select Entity to add Sister-concern."]
            ]
          ]

        data ->
          [["sister-concern-" <> slice, ["text", unquote(slice_title)], ["tabs", data]]]
      end
    end
  end
end

sister_concern_banking_ast =
  sister_concern_slice_ast.(
    "banking",
    "Sister Concern Banking (1y)",
    "Complete after Sister Concern Business Info. Upload 1-year banking statement. Obligations feed FOIR even if incomplete.",
    "Sister Concern Banking",
    sister_concern_banking_udf_defs,
    quote do
      [
        %{label: "Concern", render: fn rec ->
            Map.get(rec, :business_name) || Map.get(rec, "business_name") || "-"
          end},
        %{label: "Statement", render: fn rec -> field_val.(rec, "SC Banking Statement Status") end},
        %{label: "Monthly Inflow", render: fn rec -> field_val.(rec, "SC Monthly Inflow") end},
        %{label: "Obligations", render: fn rec -> field_val.(rec, "SC Monthly Obligations") end},
        AttachmentHelpers.column(spec.layout_key)
      ]
    end
  )

sister_concern_banking_encoded = sister_concern_banking_ast |> Macro.to_string() |> Base.encode64()

sister_concern_itr_ast =
  sister_concern_slice_ast.(
    "itr",
    "Sister Concern ITR (1y)",
    "Complete after Sister Concern Business Info. Upload 1-year ITR. Declared liabilities feed FOIR even if incomplete.",
    "Sister Concern ITR",
    sister_concern_itr_udf_defs,
    quote do
      [
        %{label: "Concern", render: fn rec ->
            Map.get(rec, :business_name) || Map.get(rec, "business_name") || "-"
          end},
        %{label: "ITR Status", render: fn rec -> field_val.(rec, "SC ITR Status") end},
        %{label: "Annual Income", render: fn rec -> field_val.(rec, "SC Declared Annual Income") end},
        %{label: "Monthly Liabilities", render: fn rec -> field_val.(rec, "SC Declared Monthly Liabilities") end},
        AttachmentHelpers.column(spec.layout_key)
      ]
    end
  )

sister_concern_itr_encoded = sister_concern_itr_ast |> Macro.to_string() |> Base.encode64()



# =============================================================================
# S5-S8 - Partner gate, post-sanction docs, PDD + credit_review_views
# =============================================================================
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

pdd_ast = quote do
  fn application, _user ->
    alias DashWeb.Utils.Layout, as: LayoutUtils

    disbursal_details =
      Map.get(application, :disbursal_details) ||
        Map.get(application, "disbursal_details")

    app_id = Map.get(application, :id) || Map.get(application, "id")

    pdd_udf_defs = [
      %{"name" => "PDD Item", "type" => "text"},
      %{
        "name" => "Status",
        "type" => "options",
        "prompt" => "PDD status",
        "options" => ["Pending", "Received", "Waived"]
      },
      %{
        "name" => "OTC Approval Level",
        "type" => "options",
        "prompt" => "OTC approval",
        "options" => ["Exec Director (L1)", "L2", "L3"]
      },
      %{"name" => "Due Date", "type" => "date"},
      %{"name" => "Received Date", "type" => "date"}
    ]

    pdd_udf_map =
      Enum.map(pdd_udf_defs, fn %{"name" => name} = defn ->
        type =
          case Map.get(defn, "type") do
            "options" -> ["options", Map.get(defn, "options", [])]
            other -> other || "text"
          end

        [name, name, type]
      end)

    pdd_layout = [["udfd", "PDD / OTC Tracking", ["map", pdd_udf_map]]]

    records =
      case disbursal_details do
        nil -> []
        list when is_list(list) -> list
        record -> [record]
      end

    udfd_of = fn r -> Map.get(r, :udfd) || Map.get(r, "udfd") || %{} end

    table_form =
      [
        "table_form",
        %{
          title: "PDD",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{label: "PDD Item", render: fn rec -> Map.get(udfd_of.(rec), "PDD Item") || "-" end},
            %{label: "Status", render: fn rec -> Map.get(udfd_of.(rec), "Status") || "-" end},
            %{
              label: "OTC Approval Level",
              render: fn rec -> Map.get(udfd_of.(rec), "OTC Approval Level") || "-" end
            },
            %{label: "Due Date", render: fn rec -> to_string(Map.get(udfd_of.(rec), "Due Date") || "-") end},
            %{
              label: "Received Date",
              render: fn rec -> to_string(Map.get(udfd_of.(rec), "Received Date") || "-") end
            }
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DisbursalDetailsLive.FormComponent,
              inner_id: "pdd-tracking-" <> to_string(app_id || :new),
              layout_key: "disbursal_details",
              layout: pdd_layout,
              module_assigns: %{application_id: app_id, udf: pdd_udf_defs}
            ],
            on_new: fn _ ->
              %{action: :new, module_assigns: %{application_id: app_id, udf: pdd_udf_defs}}
            end,
            on_edit: fn rec, _ ->
              %{
                action: :edit,
                module_assigns: %{application_id: app_id, disbursal_details: rec, udf: pdd_udf_defs}
              }
            end
          }
        }
      ]

    [
      [
        "pdd_tracking",
        ["text", "PDD"],
        [
          "multi",
          [
            [
              "text",
              "Track post-disbursal documents / OTC. Status: Pending / Received / Waived."
            ],
            table_form
          ]
        ]
      ]
    ]
  end
end

pdd_encoded = pdd_ast |> Macro.to_string() |> Base.encode64()

# Full read-through of S1-S4 capture (donor credit_review pattern)
credit_review_views = [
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

# =============================================================================
# API BANNER ASTs
# =============================================================================

api_credentials_required_ast = quote do
  fn _application, _user ->
    section = [
      "multi",
      [
        [
          "text",
          "API Credentials are required from Client side to enable this API",
          [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]
        ]
      ]
    ]

    [
      [
        "api-credentials-required",
        ["text", "API"],
        section
      ]
    ]
  end
end

api_credentials_required_encoded =
  api_credentials_required_ast |> Macro.to_string() |> Base.encode64()

scoreme_bsa_analysis_ast = quote do
  fn application, _user ->
    alias Dash.Integrations

    to_list = fn
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end

    read = fn record, key ->
      Map.get(record, key) || Map.get(record, to_string(key))
    end

    last_four = fn value ->
      value
      |> to_string()
      |> String.slice(-4, 4)
    end

    entity_configs = [
      {:sole_proprietorship, :sole_proprietorships, :sole_proprietorship_financial_info, :sole_proprietorship_bank_accounts, :sole_proprietorship_banking_analysis, :sole_proprietorship_id, "Sole Proprietor"},
      {:company, :companies, :company_financial_info, :company_bank_accounts, :company_banking_analysis, :company_id, "Company"},
      {:partnership_firm, :partnership_firms, :partnership_firm_financial_info, :partnership_firm_bank_accounts, :partnership_firm_banking_analysis, :partnership_firm_id, "Partnership Firm"}
    ]

    analysis_tabs =
      entity_configs
      |> Enum.flat_map(fn {entity_type, entities_key, financial_key, accounts_key, analyses_key, entity_id_key, fallback_name} ->
        application
        |> read.(entities_key)
        |> to_list.()
        |> Enum.flat_map(fn entity ->
          entity_id = read.(entity, :id)
          entity_name = read.(entity, :name) || fallback_name
          applicant_type = read.(entity, :applicant_type)

          entity
          |> read.(financial_key)
          |> to_list.()
          |> Enum.flat_map(fn financial_info ->
            financial_info
            |> read.(accounts_key)
            |> to_list.()
            |> Enum.flat_map(fn account ->
              account_id = read.(account, :id)
              bank_name = read.(account, :bank_name)
              account_number = read.(account, :account_number)

              account
              |> read.(analyses_key)
              |> to_list.()
              |> Enum.flat_map(fn analysis ->
                analysis_id = read.(analysis, :id)

                if entity_id && account_id && analysis_id do
                  workflow_name = "bsa-#{entity_id}-#{account_id}-#{analysis_id}"

                  status =
                    case Integrations.get_workflow_details_by_type_and_stub("scoreme_bsa", workflow_name) do
                      %{details: %{"status" => value}} -> value
                      %{details: details} when is_map(details) -> Map.get(details, "status", "NOT_STARTED")
                      _ -> "NOT_STARTED"
                    end

                  status_badge =
                    case status do
                      "COMPLETED" -> ["badge-success", "Completed"]
                      "FAILED" -> ["badge-error", "Failed"]
                      "VERIFY_REPORT" -> ["badge-warning", "Verify Report"]
                      "IN_PROGRESS" -> ["badge-warning", "In Progress"]
                      _ -> ["badge-info", "Not Started"]
                    end

                  account_label =
                    case {bank_name, account_number} do
                      {nil, nil} -> "Bank Account"
                      {nil, number} -> "Account • ■■#{last_four.(number)}"
                      {name, nil} -> name
                      {name, number} -> "#{name} • ■■#{last_four.(number)}"
                    end

                  component_assigns =
                    %{
                      module: DashWeb.Workflows.ScoreMeBSA.ShowComponent,
                      id: "scoreme-bsa-#{entity_type}-#{entity_id}-#{account_id}-#{analysis_id}",
                      workflow_name: workflow_name,
                      sole_proprietorship_id: nil,
                      company_id: nil,
                      partnership_firm_id: nil,
                      bank_account_id: account_id,
                      banking_analysis_id: analysis_id,
                      scoreme_creds: nil
                    }
                    |> Map.put(entity_id_key, entity_id)

                  [
                    [
                      "bsa-#{entity_type}-#{entity_id}-#{account_id}-#{analysis_id}",
                      ["text", Enum.reject([entity_name, account_label, applicant_type], &(&1 in [nil, ""])) |> Enum.join(" • ")],
                      ["multi", [
                        ["text", "All fields marked in red with asterisk symbols are mandatory", [class: "text-base text-red-600 font-semibold pb-2"]],
                        ["list", ["Status Overview", [[["text", "Status"], status_badge]]]],
                        ["live_component", component_assigns]
                      ]]
                    ]
                  ]
                else
                  []
                end
              end)
            end)
          end)
        end)
      end)

    tabs =
      case analysis_tabs do
        [] -> [["no-bsa-analysis", ["text", "No BSA Records"], ["text", "Add a banking analysis entry to initiate ScoreMe BSA workflows."]]]
        entries -> entries
      end

    [["scoreme-bsa-analysis", ["text", "BSA Analysis"], ["tabs", tabs]]]
  end
end

scoreme_bsa_analysis_encoded = scoreme_bsa_analysis_ast |> Macro.to_string() |> Base.encode64()

full_application_export_ast = quote do
  fn application, user ->
    export_template_folder = [
      "folder",
      "Export Templates",
      [
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Bank_Upload.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Bank_Upload.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"BL_Asset.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "BL_Asset.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"BL_FinanceUpload.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "BL_FinanceUpload.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Branch_upload.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Branch_upload.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Centre_Upload.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Centre_Upload.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Contact_Reference.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Contact_Reference.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Customer upload.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Customer upload.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Disbursement.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Disbursement.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Finance_Payments_EMI.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Finance_Payments_EMI.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"NACHRegistrationUpload.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "NACHRegistrationUpload.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Vas_Paymts_New.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Vas_Paymts_New.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Vas_upload.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Vas_upload.xlsx"]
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
    # Same block as in "Export Templates" — also injected under each query folder inside Queries/ (see inject_query_template_in_queries).
    query_xlsx_in_query_folder = [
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
    inject_query_template_in_queries = fn
      walk, ["folder", "Queries", items] when is_list(items) ->
        patched =
          Enum.map(items, fn
            ["for_each", jq, body] when is_list(body) ->
              new_body =
                Enum.map(body, fn
                  ["folder", folder_jq, children] when is_list(children) ->
                    ["folder", folder_jq, [query_xlsx_in_query_folder | children]]
                  other ->
                    walk.(walk, other)
                end)
              ["for_each", jq, new_body]
            other ->
              walk.(walk, other)
          end)
        ["folder", "Queries", patched]
      walk, [h | t] when is_list(h) ->
        [walk.(walk, h) | Enum.map(t, &walk.(walk, &1))]
      _, term ->
        term
    end
    export_documents_config =
      cond do
        is_nil(base_cfg) ->
          ["download_link", [["zip", default_zip_name, [export_template_folder]]]]
        is_list(base_cfg) ->
          updated =
            inject_query_template_in_queries.(
              inject_query_template_in_queries,
              walk_prepend.(walk_prepend, base_cfg)
            )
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
              merged =
                put_in(base_cfg, [Access.at(1), Access.at(0), Access.at(2)], [export_template_folder | existing])
              inject_query_template_in_queries.(inject_query_template_in_queries, merged)
            else
              ["download_link", [["zip", default_zip_name, [export_template_folder]]]]
            end
          end
        true ->
          ["download_link", [["zip", default_zip_name, [export_template_folder]]]]
      end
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
  end
end
full_application_export_encoded = full_application_export_ast |> Macro.to_string() |> Base.encode64()

# Customer upload.xlsx download form for banking_analysis** (after Sister Concern Banking).
# Single-file export (no zip) — same shape as Overview "Export <template>" downloads.
# To point at a different product template, change template_name + labels to match client_name.
customer_upload_export_ast = quote do
  fn application, _user ->
    template_name = "Customer upload.xlsx"

    [
      [
        "export_application",
        ["text", "Export Customer upload.xlsx"],
        [
          "multi",
          [
            [
              "text",
              "Download Customer upload.xlsx evaluated against this application.",
              [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
            ],
            [
              "live_component",
              %{
                module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                id: "customer-upload-export-#{application.id}",
                button_text: "Export Customer upload.xlsx",
                # Direct template export — no zip/folder wrapper.
                export_documents_config: [
                  "download_link",
                  [
                    [
                      "for_each",
                      [
                        {:jq,
                         "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"" <>
                           template_name <> "\")]"},
                        "template"
                      ],
                      [
                        [
                          "pipe",
                          [
                            ["export_template", {:jq, ".template"}],
                            ["rename", {:jq, ".output"}, template_name]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              }
            ]
          ]
        ]
      ]
    ]
  end
end

customer_upload_export_encoded = customer_upload_export_ast |> Macro.to_string() |> Base.encode64()

# Contact_Reference.xlsx download — pair with Verification Details (data source for contact rows).
contact_reference_export_ast = quote do
  fn application, _user ->
    template_name = "Contact_Reference.xlsx"

    [
      [
        "export_application",
        ["text", "Export Contact_Reference.xlsx"],
        [
          "multi",
          [
            [
              "text",
              "Download Contact_Reference.xlsx evaluated against this application. Fill Verification Details first (contact name, mobile, relation, state/city).",
              [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
            ],
            [
              "live_component",
              %{
                module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                id: "contact-reference-export-#{application.id}",
                button_text: "Export Contact_Reference.xlsx",
                export_documents_config: [
                  "download_link",
                  [
                    [
                      "for_each",
                      [
                        {:jq,
                         "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"" <>
                           template_name <> "\")]"},
                        "template"
                      ],
                      [
                        [
                          "pipe",
                          [
                            ["export_template", {:jq, ".template"}],
                            ["rename", {:jq, ".output"}, template_name]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              }
            ]
          ]
        ]
      ]
    ]
  end
end

contact_reference_export_encoded = contact_reference_export_ast |> Macro.to_string() |> Base.encode64()

# BL_Asset.xlsx download — pair with Business Address (office address is the data source).
bl_asset_export_ast = quote do
  fn application, _user ->
    template_name = "BL_Asset.xlsx"

    [
      [
        "export_application",
        ["text", "Export BL_Asset.xlsx"],
        [
          "multi",
          [
            [
              "text",
              "Download BL_Asset.xlsx evaluated against this application. Fill Business Address (office address) first.",
              [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
            ],
            [
              "live_component",
              %{
                module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                id: "bl-asset-export-#{application.id}",
                button_text: "Export BL_Asset.xlsx",
                export_documents_config: [
                  "download_link",
                  [
                    [
                      "for_each",
                      [
                        {:jq,
                         "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"" <>
                           template_name <> "\")]"},
                        "template"
                      ],
                      [
                        [
                          "pipe",
                          [
                            ["export_template", {:jq, ".template"}],
                            ["rename", {:jq, ".output"}, template_name]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              }
            ]
          ]
        ]
      ]
    ]
  end
end

bl_asset_export_encoded = bl_asset_export_ast |> Macro.to_string() |> Base.encode64()

# BL_FinanceUpload.xlsx download — pair with Sanction Details.
bl_finance_upload_export_ast = quote do
  fn application, _user ->
    template_name = "BL_FinanceUpload.xlsx"

    [
      [
        "export_application",
        ["text", "Export BL_FinanceUpload.xlsx"],
        [
          "multi",
          [
            [
              "text",
              "Download BL_FinanceUpload.xlsx evaluated against this application. Fill Sanction Details first.",
              [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
            ],
            [
              "live_component",
              %{
                module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                id: "bl-finance-upload-export-#{application.id}",
                button_text: "Export BL_FinanceUpload.xlsx",
                export_documents_config: [
                  "download_link",
                  [
                    [
                      "for_each",
                      [
                        {:jq,
                         "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"" <>
                           template_name <> "\")]"},
                        "template"
                      ],
                      [
                        [
                          "pipe",
                          [
                            ["export_template", {:jq, ".template"}],
                            ["rename", {:jq, ".output"}, template_name]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              }
            ]
          ]
        ]
      ]
    ]
  end
end

bl_finance_upload_export_encoded = bl_finance_upload_export_ast |> Macro.to_string() |> Base.encode64()

# Post-sanction E-Sign — use the platform integration to render the three
# Ardent export templates, convert them to PDF, and create the signing action.
post_sanction_esign_ast = quote do
  fn application, _user ->
    alias Dash.Integrations

    template_names = [
      "Loan Aggrement letter.docx",
      "Sanction Letter New.docx",
      "Key Facts Statement.docx"
    ]

    workflow_name = "#{application.id}-ardent-post-sanction-esign"

    {esign_status, workflow_details} =
      case Integrations.get_workflow_details_by_type_and_stub("esign", workflow_name) do
        %{details: details} -> {Map.get(details, "status", "NOT_STARTED"), details}
        _ -> {"NOT_STARTED", %{}}
      end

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

    applicants = (application.sole_proprietorships || [])
    |> Enum.filter(fn sp -> Map.get(sp, :applicant_type) in ["Applicant", "Co-Applicant"] end)

    get_signer = fn sp, signer_type ->
      aadhar =
        sp
        |> Map.get(:sole_proprietorship_kyc_info, [])
        |> Enum.find(fn kyc -> Map.get(kyc, :document_type) == "Aadhar" end)

      case {Map.get(sp, :name), Map.get(sp, :email), Map.get(sp, :mobile_number), Map.get(aadhar || %{}, :document_uid)} do
        {name, email, mobile, uid} when is_binary(name) and is_binary(email) and is_binary(mobile) and is_binary(uid) and byte_size(uid) >= 4 ->
          %{
            "signerName" => name,
            "signerEmail" => email,
            "signerMobile" => mobile,
            "signatureType" => "AADHAARESIGN-OTP",
            "cancelBySigner" => true,
            "signerType" => signer_type,
            "uidLastFourDigits" => String.slice(uid, -4, 4),
            "signatures" => [%{"pageNo" => ["all"], "signaturePosition" => ["customize"], "xCoordinate" => [236], "yCoordinate" => [60]}]
          }
        _ -> nil
      end
    end

    signers = applicants
    |> Enum.map(fn sp ->
      signer_type = if Map.get(sp, :applicant_type) == "Co-Applicant", do: "co_applicant", else: "applicant"
      get_signer.(sp, signer_type)
    end)
    |> Enum.reject(&is_nil/1)

    # Export templates may be stored as an ApplicationAttachment wrapper.
    # E-sign requires the inner materialized file metadata, not the wrapper.
    template_attachments =
      (application.product.export_application_templates || %{})
      |> Enum.reduce(%{}, fn {key, attachment}, acc ->
        extracted =
          case attachment do
            %{"application_attachment" => %{attachment: nested}} when is_map(nested) ->
              nested |> Map.values() |> List.first()

            %{"application_attachment" => %{"attachment" => nested}} when is_map(nested) ->
              nested |> Map.values() |> List.first()

            %{"attachment" => nested} when is_map(nested) ->
              nested |> Map.values() |> List.first()

            %{attachment: nested} when is_map(nested) ->
              nested |> Map.values() |> List.first()

            att when is_map(att) ->
              att

            _ ->
              nil
          end

        if is_map(extracted) and Map.get(extracted, "client_name") in template_names do
          Map.put(acc, key, extracted)
        else
          acc
        end
      end)

    missing_templates = template_names -- Enum.map(Map.values(template_attachments), &Map.get(&1, "client_name"))

    if signers == [] or missing_templates != [] do
      problems =
        (if signers == [], do: ["At least one Applicant/Co-Applicant with Aadhar, email and mobile is required"], else: []) ++
        (if missing_templates == [], do: [], else: ["Missing export templates: " <> Enum.join(missing_templates, ", ")])

      [["esign_error", "E-Sign Configuration Error", ["text", Enum.join(problems, "; ")]]]
    else
      contract_details = %{
        "signerDetails" => signers,
        "contractName" => "Ardent Post-Sanction Documents",
        "contractExecuterName" => "Ardent",
        "successRedirectUrl" => "https://develnw.mannjal.com/esign/success",
        "failureRedirectUrl" => "https://develnw.mannjal.com/esign/failure",
        "contractTtl" => 525600
      }

      status_rows = [
        [["text", "Document Type"], ["text", Map.get(workflow_details, "Document Type", "Ardent Post-Sanction Documents")]],
        [["text", "Status"], status_badge],
        [["text", "Recommended Action"], ["text", action_text]]
      ]

      # The E-Sign component accepts one template attachment per workflow.
      # Start one workflow for each post-sanction document instead of passing
      # all DOCX templates as a single converter payload.
      template_workflows = template_names
      |> Enum.with_index()
      |> Enum.map(fn {template_name, template_index} ->
        {template_key, template_attachment} =
          Enum.find(template_attachments, fn {_key, attachment} ->
            Map.get(attachment, "client_name") == template_name
          end)

        document_details = %{
          "type" => "template",
          "attachment" => %{template_key => template_attachment}
        }

        workflow_components = [
          ["text", template_name, [class: "text-sm font-medium text-gray-700 pt-2"]],
          [
            "live_component",
            %{
              module: DashWeb.Workflows.Esign.ShowComponent,
              id: "ardent-esign-#{application.id}-#{template_index}-#{Ecto.UUID.generate()}",
              contract_details: Map.put(contract_details, "contractName", template_name),
              document_details: document_details,
              stamp_details: nil,
              workflow_name: "#{workflow_name}-#{template_index}"
            }
          ]
        ]

        ["column", template_name, workflow_components]
      end)

      [[
        "esign_workflow",
        ["text", "Manage E-Sign"],
        ["layout", [nil, [["column", "Status Overview", [["list", ["E-SIGN Status", status_rows], [class: "rounded-lg border border-gray-200 bg-white text-sm"]]]], ["column", "Workflows", ["multi", template_workflows]]]], [class: "grid gap-4 md:grid-cols-1"]]
      ]]
    end
  end
end

post_sanction_esign_encoded = post_sanction_esign_ast |> Macro.to_string() |> Base.encode64()

stages = [
  # Stage 1 is the platform "create application" shell only (no tasks).
  # Dash auto-advances past it once the application record exists - intake tasks live in stage 2.
  ["Application Creation", []],
  ["Data Validation", [
    [0, "validate_crm_data**", "Validate CRM Data & Capture Missing Fields", "Validate CRM-provided application, borrower, KYC/KYB, business and sister-concern data; capture only missing or corrected fields.", "validation", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["Loan Requirement", loan_requirements_encoded], ["Borrower Details", create_entities_action_encoded], ["Ownership Info", unified_ownership_info_action_encoded], ["KYC/KYB", unified_kyc_info_action_encoded], ["Business Details", unified_business_info_action_encoded], ["Business Address", unified_office_address_action_encoded], ["Sister Concern Business Info", sister_concern_businfo_encoded]], [], "1d"],
    [1, "bureau_pull**", "Bureau Pull & Credit History", "Capture commercial bureau (CMR) and existing loan obligations.", "assessment", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["Credit Information", unified_credit_info_action_encoded], ["Existing Loans", unified_existing_loans_action_encoded], ["Hard Pull", api_credentials_required_encoded]], [], "1d"],
    [2, "banking_analysis**", "Banking Analysis", "Capture bank accounts, ABB analysis and monthly breakdowns.", "assessment", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["Banking Details", unified_bank_account_action_encoded], ["Banking Analysis", unified_banking_analysis_action_encoded], ["BSA", scoreme_bsa_analysis_encoded], ["Sister Concern Banking", sister_concern_banking_encoded], ["Customer upload", customer_upload_export_encoded]], [], "1d"],
    [3, "financials_income**", "Financials & Income", "ITR & Financials plus P&L, Balance Sheet, Cash Flow, Income Sources, Assets, Liabilities, GST, Other Income (separate task stubs).", "assessment", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["ITR & Financials", unified_financial_info_action_encoded], ["P&L", unified_profit_loss_action_encoded], ["Balance Sheet", unified_balance_sheet_action_encoded], ["Cash Flow", unified_cash_flow_statement_action_encoded], ["Income Sources", unified_income_sources_action_encoded], ["Assets", unified_assets_action_encoded], ["Liabilities", unified_liabilities_action_encoded], ["GST Returns", unified_gst_action_encoded], ["Other Income / Cash Sales", sole_prop_other_income_and_expenses_encoded], ["Sister Concern ITR", sister_concern_itr_encoded]], [], "1d"],
    [4, "verification_pd**", "Verification & PD", "Record CPV, FI, PD, RCU and reference-check judgments (no pass/fail here).", "verification", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["Verification Details", unified_verification_details_action_encoded], ["PD", pd_action_encoded]], [], "1d"]
  ]],
  ["Credit Decisioning", [
    [0, "run_eligibility_bre", "Eligibility Check", "5 program eligibility calculators (ITR/GTP/GRP/GST/BKP) + unified comparison table + Assessment Program* selector + disbursement preview. Form-layer preview; BRE runs post-selection on Assessment Program*.", "validation", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["Eligibility Check", run_eligibility_bre_encoded]], [], "1d"],
    #[1, "eligibility_outcome**", "Eligibility Outcome & Loan Structure", "Review BRE outcome (System Surrogate, FOIR, eligible amount) and confirm loan structure.", "assessment", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["Outcome", eligibility_outcome_encoded], ["Loan Requirement", loan_requirements_encoded]], [], "1d"],
    [1, "deviation_entry**", "Deviation Entry & Approval Capture", "Capture deviation items, tier sought and approval status as data (OSP records only).", "processing", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["Deviations", deviation_entry_encoded]], [], "1d", %{task_origin: :udc, disable_user_actions: true}]
  ]],
  ["Sanction Docs & Hand-off", [
    [0, "credit_review**", "Credit Review (Checker)", "Read-through of all captured data.", "approval", ["maker:role:ubl_maker", "checker:role:ubl_checker"], credit_review_views, [], "1d"],
    [1, "sanction_decision**", "Sanction Decision", "Record sanctioned terms, ROI and approval level (maps to deviation tier).", "approval", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["Sanction Details", sanction_details_encoded]], [], "1d"],
    [2, "post_sanction_esign**", "Post-Sanction E-Sign", "Initiate E-Sign for the Loan Agreement, Sanction Letter and Key Facts Statement after sanction approval.", "documentation", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["E-Sign", post_sanction_esign_encoded]], ["sanction_decision**"], "2d"],
    [3, "customer_upload_export**", "Customer Upload Export", "Export Customer upload evaluated against this application.", "documentation", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["Customer Upload", customer_upload_export_encoded]], [], "1d"],
    [4, "contact_reference_export**", "Contact Reference Export", "Capture CIF ID, then export Contact_Reference.xlsx.", "documentation", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["CIF ID", sanction_cif_id_capture_encoded], ["Contact Reference", contact_reference_export_encoded]], [], "1d"],
    [5, "bl_asset_export**", "BL Asset Export", "Export BL_Asset", "Documentation", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["BL Asset", bl_asset_export_encoded]], [], "1d"],
    # One slim form with Agreement Number + Asset ID (ids distinct from CIF ID on contact_reference_export**).
    [6, "bl_finance_upload_export**", "BL Finance Upload Export", "Capture Agreement Number and Asset ID, then export BL_FinanceUpload.xlsx.", "documentation", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["Agreement / Asset IDs", sanction_bl_finance_ids_capture_encoded], ["BL Finance Upload", bl_finance_upload_export_encoded]], [], "1d"],
  ]],
  ["Post-Disbursal and PDD", [
    [0, "disbursal**", "Disbursal Recording", "Record disbursal and fees; co-lending split is recorded only - funds move outside Dash.", "generation", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["Disbursal Details", disbursal_details_encoded], ["Fees", loan_application_fee_encoded]], [], "1d"],
    [1, "pdd_tracking**", "PDD / OTC Tracking", "Track post-disbursal documents and OTC approvals.", "documentation", ["maker:role:ubl_maker", "checker:role:ubl_checker"], [["PDD", pdd_encoded], ["Application Export", full_application_export_encoded]], [], "1d"]
  ]]
]


# =============================================================================
# Band D - UDF (canonical vocabulary; Map.merge once below - do not redefine elsewhere)
# =============================================================================
uds = %{}
udf = %{}

sole_proprietorship_other_income_and_expenses = %{
  "sole_proprietorship_other_income_and_expenses" => [
    %{"name" => "Annual Turnover", "type" => "text"},
    %{"name" => "Month 1 Revenue*", "type" => "text"},
    %{"name" => "Month 2 Revenue*", "type" => "text"},
    %{"name" => "Month 3 Revenue*", "type" => "text"},
    %{"name" => "Business Name", "type" => "text"},
    %{"name" => "Operating Expense", "type" => "number"},
    %{"name" => "Monthly Expense Amount 1", "type" => "number"},
    %{"name" => "Monthly Expense Amount 2", "type" => "number"},
    %{"name" => "Monthly Expense Amount 3", "type" => "number"},
  ]
}

sole_proprietorship_personal_expenses_udf = %{
  "sole_proprietorship_personal_expenses" => [
    %{"name" => "Life Insurance*", "type" => "text"},
    %{"name" => "Health Insurance*", "type" => "text"},
    %{"name" => "Vehicle Insurance*", "type" => "text"},
    %{"name" => "Chit fund*", "type" => "text"},
    %{"name" => "Electricity*", "type" => "text"},
    %{"name" => "Groceries*", "type" => "text"},
  ]
}

# Salary UDFs removed - Employer Name / Job Title live on
# sole_proprietorship_employment_info (employer_name, designation).
sole_proprietorship_salary_udf = %{
  "sole_proprietorship_salary" => []
}

sole_proprietorship_verification_details_udf = %{
  "sole_proprietorship_verification_details" => [
    %{"name" => "Verification Remarks", "type" => "textarea"},
    # Stability (Months) removed - use core verified_vintage on this resource
    %{"name" => "Credit Manager Name*", "type" => "text"},
    %{"name" => "Credit Manager Mobile No*", "type" => "text"},
    %{"name" => "Branch Manager Name*", "type" => "text"},
    %{"name" => "Branch Manager Mobile No*", "type" => "text"}
  ] ++ pd_business_udf_defs
}

# Same business observation UDFs on company / partnership verification_details
# so they show for all constitutions (not only sole_prop Band D).
company_verification_details_udf = %{
  "company_verification_details" => pd_business_udf_defs
}

partnership_firm_verification_details_udf = %{
  "partnership_firm_verification_details" => pd_business_udf_defs
}

sole_proprietorship_kyc_info_udf = %{
  "sole_proprietorship_kyc_info" => [
    %{"name" => "Self Attested*", "type" => "options", "prompt" => "Select Status", "options" => ["Yes", "No"]}
  ]
}


# Existing-loan Tenure / Institution Type / Product Name removed -
# use core repayment_tenure, lender_name, loan_type / loan_subtype.
# DPD Window gate reads credit-info Band D (Saksham); no existing-loan DPD staging UDFs.
 sole_proprietorship_existing_loans = %{
  "sole_proprietorship_existing_loans" => []
 }




# Constitution is captured once on the application (application.udfd["Constitution"], Overview form)
# and drives entity/form routing + coarse-type derivation; no per-entity Constitution* field.
sole_proprietorship_business_info = %{
  "sole_proprietorship_business_info" =>
    # Election: Band D storage (Declare + ID); UI only on validate_crm_data** (filtered out of main Business Details).
    # Name is core business_name on the sister-concern BI row.
    sister_concern_election_udf_defs ++ [
    %{"name" => "Entity Type*", "type" => "options", "prompt" => "Select entity type", "options" => ["Proprietorship", "Partnership", "LLP", "One Person Company", "Private Ltd Company", "Public Ltd Company", "Self Employed Profession", "Society", "Trust"]},
    %{"name" => "Assessed Annual Turnover", "type" => "number"},
    %{"name" => "Industry", "type" => "options", "prompt" => "Select industry", "options" => ["Agriculture", "Manufacturing", "ServicesProvider", "Distribution", "Trading", "Wholesale", "Broking", "Importing", "Exporting", "Dealer", "Other"]},
    %{"name" => "Business category", "type" => "options", "prompt" => "Select business category", "options" => business_category_options},
    %{"name" => "Primary Area", "type" => "text"},
    # Eligibility Check - Industry Classification (646 CAM rows). Industry
    # Margin %/GTP Margin Source/GST Margin Source moved to the Eligibility
    # Check screen (loan_requirement.udfd) - this field now only feeds the
    # default (Industry-sourced) margin auto-pick, nothing else here.
    %{"name" => "Industry Classification", "type" => "options", "prompt" => "Select industry (Primary Area > Division > Group)", "options" => eligibility_industry_classification_options},
    %{"name" => "Negative-List Activity*", "type" => "options", "prompt" => "Select negative-list activity", "options" => ["None", "Rubber (Kerala)", "Edible Fish", "Vegetables Trading", "Flowers Trading", "Paper Product", "FMCG Trading", "Garments (Tirupur)", "Other Restricted"]},
    # DST-only ⚑ UI gated by Sourcing Channel == "DST" in validate_crm_data**
    %{"name" => "Female Member Present", "type" => "boolean"},
    %{"name" => "Number of Customers", "type" => "text"},
    %{"name" => "Number of Suppliers", "type" => "text"},
    %{"name" => "Business/Income Info", "type" => "text"},
    %{"name" => "Locality Type*", "type" => "options", "prompt" => "Select the Locality Type", "options" => ["Urban - commercial"," Urban - industrial", "Semi-Urban - commercial", "Semi-Urban - industrial", "Rural - commercial", "Rural - industrial", "Rural - non-residencial/farm"]},
    %{"name" => "Type of Structure*", "type" => "options", "prompt" => "Select the Structure Type", "options" => ["Office in complex / Apartment", "Shop in complex / Apartment", "Industrial shed", "Fully built Ware-house", "Shop - RCC walls and ceilings", "Shop - RCC walls, Tin shed ceilings", "Shop - RCC walls, Roof tile ceilings", "Shop - tin shed walls & ceilings", "Shop - Wodden structure", "Shop - Kachha structure", "Temporary set up", "Road side vendor", "No set up"]},
    %{"name" => "Income Comments", "type" => "text"},
    # Eligibility Check - ITR / GTP / GST judgement inputs (additive)
    %{"name" => "USL from promoters", "type" => "number", "prompt" => "Unsecured loans FROM promoters (₹)"},
    %{"name" => "USL to promoters", "type" => "number", "prompt" => "Unsecured loans TO promoters/group (₹)"},
    %{"name" => "Positive PAT last 2 years", "type" => "boolean"},
    %{"name" => "Positive TNW last 2 years", "type" => "boolean"},
    %{"name" => "Business Growth", "type" => "options", "prompt" => "Business growth", "options" => ["Positive", "Negative"]},
    # %{"name" => "Biz vintage proof", "type" => "options", "prompt" => "Select the Proof", "options" => ["Udhyam (not recent)",	"Udhyog Aadhar",	"GST registration certificate",	"VAT or Service Tax registration certificate",	"ITR mentioning business name",	"Bank a/c statement with business transactions",	"Shops and establishment certificate",	"FASSAI",	"State or Central govt issued license / certificate",	"Business proof from Association",	"Registered lease deed",	"Property tax receipts",	"Telephone bill",	"Other Utility bills ",	"RC copy of any commercial vehicle",	"Agriculture Land Proof",	"Milk passbook",	"Ownership proof of any farm equipment(s)",	"Notarized lease deed/leave and license along with utility bill in the name of landlord",	"Any other business proof as per the local legislation",	"Neighbour confirmation of 5 years + vintage", "Not available"] },
    # %{"name" => "Udhyam/MSME Certificate", "type" => "boolean"},
    # %{"name" => "Udhyam Number", "type" => "text"},
    # %{"name" => "Udhyam/MSME Status", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Not uploaded"] },
    # %{"name" => "CPV Report Status", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Not uploaded"] },
    # %{"name" => "Alternate Business Proof", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Not uploaded"] },
  ]
}


partnership_firm_business_info_udf = %{
  "partnership_firm_business_info" =>
    # Election: Band D storage (Declare + ID); UI only on validate_crm_data** (filtered out of main Business Details).
    # Name is core business_name on the sister-concern BI row.
    sister_concern_election_udf_defs ++ [
    %{"name" => "Entity Type*", "type" => "options", "prompt" => "Select entity type", "options" => ["Proprietorship", "Partnership", "LLP", "One Person Company", "Private Ltd Company", "Public Ltd Company", "Self Employed Profession", "Society", "Trust"]},
    %{"name" => "Assessed Annual Turnover", "type" => "number"},
    %{"name" => "Industry", "type" => "options", "prompt" => "Select industry", "options" => ["Agriculture", "Manufacturing", "ServicesProvider", "Distribution", "Trading", "Wholesale", "Broking", "Importing", "Exporting", "Dealer", "Other"]},
    %{"name" => "Business category", "type" => "options", "prompt" => "Select business category", "options" => business_category_options},
    %{"name" => "Primary Area", "type" => "text"},
    %{"name" => "Industry Classification", "type" => "options", "prompt" => "Select industry (Primary Area > Division > Group)", "options" => eligibility_industry_classification_options},
    %{"name" => "Negative-List Activity*", "type" => "options", "prompt" => "Select negative-list activity", "options" => ["None", "Rubber (Kerala)", "Edible Fish", "Vegetables Trading", "Flowers Trading", "Paper Product", "FMCG Trading", "Garments (Tirupur)", "Other Restricted"]},
    # DST-only ⚑ UI gated by Sourcing Channel == "DST" in validate_crm_data**
    %{"name" => "Female Member Present", "type" => "boolean"},
    %{"name" => "Locality Type*", "type" => "options", "prompt" => "Select the Locality Type", "options" => ["Urban - commercial", "Urban - industrial", "Semi-Urban - commercial", "Semi-Urban - industrial", "Rural - commercial", "Rural - industrial", "Rural - non-residencial/farm"]},
    %{"name" => "Type of Structure*", "type" => "options", "prompt" => "Select the Structure Type", "options" => ["Office in complex / Apartment", "Shop in complex / Apartment", "Industrial shed", "Fully built Ware-house", "Shop - RCC walls and ceilings", "Shop - RCC walls, Tin shed ceilings", "Shop - RCC walls, Roof tile ceilings", "Shop - tin shed walls & ceilings", "Shop - Wodden structure", "Shop - Kachha structure", "Temporary set up", "Road side vendor", "No set up"]},
    # Eligibility Check - ITR / GTP / GST judgement inputs (additive)
    %{"name" => "USL from promoters", "type" => "number", "prompt" => "Unsecured loans FROM promoters (₹)"},
    %{"name" => "USL to promoters", "type" => "number", "prompt" => "Unsecured loans TO promoters/group (₹)"},
    %{"name" => "Positive PAT last 2 years", "type" => "boolean"},
    %{"name" => "Positive TNW last 2 years", "type" => "boolean"},
    %{"name" => "Business Growth", "type" => "options", "prompt" => "Business growth", "options" => ["Positive", "Negative"]}
  ]
}

company_business_info_udf = %{
  "company_business_info" =>
    # Election: Band D storage (Declare + ID); UI only on validate_crm_data** (filtered out of main Business Details).
    # Name is core business_name on the sister-concern BI row.
    sister_concern_election_udf_defs ++ [
    %{"name" => "Entity Type*", "type" => "options", "prompt" => "Select entity type", "options" => ["Proprietorship", "Partnership", "LLP", "One Person Company", "Private Ltd Company", "Public Ltd Company", "Self Employed Profession", "Society", "Trust"]},
    %{"name" => "Assessed Annual Turnover", "type" => "number"},
    # Constitution* removed from company business info (stamped on entity via create_entities UDV).
    %{"name" => "Industry", "type" => "options", "prompt" => "Select industry", "options" => ["Agriculture", "Manufacturing", "ServicesProvider", "Distribution", "Trading", "Wholesale", "Broking", "Importing", "Exporting", "Dealer", "Other"]},
    %{"name" => "Business category", "type" => "options", "prompt" => "Select business category", "options" => business_category_options},
    %{"name" => "Primary Area", "type" => "text"},
    %{"name" => "Industry Classification", "type" => "options", "prompt" => "Select industry (Primary Area > Division > Group)", "options" => eligibility_industry_classification_options},
    %{"name" => "Negative-List Activity*", "type" => "options", "prompt" => "Select negative-list activity", "options" => ["None", "Rubber (Kerala)", "Edible Fish", "Vegetables Trading", "Flowers Trading", "Paper Product", "FMCG Trading", "Garments (Tirupur)", "Other Restricted"]},
    # DST-only ⚑ UI gated by Sourcing Channel == "DST" in validate_crm_data**
    %{"name" => "Female Member Present", "type" => "boolean"},
    %{"name" => "Locality Type*", "type" => "options", "prompt" => "Select the Locality Type", "options" => ["Urban - commercial", "Urban - industrial", "Semi-Urban - commercial", "Semi-Urban - industrial", "Rural - commercial", "Rural - industrial", "Rural - non-residencial/farm"]},
    %{"name" => "Type of Structure*", "type" => "options", "prompt" => "Select the Structure Type", "options" => ["Office in complex / Apartment", "Shop in complex / Apartment", "Industrial shed", "Fully built Ware-house", "Shop - RCC walls and ceilings", "Shop - RCC walls, Tin shed ceilings", "Shop - RCC walls, Roof tile ceilings", "Shop - tin shed walls & ceilings", "Shop - Wodden structure", "Shop - Kachha structure", "Temporary set up", "Road side vendor", "No set up"]},
    # Eligibility Check - ITR / GTP / GST judgement inputs (additive)
    %{"name" => "USL from promoters", "type" => "number", "prompt" => "Unsecured loans FROM promoters (₹)"},
    %{"name" => "USL to promoters", "type" => "number", "prompt" => "Unsecured loans TO promoters/group (₹)"},
    %{"name" => "Positive PAT last 2 years", "type" => "boolean"},
    %{"name" => "Positive TNW last 2 years", "type" => "boolean"},
    %{"name" => "Business Growth", "type" => "options", "prompt" => "Business growth", "options" => ["Positive", "Negative"]}
  ]
}

 sole_proprietorship_bank_accounts = %{
  "sole_proprietorship_bank_accounts" => [
    %{"name" => "Bank Code", "type" => "text"},
    %{"name" => "PDC Status", "type" => "boolean"},
    # %{"name" => "PDCs collected status", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Not uploaded"] },
    %{"name" => "NACH Status", "type" => "boolean" },
    %{"name" => "NACH UMRN", "type" => "text"},
    %{"name" => "Cheque Nos", "type" => "text"},
  ]
 }

company_bank_accounts_udf = %{
  "company_bank_accounts" => [
    %{"name" => "Branch Name", "type" => "text"},
    %{"name" => "IFSC Code", "type" => "text"},
    %{"name" => "NACH UMRN", "type" => "text"}
  ]
}

partnership_firm_bank_accounts_udf = %{
  "partnership_firm_bank_accounts" => [
    %{"name" => "Branch Name", "type" => "text"},
    %{"name" => "IFSC Code", "type" => "text"},
    %{"name" => "NACH UMRN", "type" => "text"}
  ]
}

 loan_requirement = %{
  "loan_requirement" => [
    # Intake-only UDFs for Loan Requirement form (bare udfd expands Band D).
    # FOIR %, Eligible EMI/Amount, System Surrogate, Band Migration Note are
    # BRE/system outputs - kept off this form (BRE may still read them from udfd).
    # Sourcing Channel* remains on the Application (Overview) - see applications_udf.
    # Constitution moved here from the Application (Overview). It drives entity/form
    # routing everywhere via application.udfd["Constitution"] (option value strings are
    # load-bearing - do NOT rename), so loan_requirement_udv syncs this value into
    # application.udfd on save. See vocabulary table above.
    # Assessment Program* intentionally NOT on this Band D list - selected on Eligibility Check
    # (Programs tab) via a split Loan Requirement form; bare udfd here must not expand it.
    %{"name" => "Constitution", "type" => "options", "prompt" => "Select Constitution", "options" => ["Proprietorship", "Self Employed professional", "Partnerships", "Limited liability partnerships", "One person companies", "Private limited companies", "Public limited companies"]},
    %{"name" => "Catchment Distance (km)", "type" => "number"},
    %{"name" => "Facility Type", "type" => "options", "prompt" => "Select facility type", "options" => ["Fresh", "Top-up", "Balance Transfer"]},
    %{"name" => "Existing ACPL / Group Exposure (₹)", "type" => "number", "prompt" => "Total current ACPL exposure of the borrower and group entities"},
    %{"name" => "Top-up / BT MOB", "type" => "number", "prompt" => "Months on book for the existing ACPL facility (Retail top-up / BT)"},
    %{"name" => "Top-up / BT Remaining Tenure (Months)", "type" => "number", "prompt" => "Remaining tenure of the existing exposure (DST top-up / BT)"},
    %{"name" => "Top-up / BT EMI Bounces", "type" => "number", "prompt" => "Retail: count in last 9 months; DST: any EMI bounce on the existing exposure"},
    %{"name" => "Top-up / BT New Live Loans (Last 6 Months)", "type" => "number", "prompt" => "DST top-up / BT only"},
    %{"name" => "Top-up / BT Treatment", "type" => "options", "prompt" => "Select treatment", "options" => ["Net-off", "Parallel"]},
    %{"name" => "Loan Details, Tenure & ROI Verified", "type" => "boolean"},
    %{"name" => "Loan Application Form", "type" => "boolean"}
  ]
}



applications_udf = %{
  "application" => [
    # Requested Loan Amount removed - use loan_requirement.applied_loan_amount.
    # Constitution moved to loan_requirement_udf (Loan Requirement form). This
    # application.udfd["Constitution"] value is now a synced mirror, written by
    # loan_requirement_udv on save - not user-editable here. Entity/form
    # routing (allowed_entity_types) still reads it from here unchanged.
    # Sourcing Channel no longer routes entities - retained only for the Banking ABB
    # window and Disbursal EMI-date advisory text.
    %{"name" => "Sourcing Channel", "type" => "options", "prompt" => "Select Sourcing Channel", "options" => ["DST", "Retail(2-100L)", "Kerela"]},
    %{"name" => "RM Name", "type" => "text"},
    %{"name" => "Status Remarks", "type" => "text"}
  ]
}

borrower_udf = %{
  "borrower" => [
    %{ "name" => "KIN", "type" => "number" }
  ]
}

# UDF on sole proprietor entity (`layout_key: "sole_proprietorships"`).
# No per-entity Constitution* field - constitution is captured once on
# loan_requirement.udfd["Constitution"] (Loan Requirement form), synced to
# application.udfd["Constitution"] by loan_requirement_udv on save, and drives entity/form routing.
sole_proprietorships_udf = %{
  "sole_proprietorships" => [
    %{
      "name" => "Caste",
      "type" => "options",
      "prompt" => "Select caste",
      "options" => ["OC", "BC", "ScheduledCaste", "ScheduledTribes", "OBC", "General", "Minority", "Other"]
    },
    %{"name" => "Is SEP (Self-Employed Professional)?", "type" => "boolean"},
    %{"name" => "Profession", "type" => "options", "prompt" => "Select profession (SEP)", "options" => ["CA", "CMA", "CFA", "Architect", "BDS/MDS", "BAMS/BHMS", "CS", "MBBS/MD/DNB"]},
    %{"name" => "Professional Qualification Certificate", "type" => "boolean"},
    %{"name" => "Occupation*", "type" => "options", "prompt" => "Select occupation", "options" => ["Salaried", "SelfEmployed", "Professional", "Business", "GovernmentEmployee", "NRI", "Other"]}
  ]
}

companies_udf = %{
  "companies" => [
    %{"name" => "Company Sub-Type*", "type" => "options", "prompt" => "Select company sub-type", "options" => ["OPC", "Private Limited", "Public Limited"]},
    %{"name" => "CIN", "type" => "text"}
  ]
}

partnership_firms_udf = %{
  "partnership_firms" => [
    %{"name" => "Partnership Firm Registration Number", "type" => "text"},
    %{"name" => "LLP Registration Number", "type" => "text"}

  ]
}

business_info_udf = %{
  "business_info" => [
    %{ "name" => "Official Contact Number", "type" => "text" },
    %{ "name" => "Official Mail ID", "type" => "text" },
    %{ "name" => "Hub to Business Distance", "type" => "number" }
  ]
}

audited_financials_udf = %{
  "audited_financials" => [
    %{ "name" => "Social Capital", "type" => "number" },
    %{ "name" => "Trade Capital", "type" => "number" }
  ]
}

unaudited_financials_udf = %{
  "unaudited_financials" => [
    %{ "name" => "Social Capital", "type" => "number" },
    %{ "name" => "Trade Capital", "type" => "number" },
    %{ "name" => "Factoring Percentage", "type" => "number" }
  ]
}

# Bureau Response removed - use core credit_bureau / credit_score.
credit_info_udf =%{
  "credit_info" => [
    %{ "name" => "Company PAN", "type" => "text" }
  ]
}

# Bureau Score / Bureau Response removed - use credit_score / credit_bureau.
# CMR Rank kept (commercial 1-10 product field; not the same as credit_score).
sole_proprietorship_credit_info = %{
  "sole_proprietorship_credit_info" => [
    %{"name" => "CMR Rank (1-10)", "type" => "number"},
    %{"name" => "Credit Info and Existing Loans Verified", "type" => "boolean"},
    %{"name" => "Consent to share credit information", "type" => "boolean"},
    %{"name" => "Write-off / DBT / LSS / settled OR Account is > 90 dpd","type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "No of times Overdue > 30 dpd < 90 dpd over last 12m", "type" => "number"},
    %{"name" => "No of times >0 DPD over last 6 months","type" => "number"},
    %{"name" => "Credit History Remarks*", "type" => "text"},
    # G-25: DST policy needs a loan-type split over a 2-month window that
    # number_of_enquiries (a single untyped 3M count) cannot express. The CAM
    # does not supply this split today - these UDFs let a maker capture it
    # manually until the extractor can.
    %{"name" => "Business Loan Enquiries (2M)", "type" => "number", "prompt" => "Unsecured business-loan enquiries in the last 2 months (DST)"},
    %{"name" => "Personal Loan Enquiries (2M)", "type" => "number", "prompt" => "Personal-loan enquiries in the last 2 months (DST)"}
  ]
}


partnership_firm_credit_info= %{
  "partnership_firm_credit_info" => [
    %{"name" => "CMR Rank (1-10)", "type" => "number"},
    %{"name" => "Write-off / DBT / LSS / settled OR Account is > 90 dpd*","type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "No of times Overdue > 30 dpd < 90 dpd over last 12m*", "type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "No of times >0 DPD over last 6 months*","type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    # G-25: see sole_proprietorship_credit_info for rationale.
    %{"name" => "Business Loan Enquiries (2M)", "type" => "number", "prompt" => "Unsecured business-loan enquiries in the last 2 months (DST)"},
    %{"name" => "Personal Loan Enquiries (2M)", "type" => "number", "prompt" => "Personal-loan enquiries in the last 2 months (DST)"}
  ]
}

company_credit_info= %{
  "company_credit_info" => [
    %{"name" => "CMR Rank (1-10)", "type" => "number"},
    %{"name" => "Write-off / DBT / LSS / settled OR Account is > 90 dpd*", "type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "No of times Overdue > 30 dpd < 90 dpd over last 12m*", "type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "No of times >0 DPD over last 6 months*","type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    # G-25: see sole_proprietorship_credit_info for rationale.
    %{"name" => "Business Loan Enquiries (2M)", "type" => "number", "prompt" => "Unsecured business-loan enquiries in the last 2 months (DST)"},
    %{"name" => "Personal Loan Enquiries (2M)", "type" => "number", "prompt" => "Personal-loan enquiries in the last 2 months (DST)"}
  ]
}

sole_proprietorship_banking_analysis = %{
  "sole_proprietorship_banking_analysis" => [
    %{"name" => "Live Private Funding Accounts (count)", "type" => "number"},
    %{"name" => "Bank Statement Provided", "type" => "boolean"},
    # Average Bank Credit removed - use core average_bank_balance (ABB)
    %{"name" => "Min avg monthly credits >= 10","type" => "text"},
    %{"name" => "Min avg monthly debits >= 5","type" => "text"},
    %{"name" => "Banking Score","type" => "number"},
    %{"name" => "ABB Multiplier*","type" => "number"},
    %{"name" => "ABB * Multiplier (Amt)*","type" => "number"},
    %{ "name" => "Verification Status*", "type" => "options", "prompt" => "Select Option", "options" => ["Yes", "No"]},
    %{"name" => "Verifier Remarks","type" => "text"},  ]
}

partnership_firm_banking_analysis = %{
  "partnership_firm_banking_analysis" => [
    %{"name" => "Live Private Funding Accounts (count)", "type" => "number"},
    %{"name" => "Min avg monthly credits >= 10","type" => "text"},
    %{"name" => "Min avg monthly debits >= 5","type" => "text"},
    %{"name" => "Banking Score","type" => "number"},
    %{"name" => "ABB Multiplier*","type" => "number"},
    %{"name" => "ABB * Multiplier (Amt)*","type" => "number"},
    %{ "name" => "Verification Status*", "type" => "options", "prompt" => "Select Option", "options" => ["Yes", "No"]},
    %{"name" => "Verifier Remarks","type" => "text"},
  ]
}
company_banking_analysis = %{
  "company_banking_analysis" => [
    %{"name" => "Live Private Funding Accounts (count)", "type" => "number"},
    %{"name" => "Min avg monthly credits >= 10","type" => "text"},
    %{"name" => "Min avg monthly debits >= 5","type" => "text"},
    %{"name" => "Banking Score","type" => "number"},
    %{"name" => "ABB Multiplier*","type" => "number"},
    %{"name" => "ABB * Multiplier (Amt)*","type" => "number"},
    %{ "name" => "Verification Status*", "type" => "options", "prompt" => "Select Option", "options" => ["Yes", "No"]},
    %{"name" => "Verifier Remarks","type" => "text"},
  ]
}
sole_proprietorship_gst_returns = %{
  "sole_proprietorship_gst_returns" => [
    %{"name" => "Turnover", "type" => "number"},
    %{"name" => "Transacting months", "type" => "number"},
    %{"name" => "Q2/Q1", "type" => "number"},
    %{"name" => "Sales Score", "type" => "number"},
    %{"name" => "Sales multiplier", "type" => "number"},
    %{"name" => "Avg Sales * Sales multiplier", "type" => "number"}
  ]
}

company_gst_returns = %{
  "company_gst_returns" => [
    %{"name" => "Turnover", "type" => "number"},
    %{"name" => "Transacting months", "type" => "number"},
    %{"name" => "Q2/Q1", "type" => "number"},
    %{"name" => "Sales Score", "type" => "number"},
    %{"name" => "Sales multiplier", "type" => "number"},
    %{"name" => "Avg Sales * Sales multiplier", "type" => "number"}
  ]
}

partnership_firm_gst_returns = %{
  "partnership_firm_gst_returns" => [
    %{"name" => "Turnover", "type" => "number"},
    %{"name" => "Transacting months", "type" => "number"},
    %{"name" => "Q2/Q1", "type" => "number"},
    %{"name" => "Sales Score", "type" => "number"},
    %{"name" => "Sales multiplier", "type" => "number"},
    %{"name" => "Avg Sales * Sales multiplier", "type" => "number"}
  ]
}

sanction_details_udf = %{
  "sanction_details" => [
    %{"name" => "Credit Approved Date*", "type" => "date"},
    %{"name" => "EMI Type", "type" => "options", "prompt" => "Select EMI Type", "options" => ["Diminishing", "Fixed"]},
    %{"name" => "Agreement Number", "type" => "text"},
    %{"name" => "Asset ID", "type" => "text"},
    %{"name" => "Loan Segment", "type" => "options", "prompt" => "Select Loan Segment", "options" => ["New", "Refinance", "Repurchase", "TopUp", "General", "BalanceTran", "sfer", "BodyLoan", "Unsecured", "Secured", "Housing", "Mortgage"]},
    %{"name" => "CIF ID", "type" => "text"},
    %{"name" => "Agreement Executed Date*", "type" => "date"}
  ]
}

loan_application_fee_udf = %{
  "loan_application_fee" => [
    %{ "name" => "Fee Amount in Words*", "type" => "text"},
    # Eligibility Check - Disbursement Preview (additive)
    %{"name" => "PF GST %", "type" => "number", "prompt" => "Processing Fee GST % (default 18)"}
    ]
}

sole_proprietorship_income_sources_udf = %{
  "sole_proprietorship_income_sources" => [
    %{"name" => "Per month Sale[Units/Quantity]", "type" => "number"},
    %{"name" => "Per month Sale", "type" => "number"},
    %{"name" => "Sale Price[Price per unit]", "type" => "number"},
    %{"name" => "Sale Price", "type" => "number"},
    %{"name" => "Purchase Price[Price per unit]", "type" => "number"},
    %{"name" => "Purchase Price*", "type" => "number"},
    %{"name" => "Purchase Price", "type" => "number"},
    %{"name" => "Operating Expense", "type" => "number"}
  ]
}

# Eligibility Check - Balance Sheet TNW + CAM Debt Repayment (top-level udfd; explicit map in UDL)
sole_proprietorship_balance_sheet_udf = %{
  "sole_proprietorship_balance_sheet" => [
    %{"name" => "Tangible Net Worth", "type" => "number", "prompt" => "Tangible Net Worth (₹) for ITR leverage / 2-yr positive"},
    %{"name" => "Debt Repayment during the year", "type" => "number", "prompt" => "Debt repayment during the year (₹)"}
  ]
}

partnership_firm_balance_sheet_udf = %{
  "partnership_firm_balance_sheet" => [
    %{"name" => "Tangible Net Worth", "type" => "number", "prompt" => "Tangible Net Worth (₹) for ITR leverage / 2-yr positive"},
    %{"name" => "Debt Repayment during the year", "type" => "number", "prompt" => "Debt repayment during the year (₹)"}
  ]
}

company_balance_sheet_udf = %{
  "company_balance_sheet" => [
    %{"name" => "Tangible Net Worth", "type" => "number", "prompt" => "Tangible Net Worth (₹) for ITR leverage / 2-yr positive"},
    %{"name" => "Debt Repayment during the year", "type" => "number", "prompt" => "Debt repayment during the year (₹)"}
  ]
}

# Eligibility Check - GST analysis rollups (new Band D maps; nests under *_gst_returns)
sole_proprietorship_gst_analysis_udf = %{
  "sole_proprietorship_gst_analysis" => [
    %{"name" => "GST Turnover 12M", "type" => "number", "prompt" => "GST turnover last 12 months (₹)"},
    %{"name" => "Cash Sales Validated", "type" => "number", "prompt" => "Cash sales validated via vouchers/bills/ledger (₹)"},
    %{"name" => "Cash Sales Supported", "type" => "boolean", "prompt" => "Purchase/sale bill copies or ledger book copies submitted (Retail: last 6 months; DST: last 3 months) - mandatory to consider cash sales"}
  ]
}

partnership_firm_gst_analysis_udf = %{
  "partnership_firm_gst_analysis" => [
    %{"name" => "GST Turnover 12M", "type" => "number", "prompt" => "GST turnover last 12 months (₹)"},
    %{"name" => "Cash Sales Validated", "type" => "number", "prompt" => "Cash sales validated via vouchers/bills/ledger (₹)"},
    %{"name" => "Cash Sales Supported", "type" => "boolean", "prompt" => "Purchase/sale bill copies or ledger book copies submitted (Retail: last 6 months; DST: last 3 months) - mandatory to consider cash sales"}
  ]
}

company_gst_analysis_udf = %{
  "company_gst_analysis" => [
    %{"name" => "GST Turnover 12M", "type" => "number", "prompt" => "GST turnover last 12 months (₹)"},
    %{"name" => "Cash Sales Validated", "type" => "number", "prompt" => "Cash sales validated via vouchers/bills/ledger (₹)"},
    %{"name" => "Cash Sales Supported", "type" => "boolean", "prompt" => "Purchase/sale bill copies or ledger book copies submitted (Retail: last 6 months; DST: last 3 months) - mandatory to consider cash sales"}
  ]
}

# P&L CAM - Band D UDFs on credits/debits nested forms
sole_proprietorship_credits_udf = %{
  "sole_proprietorship_credits" => [
    %{"name" => "Rental Income", "type" => "number"},
    %{"name" => "Rental Income Supported", "type" => "boolean"}
  ]
}

partnership_firm_credits_udf = %{
  "partnership_firm_credits" => [
    %{"name" => "Rental Income", "type" => "number"},
    %{"name" => "Rental Income Supported", "type" => "boolean"}
  ]
}

company_credits_udf = %{
  "company_credits" => [
    %{"name" => "Rental Income Supported", "type" => "boolean"}
  ]
}

sole_proprietorship_debits_udf = %{
  "sole_proprietorship_debits" => [
    %{"name" => "Salary to promoter", "type" => "number"}
  ]
}

company_debits_udf = %{
  "company_debits" => [
    %{"name" => "Depreciation", "type" => "number"}
  ]
}

partnership_firm_debits_udf = %{
  "partnership_firm_debits" => [
    %{"name" => "Depreciation", "type" => "number"}
  ]
}

# Canonical Band D merge - every UDF map above lands here exactly once
udf =
  [
    applications_udf,
    borrower_udf,
    sole_proprietorships_udf,
    companies_udf,
    partnership_firms_udf,
    business_info_udf,
    audited_financials_udf,
    unaudited_financials_udf,
    sanction_details_udf,
    credit_info_udf,
    sole_proprietorship_credit_info,
    partnership_firm_credit_info,
    company_credit_info,
    sole_proprietorship_banking_analysis,
    partnership_firm_banking_analysis,
    company_banking_analysis,
    sole_proprietorship_gst_returns,
    company_gst_returns,
    partnership_firm_gst_returns,
    loan_requirement,
    loan_application_fee_udf,
    sole_proprietorship_business_info,
    partnership_firm_business_info_udf,
    company_business_info_udf,
    sole_proprietorship_bank_accounts,
    company_bank_accounts_udf,
    partnership_firm_bank_accounts_udf,
    sole_proprietorship_other_income_and_expenses,
    sole_proprietorship_income_sources_udf,
    sole_proprietorship_existing_loans,
    sole_proprietorship_personal_expenses_udf,
    sole_proprietorship_salary_udf,
    sole_proprietorship_verification_details_udf,
    company_verification_details_udf,
    partnership_firm_verification_details_udf,
    sole_proprietorship_kyc_info_udf,
    # Eligibility Check - new Band D maps
    sole_proprietorship_balance_sheet_udf,
    partnership_firm_balance_sheet_udf,
    company_balance_sheet_udf,
    sole_proprietorship_gst_analysis_udf,
    partnership_firm_gst_analysis_udf,
    company_gst_analysis_udf,
    sole_proprietorship_credits_udf,
    partnership_firm_credits_udf,
    company_credits_udf,
    sole_proprietorship_debits_udf,
    company_debits_udf,
    partnership_firm_debits_udf
  ]
  |> Enum.reduce(%{}, fn map, acc -> Map.merge(acc, map) end)

# =============================================================================
# Band E - UDL (canonical layouts; reshapes only - keep donor keys)
# end_use - document_type (per constitution) - credit_bureau - fee_type -
# religion hidden - caste via UDF (udfd) on sole proprietorship - sanction/fee/disbursal relabels
# =============================================================================
sole_proprietorship_udl =  DashWeb.SoleProprietorship.SoleProprietorshipLive.Utils.default_layout()
    |> Enum.map( fn
    ["name", _, t] -> ["name", "Name", t]
    ["applicant_type" = a, _, t] -> [a, "Applicant Type", t]
    ["dob" = a, _, t] -> [a, "DOB", t]
    ["gender" = a, _, t] -> [a, "Gender", ["options", ["Male", "Female", "Undisclosed"]]]
    ["mobile_number" = a, _, t] -> [a, "Mobile Number", t]
    ["marital_status" = a, _, t] -> [a, "Marital Status", ["options", ["Married", "Unmarried", "Separated", "Widowed"]]]
    ["email" = a, _, t] -> [a, "Email", t]
    ["nationality" = a, _, t] -> [a, "Income Generator", ["options", ["Yes", "No"]]]
    ["educational_qualification" = a, _, t] -> [a, "Educational Qualification", ["options", ["10th", "12th", "Graduate", "Post Graduate", "Other"]]]
    ["father_name" = a, _, t] -> [a, "Father's/Husband's Name", t]
    ["relationship_with_applicant" = a, _, t] -> [a, "Relationship with Applicant", ["options", ["Owner", "Proprietor", "Self", "Spouse", "Father", "Mother", "Father-in-law", "Mother-in-law", "Son", "Daughter", "Daughter-in-law", "Brother", "Brother-in-law", "Sister", "Sister-in-law", "Uncle", "Aunt", "Cousin", "Son-in-law", "Friend", "Neighbour", "Landlord"]]]
    ["sole_proprietorship_family_info" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["period_of_stay" = f, _, t] -> [f, "Period of Stay (months)", t]
         ["no_earning_members" = f, _, t] -> [f, "No of Earning Members", t]
         ["accomodation_type" = f, _, t] -> [f, "Accomodation Type/Residence Ownership", ["options", ["Own", "Rented", "Leased"
         ]]]
         x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
          "no_of_dependents",
          "no_of_members",
          "rent_per_month"]
      end)
     ]
    ]
    ["current_address" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["address" = f, _, t] -> [f, "Address*", t]
         ["pincode" = f, _, t] -> [f, "Pincode*", t]
         ["city" = f, _, t] -> [f, "City*", t]
         ["district" = f, _, t] -> [f, "District*", t]
         ["state" = f, _, t] -> [f, "State*", ["options", indian_state_options]]
         x -> x
      end)
    |> Enum.filter(fn [x | _] ->
        x not in [
          "landmark",
          "lat_long"
        ]
      end)
    ]
    ]
    ["permanent_address" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["address" = f, _, t] -> [f, "Address", t]
         ["pincode" = f, _, t] -> [f, "Pincode", t]
         ["city" = f, _, t] -> [f, "City", t]
         ["district" = f, _, t] -> [f, "District", t]
         ["state" = f, _, t] -> [f, "State", ["options", indian_state_options]]
         x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
          "landmark",
          "lat_long"
        ]
      end)
    ]
    ]
    x -> x
    end)
  |> Enum.filter(fn [x | _] ->
      x not in [
      "alternate_mobile_number","registration_date", "differently_abled", "profile_segment", "mother_name", "spouse_name",
      "caste", "sub_caste", "religion", "caste_category"]
  end)

sole_proprietorship_assets_udl = DashWeb.SoleProprietorship.SoleProprietorshipAssetsLive.Utils.default_layout()
  |> Enum.map(fn
    ["field_1" = f, _, t] -> [f, "Asset Type", ["options", ["Immovable Properties", "Movables", "Consumer Durable", "Liquid Assets", "Investment in business"]]]
    ["value_1" = f, _, t] -> [f, "Description", t]
    ["field_2" = f, _, t] -> [f, "Area (Immovable Properties)", t]
    ["vintage" = f, _, t] -> [f, "Purchase Year", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in ["field_3", "field_4", "field_5", "value_2", "value_3", "value_4", "value_5"]
  end)

sole_proprietorship_income_sources_udl = DashWeb.SoleProprietorship.SoleProprietorshipIncomeSourcesLive.Utils.default_layout()
  |> Enum.map(fn
    #["field_1" = f, _, t] -> [f, "Type", ["options", ["PD Assessment", "Rental Income", "Business Income"]]]
    ["value_1" = f, _, t] -> [f, "Per month Sale[Units/Quantity]", t]
    ["field_2" = f, _, t] -> [f, "Sale Price[Price per unit]", t]
    ["value_2" = f, _, t] -> [f, "Purchase Price[Price per unit]", t]
    ["name" = f, _, t] -> [f, "Product/Service", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in ["field_1", "field_3", "field_4", "field_5", "value_3", "value_4", "value_5", "description", "turnover", "income_document", "vintage", "net_income", "periodicity"]
  end)

sole_proprietorship_banking_analysis_breakdown_udl = DashWeb.SoleProprietorship.SoleProprietorshipBankingAnalysisBreakdownLive.Utils.default_layout()
  |> Enum.map(fn
    ["sole_proprietorship_banking_analysis_breakdown_credit" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc",
       t
       |> Enum.map(fn
         ["business_credits" = f, _, t] -> [f, "Business Credits*", t]
         x -> x
       end)
       |> Enum.filter(fn [x | _] ->
         x not in ["cash_deposits", "contra_credits", "credit_from_investments", "debit_reversals", "interest_earned", "loan_disbursals"]
       end)
     ]
     ]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in ["udfd", "average_bank_balance", "cc_od_utilization", "sole_proprietorship_banking_analysis_breakdown_debit", "Total Credits", "sole_proprietorship_banking_analysis_breakdown_hygiene_check", "last_transaction_date", "statement_from", "statement_to"]
  end)

sole_proprietorship_business_info_udl =  DashWeb.SoleProprietorship.BusinessInfoLive.Utils.default_layout()
  |> Enum.map( fn
    ["business_name" = a, _, t] -> [a, "Business Name", t]
    ["office_type" = f, _, t] -> [f, "Office Type", ["options", ["Rented", "Own", "Leased"]]]
    ["nature_of_business" = a, _, t] -> [a, "Nature of Business", t]
    ["years_in_business" = a, _, t] -> [a, "Business Vintage (Years)*", t]
    ["number_of_employees" = a, _, t] -> [a, "Number of Employees", t]
    ["date_of_incorporation" = a, _, t] -> [a, "Incorporation Date[as per Udhyam]", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
x not in ["subprofile"]
  end)
# Sister-concern UDFs stay in Band D for the dedicated sister_concern_* UDC stubs.
# Core Business Details must pass a filtered `udf` (no Declare/SC* fields) so those
# labels never render on validate_crm_data** Business Details.

sole_proprietorship_employment_info_udl =  DashWeb.SoleProprietorship.EmploymentInfoLive.Utils.default_layout()
  |> Enum.map( fn
    ["employment_type" = a, _, t] -> [a, "Employment Type", t]
    ["employer_name" = a, _, t] -> [a, "Employer Name", t]
    ["designation" = a, _, t] -> [a, "Designation / Job Title", t]
    ["employment_category" = a, _, t] -> [a, "Employment Category", t]
    ["subprofile" = a, _, t] -> [a, "Sub Profile", t]
    ["joining_date" = a, _, t] -> [a, "Joining Date", t]
    ["current_experience" = a, _, t] -> [a, "Current Experience", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
      x not in [
      "employee_id", "official_email", "retirement_age"
      ]
  end)


# Shared credit-bureau options: 3 commercial + 4 core consumer labels from
# master_schema (CIBIL / CRIF Highmark / Experian / Equifax). Hunter excluded.
credit_bureau_options = [
  "Cibil Commercial (CMR)",
  "CRIF Business Credit",
  "Experian Commercial",
  "CIBIL",
  "CRIF Highmark",
  "Experian",
  "Equifax"
]

sole_proprietorship_credit_info_udl =  DashWeb.SoleProprietorship.CreditInfoLive.Utils.default_layout()
  |> Enum.map( fn
    ["credit_bureau" = a, _, _] -> [a, "Credit Bureau", ["options", credit_bureau_options]]
    ["credit_score" = a, _, t] -> [a, "Credit Score", t]
    ["scored_score_date" = a, _, t] -> [a, "Scored Score Date", t]
    # Core field; label aligned to BRE Enquiry Velocity (3M).
    ["number_of_enquiries" = a, _, t] -> [a, "Number of Enquiries (3M)", t]
    x -> x
  end)

company_credit_info_udl = DashWeb.Company.CreditInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["credit_bureau" = a, _, _] -> [a, "Credit Bureau", ["options", credit_bureau_options]]
    ["credit_score" = a, _, t] -> [a, "Credit Score", t]
    ["scored_score_date" = a, _, t] -> [a, "Scored Score Date", t]
    ["number_of_enquiries" = a, _, t] -> [a, "Number of Enquiries (3M)", t]
    x -> x
  end)

partnership_firm_credit_info_udl = DashWeb.PartnershipFirm.CreditInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["credit_bureau" = a, _, _] -> [a, "Credit Bureau", ["options", credit_bureau_options]]
    ["credit_score" = a, _, t] -> [a, "Credit Score", t]
    ["scored_score_date" = a, _, t] -> [a, "Scored Score Date", t]
    ["number_of_enquiries" = a, _, t] -> [a, "Number of Enquiries (3M)", t]
    x -> x
  end)

 sole_proprietorship_existing_loans_udl = DashWeb.SoleProprietorship.ExistingLoansLive.Utils.default_layout()
    |> Enum.map(fn
         ["obligated_for_foir" = f, _, t] -> [f, "Obligated for FOIR (include EMI)", t]
         ["loan_type" = f, _, t] -> [f, "Loan Type", ["options", ["Personal Loan",	"Business Loan",	"Credit Card",	"BNPL",	"Cash Credit",	"Overdraft",	"UBL",	"JLG / MFI loan",	"Consumer Durable loan",	"Other Unsecured Term loan",	"Other unsecured loan",	"Home Loan",	"LAP",	"Commercial Vehicle loan",	"Two wheeler loan",	"Auto Loan",	"Gold Loan",	"Agri loan",	"LAS",	"LAD",	"Other Secured Term loan",	"Other Secured loan"]]]
         ["loan_amount" = f, _, t] -> [f, "Loan Amount", t]
         ["monthly_obligations" = f, _, t] -> [f, "EMI/Monthly Obligations", t]
         ["repayment_tenure" = f, _, t] -> [f, "Repayment Tenure (months)", t]
         # Existing-loan DPD leaves (capture only; BRE DPD Window uses credit-info Band D).
         ["dpd_over_60_in_12m" = f, _, t] -> [f, "DPD in last 12m", t]
         ["dpd_over_90_in_12m" = f, _, t] -> [f, "DPD in last 6m", t]
         ["dpd_over_90_in_36m" = f, _, t] -> [f, "DPD in last 3m", t]
         ["dpd_over_30_in_12m" = f, _, t] -> [f, "Max DPD", t]
         ["outstanding_amount" = f, _, t] -> [f, "Outstanding Amount", t]
         ["lender_name" = f, _, t] -> [f, "Lender Name", t]
         ["overdue" = f, _, t] -> [f, "Overdue", t]
         ["loan_status" = f, _, _] -> [f, "Loan Status", ["options", ["Live", "To be closed", "Not considered", "To be closed by Ardent Capital", "Closed", "Less than 6 Months"]]]
         x -> x
      end)
     |> Enum.filter(fn [x | _] ->
      x not in [
      "asset_classification", "interest_rate"
      ]
  end)

company_existing_loans_udl = DashWeb.Company.ExistingLoansLive.Utils.default_layout()
  |> Enum.map(fn
    ["obligated_for_foir" = f, _, t] -> [f, "Obligated for FOIR (include EMI)", t]
    ["loan_amount" = f, _, t] -> [f, "Loan Amount", t]
    ["monthly_obligations" = f, _, t] -> [f, "EMI/Monthly Obligations", t]
    ["dpd_over_30_in_12m" = f, _, t] -> [f, "Max DPD", t]
    ["dpd_over_90_in_36m" = f, _, t] -> [f, "DPD in last 3m", t]
    ["outstanding_amount" = f, _, t] -> [f, "Outstanding Amount", t]
    ["lender_name" = f, _, t] -> [f, "Lender Name", t]
    ["overdue" = f, _, t] -> [f, "Overdue", t]
    ["loan_status" = f, _, _] -> [f, "Loan Status", ["options", ["Live", "To be closed", "Not considered", "To be closed by Ardent Capital", "Closed", "Less than 6 Months"]]]
    x -> x
  end)

partnership_firm_existing_loans_udl = DashWeb.PartnershipFirm.ExistingLoansLive.Utils.default_layout()
  |> Enum.map(fn
    ["obligated_for_foir" = f, _, t] -> [f, "Obligated for FOIR (include EMI)", t]
    ["loan_amount" = f, _, t] -> [f, "Loan Amount", t]
    ["monthly_obligations" = f, _, t] -> [f, "EMI/Monthly Obligations", t]
    ["dpd_over_30_in_12m" = f, _, t] -> [f, "Max DPD", t]
    ["dpd_over_90_in_36m" = f, _, t] -> [f, "DPD in last 3m", t]
    ["outstanding_amount" = f, _, t] -> [f, "Outstanding Amount", t]
    ["lender_name" = f, _, t] -> [f, "Lender Name", t]
    ["overdue" = f, _, t] -> [f, "Overdue", t]
    ["loan_status" = f, _, _] -> [f, "Loan Status", ["options", ["Live", "To be closed", "Not considered", "To be closed by Ardent Capital", "Closed", "Less than 6 Months"]]]
    x -> x
  end)

company_business_info_udl = DashWeb.Company.BusinessInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["business_name" = f, _, t] -> [f, "Business Name", t]
    ["office_type" = f, _, t] -> [f, "Office Type", ["options", ["Rented", "Own", "Leased"]]]
    ["years_in_business" = f, _, t] -> [f, "Business Vintage (Years)*", t]
    ["nature_of_business" = f, _, t] -> [f, "Nature of Business", t]
    ["number_of_employees" = f, _, t] -> [f, "Number of Employees", t]
    x -> x
  end)

  sole_proprietorship_verification_details_udl =  DashWeb.SoleProprietorship.VerificationDetailsLive.Utils.default_layout()
    |> Enum.map( fn
      ["name_of_person_contacted" = a, _, t] -> [a, "Name of Person Contacted", t]
      ["relationship_with_borrowers" = a, _, t] -> [a, "Relationship with Borrower", t]
      ["contact_no" = a, _, t] -> [a, "Contact Number", t]
      ["verified_vintage" = a, _, t] -> [a, "Known Since/Verified Vintage", t]
      ["address_pincode" = a, _, t] -> [a, "Address", t]
      ["type_of_verification" = a, _, _] -> [a, "Type Of Verification", ["options", ["CPV-Business", "CPV-Residence", "FI Agency", "PD", "RCU", "Reference Checks (Neighbour / Trade)"]]]
      ["place_of_verification" = a, _, t] -> [a, "Place Of Verification", t]
      ["verification_by" = a, _, t] -> [a, "Verification By", t]
      ["verification_status" = a, _, _] -> [a, "Verification Status", ["options", ["Positive", "Negative", "Refer", "Waived"]]]
      ["visit_on" = a, _, t] -> [a, "Visited On", t]
      ["visit_by" = a, _, t] -> [a, "Visited By", t]
      ["udfd" = a, _, t] -> [a, "Business Observation Fields", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
      x not in [
      "tpc_reference", "verification_by", "verification_on", "visit_at"
     ]
  end)

  company_verification_details_udl =
    DashWeb.Company.VerificationDetailsLive.Utils.default_layout()
    |> Enum.map(fn
      ["name_of_person_contacted" = a, _, t] -> [a, "Name of Person Contacted", t]
      ["relationship_with_borrowers" = a, _, t] -> [a, "Relationship with Borrower", t]
      ["contact_no" = a, _, t] -> [a, "Contact Number", t]
      ["verified_vintage" = a, _, t] -> [a, "Known Since/Verified Vintage", t]
      ["address_pincode" = a, _, t] -> [a, "Address", t]
      ["type_of_verification" = a, _, t] -> [a, "Type Of Verification", t]
      ["place_of_verification" = a, _, t] -> [a, "Place Of Verification", t]
      ["verification_status" = a, _, _] -> [a, "Verification Status", ["options", ["Positive", "Negative", "Refer", "Waived"]]]
      ["udfd" = a, _, t] -> [a, "Business Observation Fields", t]
      x -> x
    end)

  partnership_firm_verification_details_udl =
    DashWeb.PartnershipFirm.VerificationDetailsLive.Utils.default_layout()
    |> Enum.map(fn
      ["name_of_person_contacted" = a, _, t] -> [a, "Name of Person Contacted", t]
      ["relationship_with_borrowers" = a, _, t] -> [a, "Relationship with Borrower", t]
      ["contact_no" = a, _, t] -> [a, "Contact Number", t]
      ["verified_vintage" = a, _, t] -> [a, "Known Since/Verified Vintage", t]
      ["address_pincode" = a, _, t] -> [a, "Address", t]
      ["type_of_verification" = a, _, t] -> [a, "Type Of Verification", t]
      ["place_of_verification" = a, _, t] -> [a, "Place Of Verification", t]
      ["verification_status" = a, _, _] -> [a, "Verification Status", ["options", ["Positive", "Negative", "Refer", "Waived"]]]
      ["udfd" = a, _, t] -> [a, "Business Observation Fields", t]
      x -> x
    end)


sole_proprietorship_itr_and_financials_udl =
  DashWeb.SoleProprietorship.SoleProprietorshipITRAndFinancialsLive.Utils.default_layout()
  |> Enum.map(fn
    ["finance_type" = f, _, _] ->
      [f, "Finance Type", ["options", ["Audited", "Unaudited", "Projected"]]]

    ["financial_year" = f, _, t] ->
      [f, "Financial Year", t]

    ["sole_proprietorship_itr" = f, l, ["assoc", t]] ->
      [
        f,
        l,
        [
          "assoc",
          t
          |> Enum.map(fn
            ["itr_form" = ff, _, tt] -> [ff, "ITR Form", tt]
            ["itr_filing_date" = ff, _, tt] -> [ff, "ITR Filing Date", tt]
            ["gross_total_income" = ff, _, tt] -> [ff, "Gross Total Income", tt]
            ["total_tax_liability" = ff, _, tt] -> [ff, "Total Tax Liability", tt]
            ["capital_gains" = ff, _, tt] -> [ff, "Capital Gains", tt]
            ["profit_or_gain_from_business_or_profession" = ff, _, tt] ->
              [ff, "Profit or Gain from Business / Profession", tt]
            ["income_from_other_sources" = ff, _, tt] -> [ff, "Income from Other Sources", tt]
            ["house_property" = ff, _, tt] -> [ff, "House Property", tt]
            ["salary" = ff, _, tt] -> [ff, "Salary", tt]
            x -> x
          end)
        ]
      ]

    x ->
      x
  end)
  |> LayoutUtils.attachments_at_bottom()

# P&L CAM layout - shared UDL filters for credits/debits nested forms
pnl_cam_credits_allow = MapSet.new(["revenue", "other_operating_revenue_income", "non_operating_income", "udfd"])

pnl_cam_debits_allow =
  MapSet.new([
    "cogs",
    "director_remuneration",
    "other_expenses",
    "interest_expense",
    "depreciation_and_amortisation",
    "depreciation_and_amortization",
    "tax_paid",
    "udfd"
  ])

# Nested credits/debits - bare udfd pass-through; Band D expands at nested layout_key
# (do NOT use ["map", ...] - P&L FormComponent renders that as a single "udf" text box)
pnl_expand_udfd = fn fields, udf_defs ->
  fields
  |> Enum.flat_map(fn
    ["udfd", l, t] when udf_defs != [] ->
      [["udfd", l, t]]

    ["udfd", _, _] ->
      []

    x ->
      [x]
  end)
end

pnl_cam_credits_udl = fn fields, udf_defs ->
  fields
  |> Enum.map(fn
    ["revenue" = f, _, t] -> [f, "Sales", t]
    ["other_operating_revenue_income" = f, _, t] -> [f, "Rental Income", t]
    ["non_operating_income" = f, _, t] -> [f, "Other Income", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] -> MapSet.member?(pnl_cam_credits_allow, x) end)
  |> then(&pnl_expand_udfd.(&1, udf_defs))
end

pnl_cam_debits_udl = fn fields, udf_defs ->
  fields
  |> Enum.map(fn
    ["cogs" = f, _, t] -> [f, "Cost of Goods sold", t]
    ["director_remuneration" = f, _, t] -> [f, "Salary to promoter/partner/director", t]
    ["other_expenses" = f, _, t] -> [f, "Other Expenses", t]
    ["interest_expense" = f, _, t] -> [f, "Interest", t]
    ["depreciation_and_amortisation" = f, _, t] -> [f, "Amortisation", t]
    ["depreciation_and_amortization" = f, _, t] -> [f, "Depreciation", t]
    ["tax_paid" = f, _, t] -> [f, "Tax", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] -> MapSet.member?(pnl_cam_debits_allow, x) end)
  |> then(&pnl_expand_udfd.(&1, udf_defs))
end

build_pnl_cam_udl = fn layout_fn, credits_key, debits_key, credits_udf_defs, debits_udf_defs ->
  layout_fn.()
  |> Enum.map(fn
    [^credits_key, l, ["assoc", t]] ->
      [credits_key, l, ["assoc", pnl_cam_credits_udl.(t, credits_udf_defs)]]

    [^debits_key, l, ["assoc", t]] ->
      [debits_key, l, ["assoc", pnl_cam_debits_udl.(t, debits_udf_defs)]]

    _ ->
      nil
  end)
  |> Enum.reject(&is_nil/1)
end

pnl_rental_income_udf = [%{"name" => "Rental Income", "type" => "number"}]
pnl_depreciation_udf = [%{"name" => "Depreciation", "type" => "number"}]
pnl_sole_prop_salary_udf = [%{"name" => "Salary to promoter", "type" => "number"}]

sole_proprietorship_profit_and_loss_accounts_udl =
  build_pnl_cam_udl.(
    &DashWeb.SoleProprietorship.SoleProprietorshipProfitAndLossAccountLive.Utils.default_layout/0,
    "sole_proprietorship_credits",
    "sole_proprietorship_debits",
    pnl_rental_income_udf,
    pnl_sole_prop_salary_udf
  )

company_profit_and_loss_accounts_udl =
  build_pnl_cam_udl.(
    &DashWeb.Company.CompanyProfitAndLossAccountLive.Utils.default_layout/0,
    "company_credits",
    "company_debits",
    [],
    pnl_depreciation_udf
  )

partnership_firm_profit_and_loss_accounts_udl =
  build_pnl_cam_udl.(
    &DashWeb.PartnershipFirm.PartnershipFirmProfitAndLossAccountLive.Utils.default_layout/0,
    "partnership_firm_credits",
    "partnership_firm_debits",
    pnl_rental_income_udf,
    pnl_depreciation_udf
  )

# Nested credits/debits layout_keys - FormComponent expands bare udfd via Band D at these keys
pnl_nested_assoc_udl = fn layout_fn, assoc_key, filter_fn, udf_defs ->
  layout_fn.()
  |> Enum.find_value(fn
    [^assoc_key, _, ["assoc", t]] -> filter_fn.(t, udf_defs)
    _ -> nil
  end)
  |> case do
    nil -> []
    fields -> fields
  end
end

sole_proprietorship_credits_udl =
  pnl_nested_assoc_udl.(
    &DashWeb.SoleProprietorship.SoleProprietorshipProfitAndLossAccountLive.Utils.default_layout/0,
    "sole_proprietorship_credits",
    pnl_cam_credits_udl,
    pnl_rental_income_udf
  )

sole_proprietorship_debits_udl =
  pnl_nested_assoc_udl.(
    &DashWeb.SoleProprietorship.SoleProprietorshipProfitAndLossAccountLive.Utils.default_layout/0,
    "sole_proprietorship_debits",
    pnl_cam_debits_udl,
    pnl_sole_prop_salary_udf
  )

company_debits_udl =
  pnl_nested_assoc_udl.(
    &DashWeb.Company.CompanyProfitAndLossAccountLive.Utils.default_layout/0,
    "company_debits",
    pnl_cam_debits_udl,
    pnl_depreciation_udf
  )

partnership_firm_credits_udl =
  pnl_nested_assoc_udl.(
    &DashWeb.PartnershipFirm.PartnershipFirmProfitAndLossAccountLive.Utils.default_layout/0,
    "partnership_firm_credits",
    pnl_cam_credits_udl,
    pnl_rental_income_udf
  )

partnership_firm_debits_udl =
  pnl_nested_assoc_udl.(
    &DashWeb.PartnershipFirm.PartnershipFirmProfitAndLossAccountLive.Utils.default_layout/0,
    "partnership_firm_debits",
    pnl_cam_debits_udl,
    pnl_depreciation_udf
  )

# Balance Sheet CAM layout - nested assoc allow-lists; top-level bare udfd expands Band D
bs_cam_equity_udl = fn fields, reserves_key ->
  allow = MapSet.new(["share_capital", reserves_key])

  fields
  |> Enum.map(fn
    ["share_capital" = f, _, t] -> [f, "Equity Share Capital", t]
    [^reserves_key = f, _, t] -> [f, "Reserves (Excl. revaluation reserves)", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] -> MapSet.member?(allow, x) end)
end

bs_cam_current_liabilities_udl = fn fields, st_debt_key ->
  allow = MapSet.new([st_debt_key, "trade_payables", "short_term_provision"])

  fields
  |> Enum.map(fn
    [^st_debt_key = f, _, t] -> [f, "Short Term Debt", t]
    ["trade_payables" = f, _, t] -> [f, "Sundry Creditors", t]
    ["short_term_provision" = f, _, t] -> [f, "Provisions (short term)", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] -> MapSet.member?(allow, x) end)
end

bs_cam_non_current_liabilities_udl = fn fields, lt_provisions_key ->
  allow = MapSet.new(["long_term_borrowings", lt_provisions_key])

  fields
  |> Enum.map(fn
    ["long_term_borrowings" = f, _, t] -> [f, "Long Term Debt", t]
    [^lt_provisions_key = f, _, t] -> [f, "Provisions (long term)", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] -> MapSet.member?(allow, x) end)
end

bs_cam_non_current_asset_udl = fn fields, include_dta? ->
  allow =
    ["tangible_fixed_assets", "non_current_investments", "intangible_assets", "long_term_loans_and_advances"] ++
      if(include_dta?, do: ["tax_assets"], else: [])

  allow = MapSet.new(allow)

  fields
  |> Enum.map(fn
    ["tangible_fixed_assets" = f, _, t] -> [f, "Net Fixed Assets", t]
    ["non_current_investments" = f, _, t] -> [f, "Investments", t]
    ["tax_assets" = f, _, t] -> [f, "Deferred Tax assets", t]
    ["intangible_assets" = f, _, t] -> [f, "Intangible Assets", t]
    ["long_term_loans_and_advances" = f, _, t] -> [f, "Loans & Advances (short+long term)", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] -> MapSet.member?(allow, x) end)
end

bs_cam_current_asset_udl = fn fields, include_oca? ->
  allow =
    ["trade_receivables", "inventory", "cash_and_cash_equivalents"] ++
      if(include_oca?, do: ["other_current_assets"], else: [])

  allow = MapSet.new(allow)

  fields
  |> Enum.map(fn
    ["trade_receivables" = f, _, t] -> [f, "Sundry Debtors", t]
    ["inventory" = f, _, t] -> [f, "Inventories", t]
    ["cash_and_cash_equivalents" = f, _, t] -> [f, "Cash & Bank balances", t]
    ["other_current_assets" = f, _, t] -> [f, "Other Current Assets", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] -> MapSet.member?(allow, x) end)
end

build_bs_cam_udl = fn layout_fn, config ->
  eq_k = config.equity
  cl_k = config.current_liabilities
  ncl_k = config.non_current_liabilities
  nca_k = config.non_current_asset
  ca_k = config.current_asset
  rf = config.reserves_field
  stf = config.st_debt_field
  ltpf = config.lt_provisions_field
  dta? = config.include_dta
  oca? = config.include_oca

  layout_fn.()
  |> Enum.map(fn
    [^eq_k, _, ["assoc", t]] ->
      [eq_k, "Equity", ["assoc", bs_cam_equity_udl.(t, rf)]]

    [^cl_k, _, ["assoc", t]] ->
      [cl_k, "Current Liabilities", ["assoc", bs_cam_current_liabilities_udl.(t, stf)]]

    [^ncl_k, _, ["assoc", t]] ->
      [ncl_k, "Non-Current Liabilities", ["assoc", bs_cam_non_current_liabilities_udl.(t, ltpf)]]

    [^nca_k, _, ["assoc", t]] ->
      [nca_k, "Non-Current Assets", ["assoc", bs_cam_non_current_asset_udl.(t, dta?)]]

    [^ca_k, _, ["assoc", t]] ->
      [ca_k, "Current Assets", ["assoc", bs_cam_current_asset_udl.(t, oca?)]]

    # Top-level udfd - layout_key matches Band D; do NOT use ["map", ...] (FormComponent ignores it)
    ["udfd", l, t] ->
      ["udfd", l, t]

    _ ->
      nil
  end)
  |> Enum.reject(&is_nil/1)
end

# GST CAM - one has_many row per month; nested gst_analysis for T/O filed
gst_cam_analysis_udl = fn fields, turnover_field ->
  allow = MapSet.new([turnover_field])

  fields
  |> Enum.map(fn
    [^turnover_field = f, _, t] -> [f, "T/O filed", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] -> MapSet.member?(allow, x) end)
end

build_gst_cam_udl = fn layout_fn, analysis_key, turnover_field ->
  layout_fn.()
  |> Enum.map(fn
    ["return_period_from" = f, _, t] -> [f, "Month - Year (from)", t]
    ["return_period_to" = f, _, t] -> [f, "Month - Year (to)", t]
    [^analysis_key, _, ["assoc", t]] ->
      [analysis_key, "GST Turnover", ["assoc", gst_cam_analysis_udl.(t, turnover_field)]]

    _ ->
      nil
  end)
  |> Enum.reject(&is_nil/1)
end

gst_cam_configs = %{
  sole_proprietorship: %{
    layout: &DashWeb.SoleProprietorship.SoleProprietorshipGSTReturnLive.Utils.default_layout/0,
    analysis_key: "sole_proprietorship_gst_analysis",
    turnover_field: "turnover"
  },
  company: %{
    layout: &DashWeb.Company.CompanyGSTReturnLive.Utils.default_layout/0,
    analysis_key: "company_gst_analysis",
    turnover_field: "gross_sales"
  },
  partnership: %{
    layout: &DashWeb.PartnershipFirm.PartnershipFirmGSTReturnLive.Utils.default_layout/0,
    analysis_key: "partnership_firm_gst_analysis",
    turnover_field: "turnover"
  }
}

sole_proprietorship_gst_returns_udl =
  build_gst_cam_udl.(
    gst_cam_configs.sole_proprietorship.layout,
    gst_cam_configs.sole_proprietorship.analysis_key,
    gst_cam_configs.sole_proprietorship.turnover_field
  )

company_gst_returns_udl =
  build_gst_cam_udl.(
    gst_cam_configs.company.layout,
    gst_cam_configs.company.analysis_key,
    gst_cam_configs.company.turnover_field
  )

partnership_firm_gst_returns_udl =
  build_gst_cam_udl.(
    gst_cam_configs.partnership.layout,
    gst_cam_configs.partnership.analysis_key,
    gst_cam_configs.partnership.turnover_field
  )

sole_proprietorship_other_income_and_expenses_udl = DashWeb.SoleProprietorship.SoleProprietorshipOtherIncomeAndExpensesLive.Utils.default_layout()
  |> Enum.map(fn
         ["income_source" = f, _, t] -> [f, "Income Source", t]
         ["income_document_type" = f, _, t] -> [f, "Income Document Type", t]
       ["sole_proprietorship_business_expenses" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
          "expense_description_4", "monthly_expense_amount_4", "purchase_or_input_cost_per_month", "rental_cost_per_month", "fixed_business_expense_per_month", "total_business_expenses"
        ]
      end)
     ]
    ]
       ["sole_proprietorship_personal_expenses" = f, l, ["assoc", t]] -> [f, l,
    [ "assoc", t |> Enum.map(fn
        ["house_rent_per_month" = f, _, t] -> [f, "House Rent Per Month*", t]
        ["children_education_per_month" = f, _, t] -> [f, "Children Education Per Month*", t]
        ["medical_cost_per_month" = f, _, t] -> [f, "Medical Cost Per Month*", t]
        ["other_personal_expense_per_month" = f, _, t] -> [f, "Other Personal Expense Per Month*", t]
        ["total_personal_expense" = f, _, t] -> [f, "Total Personal Expenses", t]
        x -> x
     end)
     |> Enum.filter(fn [x | _] ->
       x not in ["total_personal_expense"]
     end)
    ]
    ]
         x -> x
      end)
  |> Enum.map(fn
    ["average_gross_receipts_per_month" = f, _, t] ->
      [f, "Average Gross Receipts Per Month (GRP-SEP)", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
      # average_gross_receipts_per_month kept - locked GRP-SEP input (x12 + Cash Sales Validated)
      x not in [
      "income_source", "net_monthly_income", "gross_profit_margin", "net_profit_margin", "average_gross_profit_per_month", "description", "credit_to_bank"
      ]
  end)

sole_proprietorship_balance_sheet_udl =
  build_bs_cam_udl.(
    &DashWeb.SoleProprietorship.SoleProprietorshipBalanceSheetLive.Utils.default_layout/0,
    %{
      equity: "sole_proprietorship_equity",
      current_liabilities: "sole_proprietorship_current_liabilities",
      non_current_liabilities: "sole_proprietorship_non_current_liabilities",
      non_current_asset: "sole_proprietorship_non_current_asset",
      current_asset: "sole_proprietorship_current_asset",
      reserves_field: "reserves_and_surplus",
      st_debt_field: "short_term_debt",
      lt_provisions_field: "long_term_proivisions",
      include_dta: true,
      include_oca: true
    }
  )

company_balance_sheet_udl =
  build_bs_cam_udl.(
    &DashWeb.Company.CompanyBalanceSheetLive.Utils.default_layout/0,
    %{
      equity: "company_equity",
      current_liabilities: "company_current_liabilities",
      non_current_liabilities: "company_non_current_liabilities",
      non_current_asset: "company_non_current_asset",
      current_asset: "company_current_asset",
      reserves_field: "other_reserves_excluding_provisions",
      st_debt_field: "short_term_debt",
      lt_provisions_field: "long_term_proivisions",
      include_dta: true,
      include_oca: true
    }
  )

partnership_firm_balance_sheet_udl =
  build_bs_cam_udl.(
    &DashWeb.PartnershipFirm.PartnershipFirmBalanceSheetLive.Utils.default_layout/0,
    %{
      equity: "partnership_firm_equity",
      current_liabilities: "partnership_firm_current_liabilities",
      non_current_liabilities: "partnership_firm_non_current_liabilities",
      non_current_asset: "partnership_firm_non_current_asset",
      current_asset: "partnership_firm_current_asset",
      reserves_field: "reserves_and_surplus",
      st_debt_field: "short_term_borrowings",
      lt_provisions_field: "long_term_provisions",
      include_dta: false,
      include_oca: false
    }
  )

sole_proprietorship_cash_flow_statement_udl = DashWeb.SoleProprietorship.SoleProprietorshipCashFlowStatementLive.Utils.default_layout()
  |> Enum.map(fn
         ["operating_cash_flow" = f, _, t] -> [f, "Operating Cash Flow", t]
         ["cash_flow_from_operations" = f, _, t] -> [f, "Cash Flow from Operations", t]
         ["cash_flow_from_investing" = f, _, t] -> [f, "Cash Flow from Investing", t]
         ["cash_flow_from_financing" = f, _, t] -> [f, "Cash Flow from Financing", t]
         ["net_change_in_cash" = f, _, t] -> [f, "Net Change in Cash", t]
         ["free_cash_flow" = f, _, t] -> [f, "Free Cash Flow", t]
         ["net_income" = f, _, t] -> [f, "Net Income", t]
         ["capital_expenditure" = f, _, t] -> [f, "Capital Expenditure", t]
         x -> x
      end)

sole_proprietorship_liabilities_udl = DashWeb.SoleProprietorship.SoleProprietorshipLiabilitiesLive.Utils.default_layout()
  |> Enum.map(fn
             ["name" = f, _, t] -> [f, "Name", t]
             ["type" = f, _, t] -> [f, "Type", t]
             ["value" = f, _, t] -> [f, "Value", t]
             x -> x
          end)
  |> Enum.filter(fn [x | _] ->
        x in ["name", "type", "value"]
  end)

sole_proprietorship_bank_accounts_udl = DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.Utils.default_layout()
|> Enum.map(fn
    ["account_number" = f, _, t] -> [f, "Account Number", t]
    ["account_type" = f, _, _t] -> [f, "Account Type", ["options", bank_account_type_options]]
    ["account_holder_name" = f, _, t] -> [f, "Account Holder Name", t]
    ["bank_name" = f, _, t] -> [f, "Bank Name", t]
    ["branch_name" = f, _, t] -> [f, "Branch Name", t]
    ["ifsc_code" = f, _, t] -> [f, "IFSC Code", t]
    ["account_age" = f, _, t] -> [f, "Vintage/Account Age (Months)", t]
    ["repayment_account" = f, _, t] -> [f, "Repayment Account", t]
    x -> x
    end)
    |> Enum.filter(fn [x | _] ->
      x not in [
      "cc_od_limit", "account_balance"
      ]
    end)
    |> then(fn layout ->
      inject_field = fn acc, key, label ->
        if Enum.any?(acc, fn [k | _] -> k == key end),
          do: acc,
          else: acc ++ [[key, label, []]]
      end

      layout
      |> then(&inject_field.(&1, "branch_name", "Branch Name"))
      |> then(&inject_field.(&1, "ifsc_code", "IFSC Code"))
    end)

company_bank_accounts_udl = DashWeb.Company.CompanyBankAccountLive.Utils.default_layout()
  |> Enum.map(fn
    ["account_number" = f, _, t] -> [f, "Account Number", t]
    ["account_type" = f, _, _t] -> [f, "Account Type", ["options", bank_account_type_options]]
    ["account_holder_name" = f, _, t] -> [f, "Account Holder Name", t]
    ["bank_name" = f, _, t] -> [f, "Bank Name", t]
    ["account_age" = f, _, t] -> [f, "Vintage/Account Age (Months)", t]
    ["repayment_account" = f, _, t] -> [f, "Repayment Account", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in ["cc_od_limit", "account_balance", "branch_name", "ifsc_code"]
  end)

partnership_firm_bank_accounts_udl = DashWeb.PartnershipFirm.PartnershipFirmBankAccountLive.Utils.default_layout()
  |> Enum.map(fn
    ["account_number" = f, _, t] -> [f, "Account Number", t]
    ["account_type" = f, _, _t] -> [f, "Account Type", ["options", bank_account_type_options]]
    ["account_holder_name" = f, _, t] -> [f, "Account Holder Name", t]
    ["bank_name" = f, _, t] -> [f, "Bank Name", t]
    ["account_age" = f, _, t] -> [f, "Vintage/Account Age (Months)", t]
    ["repayment_account" = f, _, t] -> [f, "Repayment Account", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in ["cc_od_limit", "account_balance", "branch_name", "ifsc_code"]
  end)

sole_proprietorship_office_address_udl = DashWeb.SoleProprietorship.SoleProprietorshipOfficeAddressLive.Utils.default_layout()
  |> Enum.map(fn
    ["state" = f, _, _t] -> [f, "State*", ["options", indian_state_options]]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in ["lat_long"]
  end)

company_office_address_udl = DashWeb.Company.CompanyOfficeAddressLive.Utils.default_layout()
  |> Enum.map(fn
    ["address_type" = f, _, _t] ->
      [f, "Address Type", ["options", ["Operating address", "Registered office", "Corporate office", "Factory", "Godown", "Resi-cum-office"]]]

    ["state" = f, _, _t] ->
      [f, "State*", ["options", indian_state_options]]

    x ->
      x
  end)
  |> Enum.filter(fn
    [x | _] -> x not in ["lat_long"]
    _ -> true
  end)

partnership_firm_business_info_office_address_udl =
  DashWeb.PartnershipFirm.PartnershipFirmOfficeAddressLive.Utils.default_layout()
  |> Enum.map(fn
    ["address_type" = f, _, _t] ->
      [f, "Address Type", ["options", ["Registered", "Office", "Factory", "Warehouse", "Branch", "Other"]]]

    ["state" = f, _, _t] ->
      [f, "State*", ["options", indian_state_options]]

    x ->
      x
  end)
  |> Enum.filter(fn
    [x | _] -> x not in ["lat_long"]
    _ -> true
  end)

sole_proprietorship_banking_analysis_udl = DashWeb.SoleProprietorship.SoleProprietorshipBankingAnalysisLive.Utils.default_layout()
  |> Enum.map(fn
    ["statement_from" = f, _, t] -> [f, "Statement From", t]
    ["statement_to" = f, _, t] -> [f, "Statement To", t]
    ["average_bank_balance" = f, _, t] -> [f, "Average Bank Balance (ABB)", t]
    ["last_transaction_date" = f, _, t] -> [f, "Last Transaction Date", t]
    ["sole_proprietorship_banking_debit" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
      ["loan_repayments_or_emis" = f, _, t] -> [f, "EMI Debits", t]
      ["total_debits" = f, _, t] -> [f, "Total Debits", t]
      x -> x
      end)
     ]
    ]
    ["sole_proprietorship_hygiene_check" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["no_of_emi_bounces" = f, _, t] -> [f, "No of EMI Bounces*", t]
         ["no_of_iw_cheque_returns" = f, _, t] -> [f, "No of IW Cheque Returns*", t]
         ["no_of_ow_cheque_returns" = f, _, t] -> [f, "No of OW Cheque Returns", t]
         x -> x
      end)
    ]
    ]
    ["sole_proprietorship_banking_credit" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["total_credits" = f, _, t] -> [f, "Total Credits", t]
         ["contra_credits" = f, _, t] -> [f, "Internal Transfers / Contra Credits", t]
         ["business_credits" = f, _, t] -> [f, "Business Credits", t]
         x -> x
      end)
    ]
    ]
    x -> x
    end)


sole_proprietorship_salary_udl = DashWeb.SoleProprietorship.SoleProprietorshipSalaryLive.Utils.default_layout()
|> Enum.map(fn
    ["net_salary" = f, _, t] -> [f, "Net Salary", t]
    ["credited_to_bank" = f, _, t] -> [f, "Credit to Bank", t]
    x -> x
    end)
  |> Enum.filter(fn [x | _] ->
    x not in ["gross_fixed_salary", "variable_salary"]
  end)

partnership_firm_udl = DashWeb.PartnershipFirm.PartnershipFirmLive.Utils.default_layout()
  |> Enum.map(fn
    x -> x
  end)
  |> Enum.filter(fn
    [x | _] -> x not in ["caste", "sub_caste", "religion", "caste_category"]
    _ -> true
  end)

partnership_firm_kyc_info_udl = DashWeb.PartnershipFirm.KycInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["document_type" = f, _, t] -> [f, "Document Type", ["options",
                  ["PAN", "Aadhar", "Passport", "Voter ID", "Driving License", "Photo", "Form 60", "Partnership Deed", "Firm PAN", "Letter of Partnership", "Registration Certificate", "Udyam", "GST", "Shop & Establishment", "MSME", "Trade License"]]]
    ["verification_status" = f, _, t] -> [f, "Verification Status", t]
    x -> x
  end)

partnership_firm_business_info_udl = DashWeb.PartnershipFirm.BusinessInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["business_name" = f, _, t] -> [f, "Business Name", t]
    ["office_type" = f, _, t] -> [f, "Office Type", ["options", ["Rented", "Own", "Leased"]]]
    ["years_in_business" = f, _, t] -> [f, "Business Vintage (Years)*", t]
    ["nature_of_business" = f, _, t] -> [f, "Nature of Business", t]
    x -> x
  end)

partnership_firm_banking_analysis_udl = DashWeb.PartnershipFirm.PartnershipFirmBankingAnalysisLive.Utils.default_layout()
  |> Enum.map(fn
    ["statement_from" = f, _, t] -> [f, "Statement From", t]
    ["statement_to" = f, _, t] -> [f, "Statement To", t]
    ["partnership_firm_banking_debits" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["total_debits" = f, _, t] -> [f, "Total Debits", t]
         x -> x
      end) ]
    ]
    ["partnership_firm_banking_credits" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["total_credits" = f, _, t] -> [f, "Total Credits", t]
         ["contra_credits" = f, _, t] -> [f, "Internal Transfers / Contra Credits", t]
         ["business_credits" = f, _, t] -> [f, "Business Credits", t]
         x -> x
      end) ]
    ]
    ["partnership_firm_hygiene_checks" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["no_of_emi_bounces" = f, _, t] -> [f, "No of EMI Bounces*", t]
         ["no_of_iw_cheque_returns" = f, _, t] -> [f, "No of IW Cheque Returns*", t]
         ["no_of_ow_cheque_returns" = f, _, t] -> [f, "No of OW Cheque Returns", t]
         x -> x
      end) ]
    ]
    x -> x
  end)

company_banking_analysis_udl = DashWeb.Company.CompanyBankingAnalysisLive.Utils.default_layout()
  |> Enum.map(fn
    ["statement_from" = f, _, t] -> [f, "Statement From", t]
    ["statement_to" = f, _, t] -> [f, "Statement To", t]
    ["average_bank_balance" = f, _, t] -> [f, "Average Bank Balance (ABB)", t]
    ["company_banking_debit" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["total_debits" = f, _, t] -> [f, "Total Debits", t]
         x -> x
      end) ]
    ]
    ["company_banking_credit" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["total_credits" = f, _, t] -> [f, "Total Credits", t]
         ["contra_credits" = f, _, t] -> [f, "Internal Transfers / Contra Credits", t]
         ["business_credits" = f, _, t] -> [f, "Business Credits", t]
         x -> x
      end) ]
    ]
    ["company_hygiene_check" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["no_of_emi_bounces" = f, _, t] -> [f, "No of EMI Bounces*", t]
         ["no_of_iw_cheque_returns" = f, _, t] -> [f, "No of IW Cheque Returns*", t]
         ["no_of_ow_cheque_returns" = f, _, t] -> [f, "No of OW Cheque Returns", t]
         x -> x
      end) ]
    ]
    x -> x
  end)

companies_udl = DashWeb.Company.CompanyLive.Utils.default_layout()
  |> Enum.map(fn
    ["name" = f, _, t]  -> [f,"Name", t]
    ["registration_date" = f, _, t]  -> [f,"Date of Incorporation", t]
    ["mobile_number" = f, _, t]  -> [f,"Mobile Number", t]
    x -> x
  end)
  |> Enum.reject(fn
    [field | _] when field in ["alternate_mobile_number"] -> true
    _ -> false
  end)

company_kyc_info_udl = DashWeb.Company.KycInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["document_type" = f, _, t] -> [f, "Document Type", ["options",
                  ["PAN", "Aadhar", "Passport", "Voter ID", "Driving License", "Photo", "Form 60", "MoA & AoA (certified)", "Certificate of Incorporation", "Commencement Certificate", "Board Resolution", "LLP Agreement", "Form 2", "Udyam", "GST", "Shop & Establishment", "MSME", "Trade License"]]]
    ["verification_status" = f, _, t] -> [f, "Verification Status", t]
    x -> x
  end)

ownership_info_udl = DashWeb.Company.OwnershipInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["name" = f, _, t]  -> [f,"Name", t]
    ["owner_type" = f, _, t]  -> [f,"Owner Type", t]
    ["share_in_profit" = f, _, t]  -> [f,"Share in Profit", t]
   ["address" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["address" = f, _, t] -> [f, "Address", t]
         ["pincode" = f, _, t] -> [f, "Pincode", t]
         ["city" = f, _, t] -> [f, "City", t]
         x -> x
      end) ]
    ]
    x -> x
  end)

partnership_firm_ownership_info_udl = DashWeb.Company.OwnershipInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["name" = f, _, t]  -> [f,"Name", t]
    ["owner_type" = f, _, _t]  -> [f,"Owner Type", ["options", [
      "Director",
      "Partner",
      "Minor partner",
      "Owner",
      "Founder",
      "Sleeping partner",
      "Working partner",
      "Only for profit partner"
    ]]]
    ["share_in_profit" = f, _, t]  -> [f,"Share in Profit", t]
   ["address" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["address" = f, _, t] -> [f, "Address", t]
         ["pincode" = f, _, t] -> [f, "Pincode", t]
         ["city" = f, _, t] -> [f, "City", t]
         x -> x
      end) ]
    ]
    x -> x
  end)


    # EPL/HF pattern: leave bare "udfd" alone so FormComponent expands Band D option UDFs
    # into real dropdowns. Do NOT replace with ["map", ...] - that becomes a blank text box.
    loan_requirement_udl =
      DashWeb.LoanRequirementLive.Utils.default_layout()
      |> Enum.map(fn
        ["applied_loan_amount" = f, _, t] -> [f, "Requested Loan Amount*", t]
        # Tenure lives on applied_loan_tenure (months) - LoanRequirement has no
        # tenure/tenure_type columns (those belong to sanction_details).
        ["applied_loan_tenure" = f, _, _t] ->
          [f, "Tenure (months)*", ["options", ["6", "9", "12", "15", "18", "21", "24", "30", "36"]]]
        ["applied_loan_interest" = f, _, t] -> [f, "ROI (%)*", t]
        ["end_use" = f, _, t] ->
          [
            f,
            "End Use",
            [
              "options",
              [
                "Working Capital",
                "Machinery Purchase",
                "Capex",
                "Business Expansion",
                "Inventory/Stock",
                "Other Revenue Generation"
              ]
            ]
          ]

        x ->
          x
      end)

sanction_details_udl = DashWeb.SanctionDetailsLive.Utils.default_layout()
|> Enum.map(fn
  ["loan_type" = a, _, _] -> [a, "Loan Type", ["options", ["BusinessLoan","PersonalLoan","VehicleLoan","MFILoan","PropertyLoan","GoldLoan"]]]
  ["tenure_type" = a, _, _] -> [a, "Loan Tenure Type", ["options", ["Monthly", "ByMonthly", "Quaterly", "HalfYearly", "Weekly", "BiWeekly", "Daily", "Days15", "Days10"]]]
  ["rate_of_interest" = a, _, t] -> [a, "Sanctioned ROI (%)", t]
  ["approved_by" = a, _, t] -> [a, "Approved By", t]
  ["repayment_instrument" = a, _, t] -> [a, "Repayment Instrument", t]
  ["approval_level" = a, _, _] ->
    [a, "Approval Level", ["options", ["L1 (AGM)", "L2 (Director <=₹20L)", "L3 (MD)"]]]
  x -> x
end)
|> Enum.filter(fn [x | _] ->
      x in [
        "loan_amount",
        "loan_type",
        "tenure_type",
        "tenure",
        "rate_of_interest",
        "repayment_instrument",
        "approved_by",
        "approval_level",
        "udfd",
        "attachments"
      ]
    end)

loan_application_fee_udl =  DashWeb.LoanApplicationFeeLive.Utils.default_layout()
  |> Enum.map( fn
    ["fee_type", l, _] -> ["fee_type", l, ["options", ["Processing", "Documentation & Client Visit Charges", "Vetting Charge (DST negative-profile carve-out)", "Insurance", "Stamp Duty"]]]
    x -> x
  end)


disbursal_details_udl = DashWeb.DisbursalDetailsLive.Utils.default_layout()
  |> Enum.map(fn
    ["disbursal_amount" = f, _, t] -> [f, "Disbursal Amount", t]
    x -> x
  end)

sole_proprietorship_kyc_info_udl =  DashWeb.SoleProprietorship.KycInfoLive.Utils.default_layout()
  |> Enum.map( fn
    [a = "document_type", _, t] -> [a, "Document Type", ["options", ["PAN", "Aadhar", "Passport", "Voter ID", "Driving License", "Photo", "Form 60", "Udyam", "Registration Certificate", "GST", "Shop & Establishment", "MSME", "Trade License", "Professional Qualification Certificate"]]]
    [a = "verification_status", _, t] -> [a, "Verification Status", t]
    x -> x
  end)
   |> Enum.filter(fn [x | _] ->
      x not in [
      "issued_by", "issuing_date", "last_renewal_date", "valid_till"
      ]
  end)

sole_proprietorship_dependent_info_udl = DashWeb.SoleProprietorship.DependentInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["relationship_with_borrower" = a, _, t] -> [a, "Relationship with Borrower", ["options", ["Self", "Spouse", "Father", "Mother", "Father-in-law", "Mother-in-law", "Son", "Daughter", "Daughter-in-law", "Brother", "Brother-in-law", "Sister", "Sister-in-law", "Grand Mother", "Grand Father"
    ]]]
    x -> x
  end)


# Create-application form layout - keep only intake fields; drop Priority / Assigned To FE / extras.
# Status options exclude Foreclose / foreclose.
application_udl =
  DashWeb.ProductApplicationLive.Utils.default_layout()
  |> Enum.map(fn
    ["lender_unique_id" = f, _, t] -> [f, "Lender Unique ID", t]
    ["primary_borrower" = f, _, t] -> [f, "Primary borrower", t]
    ["primary_borrower_phone_number" = f, _, t] -> [f, "Borrower Phone", t]
    ["branch_name" = f, _, t] -> [f, "Branch name", t]
    ["status" = f, _, _] ->
      [f, "Status", ["options", [
        "Login",
        "Pending App Review",
        "Live",
        "OnHold",
        "Reject",
        "Drop",
        "Customer Not Interested"
      ]]]
    x -> x
  end)
  |> Enum.filter(fn
    [x | _] when is_binary(x) ->
      x in [
        "lender_unique_id",
        "primary_borrower",
        "primary_borrower_phone_number",
        "branch_name",
        "status",
        "udfd",
        "attachments"
      ]
    _ -> true
  end)

query_udl =
    DashWeb.QueryLive.Utils.default_layout() ++
      [["notification_group", "Notification Group", ["options", ["ARDENT WG", "MNJL WG", "PARTNER WG"]]]]

udl = %{
  "sole_proprietorship_business_info" => sole_proprietorship_business_info_udl,
  "company_business_info" => company_business_info_udl,
  "sole_proprietorship_credit_info" => sole_proprietorship_credit_info_udl,
  "company_credit_info" => company_credit_info_udl,
  "partnership_firm_credit_info" => partnership_firm_credit_info_udl,
  "sole_proprietorships" => sole_proprietorship_udl,
  "companies" => companies_udl,
  "partnership_firms" => partnership_firm_udl,
  "sole_proprietorship_banking_analysis" => sole_proprietorship_banking_analysis_udl,
  "sole_proprietorship_existing_loans" => sole_proprietorship_existing_loans_udl,
  "company_existing_loans" => company_existing_loans_udl,
  "partnership_firm_existing_loans" => partnership_firm_existing_loans_udl,
  "sole_proprietorship_kyc_info" => sole_proprietorship_kyc_info_udl,
  "sole_proprietorship_verification_details" => sole_proprietorship_verification_details_udl,
  "company_verification_details" => company_verification_details_udl,
  "partnership_firm_verification_details" => partnership_firm_verification_details_udl,
  "sole_proprietorship_itr_and_financials" => sole_proprietorship_itr_and_financials_udl,
  "sole_proprietorship_bank_accounts" => sole_proprietorship_bank_accounts_udl,
  "company_bank_accounts" => company_bank_accounts_udl,
  "partnership_firm_bank_accounts" => partnership_firm_bank_accounts_udl,
  "sole_proprietorship_office_address" => sole_proprietorship_office_address_udl,
  "partnership_firm_banking_analysis" => partnership_firm_banking_analysis_udl,
  "company_banking_analysis" => company_banking_analysis_udl,
  "partnership_firm_business_info" => partnership_firm_business_info_udl,
  "partnership_firm_business_info_office_address" => partnership_firm_business_info_office_address_udl,
  "partnership_firm_kyc_info" => partnership_firm_kyc_info_udl,
  "sole_proprietorship_employment_info" => sole_proprietorship_employment_info_udl,
  "sole_proprietorship_gst_returns" => sole_proprietorship_gst_returns_udl,
  "company_gst_returns" => company_gst_returns_udl,
  "partnership_firm_gst_returns" => partnership_firm_gst_returns_udl,
  "sole_proprietorship_salary" => sole_proprietorship_salary_udl,
  "sole_proprietorship_profit_and_loss_accounts" => sole_proprietorship_profit_and_loss_accounts_udl,
  "sole_proprietorship_credits" => sole_proprietorship_credits_udl,
  "sole_proprietorship_debits" => sole_proprietorship_debits_udl,
  "company_profit_and_loss_accounts" => company_profit_and_loss_accounts_udl,
  "company_debits" => company_debits_udl,
  "partnership_firm_profit_and_loss_accounts" => partnership_firm_profit_and_loss_accounts_udl,
  "partnership_firm_credits" => partnership_firm_credits_udl,
  "partnership_firm_debits" => partnership_firm_debits_udl,
  "sole_proprietorship_balance_sheet" => sole_proprietorship_balance_sheet_udl,
  "company_balance_sheet" => company_balance_sheet_udl,
  "partnership_firm_balance_sheet" => partnership_firm_balance_sheet_udl,
  "sole_proprietorship_cash_flow_statement" => sole_proprietorship_cash_flow_statement_udl,
  "loan_requirement" => loan_requirement_udl,
  "application" => application_udl,
  "sole_proprietorship_other_income_and_expenses" => sole_proprietorship_other_income_and_expenses_udl,
  "company_kyc_info" => company_kyc_info_udl,
  "company_office_address" => company_office_address_udl,
  "ownership_info" => ownership_info_udl,
  "partnership_firm_ownership_info" => partnership_firm_ownership_info_udl,
  "sanction_details" => sanction_details_udl,
  "loan_application_fee" => loan_application_fee_udl,
  "sole_proprietorship_assets" => sole_proprietorship_assets_udl,
  "sole_proprietorship_liabilities" => sole_proprietorship_liabilities_udl,
  "sole_proprietorship_income_sources" => sole_proprietorship_income_sources_udl,
  "sole_proprietorship_banking_analysis_breakdown" => sole_proprietorship_banking_analysis_breakdown_udl,
  "sole_proprietorship_dependent_info" => sole_proprietorship_dependent_info_udl,
  "disbursal_details" => disbursal_details_udl,
  "query" => query_udl
}
