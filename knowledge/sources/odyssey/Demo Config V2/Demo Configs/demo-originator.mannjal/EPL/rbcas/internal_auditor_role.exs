
# This provides a basic role with full access for initial testing

# Task Manager Role - Full access to all tasks and application functions
internal_auditor_role = %{
  "actions" => [
    "audit_logs_download",
  ],

  "application" => [
    ["overview", "read"],
    ["loan_requirement", "read"],
    ["loan_application_fee", "read"],
    [
      "borrowers",
      "read",
      [
        ["kyc_info", "read"],
        ["borrower_verifications", "read"],
        ["employment_info", "read"],
        ["business_info", "read", [["business_info_docs", "read"]]],
        ["credit_info", "read", [["existing_loans", "read"]]],
        [
          "financial_info",
          "read",
          [
            ["rent_agreements", "read"],
            ["salary_slips", "read"],
            ["agri_lands", "read"],
            ["bank_statements", "read"],
            ["audited_financials", "read"],
            ["expenses", "read"],
            ["form16s", "read"],
            ["gst_purchase_bills", "read"],
            ["gstr3bs", "read"],
            ["itr", "read"],
            ["unaudited_financials", "read"],
            ["other_declared_incomes", "read"],
            ["kaccha_purchase_billbooks", "read"],
            ["kaccha_sales_billbooks", "read"],
            ["cattle_info", "read", [["milk_sale_info", "read"]]]
          ]
        ]
      ]
    ],
    ["companies", "read", [
      ["ownership_info", "read"],
      ["company_kyc_info", "read"],
      ["company_business_info", "read", [
        ["company_office_address", "read"]
      ]],
      ["company_credit_info", "read", [
        ["company_existing_loans", "read"]
      ]],
      ["company_verification_details", "read"],
      ["company_financial_info", "read", [
        ["company_itr_and_financials", "read", [
          ["company_itr", "read"],
          ["company_profit_and_loss_accounts", "read", [
            ["company_debits", "read"],
            ["company_credits", "read"]
          ]],
          ["company_balance_sheet", "read"],
        ]],
        ["company_bank_accounts", "read", [
          ["company_banking_analysis", "read", [
            ["company_banking_credits", "read"],
            ["company_banking_debits", "read"],
            ["company_hygiene_checks", "read"],
            ["company_banking_analysis_breakdowns", "read", [
              ["company_banking_analysis_breakdown_debit", "read"],
              ["company_banking_analysis_breakdown_credit", "read"],
              ["company_banking_analysis_breakdown_hygiene_check", "read"]
            ]]
          ]]
        ]],
        ["company_gst", "read", [
          ["company_gst_returns", "read",[
            ["company_gst_analysis", "read"]
          ]],
        ]]
      ]],
    ]],
    [
      "partnership_firms",
      "read",
      [
        ["partnership_firm_ownership_info", "read"],
        ["partnership_firm_kyc_info", "read"],
        [
          "partnership_firm_business_info",
          "read",
          [
            ["partnership_firm_business_info_office_address", "read"]
          ]
        ],
        [
          "partnership_firm_credit_info",
          "read",
          [
            ["partnership_firm_existing_loans", "read"]
          ]
        ],
        ["partnership_firm_verification_details", "read"],
        [
          "partnership_firm_financial_info",
          "read",
          [
            [
              "partnership_firm_other_income_and_expenses",
              "read",
              [
                ["partnership_firm_business_expenses", "read"]
              ]
            ],
            [
              "partnership_firm_itr_and_financials",
              "read",
              [
                [
                  "partnership_firm_profit_and_loss_accounts",
                  "read",
                  [
                    ["partnership_firm_credits", "read"],
                    ["partnership_firm_debits", "read"]
                  ]
                ]
              ],
              [
                "partnership_firm_balance_sheet",
                "read",
                [
                  ["partnership_firm_equity", "read"],
                  ["partnership_firm_non_current_liabilities", "read"],
                  ["partnership_firm_current_liabilities", "read"],
                  ["partnership_firm_non_current_assets", "read"],
                  ["partnership_firm_current_assets", "read"]
                ]
              ]
            ],
            [
              "partnership_firm_bank_accounts",
              "read",
              [
                ["partnership_firm_banking_analysis", "read", [
                  ["partnership_firm_banking_analysis_breakdowns", "read", [
                    ["partnership_firm_banking_analysis_breakdown_debit", "read"],
                    ["partnership_firm_banking_analysis_breakdown_credit", "read"],
                    ["partnership_firm_banking_analysis_breakdown_hygiene_check", "read"]
                  ]]
                ]]
              ]
            ],
            [
              "partnership_firm_gst",
              "read",
              [
                [
                  "partnership_firm_gst_returns",
                  "read",
                  ["partnership_firm_gst_analysis", "read"]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      "sole_proprietorships",
      "read",
      [
        ["sole_proprietorship_kyc_info", "read"],
        ["sole_proprietorship_dependent_info", "read"],
        ["sole_proprietorship_business_info", "read", [
          ["sole_proprietorship_office_address", "read"]
        ]],
        ["sole_proprietorship_employment_info", "read"],
        [
          "sole_proprietorship_credit_info",
          "read",
          [
            ["sole_proprietorship_existing_loans", "read"]
          ]
        ],
        ["sole_proprietorship_verification_details", "read"],
        [
          "sole_proprietorship_financial_info",
          "read",
          [
            ["sole_proprietorship_salary", "read"],
            [
              "sole_proprietorship_itr_and_financials",
              "read",
              [
                ["sole_proprietorship_itr", "read"],
                [
                  "sole_proprietorship_profit_and_loss_accounts",
                  "read",
                  [
                    ["sole_proprietorship_debits", "read"],
                    ["sole_proprietorship_credits", "read"]
                  ]
                ],
                ["sole_proprietorship_balance_sheet", "read"],
                ["sole_proprietorship_cash_flow_statement", "read"],
                ["sole_proprietorship_income_sources", "read"],
                ["sole_proprietorship_liabilities", "read"],
                ["sole_proprietorship_assets", "read"]
              ],
            ],
            [
              "sole_proprietorship_bank_accounts",
              "read",
              [
                [
                  "sole_proprietorship_banking_analysis",
                  "read",
                  [
                    ["sole_proprietorship_banking_credits", "read"],
                    ["sole_proprietorship_banking_debits", "read"],
                    ["sole_proprietorship_hygiene_checks", "read"],
                    ["sole_proprietorship_banking_analysis_breakdowns", "read", [
                      ["sole_proprietorship_banking_analysis_breakdown_debit", "read"],
                      ["sole_proprietorship_banking_analysis_breakdown_credit", "read"],
                      ["sole_proprietorship_banking_analysis_breakdown_hygiene_check", "read"]
                    ]]
                  ]
                ]
              ]
            ],
            [
              "sole_proprietorship_gst",
              "read",
              [
                [
                  "sole_proprietorship_gst_returns",
                  "read",
                  [
                    ["sole_proprietorship_gst_analysis", "read"]
                  ]
                ]
              ]
            ],
            [
              "sole_proprietorship_other_income_and_expenses",
              "read",
              [
                ["sole_proprietorship_business_expenses", "read"],
                ["sole_proprietorship_personal_expenses", "read"]
              ]
            ]
          ]
        ]
      ]
    ],
    ["property_info", "read", [
      ["borrower_property_shares", "read"]
    ]],
    ["vehicle_info", "read"],
    [
      "sanction_details",
      "read",
      [
        ["sanction_letter_fees", "read"],
        ["insurance", "read"]
      ]
    ],
    ["disbursal_details", "read"],


    # Task permissions - full access to all task groups
    ["tasks", "read", [
      ["data_capture", "read"],   # Can modify data capture tasks
      ["processing", "read"],     # Can modify processing tasks
      ["validation", "read"],     # Can modify validation tasks
      ["documentation", "read"],  # Can modify documentation tasks
      ["assessment", "read"],     # Can modify assessment tasks
      ["verification", "read"],   # Can modify verification tasks
      ["approval", "read"],       # Can modify approval tasks
      ["generation", "read"],     # Can modify generation tasks
      ["technical", "read"]       # Can modify technical tasks
    ]]
  ]
}

# Stage-based permissions mapping - all stages map to task manager role
permissions = %{
  "Application Creation" => internal_auditor_role,
  "Data Validation" => internal_auditor_role,
  "Credit Review and Approval" => internal_auditor_role,
  "Agreement Execution" => internal_auditor_role,
  "Final Approval and LSA Validation" => internal_auditor_role,
  "Line Activation" => internal_auditor_role,
}
