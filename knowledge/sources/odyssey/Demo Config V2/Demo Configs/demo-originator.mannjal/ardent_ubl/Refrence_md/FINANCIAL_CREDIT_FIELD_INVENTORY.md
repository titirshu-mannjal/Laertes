# Ardent UBL — Financial Info & Credit Info field inventory

Generated from:
- `~/Downloads/master_schema.json` (core/nested form fields)
- `Demo Configs/demo-originator.mannjal/ardent_ubl/UBL_udc.exs` (Band D UDFs)

Scope: entity `*_financial_info` trees (ITR/P&L/BS/banking/GST/assets/liabilities/…),
`*_credit_info`, and `*_existing_loans`. Constitutions: Sole Prop / Company / Partnership.

---

## How to read this

- **Bold keys with relation** = forms / nested forms (`has_one` / `has_many`)
- `` `field` `` = native schema field on that form
- **`udfd`** = extension bag; Ardent product UDFs for that layout_key are listed in **Part B**
- Money types normalized to `money`

---

## Part A — Master schema: forms, nested forms, native fields

### Financial Info — Sole Proprietorship

Layout / association root: `sole_proprietorship_financial_info`

- **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- **`sole_proprietorship_itr_and_financials`** — Sole_proprietorship_itr_and_financials
  _relation: `has_many`_
  - `finance_type`: **options[Audited | Unaudited | Projected]** — Finance Type
  - `financial_year`: **string** — Financial year
  - `attachments`: **files** — Attachments
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`sole_proprietorship_itr`** — Sole_proprietorship_itr
    _relation: `has_one`_
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - `capital_gains`: **money** — Capital gains
    - `gross_total_income`: **money** — Gross total income
    - `house_property`: **money** — House property
    - `salary`: **money** — Salary
    - `comments_on_itr_and_audit_report`: **string** — Comments on itr and audit report
    - `income_from_other_sources`: **money** — Income from other sources
    - `itr_filing_date`: **date** — Itr filing date
    - `profit_or_gain_from_business_or_profession`: **money** — Profit or gain from business or profession
    - `total_tax_liability`: **money** — Total tax liability
    - `itr_form`: **options[ITR-1 | ITR-2 | ITR-3 | ITR-4]** — ITR Form
  - **`sole_proprietorship_profit_and_loss_account`** — Sole_proprietorship_profit_and_loss_account
    _relation: `has_one`_
    - `total_revenue`: **money** — Total revenue
    - `profit_after_tax`: **money** — Profit after tax
    - `cash_profit`: **money** — Cash profit
    - `comments_on_profit_and_loss_account`: **string** — Comments on profit and loss account
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - `gross_profit`: **money** — Gross profit
    - `profit_before_tax`: **money** — Profit before tax
    - `income_before_tax`: **money** — Income before tax
    - `net_income`: **money** — Net income
    - `total_other_income`: **money** — Total other income
    - `gross_margin`: **string** — Gross margin
    - `net_margin`: **string** — Net margin
    - `gross_profit_ratio`: **string** — Gross profit ratio
    - `operating_income_ratio`: **string** — Operating income ratio
    - `income_before_tax_ratio`: **string** — Income before tax ratio
    - `ebitda_ratio`: **string** — Ebitda ratio
    - `net_income_ratio`: **string** — Net income ratio
    - **`sole_proprietorship_credits`** — Sole_proprietorship_credits
      _relation: `has_one`_
      - `revenue`: **money** — Revenue
      - `operating_income`: **money** — Operating income
      - `non_operating_income`: **money** — Non operating income
      - `interest_income`: **money** — Interest income
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`sole_proprietorship_debits`** — Sole_proprietorship_debits
      _relation: `has_one`_
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `tax_paid`: **money** — Tax paid
      - `income_tax_expense`: **money** — Income tax expense
      - `admin_expenses`: **money** — Admin expenses
      - `general_and_administrative_expenses`: **money** — General and administrative expenses
      - `research_and_development_expenses`: **money** — Research and development expenses
      - `selling_and_marketing_expenses`: **money** — Selling and marketing expenses
      - `selling_general_and_administrative_expenses`: **money** — Selling general and administrative expenses
      - `operating_expenses`: **money** — Operating expenses
      - `cost_and_expenses`: **money** — Cost and expenses
      - `bad_debts`: **money** — Bad debts
      - `cogs`: **money** — Cogs
      - `depreciation_and_amortisation`: **money** — Depreciation and amortisation
      - `depreciation_and_amortization`: **money** — Depreciation and amortization
      - `difference_in_inventory`: **money** — Difference in inventory
      - `direct_expenses`: **money** — Direct expenses
      - `ebidta`: **money** — Ebidta
      - `ebitda`: **money** — Ebitda
      - `interest_expense`: **money** — Interest expense
      - `other_expenses`: **money** — Other expenses
      - `other_non_cash_expenses`: **money** — Other non cash expenses
      - `purchases`: **money** — Purchases
      - `total_expenses`: **money** — Total expenses
  - **`sole_proprietorship_balance_sheet`** — Sole_proprietorship_balance_sheet
    _relation: `has_one`_
    - `comments_on_balance_sheet`: **string** — Comments on balance sheet
    - `total_assets`: **money** — Total assets
    - `total_liabilities`: **money** — Total liabilities
    - `other_liabilities`: **money** — Other liabilities
    - `total_investments`: **money** — Total investments
    - `total_debt`: **money** — Total debt
    - `net_debt`: **money** — Net debt
    - `total_equity`: **money** — Total equity
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - `attachments`: **files** — Attachments
    - **`sole_proprietorship_equity`** — Sole_proprietorship_equity
      _relation: `has_one`_
      - `share_capital`: **money** — Share capital
      - `reserves_and_surplus`: **money** — Reserves and surplus
      - `total_capital`: **money** — Total capital
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`sole_proprietorship_current_asset`** — Sole_proprietorship_current_asset
      _relation: `has_one`_
      - `cash_and_cash_equivalents`: **money** — Cash and cash equivalents
      - `current_investment`: **money** — Current investment
      - `short_term_investments`: **money** — Short term investments
      - `cash_and_short_term_investments`: **money** — Cash and short term investments
      - `inventory`: **money** — Inventory
      - `total_current_assets`: **money** — Total current assets
      - `trade_receivables`: **money** — Trade receivables
      - `accounts_receivable`: **money** — Accounts receivable
      - `other_current_assets`: **money** — Other current assets
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`sole_proprietorship_current_liabilities`** — Sole_proprietorship_current_liabilities
      _relation: `has_one`_
      - `trade_payables`: **money** — Trade payables
      - `accounts_payable`: **money** — Accounts payable
      - `other_current_liabilities`: **money** — Other current liabilities
      - `short_term_borrowings`: **money** — Short term borrowings
      - `short_term_debt`: **money** — Short term debt
      - `short_term_provision`: **money** — Short term provision
      - `tax_payables`: **money** — Tax payables
      - `deferred_revenue`: **money** — Deferred revenue
      - `total_current_liabilities`: **money** — Total current liabilities
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`sole_proprietorship_non_current_asset`** — Sole_proprietorship_non_current_asset
      _relation: `has_one`_
      - `intangible_assets`: **money** — Intangible assets
      - `goodwill`: **money** — Goodwill
      - `tangible_fixed_assets`: **money** — Tangible fixed assets
      - `property_plant_and_equipment`: **money** — Property plant and equipment
      - `fixed_assets`: **money** — Fixed assets
      - `long_term_loans_and_advances`: **money** — Long term loans and advances
      - `non_current_investments`: **money** — Non current investments
      - `long_term_investments`: **money** — Long term investments
      - `tax_assets`: **money** — Tax assets
      - `other_fixed_assets`: **money** — Other fixed assets
      - `other_assets`: **money** — Other assets
      - `total_non_current_assets`: **money** — Total non current assets
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`sole_proprietorship_non_current_liabilities`** — Sole_proprietorship_non_current_liabilities
      _relation: `has_one`_
      - `trade_payables`: **money** — Trade payables
      - `deferred_revenue_non_current`: **money** — Deferred revenue non current
      - `deferred_tax_liabilities`: **money** — Deferred tax liabilities
      - `capital_lease_obligations`: **money** — Capital lease obligations
      - `long_term_borrowings`: **money** — Long term borrowings
      - `long_term_proivisions`: **money** — Long term proivisions
      - `other_non_current_liabilities`: **money** — Other non current liabilities
      - `total_non_current_liabilities`: **money** — Total non current liabilities
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`sole_proprietorship_cash_flow_statement`** — Sole_proprietorship_cash_flow_statement
    _relation: `has_one`_
    - `net_income`: **money** — Net income
    - `inventory`: **money** — Inventory
    - `depreciation_and_amortization`: **money** — Depreciation and amortization
    - `deferred_income_tax`: **money** — Deferred income tax
    - `change_in_working_capital`: **money** — Change in working capital
    - `accounts_receivables`: **money** — Accounts receivables
    - `accounts_payables`: **money** — Accounts payables
    - `other_working_capital`: **money** — Other working capital
    - `other_non_cash_items`: **money** — Other non cash items
    - `cash_flow_from_operations`: **money** — Cash flow from operations
    - `property_plant_and_equipment`: **money** — Property plant and equipment
    - `acquisitions`: **money** — Acquisitions
    - `purchases_of_investments`: **money** — Purchases of investments
    - `sales_of_investments`: **money** — Sales of investments
    - `other_investing_activities`: **money** — Other investing activities
    - `cash_flow_from_investing`: **money** — Cash flow from investing
    - `debt_repayment`: **money** — Debt repayment
    - `other_financing_activities`: **money** — Other financing activities
    - `cash_flow_from_financing`: **money** — Cash flow from financing
    - `forex_changes_on_cash`: **money** — Forex changes on cash
    - `net_change_in_cash`: **money** — Net change in cash
    - `cash_end_of_period`: **money** — Cash end of period
    - `cash_beginning_of_period`: **money** — Cash beginning of period
    - `operating_cash_flow`: **money** — Operating cash flow
    - `capital_expenditure`: **money** — Capital expenditure
    - `free_cash_flow`: **money** — Free cash flow
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`sole_proprietorship_income_sources`** — Sole_proprietorship_income_sources
    _relation: `has_many`_
    - `name`: **string** — Name
    - `description`: **string** — Description
    - `turnover`: **money** — Turnover
    - `income_document`: **string** — Income document
    - `vintage`: **string** — Vintage
    - `periodicity`: **string** — Periodicity
    - `operating_expenses`: **money** — Operating expenses
    - `net_income`: **money** — Net income
    - `field_1`: **string** — Field 1
    - `value_1`: **string** — Value 1
    - `field_2`: **string** — Field 2
    - `value_2`: **string** — Value 2
    - `field_3`: **string** — Field 3
    - `value_3`: **string** — Value 3
    - `field_4`: **string** — Field 4
    - `value_4`: **string** — Value 4
    - `field_5`: **string** — Field 5
    - `value_5`: **string** — Value 5
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`sole_proprietorship_liabilities`** — Sole_proprietorship_liabilities
    _relation: `has_many`_
    - `name`: **string** — Name
    - `type`: **options[Current Liabilities | Non Current Liabilities]** — Type
    - `value`: **money** — Value
    - `field_1`: **string** — Field 1
    - `value_1`: **string** — Value 1
    - `field_2`: **string** — Field 2
    - `value_2`: **string** — Value 2
    - `field_3`: **string** — Field 3
    - `value_3`: **string** — Value 3
    - `field_4`: **string** — Field 4
    - `value_4`: **string** — Value 4
    - `field_5`: **string** — Field 5
    - `value_5`: **string** — Value 5
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`sole_proprietorship_assets`** — Sole_proprietorship_assets
    _relation: `has_many`_
    - `name`: **string** — Name
    - `vintage`: **string** — Vintage
    - `market_value`: **money** — Market value
    - `type`: **options[Current Asset | Non Current Asset]** — Type
    - `field_1`: **string** — Field 1
    - `value_1`: **string** — Value 1
    - `field_2`: **string** — Field 2
    - `value_2`: **string** — Value 2
    - `field_3`: **string** — Field 3
    - `value_3`: **string** — Value 3
    - `field_4`: **string** — Field 4
    - `value_4`: **string** — Value 4
    - `field_5`: **string** — Field 5
    - `value_5`: **string** — Value 5
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- **`sole_proprietorship_bank_accounts`** — Sole_proprietorship_bank_accounts
  _relation: `has_many`_
  - `account_holder_name`: **string** — Account holder name
  - `account_number`: **string** — Account number
  - `account_type`: **options[Savings | Current | CC/OD]** — Account Type
  - `bank_name`: **string** — Bank name
  - `ifsc_code`: **string** — Ifsc code
  - `branch_name`: **string** — Branch name
  - `cc_od_limit`: **money** — Cc od limit
  - `account_balance`: **money** — Account balance
  - `account_age`: **integer** — Account Age (Months)
  - `repayment_account`: **boolean** — Repayment account
  - `comments_on_banking`: **string** — Comments on banking
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - `attachments`: **files** — Attachments
  - **`sole_proprietorship_banking_analysis`** — Sole_proprietorship_banking_analysis
    _relation: `has_many`_
    - `statement_from`: **date** — Statement from
    - `statement_to`: **date** — Statement to
    - `last_transaction_date`: **date** — Last transaction date
    - `average_bank_balance`: **money** — Average bank balance
    - `cc_od_utilization`: **float** — Cc od utilization
    - `average_banking_credits`: **float** — Average banking credits
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - `attachments`: **files** — Attachments
    - **`sole_proprietorship_banking_debit`** — Sole_proprietorship_banking_debit
      _relation: `has_one`_
      - `no_of_debit_transactions`: **integer** — No of debit transactions
      - `cash_withdrawals`: **integer** — Cash withdrawals
      - `contra_debits`: **integer** — Contra debits
      - `credit_reversals`: **integer** — Credit reversals
      - `debit_for_investments`: **integer** — Debit for investments
      - `interest_paid`: **integer** — Interest paid
      - `loan_repayments_or_emis`: **integer** — Loan repayments or emis
      - `net_outflow`: **money** — Net outflow
      - `no_of_unique_emis`: **integer** — No of unique emis
      - `total_debits`: **integer** — Total debits
      - `banking_charges`: **float** — Banking charges
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`sole_proprietorship_banking_credit`** — Sole_proprietorship_banking_credit
      _relation: `has_one`_
      - `debit_reversals`: **integer** — Debit reversals
      - `no_of_credit_transactions`: **integer** — No of credit transactions
      - `non_business_credits`: **integer** — Non business credits
      - `total_credits`: **integer** — Total credits
      - `business_credits`: **money** — Business credits
      - `cash_deposits`: **integer** — Cash deposits
      - `contra_credits`: **integer** — Contra credits
      - `credit_from_investments`: **integer** — Credit from investments
      - `interest_earned`: **integer** — Interest earned
      - `loan_disbursals`: **integer** — Loan disbursals
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`sole_proprietorship_hygiene_check`** — Sole_proprietorship_hygiene_check
      _relation: `has_one`_
      - `no_of_days_limits_overdrawn`: **integer** — No of days limits overdrawn
      - `no_of_emi_bounces`: **integer** — No of emi bounces
      - `no_of_iw_cheque_returns`: **integer** — No of iw cheque returns
      - `no_of_minimum_balance_charges`: **integer** — No of minimum balance charges
      - `no_of_ow_cheque_returns`: **integer** — No of ow cheque returns
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`sole_proprietorship_banking_analysis_breakdowns`** — Sole_proprietorship_banking_analysis_breakdowns
      _relation: `has_many`_
      - `attachments`: **files** — Attachments
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `average_bank_balance`: **money** — Average bank balance
      - `cc_od_utilization`: **float** — Cc od utilization
      - `last_transaction_date`: **date** — Last transaction date
      - `statement_from`: **date** — Statement from
      - `statement_to`: **date** — Statement to
      - **`sole_proprietorship_banking_analysis_breakdown_debit`** — Sole_proprietorship_banking_analysis_breakdown_debit
        _relation: `has_one`_
        - `cash_withdrawals`: **integer** — Cash withdrawals
        - `contra_debits`: **integer** — Contra debits
        - `credit_reversals`: **integer** — Credit reversals
        - `debit_for_investments`: **integer** — Debit for investments
        - `interest_paid`: **integer** — Interest paid
        - `loan_repayments_or_emis`: **integer** — Loan repayments or emis
        - `net_outflow`: **money** — Net outflow
        - `no_of_debit_transactions`: **integer** — No of debit transactions
        - `no_of_unique_emis`: **integer** — No of unique emis
        - `total_debits`: **integer** — Total debits
        - `banking_charges`: **float** — Banking charges
        - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
        - `attachments`: **files** — Attachments
      - **`sole_proprietorship_banking_analysis_breakdown_credit`** — Sole_proprietorship_banking_analysis_breakdown_credit
        _relation: `has_one`_
        - `business_credits`: **money** — Business credits
        - `cash_deposits`: **integer** — Cash deposits
        - `contra_credits`: **integer** — Contra credits
        - `credit_from_investments`: **integer** — Credit from investments
        - `debit_reversals`: **integer** — Debit reversals
        - `interest_earned`: **integer** — Interest earned
        - `loan_disbursals`: **integer** — Loan disbursals
        - `no_of_credit_transactions`: **integer** — No of credit transactions
        - `non_business_credits`: **integer** — Non business credits
        - `total_credits`: **integer** — Total credits
        - `attachments`: **files** — Attachments
        - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - **`sole_proprietorship_banking_analysis_breakdown_hygiene_check`** — Sole_proprietorship_banking_analysis_breakdown_hygiene_check
        _relation: `has_one`_
        - `no_of_days_limits_overdrawn`: **integer** — No of days limits overdrawn
        - `no_of_emi_bounces`: **integer** — No of emi bounces
        - `no_of_iw_cheque_returns`: **integer** — No of iw cheque returns
        - `no_of_minimum_balance_charges`: **integer** — No of minimum balance charges
        - `no_of_ow_cheque_returns`: **integer** — No of ow cheque returns
        - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
        - `attachments`: **files** — Attachments
