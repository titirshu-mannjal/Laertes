# DA Originator UDC.
# The supported UDF schema has no required-field/save-time UDV binding. O-T1 is
# mandatory, but completeness still needs a supported validation mechanism.
# PAN is captured here; the current UDF renderer has no field-masking option.
udf = %{
  "companies" => [
    %{"name" => "og_legal_name", "type" => "text", "label" => "F1 Entity / Legal name"},
    %{"name" => "og_cin", "type" => "text", "label" => "F1 Entity / CIN"},
    %{"name" => "og_incorporation_date", "type" => "date", "label" => "F1 Entity / Incorporation date"},
    %{"name" => "og_pan", "type" => "text", "label" => "F1 Entity / PAN"},
    %{"name" => "og_gstin", "type" => "text", "label" => "F1 Entity / GSTIN"},
    %{"name" => "og_rbi_cor_no", "type" => "text", "label" => "F1 Entity / RBI CoR number"},
    %{"name" => "og_rbi_cor_date", "type" => "date", "label" => "F1 Entity / RBI CoR date"},
    %{"name" => "og_nbfc_category", "type" => "options", "options" => ["ICC", "MFI", "HFC", "Other"], "label" => "F1 Entity / NBFC category"},
    %{"name" => "og_sbr_layer", "type" => "options", "options" => ["Base", "Middle"], "label" => "F1 Entity / SBR layer"},
    %{"name" => "og_lending_start_year", "type" => "number", "label" => "F1 Entity / Lending start year"},
    %{"name" => "og_cic_member", "type" => "options", "options" => ["Y", "N"], "label" => "F1 Entity / CIC member"},
    %{"name" => "og_rating", "type" => "options", "options" => ["AAA", "AA+", "AA", "AA-", "A+", "A", "A-", "BBB+", "BBB", "BBB-", "BB+", "BB", "BB-", "B+", "B", "B-", "CCC+", "CCC", "CCC-", "CC", "C", "D", "Unrated"], "label" => "F1 Entity / External rating"},
    %{"name" => "og_rating_agency", "type" => "text", "label" => "F1 Entity / Rating agency"},
    %{"name" => "og_rating_date", "type" => "date", "label" => "F1 Entity / Rating date"},
    %{"name" => "og_auditor", "type" => "text", "label" => "F1 Entity / Auditor"},
    %{"name" => "og_audit_opinion", "type" => "options", "options" => ["Unqualified", "Qualified", "Adverse"], "label" => "F1 Entity / Audit opinion"},

    %{"name" => "og_promoter_name", "type" => "text", "label" => "F2 Ownership / Promoter name"},
    %{"name" => "og_promoter_holding_pct", "type" => "number", "label" => "F2 Ownership / Promoter holding (%)"},
    %{"name" => "og_institutional_investor", "type" => "options", "options" => ["Y", "N"], "label" => "F2 Ownership / Institutional investor"},
    %{"name" => "og_directors_count", "type" => "number", "label" => "F2 Ownership / Directors count"},
    %{"name" => "og_independent_directors", "type" => "number", "label" => "F2 Ownership / Independent directors"},
    %{"name" => "og_ceo_years", "type" => "number", "label" => "F2 Ownership / CEO years in role"},
    %{"name" => "og_director_adverse", "type" => "options", "options" => ["Y", "N"], "label" => "F2 Ownership / Adverse director finding"},

    %{"name" => "og_products", "type" => "options", "options" => ["Microfinance", "MSME", "Affordable Housing", "Vehicle Finance", "Consumer Finance", "Other"], "many" => true, "label" => "F3 Business / Products"},
    %{"name" => "og_primary_product", "type" => "options", "options" => ["Microfinance", "MSME", "Affordable Housing", "Vehicle Finance", "Consumer Finance", "Other"], "label" => "F3 Business / Primary product"},
    %{"name" => "og_states", "type" => "text", "label" => "F3 Business / States of operation"},
    %{"name" => "og_states_count", "type" => "number", "label" => "F3 Business / States count"},
    %{"name" => "og_branches", "type" => "number", "label" => "F3 Business / Branches"},
    %{"name" => "og_employees", "type" => "number", "label" => "F3 Business / Employees"},
    %{"name" => "og_active_borrowers", "type" => "number", "label" => "F3 Business / Active borrowers"},
    %{"name" => "og_avg_ticket_inr", "type" => "number", "label" => "F3 Business / Average ticket (₹)"},

    %{"name" => "og_fy_end_fy1", "type" => "date", "label" => "F4 Financials / FY1 end (latest)"},
    %{"name" => "og_fy_end_fy2", "type" => "date", "label" => "F4 Financials / FY2 end"},
    %{"name" => "og_fy_end_fy3", "type" => "date", "label" => "F4 Financials / FY3 end"},
    %{"name" => "og_total_income_fy1", "type" => "number", "label" => "F4 Financials / Total income FY1 (₹ Cr)"},
    %{"name" => "og_total_income_fy2", "type" => "number", "label" => "F4 Financials / Total income FY2 (₹ Cr)"},
    %{"name" => "og_total_income_fy3", "type" => "number", "label" => "F4 Financials / Total income FY3 (₹ Cr)"},
    %{"name" => "og_pat_fy1", "type" => "number", "label" => "F4 Financials / PAT FY1 (₹ Cr)"},
    %{"name" => "og_pat_fy2", "type" => "number", "label" => "F4 Financials / PAT FY2 (₹ Cr)"},
    %{"name" => "og_pat_fy3", "type" => "number", "label" => "F4 Financials / PAT FY3 (₹ Cr)"},
    %{"name" => "og_net_worth_fy1", "type" => "number", "label" => "F4 Financials / Net worth FY1 (₹ Cr)"},
    %{"name" => "og_net_worth_fy2", "type" => "number", "label" => "F4 Financials / Net worth FY2 (₹ Cr)"},
    %{"name" => "og_net_worth_fy3", "type" => "number", "label" => "F4 Financials / Net worth FY3 (₹ Cr)"},
    %{"name" => "og_nof_fy1", "type" => "number", "label" => "F4 Financials / Net owned fund FY1 (₹ Cr)"},
    %{"name" => "og_total_borrowings_fy1", "type" => "number", "label" => "F4 Financials / Total borrowings FY1 (₹ Cr)"},
    %{"name" => "og_total_borrowings_fy2", "type" => "number", "label" => "F4 Financials / Total borrowings FY2 (₹ Cr)"},
    %{"name" => "og_total_borrowings_fy3", "type" => "number", "label" => "F4 Financials / Total borrowings FY3 (₹ Cr)"},
    %{"name" => "og_total_assets_fy1", "type" => "number", "label" => "F4 Financials / Total assets FY1 (₹ Cr)"},
    %{"name" => "og_total_assets_fy2", "type" => "number", "label" => "F4 Financials / Total assets FY2 (₹ Cr)"},
    %{"name" => "og_total_assets_fy3", "type" => "number", "label" => "F4 Financials / Total assets FY3 (₹ Cr)"},
    %{"name" => "og_aum_own_fy1", "type" => "number", "label" => "F4 Financials / Own AUM FY1 (₹ Cr)"},
    %{"name" => "og_aum_managed_fy1", "type" => "number", "label" => "F4 Financials / Managed AUM FY1 (₹ Cr)"},

    %{"name" => "og_crar_pct", "type" => "number", "label" => "F5 Capital / CRAR (%)"},
    %{"name" => "og_tier1_pct", "type" => "number", "label" => "F5 Capital / Tier 1 capital (%)"},
    %{"name" => "og_capital_as_of", "type" => "date", "label" => "F5 Capital / As of date"},

    %{"name" => "og_gnpa_fy1_pct", "type" => "number", "label" => "F6 Asset quality / GNPA FY1 (%) — mandatory for R11"},
    %{"name" => "og_gnpa_fy2_pct", "type" => "number", "label" => "F6 Asset quality / GNPA FY2 (%)"},
    %{"name" => "og_nnpa_fy1_pct", "type" => "number", "label" => "F6 Asset quality / NNPA FY1 (%)"},
    %{"name" => "og_nnpa_fy2_pct", "type" => "number", "label" => "F6 Asset quality / NNPA FY2 (%)"},
    %{"name" => "og_par30_fy1_pct", "type" => "number", "label" => "F6 Asset quality / PAR30 FY1 (%)"},
    %{"name" => "og_par30_fy2_pct", "type" => "number", "label" => "F6 Asset quality / PAR30 FY2 (%)"},
    %{"name" => "og_par90_fy1_pct", "type" => "number", "label" => "F6 Asset quality / PAR90 FY1 (%) — optional for R11"},
    %{"name" => "og_par90_fy2_pct", "type" => "number", "label" => "F6 Asset quality / PAR90 FY2 (%)"},
    %{"name" => "og_writeoff_pct", "type" => "number", "label" => "F6 Asset quality / Write-off (%)"},
    %{"name" => "og_restructured_pct", "type" => "number", "label" => "F6 Asset quality / Restructured (%)"},

    %{"name" => "og_ce_latest_pct", "type" => "number", "label" => "F7 Collections / Latest collection efficiency (%)"},
    %{"name" => "og_ce_3m_avg_pct", "type" => "number", "label" => "F7 Collections / 3-month average collection efficiency (%)"},
    %{"name" => "og_ce_12m_avg_pct", "type" => "number", "label" => "F7 Collections / 12-month average collection efficiency (%)"},

    %{"name" => "og_top_state_share_pct", "type" => "number", "label" => "F8 Concentration / Top-state share of AUM (%)"},
    %{"name" => "og_top_district_share_pct", "type" => "number", "label" => "F8 Concentration / Top-district share of AUM (%)"},
    %{"name" => "og_top25_share_pct", "type" => "number", "label" => "F8 Concentration / Top-25 exposure share (%)"},
    %{"name" => "og_unsecured_share_pct", "type" => "number", "label" => "F8 Concentration / Unsecured share (%)"},
    %{"name" => "og_managed_share_pct", "type" => "number", "label" => "F8 Concentration / Managed AUM share (%)"},

    %{"name" => "og_lender_count", "type" => "number", "label" => "F9 Funding / Lender count"},
    %{"name" => "og_top_lender_share_pct", "type" => "number", "label" => "F9 Funding / Top lender share (%)"},
    %{"name" => "og_oldest_lender_years", "type" => "number", "label" => "F9 Funding / Oldest lender relationship (years)"},
    %{"name" => "og_default_12m", "type" => "options", "options" => ["Y", "N"], "label" => "F9 Funding / Default or SMA in last 12 months"},
    %{"name" => "og_covenant_breach", "type" => "options", "options" => ["Y", "N"], "label" => "F9 Funding / Covenant breach"},
    %{"name" => "og_alm_1y_gap_positive", "type" => "options", "options" => ["Y", "N"], "label" => "F9 Funding / Positive 1-year ALM gap"},
    %{"name" => "og_liquid_assets_cr", "type" => "number", "label" => "F9 Funding / Liquid assets (₹ Cr)"},

    %{"name" => "og_f1_source", "type" => "options", "options" => ["Halo", "Manual"], "label" => "F1 Entity / Data source"},
    %{"name" => "og_f1_as_of", "type" => "date", "label" => "F1 Entity / Data as of"},
    %{"name" => "og_f2_source", "type" => "options", "options" => ["Halo", "Manual"], "label" => "F2 Ownership / Data source"},
    %{"name" => "og_f2_as_of", "type" => "date", "label" => "F2 Ownership / Data as of"},
    %{"name" => "og_f3_source", "type" => "options", "options" => ["Halo", "Manual"], "label" => "F3 Business / Data source"},
    %{"name" => "og_f3_as_of", "type" => "date", "label" => "F3 Business / Data as of"},
    %{"name" => "og_f4_source", "type" => "options", "options" => ["Halo", "Manual"], "label" => "F4 Financials / Data source"},
    %{"name" => "og_f4_as_of", "type" => "date", "label" => "F4 Financials / Data as of"},
    %{"name" => "og_f5_source", "type" => "options", "options" => ["Halo", "Manual"], "label" => "F5 Capital / Data source"},
    %{"name" => "og_f5_as_of", "type" => "date", "label" => "F5 Capital / Data as of"},
    %{"name" => "og_f6_source", "type" => "options", "options" => ["Halo", "Manual"], "label" => "F6 Asset quality / Data source"},
    %{"name" => "og_f6_as_of", "type" => "date", "label" => "F6 Asset quality / Data as of"},
    %{"name" => "og_f7_source", "type" => "options", "options" => ["Halo", "Manual"], "label" => "F7 Collections / Data source"},
    %{"name" => "og_f7_as_of", "type" => "date", "label" => "F7 Collections / Data as of"},
    %{"name" => "og_f8_source", "type" => "options", "options" => ["Halo", "Manual"], "label" => "F8 Concentration / Data source"},
    %{"name" => "og_f8_as_of", "type" => "date", "label" => "F8 Concentration / Data as of"},
    %{"name" => "og_f9_source", "type" => "options", "options" => ["Halo", "Manual"], "label" => "F9 Funding / Data source"},
    %{"name" => "og_f9_as_of", "type" => "date", "label" => "F9 Funding / Data as of"},
    %{"name" => "og_f10_source", "type" => "options", "options" => ["Halo", "Manual"], "label" => "F10 Documents / Data source"},
    %{"name" => "og_f10_as_of", "type" => "date", "label" => "F10 Documents / Data as of"},
    %{"name" => "og_data_verified", "type" => "boolean", "label" => "Data verified against documents"}
  ]
}

