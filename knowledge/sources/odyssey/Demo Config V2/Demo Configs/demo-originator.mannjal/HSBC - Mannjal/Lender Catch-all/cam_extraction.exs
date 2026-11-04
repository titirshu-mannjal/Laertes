info = %{ info | extract_file: "Input Sheet.xlsx" }

template = ~S"""
{
  "loan_requirement": {
    "udfd": {},
    "applied_loan_amount": "<%= @cell.("EntityInfo:B207") %>",
    "applied_loan_tenure": "<%= @cell.("EntityInfo:D207") %>",
    "applied_loan_interest": "<%= @cell.("EntityInfo:B208") %>",
    "affordable_emi": "<%= @cell.("EntityInfo:D208") %>",
    "end_use": "<%= @cell.("EntityInfo:B209") %>"
  },

  "companies": [
    {
      "udfd": {
        "IE Code": "<%= @cell.("EntityInfo:C64") %>"
      },
      "name": "<%= @cell.("EntityInfo:C58") %>",
      "email": "<%= @cell.("EntityInfo:C59") %>",
      "alternate_mobile_number": "<%= @cell.("EntityInfo:C60") %>",
      "applicant_type": "<%= @cell.("EntityInfo:C61") %>",
      "mobile_number": "<%= @cell.("EntityInfo:C62") %>",
      "registration_date": "<%= (fn date -> if date, do: date, else: "" end).(@cell_date.("EntityInfo:C63")) %>",
      "attachments": "<%= @cell.("EntityInfo:C65") %>",
      "ownership_info": [
        {
          "udfd": {
          "Comments on ownership": "",
          "Number of shares": "",
          "Type of Shares": ""
          },
          "name": "<%= @cell.("EntityInfo:A18") %>",
          "share_in_profit": "<%= @cell.("EntityInfo:D18") %>",
          "owner_type": "<%= @cell.("EntityInfo:C18") %>"
        },
        {
          "udfd": {
          "Number of shares": "",
          "Type of Shares": ""
          },
          "name": "<%= @cell.("EntityInfo:A19") %>",
          "share_in_profit": "<%= @cell.("EntityInfo:D19") %>",
          "owner_type": "<%= @cell.("EntityInfo:C19") %>"
        },
        {
          "udfd": {
          "Number of shares": "<%= @cell.("EntityInfo:I20") %>",
          "Type of Shares": "<%= @cell.("EntityInfo:H20") %>"
          },
          "name": "<%= @cell.("EntityInfo:A20") %>",
          "share_in_profit": "<%= @cell.("EntityInfo:D20") %>",
          "owner_type": "<%= @cell.("EntityInfo:C20") %>"
        }
      ],
      "company_kyc_info": [
        {
          "udfd": {},
          "document_type": "GST",
          "document_uid": "<%= @cell.("EntityInfo:C67") %>",
          "document_uid_v1": "",
          "issued_by": "",
          "issuing_date": "",
          "verification_status": "Yes",
          "verifier_remarks": "",
          "valid_till": "",
          "last_renewal_date": ""
        },
        {
          "udfd": {},
          "document_type": "PAN",
          "document_uid": "<%= @cell.("EntityInfo:C87") %>",
          "document_uid_v1": "",
          "issued_by": "",
          "issuing_date": "",
          "verification_status": "Yes",
          "verifier_remarks": "",
          "valid_till": "",
          "last_renewal_date": ""
        },
        {
          "udfd": {},
          "document_type": "Udhyam",
          "document_uid": "<%= @cell.("EntityInfo:C97") %>",
          "document_uid_v1": "",
          "issued_by": "",
          "issuing_date": "",
          "verification_status": "Yes",
          "verifier_remarks": "",
          "valid_till": "",
          "last_renewal_date": ""
        }
      ],
      "company_business_info": [
        {
          "udfd": {
          "Comments on Business": "<%= @cell.("EntityInfo:C25") %>",
          "Comments on Products & Services": "<%= @cell.("EntityInfo:C26") %>",
          "Products": "",
          "Services": "<%= @cell.("EntityInfo:C26") %>"
          },
          "business_name": "<%= @cell.("EntityInfo:C67") %>",
          "nature_of_business": "<%= @cell.("EntityInfo:C68") %>",
          "number_of_employees": "<%= @cell.("EntityInfo:C69") %>",
          "office_type": "<%= @cell.("EntityInfo:C70") %>",
          "years_in_business": "<%= @cell.("EntityInfo:C71") %>",
          "subprofile": "<%= @cell.("EntityInfo:C72") %>",
          "company_office_address": [
            {
              "udfd": {},
              "address_type": "Registered Address",
              "address": "<%= @cell.("EntityInfo:C11") %>",
              "landmark": "",
              "district": "",
              "city": "",
              "state": "",
              "pincode": "",
              "lat_long": ""
            },
            {
              "udfd": {},
              "address_type": "",
              "address": "",
              "landmark": "",
              "district": "",
              "city": "",
              "state": "",
              "pincode": "",
              "lat_long": ""
            },
            {
              "udfd": {},
              "address_type": "",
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
"company_credit_info": [
  {
    "udfd": {
      "Bureau Response*": "<%= @cell.("EntityInfo:C109") %>",
      "History*": "<%= @cell.("EntityInfo:C110") %>",
      "Write-off / DBT / LSS / settled OR Account is > 90 dpd*": "<%= @cell.("EntityInfo:C111") %>",
      "No of times Overdue > 30 dpd < 90 dpd over last 12m*": "<%= @cell.("EntityInfo:C112") %>",
      "No of times >0 DPD over last 6 months*": "<%= @cell.("EntityInfo:C113") %>",
      "Suite Filed (SF), Willful Default (WD) etc over 36 months*": "<%= @cell.("EntityInfo:C114") %>",
      "Overall Grid*": "<%= @cell.("EntityInfo:C115") %>",
      "Highest Sanction Limit*": "<%= @cell.("EntityInfo:C116") %>",
      "Bureau Score*": "<%= @cell.("EntityInfo:C117") %>",
      "Highest Sanctioned Limit Multiplier*": "<%= @cell.("EntityInfo:C118") %>",
      "Highest Sanction Limit * Highest Sanctioned Limit Multiplier*": "<%= @cell.("EntityInfo:C119") %>",
      "Verification Status*": "<%= @cell.("EntityInfo:C120") %>",
      "Verifier Remarks*": "<%= @cell.("EntityInfo:C121") %>"
    },
    "credit_bureau": "<%= @cell.("EntityInfo:C106") %>",
    "credit_score": "<%= @cell.("EntityInfo:C107") %>",
    "scored_score_date": "<%= (fn date -> if date, do: date, else: "" end).(@cell_date.("EntityInfo:C108")) %>",
    "attachments": "<%= @cell.("EntityInfo:C122") %>",
    "company_existing_loans": [
      {
        "udfd": {},
        "loan_type": "",
        "loan_subtype": "",
        "lender_name": "",
        "loan_amount": "<%= @cell.("EntityInfo:C116") %>",
        "outstanding_amount": "",
        "overdue": "",
        "monthly_obligations": "",
        "loan_start_date": "",
        "last_report_date": "",
        "loan_closed_date": "",
        "loan_status": "",
        "ownership_type": "",
        "repayment_tenure": {},
        "term_frequency": {},
        "asset_classification": "",
        "dpd_over_30_in_12m": "",
        "dpd_over_90_in_36m": "",
        "interest_rate": ""
      }
    ]
  }
],
      "company_verification_details": [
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
      "company_financial_info": {
        "udfd": {},
        "company_itr_and_financials": [
          {
            "udfd": {},
            "financial_year": "<%= @cell_date.("Form-II:E9") |> then(fn date -> cond do date == nil or date == "" -> ""; is_map(date) -> Map.get(date, :year) || ""; is_binary(date) -> String.slice(date, 0, 4); true -> date end end) %>",
            "finance_type": "",
            "company_itr": {
              "udfd": {},
              "itr_filing_date": "",
              "profit_or_gain_from_business_or_profession": "",
              "capital_gains": "",
              "income_from_other_sources": "",
              "gross_total_income": "",
              "total_tax_liability": "",
              "comments_on_itr_and_audit_report": ""
            },
            "company_profit_and_loss_account": {
              "udfd": {},
              "total_revenue": "",
              "profit_after_tax": "",
              "cash_profit": "",
              "comments_on_profit_and_loss_account": "",
              "gross_profit_ratio": "",
              "ebitda_ratio": "",
              "operating_income_ratio": "",
              "income_before_tax_ratio": "",
              "net_income_ratio": "",
              "eps_diluted": "",
              "weighted_average_shares": "",
              "weighted_average_shares_diluted": "",
              "company_credits": {
                "udfd": {},
                "revenue": "",
                "operating_income": "",
                "non_operating_income": "",
                "domestic_sales": "<%= @cell.("Form-II:E11") %>",
                "export_sales": "<%= @cell.("Form-II:E12") %>",
                "other_operating_revenue_income": "<%= @cell.("Form-II:E13") %>",
                "exchange_fluctuation": "<%= @cell.("Form-II:E49") %>",
                "miscellaneous_income": "<%= @cell.("Form-II:E50") %>",
                "interest_income": "<%= @cell.("Form-II:E51") %>",
                "profit_on_sale_of_fixed_assets": "<%= @cell.("Form-II:E52") %>",
                "research_and_development_expenses": "",
                "total_other_income": "<%= @cell.("Form-II:E53") %>"
              },
              "company_debits": {
                "udfd": {},
                "purchases": "",
                "difference_in_inventory": "",
                "direct_expenses": "",
                "admin_expenses": "",
                "other_expenses": "",
                "director_remuneration": "",
                "interest_expense": "",
                "interest_paid_to_directors": "",
                "depreciation_and_amortisation": "",
                "bad_debts": "",
                "other_non_cash_expenses": "",
                "preliminary_or_pre_operative_expenses": "",
                "total_expenses": "",
                "profit_before_tax": "",
                "tax_paid": "",
                "cogs": "",
                "gross_profit": "",
                "ebidta": "",
                "imported_raw_materials": "<%= @cell.("Form-II:E23") %>",
                "indigenious_raw_materials": "<%= @cell.("Form-II:E24") %>",
                "power_and_fuel": "<%= @cell.("Form-II:E28") %>",
                "direct_labour_factory_wages_salaries": "<%= @cell.("Form-II:E29") %>",
                "other_manufacturing_expenses": "<%= @cell.("Form-II:E30") %>",
                "product_costs": "<%= @cell.("Form-II:E32") %>",
                "opening_stock_in_process": "<%= @cell.("Form-II:E34") %>",
                "closing_stock_in_process": "<%= @cell.("Form-II:E36") %>",
                "opening_finished_goods": "<%= @cell.("Form-II:E38") %>",
                "closing_finished_goods": "<%= @cell.("Form-II:E40") %>",
                "selling_general_and_administrative_expenses": "<%= @cell.("Form-II:E43") %>",
                "prior_period_expenses": "<%= @cell.("Form-II:E55") %>",
                "indirect_taxes_gst": "",
                "provision_for_taxation": "",
                "equity_dividend_paid": "",
                "dividend_percentage": "",
                "selling_and_marketing_expenses": ""
              }
            },
            "company_balance_sheet": {
              "udfd": {},
              "comments_on_balance_sheet": "",
              "total_assets": "",
              "total_liabilities": "",
              "company_equity": {
                "udfd": {},
                "share_capital": "",
                "reserves_and_surplus": "<%= @cell.("Form-III:E54") %>",
                "total_equity_and_reserves": "",
                "general_reserve": "<%= @cell.("Form-III:E52") %>",
                "revaluation_reserve": "<%= @cell.("Form-III:E52") %>",
                "other_reserves_excluding_provisions": "<%= @cell.("Form-III:E54") %>"
              },
              "company_current_asset": {
                "udfd": {
                  "Investment in Govt and other Trustee Securities**": "<%= @cell.("Form-III:E79") %>",
                  "Investment in Fixed Deposits**": "<%= @cell.("Form-III:E80") %>",
                  "Export receivables**": "<%= @cell.("Form-III:E85") %>",
                  "Instalments of deferred receivables**": "<%= @cell.("Form-III:E57") %>",
                  "Raw materials (imported)**": "<%= @cell.("Form-III:E92") %>",
                  "Raw materials (indigenious)**": "<%= @cell.("Form-III:E93") %>",
                  "Consumable spares (imported)**": "<%= @cell.("Form-III:E97") %>",
                  "Consumable spares (indigenious)**": "<%= @cell.("Form-III:E98") %>",
                  "Advance payments to suppliers**": "<%= @cell.("Form-III:E100") %>",
                  "Advance payment of taxes**": "<%= @cell.("Form-III:E101") %>",
                  "Other assets name 1**": "<%= @cell.("Form-III:C103") %>",
                  "Other assets amount 1**": "<%= @cell.("Form-III:E103") %>",
                  "Other assets name 2**": "<%= @cell.("Form-III:C104") %>",
                  "Other assets amount 2**": "<%= @cell.("Form-III:E104") %>",
                  "Other assets name 3**": "<%= @cell.("Form-III:C105") %>",
                  "Other assets amount 3**": "<%= @cell.("Form-III:E105") %>"
                },
                "current_investment": "",
                "inventory": "",
                "trade_receivables": "",
                "cash_and_cash_equivalents": "",
                "total_current_assets": ""
              },
              "company_current_liabilities": {
                "udfd": {
                  "Short term borrowings from applicant bank**": "<%= @cell.("Form-III:E15") %>",
                  "Short term borrowings from other banks**": "<%= @cell.("Form-III:E16") %>",
                  "Other short term borrowings**": "<%= @cell.("Form-III:E19") %>",
                  "Dividend payable**": "<%= @cell.("Form-III:E24") %>",
                  "Other statutory liabilities**": "<%= @cell.("Form-III:E25") %>",
                  "Installments of term loans**": "<%= @cell.("Form-III:E26") %>",
                  "Other liabilities name 1**": "<%= @cell.("Form-III:C30") %>",
                  "Other liabilities amount 1**": "<%= @cell.("Form-III:E30") %>",
                  "Other liabilities name 2**": "<%= @cell.("Form-III:C31") %>",
                  "Other liabilities amount 2**": "<%= @cell.("Form-III:E31") %>",
                  "Other liabilities name 3**": "<%= @cell.("Form-III:C32") %>",
                  "Other liabilities amount 3**": "<%= @cell.("Form-III:E32") %>"
                },
                "trade_payables": "",
                "short_term_borrowings": "",
                "short_term_provision": "",
                "other_current_liabilities": "",
                "total_current_liabilities": ""
              },
              "company_non_current_asset": {
                "udfd": {
                  "Accumulated Depreciation**": "<%= @cell.("Form-III:E107") %>",
                  "Investment in Subsidiary/Affiliates**": "<%= @cell.("Form-III:E108") %>",
                  "Other Non current Investments**": "<%= @cell.("Form-III:E109") %>",
                  "Advance payments to Suppliers**": "<%= @cell.("Form-III:E112") %>",
                  "Deferred Receivables**": "<%= @cell.("Form-III:E113") %>",
                  "Non Consumable Spares**": "<%= @cell.("Form-III:E114") %>",
                  "Other Assets Name 1**": "<%= @cell.("Form-III:C115") %>",
                  "Other Assets Amount 1**": "<%= @cell.("Form-III:E115") %>",
                  "Other Assets Name 2**": "<%= @cell.("Form-III:C116") %>",
                  "Other Assets Amount 2**": "<%= @cell.("Form-III:E116") %>",
                  "Other Assets Name 3**": "<%= @cell.("Form-III:C117") %>",
                  "Other Assets Amount 3**": "<%= @cell.("Form-III:E117") %>"
                },
                "tangible_fixed_assets": "",
                "intangible_assets": "",
                "non_current_investments": "",
                "long_term_loans_and_advances": "",
                "total_non_current_assets": ""
              },
              "company_non_current_liabilities": {
                "udfd": {
                  "Debentures**": "<%= @cell.("Form-III:E27") %>",
                  "Preference Shares (redeemable)**": "<%= @cell.("Form-III:E39") %>",
                  "Term Deposits**": "<%= @cell.("Form-III:E44") %>"
                },
                "long_term_borrowings": "",
                "long_term_proivisions": "",
                "trade_payables": "",
                "other_non_current_liabilities": "",
                "total_non_current_liabilities": "",
                "deferred_revenue_non_current": "",
                "deferred_tax_liabilities": "",
                "capital_lease_obligations": ""
              }
            }
          },
          {
            "udfd": {},
            "financial_year": "<%= @cell_date.("Form-II:F9") |> then(fn date -> cond do date == nil or date == "" -> ""; is_map(date) -> Map.get(date, :year) || ""; is_binary(date) -> String.slice(date, 0, 4); true -> date end end) %>",
            "finance_type": "",
            "company_itr": {
              "udfd": {},
              "itr_filing_date": "",
              "profit_or_gain_from_business_or_profession": "",
              "capital_gains": "",
              "income_from_other_sources": "",
              "gross_total_income": "",
              "total_tax_liability": "",
              "comments_on_itr_and_audit_report": ""
            },
            "company_profit_and_loss_account": {
              "udfd": {},
              "total_revenue": "",
              "profit_after_tax": "",
              "cash_profit": "",
              "comments_on_profit_and_loss_account": "",
              "gross_profit_ratio": "",
              "ebitda_ratio": "",
              "operating_income_ratio": "",
              "income_before_tax_ratio": "",
              "net_income_ratio": "",
              "eps_diluted": "",
              "weighted_average_shares": "",
              "weighted_average_shares_diluted": "",
              "company_credits": {
                "udfd": {},
                "revenue": "",
                "operating_income": "",
                "non_operating_income": "",
                "domestic_sales": "<%= @cell.("Form-II:F11") %>",
                "export_sales": "<%= @cell.("Form-II:F12") %>",
                "other_operating_revenue_income": "<%= @cell.("Form-II:F13") %>",
                "exchange_fluctuation": "<%= @cell.("Form-II:F49") %>",
                "miscellaneous_income": "<%= @cell.("Form-II:F50") %>",
                "interest_income": "<%= @cell.("Form-II:F51") %>",
                "profit_on_sale_of_fixed_assets": "<%= @cell.("Form-II:F52") %>",
                "research_and_development_expenses": "",
                "total_other_income": "<%= @cell.("Form-II:F53") %>"
              },
              "company_debits": {
                "udfd": {},
                "purchases": "",
                "difference_in_inventory": "",
                "direct_expenses": "",
                "admin_expenses": "",
                "other_expenses": "",
                "director_remuneration": "",
                "interest_expense": "",
                "interest_paid_to_directors": "",
                "depreciation_and_amortisation": "",
                "bad_debts": "",
                "other_non_cash_expenses": "",
                "preliminary_or_pre_operative_expenses": "",
                "total_expenses": "",
                "profit_before_tax": "",
                "tax_paid": "",
                "cogs": "",
                "gross_profit": "",
                "ebidta": "",
                "imported_raw_materials": "<%= @cell.("Form-II:F23") %>",
                "indigenious_raw_materials": "<%= @cell.("Form-II:F24") %>",
                "power_and_fuel": "<%= @cell.("Form-II:F28") %>",
                "direct_labour_factory_wages_salaries": "<%= @cell.("Form-II:F29") %>",
                "other_manufacturing_expenses": "<%= @cell.("Form-II:F30") %>",
                "product_costs": "<%= @cell.("Form-II:F32") %>",
                "opening_stock_in_process": "<%= @cell.("Form-II:F34") %>",
                "closing_stock_in_process": "<%= @cell.("Form-II:F36") %>",
                "opening_finished_goods": "<%= @cell.("Form-II:F38") %>",
                "closing_finished_goods": "<%= @cell.("Form-II:F40") %>",
                "selling_general_and_administrative_expenses": "<%= @cell.("Form-II:F43") %>",
                "prior_period_expenses": "<%= @cell.("Form-II:F55") %>",
                "indirect_taxes_gst": "",
                "provision_for_taxation": "",
                "equity_dividend_paid": "",
                "dividend_percentage": "",
                "selling_and_marketing_expenses": ""
              }
            },
            "company_balance_sheet": {
              "udfd": {},
              "comments_on_balance_sheet": "",
              "total_assets": "",
              "total_liabilities": "",
              "company_equity": {
                "udfd": {},
                "share_capital": "",
                "reserves_and_surplus": "<%= @cell.("Form-III:F54") %>",
                "total_equity_and_reserves": "",
                "general_reserve": "<%= @cell.("Form-III:F52") %>",
                "revaluation_reserve": "<%= @cell.("Form-III:F52") %>",
                "other_reserves_excluding_provisions": "<%= @cell.("Form-III:F54") %>"
              },
              "company_current_asset": {
                "udfd": {
                  "Investment in Govt and other Trustee Securities**": "<%= @cell.("Form-III:F79") %>",
                  "Investment in Fixed Deposits**": "<%= @cell.("Form-III:F80") %>",
                  "Export receivables**": "<%= @cell.("Form-III:F85") %>",
                  "Instalments of deferred receivables**": "<%= @cell.("Form-III:F57") %>",
                  "Raw materials (imported)**": "<%= @cell.("Form-III:F92") %>",
                  "Raw materials (indigenious)**": "<%= @cell.("Form-III:F93") %>",
                  "Consumable spares (imported)**": "<%= @cell.("Form-III:F97") %>",
                  "Consumable spares (indigenious)**": "<%= @cell.("Form-III:F98") %>",
                  "Advance payments to suppliers**": "<%= @cell.("Form-III:F100") %>",
                  "Advance payment of taxes**": "<%= @cell.("Form-III:F101") %>",
                  "Other assets name 1**": "<%= @cell.("Form-III:C103") %>",
                  "Other assets amount 1**": "<%= @cell.("Form-III:F103") %>",
                  "Other assets name 2**": "<%= @cell.("Form-III:C104") %>",
                  "Other assets amount 2**": "<%= @cell.("Form-III:F104") %>",
                  "Other assets name 3**": "<%= @cell.("Form-III:C105") %>",
                  "Other assets amount 3**": "<%= @cell.("Form-III:F105") %>"
                },
                "current_investment": "",
                "inventory": "",
                "trade_receivables": "",
                "cash_and_cash_equivalents": "",
                "total_current_assets": ""
              },
              "company_current_liabilities": {
                "udfd": {
                  "Short term borrowings from applicant bank**": "<%= @cell.("Form-III:F15") %>",
                  "Short term borrowings from other banks**": "<%= @cell.("Form-III:F16") %>",
                  "Other short term borrowings**": "<%= @cell.("Form-III:F19") %>",
                  "Dividend payable**": "<%= @cell.("Form-III:F24") %>",
                  "Other statutory liabilities**": "<%= @cell.("Form-III:F25") %>",
                  "Installments of term loans**": "<%= @cell.("Form-III:F26") %>",
                  "Other liabilities name 1**": "<%= @cell.("Form-III:C30") %>",
                  "Other liabilities amount 1**": "<%= @cell.("Form-III:F30") %>",
                  "Other liabilities name 2**": "<%= @cell.("Form-III:C31") %>",
                  "Other liabilities amount 2**": "<%= @cell.("Form-III:F31") %>",
                  "Other liabilities name 3**": "<%= @cell.("Form-III:C32") %>",
                  "Other liabilities amount 3**": "<%= @cell.("Form-III:F32") %>"
                },
                "trade_payables": "",
                "short_term_borrowings": "",
                "short_term_provision": "",
                "other_current_liabilities": "",
                "total_current_liabilities": ""
              },
              "company_non_current_asset": {
                "udfd": {
                  "Accumulated Depreciation**": "<%= @cell.("Form-III:F107") %>",
                  "Investment in Subsidiary/Affiliates**": "<%= @cell.("Form-III:F108") %>",
                  "Other Non current Investments**": "<%= @cell.("Form-III:F109") %>",
                  "Advance payments to Suppliers**": "<%= @cell.("Form-III:F112") %>",
                  "Deferred Receivables**": "<%= @cell.("Form-III:F113") %>",
                  "Non Consumable Spares**": "<%= @cell.("Form-III:F114") %>",
                  "Other Assets Name 1**": "<%= @cell.("Form-III:C115") %>",
                  "Other Assets Amount 1**": "<%= @cell.("Form-III:F115") %>",
                  "Other Assets Name 2**": "<%= @cell.("Form-III:C116") %>",
                  "Other Assets Amount 2**": "<%= @cell.("Form-III:F116") %>",
                  "Other Assets Name 3**": "<%= @cell.("Form-III:C117") %>",
                  "Other Assets Amount 3**": "<%= @cell.("Form-III:F117") %>"
                },
                "tangible_fixed_assets": "",
                "intangible_assets": "",
                "non_current_investments": "",
                "long_term_loans_and_advances": "",
                "total_non_current_assets": ""
              },
              "company_non_current_liabilities": {
                "udfd": {
                  "Debentures**": "<%= @cell.("Form-III:F27") %>",
                  "Preference Shares (redeemable)**": "<%= @cell.("Form-III:F39") %>",
                  "Term Deposits**": "<%= @cell.("Form-III:F44") %>"
                },
                "long_term_borrowings": "",
                "long_term_proivisions": "",
                "trade_payables": "",
                "other_non_current_liabilities": "",
                "total_non_current_liabilities": "",
                "deferred_revenue_non_current": "",
                "deferred_tax_liabilities": "",
                "capital_lease_obligations": ""
              }
            }
          },
          {
            "udfd": {},
            "financial_year": "<%= @cell_date.("Form-II:G9") |> then(fn date -> cond do date == nil or date == "" -> ""; is_map(date) -> Map.get(date, :year) || ""; is_binary(date) -> String.slice(date, 0, 4); true -> date end end) %>",
            "finance_type": "",
            "company_itr": {
              "udfd": {},
              "itr_filing_date": "",
              "profit_or_gain_from_business_or_profession": "",
              "capital_gains": "",
              "income_from_other_sources": "",
              "gross_total_income": "",
              "total_tax_liability": "",
              "comments_on_itr_and_audit_report": ""
            },
            "company_profit_and_loss_account": {
              "udfd": {},
              "total_revenue": "",
              "profit_after_tax": "",
              "cash_profit": "",
              "comments_on_profit_and_loss_account": "",
              "gross_profit_ratio": "",
              "ebitda_ratio": "",
              "operating_income_ratio": "",
              "income_before_tax_ratio": "",
              "net_income_ratio": "",
              "eps_diluted": "",
              "weighted_average_shares": "",
              "weighted_average_shares_diluted": "",
              "company_credits": {
                "udfd": {},
                "revenue": "",
                "operating_income": "",
                "non_operating_income": "",
                "domestic_sales": "<%= @cell.("Form-II:G11") %>",
                "export_sales": "<%= @cell.("Form-II:G12") %>",
                "other_operating_revenue_income": "<%= @cell.("Form-II:G13") %>",
                "exchange_fluctuation": "<%= @cell.("Form-II:G49") %>",
                "miscellaneous_income": "<%= @cell.("Form-II:G50") %>",
                "interest_income": "<%= @cell.("Form-II:G51") %>",
                "profit_on_sale_of_fixed_assets": "<%= @cell.("Form-II:G52") %>",
                "research_and_development_expenses": "",
                "total_other_income": "<%= @cell.("Form-II:G53") %>"
              },
              "company_debits": {
                "udfd": {},
                "purchases": "",
                "difference_in_inventory": "",
                "direct_expenses": "",
                "admin_expenses": "",
                "other_expenses": "",
                "director_remuneration": "",
                "interest_expense": "",
                "interest_paid_to_directors": "",
                "depreciation_and_amortisation": "",
                "bad_debts": "",
                "other_non_cash_expenses": "",
                "preliminary_or_pre_operative_expenses": "",
                "total_expenses": "",
                "profit_before_tax": "",
                "tax_paid": "",
                "cogs": "",
                "gross_profit": "",
                "ebidta": "",
                "imported_raw_materials": "<%= @cell.("Form-II:G23") %>",
                "indigenious_raw_materials": "<%= @cell.("Form-II:G24") %>",
                "power_and_fuel": "<%= @cell.("Form-II:G28") %>",
                "direct_labour_factory_wages_salaries": "<%= @cell.("Form-II:G29") %>",
                "other_manufacturing_expenses": "<%= @cell.("Form-II:G30") %>",
                "product_costs": "<%= @cell.("Form-II:G32") %>",
                "opening_stock_in_process": "<%= @cell.("Form-II:G34") %>",
                "closing_stock_in_process": "<%= @cell.("Form-II:G36") %>",
                "opening_finished_goods": "<%= @cell.("Form-II:G38") %>",
                "closing_finished_goods": "<%= @cell.("Form-II:G40") %>",
                "selling_general_and_administrative_expenses": "<%= @cell.("Form-II:G43") %>",
                "prior_period_expenses": "<%= @cell.("Form-II:G55") %>",
                "indirect_taxes_gst": "",
                "provision_for_taxation": "",
                "equity_dividend_paid": "",
                "dividend_percentage": "",
                "selling_and_marketing_expenses": ""
              }
            },
            "company_balance_sheet": {
              "udfd": {},
              "comments_on_balance_sheet": "",
              "total_assets": "",
              "total_liabilities": "",
              "company_equity": {
                "udfd": {},
                "share_capital": "",
                "reserves_and_surplus": "<%= @cell.("Form-III:G54") %>",
                "total_equity_and_reserves": "",
                "general_reserve": "<%= @cell.("Form-III:G52") %>",
                "revaluation_reserve": "<%= @cell.("Form-III:G52") %>",
                "other_reserves_excluding_provisions": "<%= @cell.("Form-III:G54") %>"
              },
              "company_current_asset": {
                "udfd": {
                  "Investment in Govt and other Trustee Securities**": "<%= @cell.("Form-III:G79") %>",
                  "Investment in Fixed Deposits**": "<%= @cell.("Form-III:G80") %>",
                  "Export receivables**": "<%= @cell.("Form-III:G85") %>",
                  "Instalments of deferred receivables**": "<%= @cell.("Form-III:G57") %>",
                  "Raw materials (imported)**": "<%= @cell.("Form-III:G92") %>",
                  "Raw materials (indigenious)**": "<%= @cell.("Form-III:G93") %>",
                  "Consumable spares (imported)**": "<%= @cell.("Form-III:G97") %>",
                  "Consumable spares (indigenious)**": "<%= @cell.("Form-III:E98") %>",
                  "Advance payments to suppliers**": "<%= @cell.("Form-III:G100") %>",
                  "Advance payment of taxes**": "<%= @cell.("Form-III:G101") %>",
                  "Other assets name 1**": "<%= @cell.("Form-III:C103") %>",
                  "Other assets amount 1**": "<%= @cell.("Form-III:G103") %>",
                  "Other assets name 2**": "<%= @cell.("Form-III:C104") %>",
                  "Other assets amount 2**": "<%= @cell.("Form-III:G104") %>",
                  "Other assets name 3**": "<%= @cell.("Form-III:C105") %>",
                  "Other assets amount 3**": "<%= @cell.("Form-III:G105") %>"
                },
                "current_investment": "",
                "inventory": "",
                "trade_receivables": "",
                "cash_and_cash_equivalents": "",
                "total_current_assets": ""
              },
              "company_current_liabilities": {
                "udfd": {
                  "Short term borrowings from applicant bank**": "<%= @cell.("Form-III:G15") %>",
                  "Short term borrowings from other banks**": "<%= @cell.("Form-III:G16") %>",
                  "Other short term borrowings**": "<%= @cell.("Form-III:G19") %>",
                  "Dividend payable**": "<%= @cell.("Form-III:G24") %>",
                  "Other statutory liabilities**": "<%= @cell.("Form-III:G25") %>",
                  "Installments of term loans**": "<%= @cell.("Form-III:G26") %>",
                  "Other liabilities name 1**": "<%= @cell.("Form-III:C30") %>",
                  "Other liabilities amount 1**": "<%= @cell.("Form-III:G30") %>",
                  "Other liabilities name 2**": "<%= @cell.("Form-III:C31") %>",
                  "Other liabilities amount 2**": "<%= @cell.("Form-III:G31") %>",
                  "Other liabilities name 3**": "<%= @cell.("Form-III:C32") %>",
                  "Other liabilities amount 3**": "<%= @cell.("Form-III:G32") %>"
                },
                "trade_payables": "",
                "short_term_borrowings": "",
                "short_term_provision": "",
                "other_current_liabilities": "",
                "total_current_liabilities": ""
              },
              "company_non_current_asset": {
                "udfd": {
                  "Accumulated Depreciation**": "<%= @cell.("Form-III:G107") %>",
                  "Investment in Subsidiary/Affiliates**": "<%= @cell.("Form-III:G108") %>",
                  "Other Non current Investments**": "<%= @cell.("Form-III:G109") %>",
                  "Advance payments to Suppliers**": "<%= @cell.("Form-III:G112") %>",
                  "Deferred Receivables**": "<%= @cell.("Form-III:G113") %>",
                  "Non Consumable Spares**": "<%= @cell.("Form-III:G114") %>",
                  "Other Assets Name 1**": "<%= @cell.("Form-III:C115") %>",
                  "Other Assets Amount 1**": "<%= @cell.("Form-III:G115") %>",
                  "Other Assets Name 2**": "<%= @cell.("Form-III:C116") %>",
                  "Other Assets Amount 2**": "<%= @cell.("Form-III:G116") %>",
                  "Other Assets Name 3**": "<%= @cell.("Form-III:C117") %>",
                  "Other Assets Amount 3**": "<%= @cell.("Form-III:G117") %>"
                },
                "tangible_fixed_assets": "",
                "intangible_assets": "",
                "non_current_investments": "",
                "long_term_loans_and_advances": "",
                "total_non_current_assets": ""
              },
              "company_non_current_liabilities": {
                "udfd": {
                  "Debentures**": "<%= @cell.("Form-III:G27") %>",
                  "Preference Shares (redeemable)**": "<%= @cell.("Form-III:G39") %>",
                  "Term Deposits**": "<%= @cell.("Form-III:G44") %>"
                },
                "long_term_borrowings": "",
                "long_term_proivisions": "",
                "trade_payables": "",
                "other_non_current_liabilities": "",
                "total_non_current_liabilities": "",
                "deferred_revenue_non_current": "",
                "deferred_tax_liabilities": "",
                "capital_lease_obligations": ""
              }
            }
          },
          {
            "udfd": {},
            "financial_year": "<%= @cell_date.("Form-II:H9") |> then(fn date -> cond do date == nil or date == "" -> ""; is_map(date) -> Map.get(date, :year) || ""; is_binary(date) -> String.slice(date, 0, 4); true -> date end end) %>",
            "finance_type": "",
            "company_itr": {
              "udfd": {},
              "itr_filing_date": "",
              "profit_or_gain_from_business_or_profession": "",
              "capital_gains": "",
              "income_from_other_sources": "",
              "gross_total_income": "",
              "total_tax_liability": "",
              "comments_on_itr_and_audit_report": ""
            },
            "company_profit_and_loss_account": {
              "udfd": {},
              "total_revenue": "",
              "profit_after_tax": "",
              "cash_profit": "",
              "comments_on_profit_and_loss_account": "",
              "gross_profit_ratio": "",
              "ebitda_ratio": "",
              "operating_income_ratio": "",
              "income_before_tax_ratio": "",
              "net_income_ratio": "",
              "eps_diluted": "",
              "weighted_average_shares": "",
              "weighted_average_shares_diluted": "",
              "company_credits": {
                "udfd": {},
                "revenue": "",
                "operating_income": "",
                "non_operating_income": "",
                "domestic_sales": "<%= @cell.("Form-II:H11") %>",
                "export_sales": "<%= @cell.("Form-II:H12") %>",
                "other_operating_revenue_income": "<%= @cell.("Form-II:H13") %>",
                "exchange_fluctuation": "<%= @cell.("Form-II:H49") %>",
                "miscellaneous_income": "<%= @cell.("Form-II:H50") %>",
                "interest_income": "<%= @cell.("Form-II:H51") %>",
                "profit_on_sale_of_fixed_assets": "<%= @cell.("Form-II:H52") %>",
                "research_and_development_expenses": "",
                "total_other_income": "<%= @cell.("Form-II:H53") %>"
              },
              "company_debits": {
                "udfd": {},
                "purchases": "",
                "difference_in_inventory": "",
                "direct_expenses": "",
                "admin_expenses": "",
                "other_expenses": "",
                "director_remuneration": "",
                "interest_expense": "",
                "interest_paid_to_directors": "",
                "depreciation_and_amortisation": "",
                "bad_debts": "",
                "other_non_cash_expenses": "",
                "preliminary_or_pre_operative_expenses": "",
                "total_expenses": "",
                "profit_before_tax": "",
                "tax_paid": "",
                "cogs": "",
                "gross_profit": "",
                "ebidta": "",
                "imported_raw_materials": "<%= @cell.("Form-II:H23") %>",
                "indigenious_raw_materials": "<%= @cell.("Form-II:H24") %>",
                "power_and_fuel": "<%= @cell.("Form-II:H28") %>",
                "direct_labour_factory_wages_salaries": "<%= @cell.("Form-II:H29") %>",
                "other_manufacturing_expenses": "<%= @cell.("Form-II:H30") %>",
                "product_costs": "<%= @cell.("Form-II:H32") %>",
                "opening_stock_in_process": "<%= @cell.("Form-II:H34") %>",
                "closing_stock_in_process": "<%= @cell.("Form-II:H36") %>",
                "opening_finished_goods": "<%= @cell.("Form-II:H38") %>",
                "closing_finished_goods": "<%= @cell.("Form-II:H40") %>",
                "selling_general_and_administrative_expenses": "<%= @cell.("Form-II:H43") %>",
                "prior_period_expenses": "<%= @cell.("Form-II:H55") %>",
                "indirect_taxes_gst": "",
                "provision_for_taxation": "",
                "equity_dividend_paid": "",
                "dividend_percentage": "",
                "selling_and_marketing_expenses": ""
              }
            },
            "company_balance_sheet": {
              "udfd": {},
              "comments_on_balance_sheet": "",
              "total_assets": "",
              "total_liabilities": "",
              "company_equity": {
                "udfd": {},
                "share_capital": "",
                "reserves_and_surplus": "<%= @cell.("Form-III:H54") %>",
                "total_equity_and_reserves": "",
                "general_reserve": "<%= @cell.("Form-III:H52") %>",
                "revaluation_reserve": "<%= @cell.("Form-III:H52") %>",
                "other_reserves_excluding_provisions": "<%= @cell.("Form-III:H54") %>"
              },
              "company_current_asset": {
                "udfd": {
                  "Investment in Govt and other Trustee Securities**": "<%= @cell.("Form-III:H79") %>",
                  "Investment in Fixed Deposits**": "<%= @cell.("Form-III:H80") %>",
                  "Export receivables**": "<%= @cell.("Form-III:H85") %>",
                  "Instalments of deferred receivables**": "<%= @cell.("Form-III:H57") %>",
                  "Raw materials (imported)**": "<%= @cell.("Form-III:E92") %>",
                  "Raw materials (indigenious)**": "<%= @cell.("Form-III:H93") %>",
                  "Consumable spares (imported)**": "<%= @cell.("Form-III:E97") %>",
                  "Consumable spares (indigenious)**": "<%= @cell.("Form-III:E98") %>",
                  "Advance payments to suppliers**": "<%= @cell.("Form-III:E100") %>",
                  "Advance payment of taxes**": "<%= @cell.("Form-III:E101") %>",
                  "Other assets name 1**": "<%= @cell.("Form-III:C103") %>",
                  "Other assets amount 1**": "<%= @cell.("Form-III:E103") %>",
                  "Other assets name 2**": "<%= @cell.("Form-III:C104") %>",
                  "Other assets amount 2**": "<%= @cell.("Form-III:E104") %>",
                  "Other assets name 3**": "<%= @cell.("Form-III:C105") %>",
                  "Other assets amount 3**": "<%= @cell.("Form-III:E105") %>"
                },
                "current_investment": "",
                "inventory": "",
                "trade_receivables": "",
                "cash_and_cash_equivalents": "",
                "total_current_assets": ""
              },
              "company_current_liabilities": {
                "udfd": {
                  "Short term borrowings from applicant bank**": "<%= @cell.("Form-III:E15") %>",
                  "Short term borrowings from other banks**": "<%= @cell.("Form-III:E16") %>",
                  "Other short term borrowings**": "<%= @cell.("Form-III:E19") %>",
                  "Dividend payable**": "<%= @cell.("Form-III:E24") %>",
                  "Other statutory liabilities**": "<%= @cell.("Form-III:E25") %>",
                  "Installments of term loans**": "<%= @cell.("Form-III:E26") %>",
                  "Other liabilities name 1**": "<%= @cell.("Form-III:C30") %>",
                  "Other liabilities amount 1**": "<%= @cell.("Form-III:E30") %>",
                  "Other liabilities name 2**": "<%= @cell.("Form-III:C31") %>",
                  "Other liabilities amount 2**": "<%= @cell.("Form-III:E31") %>",
                  "Other liabilities name 3**": "<%= @cell.("Form-III:C32") %>",
                  "Other liabilities amount 3**": "<%= @cell.("Form-III:E32") %>"
                },
                "trade_payables": "",
                "short_term_borrowings": "",
                "short_term_provision": "",
                "other_current_liabilities": "",
                "total_current_liabilities": ""
              },
              "company_non_current_asset": {
                "udfd": {
                  "Accumulated Depreciation**": "<%= @cell.("Form-III:E107") %>",
                  "Investment in Subsidiary/Affiliates**": "<%= @cell.("Form-III:E108") %>",
                  "Other Non current Investments**": "<%= @cell.("Form-III:E109") %>",
                  "Advance payments to Suppliers**": "<%= @cell.("Form-III:E112") %>",
                  "Deferred Receivables**": "<%= @cell.("Form-III:E113") %>",
                  "Non Consumable Spares**": "<%= @cell.("Form-III:E114") %>",
                  "Other Assets Name 1**": "<%= @cell.("Form-III:C115") %>",
                  "Other Assets Amount 1**": "<%= @cell.("Form-III:E115") %>",
                  "Other Assets Name 2**": "<%= @cell.("Form-III:C116") %>",
                  "Other Assets Amount 2**": "<%= @cell.("Form-III:E116") %>",
                  "Other Assets Name 3**": "<%= @cell.("Form-III:C117") %>",
                  "Other Assets Amount 3**": "<%= @cell.("Form-III:E117") %>"
                },
                "tangible_fixed_assets": "",
                "intangible_assets": "",
                "non_current_investments": "",
                "long_term_loans_and_advances": "",
                "total_non_current_assets": ""
              },
              "company_non_current_liabilities": {
                "udfd": {
                  "Debentures**": "<%= @cell.("Form-III:E27") %>",
                  "Preference Shares (redeemable)**": "<%= @cell.("Form-III:E39") %>",
                  "Term Deposits**": "<%= @cell.("Form-III:E44") %>"
                },
                "long_term_borrowings": "",
                "long_term_proivisions": "",
                "trade_payables": "",
                "other_non_current_liabilities": "",
                "total_non_current_liabilities": "",
                "deferred_revenue_non_current": "",
                "deferred_tax_liabilities": "",
                "capital_lease_obligations": ""
              }
            }
          }
        ],
        "company_bank_accounts": [
          {
            "udfd": {},
            "bank_name": "<%= @cell.("EntityInfo:C34") %>",
            "account_number": "<%= @cell.("EntityInfo:C34") %>",
            "account_holder_name": "<%= @cell.("EntityInfo:A34") %>",
            "account_type": "<%= @cell.("EntityInfo:D34") %>",
            "repayment_account": "",
            "cc_od_limit": "",
            "account_balance": "",
            "account_age": "",
            "company_banking_analysis": [
              {
                "udfd": {},
                "statement_from": "<%= (fn date -> if date, do: date, else: "" end).(@cell_date.("EntityInfo:F34")) %>",
                "statement_to": "<%= (fn date -> if date, do: date, else: "" end).(@cell_date.("EntityInfo:G34")) %>",
                "average_bank_balance": "",
                "cc_od_utilization": "",
                "company_banking_debit": {
                  "udfd": {},
                  "no_of_debit_transactions": "",
                  "total_debits": "",
                  "credit_reversals": "",
                  "contra_debits": "",
                  "net_outflow": "",
                  "no_of_unique_emis": "",
                  "loan_repayments_or_emis": "",
                  "interest_paid": "",
                  "cash_withdrawals": "",
                  "debit_for_investments": ""
                },
                "company_banking_credit": {
                  "udfd": {},
                  "no_of_credit_transactions": "",
                  "total_credits": "",
                  "loan_disbursals": "",
                  "non_business_credits": "",
                  "debit_reversals": "",
                  "business_credits": "",
                  "contra_credits": "",
                  "cash_deposits": "",
                  "credit_from_investments": "",
                  "interest_earned": ""
                },
                "company_hygiene_check": {
                  "udfd": {},
                  "no_of_minimum_balance_charges": "",
                  "no_of_iw_cheque_returns": "",
                  "no_of_emi_bounces": "",
                  "no_of_ow_cheque_returns": "",
                  "no_of_days_limits_overdrawn": ""
                },
                "company_banking_analysis_breakdowns": [
                  {
                    "udfd": {},
                    "statement_from": "",
                    "statement_to": "",
                    "average_bank_balance": "",
                    "cc_od_utilization": "",
                    "company_banking_analysis_breakdown_debit": {
                      "udfd": {},
                      "no_of_debit_transactions": "",
                      "total_debits": "",
                      "credit_reversals": "",
                      "contra_debits": "",
                      "net_outflow": "",
                      "no_of_unique_emis": "",
                      "loan_repayments_or_emis": "",
                      "interest_paid": "",
                      "cash_withdrawals": "",
                      "debit_for_investments": ""
                    },
                    "company_banking_analysis_breakdown_credit": {
                      "udfd": {},
                      "no_of_credit_transactions": "",
                      "total_credits": "",
                      "loan_disbursals": "",
                      "non_business_credits": "",
                      "debit_reversals": "",
                      "business_credits": "",
                      "contra_credits": "",
                      "cash_deposits": "",
                      "credit_from_investments": "",
                      "interest_earned": ""
                    },
                    "company_banking_analysis_breakdown_hygiene_check": {
                      "udfd": {},
                      "no_of_minimum_balance_charges": "",
                      "no_of_iw_cheque_returns": "",
                      "no_of_ow_cheque_returns": "",
                      "no_of_emi_bounces": "",
                      "no_of_days_limits_overdrawn": ""
                    }
                  }
                ]
              }
            ]
          },
          {
            "udfd": {},
            "bank_name": "<%= @cell.("EntityInfo:C35") %>",
            "account_number": "<%= @cell.("EntityInfo:C35") %>",
            "account_holder_name": "<%= @cell.("EntityInfo:A35") %>",
            "account_type": "<%= @cell.("EntityInfo:D35") %>",
            "repayment_account": "",
            "cc_od_limit": "",
            "account_balance": "",
            "account_age": "",
            "company_banking_analysis": [
              {
                "udfd": {},
                "statement_from": "<%= (fn date -> if date, do: date, else: "" end).(@cell_date.("EntityInfo:F35")) %>",
                "statement_to": "<%= (fn date -> if date, do: date, else: "" end).(@cell_date.("EntityInfo:G35")) %>",
                "average_bank_balance": "",
                "cc_od_utilization": "",
                "company_banking_debit": {
                  "udfd": {},
                  "no_of_debit_transactions": "",
                  "total_debits": "",
                  "credit_reversals": "",
                  "contra_debits": "",
                  "net_outflow": "",
                  "no_of_unique_emis": "",
                  "loan_repayments_or_emis": "",
                  "interest_paid": "",
                  "cash_withdrawals": "",
                  "debit_for_investments": ""
                },
                "company_banking_credit": {
                  "udfd": {},
                  "no_of_credit_transactions": "",
                  "total_credits": "",
                  "loan_disbursals": "",
                  "non_business_credits": "",
                  "debit_reversals": "",
                  "business_credits": "",
                  "contra_credits": "",
                  "cash_deposits": "",
                  "credit_from_investments": "",
                  "interest_earned": ""
                },
                "company_hygiene_check": {
                  "udfd": {},
                  "no_of_minimum_balance_charges": "",
                  "no_of_iw_cheque_returns": "",
                  "no_of_emi_bounces": "",
                  "no_of_ow_cheque_returns": "",
                  "no_of_days_limits_overdrawn": ""
                },
                "company_banking_analysis_breakdowns": [
                  {
                    "udfd": {},
                    "statement_from": "",
                    "statement_to": "",
                    "average_bank_balance": "",
                    "cc_od_utilization": "",
                    "company_banking_analysis_breakdown_debit": {
                      "udfd": {},
                      "no_of_debit_transactions": "",
                      "total_debits": "",
                      "credit_reversals": "",
                      "contra_debits": "",
                      "net_outflow": "",
                      "no_of_unique_emis": "",
                      "loan_repayments_or_emis": "",
                      "interest_paid": "",
                      "cash_withdrawals": "",
                      "debit_for_investments": ""
                    },
                    "company_banking_analysis_breakdown_credit": {
                      "udfd": {},
                      "no_of_credit_transactions": "",
                      "total_credits": "",
                      "loan_disbursals": "",
                      "non_business_credits": "",
                      "debit_reversals": "",
                      "business_credits": "",
                      "contra_credits": "",
                      "cash_deposits": "",
                      "credit_from_investments": "",
                      "interest_earned": ""
                    },
                    "company_banking_analysis_breakdown_hygiene_check": {
                      "udfd": {},
                      "no_of_minimum_balance_charges": "",
                      "no_of_iw_cheque_returns": "",
                      "no_of_ow_cheque_returns": "",
                      "no_of_emi_bounces": "",
                      "no_of_days_limits_overdrawn": ""
                    }
                  }
                ]
              }
            ]
          }
        ],
        "company_gst": {
          "udfd": {},
          "company_gst_returns": [
          {
            "udfd": {},
            "scheme": "",
            "gst_return": "",
            "return_filing_date": "",
            "return_period_from": "",
            "return_period_to": "",
            "gstin": "",
            "company_gst_analysis": {
              "udfd": {},
              "gross_profit": "",
              "gross_sales": "",
              "gross_purchases": "",
              "gross_profit_percentage": "",
              "total_gst_liability": "",
              "input_tax_credit_available": "",
              "profit_after_gst": "",
              "profit_after_gst_percentage": "",
              "revenue_cagr": "",
              "gross_profit_cagr": "",
              "variation_in_gstr1_and_3b": "",
              "variation_in_itc": "",
              "average_sales_per_customer": "",
              "average_purchase_per_supplier": "",
              "filing_delay_days": "",
              "comments_on_gst": ""
            }
          }
          ]
        }
      }
    }
  ],
  "insurance": [
    {
      "type_of_insurance": "<%= @cell.("EntityInfo:B186") %>",
      "policy_name": "<%= @cell.("EntityInfo:D186") %>",
      "sum_insured": "<%= @cell.("EntityInfo:B187") %>",
      "name_of_insurer": "<%= @cell.("EntityInfo:D187") %>",
      "name_of_insured": "<%= @cell.("EntityInfo:B188") %>",
      "premium_amount_including_gst": "<%= @cell.("EntityInfo:D188") %>",
      "coverage_period": "<%= @cell.("EntityInfo:B189") %>",
      "percentage_of_coverage_of_collateral_or_loan": "<%= @cell.("EntityInfo:D189") %>",
      "deduction_applicable": "<%= @cell.("EntityInfo:B190") %>",
      "insured_for": "<%= @cell.("EntityInfo:D190") %>"
    }
  ],
  "invoices": [
    {
      "invoice_number": "<%= @cell.("EntityInfo:B195") %>",
      "buyer_name": "<%= @cell.("EntityInfo:D195") %>",
      "buyer_gstin": "<%= @cell.("EntityInfo:B196") %>",
      "supplier_name": "<%= @cell.("EntityInfo:D196") %>",
      "supplier_gstin": "<%= @cell.("EntityInfo:B197") %>",
      "invoice_amount_taxable": "<%= @cell.("EntityInfo:D197") %>",
      "gst_amount": "<%= @cell.("EntityInfo:B198") %>",
      "invoice_date": "<%= (fn date -> if date, do: date, else: "" end).(@cell_date.("EntityInfo:D198")) %>",
      "invoice_number_ref": "<%= @cell.("EntityInfo:B199") %>",
      "invoice_type": "<%= @cell.("EntityInfo:D199") %>",
      "invoice_verification_status": "<%= @cell.("EntityInfo:B200") %>",
      "po_reference": "<%= @cell.("EntityInfo:D200") %>",
      "due_date": "<%= (fn date -> if date, do: date, else: "" end).(@cell_date.("EntityInfo:B201")) %>"
    }
  ],
  "sanction_details": {
    "udfd": {},
    "loan_amount": "<%= @cell.("EntityInfo:C166") %>",
    "secured": "",
    "loan_type": "<%= @cell.("EntityInfo:C167") %>",
    "tenure_type": "<%= @cell.("EntityInfo:C168") %>",
    "tenure": "<%= @cell.("EntityInfo:C169") %>",
    "prime_leading_rate": "",
    "interest_spread": "",
    "rate_of_interest": "<%= @cell.("EntityInfo:C170") %>",
    "annualized_percentage_rate": "",
    "installment": "",
    "last_installment": "",
    "invoice_id": "",
    "repayment_instrument": [],
    "grace_period": "",
    "penal_interest_percentage": "",
    "penal_interest_money": "",
    "penal_interest_during_grace_period_percentage": "",
    "penal_interest_during_grace_period_money": "",
    "morotorium_applicable": "",
    "morotorium_type": "",
    "morotorium_period_days": "",
    "morotorium_interest_rate": "",
    "approved_by": "",
    "approval_level": "",
    "rcu_or_fcu_status": "",
    "attachments": ""
  }
}
"""
info = %{ info | extraction_config: template}

info = if info.application.gpt_extract do
  check info, "Lead Information Extraction Completed", :passed, required: true
else
  check info, "Lead Information Extraction Failed", :failed, required: true
end
