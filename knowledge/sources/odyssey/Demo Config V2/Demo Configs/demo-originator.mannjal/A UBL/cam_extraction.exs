info = %{ info | extract_file: "cam.xlsx" }

template = ~S"""
{
  "loan_requirement": {
    "udfd": {
      "Product": "<%= @cell.("cam:B6") %>"
    },
    "applied_loan_amount": "<%= @cell.("cam:B7") %>",
    "applied_loan_tenure": "<%= @cell.("cam:J7") %>",
    "applied_loan_interest": "<%= @cell.("cam:G7") %>",
    "affordable_emi": "<%= @cell.("cam:M7") %>",
    "end_use": "<%= @cell.("cam:M6") %>"
  },
  "sanction_details": {
    "loan_amount": ""
  },
  "sole_proprietorships": [
    {
      "udfd": {
        "Occupation**": "<%= @cell.("cam:K11") %>",
        "Lifestyle Category": "<%= @cell.("cam:N43") %>",
        "Immovable Properties**": "<%= @cell.("cam:F41") %>",
        "Movable Assets**": "<%= @cell.("cam:J41") %>",
        "Electronics / Consumer Durables Assets**": "",
        "Liquid Assets**": "<%= @cell.("cam:N41") %>",
        "Habits of earning members impacting health & finances**": [
        "<%= if @cell.("cam:J43") == "Yes", do: "Smoking", else: "" %>",
        "<%= if @cell.("cam:F43") == "Yes", do: "Alcohol", else: "" %>",
        "<%= if @cell.("cam:H43") == "Yes", do: "Tobacco", else: "" %>",
        "<%= if @cell.("cam:L43") == "Yes", do: "Gambling", else: "" %>"
        ],
        "Locality Type": "<%= @cell.("cam:M23") %>",
        "Type of Structure": "<%= @cell.("cam:L23") %>",
        "Personal & Family Info": "<%= @cell.("cam:B42") %>"
      },
      "name": "<%= @cell.("cam:B11") %>",
      "email": "<%= @cell.("cam:N11") %>",
      "alternate_mobile_number": "",
      "applicant_type": "<%= @cell.("cam:A11") %>",
      "current_address_is_permanent_address": "<%= if @cell.("cam:C24") == true, do: "true", else: "false" %>",
      "differently_abled": "",
      "dob": "<%= @cell_date.("cam:F11") %>",
      "educational_qualification": "",
      "gender": "<%= @cell.("cam:H11") %>",
      "marital_status": "<%= @cell.("cam:J11") %>",
      "mobile_number": "<%= @cell.("cam:L11") %>",
      "nationality": "",
      "profile_segment": "<%= @cell.("cam:K11") %>",
      "relationship_with_applicant": "<%= @cell.("cam:I11") %>",
      "registration_date": "",
      "current_address": {
        "udfd": {},
        "address": "<%= @cell.("cam:B23") %>",
        "landmark": "",
        "district": "<%= @cell.("cam:H23") %>",
        "city": "",
        "state": "",
        "pincode": "<%= @cell.("cam:I23") %>",
        "lat_long": ""
      },
      "permanent_address": {
        "udfd": {},
        "address": "<%= @cell.("cam:B24") %>",
        "landmark": "",
        "district": "<%= @cell.("cam:H23") %>",
        "city": "",
        "state": "",
        "pincode": "<%= @cell.("cam:I23") %>",
        "lat_long": ""
      },
      "sole_proprietorship_family_info": {
        "udfd": {},
        "accomodation_type": "<%= @cell.("cam:K23") %>",
        "no_earning_members": "",
        "no_members": "",
        "no_of_dependents": "",
        "period_of_stay": "<%= @cell.("cam:N23") %>",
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
            "account_holder_name": "<%= @cell.("Sheet2:D56") %>",
            "account_number": "<%= @cell.("Sheet2:B56") %>",
            "account_type": "<%= @cell.("Sheet2:F56") %>",
            "bank_name": "<%= @cell.("Sheet2:A56") %>",
            "account_age": "<%= @cell.("Sheet2:G56") %>",
            "cc_od_limit": "",
            "repayment_account": "",
            "comments_on_banking": "<%= @cell.("Sheet2:B59") %>",
            "sole_proprietorship_banking_analysis": [
              {
                "udfd": {},
                "statement_from": "<%= @cell_date.("Sheet2:J56") %>",
                "statement_to": "<%= @cell_date.("Sheet2:K56") %>",
                "average_bank_balance": "<%= @cell.("Sheet2:H56") %>",
                "last_transaction_date": "<%= @cell_date.("Sheet2:L56") %>",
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
                  "business_credits": "<%= @cell.("Sheet2:I56") %>",
                  "cash_deposits": "",
                  "contra_credits": "",
                  "credit_from_investments": "",
                  "interest_earned": "",
                  "loan_disbursals": ""
                },
                "sole_proprietorship_hygiene_check": {
                  "udfd": {},
                  "no_of_days_limits_overdrawn": "",
                  "no_of_emi_bounces": "<%= @cell.("Sheet2:M56") %>",
                  "no_of_iw_cheque_returns": "<%= @cell.("Sheet2:N56") %>",
                  "no_of_minimum_balance_charges": "",
                  "no_of_ow_cheque_returns": ""
                }
              }
            ]
          },
          {
            "udfd": {},
            "account_holder_name": "<%= @cell.("Sheet2:D57") %>",
            "account_number": "<%= @cell.("Sheet2:B57") %>",
            "account_type": "<%= @cell.("Sheet2:F57") %>",
            "bank_name": "<%= @cell.("Sheet2:A57") %>",
            "account_age": "<%= @cell.("Sheet2:G57") %>",
            "cc_od_limit": "",
            "repayment_account": "",
            "comments_on_banking": "",
            "sole_proprietorship_banking_analysis": [
              {
                "udfd": {},
                "statement_from": "",
                "statement_to": "",
                "average_bank_balance": "<%= @cell.("Sheet2:H57") %>",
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
                  "business_credits": "<%= @cell.("Sheet2:I57") %>",
                  "cash_deposits": "",
                  "contra_credits": "",
                  "credit_from_investments": "",
                  "interest_earned": "",
                  "loan_disbursals": ""
                },
                "sole_proprietorship_hygiene_check": {
                  "udfd": {},
                  "no_of_days_limits_overdrawn": "",
                  "no_of_emi_bounces": "<%= @cell.("Sheet2:M57") %>",
                  "no_of_iw_cheque_returns": "<%= @cell.("Sheet2:N57") %>",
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
            "net_monthly_income": "<%= @cell.("Sheet2:G32") %>",
            "net_profit_margin": "<%= @cell.("Sheet2:H32") %>",
            "description": "",
            "average_gross_profit_per_month": "<%= @cell.("Sheet2:B32") %>",
            "sole_proprietorship_business_expenses": {
              "udfd": {},
              "expense_description_1": "<%= @cell.("Sheet2:A115") %>",
              "monthly_expense_amount_1": "<%= @cell.("Sheet2:B115") %>",
              "expense_description_2": "<%= @cell.("Sheet2:A116") %>",
              "monthly_expense_amount_2": "<%= @cell.("Sheet2:B116") %>",
              "expense_description_3": "<%= @cell.("Sheet2:A117") %>",
              "monthly_expense_amount_3": "<%= @cell.("Sheet2:B117") %>",
              "expense_description_4": "<%= @cell.("Sheet2:A118") %>",
              "monthly_expense_amount_4": "<%= @cell.("Sheet2:B118") %>",
              "total_business_expenses": "<%= @cell.("Sheet2:B124") %>",
              "purchase_or_input_cost_per_month": "",
              "fixed_business_expense_per_month": "",
              "rental_cost_per_month": ""
            },
            "sole_proprietorship_personal_expenses": {
              "udfd": {},
              "house_rent_per_month": "",
              "children_education_per_month": "<%= @cell.("Sheet2:M44") %>",
              "medical_cost_per_month": "<%= @cell.("Sheet2:M45") %>",
              "other_personal_expense_per_month": "<%= @cell.("Sheet2:M49") %>",
              "total_personal_expense": "<%= @cell.("Sheet2:M50") %>"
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
          "document_type": "<%= @cell.("cam:O10") %>",
          "document_uid": "<%= @cell.("cam:O11") %>",
          "issued_by": "",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        }
      ],
      "sole_proprietorship_business_info": [
        {
          "udfd": {
            "Locality Type": "<%= @cell.("cam:M25") %>",
            "Type of Structure": "<%= @cell.("cam:L25") %>",
            "Business/Income Info**": "",
            "Biz vintage proof**": "",
            "Udhyam Number*": "",
            "Incorporation Date*": ""
          },
          "business_name": "<%= @cell.("Sheet2:F2") %>",
          "nature_of_business": "<%= @cell.("Sheet2:B3") %>",
          "number_of_employees": "<%= @cell.("Sheet2:M5") %>",
          "office_type": "",
          "years_in_business": "",
          "subprofile": "",
          "sole_proprietorship_office_address": [
            {
              "udfd": {},
              "address": "<%= @cell.("cam:B25") %>",
              "landmark": "",
              "district": "<%= @cell.("cam:H25") %>",
              "city": "",
              "state": "",
              "pincode": "<%= @cell.("cam:I25") %>",
              "lat_long": ""
            }
          ]
        }
      ],
      "sole_proprietorship_verification_details": [
        {
          "udfd": {},
          "type_of_verification": "<%= @cell.("cam:O112") %>",
          "place_of_verification": "<%= @cell.("Sheet2:J68") %>",
          "name_of_person_contacted": "<%= @cell.("Sheet2:K68") %>",
          "contact_no": "<%= @cell.("Sheet2:C68") %>",
          "address_pincode": "<%= @cell.("Sheet2:F68") %>",
          "relationship_with_borrowers": "<%= @cell.("Sheet2:B68") %>",
          "verified_vintage": "<%= @cell.("Sheet2:E68") %>",
          "verification_status": "<%= @cell.("Sheet2:G68") %>",
          "tpc_reference": "",
          "verification_comments": "<%= @cell.("Sheet2:M68") %>",
          "visit_by": "<%= @cell.("Sheet2:K68") %>",
          "visit_on": "<%= @cell_date.("Sheet2:L68") %>",
          "visit_at": "",
          "verification_by": "",
          "verification_on": ""
        },
        {
          "udfd": {},
          "type_of_verification": "<%= @cell.("cam:O113") %>",
          "place_of_verification": "<%= @cell.("Sheet2:J69") %>",
          "name_of_person_contacted": "<%= @cell.("Sheet2:K69") %>",
          "contact_no": "<%= @cell.("Sheet2:C69") %>",
          "address_pincode": "<%= @cell.("Sheet2:F69") %>",
          "relationship_with_borrowers": "<%= @cell.("Sheet2:B69") %>",
          "verified_vintage": "<%= @cell.("Sheet2:E69") %>",
          "verification_status": "<%= @cell.("Sheet2:G69") %>",
          "tpc_reference": "",
          "verification_comments": "<%= @cell.("Sheet2:M69") %>",
          "visit_by": "<%= @cell.("Sheet2:K69") %>",
          "visit_on": "<%= @cell_date.("Sheet2:L69") %>",
          "visit_at": "",
          "verification_by": "",
          "verification_on": ""
        }
      ],
      "sole_proprietorship_credit_info": [
        {
          "udfd": {},
          "credit_bureau": "<%= if @cell.("cam:M11") == "", do: "", else: "Equifax" %>",
          "credit_score": "<%= @cell.("cam:M11") %>",
          "scored_score_date": "",
          "sole_proprietorship_existing_loans": [
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H40") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C40") %>",
              "loan_type": "<%= @cell.("Sheet2:B40") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A40") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G40") %>",
              "loan_status": "<%= @cell.("Sheet2:J40") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E40") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D40") %>",
              "overdue": "<%= @cell.("Sheet2:I40") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:F40") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H41") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C41") %>",
              "loan_type": "<%= @cell.("Sheet2:B41") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A41") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G41") %>",
              "loan_status": "<%= @cell.("Sheet2:J41") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E41") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D41") %>",
              "overdue": "<%= @cell.("Sheet2:I41") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:F41") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H42") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C42") %>",
              "loan_type": "<%= @cell.("Sheet2:B42") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A42") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G42") %>",
              "loan_status": "<%= @cell.("Sheet2:J42") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E42") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D42") %>",
              "overdue": "<%= @cell.("Sheet2:I42") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:F42") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H43") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C43") %>",
              "loan_type": "<%= @cell.("Sheet2:B43") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A43") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G43") %>",
              "loan_status": "<%= @cell.("Sheet2:J43") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E43") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D43") %>",
              "overdue": "<%= @cell.("Sheet2:I43") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:F43") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H44") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C44") %>",
              "loan_type": "<%= @cell.("Sheet2:B44") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A44") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G44") %>",
              "loan_status": "<%= @cell.("Sheet2:J44") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E44") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D44") %>",
              "overdue": "<%= @cell.("Sheet2:I44") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:F44") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H45") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C45") %>",
              "loan_type": "<%= @cell.("Sheet2:B45") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A45") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G45") %>",
              "loan_status": "<%= @cell.("Sheet2:J45") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E45") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D45") %>",
              "overdue": "<%= @cell.("Sheet2:I45") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:F45") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
                        {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H46") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C46") %>",
              "loan_type": "<%= @cell.("Sheet2:B46") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A46") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G46") %>",
              "loan_status": "<%= @cell.("Sheet2:J46") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E46") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D46") %>",
              "overdue": "<%= @cell.("Sheet2:I46") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:F46") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H47") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C47") %>",
              "loan_type": "<%= @cell.("Sheet2:B47") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A47") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G47") %>",
              "loan_status": "<%= @cell.("Sheet2:J47") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E47") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D47") %>",
              "overdue": "<%= @cell.("Sheet2:I47") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:F47") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H48") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C48") %>",
              "loan_type": "<%= @cell.("Sheet2:B48") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A48") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G48") %>",
              "loan_status": "<%= @cell.("Sheet2:J48") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E48") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D48") %>",
              "overdue": "<%= @cell.("Sheet2:I48") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:F48") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H333") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C333") %>",
              "loan_type": "<%= @cell.("Sheet2:B333") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A333") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G333") %>",
              "loan_status": "<%= @cell.("Sheet2:J333") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E333") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D333") %>",
              "overdue": "<%= @cell.("Sheet2:I333") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:F333") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            }
          ]
        }
      ]
    },
    {
      "udfd": {
        "Occupation**": "<%= @cell.("cam:K12") %>",
        "Locality Type": "<%= @cell.("cam:M26") %>",
        "Type of Structure": "<%= @cell.("cam:L26") %>"
      },
      "name": "<%= @cell.("cam:B12") %>",
      "email": "<%= @cell.("cam:N12") %>",
      "alternate_mobile_number": "",
      "applicant_type": "<%= if @cell.("cam:B12") == "", do: "", else: "Co-Applicant" %>",
      "current_address_is_permanent_address": "<%= if @cell.("cam:C27") == true, do: "true", else: "false" %>",
      "differently_abled": "",
      "dob": "<%= @cell_date.("cam:F12") %>",
      "educational_qualification": "",
      "gender": "<%= @cell.("cam:H12") %>",
      "marital_status": "<%= @cell.("cam:J12") %>",
      "mobile_number": "<%= @cell.("cam:L12") %>",
      "nationality": "",
      "profile_segment": "<%= @cell.("cam:K12") %>",
      "relationship_with_applicant": "<%= @cell.("cam:I12") %>",
      "registration_date": "",
      "current_address": {
        "udfd": {},
        "address": "<%= @cell.("cam:B26") %>",
        "landmark": "",
        "district": "<%= @cell.("cam:H26") %>",
        "city": "",
        "state": "",
        "pincode": "<%= @cell.("cam:I26") %>",
        "lat_long": ""
      },
      "permanent_address": {
        "udfd": {},
        "address": "<%= @cell.("cam:B26") %>",
        "landmark": "",
        "district": "<%= @cell.("cam:H26") %>",
        "city": "",
        "state": "",
        "pincode": "<%= @cell.("cam:I26") %>",
        "lat_long": ""
      },
      "sole_proprietorship_family_info": {
        "udfd": {},
        "accomodation_type": "<%= @cell.("cam:M26") %>",
        "no_earning_members": "",
        "no_members": "",
        "no_of_dependents": "",
        "period_of_stay": "<%= @cell.("cam:N26") %>",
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
          "document_type": "<%= @cell.("cam:O10") %>",
          "document_uid": "<%= @cell.("cam:N12") %>",
          "issued_by": "",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        }
      ],
      "sole_proprietorship_business_info": [
        {
          "udfd": {
            "Business Remarks*": ""
          },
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
          "udfd": {},
          "credit_bureau": "<%= if @cell.("cam:M12") == "", do: "", else: "Equifax" %>",
          "credit_score": "<%= @cell.("cam:M12") %>",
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
            },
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
    },
    {
      "udfd": {
        "Occupation**": "<%= @cell.("cam:K13") %>",
        "Locality Type": "<%= @cell.("cam:M29") %>",
        "Type of Structure": "<%= @cell.("cam:L29") %>"
      },
      "name": "<%= @cell.("cam:B13") %>",
      "email": "<%= @cell.("cam:N13") %>",
      "alternate_mobile_number": "",
      "applicant_type": "<%= if @cell.("cam:B13") == "", do: "", else: "Co-Applicant" %>",
      "current_address_is_permanent_address": "<%= if @cell.("cam:C30") == "Same as current address", do: "true", else: "" %>",
      "differently_abled": "",
      "dob": "<%= @cell_date.("cam:F13") %>",
      "educational_qualification": "",
      "gender": "<%= @cell.("cam:H13") %>",
      "marital_status": "<%= @cell.("cam:J13") %>",
      "mobile_number": "<%= @cell.("cam:L13") %>",
      "nationality": "",
      "profile_segment": "<%= @cell.("cam:K13") %>",
      "relationship_with_applicant": "<%= @cell.("cam:I13") %>",
      "registration_date": "",
      "current_address": {
        "udfd": {},
        "address": "<%= @cell.("cam:B29") %>",
        "landmark": "",
        "district": "<%= @cell.("cam:H29") %>",
        "city": "",
        "state": "",
        "pincode": "<%= @cell.("cam:I29") %>",
        "lat_long": ""
      },
      "permanent_address": {
        "udfd": {},
        "address": "<%= @cell.("cam:B29") %>",
        "landmark": "",
        "district": "<%= @cell.("cam:H29") %>",
        "city": "",
        "state": "",
        "pincode": "<%= @cell.("cam:I29") %>",
        "lat_long": ""
      },
      "sole_proprietorship_family_info": {
        "udfd": {},
        "accomodation_type": "<%= @cell.("cam:M30") %>",
        "no_earning_members": "",
        "no_members": "",
        "no_of_dependents": "",
        "period_of_stay": "<%= @cell.("cam:N30") %>",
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
          "udfd": {
            "Business Remarks*": ""
          },
          "business_name": "",
          "nature_of_business": "",
          "number_of_employees": "",
          "office_type": "",
          "years_in_business": "",
          "subprofile": "",
          "sole_proprietorship_office_address": [
            {
              "udfd": {},
              "address": "<%= @cell.("cam:B31") %>",
              "landmark": "",
              "district": "<%= @cell.("cam:H31") %>",
              "city": "",
              "state": "",
              "pincode": "<%= @cell.("cam:I31") %>",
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
          "udfd": {},
          "credit_bureau": "<%= if @cell.("cam:M13") == "", do: "", else: "Equifax" %>",
          "credit_score": "<%= @cell.("cam:M13") %>",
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
            },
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
    },
    {
      "udfd": {
        "Occupation**": "<%= @cell.("cam:K14") %>",
        "Locality Type": "<%= @cell.("cam:M32") %>",
        "Type of Structure": "<%= @cell.("cam:L32") %>"
      },
      "name": "<%= @cell.("cam:B14") %>",
      "email": "<%= @cell.("cam:N14") %>",
      "alternate_mobile_number": "",
      "applicant_type": "<%= if @cell.("cam:B14") == "", do: "", else: "Co-Applicant" %>",
      "current_address_is_permanent_address": "<%= if @cell.("cam:C33") == "Same as current address", do: "true", else: "" %>",
      "differently_abled": "",
      "dob": "<%= @cell_date.("cam:F14") %>",
      "educational_qualification": "",
      "gender": "<%= @cell.("cam:H14") %>",
      "marital_status": "<%= @cell.("cam:J14") %>",
      "mobile_number": "<%= @cell.("cam:L14") %>",
      "nationality": "",
      "profile_segment": "<%= @cell.("cam:K14") %>",
      "relationship_with_applicant": "<%= @cell.("cam:I14") %>",
      "registration_date": "",
      "current_address": {
        "udfd": {},
        "address": "<%= @cell.("cam:B32") %>",
        "landmark": "",
        "district": "<%= @cell.("cam:H32") %>",
        "city": "",
        "state": "",
        "pincode": "<%= @cell.("cam:I32") %>",
        "lat_long": ""
      },
      "permanent_address": {
        "udfd": {},
        "address": "<%= @cell.("cam:B32") %>",
        "landmark": "",
        "district": "<%= @cell.("cam:H32") %>",
        "city": "",
        "state": "",
        "pincode": "<%= @cell.("cam:I32") %>",
        "lat_long": ""
      },
      "sole_proprietorship_family_info": {
        "udfd": {},
        "accomodation_type": "<%= @cell.("cam:M33") %>",
        "no_earning_members": "",
        "no_members": "",
        "no_of_dependents": "",
        "period_of_stay": "<%= @cell.("cam:N33") %>",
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
          "udfd": {
            "Business Remarks*": ""
          },
          "business_name": "",
          "nature_of_business": "",
          "number_of_employees": "",
          "office_type": "",
          "years_in_business": "",
          "subprofile": "",
          "sole_proprietorship_office_address": [
            {
              "udfd": {},
              "address": "<%= @cell.("cam:B34") %>",
              "landmark": "",
              "district": "<%= @cell.("cam:H34") %>",
              "city": "",
              "state": "",
              "pincode": "<%= @cell.("cam:I34") %>",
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
          "udfd": {},
          "credit_bureau": "<%= if @cell.("cam:M14") == "", do: "", else: "Equifax" %>",
          "credit_score": "<%= @cell.("cam:M14") %>",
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
            },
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

info = %{ info | extraction_config: template}

info = if info.application.gpt_extract do
  check info, "CAM Extraction Completed", :passed, required: true
else
  check info, "CAM Extraction In Progress", :pending, required: true
end