uds = %{}

application_udl =
  DashWeb.ProductApplicationLive.Utils.default_layout()
  |> Enum.reject(fn [field | _] -> field == "udfd" end)
companies_udl = DashWeb.Company.CompanyLive.Utils.default_layout()

udl = %{
  "application" => application_udl ++ [
    ["attachments", "Audited Financial Statements FY1", "files"],
    ["attachments", "Audited Financial Statements FY2", "files"],
    ["attachments", "Audited Financial Statements FY3", "files"],
    ["attachments", "Certificate of Incorporation", "files"],
    ["attachments", "RBI Certificate of Registration", "files"],
    ["attachments", "Company PAN", "files"],
    ["attachments", "AoA and MoA", "files"],
    ["attachments", "Shareholding Pattern", "files"],
    ["attachments", "Directors KYC", "files"],
    ["attachments", "KYC and AML Policy", "files"],
    ["attachments", "NBFC Data Template MIS", "files"],
    ["attachments", "Optional supporting documents", "files"]
  ],
  "companies" => companies_udl
}

originator_capture_action_ast = quote do
  fn application, _user ->
    application_id = Map.get(application, :id) || Map.get(application, "id")
    companies = Map.get(application, :companies) || Map.get(application, "companies") || []

    company_table = [
      "table_form",
      %{
        title: "Originator company",
        records: companies,
        row_id: :id,
        columns: [
          %{label: "Legal name", field: :name},
          %{label: "Date of incorporation", field: :registration_date}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.Company.CompanyLive.FormComponent,
            inner_id: "originator-company-" <> to_string(application_id || :new),
            layout_key: "companies",
            module_assigns: %{application_id: application_id}
          ],
          on_new: fn _context ->
            %{action: :new, module_assigns: %{application_id: application_id}}
          end,
          on_edit: fn company, _context ->
            %{action: :edit, module_assigns: %{application_id: application_id, company: company}}
          end
        }
      }
    ]

    [["originator_company_form", ["text", "Originator company details"], company_table]]
  end