- **`sole_proprietorship_other_income_and_expenses`** — Sole_proprietorship_other_income_and_expenses
  _relation: `has_many`_
  - `average_gross_receipts_per_month`: **money** — Average gross receipts per month
  - `gross_profit_margin`: **float** — Gross profit margin
  - `income_document_type`: **options[Rental Agreement / Receipts | Kachha Sales bills | Kachha purchase bills | GST bills | Work Orders]** — Income Document Type
  - `income_source`: **options[Rental | Business | Job Work]** — Income Source
  - `net_monthly_income`: **money** — Net monthly income
  - `net_profit_margin`: **float** — Net profit margin
  - `description`: **string** — Description
  - `average_gross_profit_per_month`: **money** — Average gross profit per month
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - `attachments`: **files** — Attachments
  - **`sole_proprietorship_business_expenses`** — Sole_proprietorship_business_expenses
    _relation: `has_one`_
    - `expense_description_1`: **string** — Expense description 1
    - `monthly_expense_amount_1`: **money** — Monthly expense amount 1
    - `expense_description_2`: **string** — Expense description 2
    - `monthly_expense_amount_2`: **money** — Monthly expense amount 2
    - `expense_description_3`: **string** — Expense description 3
    - `monthly_expense_amount_3`: **money** — Monthly expense amount 3
    - `expense_description_4`: **string** — Expense description 4
    - `monthly_expense_amount_4`: **money** — Monthly expense amount 4
    - `total_business_expenses`: **money** — Total business expenses
    - `purchase_or_input_cost_per_month`: **money** — Purchase or input cost per month
    - `fixed_business_expense_per_month`: **money** — Fixed business expense per month
    - `rental_cost_per_month`: **money** — Rental cost per month
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`sole_proprietorship_personal_expenses`** — Sole_proprietorship_personal_expenses
    _relation: `has_one`_
    - `house_rent_per_month`: **money** — House rent per month
    - `children_education_per_month`: **money** — Children education per month
    - `medical_cost_per_month`: **money** — Medical cost per month
    - `other_personal_expense_per_month`: **money** — Other personal expense per month
    - `total_personal_expense`: **money** — Total personal expense
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- **`sole_proprietorship_salary`** — Sole_proprietorship_salary
  _relation: `has_many`_
  - `net_salary`: **money** — Net salary
  - `credited_to_bank`: **boolean** — Credited to bank
  - `income_document`: **options[Form 16 | Salary slip | Salary certificate | Bank Statement]** — Income Document
  - `salary_credit_date`: **date** — Salary credit date
  - `gross_fixed_salary`: **money** — Gross fixed salary
  - `variable_salary`: **money** — Variable salary
  - `attachments`: **files** — Attachments
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- **`sole_proprietorship_gst`** — Sole_proprietorship_gst
  _relation: `has_one`_
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`sole_proprietorship_gst_returns`** — Sole_proprietorship_gst_returns
    _relation: `has_many`_
    - `scheme`: **options[Normal | Compounding | RCM]** — Scheme
    - `gstin`: **string** — Gstin
    - `gst_return`: **options[1 | 3B | 9]** — GST Return Type
    - `return_period_from`: **date** — Return period from
    - `return_period_to`: **date** — Return period to
    - `return_filing_date`: **date** — Return filing date
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`sole_proprietorship_gst_analysis`** — Sole_proprietorship_gst_analysis
      _relation: `has_one`_
      - `average_sales`: **money** — Average sales
      - `turnover`: **money** — Turnover
      - `purchases`: **money** — Purchases
      - `net_gst_liability`: **money** — Net gst liability
      - `comments_on_gst`: **string** — Comments on gst
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form

