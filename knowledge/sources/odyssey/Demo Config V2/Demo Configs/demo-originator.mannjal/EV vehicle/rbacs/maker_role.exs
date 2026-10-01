# cKers L5 Electric Three-Wheeler Loan – Maker role RBAC
# Keep the complete sole-proprietorship permission tree: form ASTs resolve nested
# associations through this tree even when the current workflow uses a subset.

maker_role = %{
  "actions" => [
    "Application Creation",
    "Create Application",
    "Customer Onboarding",
    "Vehicle Assessment",
    "Credit Assessment",
    "Approval",
    "Documentation and Mandates",
    "Disbursement Readiness",
    "Disbursement",
    "audit_logs_download",
    "Copy Application",
    "Esign - Download File",
    "Esign - Initiate Contract",
    "Esign - Remind Signer",
    "Esign - Remove Signer",
    "Esign - Refresh Status",
    "Esign - Cancel Contract",
    "Esign - Keep Contract",
    "Esign - Start New Contract",
    "TASK_MANAGER"
  ],
  "application" => [
    ["overview", "write"],
    ["loan_requirement", "write"],
    ["loan_application_fee", "write"],
    [
      "borrowers",
      "write",
      [
        ["kyc_info", "write"],
        ["dependent_info", "write"],
        ["business_info", "write", [["sole_proprietorship_office_address", "write"]]],
        ["credit_info", "write", [["existing_loans", "write"]]],
        ["verification_details", "write"],
        [
          "financial_info",
          "write",
          [
            ["salary", "write"],
            [
              "itr_and_financials",
              "write",
              [
                ["sole_proprietorship_itr", "write"],
                [
                  "profit_and_loss_accounts",
                  "write",
                  [
                    ["sole_proprietorship_debits", "write"],
                    ["sole_proprietorship_credits", "write"]
                  ]
                ],
                ["balance_sheet", "write"],
                ["cash_flow_statement", "write"]
              ]
            ],
            [
              "other_income_and_expenses",
              "write",
              [
                ["sole_proprietorship_business_expenses", "write"],
                ["sole_proprietorship_personal_expenses", "write"]
              ]
            ]
          ]
        ],
        [
          "bank_accounts",
          "write",
          [
            [
              "banking_analysis",
              "write",
              [
                ["sole_proprietorship_banking_debit", "write"],
                ["sole_proprietorship_banking_credit", "write"],
                ["sole_proprietorship_hygiene_check", "write"]
              ]
            ]
          ]
        ],
        [
          "gst",
          "write",
          [
            [
              "gst_returns",
              "write",
              [
                ["sole_proprietorship_gst_analysis", "write"]
              ]
            ]
          ]
        ],
        ["assets", "write"],
        ["liabilities", "write"]
      ]
    ],
    [
      "sole_proprietorships",
      "write",
      [
        ["sole_proprietorship_kyc_info", "write"],
        ["sole_proprietorship_dependent_info", "write"],
        [
          "sole_proprietorship_business_info",
          "write",
          [
            ["sole_proprietorship_office_address", "write"]
          ]
        ],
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
              ]
            ],
            [
              "sole_proprietorship_other_income_and_expenses",
              "write",
              [
                ["sole_proprietorship_business_expenses", "write"],
                ["sole_proprietorship_personal_expenses", "write"]
              ]
            ],
            [
              "sole_proprietorship_bank_accounts",
              "write",
              [
                [
                  "sole_proprietorship_banking_analysis",
                  "write",
                  [
                    ["sole_proprietorship_banking_debit", "write"],
                    ["sole_proprietorship_banking_credit", "write"],
                    ["sole_proprietorship_hygiene_check", "write"]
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
            ]
          ]
        ]
      ]
    ],
    ["vehicle_info", "write"],
    ["disbursal_details", "write"],
    ["sanction_details", "write"],
    [
      "tasks",
      "write",
      [
        ["data_capture", "write"],
        ["assessment", "write"],
        ["verification", "write"],
        ["documentation", "write"],
        ["processing", "write"],
        ["validation", "write"],
        ["approval", "write"],
        ["generation", "write"],
        ["technical", "write"]
      ]
    ],
    ["queries", "write"],
    ["messages", "write"]
  ]
}

permissions = %{
  "Application Creation" => maker_role,
  "Customer Onboarding" => maker_role,
  "Vehicle Assessment" => maker_role,
  "Credit Assessment" => maker_role,
  "Approval" => maker_role,
  "Documentation and Mandates" => maker_role,
  "Disbursement Readiness" => maker_role,
  "Disbursement" => maker_role
}
