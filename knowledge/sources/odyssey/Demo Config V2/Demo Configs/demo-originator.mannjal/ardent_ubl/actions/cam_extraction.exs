# Ardent UBL — CAM Extraction
# Source workbook sheets: CAM | Input  | Banking | Liability Sheet | Score Card
# Cell refs use exact Excel sheet names (note: "Input " has a trailing space in the reference CAM).
# UDF labels MUST match UBL_udc.exs Band D vocabulary exactly.
info = %{info | extract_file: "cam.xlsx"}

template = ~S"""
{
  "udfd": {
    "Constitution": "<%= @cell.("CAM:F8") %>",
    "RM Name": "<%= @cell.("CAM:C121") %>"
  },
  "loan_requirement": {
    "udfd": {
      "Assessment Program*": "<%= @cell.("CAM:C4") |> String.replace(" Program", "") %>",
      "Catchment Distance (km)": "<%= @cell.("CAM:C13") %>",
      "Negative-List Activity*": ""
    },
    "applied_loan_amount": "<%= @cell.("CAM:F67") %>",
    "applied_loan_tenure": "<%= @cell.("CAM:F70") %>",
    "applied_loan_interest": "<%= ((@cell.("CAM:F68") |> String.to_float() || 0) * 100) |> Float.to_string() %>",
    "affordable_emi": "<%= @cell.("CAM:F71") %>",
    "end_use": "<%= @cell.("CAM:C79") %>"
  },
  "loan_application_fee": {
    "udfd": {
      "PF GST %": "<%= ((@cell.("CAM:E75") |> String.to_float() || 0) * 100) |> Float.to_string() %>"
    },
    "fee_amount": "<%= @cell.("CAM:F74") %>"
  },
  "disbursal_details": {
    "udfd": {
      "Total Repayment P and I": "<%= @cell.("CAM:F78") %>",
      "Total Repayment Overall": "<%= @cell.("CAM:F79") %>"
    },
    "disbursement_amount": "<%= @cell.("CAM:F77") %>"
  },
  "sanction_details": {
    "loan_amount": "<%= @cell.("CAM:F67") %>",
    "loan_tenure": "<%= @cell.("CAM:F70") %>",
    "loan_interest": "<%= ((@cell.("CAM:F68") |> String.to_float() || 0) * 100) |> Float.to_string() %>"
  },
  "sole_proprietorships": [
    {
      "udfd": {
        "Occupation*": "<%= cond do
          String.match?(@cell.("CAM:C28") |> String.downcase(), ~r/non\s*proff?/) -> "Self Employed"
          String.match?(@cell.("CAM:C28") |> String.downcase(), ~r/proff?essional/) -> "Self Employed Professional"
          String.match?(@cell.("CAM:C28") |> String.downcase(), ~r/trad/) -> "Trading"
          String.match?(@cell.("CAM:C28") |> String.downcase(), ~r/manufact/) -> "Manufacturing"
          String.match?(@cell.("CAM:C28") |> String.downcase(), ~r/service/) -> "Services"
          String.match?(@cell.("CAM:C28") |> String.downcase(), ~r/retail/) -> "Retail"
          true -> @cell.("CAM:C28")
        end %>",
        "Is SEP (Self-Employed Professional)?": "<%= if String.match?(@cell.("CAM:C28") |> String.downcase(), ~r/proff?essional/) and not String.match?(@cell.("CAM:C28") |> String.downcase(), ~r/non\s*proff?/), do: "true", else: "false" %>",
        "Profession": ""
      },
      "name": "<%= @cell.("CAM:C20") %>",
      "email": "",
      "alternate_mobile_number": "<%= @cell.("CAM:C31") %>",
      "applicant_type": "Applicant",
      "current_address_is_permanent_address": "",
      "differently_abled": "",
      "dob": "<%= @cell_date.("CAM:C21") %>",
      "educational_qualification": "<%= @cell.("CAM:C24") %>",
      "gender": "<%= @cell.("CAM:C29") %>",
      "marital_status": "",
      "mobile_number": "<%= @cell.("CAM:C30") %>",
      "nationality": "",
      "profile_segment": "<%= @cell.("CAM:C28") %>",
      "relationship_with_applicant": "<%= @cell.("CAM:C22") %>",
      "registration_date": "<%= @cell_date.("CAM:C10") %>",
      "current_address": {
        "udfd": {},
        "address": "<%= @cell.("CAM:C34") %>",
        "landmark": "",
        "district": "",
        "city": "<%= @cell.("CAM:C37") %>",
        "state": "<%= @cell.("CAM:C39") %>",
        "pincode": "<%= @cell.("CAM:C38") %>",
        "lat_long": ""
      },
      "permanent_address": {
        "udfd": {},
        "address": "<%= @cell.("CAM:C34") %>",
        "landmark": "",
        "district": "",
        "city": "<%= @cell.("CAM:C37") %>",
        "state": "<%= @cell.("CAM:C39") %>",
        "pincode": "<%= @cell.("CAM:C38") %>",
        "lat_long": ""
      },
      "sole_proprietorship_family_info": {
        "udfd": {},
        "accomodation_type": "<%= @cell.("CAM:C35") %>",
        "no_earning_members": "",
        "no_members": "",
        "no_of_dependents": "<%= @cell.("CAM:C32") %>",
        "period_of_stay": "<%= @cell.("CAM:C33") %>",
        "rent_per_month": ""
      },
      "sole_proprietorship_financial_info": {
        "udfd": {},
        "sole_proprietorship_itr_and_financials": [
          {
            "udfd": {},
            "finance_type": "<%= @cell.("Input :C5") %>",
            "financial_year": "<%= @cell.("Input :C7") %>",
            "sole_proprietorship_itr": {
              "capital_gains": "",
              "gross_total_income": "",
              "house_property": "",
              "salary": "",
              "comments_on_itr_and_audit_report": "",
              "income_from_other_sources": "",
              "itr_filing_date": "",
              "profit_or_gain_from_business_or_profession": "<%= @cell.("Input :C22") %>",
              "total_tax_liability": "<%= @cell.("Input :C21") %>",
              "itr_form": ""
            },
            "sole_proprietorship_profit_and_loss_account": {
              "udfd": {},
              "total_revenue": "<%= @cell.("Input :C11") %>",
              "profit_after_tax": "<%= @cell.("Input :C22") %>",
              "cash_profit": "<%= @cell.("Input :C23") %>",
              "comments_on_profit_and_loss_account": "",
              "sole_proprietorship_credits": {
                "udfd": {
                  "Rental Income": "<%= @cell.("Input :C9") %>"
                },
                "revenue": "<%= @cell.("Input :C8") %>",
                "operating_income": "",
                "other_operating_revenue_income": "<%= @cell.("Input :C9") %>",
                "non_operating_income": "<%= @cell.("Input :C10") %>"
              },
              "sole_proprietorship_debits": {
                "udfd": {
                  "Salary to promoter": "<%= @cell.("Input :C13") %>"
                },
                "profit_before_tax": "<%= @cell.("Input :C20") %>",
                "tax_paid": "<%= @cell.("Input :C21") %>",
                "gross_profit": "",
                "admin_expenses": "",
                "bad_debts": "",
                "cogs": "<%= @cell.("Input :C12") %>",
                "director_remuneration": "<%= @cell.("Input :C13") %>",
                "depreciation_and_amortisation": "<%= @cell.("Input :C19") %>",
                "depreciation_and_amortization": "<%= @cell.("Input :C18") %>",
                "difference_in_inventory": "",
                "direct_expenses": "",
                "ebidta": "<%= @cell.("Input :C16") %>",
                "interest_expense": "<%= @cell.("Input :C17") %>",
                "other_expenses": "<%= @cell.("Input :C14") %>",
                "other_non_cash_expenses": "",
                "purchases": "",
                "total_expenses": "<%= @cell.("Input :C15") %>"
              }
            },
            "sole_proprietorship_balance_sheet": {
              "udfd": {
                "Tangible Net Worth": "<%= @cell.("Input :C29") %>",
                "Debt Repayment during the year": ""
              },
              "comments_on_balance_sheet": "",
              "total_assets": "<%= @cell.("Input :C38") %>",
              "total_liabilities": "<%= @cell.("Input :C26") %>",
              "sole_proprietorship_equity": {
                "udfd": {},
                "reserves_and_surplus": "<%= @cell.("Input :C28") %>",
                "share_capital": "<%= @cell.("Input :C27") %>",
                "total_capital": "<%= @cell.("Input :C29") %>"
              },
              "sole_proprietorship_current_assets": {
                "udfd": {},
                "cash_and_cash_equivalents": "<%= @cell.("Input :C47") %>",
                "current_investment": "",
                "inventory": "<%= @cell.("Input :C46") %>",
                "total_current_assets": "<%= @cell.("Input :C49") %>",
                "trade_receivables": "<%= @cell.("Input :C45") %>"
              },
              "sole_proprietorship_current_liabilities": {
                "udfd": {},
                "trade_payables": "<%= @cell.("Input :C34") %>",
                "other_current_liabilities": "<%= @cell.("Input :C35") %>",
                "short_term_borrowings": "<%= @cell.("Input :C30") %>",
                "short_term_provision": "",
                "total_current_liabilities": "<%= @cell.("Input :C36") %>"
              },
              "sole_proprietorship_non_current_assets": {
                "udfd": {},
                "intangible_assets": "<%= @cell.("Input :C42") %>",
                "long_term_loans_and_advances": "<%= @cell.("Input :C43") %>",
                "non_current_investments": "<%= @cell.("Input :C40") %>",
                "tangible_fixed_assets": "<%= @cell.("Input :C39") %>",
                "total_non_current_assets": ""
              },
              "sole_proprietorship_non_current_liabilities": {
                "udfd": {},
                "trade_payables": "",
                "long_term_borrowings": "<%= @cell.("Input :C31") %>",
                "long_term_proivisions": "",
                "other_non_current_liabilities": "",
                "total_non_current_liabilities": ""
              }
            }
          },
          {
            "udfd": {},
            "finance_type": "<%= @cell.("Input :D5") %>",
            "financial_year": "<%= @cell.("Input :D7") %>",
            "sole_proprietorship_itr": {
              "capital_gains": "",
              "gross_total_income": "",
              "house_property": "",
              "salary": "",
              "comments_on_itr_and_audit_report": "",
              "income_from_other_sources": "",
              "itr_filing_date": "",
              "profit_or_gain_from_business_or_profession": "<%= @cell.("Input :D22") %>",
              "total_tax_liability": "<%= @cell.("Input :D21") %>",
              "itr_form": ""
            },
            "sole_proprietorship_profit_and_loss_account": {
              "udfd": {},
              "total_revenue": "<%= @cell.("Input :D11") %>",
              "profit_after_tax": "<%= @cell.("Input :D22") %>",
              "cash_profit": "<%= @cell.("Input :D23") %>",
              "comments_on_profit_and_loss_account": "",
              "sole_proprietorship_credits": {
                "udfd": {
                  "Rental Income": "<%= @cell.("Input :D9") %>"
                },
                "revenue": "<%= @cell.("Input :D8") %>",
                "operating_income": "",
                "other_operating_revenue_income": "<%= @cell.("Input :D9") %>",
                "non_operating_income": "<%= @cell.("Input :D10") %>"
              },
              "sole_proprietorship_debits": {
                "udfd": {
                  "Salary to promoter": "<%= @cell.("Input :D13") %>"
                },
                "profit_before_tax": "<%= @cell.("Input :D20") %>",
                "tax_paid": "<%= @cell.("Input :D21") %>",
                "gross_profit": "",
                "admin_expenses": "",
                "bad_debts": "",
                "cogs": "<%= @cell.("Input :D12") %>",
                "director_remuneration": "<%= @cell.("Input :D13") %>",
                "depreciation_and_amortisation": "<%= @cell.("Input :D19") %>",
                "depreciation_and_amortization": "<%= @cell.("Input :D18") %>",
                "difference_in_inventory": "",
                "direct_expenses": "",
                "ebidta": "<%= @cell.("Input :D16") %>",
                "interest_expense": "<%= @cell.("Input :D17") %>",
                "other_expenses": "<%= @cell.("Input :D14") %>",
                "other_non_cash_expenses": "",
                "purchases": "",
                "total_expenses": "<%= @cell.("Input :D15") %>"
              }
            },
            "sole_proprietorship_balance_sheet": {
              "udfd": {
                "Tangible Net Worth": "<%= @cell.("Input :D29") %>",
                "Debt Repayment during the year": ""
              },
              "comments_on_balance_sheet": "",
              "total_assets": "<%= @cell.("Input :D38") %>",
              "total_liabilities": "<%= @cell.("Input :D26") %>",
              "sole_proprietorship_equity": {
                "udfd": {},
                "reserves_and_surplus": "<%= @cell.("Input :D28") %>",
                "share_capital": "<%= @cell.("Input :D27") %>",
                "total_capital": "<%= @cell.("Input :D29") %>"
              },
              "sole_proprietorship_current_assets": {
                "udfd": {},
                "cash_and_cash_equivalents": "<%= @cell.("Input :D47") %>",
                "current_investment": "",
                "inventory": "<%= @cell.("Input :D46") %>",
                "total_current_assets": "<%= @cell.("Input :D49") %>",
                "trade_receivables": "<%= @cell.("Input :D45") %>"
              },
              "sole_proprietorship_current_liabilities": {
                "udfd": {},
                "trade_payables": "<%= @cell.("Input :D34") %>",
                "other_current_liabilities": "<%= @cell.("Input :D35") %>",
                "short_term_borrowings": "<%= @cell.("Input :D30") %>",
                "short_term_provision": "",
                "total_current_liabilities": "<%= @cell.("Input :D36") %>"
              },
              "sole_proprietorship_non_current_assets": {
                "udfd": {},
                "intangible_assets": "<%= @cell.("Input :D42") %>",
                "long_term_loans_and_advances": "<%= @cell.("Input :D43") %>",
                "non_current_investments": "<%= @cell.("Input :D40") %>",
                "tangible_fixed_assets": "<%= @cell.("Input :D39") %>",
                "total_non_current_assets": ""
              },
              "sole_proprietorship_non_current_liabilities": {
                "udfd": {},
                "trade_payables": "",
                "long_term_borrowings": "<%= @cell.("Input :D31") %>",
                "long_term_proivisions": "",
                "other_non_current_liabilities": "",
                "total_non_current_liabilities": ""
              }
            }
          }
        ],
        "sole_proprietorship_bank_accounts": [
          {
            "udfd": {},
            "account_holder_name": "<%= @cell.("Banking:C21") %>",
            "account_number": "<%= @cell.("Banking:L22") %>",
            "account_type": "<%= @cell.("Banking:L21") %>",
            "bank_name": "<%= @cell.("Banking:C22") %>",
            "cc_od_limit": "",
            "repayment_account": "",
            "comments_on_banking": "",
            "sole_proprietorship_banking_analysis": [
              {
                "udfd": {
                  "Live Private Funding Accounts (count)": ""
                },
                "statement_from": "",
                "statement_to": "",
                "average_bank_balance": "<%= @cell.("Banking:H37") %>",
                "last_transaction_date": "",
                "cc_od_utilization": "",
                "sole_proprietorship_banking_debits": {
                  "udfd": {},
                  "no_of_debit_transactions": "",
                  "cash_withdrawals": "",
                  "contra_debits": "",
                  "credit_reversals": "",
                  "debit_for_investments": "",
                  "interest_paid": "",
                  "loan_repayments_or_emis": "",
                  "net_outflow": "",
                  "no_of_unique_emis": "",
                  "total_debits": ""
                },
                "sole_proprietorship_banking_credits": {
                  "udfd": {},
                  "debit_reversals": "",
                  "no_of_credit_transactions": "",
                  "non_business_credits": "",
                  "total_credits": "",
                  "business_credits": "",
                  "cash_deposits": "",
                  "contra_credits": "",
                  "credit_from_investments": "",
                  "interest_earned": "",
                  "loan_disbursals": ""
                },
                "sole_proprietorship_hygiene_check": {
                  "udfd": {},
                  "no_of_days_limits_overdrawn": "",
                  "no_of_emi_bounces": "",
                  "no_of_iw_cheque_returns": "<%= @cell.("Banking:L36") %>",
                  "no_of_minimum_balance_charges": "",
                  "no_of_ow_cheque_returns": ""
                },
                "sole_proprietorship_banking_analysis_breakdowns": [
                  {"udfd": {"Month*": "May", "5th Balance": "<%= @cell.("Banking:B24") %>", "10th Balance": "<%= @cell.("Banking:C24") %>", "15th Balance": "<%= @cell.("Banking:D24") %>", "20th Balance": "<%= @cell.("Banking:E24") %>", "25th Balance": "<%= @cell.("Banking:F24") %>", "30th Balance": "<%= @cell.("Banking:G24") %>"}, "average_bank_balance": "<%= @cell.("Banking:H24") %>", "sole_proprietorship_banking_analysis_breakdown_credit": {"udfd": {}, "total_credits": "<%= @cell.("Banking:I24") |> @to_int.() %>"}, "sole_proprietorship_banking_analysis_breakdown_debit": {"udfd": {}, "total_debits": "<%= @cell.("Banking:J24") |> @to_int.() %>", "net_outflow": "<%= @cell.("Banking:K24") %>"}, "sole_proprietorship_banking_analysis_breakdown_hygiene_check": {"udfd": {}, "no_of_iw_cheque_returns": "<%= @cell.("Banking:L24") %>"}},
                  {"udfd": {"Month*": "April", "5th Balance": "<%= @cell.("Banking:B25") %>", "10th Balance": "<%= @cell.("Banking:C25") %>", "15th Balance": "<%= @cell.("Banking:D25") %>", "20th Balance": "<%= @cell.("Banking:E25") %>", "25th Balance": "<%= @cell.("Banking:F25") %>", "30th Balance": "<%= @cell.("Banking:G25") %>"}, "average_bank_balance": "<%= @cell.("Banking:H25") %>", "sole_proprietorship_banking_analysis_breakdown_credit": {"udfd": {}, "total_credits": "<%= @cell.("Banking:I25") |> @to_int.() %>"}, "sole_proprietorship_banking_analysis_breakdown_debit": {"udfd": {}, "total_debits": "<%= @cell.("Banking:J25") |> @to_int.() %>", "net_outflow": "<%= @cell.("Banking:K25") %>"}, "sole_proprietorship_banking_analysis_breakdown_hygiene_check": {"udfd": {}, "no_of_iw_cheque_returns": "<%= @cell.("Banking:L25") %>"}},
                  {"udfd": {"Month*": "March", "5th Balance": "<%= @cell.("Banking:B26") %>", "10th Balance": "<%= @cell.("Banking:C26") %>", "15th Balance": "<%= @cell.("Banking:D26") %>", "20th Balance": "<%= @cell.("Banking:E26") %>", "25th Balance": "<%= @cell.("Banking:F26") %>", "30th Balance": "<%= @cell.("Banking:G26") %>"}, "average_bank_balance": "<%= @cell.("Banking:H26") %>", "sole_proprietorship_banking_analysis_breakdown_credit": {"udfd": {}, "total_credits": "<%= @cell.("Banking:I26") |> @to_int.() %>"}, "sole_proprietorship_banking_analysis_breakdown_debit": {"udfd": {}, "total_debits": "<%= @cell.("Banking:J26") |> @to_int.() %>", "net_outflow": "<%= @cell.("Banking:K26") %>"}, "sole_proprietorship_banking_analysis_breakdown_hygiene_check": {"udfd": {}, "no_of_iw_cheque_returns": "<%= @cell.("Banking:L26") %>"}},
                  {"udfd": {"Month*": "February", "5th Balance": "<%= @cell.("Banking:B27") %>", "10th Balance": "<%= @cell.("Banking:C27") %>", "15th Balance": "<%= @cell.("Banking:D27") %>", "20th Balance": "<%= @cell.("Banking:E27") %>", "25th Balance": "<%= @cell.("Banking:F27") %>", "30th Balance": "<%= @cell.("Banking:G27") %>"}, "average_bank_balance": "<%= @cell.("Banking:H27") %>", "sole_proprietorship_banking_analysis_breakdown_credit": {"udfd": {}, "total_credits": "<%= @cell.("Banking:I27") |> @to_int.() %>"}, "sole_proprietorship_banking_analysis_breakdown_debit": {"udfd": {}, "total_debits": "<%= @cell.("Banking:J27") |> @to_int.() %>", "net_outflow": "<%= @cell.("Banking:K27") %>"}, "sole_proprietorship_banking_analysis_breakdown_hygiene_check": {"udfd": {}, "no_of_iw_cheque_returns": "<%= @cell.("Banking:L27") %>"}},
                  {"udfd": {"Month*": "January", "5th Balance": "<%= @cell.("Banking:B28") %>", "10th Balance": "<%= @cell.("Banking:C28") %>", "15th Balance": "<%= @cell.("Banking:D28") %>", "20th Balance": "<%= @cell.("Banking:E28") %>", "25th Balance": "<%= @cell.("Banking:F28") %>", "30th Balance": "<%= @cell.("Banking:G28") %>"}, "average_bank_balance": "<%= @cell.("Banking:H28") %>", "sole_proprietorship_banking_analysis_breakdown_credit": {"udfd": {}, "total_credits": "<%= @cell.("Banking:I28") |> @to_int.() %>"}, "sole_proprietorship_banking_analysis_breakdown_debit": {"udfd": {}, "total_debits": "<%= @cell.("Banking:J28") |> @to_int.() %>", "net_outflow": "<%= @cell.("Banking:K28") %>"}, "sole_proprietorship_banking_analysis_breakdown_hygiene_check": {"udfd": {}, "no_of_iw_cheque_returns": "<%= @cell.("Banking:L28") %>"}},
                  {"udfd": {"Month*": "December", "5th Balance": "<%= @cell.("Banking:B29") %>", "10th Balance": "<%= @cell.("Banking:C29") %>", "15th Balance": "<%= @cell.("Banking:D29") %>", "20th Balance": "<%= @cell.("Banking:E29") %>", "25th Balance": "<%= @cell.("Banking:F29") %>", "30th Balance": "<%= @cell.("Banking:G29") %>"}, "average_bank_balance": "<%= @cell.("Banking:H29") %>", "sole_proprietorship_banking_analysis_breakdown_credit": {"udfd": {}, "total_credits": "<%= @cell.("Banking:I29") |> @to_int.() %>"}, "sole_proprietorship_banking_analysis_breakdown_debit": {"udfd": {}, "total_debits": "<%= @cell.("Banking:J29") |> @to_int.() %>", "net_outflow": "<%= @cell.("Banking:K29") %>"}, "sole_proprietorship_banking_analysis_breakdown_hygiene_check": {"udfd": {}, "no_of_iw_cheque_returns": "<%= @cell.("Banking:L29") %>"}},
                  {"udfd": {"Month*": "November", "5th Balance": "<%= @cell.("Banking:B30") %>", "10th Balance": "<%= @cell.("Banking:C30") %>", "15th Balance": "<%= @cell.("Banking:D30") %>", "20th Balance": "<%= @cell.("Banking:E30") %>", "25th Balance": "<%= @cell.("Banking:F30") %>", "30th Balance": "<%= @cell.("Banking:G30") %>"}, "average_bank_balance": "<%= @cell.("Banking:H30") %>", "sole_proprietorship_banking_analysis_breakdown_credit": {"udfd": {}, "total_credits": "<%= @cell.("Banking:I30") |> @to_int.() %>"}, "sole_proprietorship_banking_analysis_breakdown_debit": {"udfd": {}, "total_debits": "<%= @cell.("Banking:J30") |> @to_int.() %>", "net_outflow": "<%= @cell.("Banking:K30") %>"}, "sole_proprietorship_banking_analysis_breakdown_hygiene_check": {"udfd": {}, "no_of_iw_cheque_returns": "<%= @cell.("Banking:L30") %>"}},
                  {"udfd": {"Month*": "October", "5th Balance": "<%= @cell.("Banking:B31") %>", "10th Balance": "<%= @cell.("Banking:C31") %>", "15th Balance": "<%= @cell.("Banking:D31") %>", "20th Balance": "<%= @cell.("Banking:E31") %>", "25th Balance": "<%= @cell.("Banking:F31") %>", "30th Balance": "<%= @cell.("Banking:G31") %>"}, "average_bank_balance": "<%= @cell.("Banking:H31") %>", "sole_proprietorship_banking_analysis_breakdown_credit": {"udfd": {}, "total_credits": "<%= @cell.("Banking:I31") |> @to_int.() %>"}, "sole_proprietorship_banking_analysis_breakdown_debit": {"udfd": {}, "total_debits": "<%= @cell.("Banking:J31") |> @to_int.() %>", "net_outflow": "<%= @cell.("Banking:K31") %>"}, "sole_proprietorship_banking_analysis_breakdown_hygiene_check": {"udfd": {}, "no_of_iw_cheque_returns": "<%= @cell.("Banking:L31") %>"}},
                  {"udfd": {"Month*": "September", "5th Balance": "<%= @cell.("Banking:B32") %>", "10th Balance": "<%= @cell.("Banking:C32") %>", "15th Balance": "<%= @cell.("Banking:D32") %>", "20th Balance": "<%= @cell.("Banking:E32") %>", "25th Balance": "<%= @cell.("Banking:F32") %>", "30th Balance": "<%= @cell.("Banking:G32") %>"}, "average_bank_balance": "<%= @cell.("Banking:H32") %>", "sole_proprietorship_banking_analysis_breakdown_credit": {"udfd": {}, "total_credits": "<%= @cell.("Banking:I32") |> @to_int.() %>"}, "sole_proprietorship_banking_analysis_breakdown_debit": {"udfd": {}, "total_debits": "<%= @cell.("Banking:J32") |> @to_int.() %>", "net_outflow": "<%= @cell.("Banking:K32") %>"}, "sole_proprietorship_banking_analysis_breakdown_hygiene_check": {"udfd": {}, "no_of_iw_cheque_returns": "<%= @cell.("Banking:L32") %>"}},
                  {"udfd": {"Month*": "August", "5th Balance": "<%= @cell.("Banking:B33") %>", "10th Balance": "<%= @cell.("Banking:C33") %>", "15th Balance": "<%= @cell.("Banking:D33") %>", "20th Balance": "<%= @cell.("Banking:E33") %>", "25th Balance": "<%= @cell.("Banking:F33") %>", "30th Balance": "<%= @cell.("Banking:G33") %>"}, "average_bank_balance": "<%= @cell.("Banking:H33") %>", "sole_proprietorship_banking_analysis_breakdown_credit": {"udfd": {}, "total_credits": "<%= @cell.("Banking:I33") |> @to_int.() %>"}, "sole_proprietorship_banking_analysis_breakdown_debit": {"udfd": {}, "total_debits": "<%= @cell.("Banking:J33") |> @to_int.() %>", "net_outflow": "<%= @cell.("Banking:K33") %>"}, "sole_proprietorship_banking_analysis_breakdown_hygiene_check": {"udfd": {}, "no_of_iw_cheque_returns": "<%= @cell.("Banking:L33") %>"}},
                  {"udfd": {"Month*": "July", "5th Balance": "<%= @cell.("Banking:B34") %>", "10th Balance": "<%= @cell.("Banking:C34") %>", "15th Balance": "<%= @cell.("Banking:D34") %>", "20th Balance": "<%= @cell.("Banking:E34") %>", "25th Balance": "<%= @cell.("Banking:F34") %>", "30th Balance": "<%= @cell.("Banking:G34") %>"}, "average_bank_balance": "<%= @cell.("Banking:H34") %>", "sole_proprietorship_banking_analysis_breakdown_credit": {"udfd": {}, "total_credits": "<%= @cell.("Banking:I34") |> @to_int.() %>"}, "sole_proprietorship_banking_analysis_breakdown_debit": {"udfd": {}, "total_debits": "<%= @cell.("Banking:J34") |> @to_int.() %>", "net_outflow": "<%= @cell.("Banking:K34") %>"}, "sole_proprietorship_banking_analysis_breakdown_hygiene_check": {"udfd": {}, "no_of_iw_cheque_returns": "<%= @cell.("Banking:L34") %>"}},
                  {"udfd": {"Month*": "June", "5th Balance": "<%= @cell.("Banking:B35") %>", "10th Balance": "<%= @cell.("Banking:C35") %>", "15th Balance": "<%= @cell.("Banking:D35") %>", "20th Balance": "<%= @cell.("Banking:E35") %>", "25th Balance": "<%= @cell.("Banking:F35") %>", "30th Balance": "<%= @cell.("Banking:G35") %>"}, "average_bank_balance": "<%= @cell.("Banking:H35") %>", "sole_proprietorship_banking_analysis_breakdown_credit": {"udfd": {}, "total_credits": "<%= @cell.("Banking:I35") |> @to_int.() %>"}, "sole_proprietorship_banking_analysis_breakdown_debit": {"udfd": {}, "total_debits": "<%= @cell.("Banking:J35") |> @to_int.() %>", "net_outflow": "<%= @cell.("Banking:K35") %>"}, "sole_proprietorship_banking_analysis_breakdown_hygiene_check": {"udfd": {}, "no_of_iw_cheque_returns": "<%= @cell.("Banking:L35") %>"}}
                ]
              }
            ]
          },
          {
            "udfd": {},
            "account_holder_name": "<%= @cell.("Banking:C39") %>",
            "account_number": "<%= @cell.("Banking:L40") %>",
            "account_type": "<%= @cell.("Banking:L39") %>",
            "bank_name": "<%= @cell.("Banking:C40") %>",
            "cc_od_limit": "",
            "repayment_account": "",
            "comments_on_banking": "",
            "sole_proprietorship_banking_analysis": [
              {
                "udfd": {},
                "statement_from": "",
                "statement_to": "",
                "average_bank_balance": "<%= @cell.("Banking:H55") %>",
                "cc_od_utilization": "",
                "sole_proprietorship_banking_debits": {
                  "udfd": {},
                  "no_of_debit_transactions": "",
                  "cash_withdrawals": "",
                  "contra_debits": "",
                  "credit_reversals": "",
                  "debit_for_investments": "",
                  "interest_paid": "",
                  "loan_repayments_or_emis": "",
                  "net_outflow": "",
                  "no_of_unique_emis": "",
                  "total_debits": ""
                },
                "sole_proprietorship_banking_credits": {
                  "udfd": {},
                  "debit_reversals": "",
                  "no_of_credit_transactions": "",
                  "non_business_credits": "",
                  "total_credits": "",
                  "business_credits": "",
                  "cash_deposits": "",
                  "contra_credits": "",
                  "credit_from_investments": "",
                  "interest_earned": "",
                  "loan_disbursals": ""
                },
                "sole_proprietorship_hygiene_check": {
                  "udfd": {},
                  "no_of_days_limits_overdrawn": "",
                  "no_of_emi_bounces": "",
                  "no_of_iw_cheque_returns": "<%= @cell.("Banking:L54") %>",
                  "no_of_minimum_balance_charges": "",
                  "no_of_ow_cheque_returns": ""
                }
              }
            ]
          },
          {
            "udfd": {},
            "account_holder_name": "<%= @cell.("Banking:C57") %>",
            "account_number": "<%= @cell.("Banking:L58") %>",
            "account_type": "<%= @cell.("Banking:L57") %>",
            "bank_name": "<%= @cell.("Banking:C58") %>",
            "cc_od_limit": "",
            "repayment_account": "",
            "comments_on_banking": "",
            "sole_proprietorship_banking_analysis": [
              {
                "udfd": {},
                "statement_from": "",
                "statement_to": "",
                "average_bank_balance": "<%= @cell.("Banking:H73") %>",
                "cc_od_utilization": "",
                "sole_proprietorship_banking_debits": {
                  "udfd": {},
                  "no_of_debit_transactions": "",
                  "cash_withdrawals": "",
                  "contra_debits": "",
                  "credit_reversals": "",
                  "debit_for_investments": "",
                  "interest_paid": "",
                  "loan_repayments_or_emis": "",
                  "net_outflow": "",
                  "no_of_unique_emis": "",
                  "total_debits": ""
                },
                "sole_proprietorship_banking_credits": {
                  "udfd": {},
                  "debit_reversals": "",
                  "no_of_credit_transactions": "",
                  "non_business_credits": "",
                  "total_credits": "",
                  "business_credits": "",
                  "cash_deposits": "",
                  "contra_credits": "",
                  "credit_from_investments": "",
                  "interest_earned": "",
                  "loan_disbursals": ""
                },
                "sole_proprietorship_hygiene_check": {
                  "udfd": {},
                  "no_of_days_limits_overdrawn": "",
                  "no_of_emi_bounces": "",
                  "no_of_iw_cheque_returns": "<%= @cell.("Banking:L72") %>",
                  "no_of_minimum_balance_charges": "",
                  "no_of_ow_cheque_returns": ""
                }
              }
            ]
          }
        ],
        "sole_proprietorship_other_income_and_expenses": [
          {
            "udfd": {},
            "average_gross_receipts_per_month": "",
            "gross_profit_margin": "",
            "income_document_type": "",
            "income_source": "",
            "net_monthly_income": "",
            "net_profit_margin": "",
            "description": "",
            "average_gross_profit_per_month": "",
            "sole_proprietorship_business_expenses": {
              "udfd": {},
              "expense_description_1": "",
              "monthly_expense_amount_1": "",
              "expense_description_2": "",
              "monthly_expense_amount_2": "",
              "expense_description_3": "",
              "monthly_expense_amount_3": "",
              "expense_description_4": "",
              "monthly_expense_amount_4": "",
              "total_business_expenses": "",
              "purchase_or_input_cost_per_month": "",
              "fixed_business_expense_per_month": "",
              "rental_cost_per_month": ""
            },
            "sole_proprietorship_personal_expenses": {
              "udfd": {},
              "house_rent_per_month": "",
              "children_education_per_month": "",
              "medical_cost_per_month": "",
              "other_personal_expense_per_month": "",
              "total_personal_expense": ""
            }
          }
        ],
        "sole_proprietorship_salary": [
          {
            "udfd": {},
            "net_salary": "",
            "credited_to_bank": "",
            "income_document": "",
            "salary_credit_date": "",
            "gross_fixed_salary": "",
            "variable_salary": ""
          }
        ],
        "sole_proprietorship_gst": {
          "udfd": {},
          "sole_proprietorship_gst_returns": [
            {"scheme": "", "gstin": "", "gst_return": "", "return_period_from": "<%= @cell_date.("Input :H7") %>", "return_period_to": "<%= @cell_date.("Input :H7") %>", "return_filing_date": "", "sole_proprietorship_gst_analysis": {"udfd": {"GST Turnover 12M": "<%= @cell.("Input :I19") %>"}, "turnover": "<%= @cell.("Input :I7") %>", "gross_profit": "", "average_purchase_per_supplier": "", "average_sales_per_customer": "", "comments_on_gst": "", "filing_delay_days": "", "gross_profit_cagr": "", "gross_profit_percentage": "", "gross_purchases": "", "gross_sales": "", "input_tax_credit_available": "", "profit_after_gst": "", "profit_after_gst_percentage": "", "revenue_cagr": "", "total_gst_liability": "", "variation_in_gstr1_and_3b": "", "variation_in_itc": ""}},
            {"scheme": "", "gstin": "", "gst_return": "", "return_period_from": "<%= @cell_date.("Input :H8") %>", "return_period_to": "<%= @cell_date.("Input :H8") %>", "return_filing_date": "", "sole_proprietorship_gst_analysis": {"udfd": {}, "turnover": "<%= @cell.("Input :I8") %>", "gross_profit": "", "average_purchase_per_supplier": "", "average_sales_per_customer": "", "comments_on_gst": "", "filing_delay_days": "", "gross_profit_cagr": "", "gross_profit_percentage": "", "gross_purchases": "", "gross_sales": "", "input_tax_credit_available": "", "profit_after_gst": "", "profit_after_gst_percentage": "", "revenue_cagr": "", "total_gst_liability": "", "variation_in_gstr1_and_3b": "", "variation_in_itc": ""}},
            {"scheme": "", "gstin": "", "gst_return": "", "return_period_from": "<%= @cell_date.("Input :H9") %>", "return_period_to": "<%= @cell_date.("Input :H9") %>", "return_filing_date": "", "sole_proprietorship_gst_analysis": {"udfd": {}, "turnover": "<%= @cell.("Input :I9") %>", "gross_profit": "", "average_purchase_per_supplier": "", "average_sales_per_customer": "", "comments_on_gst": "", "filing_delay_days": "", "gross_profit_cagr": "", "gross_profit_percentage": "", "gross_purchases": "", "gross_sales": "", "input_tax_credit_available": "", "profit_after_gst": "", "profit_after_gst_percentage": "", "revenue_cagr": "", "total_gst_liability": "", "variation_in_gstr1_and_3b": "", "variation_in_itc": ""}},
            {"scheme": "", "gstin": "", "gst_return": "", "return_period_from": "<%= @cell_date.("Input :H10") %>", "return_period_to": "<%= @cell_date.("Input :H10") %>", "return_filing_date": "", "sole_proprietorship_gst_analysis": {"udfd": {}, "turnover": "<%= @cell.("Input :I10") %>", "gross_profit": "", "average_purchase_per_supplier": "", "average_sales_per_customer": "", "comments_on_gst": "", "filing_delay_days": "", "gross_profit_cagr": "", "gross_profit_percentage": "", "gross_purchases": "", "gross_sales": "", "input_tax_credit_available": "", "profit_after_gst": "", "profit_after_gst_percentage": "", "revenue_cagr": "", "total_gst_liability": "", "variation_in_gstr1_and_3b": "", "variation_in_itc": ""}},
            {"scheme": "", "gstin": "", "gst_return": "", "return_period_from": "<%= @cell_date.("Input :H11") %>", "return_period_to": "<%= @cell_date.("Input :H11") %>", "return_filing_date": "", "sole_proprietorship_gst_analysis": {"udfd": {}, "turnover": "<%= @cell.("Input :I11") %>", "gross_profit": "", "average_purchase_per_supplier": "", "average_sales_per_customer": "", "comments_on_gst": "", "filing_delay_days": "", "gross_profit_cagr": "", "gross_profit_percentage": "", "gross_purchases": "", "gross_sales": "", "input_tax_credit_available": "", "profit_after_gst": "", "profit_after_gst_percentage": "", "revenue_cagr": "", "total_gst_liability": "", "variation_in_gstr1_and_3b": "", "variation_in_itc": ""}},
            {"scheme": "", "gstin": "", "gst_return": "", "return_period_from": "<%= @cell_date.("Input :H12") %>", "return_period_to": "<%= @cell_date.("Input :H12") %>", "return_filing_date": "", "sole_proprietorship_gst_analysis": {"udfd": {}, "turnover": "<%= @cell.("Input :I12") %>", "gross_profit": "", "average_purchase_per_supplier": "", "average_sales_per_customer": "", "comments_on_gst": "", "filing_delay_days": "", "gross_profit_cagr": "", "gross_profit_percentage": "", "gross_purchases": "", "gross_sales": "", "input_tax_credit_available": "", "profit_after_gst": "", "profit_after_gst_percentage": "", "revenue_cagr": "", "total_gst_liability": "", "variation_in_gstr1_and_3b": "", "variation_in_itc": ""}},
            {"scheme": "", "gstin": "", "gst_return": "", "return_period_from": "<%= @cell_date.("Input :H13") %>", "return_period_to": "<%= @cell_date.("Input :H13") %>", "return_filing_date": "", "sole_proprietorship_gst_analysis": {"udfd": {}, "turnover": "<%= @cell.("Input :I13") %>", "gross_profit": "", "average_purchase_per_supplier": "", "average_sales_per_customer": "", "comments_on_gst": "", "filing_delay_days": "", "gross_profit_cagr": "", "gross_profit_percentage": "", "gross_purchases": "", "gross_sales": "", "input_tax_credit_available": "", "profit_after_gst": "", "profit_after_gst_percentage": "", "revenue_cagr": "", "total_gst_liability": "", "variation_in_gstr1_and_3b": "", "variation_in_itc": ""}},
            {"scheme": "", "gstin": "", "gst_return": "", "return_period_from": "<%= @cell_date.("Input :H14") %>", "return_period_to": "<%= @cell_date.("Input :H14") %>", "return_filing_date": "", "sole_proprietorship_gst_analysis": {"udfd": {}, "turnover": "<%= @cell.("Input :I14") %>", "gross_profit": "", "average_purchase_per_supplier": "", "average_sales_per_customer": "", "comments_on_gst": "", "filing_delay_days": "", "gross_profit_cagr": "", "gross_profit_percentage": "", "gross_purchases": "", "gross_sales": "", "input_tax_credit_available": "", "profit_after_gst": "", "profit_after_gst_percentage": "", "revenue_cagr": "", "total_gst_liability": "", "variation_in_gstr1_and_3b": "", "variation_in_itc": ""}},
            {"scheme": "", "gstin": "", "gst_return": "", "return_period_from": "<%= @cell_date.("Input :H15") %>", "return_period_to": "<%= @cell_date.("Input :H15") %>", "return_filing_date": "", "sole_proprietorship_gst_analysis": {"udfd": {}, "turnover": "<%= @cell.("Input :I15") %>", "gross_profit": "", "average_purchase_per_supplier": "", "average_sales_per_customer": "", "comments_on_gst": "", "filing_delay_days": "", "gross_profit_cagr": "", "gross_profit_percentage": "", "gross_purchases": "", "gross_sales": "", "input_tax_credit_available": "", "profit_after_gst": "", "profit_after_gst_percentage": "", "revenue_cagr": "", "total_gst_liability": "", "variation_in_gstr1_and_3b": "", "variation_in_itc": ""}},
            {"scheme": "", "gstin": "", "gst_return": "", "return_period_from": "<%= @cell_date.("Input :H16") %>", "return_period_to": "<%= @cell_date.("Input :H16") %>", "return_filing_date": "", "sole_proprietorship_gst_analysis": {"udfd": {}, "turnover": "<%= @cell.("Input :I16") %>", "gross_profit": "", "average_purchase_per_supplier": "", "average_sales_per_customer": "", "comments_on_gst": "", "filing_delay_days": "", "gross_profit_cagr": "", "gross_profit_percentage": "", "gross_purchases": "", "gross_sales": "", "input_tax_credit_available": "", "profit_after_gst": "", "profit_after_gst_percentage": "", "revenue_cagr": "", "total_gst_liability": "", "variation_in_gstr1_and_3b": "", "variation_in_itc": ""}},
            {"scheme": "", "gstin": "", "gst_return": "", "return_period_from": "<%= @cell_date.("Input :H17") %>", "return_period_to": "<%= @cell_date.("Input :H17") %>", "return_filing_date": "", "sole_proprietorship_gst_analysis": {"udfd": {}, "turnover": "<%= @cell.("Input :I17") %>", "gross_profit": "", "average_purchase_per_supplier": "", "average_sales_per_customer": "", "comments_on_gst": "", "filing_delay_days": "", "gross_profit_cagr": "", "gross_profit_percentage": "", "gross_purchases": "", "gross_sales": "", "input_tax_credit_available": "", "profit_after_gst": "", "profit_after_gst_percentage": "", "revenue_cagr": "", "total_gst_liability": "", "variation_in_gstr1_and_3b": "", "variation_in_itc": ""}},
            {"scheme": "", "gstin": "", "gst_return": "", "return_period_from": "<%= @cell_date.("Input :H18") %>", "return_period_to": "<%= @cell_date.("Input :H18") %>", "return_filing_date": "", "sole_proprietorship_gst_analysis": {"udfd": {}, "turnover": "<%= @cell.("Input :I18") %>", "gross_profit": "", "average_purchase_per_supplier": "", "average_sales_per_customer": "", "comments_on_gst": "", "filing_delay_days": "", "gross_profit_cagr": "", "gross_profit_percentage": "", "gross_purchases": "", "gross_sales": "", "input_tax_credit_available": "", "profit_after_gst": "", "profit_after_gst_percentage": "", "revenue_cagr": "", "total_gst_liability": "", "variation_in_gstr1_and_3b": "", "variation_in_itc": ""}}
          ]
        }
      },
      "sole_proprietorship_kyc_info": [
        {
          "udfd": {},
          "document_type": "<%= @cell.("CAM:D18") %>",
          "document_uid": "<%= @cell.("CAM:C18") %>",
          "issued_by": "",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        }
      ],
      "sole_proprietorship_business_info": [
        {
          "udfd": {
            "Assessed Annual Turnover": "<%= @cell.("CAM:E81") %>",
            "Industry": "<%= @cell.("CAM:C17") %>",
            "Primary Area": "<%= @cell.("CAM:C15") %>",
            "Industry Classification": "",
            "USL from promoters": "<%= @cell.("Input :C32") %>",
            "USL to promoters": "<%= @cell.("Input :C44") %>",
            "Business/Income Info": "<%= @cell.("CAM:B54") %>",
            "Locality Type*": "",
            "Type of Structure*": "",
            "Negative-List Activity*": "",
            "Female Member Present": ""
          },
          "business_name": "<%= @cell.("CAM:C8") %>",
          "nature_of_business": "<%= @cell.("CAM:C16") %>",
          "number_of_employees": "<%= @cell.("CAM:F14") |> @to_int.() %>",
          "office_type": "<%= @cell.("CAM:F9") %>",
          "years_in_business": "<%= @cell.("CAM:F12") %>",
          "subprofile": "<%= @cell.("CAM:F18") %>",
          "sole_proprietorship_office_address": [
            {
              "udfd": {},
              "address": "<%= @cell.("CAM:C11") %>",
              "landmark": "<%= @cell.("CAM:F11") %>",
              "district": "",
              "city": "<%= @cell.("CAM:F6") %>",
              "state": "",
              "pincode": "",
              "lat_long": ""
            }
          ]
        }
      ],
      "sole_proprietorship_verification_details": [
        {
          "udfd": {},
          "type_of_verification": "Buyer/Supplier Reference",
          "place_of_verification": "",
          "name_of_person_contacted": "<%= @cell.("CAM:B102") %>",
          "contact_no": "",
          "address_pincode": "",
          "relationship_with_borrowers": "",
          "verified_vintage": "<%= @cell.("CAM:F102") %>",
          "verification_status": "",
          "tpc_reference": "",
          "verification_comments": "<%= @cell.("CAM:E102") %> <%= @cell.("CAM:G102") %>",
          "visit_by": "",
          "visit_on": "<%= @cell_date.("CAM:C6") %>",
          "visit_at": "",
          "verification_by": "",
          "verification_on": ""
        }
      ],
      "sole_proprietorship_credit_info": [
        {
          "udfd": {
            "CMR Rank (1-10)": "<%= @cell.("CAM:F66") %>"
          },
          "credit_bureau": "",
          "credit_score": "<%= @cell.("Liability Sheet:E3") %>",
          "scored_score_date": "",
          "sole_proprietorship_existing_loans": [
            {
              "udfd": {},
              "loan_amount": "<%= @cell.("Liability Sheet:H20") %>",
              "loan_type": "<%= @cell.("Liability Sheet:E20") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "<%= @cell.("Liability Sheet:J20") %>",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Liability Sheet:B20") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Liability Sheet:K20") %>",
              "loan_status": "<%= @cell.("Liability Sheet:O20") %>",
              "loan_subtype": "<%= @cell.("Liability Sheet:F20") %>",
              "monthly_obligations": "<%= @cell.("Liability Sheet:N20") %>",
              "outstanding_amount": "<%= @cell.("Liability Sheet:I20") %>",
              "overdue": "",
              "obligated_for_foir": "",
              "ownership_type": "<%= @cell.("Liability Sheet:G20") %>",
              "repayment_tenure": {}
            },
            {
              "udfd": {},
              "loan_amount": "<%= @cell.("Liability Sheet:H21") %>",
              "loan_type": "<%= @cell.("Liability Sheet:E21") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "<%= @cell.("Liability Sheet:J21") %>",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Liability Sheet:B21") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Liability Sheet:K21") %>",
              "loan_status": "<%= @cell.("Liability Sheet:O21") %>",
              "loan_subtype": "<%= @cell.("Liability Sheet:F21") %>",
              "monthly_obligations": "<%= @cell.("Liability Sheet:N21") %>",
              "outstanding_amount": "<%= @cell.("Liability Sheet:I21") %>",
              "overdue": "",
              "obligated_for_foir": "",
              "ownership_type": "<%= @cell.("Liability Sheet:G21") %>",
              "repayment_tenure": {}
            },
            {
              "udfd": {},
              "loan_amount": "<%= @cell.("Liability Sheet:H22") %>",
              "loan_type": "<%= @cell.("Liability Sheet:E22") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "<%= @cell.("Liability Sheet:J22") %>",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Liability Sheet:B22") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Liability Sheet:K22") %>",
              "loan_status": "<%= @cell.("Liability Sheet:O22") %>",
              "loan_subtype": "<%= @cell.("Liability Sheet:F22") %>",
              "monthly_obligations": "<%= @cell.("Liability Sheet:N22") %>",
              "outstanding_amount": "<%= @cell.("Liability Sheet:I22") %>",
              "overdue": "",
              "obligated_for_foir": "",
              "ownership_type": "<%= @cell.("Liability Sheet:G22") %>",
              "repayment_tenure": {}
            },
            {
              "udfd": {},
              "loan_amount": "<%= @cell.("Liability Sheet:H23") %>",
              "loan_type": "<%= @cell.("Liability Sheet:E23") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "<%= @cell.("Liability Sheet:J23") %>",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Liability Sheet:B23") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Liability Sheet:K23") %>",
              "loan_status": "<%= @cell.("Liability Sheet:O23") %>",
              "loan_subtype": "<%= @cell.("Liability Sheet:F23") %>",
              "monthly_obligations": "<%= @cell.("Liability Sheet:N23") %>",
              "outstanding_amount": "<%= @cell.("Liability Sheet:I23") %>",
              "overdue": "",
              "obligated_for_foir": "",
              "ownership_type": "<%= @cell.("Liability Sheet:G23") %>",
              "repayment_tenure": {}
            },
            {
              "udfd": {},
              "loan_amount": "<%= if @cell.("Liability Sheet:B24") == "", do: "", else: @cell.("Liability Sheet:H24") %>",
              "loan_type": "<%= @cell.("Liability Sheet:E24") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "<%= @cell.("Liability Sheet:J24") %>",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Liability Sheet:B24") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= if @cell.("Liability Sheet:B24") == "", do: "", else: @cell_date.("Liability Sheet:K24") %>",
              "loan_status": "<%= @cell.("Liability Sheet:O24") %>",
              "loan_subtype": "<%= @cell.("Liability Sheet:F24") %>",
              "monthly_obligations": "<%= @cell.("Liability Sheet:N24") %>",
              "outstanding_amount": "<%= @cell.("Liability Sheet:I24") %>",
              "overdue": "",
              "obligated_for_foir": "",
              "ownership_type": "<%= @cell.("Liability Sheet:G24") %>",
              "repayment_tenure": {}
            },
            {
              "udfd": {},
              "loan_amount": "<%= if @cell.("Liability Sheet:B25") == "", do: "", else: @cell.("Liability Sheet:H25") %>",
              "loan_type": "<%= @cell.("Liability Sheet:E25") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "<%= @cell.("Liability Sheet:J25") %>",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Liability Sheet:B25") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= if @cell.("Liability Sheet:B25") == "", do: "", else: @cell_date.("Liability Sheet:K25") %>",
              "loan_status": "<%= @cell.("Liability Sheet:O25") %>",
              "loan_subtype": "<%= @cell.("Liability Sheet:F25") %>",
              "monthly_obligations": "<%= @cell.("Liability Sheet:N25") %>",
              "outstanding_amount": "<%= @cell.("Liability Sheet:I25") %>",
              "overdue": "",
              "obligated_for_foir": "",
              "ownership_type": "<%= @cell.("Liability Sheet:G25") %>",
              "repayment_tenure": {}
            },
            {
              "udfd": {},
              "loan_amount": "<%= if @cell.("Liability Sheet:B26") == "", do: "", else: @cell.("Liability Sheet:H26") %>",
              "loan_type": "<%= @cell.("Liability Sheet:E26") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "<%= @cell.("Liability Sheet:J26") %>",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Liability Sheet:B26") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= if @cell.("Liability Sheet:B26") == "", do: "", else: @cell_date.("Liability Sheet:K26") %>",
              "loan_status": "<%= @cell.("Liability Sheet:O26") %>",
              "loan_subtype": "<%= @cell.("Liability Sheet:F26") %>",
              "monthly_obligations": "<%= @cell.("Liability Sheet:N26") %>",
              "outstanding_amount": "<%= @cell.("Liability Sheet:I26") %>",
              "overdue": "",
              "obligated_for_foir": "",
              "ownership_type": "<%= @cell.("Liability Sheet:G26") %>",
              "repayment_tenure": {}
            },
            {
              "udfd": {},
              "loan_amount": "<%= if @cell.("Liability Sheet:B27") == "", do: "", else: @cell.("Liability Sheet:H27") %>",
              "loan_type": "<%= @cell.("Liability Sheet:E27") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "<%= @cell.("Liability Sheet:J27") %>",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Liability Sheet:B27") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= if @cell.("Liability Sheet:B27") == "", do: "", else: @cell_date.("Liability Sheet:K27") %>",
              "loan_status": "<%= @cell.("Liability Sheet:O27") %>",
              "loan_subtype": "<%= @cell.("Liability Sheet:F27") %>",
              "monthly_obligations": "<%= @cell.("Liability Sheet:N27") %>",
              "outstanding_amount": "<%= @cell.("Liability Sheet:I27") %>",
              "overdue": "",
              "obligated_for_foir": "",
              "ownership_type": "<%= @cell.("Liability Sheet:G27") %>",
              "repayment_tenure": {}
            }
          ]
        }
      ]
    },
    {
      "udfd": {
        "Occupation*": "<%= if @cell.("CAM:D20") == "" do
          ""
        else
          cond do
            String.match?(@cell.("CAM:D28") |> String.downcase(), ~r/non\s*proff?/) -> "Self Employed"
            String.match?(@cell.("CAM:D28") |> String.downcase(), ~r/proff?essional/) -> "Self Employed Professional"
            String.match?(@cell.("CAM:D28") |> String.downcase(), ~r/non-income|non income/) -> "Self Employed"
            true -> @cell.("CAM:D28")
          end
        end %>",
        "Is SEP (Self-Employed Professional)?": "false",
        "Profession": ""
      },
      "name": "<%= @cell.("CAM:D20") %>",
      "email": "",
      "alternate_mobile_number": "",
      "applicant_type": "<%= if @cell.("CAM:D20") == "", do: "", else: "Co-Applicant" %>",
      "current_address_is_permanent_address": "",
      "differently_abled": "",
      "dob": "<%= if @cell.("CAM:D20") == "", do: "", else: @cell_date.("CAM:D21") %>",
      "educational_qualification": "<%= @cell.("CAM:D24") %>",
      "gender": "<%= @cell.("CAM:D29") %>",
      "marital_status": "",
      "mobile_number": "<%= @cell.("CAM:D30") %>",
      "nationality": "",
      "profile_segment": "<%= @cell.("CAM:D28") %>",
      "relationship_with_applicant": "<%= @cell.("CAM:D22") %>",
      "registration_date": "",
      "current_address": {
        "udfd": {},
        "address": "<%= @cell.("CAM:D34") %>",
        "landmark": "",
        "district": "",
        "city": "<%= @cell.("CAM:D37") %>",
        "state": "<%= @cell.("CAM:D39") %>",
        "pincode": "<%= @cell.("CAM:D38") %>",
        "lat_long": ""
      },
      "permanent_address": {
        "udfd": {},
        "address": "<%= @cell.("CAM:D34") %>",
        "landmark": "",
        "district": "",
        "city": "<%= @cell.("CAM:D37") %>",
        "state": "<%= @cell.("CAM:D39") %>",
        "pincode": "<%= @cell.("CAM:D38") %>",
        "lat_long": ""
      },
      "sole_proprietorship_family_info": {
        "udfd": {},
        "accomodation_type": "<%= @cell.("CAM:D35") %>",
        "no_earning_members": "",
        "no_members": "",
        "no_of_dependents": "<%= @cell.("CAM:D32") %>",
        "period_of_stay": "<%= @cell.("CAM:D33") %>",
        "rent_per_month": ""
      },
      "sole_proprietorship_financial_info": {
        "udfd": {},
        "sole_proprietorship_itr_and_financials": [
          {
            "udfd": {},
            "finance_type": "",
            "financial_year": "",
            "sole_proprietorship_itr": {
              "capital_gains": "",
              "gross_total_income": "",
              "house_property": "",
              "salary": "",
              "comments_on_itr_and_audit_report": "",
              "income_from_other_sources": "",
              "itr_filing_date": "",
              "profit_or_gain_from_business_or_profession": "",
              "total_tax_liability": "",
              "itr_form": ""
            },
            "sole_proprietorship_profit_and_loss_account": {
              "udfd": {},
              "total_revenue": "",
              "profit_after_tax": "",
              "cash_profit": "",
              "comments_on_profit_and_loss_account": "",
              "sole_proprietorship_credits": {
                "udfd": {},
                "revenue": "",
                "operating_income": "",
                "non_operating_income": ""
              },
              "sole_proprietorship_debits": {
                "udfd": {},
                "profit_before_tax": "",
                "tax_paid": "",
                "gross_profit": "",
                "admin_expenses": "",
                "bad_debts": "",
                "cogs": "",
                "depreciation_and_amortisation": "",
                "difference_in_inventory": "",
                "direct_expenses": "",
                "ebidta": "",
                "interest_expense": "",
                "other_expenses": "",
                "other_non_cash_expenses": "",
                "purchases": "",
                "total_expenses": ""
              }
            },
            "sole_proprietorship_balance_sheet": {
              "udfd": {},
              "comments_on_balance_sheet": "",
              "total_assets": "",
              "total_liabilities": "",
              "sole_proprietorship_equity": {
                "udfd": {},
                "reserves_and_surplus": "",
                "share_capital": "",
                "total_capital": ""
              },
              "sole_proprietorship_current_assets": {
                "udfd": {},
                "cash_and_cash_equivalents": "",
                "current_investment": "",
                "inventory": "",
                "total_current_assets": "",
                "trade_receivables": ""
              },
              "sole_proprietorship_current_liabilities": {
                "udfd": {},
                "trade_payables": "",
                "other_current_liabilities": "",
                "short_term_borrowings": "",
                "short_term_provision": "",
                "total_current_liabilities": ""
              },
              "sole_proprietorship_non_current_assets": {
                "udfd": {},
                "intangible_assets": "",
                "long_term_loans_and_advances": "",
                "non_current_investments": "",
                "tangible_fixed_assets": "",
                "total_non_current_assets": ""
              },
              "sole_proprietorship_non_current_liabilities": {
                "udfd": {},
                "trade_payables": "",
                "long_term_borrowings": "",
                "long_term_proivisions": "",
                "other_non_current_liabilities": "",
                "total_non_current_liabilities": ""
              }
            }
          }
        ],
        "sole_proprietorship_bank_accounts": [
          {
            "udfd": {},
            "account_holder_name": "",
            "account_number": "",
            "account_type": "",
            "bank_name": "",
            "cc_od_limit": "",
            "repayment_account": "",
            "comments_on_banking": "",
            "sole_proprietorship_banking_analysis": [
              {
                "udfd": {},
                "statement_from": "",
                "statement_to": "",
                "average_bank_balance": "",
                "cc_od_utilization": "",
                "sole_proprietorship_banking_debits": {
                  "udfd": {},
                  "no_of_debit_transactions": "",
                  "cash_withdrawals": "",
                  "contra_debits": "",
                  "credit_reversals": "",
                  "debit_for_investments": "",
                  "interest_paid": "",
                  "loan_repayments_or_emis": "",
                  "net_outflow": "",
                  "no_of_unique_emis": "",
                  "total_debits": ""
                },
                "sole_proprietorship_banking_credits": {
                  "udfd": {},
                  "debit_reversals": "",
                  "no_of_credit_transactions": "",
                  "non_business_credits": "",
                  "total_credits": "",
                  "business_credits": "",
                  "cash_deposits": "",
                  "contra_credits": "",
                  "credit_from_investments": "",
                  "interest_earned": "",
                  "loan_disbursals": ""
                },
                "sole_proprietorship_hygiene_check": {
                  "udfd": {},
                  "no_of_days_limits_overdrawn": "",
                  "no_of_emi_bounces": "",
                  "no_of_iw_cheque_returns": "",
                  "no_of_minimum_balance_charges": "",
                  "no_of_ow_cheque_returns": ""
                }
              }
            ]
          }
        ],
        "sole_proprietorship_other_income_and_expenses": [
          {
            "udfd": {},
            "average_gross_receipts_per_month": "",
            "gross_profit_margin": "",
            "income_document_type": "",
            "income_source": "",
            "net_monthly_income": "",
            "net_profit_margin": "",
            "description": "",
            "average_gross_profit_per_month": "",
            "sole_proprietorship_business_expenses": {
              "udfd": {},
              "expense_description_1": "",
              "monthly_expense_amount_1": "",
              "expense_description_2": "",
              "monthly_expense_amount_2": "",
              "expense_description_3": "",
              "monthly_expense_amount_3": "",
              "expense_description_4": "",
              "monthly_expense_amount_4": "",
              "total_business_expenses": "",
              "purchase_or_input_cost_per_month": "",
              "fixed_business_expense_per_month": "",
              "rental_cost_per_month": ""
            },
            "sole_proprietorship_personal_expenses": {
              "udfd": {},
              "house_rent_per_month": "",
              "children_education_per_month": "",
              "medical_cost_per_month": "",
              "other_personal_expense_per_month": "",
              "total_personal_expense": ""
            }
          }
        ],
        "sole_proprietorship_salary": [
          {
            "udfd": {},
            "net_salary": "",
            "credited_to_bank": "",
            "income_document": "",
            "salary_credit_date": "",
            "gross_fixed_salary": "",
            "variable_salary": ""
          }
        ],
        "sole_proprietorship_gst": {
          "udfd": {},
          "sole_proprietorship_gst_returns": [
            {
              "scheme": "",
              "gstin": "",
              "gst_return": "",
              "return_period_from": "",
              "return_period_to": "",
              "return_filing_date": "",
              "sole_proprietorship_gst_analysis": {
                "udfd": {},
                "gross_profit": "",
                "average_purchase_per_supplier": "",
                "average_sales_per_customer": "",
                "comments_on_gst": "",
                "filing_delay_days": "",
                "gross_profit_cagr": "",
                "gross_profit_percentage": "",
                "gross_purchases": "",
                "gross_sales": "",
                "input_tax_credit_available": "",
                "profit_after_gst": "",
                "profit_after_gst_percentage": "",
                "revenue_cagr": "",
                "total_gst_liability": "",
                "variation_in_gstr1_and_3b": "",
                "variation_in_itc": ""
              }
            }
          ]
        }
      },
      "sole_proprietorship_kyc_info": [
        {
          "udfd": {},
          "document_type": "",
          "document_uid": "",
          "issued_by": "",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        }
      ],
      "sole_proprietorship_business_info": [
        {
          "udfd": {},
          "business_name": "",
          "nature_of_business": "",
          "number_of_employees": "",
          "office_type": "",
          "years_in_business": "",
          "subprofile": "",
          "sole_proprietorship_office_address": [
            {
              "udfd": {},
              "address": "",
              "landmark": "",
              "district": "",
              "city": "",
              "state": "",
              "pincode": "",
              "lat_long": ""
            }
          ]
        }
      ],
      "sole_proprietorship_verification_details": [
        {
          "udfd": {},
          "type_of_verification": "",
          "place_of_verification": "",
          "name_of_person_contacted": "",
          "contact_no": "",
          "address_pincode": "",
          "relationship_with_borrowers": "",
          "verified_vintage": "",
          "verification_status": "",
          "tpc_reference": "",
          "verification_comments": "",
          "visit_by": "",
          "visit_on": "",
          "visit_at": "",
          "verification_by": "",
          "verification_on": ""
        }
      ],
      "sole_proprietorship_credit_info": [
        {
          "udfd": {
            "CMR Rank (1-10)": ""
          },
          "credit_bureau": "",
          "credit_score": "<%= if @cell.("CAM:D20") == "", do: "", else: @cell.("Liability Sheet:F3") %>",
          "scored_score_date": "",
          "sole_proprietorship_existing_loans": [
            {
              "udfd": {},
              "loan_amount": "",
              "loan_type": "",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "",
              "loan_closed_date": "",
              "loan_start_date": "",
              "loan_status": "",
              "loan_subtype": "",
              "monthly_obligations": "",
              "outstanding_amount": "",
              "overdue": "",
              "obligated_for_foir": "",
              "ownership_type": ""
            }
          ]
        }
      ]
    }
  ]
}
"""

info = %{info | extraction_config: template}

info =
  if info.application.gpt_extract do
    check info, "CAM Extraction Completed", :passed, required: true
  else
    check info, "CAM Extraction Failed", :failed, required: true
  end