### Financial Info — Company

Layout / association root: `company_financial_info`

- **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- **`company_gst`** — Company_gst
  _relation: `has_one`_
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`company_gst_returns`** — Company_gst_returns
    _relation: `has_many`_
    - `scheme`: **options[Normal | Compounding | RCM]** — Scheme
    - `gst_return`: **options[1 | 3B | 9]** — GST Return Type
    - `return_filing_date`: **date** — Return filing date
    - `return_period_from`: **date** — Return period from
    - `return_period_to`: **date** — Return period to
    - `gstin`: **string** — Gstin
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`company_gst_analysis`** — Company_gst_analysis
      _relation: `has_one`_
      - `gross_profit`: **money** — Gross profit
      - `gross_sales`: **money** — Gross sales
      - `gross_purchases`: **money** — Gross purchases
      - `gross_profit_percentage`: **float** — Gross profit percentage
      - `total_gst_liability`: **money** — Total gst liability
      - `input_tax_credit_available`: **money** — Input tax credit available
      - `profit_after_gst`: **money** — Profit after gst
      - `profit_after_gst_percentage`: **float** — Profit after gst percentage
      - `revenue_cagr`: **float** — Revenue cagr
      - `gross_profit_cagr`: **float** — Gross profit cagr
      - `variation_in_gstr1_and_3b`: **float** — Variation in gstr1 and 3b
      - `variation_in_itc`: **float** — Variation in itc
      - `average_sales_per_customer`: **money** — Average sales per customer
      - `average_purchase_per_supplier`: **money** — Average purchase per supplier
      - `filing_delay_days`: **integer** — Filing delay days
      - `comments_on_gst`: **string** — Comments on gst
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- **`company_itr_and_financials`** — Company_itr_and_financials
  _relation: `has_many`_
  - `financial_year`: **string** — Financial year
  - `finance_type`: **options[Audited | Unaudited | Projected]** — Finance Type
  - `attachments`: **files** — Attachments
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`company_itr`** — Company_itr
    _relation: `has_one`_
    - `capital_gains`: **money** — Capital gains
    - `gross_total_income`: **money** — Gross total income
    - `comments_on_itr_and_audit_report`: **string** — Comments on itr and audit report
    - `income_from_other_sources`: **money** — Income from other sources
    - `itr_filing_date`: **date** — Itr filing date
    - `profit_or_gain_from_business_or_profession`: **money** — Profit or gain from business or profession
    - `total_tax_liability`: **money** — Total tax liability
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`company_profit_and_loss_account`** — Company_profit_and_loss_account
    _relation: `has_one`_
    - `cash_profit`: **money** — Cash profit
    - `comments_on_profit_and_loss_account`: **string** — Comments on profit and loss account
    - `profit_after_tax`: **money** — Profit after tax
    - `total_revenue`: **money** — Total revenue
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - `gross_profit_ratio`: **string** — Gross profit ratio
    - `ebitda_ratio`: **string** — Ebitda ratio
    - `operating_income_ratio`: **string** — Operating income ratio
    - `income_before_tax_ratio`: **string** — Income before tax ratio
    - `net_income_ratio`: **string** — Net income ratio
    - `eps_diluted`: **decimal** — Eps diluted
    - `weighted_average_shares`: **integer** — Weighted average shares
    - `weighted_average_shares_diluted`: **integer** — Weighted average shares diluted
    - **`company_credits`** — Company_credits
      _relation: `has_one`_
      - `non_operating_income`: **money** — Non operating income
      - `operating_income`: **money** — Operating income
      - `revenue`: **money** — Revenue
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `domestic_sales`: **money** — Domestic sales
      - `export_sales`: **money** — Export sales
      - `other_operating_revenue_income`: **money** — Other operating revenue income
      - `exchange_fluctuation`: **money** — Exchange fluctuation
      - `miscellaneous_income`: **money** — Miscellaneous income
      - `interest_income`: **money** — Interest income
      - `profit_on_sale_of_fixed_assets`: **money** — Profit on sale of fixed assets
      - `research_and_development_expenses`: **money** — Research and development expenses
      - `total_other_income`: **money** — Total other income
    - **`company_debits`** — Company_debits
      _relation: `has_one`_
      - `gross_profit`: **money** — Gross profit
      - `profit_before_tax`: **money** — Profit before tax
      - `tax_paid`: **money** — Tax paid
      - `purchases`: **money** — Purchases
      - `admin_expenses`: **money** — Admin expenses
      - `bad_debts`: **money** — Bad debts
      - `cogs`: **money** — Cogs
      - `depreciation_and_amortisation`: **money** — Depreciation and amortisation
      - `difference_in_inventory`: **money** — Difference in inventory
      - `direct_expenses`: **money** — Direct expenses
      - `director_remuneration`: **money** — Director remuneration
      - `ebidta`: **money** — Ebidta
      - `interest_expense`: **money** — Interest expense
      - `interest_paid_to_directors`: **money** — Interest paid to directors
      - `other_expenses`: **money** — Other expenses
      - `other_non_cash_expenses`: **money** — Other non cash expenses
      - `preliminary_or_pre_operative_expenses`: **money** — Preliminary or pre operative expenses
      - `total_expenses`: **money** — Total expenses
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `imported_raw_materials`: **money** — Imported raw materials
      - `indigenious_raw_materials`: **money** — Indigenious raw materials
      - `power_and_fuel`: **money** — Power and fuel
      - `direct_labour_factory_wages_salaries`: **money** — Direct labour factory wages salaries
      - `other_manufacturing_expenses`: **money** — Other manufacturing expenses
      - `product_costs`: **money** — Product costs
      - `opening_stock_in_process`: **money** — Opening stock in process
      - `closing_stock_in_process`: **money** — Closing stock in process
      - `opening_finished_goods`: **money** — Opening finished goods
      - `closing_finished_goods`: **money** — Closing finished goods
      - `selling_general_and_administrative_expenses`: **money** — Selling general and administrative expenses
      - `prior_period_expenses`: **money** — Prior period expenses
      - `indirect_taxes_gst`: **money** — Indirect taxes gst
      - `provision_for_taxation`: **money** — Provision for taxation
      - `equity_dividend_paid`: **money** — Equity dividend paid
      - `dividend_percentage`: **decimal** — Dividend percentage
      - `selling_and_marketing_expenses`: **money** — Selling and marketing expenses
      - `operating_expenses`: **money** — Operating expenses
      - `cost_and_expenses`: **money** — Cost and expenses
  - **`company_balance_sheet`** — Company_balance_sheet
    _relation: `has_one`_
    - `comments_on_balance_sheet`: **string** — Comments on balance sheet
    - `total_assets`: **money** — Total assets
    - `total_liabilities`: **money** — Total liabilities
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - `other_liabilities`: **money** — Other liabilities
    - `total_equity`: **money** — Total equity
    - `total_investments`: **money** — Total investments
    - `total_debt`: **money** — Total debt
    - `net_debt`: **money** — Net debt
    - `total_liabilities_and_shareholder_equity`: **money** — Total liabilities and shareholder equity
    - `total_liabilities_and_equity`: **money** — Total liabilities and equity
    - `minority_interest`: **money** — Minority interest
    - **`company_equity`** — Company_equity
      _relation: `has_one`_
      - `reserves_and_surplus`: **money** — Reserves and surplus
      - `share_capital`: **money** — Share capital
      - `total_equity_and_reserves`: **money** — Total equity and reserves
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `preferred_stock`: **money** — Preferred stock
      - `common_stock`: **money** — Common stock
      - `retained_earnings`: **money** — Retained earnings
      - `accumulated_other_comprehensive_income`: **money** — Accumulated other comprehensive income
      - `other_total_shareholder_equity`: **money** — Other total shareholder equity
      - `total_shareholder_equity`: **money** — Total shareholder equity
      - `total_equity`: **money** — Total equity
      - `general_reserve`: **money** — General reserve
      - `revaluation_reserve`: **money** — Revaluation reserve
      - `other_reserves_excluding_provisions`: **money** — Other reserves excluding provisions
    - **`company_current_asset`** — Company_current_asset
      _relation: `has_one`_
      - `cash_and_cash_equivalents`: **money** — Cash and cash equivalents
      - `current_investment`: **money** — Current investment
      - `inventory`: **money** — Inventory
      - `total_current_assets`: **money** — Total current assets
      - `trade_receivables`: **money** — Trade receivables
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `short_term_investments`: **money** — Short term investments
      - `cash_and_short_term_investments`: **money** — Cash and short term investments
      - `accounts_receivable`: **money** — Accounts receivable
      - `other_current_assets`: **money** — Other current assets
    - **`company_current_liabilities`** — Company_current_liabilities
      _relation: `has_one`_
      - `trade_payables`: **money** — Trade payables
      - `other_current_liabilities`: **money** — Other current liabilities
      - `short_term_borrowings`: **money** — Short term borrowings
      - `short_term_provision`: **money** — Short term provision
      - `total_current_liabilities`: **money** — Total current liabilities
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `accounts_payable`: **money** — Accounts payable
      - `short_term_debt`: **money** — Short term debt
      - `tax_payables`: **money** — Tax payables
      - `deferred_revenue`: **money** — Deferred revenue
    - **`company_non_current_asset`** — Company_non_current_asset
      _relation: `has_one`_
      - `intangible_assets`: **money** — Intangible assets
      - `long_term_loans_and_advances`: **money** — Long term loans and advances
      - `non_current_investments`: **money** — Non current investments
      - `tangible_fixed_assets`: **money** — Tangible fixed assets
      - `total_non_current_assets`: **money** — Total non current assets
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `property_plant_and_equipment`: **money** — Property plant and equipment
      - `goodwill`: **money** — Goodwill
      - `long_term_investments`: **money** — Long term investments
      - `tax_assets`: **money** — Tax assets
      - `other_fixed_assets`: **money** — Other fixed assets
      - `fixed_assets`: **money** — Fixed assets
      - `other_assets`: **money** — Other assets
    - **`company_non_current_liabilities`** — Company_non_current_liabilities
      _relation: `has_one`_
      - `trade_payables`: **money** — Trade payables
      - `long_term_borrowings`: **money** — Long term borrowings
      - `other_non_current_liabilities`: **money** — Other non current liabilities
      - `total_non_current_liabilities`: **money** — Total non current liabilities
      - `long_term_proivisions`: **money** — Long term proivisions
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `deferred_revenue_non_current`: **money** — Deferred revenue non current
      - `deferred_tax_liabilities`: **money** — Deferred tax liabilities
      - `capital_lease_obligations`: **money** — Capital lease obligations
  - **`company_assets`** — Company_assets
    _relation: `has_many`_
    - `name`: **string** — Name
    - `vintage`: **string** — Vintage
    - `market_value`: **money** — Market value
    - `type`: **options[Current Asset | Non Current Asset]** — Type
    - `field_1`: **string** — Field 1
    - `value_1`: **string** — Value 1
    - `field_2`: **string** — Field 2
    - `value_2`: **string** — Value 2
    - `field_3`: **string** — Field 3
    - `value_3`: **string** — Value 3
    - `field_4`: **string** — Field 4
    - `value_4`: **string** — Value 4
    - `field_5`: **string** — Field 5
    - `value_5`: **string** — Value 5
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`company_liabilities`** — Company_liabilities
    _relation: `has_many`_
    - `name`: **string** — Name
    - `type`: **options[Current Liabilities | Non Current Liabilities]** — Type
    - `value`: **money** — Value
    - `field_1`: **string** — Field 1
    - `value_1`: **string** — Value 1
    - `field_2`: **string** — Field 2
    - `value_2`: **string** — Value 2
    - `field_3`: **string** — Field 3
    - `value_3`: **string** — Value 3
    - `field_4`: **string** — Field 4
    - `value_4`: **string** — Value 4
    - `field_5`: **string** — Field 5
    - `value_5`: **string** — Value 5
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- **`company_bank_accounts`** — Company_bank_accounts
  _relation: `has_many`_
  - `account_number`: **string** — Account number
  - `account_type`: **options[Savings | Current | CC/OD]** — Account Type
  - `bank_name`: **string** — Bank name
  - `repayment_account`: **boolean** — Repayment account
  - `cc_od_limit`: **money** — Cc od limit
  - `account_balance`: **money** — Account balance
  - `account_age`: **integer** — Account Age (Months)
  - `account_holder_name`: **string** — Account holder name
  - `attachments`: **files** — Attachments
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`company_banking_analysis`** — Company_banking_analysis
    _relation: `has_many`_
    - `average_bank_balance`: **money** — Average bank balance
    - `cc_od_utilization`: **float** — Cc od utilization
    - `average_banking_credits`: **float** — Average banking credits
    - `statement_from`: **date** — Statement from
    - `statement_to`: **date** — Statement to
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`company_banking_debit`** — Company_banking_debit
      _relation: `has_one`_
      - `no_of_debit_transactions`: **integer** — No of debit transactions
      - `total_debits`: **integer** — Total debits
      - `credit_reversals`: **integer** — Credit reversals
      - `contra_debits`: **integer** — Contra debits
      - `net_outflow`: **money** — Net outflow
      - `no_of_unique_emis`: **integer** — No of unique emis
      - `loan_repayments_or_emis`: **integer** — Loan repayments or emis
      - `interest_paid`: **integer** — Interest paid
      - `cash_withdrawals`: **integer** — Cash withdrawals
      - `debit_for_investments`: **integer** — Debit for investments
      - `banking_charges`: **float** — Banking charges
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`company_banking_credit`** — Company_banking_credit
      _relation: `has_one`_
      - `debit_reversals`: **integer** — Debit reversals
      - `no_of_credit_transactions`: **integer** — No of credit transactions
      - `non_business_credits`: **integer** — Non business credits
      - `total_credits`: **integer** — Total credits
      - `business_credits`: **money** — Business credits
      - `loan_disbursals`: **integer** — Loan disbursals
      - `contra_credits`: **integer** — Contra credits
      - `cash_deposits`: **integer** — Cash deposits
      - `credit_from_investments`: **integer** — Credit from investments
      - `interest_earned`: **integer** — Interest earned
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`company_hygiene_check`** — Company_hygiene_check
      _relation: `has_one`_
      - `no_of_emi_bounces`: **integer** — No of emi bounces
      - `no_of_iw_cheque_returns`: **integer** — No of iw cheque returns
      - `no_of_minimum_balance_charges`: **integer** — No of minimum balance charges
      - `no_of_ow_cheque_returns`: **integer** — No of ow cheque returns
      - `no_of_days_limits_overdrawn`: **integer** — No of days limits overdrawn
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`company_banking_analysis_breakdowns`** — Company_banking_analysis_breakdowns
      _relation: `has_many`_
      - `statement_from`: **date** — Statement from
      - `statement_to`: **date** — Statement to
      - `average_bank_balance`: **money** — Average bank balance
      - `cc_od_utilization`: **float** — Cc od utilization
      - `attachments`: **files** — Attachments
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - **`company_banking_analysis_breakdown_debit`** — Company_banking_analysis_breakdown_debit
        _relation: `has_one`_
        - `no_of_debit_transactions`: **integer** — No of debit transactions
        - `total_debits`: **integer** — Total debits
        - `credit_reversals`: **integer** — Credit reversals
        - `contra_debits`: **integer** — Contra debits
        - `net_outflow`: **money** — Net outflow
        - `no_of_unique_emis`: **integer** — No of unique emis
        - `loan_repayments_or_emis`: **integer** — Loan repayments or emis
        - `interest_paid`: **integer** — Interest paid
        - `cash_withdrawals`: **integer** — Cash withdrawals
        - `debit_for_investments`: **integer** — Debit for investments
        - `banking_charges`: **float** — Banking charges
        - `attachments`: **files** — Attachments
        - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - **`company_banking_analysis_breakdown_credit`** — Company_banking_analysis_breakdown_credit
        _relation: `has_one`_
        - `no_of_credit_transactions`: **integer** — No of credit transactions
        - `total_credits`: **integer** — Total credits
        - `loan_disbursals`: **integer** — Loan disbursals
        - `non_business_credits`: **integer** — Non business credits
        - `debit_reversals`: **integer** — Debit reversals
        - `contra_credits`: **integer** — Contra credits
        - `business_credits`: **money** — Business credits
        - `cash_deposits`: **integer** — Cash deposits
        - `credit_from_investments`: **integer** — Credit from investments
        - `interest_earned`: **integer** — Interest earned
        - `attachments`: **files** — Attachments
        - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - **`company_banking_analysis_breakdown_hygiene_check`** — Company_banking_analysis_breakdown_hygiene_check
        _relation: `has_one`_
        - `no_of_minimum_balance_charges`: **integer** — No of minimum balance charges
        - `no_of_iw_cheque_returns`: **integer** — No of iw cheque returns
        - `no_of_ow_cheque_returns`: **integer** — No of ow cheque returns
        - `no_of_emi_bounces`: **integer** — No of emi bounces
        - `no_of_days_limits_overdrawn`: **integer** — No of days limits overdrawn
        - `attachments`: **files** — Attachments
        - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form

