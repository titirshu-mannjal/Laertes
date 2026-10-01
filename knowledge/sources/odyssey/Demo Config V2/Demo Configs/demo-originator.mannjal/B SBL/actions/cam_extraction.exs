info = %{ info | extract_file: "cam.xlsx" }

template = ~S"""
{
  "loan_requirement": {
    "udfd": {
      "Product**": "<%= @cell.("cam:B6") %>"
    },
    "applied_loan_amount": "<%= @cell.("cam:B7") %>",
    "applied_loan_tenure": "<%= @cell.("cam:J7") %>",
    "applied_loan_interest": "<%= @cell.("cam:G7") %>",
    "affordable_emi": "<%= @cell.("cam:M7") %>",
    "end_use": "<%= @cell.("cam:M6") %>"
  },
  "property_info": {
    "cost_of_land": "<%= @cell.("cam:B57") %>",
    "distress_value": "<%= @cell.("cam:B62") %>",
    "property_age": "<%= @cell.("cam:B64") %>"
  },
  "sole_proprietorships": [
    {
      "udfd": {
        "Occupation**": "<%= @cell.("cam:K11") %>",
        "Lifestyle Category**": "<%= @cell.("cam:N43") %>",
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
        "Locality Type**": "<%= @cell.("cam:M23") %>",
        "Type of Structure**": "<%= @cell.("cam:L23") %>",
        "Personal & Family Info**": "<%= @cell.("cam:B42") %>"
      },
      "name": "<%= @cell.("cam:B11") %>",
      "email": "<%= @cell.("cam:N11") %>",
      "alternate_mobile_number": "",
      "applicant_type": "<%= @cell.("cam:A11") %>",
      "current_address_is_permanent_address": "<%= if @cell.("cam:B24") == "Same as current address", do: "true", else: @cell.("cam:B24") %>",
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
        "address": "<%= @cell.("cam:D24") %>",
        "landmark": "",
        "district": "<%= @cell.("cam:H24") %>",
        "city": "",
        "state": "",
        "pincode": "<%= @cell.("cam:I24") %>",
        "lat_long": ""
      },
      "sole_proprietorship_family_info": {
        "udfd": {},
        "accomodation_type": "<%= @cell.("cam:K23") %>",
        "no_earning_members": "2",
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
            "account_holder_name": "<%= @cell.("cam:D100") %>",
            "account_number": "<%= @cell.("cam:B100") %>",
            "account_type": "<%= @cell.("cam:F100") %>",
            "bank_name": "<%= @cell.("cam:A100") %>",
            "account_age": "<%= @cell.("cam:G100") %>",
            "cc_od_limit": "",
            "repayment_account": "",
            "comments_on_banking": "<%= @cell.("cam:B103") %>",
            "sole_proprietorship_banking_analysis": [
              {
                "udfd": {},
                "statement_from": "<%= @cell_date.("cam:J100") %>",
                "statement_to": "<%= @cell_date.("cam:K100") %>",
                "average_bank_balance": "<%= @cell.("cam:H100") %>",
                "last_transaction_date": "<%= @cell_date.("cam:L100") %>",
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
                  "business_credits": "<%= @cell.("cam:I100") %>",
                  "cash_deposits": "",
                  "contra_credits": "",
                  "credit_from_investments": "",
                  "interest_earned": "",
                  "loan_disbursals": ""
                },
                "sole_proprietorship_hygiene_check": {
                  "udfd": {},
                  "no_of_days_limits_overdrawn": "",
                  "no_of_emi_bounces": "<%= @cell.("cam:M100") %>",
                  "no_of_iw_cheque_returns": "<%= @cell.("cam:N100") %>",
                  "no_of_minimum_balance_charges": "",
                  "no_of_ow_cheque_returns": ""
                }
              }
            ]
          },
          {
            "udfd": {},
            "account_holder_name": "<%= @cell.("cam:D101") %>",
            "account_number": "<%= @cell.("cam:B101") %>",
            "account_type": "<%= @cell.("cam:F101") %>",
            "bank_name": "<%= @cell.("cam:A101") %>",
            "account_age": "<%= @cell.("cam:G101") %>",
            "cc_od_limit": "",
            "repayment_account": "",
            "comments_on_banking": "",
            "sole_proprietorship_banking_analysis": [
              {
                "udfd": {},
                "statement_from": "",
                "statement_to": "",
                "average_bank_balance": "<%= @cell.("cam:H101") %>",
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
                  "business_credits": "<%= @cell.("cam:I101") %>",
                  "cash_deposits": "",
                  "contra_credits": "",
                  "credit_from_investments": "",
                  "interest_earned": "",
                  "loan_disbursals": ""
                },
                "sole_proprietorship_hygiene_check": {
                  "udfd": {},
                  "no_of_days_limits_overdrawn": "",
                  "no_of_emi_bounces": "<%= @cell.("cam:M101") %>",
                  "no_of_iw_cheque_returns": "<%= @cell.("cam:N101") %>",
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
            "net_monthly_income": "<%= @cell.("cam:G76") %>",
            "net_profit_margin": "<%= @cell.("cam:H76") %>",
            "description": "",
            "average_gross_profit_per_month": "<%= @cell.("cam:B76") %>",
            "sole_proprietorship_business_expenses": {
              "udfd": {},
              "expense_description_1": "<%= @cell.("cam:A160") %>",
              "monthly_expense_amount_1": "<%= @cell.("cam:B160") %>",
              "expense_description_2": "<%= @cell.("cam:A161") %>",
              "monthly_expense_amount_2": "<%= @cell.("cam:B161") %>",
              "expense_description_3": "<%= @cell.("cam:A162") %>",
              "monthly_expense_amount_3": "<%= @cell.("cam:B162") %>",
              "expense_description_4": "<%= @cell.("cam:A163") %>",
              "monthly_expense_amount_4": "<%= @cell.("cam:B163") %>",
              "total_business_expenses": "<%= @cell.("cam:B168") %>",
              "purchase_or_input_cost_per_month": "",
              "fixed_business_expense_per_month": "",
              "rental_cost_per_month": ""
            },
            "sole_proprietorship_personal_expenses": {
              "udfd": {},
              "house_rent_per_month": "",
              "children_education_per_month": "<%= @cell.("cam:M88") %>",
              "medical_cost_per_month": "<%= @cell.("cam:M89") %>",
              "other_personal_expense_per_month": "<%= @cell.("cam:M93") %>",
              "total_personal_expense": "<%= @cell.("cam:M94") %>"
            }
          }
        ],
        "sole_proprietorship_salary": [
          {
            "udfd": {},
            "net_salary": "<%= @cell.("cam:L70") %>",
            "credited_to_bank": "<%= if @cell.("cam:N70") == "Yes", do: "true", else: "" %>",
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
            "Locality Type**": "<%= @cell.("cam:M25") %>",
            "Type of Structure**": "<%= @cell.("cam:L25") %>",
            "Business/Income Info**": "<%= @cell.("cam:B73") %>",
            "Biz vintage proof**": "<%= @cell.("cam:N46") %>",
            "Udhyam Number*": "<%= @cell.("cam:J46") %>",
            "Incorporation Date*": "<%= @cell.("cam:L46") %>"
          },
          "business_name": "<%= @cell.("cam:F46") %>",
          "nature_of_business": "<%= @cell.("cam:F46") %>",
          "number_of_employees": "<%= @cell.("cam:M49") %>",
          "office_type": "<%= @cell.("cam:K25") %>",
          "years_in_business": "<%= @cell.("cam:N25") %>",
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
          "type_of_verification": "",
          "place_of_verification": "<%= @cell.("cam:J112") %>",
          "name_of_person_contacted": "<%= @cell.("cam:A112") %>",
          "contact_no": "<%= @cell.("cam:C112") %>",
          "address_pincode": "<%= @cell.("cam:F112") %>",
          "relationship_with_borrowers": "<%= @cell.("cam:B112") %>",
          "verified_vintage": "<%= @cell.("cam:E112") %>",
          "verification_status": "<%= @cell.("cam:Q11") %>",
          "tpc_reference": "",
          "verification_comments": "<%= @cell.("cam:B115") %>",
          "visit_by": "<%= @cell.("cam:K112") %>",
          "visit_on": "<%= @cell_date.("cam:L112") %>",
          "visit_at": "",
          "verification_by": "",
          "verification_on": ""
        },
        {
          "udfd": {},
          "type_of_verification": "",
          "place_of_verification": "<%= @cell.("cam:J113") %>",
          "name_of_person_contacted": "<%= @cell.("cam:A113") %>",
          "contact_no": "<%= @cell.("cam:C113") %>",
          "address_pincode": "<%= @cell.("cam:F113") %>",
          "relationship_with_borrowers": "<%= @cell.("cam:B113") %>",
          "verified_vintage": "<%= @cell.("cam:E113") %>",
          "verification_status": "<%= @cell.("cam:Q11") %>",
          "tpc_reference": "",
          "verification_comments": "<%= @cell.("cam:A116") %>",
          "visit_by": "<%= @cell.("cam:K113") %>",
          "visit_on": "<%= @cell_date.("cam:L113") %>",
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
              "Balance Tenure*": "<%= @cell.("cam:H84") %>"
              },
              "loan_amount": "<%= @cell.("cam:C84") %>",
              "loan_type": "<%= @cell.("cam:B84") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("cam:A84") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("cam:G84") %>",
              "loan_status": "<%= @cell.("cam:J84") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("cam:E84") %>",
              "outstanding_amount": "<%= @cell.("cam:D84") %>",
              "overdue": "<%= @cell.("cam:I84") %>",
              "obligated_for_foir": "<%= if @cell.("cam:F84") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure*": "<%= @cell.("cam:B85") %>"
              },
              "loan_amount": "<%= @cell.("cam:C85") %>",
              "loan_type": "<%= @cell.("cam:B85") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("cam:A85") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("cam:G85") %>",
              "loan_status": "<%= @cell.("cam:J85") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("cam:E85") %>",
              "outstanding_amount": "<%= @cell.("cam:D85") %>",
              "overdue": "<%= @cell.("cam:I85") %>",
              "obligated_for_foir": "<%= if @cell.("cam:F85") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure*": "<%= @cell.("cam:B86") %>"
              },
              "loan_amount": "<%= @cell.("cam:C86") %>",
              "loan_type": "<%= @cell.("cam:B86") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("cam:A86") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("cam:G86") %>",
              "loan_status": "<%= @cell.("cam:J86") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("cam:E86") %>",
              "outstanding_amount": "<%= @cell.("cam:D86") %>",
              "overdue": "<%= @cell.("cam:I86") %>",
              "obligated_for_foir": "<%= if @cell.("cam:F86") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure*": "<%= @cell.("cam:B87") %>"
              },
              "loan_amount": "<%= @cell.("cam:C87") %>",
              "loan_type": "<%= @cell.("cam:B87") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("cam:A87") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("cam:G87") %>",
              "loan_status": "<%= @cell.("cam:J87") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("cam:E87") %>",
              "outstanding_amount": "<%= @cell.("cam:D87") %>",
              "overdue": "<%= @cell.("cam:I87") %>",
              "obligated_for_foir": "<%= if @cell.("cam:F87") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure*": "<%= @cell.("cam:B88") %>"
              },
              "loan_amount": "<%= @cell.("cam:C88") %>",
              "loan_type": "<%= @cell.("cam:B88") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("cam:A88") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("cam:G88") %>",
              "loan_status": "<%= @cell.("cam:J88") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("cam:E88") %>",
              "outstanding_amount": "<%= @cell.("cam:D88") %>",
              "overdue": "<%= @cell.("cam:I88") %>",
              "obligated_for_foir": "<%= if @cell.("cam:F88") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure*": "<%= @cell.("cam:B89") %>"
              },
              "loan_amount": "<%= @cell.("cam:C89") %>",
              "loan_type": "<%= @cell.("cam:B89") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("cam:A89") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("cam:G89") %>",
              "loan_status": "<%= @cell.("cam:J89") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("cam:E89") %>",
              "outstanding_amount": "<%= @cell.("cam:D89") %>",
              "overdue": "<%= @cell.("cam:I89") %>",
              "obligated_for_foir": "<%= if @cell.("cam:F89") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
                        {
              "udfd": {
              "Balance Tenure*": "<%= @cell.("cam:B90") %>"
              },
              "loan_amount": "<%= @cell.("cam:C90") %>",
              "loan_type": "<%= @cell.("cam:B90") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("cam:A90") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("cam:G90") %>",
              "loan_status": "<%= @cell.("cam:J90") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("cam:E90") %>",
              "outstanding_amount": "<%= @cell.("cam:D90") %>",
              "overdue": "<%= @cell.("cam:I90") %>",
              "obligated_for_foir": "<%= if @cell.("cam:F90") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure*": "<%= @cell.("cam:B91") %>"
              },
              "loan_amount": "<%= @cell.("cam:C91") %>",
              "loan_type": "<%= @cell.("cam:B91") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("cam:A91") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("cam:G91") %>",
              "loan_status": "<%= @cell.("cam:J91") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("cam:E91") %>",
              "outstanding_amount": "<%= @cell.("cam:D91") %>",
              "overdue": "<%= @cell.("cam:I91") %>",
              "obligated_for_foir": "<%= if @cell.("cam:F91") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure*": "<%= @cell.("cam:B92") %>"
              },
              "loan_amount": "<%= @cell.("cam:C92") %>",
              "loan_type": "<%= @cell.("cam:B92") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("cam:A92") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("cam:G92") %>",
              "loan_status": "<%= @cell.("cam:J92") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("cam:E92") %>",
              "outstanding_amount": "<%= @cell.("cam:D92") %>",
              "overdue": "<%= @cell.("cam:I92") %>",
              "obligated_for_foir": "<%= if @cell.("cam:F92") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure*": "<%= @cell.("cam:B93") %>"
              },
              "loan_amount": "<%= @cell.("cam:C93") %>",
              "loan_type": "<%= @cell.("cam:B93") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("cam:A93") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("cam:G93") %>",
              "loan_status": "<%= @cell.("cam:J93") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("cam:E93") %>",
              "outstanding_amount": "<%= @cell.("cam:D93") %>",
              "overdue": "<%= @cell.("cam:I93") %>",
              "obligated_for_foir": "<%= if @cell.("cam:F93") == "Yes", do: "true", else: "false" %>",
              "ownership_type": ""
            }
          ]
        }
      ]
    },
    {
      "udfd": {
        "Occupation**": "<%= @cell.("cam:K12") %>",
        "Locality Type**": "<%= @cell.("cam:M26") %>",
        "Type of Structure**": "<%= @cell.("cam:L26") %>"
      },
      "name": "<%= @cell.("cam:B12") %>",
      "email": "<%= @cell.("cam:O12") %>",
      "alternate_mobile_number": "",
      "applicant_type": "<%= if @cell.("cam:B12") == "", do: "", else: "Co-Applicant" %>",
      "current_address_is_permanent_address": "<%= if @cell.("cam:C27") == "Same as current address", do: "true", else: "false" %>",
      "differently_abled": "",
      "dob": "<%= @cell_date.("cam:F12") %>",
      "educational_qualification": "",
      "gender": "<%= @cell.("cam:H12") %>",
      "marital_status": "<%= @cell.("cam:J12") %>",
      "mobile_number": "<%= @cell.("cam:M12") %>",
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
        "address": "<%= @cell.("cam:B27") %>",
        "landmark": "",
        "district": "<%= @cell.("cam:H27") %>",
        "city": "",
        "state": "",
        "pincode": "<%= @cell.("cam:I27") %>",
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
          "document_uid": "<%= @cell.("cam:O12") %>",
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
        "Locality Type**": "<%= @cell.("cam:M29") %>",
        "Type of Structure**": "<%= @cell.("cam:L29") %>"
      },
      "name": "<%= @cell.("cam:B13") %>",
      "email": "<%= @cell.("cam:O13") %>",
      "alternate_mobile_number": "",
      "applicant_type": "<%= if @cell.("cam:B13") == "", do: "", else: "Co-Applicant" %>",
      "current_address_is_permanent_address": "<%= if @cell.("cam:C30") == "Same as current address", do: "true", else: "" %>",
      "differently_abled": "",
      "dob": "<%= @cell_date.("cam:F13") %>",
      "educational_qualification": "",
      "gender": "<%= @cell.("cam:H13") %>",
      "marital_status": "<%= @cell.("cam:J13") %>",
      "mobile_number": "<%= @cell.("cam:M13") %>",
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
        "address": "<%= @cell.("cam:B30") %>",
        "landmark": "",
        "district": "<%= @cell.("cam:H30") %>",
        "city": "",
        "state": "",
        "pincode": "<%= @cell.("cam:I30") %>",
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
        "Locality Type**": "<%= @cell.("cam:M32") %>",
        "Type of Structure**": "<%= @cell.("cam:L32") %>"
      },
      "name": "<%= @cell.("cam:B14") %>",
      "email": "<%= @cell.("cam:O14") %>",
      "alternate_mobile_number": "",
      "applicant_type": "<%= if @cell.("cam:B14") == "", do: "", else: "Co-Applicant" %>",
      "current_address_is_permanent_address": "<%= if @cell.("cam:C33") == "Same as current address", do: "true", else: "" %>",
      "differently_abled": "",
      "dob": "<%= @cell_date.("cam:F14") %>",
      "educational_qualification": "",
      "gender": "<%= @cell.("cam:H14") %>",
      "marital_status": "<%= @cell.("cam:J14") %>",
      "mobile_number": "<%= @cell.("cam:M14") %>",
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
        "address": "<%= @cell.("cam:B33") %>",
        "landmark": "",
        "district": "<%= @cell.("cam:H33") %>",
        "city": "",
        "state": "",
        "pincode": "<%= @cell.("cam:I33") %>",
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
