# ACPL UBL - Maker Role
# Upload this file as EXACTLY `ubl_maker.exs` (not "ubl_maker (1).exs").
# Dash uses the filename (minus .exs) as the product role name.
# UDC tasks expect maker:role:ubl_maker — a mismatched filename creates a
# different role and ubl_maker will look empty / "not showing".

ubl_maker_role = %{
  "actions" => [
    "Create Application",
    "Application Creation",
    "Data Validation",
    "Credit Decisioning",
    "Sanction Docs & Hand-off",
    "Post-Disbursal and PDD",
    "audit_logs_download",
    "Esign - Download File",
    "Esign - Initiate Contract",
    "Esign - Remind Signer",
    "Esign - Remove Signer",
    "Esign - Refresh Status",
    "Esign - Cancel Contract",
    "Esign - Keep Contract",
    "Esign - Start New Contract",
    "Export LSA_Migration_Template.xlsx",
    "Export Key Facts Statement.docx",
    "Export PD Checklist_Ardent.docx",
    "Export House Visit Report.docx",
    "Export Business Visit Report.docx",
    "Export ACPL Welcome Letter.docx",
    "Export cam.xlsx",
    "Export Summary_export.xlsx",
    "Export Query.xlsx",
    "Export Sanction Letter New.docx",
    "Export SoleProp_Export_Template.xlsx",
    "Export Companies_export_template.xlsx",
    "Export Partnership_Export_Template.xlsx",
    "Export E-Nach_Template.xlsx",
    "Export Loan Aggrement letter.docx",
    "Export Book2.xlsx",
    # Gates the "Export Full Application" button on pdd_tracking** (UBL_udc.exs).
    "Export Full Application",
    # Per-file gates for templates inside that zip (Export Templates + AllCloud LMS).
    "Export Bank_Upload.xlsx",
    "Export BL_Asset.xlsx",
    "Export BL_FinanceUpload.xlsx",
    "Export Branch_upload.xlsx",
    "Export Centre_Upload.xlsx",
    "Export Contact_Reference.xlsx",
    "Export 1.Customer upload.xlsx",
    "Export Disbursement.xlsx",
    "Export Finance_Payments_EMI.xlsx",
    "Export NACHRegistrationUpload.xlsx",
    "Export Vas_Paymts_New.xlsx",
    "Export Vas_upload.xlsx",
    "BSA - Start Analysis",
    "BSA - Check Status",
    "BSA - Download Report",
    "BSA - Edit Report",
    "BSA - Reject Report",
    "BSA - Retry Analysis",
    "TASK_MANAGER"
  ],
  "summary" => ["read"],
  "application" => [
    ["overview", "write"],
    ["loan_requirement", "write"],
    [
      "borrowers",
      "write",
      [
        ["kyc_info", "write"],
        ["borrower_verifications", "write"],
        ["employment_info", "write"],
        ["business_info", "write", [["business_info_docs", "write"]]],
        ["credit_info", "write", [["existing_loans", "write"]]],
        [
          "financial_info",
          "write",
          [
            ["rent_agreements", "write"],
            ["salary_slips", "write"],
            ["agri_lands", "write"],
            ["bank_statements", "write"],
            ["audited_financials", "write"],
            ["expenses", "write"],
            ["form16s", "write"],
            ["gst_purchase_bills", "write"],
            ["gstr3bs", "write"],
            ["itr", "write"],
            ["unaudited_financials", "write"],
            ["other_declared_incomes", "write"],
            ["kaccha_purchase_billbooks", "write"],
            ["kaccha_sales_billbooks", "write"],
            ["cattle_info", "write", [["milk_sale_info", "write"]]]
          ]
        ]
      ]
    ],
    ["sole_proprietorships", "write", [
      ["sole_proprietorship_kyc_info", "write"],
      ["sole_proprietorship_dependent_info", "write"],
      ["sole_proprietorship_business_info", "write", [["sole_proprietorship_office_address", "write"]]],
      ["sole_proprietorship_employment_info", "write"],
      ["sole_proprietorship_credit_info", "write", [["sole_proprietorship_existing_loans", "write"]]],
      ["sole_proprietorship_verification_details", "write"],
      ["sole_proprietorship_financial_info", "write", [
        ["sole_proprietorship_salary", "write"],
        ["sole_proprietorship_itr_and_financials", "write", [
          ["sole_proprietorship_itr", "write"],
          ["sole_proprietorship_profit_and_loss_accounts", "write", [
            ["sole_proprietorship_debits", "write"],
            ["sole_proprietorship_credits", "write"]
          ]],
          ["sole_proprietorship_balance_sheet", "write"],
          ["sole_proprietorship_cash_flow_statement", "write"],
          ["sole_proprietorship_income_sources", "write"],
          ["sole_proprietorship_liabilities", "write"],
          ["sole_proprietorship_assets", "write"]
        ]],
        ["sole_proprietorship_bank_accounts", "write", [
          ["sole_proprietorship_banking_analysis", "write", [
            ["sole_proprietorship_banking_credits", "write"],
            ["sole_proprietorship_banking_debits", "write"],
            ["sole_proprietorship_hygiene_checks", "write"],
            ["sole_proprietorship_banking_analysis_breakdown", "write"],
            ["sole_proprietorship_banking_analysis_breakdowns", "write", [
              ["sole_proprietorship_banking_analysis_breakdown_debit", "write"],
              ["sole_proprietorship_banking_analysis_breakdown_credit", "write"],
              ["sole_proprietorship_banking_analysis_breakdown_hygiene_check", "write"]
            ]]
          ]]
        ]],
        ["sole_proprietorship_gst", "write", [
          ["sole_proprietorship_gst_returns", "write", [
            ["sole_proprietorship_gst_analysis", "write"]
          ]]
        ]],
        ["sole_proprietorship_other_income_and_expenses", "write", [
          ["sole_proprietorship_business_expenses", "write"],
          ["sole_proprietorship_personal_expenses", "write"]
        ]]
      ]]
    ]],
    ["companies", "write", [
      ["ownership_info", "write"],
      ["company_kyc_info", "write"],
      ["company_business_info", "write", [["company_office_address", "write"]]],
      ["company_credit_info", "write", [["company_existing_loans", "write"]]],
      ["company_verification_details", "write"],
      ["company_financial_info", "write", [
        ["company_itr_and_financials", "write", [
          ["company_itr", "write"],
          ["company_profit_and_loss_accounts", "write", [["company_debits", "write"], ["company_credits", "write"]]],
          ["company_balance_sheet", "write"],
          ["company_assets", "write"],
          ["company_liabilities", "write"]
        ]],
        ["company_bank_accounts", "write", [
          ["company_banking_analysis", "write", [
            ["company_banking_credits", "write"],
            ["company_banking_debits", "write"],
            ["company_hygiene_checks", "write"],
            ["company_banking_analysis_breakdown", "write"],
            ["company_banking_analysis_breakdowns", "write", [
              ["company_banking_analysis_breakdown_debit", "write"],
              ["company_banking_analysis_breakdown_credit", "write"],
              ["company_banking_analysis_breakdown_hygiene_check", "write"]
            ]]
          ]]
        ]],
        ["company_gst", "write", [["company_gst_returns", "write", [["company_gst_analysis", "write"]]]]]
      ]]
    ]],
    ["partnership_firms", "write", [
      ["partnership_firm_ownership_info", "write"],
      ["partnership_firm_kyc_info", "write"],
      ["partnership_firm_business_info", "write", [["partnership_firm_business_info_office_address", "write"]]],
      ["partnership_firm_credit_info", "write", [["partnership_firm_existing_loans", "write"]]],
      ["partnership_firm_verification_details", "write"],
      ["partnership_firm_financial_info", "write", [
        ["partnership_firm_other_income_and_expenses", "write", [["partnership_firm_business_expenses", "write"]]],
        ["partnership_firm_itr_and_financials", "write", [
          ["partnership_firm_profit_and_loss_accounts", "write", [
            ["partnership_firm_credits", "write"],
            ["partnership_firm_debits", "write"]
          ]],
          ["partnership_firm_balance_sheet", "write", [
            ["partnership_firm_equity", "write"],
            ["partnership_firm_non_current_liabilities", "write"],
            ["partnership_firm_current_liabilities", "write"],
            ["partnership_firm_non_current_assets", "write"],
            ["partnership_firm_current_assets", "write"]
          ]]
        ]],
        ["partnership_firm_bank_accounts", "write", [["partnership_firm_banking_analysis", "write", [["partnership_firm_banking_analysis_breakdowns", "write", [["partnership_firm_banking_analysis_breakdown_debit", "write"], ["partnership_firm_banking_analysis_breakdown_credit", "write"], ["partnership_firm_banking_analysis_breakdown_hygiene_check", "write"]]]]]]],
        ["partnership_firm_gst", "write", [["partnership_firm_gst_returns", "write", [[["partnership_firm_gst_analysis", "write"]]]]]]
      ]]
    ]],
    ["property_info", "write", [
      ["borrower_property_shares", "write"]
    ]],
    ["vehicle_info", "write"],
    ["sanction_details", "write", [["sanction_letter_fees", "write"]]],
    ["loan_application_fee", "write"],
    ["disbursal_details", "write"],
    ["deviations", "write"],
    ["tasks", "write", [
      ["data_capture", "write"],
      ["documentation", "write"],
      ["assessment", "write"],
      ["validation", "write"],
      ["processing", "write"],
      ["approval", "write"],
      ["verification", "write"],
      ["generation", "write"]
    ]]
  ]
}

permissions = %{
  "Application Creation" => ubl_maker_role,
  "Data Validation" => ubl_maker_role,
  "Credit Decisioning" => ubl_maker_role,
  "Sanction Docs & Hand-off" => ubl_maker_role,
  "Post-Disbursal and PDD" => ubl_maker_role
}