### Financial Info — Partnership Firm

Layout / association root: `partnership_firm_financial_info`

- **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- **`partnership_firm_itr_and_financials`** — Partnership_firm_itr_and_financials
  _relation: `has_many`_
  - `financial_year`: **string** — Financial year
  - `finance_type`: **options[Audited | Unaudited | Projected]** — Finance Type
  - `attachments`: **files** — Attachments
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`partnership_firm_itr`** — Partnership_firm_itr
    _relation: `has_one`_
    - `itr_filing_date`: **date** — Itr filing date
    - `profit_or_gain_from_business_or_profession`: **money** — Profit or gain from business or profession
    - `capital_gains`: **money** — Capital gains
    - `income_from_other_sources`: **money** — Income from other sources
    - `gross_total_income`: **money** — Gross total income
    - `total_tax_liability`: **money** — Total tax liability
    - `comments_on_itr_and_audit_report`: **string** — Comments on itr and audit report
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`partnership_firm_profit_and_loss_account`** — Partnership_firm_profit_and_loss_account
    _relation: `has_one`_
    - `total_revenue`: **money** — Total revenue
    - `profit_after_tax`: **money** — Profit after tax
    - `cash_profit`: **money** — Cash profit
    - `comments_on_profit_and_loss_account`: **string** — Comments on profit and loss account
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`partnership_firm_credits`** — Partnership_firm_credits
      _relation: `has_one`_
      - `revenue`: **money** — Revenue
      - `operating_income`: **money** — Operating income
      - `non_operating_income`: **money** — Non operating income
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`partnership_firm_debits`** — Partnership_firm_debits
      _relation: `has_one`_
      - `purchases`: **money** — Purchases
      - `difference_in_inventory`: **money** — Difference in inventory
      - `direct_expenses`: **money** — Direct expenses
      - `admin_expenses`: **money** — Admin expenses
      - `other_expenses`: **money** — Other expenses
      - `director_remuneration`: **money** — Director remuneration
      - `interest_expense`: **money** — Interest expense
      - `interest_paid_to_directors`: **money** — Interest paid to directors
      - `depreciation_and_amortisation`: **money** — Depreciation and amortisation
      - `bad_debts`: **money** — Bad debts
      - `other_non_cash_expenses`: **money** — Other non cash expenses
      - `preliminary_or_pre_operative_expenses`: **money** — Preliminary or pre operative expenses
      - `total_expenses`: **money** — Total expenses
      - `profit_before_tax`: **money** — Profit before tax
      - `tax_paid`: **money** — Tax paid
      - `cogs`: **money** — Cogs
      - `gross_profit`: **money** — Gross profit
      - `ebidta`: **money** — Ebidta
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`partnership_firm_balance_sheet`** — Partnership_firm_balance_sheet
    _relation: `has_one`_
    - `comments_on_balance_sheet`: **string** — Comments on balance sheet
    - `total_assets`: **money** — Total assets
    - `total_liabilities`: **money** — Total liabilities
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`partnership_firm_equity`** — Partnership_firm_equity
      _relation: `has_one`_
      - `share_capital`: **money** — Share capital
      - `reserves_and_surplus`: **money** — Reserves and surplus
      - `total_equity_and_reserves`: **money** — Total equity and reserves
      - `total_capital`: **money** — Total capital
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`partnership_firm_current_asset`** — Partnership_firm_current_asset
      _relation: `has_one`_
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `current_investment`: **money** — Current investment
      - `inventory`: **money** — Inventory
      - `trade_receivables`: **money** — Trade receivables
      - `cash_and_cash_equivalents`: **money** — Cash and cash equivalents
      - `total_current_assets`: **money** — Total current assets
    - **`partnership_firm_current_liabilities`** — Partnership_firm_current_liabilities
      _relation: `has_one`_
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `trade_payables`: **money** — Trade payables
      - `short_term_borrowings`: **money** — Short term borrowings
      - `short_term_provision`: **money** — Short term provision
      - `other_current_liabilities`: **money** — Other current liabilities
      - `total_current_liabilities`: **money** — Total current liabilities
    - **`partnership_firm_non_current_asset`** — Partnership_firm_non_current_asset
      _relation: `has_one`_
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `tangible_fixed_assets`: **money** — Tangible fixed assets
      - `intangible_assets`: **money** — Intangible assets
      - `non_current_investments`: **money** — Non current investments
      - `long_term_loans_and_advances`: **money** — Long term loans and advances
      - `total_non_current_assets`: **money** — Total non current assets
    - **`partnership_firm_non_current_liabilities`** — Partnership_firm_non_current_liabilities
      _relation: `has_one`_
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - `long_term_borrowings`: **money** — Long term borrowings
      - `long_term_provisions`: **money** — Long term provisions
      - `trade_payables`: **money** — Trade payables
      - `other_non_current_liabilities`: **money** — Other non current liabilities
      - `total_non_current_liabilities`: **money** — Total non current liabilities
  - **`partnership_firm_assets`** — Partnership_firm_assets
    _relation: `has_many`_
    - `name`: **string** — Name
    - `vintage`: **string** — Vintage
    - `market_value`: **money** — Market value
    - `type`: **options[Current Asset | Non Current Asset]** — Type
    - `field_1`: **string** — Field 1
    - `value_1`: **string** — Value 1
    - `field_2`: **string** — Field 2
    - `value_2`: **string** — Value 2
    - `field_3`: **string** — Field 3
    - `value_3`: **string** — Value 3
    - `field_4`: **string** — Field 4
    - `value_4`: **string** — Value 4
    - `field_5`: **string** — Field 5
    - `value_5`: **string** — Value 5
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`partnership_firm_liabilities`** — Partnership_firm_liabilities
    _relation: `has_many`_
    - `name`: **string** — Name
    - `type`: **options[Current Liabilities | Non Current Liabilities]** — Type
    - `value`: **money** — Value
    - `field_1`: **string** — Field 1
    - `value_1`: **string** — Value 1
    - `field_2`: **string** — Field 2
    - `value_2`: **string** — Value 2
    - `field_3`: **string** — Field 3
    - `value_3`: **string** — Value 3
    - `field_4`: **string** — Field 4
    - `value_4`: **string** — Value 4
    - `field_5`: **string** — Field 5
    - `value_5`: **string** — Value 5
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- **`partnership_firm_gst`** — Partnership_firm_gst
  _relation: `has_one`_
  - `attachments`: **map** — Attachments
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`partnership_firm_gst_returns`** — Partnership_firm_gst_returns
    _relation: `has_many`_
    - `scheme`: **options[Normal | Compounding | RCM]** — Scheme
    - `gst_return`: **options[1 | 3B | 9]** — GST Return Type
    - `return_filing_date`: **date** — Return filing date
    - `return_period_from`: **date** — Return period from
    - `return_period_to`: **date** — Return period to
    - `gstin`: **string** — Gstin
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`partnership_firm_gst_analysis`** — Partnership_firm_gst_analysis
      _relation: `has_one`_
      - `average_sales`: **money** — Average sales
      - `turnover`: **money** — Turnover
      - `purchases`: **money** — Purchases
      - `net_gst_liability`: **money** — Net gst liability
      - `comments_on_gst_return`: **string** — Comments on gst return
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- **`partnership_firm_other_income_and_expenses`** — Partnership_firm_other_income_and_expenses
  _relation: `has_many`_
  - `income_source`: **options[Rental | Business | Job Work]** — Income Source
  - `income_document_type`: **options[Rental Agreement / Receipts | Kachha Sales bills | Kachha purchase bills | GST bills | Work Orders]** — Income Document Type
  - `description_of_income`: **string** — Description of income
  - `average_gross_receipts_per_month`: **money** — Average gross receipts per month
  - `average_gross_profits_per_month`: **money** — Average gross profits per month
  - `gross_profit_margin`: **float** — Gross profit margin
  - `net_monthly_income`: **money** — Net monthly income
  - `net_profit_margin`: **float** — Net profit margin
  - `attachments`: **files** — Attachments
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`partnership_firm_business_expenses`** — Partnership_firm_business_expenses
    _relation: `has_one`_
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - `purchase_and_input_cost_pm`: **money** — Purchase and input cost pm
    - `fixed_business_expense_pm`: **money** — Fixed business expense pm
    - `rental_cost_pm`: **money** — Rental cost pm
    - `expense_description_1`: **string** — Expense description 1
    - `monthly_expense_amount_1`: **money** — Monthly expense amount 1
    - `expense_description_2`: **string** — Expense description 2
    - `monthly_expense_amount_2`: **money** — Monthly expense amount 2
    - `expense_description_3`: **string** — Expense description 3
    - `monthly_expense_amount_3`: **money** — Monthly expense amount 3
    - `expense_description_4`: **string** — Expense description 4
    - `monthly_expense_amount_4`: **money** — Monthly expense amount 4
    - `total_business_expenses`: **money** — Total business expenses