end

originator_capture_action =
  originator_capture_action_ast
  |> Macro.to_string()
  |> Base.encode64()

oa1_review_action_ast = quote do
  fn _application, _user ->
    [[
      "oa1_scorecard",
      ["text", "Review OA1 Base Validation"],
      ["text", "Open Automated checks to review the OA1 rule scorecard and its pass, warning, and fail results."]
    ]]
  end
end

oa1_review_action = oa1_review_action_ast |> Macro.to_string() |> Base.encode64()

stages = [
  ["Application Creation", []],
  ["Data Capture", [[
    1,
    "o_t1_capture_originator_data**",
    "O-T1 Originator data capture",
    "Review Halo proposals, create or update the originator company record for F1-F9, upload the required F10 documents on the application, and tick Data verified against documents.",
    "data_capture",
    ["maker:role:Originator Data Maker"],
    [["Open originator form", originator_capture_action]],
    []
  ]]],
  ["Base Validation", [[
    1,
    "o_t2_review_oa1_scorecard**",
    "O-T2 Review OA1 scorecard",
    "Review the OA1 rule scorecard under Automated checks and complete the validation task.",
    "assessment",
    ["maker:role:Originator Data Maker"],
    [["Review OA1 scorecard", oa1_review_action]],
    []
  ]]]
]
