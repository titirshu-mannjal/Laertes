
# This provides a basic role with full access for initial testing

# Task Manager Role - Full access to all tasks and application functions
task_manager_role = %{
  "actions" => [
    "Application Creation",
    "Create Application",
    "CAM Creation",
    "Lender Credit Review and Approval",
    "Document Generation",
    "Final Approval and LSA Validation",
    "Disbursement",
    "audit_logs_download",
    "Copy Application",
    "Export LSA.xlsx",
    "Export DataTemplate.xlsx",
    "Export Dash_Loan_Document.docx",
    "Export LSA_Migration_Template.xlsx",
    "Export Application Form.docx",
    "Export Insurance_Template.xlsx",
    "Export Loan Docs.docx",
    "Export E-Nach_Template.xlsx",
    "Export Lender CAM.xlsm",
    "Export export_application.exs",
    "Esign - Download File", "Esign - Initiate Contract", "Esign - Remind Signer",
    "Esign - Remove Signer", "Esign - Refresh Status", "Esign - Cancel Contract",
    "Esign - Keep Contract", "Esign - Start New Contract",
    "SAMFIN CRIF - Edit", "SAMFIN CRIF - Download Report",
    "Full Application Export",
    "TASK_MANAGER"
  ],
  "summary" => ["read"],
  "application" => [
    ["overview", "write"],
    ["loan_requirement", "write"],
    ["loan_application_fee", "write"],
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
    ["companies", "write", [
      ["ownership_info", "write"],
      ["company_kyc_info", "write"],
      ["company_business_info", "write", [
        ["company_office_address", "write"]
      ]],
      ["company_credit_info", "write", [
        ["company_existing_loans", "write"]
      ]],
      ["company_verification_details", "write"],
      ["company_financial_info", "write", [
        ["company_itr_and_financials", "write", [
          ["company_itr", "write"],
          ["company_profit_and_loss_accounts", "write", [
            ["company_debits", "write"],
            ["company_credits", "write"]
          ]],
          ["company_balance_sheet", "write"],
        ]],
        ["company_bank_accounts", "write", [
          ["company_banking_analysis", "write", [
            ["company_banking_credits", "write"],
            ["company_banking_debits", "write"],
            ["company_hygiene_checks", "write"],
            ["company_banking_analysis_breakdowns", "write", [
              ["company_banking_analysis_breakdown_debit", "write"],
              ["company_banking_analysis_breakdown_credit", "write"],
              ["company_banking_analysis_breakdown_hygiene_check", "write"]
            ]]
          ]]
        ]],
        ["company_gst", "write", [
          ["company_gst_returns", "write",[
            ["company_gst_analysis", "write"]
          ]],
        ]]
      ]],
    ]],
    [
      "partnership_firms",
      "write",
      [
        ["partnership_firm_ownership_info", "write"],
        ["partnership_firm_kyc_info", "write"],
        [
          "partnership_firm_business_info",
          "write",
          [
            ["partnership_firm_business_info_office_address", "write"]
          ]
        ],
        [
          "partnership_firm_credit_info",
          "write",
          [
            ["partnership_firm_existing_loans", "write"]
          ]
        ],
        ["partnership_firm_verification_details", "write"],
        [
          "partnership_firm_financial_info",
          "write",
          [
            [
              "partnership_firm_other_income_and_expenses",
              "write",
              [
                ["partnership_firm_business_expenses", "write"]
              ]
            ],
            [
              "partnership_firm_itr_and_financials",
              "write",
              [
                [
                  "partnership_firm_profit_and_loss_accounts",
                  "write",
                  [
                    ["partnership_firm_credits", "write"],
                    ["partnership_firm_debits", "write"]
                  ]
                ]
              ],
              [
                "partnership_firm_balance_sheet",
                "write",
                [
                  ["partnership_firm_equity", "write"],
                  ["partnership_firm_non_current_liabilities", "write"],
                  ["partnership_firm_current_liabilities", "write"],
                  ["partnership_firm_non_current_assets", "write"],
                  ["partnership_firm_current_assets", "write"]
                ]
              ]
            ],
            [
              "partnership_firm_bank_accounts",
              "write",
              [
                ["partnership_firm_banking_analysis", "write", [
                  ["partnership_firm_banking_analysis_breakdowns", "write", [
                    ["partnership_firm_banking_analysis_breakdown_debit", "write"],
                    ["partnership_firm_banking_analysis_breakdown_credit", "write"],
                    ["partnership_firm_banking_analysis_breakdown_hygiene_check", "write"]
                  ]]
                ]]
              ]
            ],
            [
              "partnership_firm_gst",
              "write",
              [
                [
                  "partnership_firm_gst_returns",
                  "write",
                  [["partnership_firm_gst_analysis", "write"]]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      "sole_proprietorships",
      "write",
      [
        ["sole_proprietorship_kyc_info", "write"],
        ["sole_proprietorship_dependent_info", "write"],
        ["sole_proprietorship_business_info", "write", [
          ["sole_proprietorship_office_address", "write"]
        ]],
        ["sole_proprietorship_employment_info", "write"],
        [
          "sole_proprietorship_credit_info",
          "write",
          [
            ["sole_proprietorship_existing_loans", "write"]
          ]
        ],
        ["sole_proprietorship_verification_details", "write"],
        [
          "sole_proprietorship_financial_info",
          "write",
          [
            ["sole_proprietorship_salary", "write"],
            [
              "sole_proprietorship_itr_and_financials",
              "write",
              [
                ["sole_proprietorship_itr", "write"],
                [
                  "sole_proprietorship_profit_and_loss_accounts",
                  "write",
                  [
                    ["sole_proprietorship_debits", "write"],
                    ["sole_proprietorship_credits", "write"]
                  ]
                ],
                ["sole_proprietorship_balance_sheet", "write"],
                ["sole_proprietorship_cash_flow_statement", "write"],
                ["sole_proprietorship_income_sources", "write"],
                ["sole_proprietorship_liabilities", "write"],
                ["sole_proprietorship_assets", "write"]
              ],
            ],
            [
              "sole_proprietorship_bank_accounts",
              "write",
              [
                [
                  "sole_proprietorship_banking_analysis",
                  "write",
                  [
                    ["sole_proprietorship_banking_credits", "write"],
                    ["sole_proprietorship_banking_debits", "write"],
                    ["sole_proprietorship_hygiene_checks", "write"],
                    ["sole_proprietorship_banking_analysis_breakdowns", "write", [
                      ["sole_proprietorship_banking_analysis_breakdown_debit", "write"],
                      ["sole_proprietorship_banking_analysis_breakdown_credit", "write"],
                      ["sole_proprietorship_banking_analysis_breakdown_hygiene_check", "write"]
                    ]]
                  ]
                ]
              ]
            ],
            [
              "sole_proprietorship_gst",
              "write",
              [
                [
                  "sole_proprietorship_gst_returns",
                  "write",
                  [
                    ["sole_proprietorship_gst_analysis", "write"]
                  ]
                ]
              ]
            ],
            [
              "sole_proprietorship_other_income_and_expenses",
              "write",
              [
                ["sole_proprietorship_business_expenses", "write"],
                ["sole_proprietorship_personal_expenses", "write"]
              ]
            ]
          ]
        ]
      ]
    ],
    ["property_info", "write", [
      ["borrower_property_shares", "write"]
    ]],
    ["vehicle_info", "write"],
    [
      "sanction_details",
      "write",
      [
        ["sanction_letter_fees", "write"],
        ["insurance", "write"]
      ]
    ],
    ["disbursal_details", "write"],
    ["deviations", "write"],



    # Task permissions - full access to all task groups
    ["tasks", "write", [
      ["data_capture", "write"],   # Can modify data capture tasks
      ["processing", "write"],     # Can modify processing tasks
      ["validation", "write"],     # Can modify validation tasks
      ["documentation", "write"],  # Can modify documentation tasks
      ["assessment", "write"],     # Can modify assessment tasks
      ["verification", "write"],   # Can modify verification tasks
      ["approval", "write"],       # Can modify approval tasks
      ["generation", "write"],     # Can modify generation tasks
      ["technical", "write"]       # Can modify technical tasks
    ]]
  ]
}

# Stage-based permissions mapping - all stages map to task manager role
permissions = %{
  "Application Creation" => task_manager_role,
  "CAM Creation" => task_manager_role,
  "Lender Credit Review and Approval" => task_manager_role,
  "Document Generation" => task_manager_role,
  "Final Approval and LSA Validation" => task_manager_role,
  "Disbursement" => task_manager_role,
}