- **`partnership_firm_bank_accounts`** — Partnership_firm_bank_accounts
  _relation: `has_many`_
  - `bank_name`: **string** — Bank name
  - `account_number`: **string** — Account number
  - `account_holder_name`: **string** — Account holder name
  - `account_type`: **options[Savings | Current | CC/OD]** — Account Type
  - `repayment_account`: **boolean** — Repayment account
  - `cc_od_limit`: **money** — Cc od limit
  - `account_balance`: **money** — Account balance
  - `account_age`: **integer** — Account Age (Months)
  - `attachments`: **files** — Attachments
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - **`partnership_firm_banking_analysis`** — Partnership_firm_banking_analysis
    _relation: `has_many`_
    - `statement_from`: **date** — Statement from
    - `statement_to`: **date** — Statement to
    - `average_bank_balance`: **money** — Average bank balance
    - `cc_od_utilization`: **float** — Cc od utilization
    - `average_banking_credits`: **float** — Average banking credits
    - `attachments`: **files** — Attachments
    - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`partnership_firm_banking_debits`** — Partnership_firm_banking_debits
      _relation: `has_one`_
      - `no_of_debit_transactions`: **integer** — No of debit transactions
      - `total_debits`: **integer** — Total debits
      - `credit_reversals`: **integer** — Credit reversals
      - `contra_debits`: **integer** — Contra debits
      - `net_outflow`: **money** — Net outflow
      - `no_of_unique_emis`: **integer** — No of unique emis
      - `loan_repayments_or_emis`: **integer** — Loan repayments or emis
      - `interest_paid`: **integer** — Interest paid
      - `cash_withdrawals`: **integer** — Cash withdrawals
      - `debit_for_investments`: **integer** — Debit for investments
      - `banking_charges`: **float** — Banking charges
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`partnership_firm_banking_credits`** — Partnership_firm_banking_credits
      _relation: `has_one`_
      - `no_of_credit_transactions`: **integer** — No of credit transactions
      - `total_credits`: **integer** — Total credits
      - `loan_disbursals`: **integer** — Loan disbursals
      - `non_business_credits`: **integer** — Non business credits
      - `debit_reversals`: **integer** — Debit reversals
      - `business_credits`: **money** — Business credits
      - `contra_credits`: **integer** — Contra credits
      - `cash_deposits`: **integer** — Cash deposits
      - `credit_from_investments`: **integer** — Credit from investments
      - `interest_earned`: **integer** — Interest earned
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`partnership_firm_hygiene_checks`** — Partnership_firm_hygiene_checks
      _relation: `has_one`_
      - `no_of_minimum_balance_charges`: **integer** — No of minimum balance charges
      - `no_of_iw_cheque_returns`: **integer** — No of iw cheque returns
      - `no_of_emi_bounces`: **integer** — No of emi bounces
      - `no_of_ow_cheque_returns`: **integer** — No of ow cheque returns
      - `no_of_days_limits_overdrawn`: **integer** — No of days limits overdrawn
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
    - **`partnership_firm_banking_analysis_breakdowns`** — Partnership_firm_banking_analysis_breakdowns
      _relation: `has_many`_
      - `statement_from`: **date** — Statement from
      - `statement_to`: **date** — Statement to
      - `average_bank_balance`: **money** — Average bank balance
      - `cc_od_utilization`: **float** — Cc od utilization
      - `attachments`: **files** — Attachments
      - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - **`partnership_firm_banking_analysis_breakdown_debit`** — Partnership_firm_banking_analysis_breakdown_debit
        _relation: `has_one`_
        - `no_of_debit_transactions`: **integer** — No of debit transactions
        - `total_debits`: **integer** — Total debits
        - `credit_reversals`: **integer** — Credit reversals
        - `contra_debits`: **integer** — Contra debits
        - `net_outflow`: **money** — Net outflow
        - `no_of_unique_emis`: **integer** — No of unique emis
        - `loan_repayments_or_emis`: **integer** — Loan repayments or emis
        - `interest_paid`: **integer** — Interest paid
        - `cash_withdrawals`: **integer** — Cash withdrawals
        - `debit_for_investments`: **integer** — Debit for investments
        - `banking_charges`: **float** — Banking charges
        - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
        - `attachments`: **files** — Attachments
      - **`partnership_firm_banking_analysis_breakdown_credit`** — Partnership_firm_banking_analysis_breakdown_credit
        _relation: `has_one`_
        - `no_of_credit_transactions`: **integer** — No of credit transactions
        - `total_credits`: **integer** — Total credits
        - `loan_disbursals`: **integer** — Loan disbursals
        - `non_business_credits`: **integer** — Non business credits
        - `debit_reversals`: **integer** — Debit reversals
        - `business_credits`: **money** — Business credits
        - `contra_credits`: **integer** — Contra credits
        - `cash_deposits`: **integer** — Cash deposits
        - `credit_from_investments`: **integer** — Credit from investments
        - `interest_earned`: **integer** — Interest earned
        - `attachments`: **files** — Attachments
        - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
      - **`partnership_firm_banking_analysis_breakdown_hygiene_check`** — Partnership_firm_banking_analysis_breakdown_hygiene_check
        _relation: `has_one`_
        - `no_of_minimum_balance_charges`: **integer** — No of minimum balance charges
        - `no_of_iw_cheque_returns`: **integer** — No of iw cheque returns
        - `no_of_emi_bounces`: **integer** — No of emi bounces
        - `no_of_ow_cheque_returns`: **integer** — No of ow cheque returns
        - `no_of_days_limits_overdrawn`: **integer** — No of days limits overdrawn
        - `attachments`: **files** — Attachments
        - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form

