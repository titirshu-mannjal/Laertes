borrowers = Map.get(info.application, :borrowers, [])
companies = Map.get(info.application, :companies, [])
partnership_firms = Map.get(info.application, :partnership_firms, [])
sole_proprietorships = Map.get(info.application, :sole_proprietorships, [])

# Not used for EV Finserv
cm_average_bank_balance = 100_000
pf_average_bank_balance = 100_000
sp_average_bank_balance = 100_000
sales_threshold = 10_000
credit_score = 725
avg_monthly_credits = 10
avg_monthly_debits = 5
account_balance_threshold = 50_000

# Applicable values
loan_amount_limiter = 160_000
bkyc_list = ["GST", "Udhyam", "Shop & Establishment"]

# Util functions - TODO - move to code base
# Converts money struct to amount value
return_amount = fn x ->
  %{amount: val} = x
  val/100
end

# Loan amount converted from money struct
loan_amount = Map.get(info.application.loan_requirement || %{}, :applied_loan_amount, %{amount: 0}) |> return_amount.()
loan_requirement = info.application.loan_requirement || %{}
property_info = info.application.property_info |> List.first() || %{}

# Date difference from today
date_diff_today = fn
  nil -> 0
  x -> Date.diff(Date.utc_today(), x)
end

# Date difference between 2 dates
date_diff = fn
  nil, nil -> 0
  x, y -> Date.diff(y, x)
end

# Calculate Age from birthday
calculate_age = fn
  nil -> 0
  x -> ((Date.diff(Date.utc_today(), x)) / 365) |> floor
end

# Calculate interest rate using loan amount, annual interest rate and tenure in months
calculate_emi = fn
  amount, annual_interest_rate, tenure_in_months ->
    monthly_interest_rate = annual_interest_rate / (12 * 100)
    numerator = amount * monthly_interest_rate * :math.pow(1 + monthly_interest_rate, tenure_in_months)
    denominator = :math.pow(1 + monthly_interest_rate, tenure_in_months) - 1
    emi = numerator / denominator
    emi
end

udf = fn
  data ->
    Map.get(data || %{}, :udfd, %{}) || %{}
end

# Validator function to check if a param in the udf map is nil or empty
validate_udf_params = fn udf, param, val ->
  value = Map.get(udf, param, nil)
  if value not in [nil, ""] and value == val, do: true, else: false
end

sp_applicant = Enum.find(sole_proprietorships || [], fn sp -> sp.applicant_type == "Applicant" end) || %{}
info.application.sanction_details

deployment_checklist = []

checklist_title = ["Sr. No.", "Document Name", "Status"]

################# OPERATIONAL DOCUMENTS #################
operational_documents = [
  "Audited Financials for last 3 years along with audit report (Standalone & Consolidated if applicable)",
  "Provisional Financials for FY25",
  "Projected Financials for the next 3 Years",
  "Brief background of Directors and Promoters/Partners / Business Model – write up",
  "Details of company products, revenue channel and month wise/geography wise sale details – Write up",
  "Operational figures (Branch matrix / segment matrix / sale count etc.) – FY25",
  "Month on Month debtor, creditor figures and Inventory figures along with ageing – For previous 6 months",
  "Stock statement for previous 6 months (if shared with other bankers)",
  "Bank statements for FY25 of all the banks where turnover of the company and repayment is routed",
  "GST returns for FY25 (GSTR-3B)",
  "Shareholding Pattern on fully diluted basis – latest",
  "Details for TOP 10 customers and Suppliers and nature and amount of transaction with them during FY25",
  "Details for TOP 10 Debtors and Creditors O/s as of June-25",
  "UDYAM Registration certificate, if registered",
  "Fund Raised in FY25 (Investors name and valuation details), and Fund raise plan for FY26 and Investors details",
  "Break up of Cash and Cash equivalents as of June-25 – Lien and on-lien details",
  "Latest debt profile of the company along with sanction letters and repayment schedule"
]

# Serial numbers of documents that are marked as Available (rest are Not Present)
available_docs = [1, 3, 4, 6, 9, 10, 13, 14, 16, 7, 12]

ops_docs_list =
  operational_documents
  |> Enum.with_index(1)
  |> Enum.map(fn {doc, idx} ->
    status =
      if idx in available_docs,
        do: ["badge-info", "Available"],
        else: ["badge-error", "Not\u00A0Available"]

    [to_string(idx), doc, status]
  end)

info = if Enum.any?(ops_docs_list, fn [_, _, status] -> status == ["badge-error", "Not\u00A0Available"] end),
  do: check(info, "OPERATIONAL DOCUMENTS CHECKLIST", :failed),
  else: check(info, "OPERATIONAL DOCUMENTS CHECKLIST", :passed)

deployment_checklist = deployment_checklist ++ [table("Operational Documents Checklist", :table, [checklist_title | ops_docs_list])]
################# OPERATIONAL DOCUMENTS #################

deployment_checklist

info = if deployment_checklist not in [nil, []], do: section(info, "PRE-DISBURSEMENT CHECKLIST", :section, deployment_checklist), else: info