### Credit Info — Sole Proprietorship

Layout / association root: `sole_proprietorship_credit_info`

- `credit_bureau`: **options[Equifax Lite | Cibil Commercial (CMR) | CRIF Business Credit | Equifax Commercial | Experian Commercial | Hunter | CIBIL | Equifax | CRIF | Experian]** — Credit Bureau
- `credit_score`: **integer** — Credit score
- `scored_score_date`: **date** — Scored score date
- `consent_type`: **string** — Consent type
- `consent_meta`: **string** — Consent meta
- **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- `attachments`: **files** — Attachments
- **`sole_proprietorship_existing_loans`** — Sole_proprietorship_existing_loans
  _relation: `has_many`_
  - `loan_amount`: **money** — Loan amount
  - `loan_type`: **options[Secured | Unsecured]** — Loan Type
  - `asset_classification`: **options[NA]** — Asset Classification
  - `dpd_over_30_in_12m`: **float** — Dpd over 30 in 12m
  - `dpd_over_60_in_12m`: **float** — Dpd over 60 in 12m
  - `dpd_over_90_in_12m`: **float** — Dpd over 90 in 12m
  - `dpd_over_90_in_36m`: **float** — Dpd over 90 in 36m
  - `interest_rate`: **float** — Interest rate
  - `last_report_date`: **date** — Last report date
  - `lender_name`: **string** — Lender name
  - `loan_closed_date`: **date** — Loan closed date
  - `loan_start_date`: **date** — Loan start date
  - `loan_status`: **options[active | suite_filed | settled | foreclosed | write-off]** — Loan Status
  - `loan_subtype`: **options[HomeLoan | LoanAgainstProperty | LoanAgainstSecurities | Gold Loan | Agri Loan]** — Loan Sub-Type
  - `monthly_obligations`: **money** — Monthly obligations
  - `outstanding_amount`: **money** — Outstanding amount
  - `overdue`: **money** — Overdue
  - `ownership_type`: **options[individual | joint | guarantor]** — Ownership Type
  - `repayment_tenure`: **map** — Repayment tenure
  - `term_frequency`: **map** — Term frequency
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
  - `attachments`: **files** — Attachments
  - `obligated_for_foir`: **boolean** — Obligated for foir
  - `reason_for_non_obligation`: **string** — Reason for non obligation

### Credit Info — Company

Layout / association root: `company_credit_info`

- `credit_bureau`: **options[Cibil Commercial (CMR) | CRIF Business Credit | Equifax Commercial | Experian Commercial | Hunter]** — Credit Bureau
- `credit_score`: **integer** — Credit score
- `scored_score_date`: **date** — Scored score date
- `attachments`: **files** — Attachments
- **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- **`company_existing_loans`** — Company_existing_loans
  _relation: `has_many`_
  - `loan_amount`: **money** — Loan amount
  - `loan_type`: **options[Secured | Unsecured]** — Loan Type
  - `asset_classification`: **options[NA]** — Asset Classification
  - `dpd_over_30_in_12m`: **float** — Dpd over 30 in 12m
  - `dpd_over_90_in_36m`: **float** — Dpd over 90 in 36m
  - `interest_rate`: **float** — Interest rate
  - `last_report_date`: **date** — Last report date
  - `lender_name`: **string** — Lender name
  - `loan_closed_date`: **date** — Loan closed date
  - `loan_start_date`: **date** — Loan start date
  - `loan_status`: **options[active | suite_filed | settled | foreclosed]** — Loan Status
  - `loan_subtype`: **options[HL | LAP | LoanAgainstSecurities]** — Loan Sub-Type
  - `monthly_obligations`: **string** — Monthly obligations
  - `outstanding_amount`: **money** — Outstanding amount
  - `overdue`: **money** — Overdue
  - `ownership_type`: **options[individual | joint | guarantor]** — Ownership Type
  - `repayment_tenure`: **map** — Repayment tenure
  - `term_frequency`: **map** — Term frequency
  - `attachments`: **files** — Attachments
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form

### Credit Info — Partnership Firm

Layout / association root: `partnership_firm_credit_info`

- `credit_bureau`: **options[Cibil Commercial (CMR) | CRIF Business Credit | Equifax Commercial | Experian Commercial | Hunter]** — Credit Bureau
- `credit_score`: **integer** — Credit score
- `scored_score_date`: **date** — Scored score date
- `attachments`: **files** — Attachments
- **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- **`partnership_firm_existing_loans`** — Partnership_firm_existing_loans
  _relation: `has_many`_
  - `loan_type`: **options[Secured | Unsecured]** — Loan Type
  - `loan_subtype`: **options[HL | LAP | LoanAgainstSecurities]** — Loan Sub-Type
  - `lender_name`: **string** — Lender name
  - `loan_amount`: **money** — Loan amount
  - `outstanding_amount`: **money** — Outstanding amount
  - `overdue`: **money** — Overdue
  - `monthly_obligations`: **string** — Monthly obligations
  - `loan_start_date`: **date** — Loan start date
  - `last_report_date`: **date** — Last report date
  - `loan_closed_date`: **date** — Loan closed date
  - `loan_status`: **options[active | suite_filed | settled | foreclosed]** — Loan Status
  - `ownership_type`: **options[individual | joint | guarantor]** — Ownership Type
  - `repayment_tenure`: **map** — Repayment tenure
  - `term_frequency`: **map** — Term frequency
  - `asset_classification`: **options[NA]** — Asset Classification
  - `dpd_over_30_in_12m`: **float** — Dpd over 30 in 12m
  - `dpd_over_90_in_36m`: **float** — Dpd over 90 in 36m
  - `interest_rate`: **float** — Interest rate
  - `attachments`: **files** — Attachments
  - **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form

### Existing Loans — Sole Proprietorship

Layout / association root: `sole_proprietorship_existing_loans`

- `loan_amount`: **money** — Loan amount
- `loan_type`: **options[Secured | Unsecured]** — Loan Type
- `asset_classification`: **options[NA]** — Asset Classification
- `dpd_over_30_in_12m`: **float** — Dpd over 30 in 12m
- `dpd_over_60_in_12m`: **float** — Dpd over 60 in 12m
- `dpd_over_90_in_12m`: **float** — Dpd over 90 in 12m
- `dpd_over_90_in_36m`: **float** — Dpd over 90 in 36m
- `interest_rate`: **float** — Interest rate
- `last_report_date`: **date** — Last report date
- `lender_name`: **string** — Lender name
- `loan_closed_date`: **date** — Loan closed date
- `loan_start_date`: **date** — Loan start date
- `loan_status`: **options[active | suite_filed | settled | foreclosed | write-off]** — Loan Status
- `loan_subtype`: **options[HomeLoan | LoanAgainstProperty | LoanAgainstSecurities | Gold Loan | Agri Loan]** — Loan Sub-Type
- `monthly_obligations`: **money** — Monthly obligations
- `outstanding_amount`: **money** — Outstanding amount
- `overdue`: **money** — Overdue
- `ownership_type`: **options[individual | joint | guarantor]** — Ownership Type
- `repayment_tenure`: **map** — Repayment tenure
- `term_frequency`: **map** — Term frequency
- **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form
- `attachments`: **files** — Attachments
- `obligated_for_foir`: **boolean** — Obligated for foir
- `reason_for_non_obligation`: **string** — Reason for non obligation

### Existing Loans — Company

Layout / association root: `company_existing_loans`

- `loan_amount`: **money** — Loan amount
- `loan_type`: **options[Secured | Unsecured]** — Loan Type
- `asset_classification`: **options[NA]** — Asset Classification
- `dpd_over_30_in_12m`: **float** — Dpd over 30 in 12m
- `dpd_over_90_in_36m`: **float** — Dpd over 90 in 36m
- `interest_rate`: **float** — Interest rate
- `last_report_date`: **date** — Last report date
- `lender_name`: **string** — Lender name
- `loan_closed_date`: **date** — Loan closed date
- `loan_start_date`: **date** — Loan start date
- `loan_status`: **options[active | suite_filed | settled | foreclosed]** — Loan Status
- `loan_subtype`: **options[HL | LAP | LoanAgainstSecurities]** — Loan Sub-Type
- `monthly_obligations`: **string** — Monthly obligations
- `outstanding_amount`: **money** — Outstanding amount
- `overdue`: **money** — Overdue
- `ownership_type`: **options[individual | joint | guarantor]** — Ownership Type
- `repayment_tenure`: **map** — Repayment tenure
- `term_frequency`: **map** — Term frequency
- `attachments`: **files** — Attachments
- **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form

### Existing Loans — Partnership Firm

Layout / association root: `partnership_firm_existing_loans`

- `loan_type`: **options[Secured | Unsecured]** — Loan Type
- `loan_subtype`: **options[HL | LAP | LoanAgainstSecurities]** — Loan Sub-Type
- `lender_name`: **string** — Lender name
- `loan_amount`: **money** — Loan amount
- `outstanding_amount`: **money** — Outstanding amount
- `overdue`: **money** — Overdue
- `monthly_obligations`: **string** — Monthly obligations
- `loan_start_date`: **date** — Loan start date
- `last_report_date`: **date** — Last report date
- `loan_closed_date`: **date** — Loan closed date
- `loan_status`: **options[active | suite_filed | settled | foreclosed]** — Loan Status
- `ownership_type`: **options[individual | joint | guarantor]** — Ownership Type
- `repayment_tenure`: **map** — Repayment tenure
- `term_frequency`: **map** — Term frequency
- `asset_classification`: **options[NA]** — Asset Classification
- `dpd_over_30_in_12m`: **float** — Dpd over 30 in 12m
- `dpd_over_90_in_36m`: **float** — Dpd over 90 in 36m
- `interest_rate`: **float** — Interest rate
- `attachments`: **files** — Attachments
- **`udfd`** — custom UDF bag → see Part B for Ardent UDFs on this form

---

## Part B — Ardent UBL Band D UDFs (financial / credit / banking related)

Source: `UBL_udc.exs` maps merged into product `udf`. Only layout keys matching
financial / banking / credit / GST / ITR / income / assets / liabilities patterns.

### `sole_proprietorship_credit_info`

- **CMR Rank (1-10)** (`number`)
- **Credit Info and Existing Loans Verified** (`boolean`)
- **Consent to share credit information** (`boolean`)
- **Write-off / DBT / LSS / settled OR Account is > 90 dpd** (`options`) — options: High, Medium, Low, Very Low
- **No of times Overdue > 30 dpd < 90 dpd over last 12m** (`options`) — options: High, Medium, Low, Very Low
- **No of times >0 DPD over last 6 months** (`options`) — options: High, Medium, Low, Very Low
- **Credit History Remarks*** (`text`)

### `company_credit_info`

- **CMR Rank (1-10)** (`number`)
- **Write-off / DBT / LSS / settled OR Account is > 90 dpd*** (`options`) — options: High, Medium, Low, Very Low
- **No of times Overdue > 30 dpd < 90 dpd over last 12m*** (`options`) — options: High, Medium, Low, Very Low
- **No of times >0 DPD over last 6 months*** (`options`) — options: High, Medium, Low, Very Low

### `partnership_firm_credit_info`

- **CMR Rank (1-10)** (`number`)
- **Write-off / DBT / LSS / settled OR Account is > 90 dpd*** (`options`) — options: High, Medium, Low, Very Low
- **No of times Overdue > 30 dpd < 90 dpd over last 12m*** (`options`) — options: High, Medium, Low, Very Low
- **No of times >0 DPD over last 6 months*** (`options`) — options: High, Medium, Low, Very Low

### `credit_info`

- **Company PAN** (`text`)

### `company_bank_accounts`

- **NACH UMRN** (`text`)

### `partnership_firm_bank_accounts`

- **NACH UMRN** (`text`)

### `sole_proprietorship_banking_analysis`

- **Live Private Funding Accounts (count)** (`number`)
- **Bank Statement Provided** (`boolean`)
- **Min avg monthly credits >= 10** (`text`)
- **Min avg monthly debits >= 5** (`text`)
- **Banking Score** (`number`)
- **ABB Multiplier** (`number`)
- **ABB * Multiplier (Amt)** (`number`)
- **Verification Status** (`options`) — options: Yes, No
- **Verifier Remarks** (`text`)

### `partnership_firm_banking_analysis`

- **Live Private Funding Accounts (count)** (`number`)
- **Min avg monthly credits >= 10** (`text`)
- **Min avg monthly debits >= 5** (`text`)
- **Banking Score** (`number`)
- **ABB Multiplier*** (`number`)
- **ABB * Multiplier (Amt)*** (`number`)
- **Verification Status*** (`options`) — options: Yes, No
- **Verifier Remarks** (`text`)

### `company_banking_analysis`

- **Live Private Funding Accounts (count)** (`number`)
- **Min avg monthly credits >= 10** (`text`)
- **Min avg monthly debits >= 5** (`text`)
- **Banking Score** (`number`)
- **ABB Multiplier*** (`number`)
- **ABB * Multiplier (Amt)*** (`number`)
- **Verification Status*** (`options`) — options: Yes, No
- **Verifier Remarks** (`text`)

### `sole_proprietorship_gst_returns`

- **Q2/Q1** (`number`)
- **Transacting months** (`number`)
- **Sales Score** (`number`)
- **Sales multiplier** (`number`)
- **Avg Sales * Sales multiplier** (`number`)

### `company_gst_returns`

- **Turnover** (`number`)
- **Q2/Q1** (`number`)
- **Transacting months** (`number`)
- **Sales Score** (`number`)
- **Sales multiplier** (`number`)
- **Avg Sales * Sales multiplier** (`number`)

### `partnership_firm_gst_returns`

- **Q2/Q1** (`number`)
- **Transacting months** (`number`)
- **Sales Score** (`number`)
- **Sales multiplier** (`number`)
- **Avg Sales * Sales multiplier** (`number`)

### `sole_proprietorship_gst_analysis`

- **GST Turnover 12M** (`number`)
- **Cash Sales Validated** (`number`)

### `partnership_firm_gst_analysis`

- **GST Turnover 12M** (`number`)
- **Cash Sales Validated** (`number`)

### `company_gst_analysis`

- **GST Turnover 12M** (`number`)
- **Cash Sales Validated** (`number`)

### `sole_proprietorship_balance_sheet`

- **Tangible Net Worth** (`number`)

### `partnership_firm_balance_sheet`

- **Tangible Net Worth** (`number`)

### `company_balance_sheet`

- **Tangible Net Worth** (`number`)

### `sole_proprietorship_income_sources`

- **Per month Sale[Units/Quantity]** (`number`)
- **Per month Sale** (`number`)
- **Sale Price[Price per unit]** (`number`)
- **Sale Price** (`number`)
- **Purchase Price[Price per unit]** (`number`)
- **Purchase Price*** (`number`)
- **Purchase Price** (`number`)
- **Operating Expense** (`number`)

### `sole_proprietorship_other_income_and_expenses`

- **Annual Turnover** (`text`)
- **Month 1 Revenue*** (`text`)
- **Month 2 Revenue*** (`text`)
- **Month 3 Revenue*** (`text`)
- **Business Name** (`text`)
- **Operating Expense** (`number`)
- **Monthly Expense Amount 1** (`number`)
- **Monthly Expense Amount 2** (`number`)
- **Monthly Expense Amount 3** (`number`)

### `audited_financials`

- **Social Capital** (`number`)
- **Trade Capital** (`number`)

### `unaudited_financials`

- **Social Capital** (`number`)
- **Trade Capital** (`number`)
- **Factoring Percentage** (`number`)

### `other_declared_income`

- **Business Description** (`textarea`)
- **Expense Description 1** (`text`)
- **Monthly Expense Amount 1** (`number`)
- **Expense Description 2** (`text`)
- **Monthly Expense Amount 2** (`number`)
- **Expense Description 3** (`text`)
- **Monthly Expense Amount 3** (`number`)
- **Monthly Revenue Amount** (`number`)
- **Income from Business** (`number`)
- **Monthly Income** (`number`)
- **Factoring Percentage** (`number`)
- **Monthly Net Income Considered** (`number`)

### `salary_slips`

- **Factoring Percentage** (`number`)

### `rent_agreement`

- **Factoring Percentage** (`number`)

### `agri_land`

- **Factoring Percentage** (`number`)

### `milk_sale_info`

- **Factoring Percentage** (`number`)

### `company_banking_analysis_breakdown`

- **Month*** (`options`) — options: January, February, March, April, May, June, July, August, September, October, November, December
- **5th Balance** (`number`)
- **10th Balance** (`number`)
- **15th Balance** (`number`)
- **20th Balance** (`number`)
- **25th Balance** (`number`)
- **30th Balance** (`number`)

### `partnership_firm_banking_analysis_breakdown`

- **Month*** (`options`) — options: January, February, March, April, May, June, July, August, September, October, November, December
- **5th Balance** (`number`)
- **10th Balance** (`number`)
- **15th Balance** (`number`)
- **20th Balance** (`number`)
- **25th Balance** (`number`)
- **30th Balance** (`number`)

### `sole_proprietorship_bank_accounts`

- **Bank Code** (`text`)
- **PDC Status** (`boolean`)
- **PDCs collected status** (`options`) — options: Uploaded, Not uploaded
- **NACH Status** (`boolean`)
- **NACH UMRN** (`text`)
- **Cheque Nos** (`text`)

### `sole_proprietorship_banking_analysis_breakdown`

- **Month*** (`options`) — options: January, February, March, April, May, June, July, August, September, October, November, December
- **5th Balance** (`number`)
- **10th Balance** (`number`)
- **15th Balance** (`number`)
- **20th Balance** (`number`)
- **25th Balance** (`number`)
- **30th Balance** (`number`)

### `sole_proprietorship_existing_loans`

_Empty Band D map — uses native schema fields + UDL label overrides (loan type options, FOIR flag, DPD leaves)._

### `sole_proprietorship_salary`

_Map present but empty in Ardent Band D (core employment fields used instead)._

### `sole_proprietorship_personal_expenses`

- **Life Insurance*** (`text`)
- **Health Insurance*** (`text`)
- **Vehicle Insurance*** (`text`)
- **Chit fund*** (`text`)
- **Electricity*** (`text`)
- **Groceries*** (`text`)

---

## Part C — Ardent task / stub mapping (from UBL_udc.exs stages)

| Hub category (draft) | UI stub / summary | Typical layout_keys |
|---|---|---|
| Input | ITR & Financials | `*_itr_and_financials`, nested `*_itr` |
| Input | P&L | `*_profit_and_loss_account(s)` (+ credits/debits nests) |
| Input | Balance Sheet | `*_balance_sheet` |
| (Financials task) | Cash Flow | `*_cash_flow_statement` |
| (Financials task) | Income Sources | `*_income_sources` |
| (Financials task) | Assets | `*_assets` |
| (Financials task) | Liabilities | `*_liabilities` |
| (Financials task) | GST Returns | `*_gst` / `*_gst_returns` / `*_gst_analysis` |
| (Financials task) | Other Income / Cash Sales | `sole_proprietorship_other_income_and_expenses` |
| Banking | Banking Details | `*_bank_accounts` |
| Banking | Banking Analysis | `*_banking_analysis` (+ credit/debit/hygiene) |
| Banking | Banking Analysis Breakdown | `*_banking_analysis_breakdown(s)` |
| Liability | Credit Information | `*_credit_info` |
| Liability | Existing Loans | `*_existing_loans` |

---

## Part D — Form index (all nested form keys under financial/credit roots)

- `company_assets`
- `company_balance_sheet`
- `company_bank_accounts`
- `company_banking_analysis`
- `company_banking_analysis_breakdown_credit`
- `company_banking_analysis_breakdown_debit`
- `company_banking_analysis_breakdown_hygiene_check`
- `company_banking_analysis_breakdowns`
- `company_banking_credit`
- `company_banking_debit`
- `company_credit_info`
- `company_credits`
- `company_current_asset`
- `company_current_liabilities`
- `company_debits`
- `company_equity`
- `company_existing_loans`
- `company_financial_info`
- `company_gst`
- `company_gst_analysis`
- `company_gst_returns`
- `company_hygiene_check`
- `company_itr`
- `company_itr_and_financials`
- `company_liabilities`
- `company_non_current_asset`
- `company_non_current_liabilities`
- `company_profit_and_loss_account`
- `partnership_firm_assets`
- `partnership_firm_balance_sheet`
- `partnership_firm_bank_accounts`
- `partnership_firm_banking_analysis`
- `partnership_firm_banking_analysis_breakdown_credit`
- `partnership_firm_banking_analysis_breakdown_debit`
- `partnership_firm_banking_analysis_breakdown_hygiene_check`
- `partnership_firm_banking_analysis_breakdowns`
- `partnership_firm_banking_credits`
- `partnership_firm_banking_debits`
- `partnership_firm_business_expenses`
- `partnership_firm_credit_info`
- `partnership_firm_credits`
- `partnership_firm_current_asset`
- `partnership_firm_current_liabilities`
- `partnership_firm_debits`
- `partnership_firm_equity`
- `partnership_firm_existing_loans`
- `partnership_firm_financial_info`
- `partnership_firm_gst`
- `partnership_firm_gst_analysis`
- `partnership_firm_gst_returns`
- `partnership_firm_hygiene_checks`
- `partnership_firm_itr`
- `partnership_firm_itr_and_financials`
- `partnership_firm_liabilities`
- `partnership_firm_non_current_asset`
- `partnership_firm_non_current_liabilities`
- `partnership_firm_other_income_and_expenses`
- `partnership_firm_profit_and_loss_account`
- `sole_proprietorship_assets`
- `sole_proprietorship_balance_sheet`
- `sole_proprietorship_bank_accounts`
- `sole_proprietorship_banking_analysis`
- `sole_proprietorship_banking_analysis_breakdown_credit`
- `sole_proprietorship_banking_analysis_breakdown_debit`
- `sole_proprietorship_banking_analysis_breakdown_hygiene_check`
- `sole_proprietorship_banking_analysis_breakdowns`
- `sole_proprietorship_banking_credit`
- `sole_proprietorship_banking_debit`
- `sole_proprietorship_business_expenses`
- `sole_proprietorship_cash_flow_statement`
- `sole_proprietorship_credit_info`
- `sole_proprietorship_credits`
- `sole_proprietorship_current_asset`
- `sole_proprietorship_current_liabilities`
- `sole_proprietorship_debits`
- `sole_proprietorship_equity`
- `sole_proprietorship_existing_loans`
- `sole_proprietorship_financial_info`
- `sole_proprietorship_gst`
- `sole_proprietorship_gst_analysis`
- `sole_proprietorship_gst_returns`
- `sole_proprietorship_hygiene_check`
- `sole_proprietorship_income_sources`
- `sole_proprietorship_itr`
- `sole_proprietorship_itr_and_financials`
- `sole_proprietorship_liabilities`
- `sole_proprietorship_non_current_asset`
- `sole_proprietorship_non_current_liabilities`
- `sole_proprietorship_other_income_and_expenses`
- `sole_proprietorship_personal_expenses`
- `sole_proprietorship_profit_and_loss_account`
- `sole_proprietorship_salary`

_Total nested form keys: 92; native field entries walked: 1001_
