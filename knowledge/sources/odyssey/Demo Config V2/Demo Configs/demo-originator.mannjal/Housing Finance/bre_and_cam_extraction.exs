
################################ BRE LOGIC START #################################


borrowers = Map.get(info.application, :borrowers, [])
companies = Map.get(info.application, :companies, [])
partnership_firms = Map.get(info.application, :partnership_firms, [])
sole_proprietorships = Map.get(info.application, :sole_proprietorships, [])

cm_average_bank_balance = 100_000
pf_average_bank_balance = 100_000
sp_average_bank_balance = 100_000
sales_threshold = 10_000
credit_score = 725
avg_monthly_credits = 10
avg_monthly_debits = 5
account_balance_threshold = 50_000
loan_amount_limiter = 500_000
loan_purpose_list = ["Inventory purchase", "Working capital for business", "Small capex for business expansion", "Loan consolidation for all micro finance loans for single obligation"]
bkyc_list = ["Udhyam"]

# Util functions - TODO - move to code base
# Converts money struct to amount value
return_amount = fn x ->
  case x do
    nil -> 0
    %{amount: val} when is_number(val) -> val/100
    %{amount: val} when is_nil(val) -> 0
    _ -> 0
  end
end

# Loan amount converted from money struct
loan_amount = Map.get((info.application || %{}).loan_requirement || %{}, :applied_loan_amount, %{amount: 0}) |> return_amount.()

# Date difference from today
date_diff_today = fn
  x ->
    if x == nil, do: 0, else: Date.diff(Date.utc_today(), x)
end

# Date difference between 2 dates
date_diff = fn
  x, y ->
    if x == nil or y == nil, do: 0, else: Date.diff(y, x)
end

# Calculate Age from birthday
calculate_age = fn
  x ->
    if x == nil, do: 0, else: ((Date.diff(Date.utc_today(), x)) / 365) |> floor
end

to_bool = fn
  x -> if x not in ["false", nil], do: true, else: false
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

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"]


sp_demographics = []
sp_banking = []
sp_business = []
sp_income = []
net_income = 0
obligations = 0

sp_applicant_list = Enum.filter(sole_proprietorships || [], fn sp ->
  Map.get(sp || %{}, :applicant_type, "") == "Applicant"
end) || []

# Define immediate family relationships
immediate_family = ["Parent", "Child", "Spouse", "Sibling", "Mother", "Father", "Son", "Daughter", "Wife", "Husband", "Brother", "Sister"]

# Gender and Co-Applicant Relationship Check (executed once, not per sole_proprietorship)
# Get all co-applicants
co_applicants = Enum.filter(sole_proprietorships || [], fn x ->
  Map.get(x || %{}, :applicant_type, "") == "Co-Applicant"
end)

# Check for female applicant/co-applicant
has_female = Enum.any?(sole_proprietorships || [], fn x ->
  Map.get(x || %{}, :gender, "") == "Female"
end)

# Check co-applicant relationships
valid_relationship = Enum.any?(co_applicants, fn co_app ->
  Map.get(co_app || %{}, :relationship_with_applicant, "") in immediate_family
end)

gender_coapplicant_result = cond do
  # All conditions met
  length(co_applicants) > 0 and has_female and valid_relationship ->
    [["Gender & Co-Applicant",
      "All Requirements Met",
      ["badge-success", "Pass"],
      "Female applicant and valid co-applicant relationship verified",
      "Co-Applicant Required Section"]]

  # No co-applicant
  length(co_applicants) == 0 ->
    [["Gender & Co-Applicant",
      "Missing Co-Applicant",
      ["badge-warning", "Deviation"],
      "Co-applicant is mandatory",
      "Co-Applicant Required Section"]]

  # No female applicant/co-applicant
  not has_female ->
    [["Gender & Co-Applicant",
      "No Female Applicant",
      ["badge-warning", "Deviation"],
      "At least one female applicant/co-applicant required",
      "Co-Applicant Required Section"]]

  # Invalid relationship
  not valid_relationship ->
    [["Gender & Co-Applicant",
      "Invalid Co-Applicant Relationship",
      ["badge-warning", "Deviation"],
      "Co-applicant must be an immediate family member",
      "Co-Applicant Required Section"]]

  # Catch all other cases
  true ->
    [["Gender & Co-Applicant",
      "Requirements Not Met",
      ["badge-warning", "Deviation"],
      "Check female applicant and co-applicant relationship requirements",
      "Co-Applicant Required Section"]]
end

sp_demographics = sp_demographics ++ gender_coapplicant_result

# Residential Ownership Check
sp_demographics = Enum.reduce(sp_applicant_list || [], sp_demographics, fn sp, acc ->
  # Get family info and KYC detailsFbre
  family_info = Map.get(sp || %{}, :sole_proprietorship_family_info, %{})
  kyc_info = Map.get(sp || %{}, :sole_proprietorship_kyc_info, []) || []

  # Check for ownership proof documents
  has_ownership_proof = Enum.any?(kyc_info, fn ki ->
    doc_type = Map.get(ki || %{}, :document_type, "")
    verification_status = Map.get(ki || %{}, :verification_status, "")

    # Check if document is ownership proof and verified
    doc_type in ["Electricity Bill", "Water Bill", "Gas Bill", "Property Tax Receipt", "telephone bill", "certificate from governing body"] &&
    verification_status == "Yes"
  end)

  sp_name = Map.get(sp || %{}, :name, "Unknown")
  if has_ownership_proof do
    acc ++ [["Resi Ownership",
            "Ownership Proof Verified - " <> sp_name,
            ["badge-success", "Pass"],
            "Residence ownership proof verified",
            "Negative/Caution Profiles Section & Business & Reference Section"]]
  else
    acc ++ [["Resi Ownership",
            "Missing Ownership Proof - " <> sp_name,
            ["badge-warning", "Deviation"],
            "ownership proof not available/verified",
            "Negative/Caution Profiles Section & Business & Reference Section"]]
  end
end)

# Banking rules
loan_requirement = Map.get(info.application || %{}, :loan_requirement, %{}) || %{}

# ========== FOIR CALCULATION - COMPREHENSIVE LOGIC ==========
# Helper function to round numbers (handles both integers and floats)
round_value = fn value, decimals ->
  case value do
    nil -> 0.0
    val when is_number(val) -> val |> Kernel.*(1.0) |> Float.round(decimals)
    _ -> 0.0
  end
end

# Helper to extract amount from various formats (converts to rupees)
# This is more comprehensive than return_amount - handles Money structs, nil, etc.
extract_amount_rupees = fn value ->
  case value do
    nil -> 0
    %Money{} = money -> div(money.amount, 100)
    %{amount: val} when is_number(val) -> val/100
    %{amount: val} when is_nil(val) -> 0
    amount when is_integer(amount) -> amount
    amount when is_float(amount) -> trunc(amount)
    amount when is_binary(amount) ->
      case Integer.parse(String.trim(amount)) do
        {int_value, _} -> int_value
        :error ->
          case Float.parse(String.trim(amount)) do
            {float_value, _} -> trunc(float_value)
            :error -> 0
          end
      end
    _ -> 0
  end
end

# Industry Margin Mapping
industry_margins = %{
  "Agri cultivation" => %{urban: 75, rural: 75},
  "Dairy / Milk production" => %{urban: 65, rural: 65},
  "Allied agri activities" => %{urban: 55, rural: 55},
  "Retail Trade" => %{urban: 25, rural: 25},
  "Wholesale Trade" => %{urban: 15, rural: 15},
  "Manufacturing" => %{urban: 30, rural: 30},
  "Services / Job works" => %{urban: 45, rural: 45},
  "Salary / Rental / Pension / Interest" => %{urban: 100, rural: 100}
}

# Helper function to get industry margin based on nature of business and locality
# Matches udc.exs logic: check for rural first, then urban, default to urban if neither found
get_industry_margin = fn business_name, locality ->
  # Normalize business name: trim and try case-insensitive lookup
  business_name_normalized = (business_name || "") |> String.trim()

  # Try exact match first, then case-insensitive match
  margins = case Map.get(industry_margins, business_name_normalized) do
    nil ->
      # Try case-insensitive lookup
      found_key = Enum.find(Map.keys(industry_margins), fn key ->
        String.downcase(String.trim(key)) == String.downcase(business_name_normalized)
      end)
      if found_key, do: Map.get(industry_margins, found_key), else: %{urban: 20, rural: 25}
    found -> found
  end

  locality_str = (locality || "") |> String.trim()
  locality_lower = String.downcase(locality_str)

  is_rural = String.contains?(locality_lower, "rural")
  is_urban = String.contains?(locality_lower, "urban")

  # Match udc.exs logic: check rural first, then urban, default to urban
  cond do
    is_rural -> Map.get(margins, :rural, 25)
    is_urban -> Map.get(margins, :urban, 20)
    true -> Map.get(margins, :urban, 20)  # Default to urban if neither found
  end
end

# Product checks removed as per updated policy (single product policy enforced by ranges below)

# Calculate Banking Credit Assessment Income Summary from raw data
# Returns list of {business_name, avg_business_credits, operating_expenses, net_income_before_factoring}
calculate_banking_credit_summaries = fn sp ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, []) || []
  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []

  # Get all banking analyses from all bank accounts
  Enum.flat_map(bank_accounts, fn bank_account ->
    analyses = Map.get(bank_account || %{}, :sole_proprietorship_banking_analysis, []) || []

    Enum.map(analyses, fn analysis ->
      analysis_id = Map.get(analysis, :id) || Map.get(analysis, "id") || ""
      label = Map.get(analysis, :label) || Map.get(analysis, "label") || "Banking Analysis"

      # Get breakdown records for this analysis - IT'S PLURAL: breakdowns (with 's')
      breakdown_records = case Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") do
        nil -> []
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end

      # Calculate average business credits from breakdown records (convert to rupees)
      {total_business_credits_rupees, record_count} = Enum.reduce(breakdown_records, {0, 0}, fn record, {acc_total, acc_count} ->
        credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                 Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") || %{}

        business_credits_value = Map.get(credit, :business_credits) || Map.get(credit, "business_credits")
        business_credits_rupees = extract_amount_rupees.(business_credits_value)

        case business_credits_rupees do
          0 -> {acc_total, acc_count}
          amount -> {acc_total + amount, acc_count + 1}
        end
      end)

      average_business_credits_rupees = case record_count do
        0 -> 0
        count -> div(total_business_credits_rupees, count)
      end

      # Calculate operating expenses from other income records (sum of all monthly expense amounts)
      # Monthly expense amounts are in the sole_proprietorship_business_expenses association
      total_operating_expenses_rupees = Enum.reduce(other_income_entries, 0, fn record, acc ->
        business_expenses = Map.get(record, :sole_proprietorship_business_expenses) ||
                           Map.get(record, "sole_proprietorship_business_expenses") || %{}

        expense1_value = Map.get(business_expenses, :monthly_expense_amount_1) ||
                         Map.get(business_expenses, "monthly_expense_amount_1")
        expense2_value = Map.get(business_expenses, :monthly_expense_amount_2) ||
                         Map.get(business_expenses, "monthly_expense_amount_2")
        expense3_value = Map.get(business_expenses, :monthly_expense_amount_3) ||
                         Map.get(business_expenses, "monthly_expense_amount_3")

        expense1 = extract_amount_rupees.(expense1_value)
        expense2 = extract_amount_rupees.(expense2_value)
        expense3 = extract_amount_rupees.(expense3_value)

        acc + expense1 + expense2 + expense3
      end)

      # Calculate Net Monthly Income (before factoring) = Average Business Credits - Operating Expenses
      net_income_before_factoring_rupees = average_business_credits_rupees - total_operating_expenses_rupees

      # Only return a summary if we have valid data (at least some business credits)
      if record_count > 0 and average_business_credits_rupees > 0 do
        {
          label,
          average_business_credits_rupees,
          total_operating_expenses_rupees,
          net_income_before_factoring_rupees
        }
      else
        nil
      end
    end)
    |> Enum.filter(&(&1 != nil))
  end)
  |> List.flatten()
end

# Calculate PD Income Assessment Income Summary from raw data
# Returns list of {business_name, total_net_revenue, operating_expenses, net_income_before_factoring}
calculate_pd_income_summaries = fn sp ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  itr_financials = Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []

  Enum.map(itr_financials, fn itr_entry ->
    # Get income sources from this ITR entry
    income_sources = Map.get(itr_entry, :sole_proprietorship_income_sources, []) || []

    # Calculate Total Net Revenue = sum of (Per month Sale * Sale Price) for all income sources (in rupees)
    total_net_revenue_rupees = Enum.reduce(income_sources, 0, fn record, acc ->
      per_month_sale = Map.get(record, :value_1)
      sale_price = Map.get(record, :field_2)

      per_month_rupees = extract_amount_rupees.(per_month_sale)
      sale_price_rupees = extract_amount_rupees.(sale_price)

      case {per_month_rupees, sale_price_rupees} do
        {0, _} -> acc
        {_, 0} -> acc
        {per_month, sale} when per_month > 0 and sale > 0 ->
          acc + (per_month * sale)
        _ -> acc
      end
    end)

    # Calculate total Operating Expenses from all income source records (in rupees)
    total_operating_expenses_rupees = Enum.reduce(income_sources, 0, fn record, acc ->
      operating_expenses_value = Map.get(record, :operating_expenses) || Map.get(record, "operating_expenses")
      expense_amount_rupees = extract_amount_rupees.(operating_expenses_value)
      acc + expense_amount_rupees
    end)

    # Calculate Net Monthly Income (before factoring) = Total Net Revenue - Operating Expenses
    net_income_before_factoring_rupees = total_net_revenue_rupees - total_operating_expenses_rupees

    business_name = "Business #{length(itr_financials)}"

    {
      business_name,
      total_net_revenue_rupees,
      total_operating_expenses_rupees,
      net_income_before_factoring_rupees
    }
  end)
end

# Calculate Other Income & Expenses Income Summary from raw data
# Returns list of {business_name, avg_revenue, operating_expenses, net_income_before_factoring}
calculate_other_income_summaries = fn sp ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []

  Enum.map(other_income_entries, fn record ->
    udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
    business_name = Map.get(udfd, "Business Name*") ||
                    Map.get(udfd, "Business Name") ||
                    Map.get(record, :business_name) ||
                    Map.get(record, "business_name") ||
                    "Business"

    # Get Month 1, 2, 3 Revenue
    month1_revenue = Map.get(udfd, "Month 1 Revenue*")
    month2_revenue = Map.get(udfd, "Month 2 Revenue*")
    month3_revenue = Map.get(udfd, "Month 3 Revenue*")

    amount1 = extract_amount_rupees.(month1_revenue)
    amount2 = extract_amount_rupees.(month2_revenue)
    amount3 = extract_amount_rupees.(month3_revenue)

    # Calculate Average Net Monthly Revenue
    revenue_count = [amount1, amount2, amount3] |> Enum.filter(fn x -> x > 0 end) |> length()
    avg_revenue = case revenue_count do
      0 -> 0
      count -> div(amount1 + amount2 + amount3, count)
    end

    # Calculate Operating Expenses
    # Monthly expense amounts are in the sole_proprietorship_business_expenses association
    business_expenses = Map.get(record, :sole_proprietorship_business_expenses) ||
                       Map.get(record, "sole_proprietorship_business_expenses") || %{}

    expense1_value = Map.get(business_expenses, :monthly_expense_amount_1) ||
                     Map.get(business_expenses, "monthly_expense_amount_1")
    expense2_value = Map.get(business_expenses, :monthly_expense_amount_2) ||
                     Map.get(business_expenses, "monthly_expense_amount_2")
    expense3_value = Map.get(business_expenses, :monthly_expense_amount_3) ||
                     Map.get(business_expenses, "monthly_expense_amount_3")

    expense1 = extract_amount_rupees.(expense1_value)
    expense2 = extract_amount_rupees.(expense2_value)
    expense3 = extract_amount_rupees.(expense3_value)
    operating_expenses = expense1 + expense2 + expense3

    # Net Monthly Income (before factoring) = Average Net Monthly Revenue - Operating Expenses
    net_income_before_factoring = avg_revenue - operating_expenses

    # Only return a summary if we have valid data (at least some revenue)
    if avg_revenue > 0 do
      {business_name, avg_revenue, operating_expenses, net_income_before_factoring}
    else
      nil
    end
  end)
  |> Enum.filter(&(&1 != nil))
end
# ROI and Tenure checks removed from BANKING-OVERALL (handled elsewhere if needed)
sp_banking = sp_banking

sp_banking

# Business rules
# Checks if the loan purpose is one of the allowed list

end_use = Map.get(loan_requirement || %{}, :end_use, nil)
sp_business = if (loan_requirement not in [%{}, nil] and end_use != nil and end_use not in loan_purpose_list) do
  sp_business ++ [["Loan Purpose Verification", "Non-Permissible Loan Purpose", ["badge-warning", "Deviation"], "Loan Purpose is not specified/Loan Can't be granted for the requested purpose", "Loan Purpose Section"]]
else
  sp_business ++ [["Loan Purpose Verification", "Loan Purpose Verified", ["badge-success", "Pass"], "None", "Loan Purpose Section"]]
end

# Loan Requirement Assessment Summary Section
sp_loan_requirement = []
sp_loan_requirement = if loan_requirement not in [%{}, nil] do
  applied_loan_tenure = Map.get(loan_requirement, :applied_loan_tenure, nil)
  applied_loan_interest = Map.get(loan_requirement, :applied_loan_interest, nil)
  end_use_value = Map.get(loan_requirement, :end_use, nil)

  # 1. Loan Amount Assessment (₹2,00,000 to ₹15,00,000)
  loan_amount_status = cond do
    loan_amount == nil or loan_amount <= 0 ->
      ["badge-error", "Failed"]
    loan_amount >= 200_000 and loan_amount <= 1_500_000 ->
      ["badge-success", "Pass"]
    loan_amount < 200_000 ->
      ["badge-warning", "Deviation"]
    loan_amount > 1_500_000 ->
      ["badge-warning", "Deviation"]
    true ->
      ["badge-error", "Failed"]
  end

  loan_amount_action = cond do
    loan_amount == nil or loan_amount <= 0 ->
      "Loan amount must be specified"
    loan_amount >= 200_000 and loan_amount <= 1_500_000 ->
      "None"
    loan_amount < 200_000 ->
      "Loan amount below minimum threshold (₹2,00,000)"
    loan_amount > 1_500_000 ->
      "Loan amount exceeds maximum threshold (₹15,00,000)"
    true ->
      "Loan amount assessment error"
  end

  sp_loan_requirement = sp_loan_requirement ++ [["Loan Amount",
    "₹#{if loan_amount != nil, do: trunc(loan_amount) |> Integer.to_string() |> String.replace(~r/(\d)(?=(\d{3})+(?!\d))/, "\\1,"), else: "0"}",
    loan_amount_status,
    loan_amount_action,
    "Loan Amount Guidelines Section"]]

  # 2. Tenure Assessment (36 to 60 months)
  tenure_status = cond do
    applied_loan_tenure == nil ->
      ["badge-error", "Failed"]
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_tenure in 36..60 ->
      ["badge-success", "Pass"]
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_tenure < 36 ->
      ["badge-error", "Failed"]
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_tenure > 60 ->
      ["badge-error", "Failed"]
    # Loan amount outside allowed range
    loan_amount < 200_000 or loan_amount > 1_500_000 ->
      ["badge-warning", "Deviation"]
    true ->
      ["badge-warning", "Deviation"]
  end

  tenure_action = cond do
    applied_loan_tenure == nil ->
      "Tenure not specified"
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_tenure in 36..60 ->
      "None"
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_tenure < 36 ->
      "Minimum tenure is 36 months"
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_tenure > 60 ->
      "Maximum tenure is 60 months"
    # Loan amount outside allowed range
    loan_amount < 200_000 ->
      "Loan amount below minimum - tenure assessment not applicable"
    loan_amount > 1_500_000 ->
      "Loan amount above maximum - tenure assessment not applicable"
    true ->
      "Tenure not within policy range (36-60 months)"
  end

  sp_loan_requirement = sp_loan_requirement ++ [["Tenure",
    "#{if applied_loan_tenure != nil, do: applied_loan_tenure, else: "Not Specified"} months",
    tenure_status,
    tenure_action,
    "Loan Tenure Guidelines Section"]]

  # 3. Interest Rate Assessment (24% to 26%)
  interest_status = cond do
    applied_loan_interest == nil ->
      ["badge-error", "Failed"]
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_interest >= 24.0 and applied_loan_interest <= 26.0 ->
      ["badge-success", "Pass"]
    true ->
      ["badge-warning", "Deviation"]
  end

  interest_action = cond do
    applied_loan_interest == nil ->
      "Interest rate not specified"
    loan_amount >= 200_000 and loan_amount <= 1_500_000 and applied_loan_interest >= 24.0 and applied_loan_interest <= 26.0 ->
      "None"
    loan_amount >= 200_000 and loan_amount <= 1_500_000 ->
      "Interest rate should be 24-26%"
    true ->
      "Interest rate not within policy range (24-26%)"
  end

  sp_loan_requirement = sp_loan_requirement ++ [["Interest Rate",
    "#{if applied_loan_interest != nil, do: applied_loan_interest, else: "Not Specified"}%",
    interest_status,
    interest_action,
    "Pricing Policy Section"]]

  # 4. Loan Purpose Assessment
  purpose_status = if end_use_value != nil and end_use_value in loan_purpose_list,
    do: ["badge-success", "Pass"],
    else: ["badge-warning", "Deviation"]

  purpose_action = if end_use_value != nil and end_use_value in loan_purpose_list,
    do: "None",
    else: "Loan purpose must be from approved list"

  sp_loan_requirement = sp_loan_requirement ++ [["Loan Purpose",
    end_use_value || "Not Specified",
    purpose_status,
    purpose_action,
    "Loan Purpose Section"]]

  sp_loan_requirement
else
  # No loan requirement data available
  [["Loan Amount", "Not Specified", ["badge-error", "Failed"], "Loan requirement data missing", "Loan Amount Guidelines Section"],
   ["Tenure", "Not Specified", ["badge-error", "Failed"], "Loan requirement data missing", "Loan Tenure Guidelines Section"],
   ["Interest Rate", "Not Specified", ["badge-error", "Failed"], "Loan requirement data missing", "Pricing Policy Section"],
   ["Loan Purpose", "Not Specified", ["badge-error", "Failed"], "Loan requirement data missing", "Loan Purpose Section"]]
end

# Checks if there are atleast 2 verification details for the sole propreitorship
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sole_proprietorship, b ->
  # Get financial info
  financial_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_financial_info, %{}) || %{}

  # Check for income documents
  has_itr = length(Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []) > 0
  has_salary = length(Map.get(financial_info, :sole_proprietorship_salary, []) || []) > 0
  has_other_income = length(Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []) > 0

  has_income_docs = has_itr or has_salary or has_other_income
  sp_name = Map.get(sole_proprietorship || %{}, :name, "Unknown")

  cond do
    # Pass if income docs available
    has_income_docs ->
      b ++ [["Income Documentation",
             sp_name <> " - Income Documents Verified",
             ["badge-success", "Pass"],
             "None",
             "Income Documents Section"]]

    # Deviation allowed for small loans
    loan_amount <= 99_000 ->
      b ++ [["Income Documentation",
             sp_name <> " - Income Documents Missing",
             ["badge-warning", "Deviation"],
             "Income documents not available for UBL-1",
             "Income Documents Section"]]

    # Fail for larger loans without docs
    true ->
      b ++ [["Income Documentation",
             sp_name <> " - Income Documents Missing",
             ["badge-warning", "Deviation"],
             "Income documentation mandatory for loan amount > 99,000",
             "Income Documents Section"]]
  end
end)

# Checks if kyc info entries exists for sole proprietorships and if there are no failed KYC checks
sp_demographics = Enum.reduce(sole_proprietorships || [], sp_demographics, fn sp, acc ->
  kyc_info = Map.get(sp || %{}, :sole_proprietorship_kyc_info, []) || []
  sp_name = Map.get(sp || %{}, :name, "Unknown")

  # Check for verified PAN
  has_pan = Enum.any?(kyc_info, fn x ->
    Map.get(x || %{}, :document_type, "") == "PAN" and
    Map.get(x || %{}, :verification_status, "") == "Yes"
  end)

  # Check for verified Aadhaar
  has_aadhaar = Enum.any?(kyc_info, fn x ->
    Map.get(x || %{}, :document_type, "") in ["Aadhaar", "Aadhar"] and
    Map.get(x || %{}, :verification_status, "") == "Yes"
  end)

  # Check for verified Form 60
  has_form60 = Enum.any?(kyc_info, fn x ->
    Map.get(x || %{}, :document_type, "") == "Form 60" and
    Map.get(x || %{}, :verification_status, "") == "Yes"
  end)

  # Check for verified Voter ID
  has_voter_id = Enum.any?(kyc_info, fn x ->
    Map.get(x || %{}, :document_type, "") in ["Voter ID", "Voter Id", "VoterID"] and
    Map.get(x || %{}, :verification_status, "") == "Yes"
  end)

  # Check if address is present in borrower info
  current_address = Map.get(sp || %{}, :current_address, "")
  permanent_address = Map.get(sp || %{}, :permanent_address, "")
  address_line_1 = Map.get(sp || %{}, :address_line_1, "")
  address = Map.get(sp || %{}, :address, "")

  has_address = current_address not in [nil, ""] or
                permanent_address not in [nil, ""] or
                address_line_1 not in [nil, ""] or
                address not in [nil, ""]

  # Validate KYC documents
  # Valid if: (PAN + Aadhaar) OR (Form 60 + Voter ID + Aadhaar) AND Address is present
  valid_kyc = ((has_pan and has_aadhaar) or (has_form60 and has_voter_id and has_aadhaar)) and has_address

  # Determine appropriate message
  {status, message, action} = cond do
    valid_kyc ->
      {["badge-success", "Pass"], sp_name <> " - ID & Address Proof Verified", "None"}

    not has_address ->
      {["badge-warning", "Deviation"], sp_name <> " - Address Missing", "Address information required in borrower info"}

    true ->
      {["badge-warning", "Deviation"], sp_name <> " - Missing or Incorrect Proof", "Required: (PAN + Aadhaar) OR (Form 60 + Voter ID + Aadhaar) + Address"}
  end

  acc = acc ++ [["Identity & Address Proof", message, status, action, "KYC Policy Section"]]
  # Checks if any of the sole proprietorship is obligated for foir
  credit_info = Map.get(sp || %{}, :sole_proprietorship_credit_info, []) || []
  ach = Enum.any?(credit_info, fn ci ->
    existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) || []
    Enum.any?(existing_loans, fn vl ->
      Map.get(vl || %{}, :obligated_for_foir, false)
    end)
  end)
  # Checks if dpb for all sole proprietorships are present
  dob = Map.get(sp || %{}, :dob, nil)
  applicant_type = Map.get(sp || %{}, :applicant_type, "")
  acc = if dob != nil do
    age = calculate_age.(dob)
    cond do
      # Applicant: 21-60 years
      applicant_type == "Applicant" and age in 21..60 ->
        acc ++ [["Age Validation", "Age Verified - #{age} years", ["badge-success", "Pass"], "None", "Age Validation Section"]]
      # Co-Applicant/Guarantor: 18-70 years
      applicant_type in ["Co-Applicant", "Guarantor"] and age in 18..70 ->
        acc ++ [["Age Validation", "Age Verified - #{age} years", ["badge-success", "Pass"], "None", "Age Validation Section"]]
      # Deviation cases
      applicant_type == "Applicant" ->
        expected_range = "21-60 years"
        acc ++ [["Age Validation", "Age Not Within Required Range - #{age} years", ["badge-warning", "Deviation"], "Age must be between #{expected_range}", "Age Validation Section"]]
      applicant_type in ["Co-Applicant", "Guarantor"] ->
        expected_range = "18-70 years"
        acc ++ [["Age Validation", "Age Not Within Required Range - #{age} years", ["badge-warning", "Deviation"], "Age must be between #{expected_range}", "Age Validation Section"]]
      true ->
        acc ++ [["Age Validation", "Age Not Within Required Range - #{age} years", ["badge-warning", "Deviation"], "Please verify applicant type and age requirements", "Age Validation Section"]]
    end
  else
    acc ++ [["Age Validation", "Age Data Not Present", ["badge-warning", "Deviation"], "Please provide age data", "Age Validation Section"]]
  end

end)

"WORKS - 2"

sp_applicant = Enum.find(sole_proprietorships || [], fn sp ->
  Map.get(sp || %{}, :applicant_type, "") == "Applicant"
end) || %{}
# Checks if an applicant is present and if they have the kyc docs in the bkyc list and they are verified
sp_business = if sp_applicant not in [nil, %{}] do
  kyc_info = Map.get(sp_applicant, :sole_proprietorship_kyc_info, []) || []
  if Enum.any?(kyc_info, fn ki ->
    Map.get(ki || %{}, :document_type, "") in bkyc_list and Map.get(ki || %{}, :verification_status, "") == "Yes"
  end),
    do: sp_business ++ [["BKYC", "Business KYC Verified", ["badge-success", "Pass"], "None", "KYC Policy Section"]],
    else: sp_business ++ [["BKYC", "Missing Business KYC Documents", ["badge-warning", "Deviation"], "Udhyam Required for Business KYC", "KYC Policy Section"]]
else
  sp_business ++ [["BKYC", "Missing Business KYC Documents", ["badge-warning", "Deviation"], "Udhyam Required for Business KYC", "KYC Policy Section"]]
end

# Checks if any business checks fail and adds it to checks section
info = if Enum.any?(sp_business, fn [_,_,x,_, _] -> x in [["badge-warning", "Deviation"], ["badge-warning", "Deviation"]] end),
  do: check(info, "BUSINESS AND REFERENCES", :failed),
  else: check(info, "BUSINESS AND REFERENCES", :passed)

"WORKS - 3"


# NET INCOME CALCULATIONS
net_income = 0
net_income = Enum.reduce(sole_proprietorships || [], net_income, fn sole_proprietorship, income ->
  financial_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_financial_info, %{}) || %{}
  itr_financials = Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []

  # Get business income from P&L
  income_pnl = List.first(itr_financials)
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:sole_proprietorship_debits, %{})
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:ebidta, %{amount: 0}) || %{amount: 0}

  income_pnl = return_amount.(income_pnl)

  # Get other income
  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []
  other_income = Enum.reduce(other_income_entries, 0, fn ie, oi ->
    net_monthly_income = Map.get(ie || %{}, :net_monthly_income, %{amount: 0}) || %{amount: 0}
    oi + return_amount.(net_monthly_income)
  end)

  # Get salary income
  salary_entries = Map.get(financial_info, :sole_proprietorship_salary, []) || []
  salary = Enum.reduce(salary_entries, 0, fn salary, s ->
    net_salary = Map.get(salary || %{}, :net_salary, %{amount: 0}) || %{amount: 0}
    s + return_amount.(net_salary)
  end)

  # Add all income sources
  income + ((income_pnl/12) + salary + other_income)
end)

net_monthly_business_income = 0
net_monthly_business_income = Enum.reduce(sole_proprietorships || [], net_monthly_business_income, fn sole_proprietorship, income ->
  financial_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_financial_info, %{}) || %{}
  itr_financials = Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []

  # Get business income from P&L
  income_pnl = List.first(itr_financials)
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:sole_proprietorship_debits, %{})
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:ebidta, %{amount: 0}) || %{amount: 0}

  income_pnl = return_amount.(income_pnl)

  # Get other income
  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []
  other_income = Enum.reduce(other_income_entries, 0, fn ie, oi ->
    net_monthly_income = Map.get(ie || %{}, :net_monthly_income, %{amount: 0}) || %{amount: 0}
    oi + return_amount.(net_monthly_income)
  end)

  # Add all income sources
  income + ((income_pnl/12) + other_income)
end)


total_outstanding = Enum.reduce(sole_proprietorships || [], 0, fn sole_proprietorship, obligation ->
  credit_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_credit_info, []) || []
  ob = Enum.reduce(credit_info, 0, fn ci, sum ->
    existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) || []
    valid_loans = Enum.filter(existing_loans, fn vl ->
      Map.get(vl || %{}, :obligated_for_foir, false) and Map.get(vl || %{}, :loan_type, "") == "Unsecured"
    end)
    sum_obliged = Enum.reduce(valid_loans, 0, fn vl, s ->
      outstanding_amount = Map.get(vl || %{}, :outstanding_amount, %{amount: 0}) || %{amount: 0}
      s = s + return_amount.(outstanding_amount)
    end)
    sum = sum + sum_obliged
  end)
  obligation = obligation + ob
end)

# Net Cash Flow Calculation - Commented out
# net_cash_flow = 0
# net_cash_flow = Enum.reduce(sole_proprietorships || [], net_cash_flow, fn sole_proprietorship, cash_flow ->
#   # Get business income from P&L
#   turnover = (sole_proprietorship.sole_proprietorship_financial_info.sole_proprietorship_gst || %{})
#                |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#                |> Map.get(:sole_proprietorship_gst_returns, [])
#                |> List.first()
#                |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#                |> Map.get(:sole_proprietorship_gst_analysis, %{})
#                |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#                |> Map.get(:turnover) || %{amount: 0}
#
#   turnover = return_amount.(turnover)
#
#   expenses = Enum.reduce(sole_proprietorship.sole_proprietorship_financial_info.sole_proprietorship_other_income_and_expenses || [], 0, fn ie, oi ->
#     oi + (return_amount.(ie.sole_proprietorship_business_expenses.total_business_expenses || %{amount: 0}) * 12) + (return_amount.(ie.sole_proprietorship_personal_expenses.total_personal_expense || %{amount: 0}) * 12)
#   end)
#
#   # Get other income
#
#   # Get salary income
#   cash_flow + (turnover - expenses)
# end)

# Set net_cash_flow to 0 since calculation is commented out
net_cash_flow = 0

# House Expenses Calculation - Commented out
# house_expenses = 0
# house_expenses = Enum.reduce(sole_proprietorships || [], house_expenses, fn sole_proprietorship, cash_flow ->
#   # Get salary income
#   expenses = Enum.reduce(sole_proprietorship.sole_proprietorship_financial_info.sole_proprietorship_other_income_and_expenses || [], 0, fn ie, oi ->
#     oi + return_amount.(ie.sole_proprietorship_personal_expenses.total_personal_expense || %{amount: 0})
#   end)
#   cash_flow + expenses
# end)

# Set house_expenses to 0 since calculation is commented out
house_expenses = 0

"WORKS - 4"
# OBLIGATIONS

obligations = Enum.reduce(sole_proprietorships || [], 0, fn sole_proprietorship, obligation ->
  credit_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_credit_info, []) || []
  ob = Enum.reduce(credit_info, 0, fn ci, sum ->
    existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) || []
    valid_loans = Enum.filter(existing_loans, fn vl ->
      Map.get(vl || %{}, :obligated_for_foir, false)
    end)
    sum_obliged = Enum.reduce(valid_loans, 0, fn vl, s ->
      monthly_obligations = Map.get(vl || %{}, :monthly_obligations, %{amount: 0}) || %{amount: 0}
      s = s + return_amount.(monthly_obligations)
    end)
    sum = sum + sum_obliged
  end)
  obligation = obligation + ob
end)

"WORKS - 5"
monthly_emi = if loan_requirement not in [%{}, nil] do
  applied_loan_interest = Map.get(loan_requirement, :applied_loan_interest, nil)
  applied_loan_tenure = Map.get(loan_requirement, :applied_loan_tenure, nil)
  if loan_amount != nil and loan_amount != 0 and applied_loan_interest != nil and applied_loan_interest != 0 and applied_loan_tenure != nil and applied_loan_tenure != 0,
    do: calculate_emi.(loan_amount, applied_loan_interest, applied_loan_tenure),
    else: 0
else
  0
end

"WORKS - 6"

# ========== COMPREHENSIVE FOIR CALCULATION (UDC-aligned, paise math) ==========
# Money parsing helpers (paise/rupees)
parse_money_paise = fn value ->
  cond do
    match?(%Money{}, value) -> value.amount
    is_map(value) and Map.has_key?(value, :amount) -> Map.get(value, :amount)
    is_map(value) and Map.has_key?(value, "amount") -> Map.get(value, "amount")
    is_integer(value) -> value
    is_float(value) -> trunc(value)
    is_binary(value) ->
      case Float.parse(String.trim(value)) do
        {val, _} -> trunc(val)
        :error -> 0
      end
    true -> 0
  end
end

parse_money_rupees = fn value ->
  cond do
    match?(%Money{}, value) -> value.amount / 100
    is_map(value) and Map.has_key?(value, :amount) -> Map.get(value, :amount) / 100
    is_map(value) and Map.has_key?(value, "amount") -> Map.get(value, "amount") / 100
    is_integer(value) -> value
    is_float(value) -> value
    is_binary(value) ->
      case Float.parse(String.trim(value)) do
        {val, _} -> val
        :error -> 0
      end
    true -> 0
  end
end

parse_udf_number = fn value ->
  cond do
    is_integer(value) -> value
    is_float(value) -> trunc(value)
    is_binary(value) ->
      case Float.parse(String.trim(value)) do
        {val, _} -> trunc(val)
        :error -> 0
      end
    match?(%Money{}, value) -> div(value.amount, 100)
    is_map(value) and Map.has_key?(value, :amount) -> div(Map.get(value, :amount), 100)
    true -> 0
  end
end

# Operating expenses helper (matches UDC)
extract_operating_expenses_rupees = fn other_income_records ->
  Enum.reduce(other_income_records, 0, fn record, acc ->
    record_udf = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

    expense1 =
      Map.get(record, :monthly_expense_amount_1) ||
        Map.get(record, "monthly_expense_amount_1") ||
        Map.get(record_udf, "Monthly expense amount 1")

    expense2 =
      Map.get(record, :monthly_expense_amount_2) ||
        Map.get(record, "monthly_expense_amount_2") ||
        Map.get(record_udf, "Monthly expense amount 2")

    expense3 =
      Map.get(record, :monthly_expense_amount_3) ||
        Map.get(record, "monthly_expense_amount_3") ||
        Map.get(record_udf, "Monthly expense amount 3")

    acc + parse_udf_number.(expense1) + parse_udf_number.(expense2) + parse_udf_number.(expense3)
  end)
end

# Global average business credits in rupees (used for factoring)
compute_avg_business_credits_rupees = fn ->
  sp_applicant_list
  |> Enum.reduce({0, 0}, fn sp, {total_credits, total_count} ->
    financial_infos =
      case Map.get(sp, :sole_proprietorship_financial_info) do
        list when is_list(list) -> list
        %{} = info -> [info]
        _ -> []
      end

    financial_infos
    |> Enum.reduce({total_credits, total_count}, fn info, {credits_acc, count_acc} ->
      bank_accounts =
        case Map.get(info, :sole_proprietorship_bank_accounts) do
          list when is_list(list) -> list
          %{} = account -> [account]
          _ -> []
        end

      bank_accounts
      |> Enum.reduce({credits_acc, count_acc}, fn account, {ba_credits, ba_count} ->
        analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []

        analyses
        |> Enum.reduce({ba_credits, ba_count}, fn analysis, {an_credits, an_count} ->
          breakdowns =
            Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
              []
            |> case do
              nil -> []
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          breakdowns
          |> Enum.reduce({an_credits, an_count}, fn record, {br_credits, br_count} ->
            credit =
              Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                %{}

            business_credits_amount =
              case Map.get(credit, :business_credits) || Map.get(credit, "business_credits") do
                %Money{} = money -> money.amount
                %{amount: amount} -> amount
                amount when is_integer(amount) -> amount
                _ -> nil
              end

            case business_credits_amount do
              nil -> {br_credits, br_count}
              amount -> {br_credits + amount, br_count + 1}
            end
          end)
        end)
      end)
    end)
  end)
  |> case do
    {_, 0} -> 0
    {total, count} -> total / count / 100
  end
end

avg_business_credits_rupees = compute_avg_business_credits_rupees.()

# Income calculations (paise)
compute_business_income_for_foir_paise = fn ->
  sole_proprietorships
  |> Enum.reduce(0, fn sp, acc ->
    business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
    get_business_info_by_idx = fn idx ->
      Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
    end
    get_industry_margin_for_idx = fn idx ->
      business_info = get_business_info_by_idx.(idx)
      business_info_udf = udf.(business_info)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      locality = Map.get(business_info_udf, "Locality Type*")
      get_industry_margin.(nob, locality)
    end

    financial_infos =
      case Map.get(sp, :sole_proprietorship_financial_info) do
        list when is_list(list) -> list
        %{} = info -> [info]
        _ -> []
      end

    analyses_with_expenses =
      financial_infos
      |> Enum.flat_map(fn info ->
        other_income_records =
          Map.get(info, :sole_proprietorship_other_income_and_expenses) ||
            Map.get(info, "sole_proprietorship_other_income_and_expenses") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        total_operating_expenses_rupees = extract_operating_expenses_rupees.(other_income_records)

        bank_accounts =
          case Map.get(info, :sole_proprietorship_bank_accounts) do
            list when is_list(list) -> list
            %{} = account -> [account]
            _ -> []
          end

        bank_accounts
        |> Enum.flat_map(fn account ->
          analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []
          Enum.map(analyses, fn analysis -> {analysis, total_operating_expenses_rupees} end)
        end)
      end)

    analyses_with_expenses
    |> Enum.with_index()
    |> Enum.reduce(acc, fn {{analysis, total_operating_expenses_rupees}, analysis_idx}, acc2 ->
      breakdowns =
        Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
          Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
          []

      breakdown_records =
        case breakdowns do
          nil -> []
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end

      {total_business_credits_paise, record_count} =
        breakdown_records
        |> Enum.reduce({0, 0}, fn record, {sum, count} ->
          credit =
            Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
              Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
              %{}

          business_credits_amount =
            case Map.get(credit, :business_credits) || Map.get(credit, "business_credits") do
              %Money{} = money -> money.amount
              %{amount: amount} -> amount
              amount when is_integer(amount) -> amount
              _ -> nil
            end

          case business_credits_amount do
            nil -> {sum, count}
            amount -> {sum + amount, count + 1}
          end
        end)

      average_business_credits_paise =
        case record_count do
          0 -> 0
          count -> div(total_business_credits_paise, count)
        end

      base_revenue_rupees = average_business_credits_paise / 100
      net_income_rupees = max(base_revenue_rupees - total_operating_expenses_rupees, 0)

      net_margin =
        if base_revenue_rupees > 0 do
          (net_income_rupees / base_revenue_rupees) * 100
        else
          nil
        end

      industry_margin = get_industry_margin_for_idx.(analysis_idx)

      effective_margin =
        case {net_margin, industry_margin} do
          {nm, im} when is_number(nm) and is_number(im) -> min(nm, im)
          _ -> nil
        end

      income_considered_rupees =
        if effective_margin && base_revenue_rupees > 0 do
          base_revenue_rupees * (effective_margin / 100)
        else
          0
        end

      acc2 + trunc(income_considered_rupees * 100)
    end)
  end)
end

compute_kachha_income_for_foir_paise = fn ->
  sole_proprietorships
  |> Enum.reduce(0, fn sp, acc ->
    business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
    get_business_info_by_idx = fn idx ->
      Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
    end
    get_industry_margin_for_idx = fn idx ->
      business_info = get_business_info_by_idx.(idx)
      business_info_udf = udf.(business_info)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      locality = Map.get(business_info_udf, "Locality Type*")
      get_industry_margin.(nob, locality)
    end

    financial_info =
      Map.get(sp, :sole_proprietorship_financial_info) ||
        Map.get(sp, "sole_proprietorship_financial_info") ||
        %{}

    other_income_records =
      Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
        Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
        []
      |> case do
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end

    other_income_records
    |> Enum.with_index()
    |> Enum.reduce(acc, fn {record, record_idx}, acc2 ->
      udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

      month1 = Map.get(udfd_record, "Month 1 Revenue*")
      month2 = Map.get(udfd_record, "Month 2 Revenue*")
      month3 = Map.get(udfd_record, "Month 3 Revenue*")

      amount1 = parse_udf_number.(month1)
      amount2 = parse_udf_number.(month2)
      amount3 = parse_udf_number.(month3)

      average_net_monthly_revenue_rupees = div(amount1 + amount2 + amount3, 3)
      total_operating_expenses_rupees = extract_operating_expenses_rupees.([record])
      base_revenue_rupees = average_net_monthly_revenue_rupees

      factor =
        if base_revenue_rupees > 0 and avg_business_credits_rupees / base_revenue_rupees > 0.75 do
          1.0
        else
          0.75
        end

      net_margin =
        if base_revenue_rupees > 0 do
          ((base_revenue_rupees - total_operating_expenses_rupees) * factor / base_revenue_rupees) * 100
      else
        nil
      end

      industry_margin = get_industry_margin_for_idx.(record_idx)

      effective_margin =
        case {net_margin, industry_margin} do
          {nm, im} when is_number(nm) and is_number(im) -> min(nm, im)
          _ -> nil
        end

      income_considered_rupees =
        if effective_margin && base_revenue_rupees > 0 do
          base_revenue_rupees * (effective_margin / 100)
        else
          0
        end

      acc2 + trunc(income_considered_rupees * 100)
    end)
  end)
end

compute_pd_income_for_foir_paise = fn ->
  sp_applicant_list
  |> Enum.reduce(0, fn sp, acc ->
    business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
    get_business_info_by_idx = fn idx ->
      Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
    end
    get_industry_margin_for_idx = fn idx ->
      business_info = get_business_info_by_idx.(idx)
      business_info_udf = udf.(business_info)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      locality = Map.get(business_info_udf, "Locality Type*")
      get_industry_margin.(nob, locality)
    end

    financial_info =
      Map.get(sp, :sole_proprietorship_financial_info) ||
        Map.get(sp, "sole_proprietorship_financial_info") ||
        %{}

    itr_entries =
      case Map.get(financial_info, :sole_proprietorship_itr_and_financials) || Map.get(financial_info, "sole_proprietorship_itr_and_financials") do
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end

    itr_entries
    |> Enum.with_index()
    |> Enum.reduce(acc, fn {itr, itr_idx}, acc2 ->
      income_sources =
        case Map.get(itr, :sole_proprietorship_income_sources) || Map.get(itr, "sole_proprietorship_income_sources") do
          nil -> []
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end

      income_sources
      |> Enum.reduce(acc2, fn record, acc3 ->
        udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

        per_month_sale_value = Map.get(record, :value_1) || Map.get(record, "value_1") || 0
        sale_price_value = Map.get(record, :field_2) || Map.get(record, "field_2") || 0
        operating_expense_value =
          Map.get(udfd_record, "Operating Expense") ||
            Map.get(record, :operating_expenses) ||
            Map.get(record, "operating_expenses") ||
            Map.get(record, :value_3) ||
            0

        per_month_sale_units = parse_udf_number.(per_month_sale_value)
        sale_price_rupees = parse_udf_number.(sale_price_value)
        revenue_rupees = per_month_sale_units * sale_price_rupees
        expense_rupees = parse_udf_number.(operating_expense_value)

        factor =
          if revenue_rupees > 0 and avg_business_credits_rupees / revenue_rupees > 0.75 do
            1.0
          else
            0.75
          end

        net_margin =
          if revenue_rupees > 0 do
            ((revenue_rupees - expense_rupees) * factor / revenue_rupees) * 100
          else
            nil
          end

        industry_margin = get_industry_margin_for_idx.(itr_idx)

        effective_margin =
          case {net_margin, industry_margin} do
            {nm, im} when is_number(nm) and is_number(im) -> min(nm, im)
            _ -> nil
          end

        income_considered_rupees =
          if effective_margin && revenue_rupees > 0 do
            revenue_rupees * (effective_margin / 100)
          else
            0
          end

        acc3 + trunc(income_considered_rupees * 100)
      end)
    end)
  end)
end

compute_salary_income_paise = fn ->
  sp_applicant_list
  |> Enum.reduce(0, fn sp, acc ->
    financial_info =
      Map.get(sp, :sole_proprietorship_financial_info) ||
        Map.get(sp, "sole_proprietorship_financial_info") ||
        %{}

    salary_records =
      Map.get(financial_info, :sole_proprietorship_salary) ||
        Map.get(financial_info, "sole_proprietorship_salary") ||
        []
      |> case do
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end

    salary_records
    |> Enum.reduce(acc, fn salary_record, acc2 ->
      net_salary = Map.get(salary_record, :net_salary) || Map.get(salary_record, "net_salary")
      credited_to_bank = Map.get(salary_record, :credited_to_bank) || Map.get(salary_record, "credited_to_bank") || false
      salary_amount_paise = parse_money_paise.(net_salary)
      factoring_ratio = if credited_to_bank, do: 1.0, else: 0.75
      acc2 + trunc(salary_amount_paise * factoring_ratio)
    end)
  end)
end

compute_existing_emi_paise = fn ->
  sp_applicant_list
  |> Enum.reduce(0, fn sp, acc ->
    credit_infos =
      Map.get(sp, :sole_proprietorship_credit_info) ||
        Map.get(sp, "sole_proprietorship_credit_info") ||
        []
      |> case do
        list when is_list(list) -> list
        %{} = info -> [info]
        _ -> []
      end

    credit_infos
    |> Enum.reduce(acc, fn credit_info, acc2 ->
      existing_loans =
        Map.get(credit_info, :sole_proprietorship_existing_loans) ||
          Map.get(credit_info, "sole_proprietorship_existing_loans") ||
          []
        |> case do
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end

      existing_loans
      |> Enum.reduce(acc2, fn loan, acc3 ->
        obligated_for_foir = Map.get(loan, :obligated_for_foir) || Map.get(loan, "obligated_for_foir") || false

        if obligated_for_foir do
          acc3
        else
          monthly_obligations = Map.get(loan, :monthly_obligations) || Map.get(loan, "monthly_obligations")
          acc3 + parse_money_paise.(monthly_obligations)
        end
      end)
    end)
  end)
end

business_income_for_foir_paise = compute_business_income_for_foir_paise.()
kachha_income_for_foir_paise = compute_kachha_income_for_foir_paise.()
pd_income_for_foir_paise = compute_pd_income_for_foir_paise.()
salary_income_paise = compute_salary_income_paise.()
existing_emi_paise = compute_existing_emi_paise.()

# Calculate Business Credits breakdown (aggregate all analyses)
# Include both applicants and co-applicants (like PD assessment and kaccha bills)
business_credits_breakdown = sole_proprietorships
|> Enum.reduce(%{net_income_before: 0, net_income_after: 0, income_for_foir: 0, industry_margins: []}, fn sp, acc ->
  business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
  get_business_info_by_idx = fn idx ->
    Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
  end
  get_industry_margin_for_idx = fn idx ->
    business_info = get_business_info_by_idx.(idx)
    business_info_udf = udf.(business_info)
    nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
    locality = Map.get(business_info_udf, "Locality Type*")
    get_industry_margin.(nob, locality)
  end

  financial_infos = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> list
    %{} = info -> [info]
    _ -> []
  end

  analyses_with_expenses = financial_infos
  |> Enum.flat_map(fn info ->
    other_income_records = Map.get(info, :sole_proprietorship_other_income_and_expenses) ||
                           Map.get(info, "sole_proprietorship_other_income_and_expenses") ||
                           []
    |> case do
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end

    total_operating_expenses_rupees = extract_operating_expenses_rupees.(other_income_records)

    bank_accounts = case Map.get(info, :sole_proprietorship_bank_accounts) do
      list when is_list(list) -> list
      %{} = account -> [account]
      _ -> []
    end

    bank_accounts
    |> Enum.flat_map(fn account ->
      analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []
      Enum.map(analyses, fn analysis -> {analysis, total_operating_expenses_rupees} end)
    end)
  end)

  analyses_with_expenses
  |> Enum.with_index()
  |> Enum.reduce(acc, fn {{analysis, total_operating_expenses_rupees}, analysis_idx}, acc2 ->
    breakdowns = Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                 Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                 []

    breakdown_records = case breakdowns do
      nil -> []
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end

    {total_business_credits_paise, record_count} = breakdown_records
    |> Enum.reduce({0, 0}, fn record, {sum, count} ->
      credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
               Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
               %{}

      business_credits_amount = case Map.get(credit, :business_credits) || Map.get(credit, "business_credits") do
        %Money{} = money -> money.amount
        %{amount: amount} -> amount
        amount when is_integer(amount) -> amount
        _ -> nil
      end

      case business_credits_amount do
        nil -> {sum, count}
        amount -> {sum + amount, count + 1}
      end
    end)

    average_business_credits_paise = case record_count do
      0 -> 0
      count -> div(total_business_credits_paise, count)
    end

    base_revenue_rupees = average_business_credits_paise / 100
    net_income_rupees = max(base_revenue_rupees - total_operating_expenses_rupees, 0)

    net_margin = if base_revenue_rupees > 0 do
      (net_income_rupees / base_revenue_rupees) * 100
    else
      nil
    end

    industry_margin = get_industry_margin_for_idx.(analysis_idx)

    effective_margin = case {net_margin, industry_margin} do
      {nm, im} when is_number(nm) and is_number(im) -> min(nm, im)
      _ -> nil
    end

    income_considered_rupees = if effective_margin && base_revenue_rupees > 0 do
      base_revenue_rupees * (effective_margin / 100)
    else
      0
    end

    updated_industry_margins = if industry_margin != nil do
      acc2.industry_margins ++ [industry_margin]
    else
      acc2.industry_margins
    end

    %{
      net_income_before: acc2.net_income_before + net_income_rupees,
      net_income_after: acc2.net_income_after + net_income_rupees,  # No factoring for business credits
      income_for_foir: acc2.income_for_foir + income_considered_rupees,
      industry_margins: updated_industry_margins
    }
  end)
end)

avg_business_credits_industry_margin = case business_credits_breakdown.industry_margins do
  [] -> nil
  margins -> Enum.sum(margins) / length(margins)
end

# Calculate PD Income breakdown (aggregate all ITR entries)
# Only consider applicants/co-applicants who have PD income entries
pd_income_breakdown = sole_proprietorships
|> Enum.filter(fn sp ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  itr_entries = case Map.get(financial_info, :sole_proprietorship_itr_and_financials) || Map.get(financial_info, "sole_proprietorship_itr_and_financials") do
    list when is_list(list) -> list
    %{} = record -> [record]
    _ -> []
  end

  # Only include if there are ITR entries with income sources
  Enum.any?(itr_entries, fn itr ->
    income_sources = case Map.get(itr, :sole_proprietorship_income_sources) || Map.get(itr, "sole_proprietorship_income_sources") do
      nil -> []
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end
    length(income_sources) > 0
  end)
end)
|> Enum.reduce(%{net_income_before: 0, net_income_after: 0, income_for_foir: 0, industry_margins: [], total_revenue: 0}, fn sp, acc ->
  business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
  get_business_info_by_idx = fn idx ->
    Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
  end
  get_industry_margin_for_idx = fn idx ->
    business_info = get_business_info_by_idx.(idx)
    business_info_udf = udf.(business_info)
    nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
    locality = Map.get(business_info_udf, "Locality Type*")
    get_industry_margin.(nob, locality)
  end

  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  itr_entries = case Map.get(financial_info, :sole_proprietorship_itr_and_financials) || Map.get(financial_info, "sole_proprietorship_itr_and_financials") do
    list when is_list(list) -> list
    %{} = record -> [record]
    _ -> []
  end

  itr_entries
  |> Enum.with_index()
  |> Enum.reduce(acc, fn {itr, itr_idx}, acc2 ->
    income_sources = case Map.get(itr, :sole_proprietorship_income_sources) || Map.get(itr, "sole_proprietorship_income_sources") do
      nil -> []
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end

    income_sources
    |> Enum.reduce(acc2, fn record, acc3 ->
      udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

      per_month_sale_value = Map.get(record, :value_1) || Map.get(record, "value_1") || 0
      sale_price_value = Map.get(record, :field_2) || Map.get(record, "field_2") || 0
      operating_expense_value = Map.get(udfd_record, "Operating Expense") ||
                                Map.get(record, :operating_expenses) ||
                                Map.get(record, "operating_expenses") ||
                                Map.get(record, :value_3) ||
                                0

      per_month_sale_units = parse_udf_number.(per_month_sale_value)
      sale_price_rupees = parse_udf_number.(sale_price_value)
      revenue_rupees = per_month_sale_units * sale_price_rupees
      expense_rupees = parse_udf_number.(operating_expense_value)

      # Net Monthly Income (Before Factoring)
      net_income_before_rupees = revenue_rupees - expense_rupees

      # Factor is calculated per-record for income calculation, but we'll calculate aggregate factor later
      factor = if revenue_rupees > 0 and avg_business_credits_rupees / revenue_rupees > 0.75 do
        1.0
      else
        0.75
      end

      # Net Monthly Income (After Factoring)
      net_income_after_rupees = net_income_before_rupees * factor

      net_margin = if revenue_rupees > 0 do
        ((revenue_rupees - expense_rupees) * factor / revenue_rupees) * 100
      else
        nil
      end

      industry_margin = get_industry_margin_for_idx.(itr_idx)

      effective_margin = case {net_margin, industry_margin} do
        {nm, im} when is_number(nm) and is_number(im) -> min(nm, im)
        _ -> nil
      end

      income_considered_rupees = if effective_margin && revenue_rupees > 0 do
        revenue_rupees * (effective_margin / 100)
      else
        0
      end

      updated_industry_margins = if industry_margin != nil do
        acc3.industry_margins ++ [industry_margin]
      else
        acc3.industry_margins
      end

      %{
        net_income_before: acc3.net_income_before + net_income_before_rupees,
        net_income_after: acc3.net_income_after + net_income_after_rupees,
        income_for_foir: acc3.income_for_foir + income_considered_rupees,
        industry_margins: updated_industry_margins,
        total_revenue: acc3.total_revenue + revenue_rupees
      }
    end)
  end)
end)

# Calculate aggregate factor based on total PD revenue (not average of per-record factors)
pd_total_factor = if pd_income_breakdown.total_revenue > 0 and avg_business_credits_rupees / pd_income_breakdown.total_revenue > 0.75 do
  1.0
else
  0.75
end

avg_pd_industry_margin = case pd_income_breakdown.industry_margins do
  [] -> nil
  margins -> Enum.sum(margins) / length(margins)
end

applied_loan_amount_val = Map.get(loan_requirement, :applied_loan_amount) || Map.get(loan_requirement, "applied_loan_amount")
applied_loan_interest = Map.get(loan_requirement, :applied_loan_interest) || Map.get(loan_requirement, "applied_loan_interest")
applied_loan_tenure = Map.get(loan_requirement, :applied_loan_tenure) || Map.get(loan_requirement, "applied_loan_tenure")

prospective_emi_paise =
  case {applied_loan_amount_val, applied_loan_interest, applied_loan_tenure} do
    {nil, _, _} -> 0
    {_, nil, _} -> 0
    {_, _, nil} -> 0
    {amount_val, interest_val, tenure_val} when is_number(interest_val) and is_number(tenure_val) and tenure_val > 0 ->
      loan_amount_rupees = parse_money_rupees.(amount_val)

      if loan_amount_rupees > 0 and interest_val > 0 do
        monthly_rate = interest_val / 12 / 100
        numerator = loan_amount_rupees * monthly_rate * :math.pow(1 + monthly_rate, tenure_val)
        denominator = :math.pow(1 + monthly_rate, tenure_val) - 1
        emi_rupees = numerator / denominator
        trunc(emi_rupees * 100)
      else
        0
      end

    _ ->
      0
  end

total_emi_paise = existing_emi_paise + prospective_emi_paise

# FOIR calculations (single-layer selection)
compute_foir = fn income_paise ->
  denominator = salary_income_paise + income_paise

  cond do
    denominator <= 0 -> nil
    total_emi_paise == 0 -> 0.0
    true -> (total_emi_paise / denominator) * 100
  end
end

foir_business = compute_foir.(business_income_for_foir_paise)
foir_kachha = compute_foir.(kachha_income_for_foir_paise)
foir_pd = compute_foir.(pd_income_for_foir_paise)

# Product checks removed: always consider all three FOIR assessments when available
assessment_options =
  [{:business_credits, foir_business}, {:kachha_bills, foir_kachha}, {:pd_income, foir_pd}]
  |> Enum.filter(fn {_k, v} -> is_number(v) end)

{selected_assessment, selected_foir} =
  case assessment_options do
    [] -> {:none, nil}
    options -> Enum.min_by(options, fn {_k, v} -> v end)
  end

selected_income_paise =
  case selected_assessment do
    :business_credits -> business_income_for_foir_paise
    :kachha_bills -> kachha_income_for_foir_paise
    :pd_income -> pd_income_for_foir_paise
    _ -> 0
  end

selected_indicator = fn assessment_type ->
  if selected_assessment == assessment_type do
    " ✓ (Selected)"
  else
    ""
  end
end

format_foir = fn foir_value ->
  case foir_value do
    value when is_number(value) -> :erlang.float_to_binary(value * 1.0, decimals: 2) <> "%"
    _ -> "Enter Data"
  end
end

format_money_from_paise = fn amount_paise ->
  cond do
    is_nil(amount_paise) -> "-"
    amount_paise == 0 -> "₹0.00"
    true -> "₹" <> :erlang.float_to_binary(amount_paise / 100, decimals: 2)
  end
end

comparison_table_rows = [
  [
    ["text", "Business Credits FOIR"],
    ["text", format_foir.(foir_business) <> selected_indicator.(:business_credits)]
  ],
  [
    ["text", "Kachha Bills FOIR"],
    ["text", format_foir.(foir_kachha) <> selected_indicator.(:kachha_bills)]
  ],
  [
    ["text", "PD Income Assessment FOIR"],
    ["text", format_foir.(foir_pd) <> selected_indicator.(:pd_income)]
  ]
]

comparison_table = [
  "list",
  ["Assessment Selection - FOIR", comparison_table_rows],
  [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
]

total_income_considered_paise = salary_income_paise + selected_income_paise

# Personal expenses (paise)
total_personal_expenses_paise =
  sp_applicant_list
  |> Enum.reduce(0, fn sp, total ->
    financial_info =
      case Map.get(sp, :sole_proprietorship_financial_info) do
        list when is_list(list) -> List.first(list) || %{}
        %{} = info -> info
        _ -> %{}
      end

    other_income_entries =
      Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
        Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
        []

    sp_personal_expenses = Enum.reduce(other_income_entries, 0, fn entry, sum ->
      personal_expenses =
        Map.get(entry, :sole_proprietorship_personal_expenses) ||
          Map.get(entry, "sole_proprietorship_personal_expenses") ||
          %{}

      personal_expenses_list =
        case personal_expenses do
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end

      Enum.reduce(personal_expenses_list, sum, fn pe_record, acc ->
        personal_expenses_udf =
          Map.get(pe_record, :udfd) ||
            Map.get(pe_record, "udfd") ||
            %{}

        house_rent = Map.get(pe_record, :house_rent_per_month) || Map.get(pe_record, "house_rent_per_month")
        children_education = Map.get(pe_record, :children_education_per_month) || Map.get(pe_record, "children_education_per_month")
        medical_cost = Map.get(pe_record, :medical_cost_per_month) || Map.get(pe_record, "medical_cost_per_month")
        other_personal_expense = Map.get(pe_record, :other_personal_expense_per_month) || Map.get(pe_record, "other_personal_expense_per_month")

        core_expenses_paise =
          [house_rent, children_education, medical_cost, other_personal_expense]
          |> Enum.reduce(0, fn value, field_acc ->
            if value != nil do
              amount_rupees = parse_money_rupees.(value)
              field_acc + trunc(amount_rupees * 100)
            else
              field_acc
            end
          end)

        udf_field_names = ["Life Insurance", "Health Insurance", "Vehicle Insurance", "Chit fund", "Electricity", "Groceries"]

        udf_expenses_paise =
          udf_field_names
          |> Enum.reduce(0, fn field_name, udf_acc ->
            field_value = Map.get(personal_expenses_udf, field_name)

            if field_value != nil and field_value != "" do
              amount_rupees = parse_money_rupees.(field_value)
              udf_acc + trunc(amount_rupees * 100)
            else
              udf_acc
            end
          end)

        acc + core_expenses_paise + udf_expenses_paise
      end)
    end)

    total + sp_personal_expenses
  end)

free_cash_flows_paise = total_income_considered_paise - existing_emi_paise - prospective_emi_paise - total_personal_expenses_paise

# Unsecured POS (paise)
unsecured_loan_types =
  [
    "Personal Loan",
    "Business Loan",
    "Credit Card",
    "BNPL",
    "Cash Credit",
    "Overdraft",
    "Capsafe Loan",
    "JLG / MFI loan",
    "Consumer Durable loan",
    "Other Unsecured Term loan",
    "Other unsecured loan"
  ]
  |> Enum.map(fn t -> t |> String.downcase() |> String.trim() end)

unsecured_pos_paise =
  sole_proprietorships
  |> Enum.reduce(0, fn sp, total ->
    credit_infos =
      Map.get(sp, :sole_proprietorship_credit_info) ||
        Map.get(sp, "sole_proprietorship_credit_info") ||
        []
      |> case do
        list when is_list(list) -> list
        %{} = info -> [info]
        _ -> []
      end

    sp_unsecured = Enum.reduce(credit_infos, 0, fn ci, sum ->
      existing_loans =
        Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) ||
          Map.get(ci || %{}, "sole_proprietorship_existing_loans", []) ||
          []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

      loans_unsecured = Enum.reduce(existing_loans, 0, fn loan, unsecured_sum ->
        loan_type_raw = Map.get(loan || %{}, :loan_type, "") || Map.get(loan || %{}, "loan_type", "") || ""
        loan_type = loan_type_raw |> to_string() |> String.downcase() |> String.trim()
        outstanding_amount_value = Map.get(loan || %{}, :outstanding_amount, %{amount: 0}) || Map.get(loan || %{}, "outstanding_amount", %{amount: 0}) || %{amount: 0}

        if loan_type in unsecured_loan_types do
          unsecured_sum + parse_money_paise.(outstanding_amount_value)
        else
          unsecured_sum
        end
      end)

      sum + loans_unsecured
    end)

    total + sp_unsecured
  end)

# Turnover inputs driven by FOIR selection (product checks removed)
pd_allowed_for_turnover = true

turnover_assessment_options =
  [{:banking_credit, business_income_for_foir_paise}, {:other_income, kachha_income_for_foir_paise}] ++
    (if pd_allowed_for_turnover, do: [{:pd_income, pd_income_for_foir_paise}], else: [])
  |> Enum.filter(fn {_k, v} -> is_number(v) and v > 0 end)

{overall_source_type_for_turnover, _} =
  case turnover_assessment_options do
    [] -> {:banking_credit, business_income_for_foir_paise}
    options -> Enum.max_by(options, fn {_k, v} -> v end)
  end

monthly_base_revenue_rupees =
  case overall_source_type_for_turnover do
    :other_income ->
      sp_applicant_list
      |> Enum.reduce(0, fn sp, acc ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        other_income_records =
          Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
            Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        other_income_records
        |> Enum.reduce(acc, fn record, acc2 ->
          udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
          month1 = Map.get(udfd_record, "Month 1 Revenue*")
          month2 = Map.get(udfd_record, "Month 2 Revenue*")
          month3 = Map.get(udfd_record, "Month 3 Revenue*")
          amount1 = parse_udf_number.(month1)
          amount2 = parse_udf_number.(month2)
          amount3 = parse_udf_number.(month3)
          avg_revenue_rupees = div(amount1 + amount2 + amount3, 3)
          acc2 + avg_revenue_rupees
        end)
      end)

    :banking_credit ->
      sp_applicant_list
      |> Enum.reduce(0, fn sp, acc ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts) || Map.get(financial_info, "sole_proprietorship_bank_accounts") || []

        bank_accounts
        |> Enum.reduce(acc, fn account, acc2 ->
          analyses = Map.get(account, :sole_proprietorship_banking_analysis) || Map.get(account, "sole_proprietorship_banking_analysis") || []

          analyses
          |> Enum.reduce(acc2, fn analysis, acc3 ->
            breakdowns =
              Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                []
                |> case do
                  nil -> []
                  list when is_list(list) -> list
                  %{} = record -> [record]
                  _ -> []
                end

            {total_credits, count} =
              breakdowns
              |> Enum.reduce({0, 0}, fn record, {total_acc, count_acc} ->
                credit =
                  Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                    Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                    %{}

                business_credits_amount =
                  case Map.get(credit, :business_credits) ||
                         Map.get(credit, "business_credits") do
                    %Money{} = money -> money.amount
                    %{amount: amount} -> amount
                    amount when is_integer(amount) -> amount
                    _ -> nil
                  end

                case business_credits_amount do
                  nil -> {total_acc, count_acc}
                  amount -> {total_acc + amount, count_acc + 1}
                end
              end)

            avg_credits_rupees =
              case count do
                0 -> 0
                c -> (total_credits / 100) / c
              end

            acc3 + avg_credits_rupees
          end)
        end)
      end)

    :pd_income ->
      sp_applicant_list
      |> Enum.reduce(0, fn sp, acc ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        itr_entries =
          case Map.get(financial_info, :sole_proprietorship_itr_and_financials) || Map.get(financial_info, "sole_proprietorship_itr_and_financials") do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_entries
        |> Enum.reduce(acc, fn itr, acc2 ->
          income_sources =
            case Map.get(itr, :sole_proprietorship_income_sources) || Map.get(itr, "sole_proprietorship_income_sources") do
              nil -> []
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          total_revenue_rupees =
            income_sources
            |> Enum.reduce(0, fn record, revenue_acc ->
              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
              per_month_sale = Map.get(record, :value_1) || Map.get(record, "value_1") || 0
              sale_price = Map.get(record, :field_2) || Map.get(record, "field_2") || 0

              per_month_rupees = parse_udf_number.(per_month_sale)
              sale_price_rupees = parse_udf_number.(sale_price)
              operating_expense_value =
                Map.get(udfd, "Operating Expense") ||
                  Map.get(record, :operating_expenses) ||
                  Map.get(record, "operating_expenses") ||
                  Map.get(record, :value_3) ||
                  0
              expense_rupees = parse_udf_number.(operating_expense_value)
              net_revenue_rupees = max((per_month_rupees * sale_price_rupees) - expense_rupees, 0)
              revenue_acc + net_revenue_rupees
            end)

            acc2 + total_revenue_rupees
          end)
      end)
  end

# Annual salary (rupees)
total_salary_annual_rupees =
  sp_applicant_list
  |> Enum.reduce(0, fn sp, total ->
    financial_info =
      case Map.get(sp, :sole_proprietorship_financial_info) do
        list when is_list(list) -> List.first(list) || %{}
        %{} = info -> info
        _ -> %{}
      end

    salary_entries = Map.get(financial_info, :sole_proprietorship_salary) || Map.get(financial_info, "sole_proprietorship_salary") || []

    sp_salary = Enum.reduce(salary_entries, 0, fn salary_record, sum ->
      net_salary_value = Map.get(salary_record, :net_salary) ||
        Map.get(salary_record, "net_salary")
      net_salary_rupees = parse_money_rupees.(net_salary_value)
      sum + net_salary_rupees
    end)

    total + sp_salary
  end)

# Gross assessed annual turnover (rupees)
gross_assessed_annual_turnover_rupees = (monthly_base_revenue_rupees * 12) + (total_salary_annual_rupees * 12)

applied_loan_amount_rupees = parse_money_rupees.(applied_loan_amount_val)
total_unsecured_exposure_rupees = (unsecured_pos_paise / 100) + applied_loan_amount_rupees

unsecured_leverage_percentage =
  if gross_assessed_annual_turnover_rupees > 0 do
    (total_unsecured_exposure_rupees / gross_assessed_annual_turnover_rupees) * 100
  else
    0
  end

format_percentage = fn percentage_value ->
  if is_number(percentage_value) do
    :erlang.float_to_binary(percentage_value * 1.0, decimals: 2) <> "%"
  else
    "-"
  end
end

foir_table_rows_global =
  if selected_assessment != :none and is_number(selected_foir) do
    [
      [
        ["text", "Total Income considered for FOIR"],
        ["text", format_money_from_paise.(total_income_considered_paise)]
      ],
      [
        ["text", "Total EMI Obligations"],
        ["text", format_money_from_paise.(total_emi_paise)]
      ],
      [
        ["text", "FOIR"],
        ["text", format_foir.(selected_foir)]
      ],
      [
        ["text", "Free Cash Flows"],
        ["text", format_money_from_paise.(free_cash_flows_paise)]
      ],
      [
        ["text", "Unsecured POS"],
        ["text", format_money_from_paise.(unsecured_pos_paise)]
      ],
      [
        ["text", "Unsecured Leverage"],
        ["text", format_percentage.(unsecured_leverage_percentage)]
      ]
    ]
  else
    []
  end

foir_unavailable_message =
  if selected_assessment == :none do
    ["FOIR not available – no valid assessment option"]
  else
    []
  end

show_foir_table_global = length(foir_table_rows_global) > 0

# Preserve BRE UI sections with updated calculations
selected_income_for_foir_rupees = total_income_considered_paise / 100
total_existing_loan_emi_rupees = existing_emi_paise / 100
monthly_emi_rupees = prospective_emi_paise / 100
total_personal_expenses_rupees = total_personal_expenses_paise / 100
foir_percentage_value = selected_foir || 0

foir_status = if selected_assessment == :none, do: ["badge-warning", "Deviation"], else: ["badge-success", "Pass"]

# Backfill legacy summary variables with aggregates for downstream UI
business_breakdowns = [
  %{label: "Business Credits", net_income_before: business_credits_breakdown.net_income_before, factoring: nil, net_income_after: business_credits_breakdown.net_income_after, industry_margin: avg_business_credits_industry_margin, income_for_foir: business_income_for_foir_paise / 100},
  %{label: "Kachha Bills", net_income_before: nil, factoring: nil, net_income_after: nil, industry_margin: nil, income_for_foir: kachha_income_for_foir_paise / 100},
  %{label: "PD Income", net_income_before: pd_income_breakdown.net_income_before, factoring: pd_total_factor, net_income_after: pd_income_breakdown.net_income_after, industry_margin: avg_pd_industry_margin, income_for_foir: pd_income_for_foir_paise / 100}
] |> Enum.filter(fn row -> is_number(row.income_for_foir) and row.income_for_foir > 0 end)

salary_breakdowns =
  if salary_income_paise > 0 do
    [%{label: "Salary", net_salary: salary_income_paise / 100, factoring: nil, income_for_foir: salary_income_paise / 100}]
  else
    []
  end

foir_totals = %{
  business_breakdowns: business_breakdowns,
  salary_breakdowns: salary_breakdowns,
  source_types: if(selected_assessment == :none, do: [], else: [selected_assessment]),
  total_income_for_foir: total_income_considered_paise / 100
}

# Calculate per-person kaccha bills income (for both applicants and co-applicants)
# Using same logic as compute_kachha_income_for_foir_paise but per-person
per_person_kaccha_income = sole_proprietorships
|> Enum.map(fn sp ->
  person_name = Map.get(sp, :name, "Unknown") || Map.get(sp, "name", "Unknown")
  applicant_type = Map.get(sp, :applicant_type, "") || Map.get(sp, "applicant_type", "")
  person_label = "#{person_name} (#{applicant_type})"

  business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
  get_business_info_by_idx = fn idx ->
    Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
  end
  get_industry_margin_for_idx = fn idx ->
    business_info = get_business_info_by_idx.(idx)
    business_info_udf = udf.(business_info)
    nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
    locality = Map.get(business_info_udf, "Locality Type*")
    get_industry_margin.(nob, locality)
  end

  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  other_income_records = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) ||
                         Map.get(financial_info, "sole_proprietorship_other_income_and_expenses", []) ||
                         []
  |> case do
    list when is_list(list) -> list
    %{} = record -> [record]
    _ -> []
  end

  # Calculate all kaccha bills fields for this person (aggregating across all records)
  person_kaccha_data = other_income_records
  |> Enum.with_index()
  |> Enum.reduce(%{net_income_before: 0, net_income_after: 0, income_for_foir: 0, industry_margins: [], factors: []}, fn {record, record_idx}, acc ->
    udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

    month1 = Map.get(udfd_record, "Month 1 Revenue*")
    month2 = Map.get(udfd_record, "Month 2 Revenue*")
    month3 = Map.get(udfd_record, "Month 3 Revenue*")

    amount1 = parse_udf_number.(month1)
    amount2 = parse_udf_number.(month2)
    amount3 = parse_udf_number.(month3)

    average_net_monthly_revenue_rupees = div(amount1 + amount2 + amount3, 3)
    total_operating_expenses_rupees = extract_operating_expenses_rupees.([record])
    base_revenue_rupees = average_net_monthly_revenue_rupees

    # Net Monthly Income (Before Factoring)
    net_income_before_rupees = average_net_monthly_revenue_rupees - total_operating_expenses_rupees

    factor = if base_revenue_rupees > 0 and avg_business_credits_rupees / base_revenue_rupees > 0.75 do
      1.0
    else
      0.75
    end

    # Net Monthly Income (After Factoring)
    net_income_after_rupees = net_income_before_rupees * factor

    net_margin = if base_revenue_rupees > 0 do
      ((base_revenue_rupees - total_operating_expenses_rupees) * factor / base_revenue_rupees) * 100
    else
      nil
    end

    industry_margin = get_industry_margin_for_idx.(record_idx)

    effective_margin = case {net_margin, industry_margin} do
      {nm, im} when is_number(nm) and is_number(im) -> min(nm, im)
      _ -> nil
    end

    income_considered_rupees = if effective_margin && base_revenue_rupees > 0 do
      base_revenue_rupees * (effective_margin / 100)
    else
      0
    end

    # Aggregate values
    updated_industry_margins = if industry_margin != nil do
      acc.industry_margins ++ [industry_margin]
    else
      acc.industry_margins
    end

    %{
      net_income_before: acc.net_income_before + net_income_before_rupees,
      net_income_after: acc.net_income_after + net_income_after_rupees,
      income_for_foir: acc.income_for_foir + income_considered_rupees,
      industry_margins: updated_industry_margins,
      factors: acc.factors ++ [factor]
    }
  end)

  # Calculate average factoring and industry margin
  avg_factor = case person_kaccha_data.factors do
    [] -> nil
    factors -> Enum.sum(factors) / length(factors)
  end

  avg_industry_margin = case person_kaccha_data.industry_margins do
    [] -> nil
    margins -> Enum.sum(margins) / length(margins)
  end

  # Only include if there's income for FOIR
  if person_kaccha_data.income_for_foir > 0 do
    %{
      label: person_label,
      net_income_before: person_kaccha_data.net_income_before,
      factoring: avg_factor,
      net_income_after: person_kaccha_data.net_income_after,
      industry_margin: avg_industry_margin,
      income_for_foir: person_kaccha_data.income_for_foir
    }
  else
    nil
  end
end)
|> Enum.filter(&(&1 != nil))

# Create per-business breakdown table (excluding kaccha bills - will add per-person)
business_table_rows = Enum.map(foir_totals.business_breakdowns || [], fn business ->
  # Skip Kachha Bills - we'll add per-person entries instead
  if business.label == "Kachha Bills" do
    nil
  else
    [
      business.label,
      round_value.(business.net_income_before, 2),
      (if is_number(business.factoring), do: round_value.(business.factoring, 2), else: "—"),
      round_value.(business.net_income_after, 2),
      round_value.(business.industry_margin, 2),
      round_value.(business.income_for_foir, 2)
    ]
  end
end)
|> Enum.filter(&(&1 != nil))

# Add per-person kaccha bills rows
kaccha_table_rows = Enum.map(per_person_kaccha_income, fn person_data ->
  [
    "Kachha Bills - #{person_data.label}",
    round_value.(person_data.net_income_before, 2),
    (if is_number(person_data.factoring), do: round_value.(person_data.factoring, 2), else: "—"),
    round_value.(person_data.net_income_after, 2),
    round_value.(person_data.industry_margin, 2),
    round_value.(person_data.income_for_foir, 2)
  ]
end)

# Create salary breakdown table
salary_table_rows = Enum.map(foir_totals.salary_breakdowns || [], fn salary ->
  [
    salary.label,
    round_value.(salary.net_salary, 2),
    round_value.(salary.factoring, 2),
    "—",  # No "after factoring" for salary (it's already factored)
    "—",  # No industry margin for salary
    round_value.(salary.income_for_foir, 2)
  ]
end)

# Combine business, kaccha, and salary rows
all_table_rows = business_table_rows ++ kaccha_table_rows ++ salary_table_rows

business_table = if length(all_table_rows) > 0 do
  [
    ["Source", "Net Monthly Income (Before Factoring)", "Factoring", "Net Monthly Income (After Factoring)", "Industry Margin (%)", "Income Considered for FOIR"] |
    all_table_rows
  ]
else
  [
    ["Source", "Net Monthly Income (Before Factoring)", "Factoring", "Net Monthly Income (After Factoring)", "Industry Margin (%)", "Income Considered for FOIR"],
    ["No income sources found", "—", "—", "—", "—", "—"]
  ]
end

# Add FOIR CALCULATION - PER INCOME SOURCE table as the first table
info = summary(info, "FOIR CALCULATION - PER INCOME SOURCE", :table, business_table)

info =
  case {show_foir_table_global, foir_unavailable_message} do
    {true, _} ->
      summary(info, "FOIR", :list, [
        %{key: "INCOME ASSESSMENT", value: Atom.to_string(selected_assessment)},
        %{key: "TOTAL INCOME CONSIDERED FOR FOIR", value: round_value.(selected_income_for_foir_rupees, 2)},
        %{key: "FIXED OBLIGATIONS FOR FOIR", value: round_value.(total_existing_loan_emi_rupees, 2)},
        %{key: "EMI FOR PROPOSED LOAN", value: round_value.(monthly_emi_rupees, 2)},
        %{key: "SUM OF OBLIGATION AND EMI", value: round_value.(total_emi_paise / 100, 2)},
        %{key: "FOIR %", value: round_value.(foir_percentage_value, 2)},
        %{key: "STATUS", value: foir_status}
      ])

    {false, [msg]} ->
      summary(info, "FOIR", :list, [%{key: "NOTICE", value: msg}])

    _ ->
      info
  end

# Unsecured leverage summary
#unsecured_leverage_status = if unsecured_leverage_percentage <= 25, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]

#info =
#  summary(info, "UNSECURED LEVERAGE CALCULATION", :list, [
 #   %{key: "Unsecured POS", value: round_value.(unsecured_pos_paise / 100, 2)},
 #   %{key: "Applied Loan Amount", value: round_value.(applied_loan_amount_rupees, 2)},
 #   %{key: "Total Unsecured Exposure", value: round_value.(total_unsecured_exposure_rupees, 2)},
 #   %{key: "Gross Assessed Annual Turnover", value: round_value.(gross_assessed_annual_turnover_rupees, 2)},
 #   %{key: "Unsecured Leverage", value: Float.to_string(round_value.(unsecured_leverage_percentage, 2)) <> "%"},
 #   %{key: "STATUS", value: unsecured_leverage_status}
 # ])

# Turnover summary (Gross Assessed Annual Turnover
info = summary(info, "Turnover summary", :list, [
  %{key: "Gross Assessed Annual Turnover", value: round_value.(gross_assessed_annual_turnover_rupees, 2)}
])

# Free cash flow summary
cash_flow = free_cash_flows_paise / 100
cash_flow_status = if cash_flow > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]

info =
  summary(info, "CASH FLOWS", :list, [
    %{key: "Total Income (Considered for FOIR)", value: round_value.(selected_income_for_foir_rupees, 2)},
    %{key: "Fixed EMI Obligations", value: round_value.(total_existing_loan_emi_rupees, 2)},
    %{key: "EMI for Proposed Loan", value: round_value.(monthly_emi_rupees, 2)},
    %{key: "Personal Expenses", value: round_value.(total_personal_expenses_rupees, 2)},
    %{key: "Cash Flow", value: round_value.(cash_flow, 2)},
    %{key: "STATUS", value: cash_flow_status}
  ])

# Checks alignment
info = if foir_status == ["badge-success", "Pass"], do: check(info, "FOIR", :passed), else: check(info, "FOIR", :failed)

# Checks if any of the demographics check fails and adds it to checks section
info = if Enum.any?(sp_demographics || [], fn [_,_,x,_, _] -> x == ["badge-warning", "Deviation"] end) or length(sp_demographics || []) == 0,
  do: check(info, "DEMOGRAPHICS - OVERALL", :failed),
  else: check(info, "DEMOGRAPHICS - OVERALL", :passed)

# Adds Demographics checks to summary section if present
info = if sp_demographics != nil, do: summary(info, "DEMOGRAPHICS-OVERALL", :table, [summary_title | sp_demographics]), else: info


"WORKS - 8"

# Helper function to perform credit bureau checks
check_credit_bureau = fn(credit_info, person_type) ->
  credit_checks = []

  if credit_info not in [%{}, nil] do
    credit_bureau_raw = Map.get(credit_info, :credit_bureau, "") || ""
    credit_bureau = String.trim(credit_bureau_raw)
    credit_score_raw = Map.get(credit_info, :credit_score, nil)

    # Convert credit_score to integer if it's a string
    credit_score = case credit_score_raw do
      val when is_integer(val) -> val
      val when is_float(val) -> trunc(val)
      val when is_binary(val) ->
        case Integer.parse(val) do
          {int_val, _} -> int_val
          :error -> nil
        end
      _ -> credit_score_raw
    end

    credit_checks = case credit_bureau do
      "CIBIL" ->
        cond do
          credit_score != nil and credit_score in 650..900 ->
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "Credit Score Verified",
                             ["badge-success", "Pass"],
                             "Score meets minimum requirement of 650",
                             "Bureau Section"]]
          credit_score != nil and credit_score in 625..649 ->
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "Score In Deviation Range",
                             ["badge-warning", "Deviation"],
                             "Score within acceptable deviation range (625-649). Requires justification.",
                             "Bureau Section"]]
          credit_score == -1 ->
            # New to Credit logic (no product): Co-Applicant Pass, Applicant Deviation
            {status, action} = cond do
              person_type == "Co-Applicant" ->
                {["badge-success", "Pass"], "None"}
              true ->
                {["badge-warning", "Deviation"], "No credit history. Additional assessment required."}
            end
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "New to Credit",
                             status,
                             action,
                             "Bureau Section"]]
          true ->
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "Score Below Minimum",
                             ["badge-warning", "Deviation"],
                             "Score below minimum acceptable range of 625",
                             "Bureau Section"]]
        end

      "Equifax" ->
        cond do
          credit_score != nil and credit_score in 650..900 ->
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "Credit Score Verified",
                             ["badge-success", "Pass"],
                             "Score meets minimum requirement of 650",
                             "Bureau Section"]]
          credit_score != nil and credit_score in 625..649 ->
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "Score In Deviation Range",
                             ["badge-warning", "Deviation"],
                             "Score within acceptable deviation range (625-649). Requires justification.",
                             "Bureau Section"]]
          credit_score == -1 ->
            # New to Credit logic (no product): Co-Applicant Pass, Applicant Deviation
            {status, action} = cond do
              person_type == "Co-Applicant" ->
                {["badge-success", "Pass"], "None"}
              true ->
                {["badge-warning", "Deviation"], "No credit history. Additional assessment required."}
            end
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "New to Credit",
                             status,
                             action,
                             "Bureau Section"]]
          true ->
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "Score Below Minimum",
                             ["badge-warning", "Deviation"],
                             "Score below minimum acceptable range of 625",
                             "Bureau Section"]]
        end

      "CRIF" ->
        cond do
          credit_score != nil and credit_score in 600..900 ->
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "Credit Score Verified",
                             ["badge-success", "Pass"],
                             "Score meets minimum requirement of 600",
                             "Bureau Section"]]
          credit_score != nil and credit_score in 575..599 ->
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "Score In Deviation Range",
                             ["badge-warning", "Deviation"],
                             "Score within acceptable deviation range (575-599). Requires justification.",
                             "Bureau Section"]]
          credit_score == -1 ->
            # New to Credit logic (no product): Co-Applicant Pass, Applicant Deviation
            {status, action} = cond do
              person_type == "Co-Applicant" ->
                {["badge-success", "Pass"], "None"}
              true ->
                {["badge-warning", "Deviation"], "No credit history. Additional assessment required."}
            end
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "New to Credit",
                             status,
                             action,
                             "Bureau Section"]]
          true ->
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "Score Below Minimum",
                             ["badge-warning", "Deviation"],
                             "Score below minimum acceptable range of 575",
                             "Bureau Section"]]
        end

      # Unsupported bureau
      _ ->
        credit_checks ++ [["Credit Score - #{person_type}",
                          "Unsupported Credit Bureau",
                          ["badge-warning", "Deviation"],
                          "Credit report required from CIBIL (650+), Equifax (650+), or CRIF (600+)",
                          "Bureau Section"]]
    end

    # Checks if there are existing loans
    existing_loans = Map.get(credit_info, :sole_proprietorship_existing_loans, []) || []
    credit_checks = if length(existing_loans) > 0 or (credit_score != nil and credit_score < 299) do
      # Checks if the overdue amount is not more than 5000
      och = Enum.filter(existing_loans, fn sp_existing_loan ->
        overdue = Map.get(sp_existing_loan || %{}, :overdue, %{amount: 0}) || %{amount: 0}
        last_report_date = Map.get(sp_existing_loan || %{}, :last_report_date, nil)
        return_amount.(overdue) > 5000 and date_diff_today.(last_report_date) < 365
      end)
      credit_checks = if length(och) > 0,
        do: credit_checks ++ [["Credit Overdue - #{person_type}", "Significant Overdue", ["badge-warning", "Deviation"], "Need Clearance Proof", "Bureau Section & Bureau Overdue Section"]],
        else: credit_checks ++ [["Credit Overdue - #{person_type}", "No Significant Overdue", ["badge-success", "Pass"], "None", "Bureau Section & Bureau Overdue Section"]]

      credit_checks
    else
      credit_checks = credit_checks ++ [["Credit Overdue - #{person_type}", "No Existing Loan Details Present", ["badge-success", "Pass"], "None", "Bureau Section & Bureau Overdue Section"]]
    end

    credit_checks
  else
    []
  end
end

# Checks if the credit scores are present and within the range specific for the current program
all_credit_checks =
  Enum.reduce(sole_proprietorships || [], [], fn sole_proprietorship, acc ->
    applicant_type = Map.get(sole_proprietorship || %{}, :applicant_type, "")

    person_label =
      case applicant_type do
        "Applicant" -> "Applicant"
        "Co-Applicant" -> "Co-Applicant"
        _ -> "Unknown"
      end

    sp_name = Map.get(sole_proprietorship || %{}, :name, "Unknown")
    person_label_with_name = "#{person_label} - #{sp_name}"

    credit_info_list = Map.get(sole_proprietorship || %{}, :sole_proprietorship_credit_info, []) || []
    credit_info = List.first(credit_info_list) || %{}
    credit_checks = check_credit_bureau.(credit_info, person_label_with_name)

    acc ++ credit_checks
  end)

info =
  if Enum.any?(all_credit_checks || [], fn [_, _, x, _, _] -> x == ["badge-warning", "Deviation"] end) or length(all_credit_checks || []) == 0,
    do: check(info, "CREDIT BUREAU - OVERALL", :failed),
    else: check(info, "CREDIT BUREAU - OVERALL", :passed)

info =
  if all_credit_checks != [],
    do: summary(info, "CREDIT BUREAU - OVERALL", :table, [summary_title | all_credit_checks]),
    else: info

sp_banking

unsecured_leverage = if net_income != 0 and net_income * 12 != 0 do
  (total_outstanding / (net_income * 12)) * 100
else
  0
end

# sp_income = if unsecured_leverage <= 25,
#   do: sp_income ++ [["Max Unsecured Leverage", "Maximum 25% of Assessed Gross Turnover (TO) allowed as unsecured leverage", ["badge-success", "Pass"], "None", "Unsecured Leverage"]],
#   else:  sp_income ++ [["Max Unsecured Leverage", "Maximum 25% of Assessed Gross Turnover (TO) allowed as unsecured leverage", ["badge-warning", "Deviation"], "Unsecured leverage to be max 25% of Gross Assessed Annual Turnover", "Unsecured Leverage"]]

# sp_income = if net_monthly_business_income >= 10_000,
#   do: sp_income ++ [["Net Monthly Income Validation", "Minimum monthly business income: ₹10,000.", ["badge-success", "Pass"], "None", "Income Restrictions Section"]],
#   else: sp_income ++ [["Net Monthly Income Validation", "Minimum monthly business income: ₹10,000.", ["badge-warning", "Deviation"], "Minimum Business Income to be ₹10,000/- per month from the primary business.", "Income Restrictions Section"]]

# Cash Flow Assessment - Commented out
# sp_income = if (net_cash_flow / 12) - monthly_emi >= 0,
#   do: sp_income ++ [["Cash Flow Assessment", "Cash flow analysis based on gross turnover, business expenses, and fixed/household obligations noted during PD.", ["badge-success", "Pass"], "None", "Income Assessment Section"]],
#   else: sp_income ++ [["Cash Flow Assessment", "Cash flow analysis based on gross turnover, business expenses, and fixed/household obligations noted during PD.", ["badge-warning", "Deviation"], "Deviation allowed up to 10% on standard industry margin with proper justification.", "Income Assessment Section"]]

# Keep heading only
# sp_income = sp_income ++ [["Cash Flow Assessment", "", "", "", "Income Assessment Section"]]

# sp_income = if (net_monthly_business_income - obligations - house_expenses - monthly_emi) > 0,
#   do: sp_income ++ [["Net Monthly Income", "Validate applicant's net monthly income post deductions.", ["badge-success", "Pass"], "None", "Free Cash Flow Section"]],
#   else: sp_income ++ [["Net Monthly Income", "Validate applicant's net monthly income post deductions.", ["badge-error", "Fail"], "No Deviation Allowed", "Free Cash Flow Section"]]

# # Net Cash Flow Check - Added to Income Assessment
# sp_income = Enum.reduce(sp_applicant_list || [], sp_income, fn sp, acc ->
#   # Get financial info with nil handling
#   financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})

#   # Get business income from P&L
#   pnl_info = List.first(financial_info.sole_proprietorship_itr_and_financials || [])
#              |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#              |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
#              |> then(fn x -> if(x == nil, do: %{}, else: x) end)

#   business_income = return_amount.(Map.get(pnl_info, :ebidta, %{amount: 0})) / 12

#   # Get salary income
#   salary_list = Map.get(financial_info || %{}, :sole_proprietorship_salary, [])
#   salary_details = if is_list(salary_list), do: List.first(salary_list), else: %{}
#   net_salary = case Map.get(salary_details || %{}, :net_salary) do
#     nil -> %{amount: 0}
#     val when is_map(val) -> val
#     _ -> %{amount: 0}
#   end
#   salary_income = return_amount.(net_salary)

#   # Get other income
#   other_income_list = Map.get(financial_info || %{}, :sole_proprietorship_other_income_and_expenses, [])
#   other_income = Enum.reduce(other_income_list || [], 0, fn income, sum ->
#     sum + return_amount.(Map.get(income || %{}, :net_monthly_income, %{amount: 0}))
#   end)

#   # Get monthly household expenses
#   family_info = Map.get(sp || %{}, :sole_proprietorship_family_info, %{})
#   monthly_household_expenses = return_amount.(Map.get(family_info || %{}, :monthly_household_expenses, %{amount: 0}))

#   # Calculate total monthly income and free cash flow
#   total_monthly_income = business_income + salary_income + other_income
#   total_obligations = obligations + monthly_emi
#   free_cash_flow = total_monthly_income - total_obligations - monthly_household_expenses

#   cond do
#     # No income data
#     total_monthly_income == 0 ->
#       acc ++ [["Net Cash Flow",
#               "Missing Income Data - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Income data not available",
#               "Free Cash Flow Section"]]

#     # High household expenses but manageable
#     monthly_household_expenses > 0.4 * total_monthly_income and free_cash_flow > 0.8 * monthly_emi ->
#       acc ++ [["Net Cash Flow",
#               "High Household Expenses - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Verify if abnormal household expenses of #{if monthly_household_expenses == 0, do: 0, else: Float.round(monthly_household_expenses, 2)} are hampering free cash flow",
#               "Free Cash Flow Section"]]

#     # Sufficient free cash flow
#     free_cash_flow > monthly_emi ->
#       acc ++ [["Net Cash Flow",
#               "Sufficient Cash Flow - " <> (sp.name || "Unknown"),
#               ["badge-success", "Pass"],
#               "Free cash flow of #{if free_cash_flow in [nil, 0.0], do: 0, else: Float.round(free_cash_flow, 2)} exceeds proposed obligation of #{if monthly_emi == 0.0, do: 0, else: Float.round(monthly_emi, 2)}",
#               "Free Cash Flow Section"]]

#     # Insufficient free cash flow
#     true ->
#       acc ++ [["Net Cash Flow",
#               "Insufficient Cash Flow - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Free cash flow of #{if free_cash_flow in [nil, 0.0], do: 0, else: Float.round(free_cash_flow, 2)} less than proposed obligation of #{if monthly_emi == 0.0, do: 0, else: Float.round(monthly_emi, 2)}",
#               "Free Cash Flow Section"]]
#   end
# end)

# # Industry Margin Check - Added to Income Assessment
# sp_income = Enum.reduce(sp_applicant_list || [], sp_income, fn sp, acc ->
#   # Get financial info and business info with nil handling
#   financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
#   business_info = List.first(sp.sole_proprietorship_business_info || []) || %{}

#   # Get monthly revenue and net income from P&L with nil handling
#   pnl_info = List.first(financial_info.sole_proprietorship_itr_and_financials || [])
#              |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#              |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
#              |> then(fn x -> if(x == nil, do: %{}, else: x) end)

#   total_revenue = Map.get(pnl_info, :total_revenue, %{amount: 0})
#   monthly_revenue = if total_revenue == nil, do: 0, else: return_amount.(total_revenue) / 12

#   ebidta = Map.get(pnl_info, :ebidta, %{amount: 0})
#   net_monthly_income = if ebidta == nil, do: 0, else: return_amount.(ebidta) / 12

#   # Get industry margin with nil handling
#   industry_margin = case Map.get(business_info || %{}, :industry_margin) do
#     nil -> 0
#     margin when is_number(margin) -> margin
#     _ -> 0
#   end

#   # Calculate actual margin with nil/zero handling
#   actual_margin = cond do
#     monthly_revenue == nil or monthly_revenue == 0 -> 0
#     net_monthly_income == nil -> 0
#     true -> (net_monthly_income / monthly_revenue) * 100
#   end

#   margin_difference = actual_margin - industry_margin

#   cond do
#     # No revenue or income data
#     monthly_revenue == 0 or net_monthly_income == 0 ->
#       acc ++ [["Industry Margin",
#               "Missing Financial Data - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Revenue or income data not available",
#               "Income Assessment Section"]]

#     # Revenue below threshold - no check needed
#     monthly_revenue <= 150_000 ->
#       acc ++ [["Industry Margin",
#               "Low Revenue Business - " <> (sp.name || "Unknown"),
#               ["badge-success", "Pass"],
#               "Monthly revenue below 1.5L threshold",
#               "Income Assessment Section"]]

#     # Margin within industry standard
#     margin_difference <= 0 ->
#       acc ++ [["Industry Margin",
#               "Standard Margins - " <> (sp.name || "Unknown"),
#               ["badge-success", "Pass"],
#               "Business margins within industry standards",
#               "Income Assessment Section"]]

#     # Margin slightly higher than industry
#     margin_difference > 0 and margin_difference <= 10 ->
#       acc ++ [["Industry Margin",
#               "Higher Margins - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Business margins are #{Float.round(margin_difference, 2)}% higher than defined industry margins; justification with risk mitigants is required",
#               "Income Assessment Section"]]

#     # Margin significantly higher than industry
#     true ->
#       acc ++ [["Industry Margin",
#               "Excessive Margins - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Business margins exceed industry standards by #{Float.round(margin_difference || 0.0, 2)}%",
#               "Income Assessment Section"]]
#   end
# end)

# Income assessment table output removed as requested (keep checks/logic intact)
# info = if sp_income != nil, do: summary(info, "INCOME ASSESSMENT", :table, [summary_title | sp_income]), else: info

info = if Enum.any?(sp_income || [], fn [_,_,x,_, _] -> x != ["badge-success", "Pass"] end) or length(sp_income || []) == 0,
  do: check(info, "INCOME & ELIGIBILITY CHECKS", :failed),
  else: check(info, "INCOME & ELIGIBILITY CHECKS", :passed)

# Checks if the bank statements are available for 6 months for the sole propreitorships
sp_banking = Enum.reduce(sp_applicant_list || [], sp_banking, fn sp, spb ->
  financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{}) || %{}
  bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, []) || []
  sp_name = Map.get(sp || %{}, :name, "Unknown")

  ba = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
    Enum.any?(banking_analysis, fn analysis ->
      statement_from = Map.get(analysis || %{}, :statement_from, nil)
      statement_to = Map.get(analysis || %{}, :statement_to, nil)
      (date_diff.(statement_from, statement_to) > 180 and loan_amount > 100_000) or (date_diff.(statement_from, statement_to) > 90 and loan_amount <= 100_000)
    end)
  end)

  bb = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
    Enum.any?(banking_analysis, fn analysis ->
      last_transaction_date = Map.get(analysis || %{}, :last_transaction_date, nil)
      if last_transaction_date, do: date_diff_today.(last_transaction_date) <=31, else: false
    end)
  end)

  # Check EMI/Cheque bounces in last 6 months
  bc = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
    Enum.any?(banking_analysis, fn analysis ->
      hygiene_check = Map.get(analysis || %{}, :sole_proprietorship_hygiene_check, %{}) || %{}

      # Get bounce counts for last 6 months
      l6m_emi_bounces = Map.get(hygiene_check, :l6m_emi_bounces, 0) || 0
      l6m_cheque_returns = Map.get(hygiene_check, :l6m_cheque_returns, 0) || 0

      # Check if either bounce type exceeds 2 in last 6 months
      l6m_emi_bounces > 2 or l6m_cheque_returns > 2
    end)
  end)

  bc

  spb = if length(ba) > 0,
    do: spb ++ [["Bank Account Verification", "Bank Statement Period Verified - " <> sp_name, ["badge-success", "Pass"], "None", "Banking Norms Section"]],
    else: spb ++ [["Bank Account Verification", "Insufficient Bank Statement - " <> sp_name, ["badge-warning", "Deviation"], "Need Bank Statement for 6 Months", "Banking Norms Section"]]

  spb = if length(bb) > 0,
    do: spb ++ [["Transaction Activity", "Active Transaction Activity Verified - " <> sp_name, ["badge-success", "Pass"], "None", "Banking Norms Section"]],
    else: spb ++ [["Transaction Activity", "No Recent Transaction Activity - " <> sp_name, ["badge-warning", "Deviation"], "Deviation at L2/L3 if Justified", "Banking Norms Section"]]

  spb = if length(bc) == 0,
    do: spb ++ [["EMI/Chq Bounce Check 1",
                 "EMI/Cheque Bounce Check Verified - " <> sp_name,
                 ["badge-success", "Pass"],
                 "None",
                 "Banking Norms Section"]],
    else: spb ++ [["EMI/Chq Bounce Check 1",
                   "High Bounce Rate - " <> sp_name,
                   ["badge-warning", "Deviation"],
                   "EMI/Chq bounce >2 in L6M",
                   "Banking Norms Section"]]

  # Check EMI/Cheque bounces in last 1 month
  bd = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
    Enum.any?(banking_analysis, fn analysis ->
      hygiene_check = Map.get(analysis || %{}, :sole_proprietorship_hygiene_check, %{}) || %{}

      # Get bounce counts for last 1 month
      l1m_emi_bounces = Map.get(hygiene_check, :l1m_emi_bounces, 0) || 0
      l1m_cheque_returns = Map.get(hygiene_check, :l1m_cheque_returns, 0) || 0

      # Check if there are any bounces in last month
      l1m_emi_bounces > 0 or l1m_cheque_returns > 0
    end)
  end)

  spb = if length(bd) == 0,
    do: spb ++ [["EMI/Chq Bounce Check 2",
                 "No Recent Bounces - " <> sp_name,
                 ["badge-success", "Pass"],
                 "None",
                 "Banking Norms Section"]],
    else: spb ++ [["EMI/Chq Bounce Check 2",
                   "Recent Bounces Present - " <> sp_name,
                   ["badge-warning", "Deviation"],
                   "EMI/Chq bounce in L1M",
                   "Banking Norms Section"]]
end)

#ABB & ABC checks

# ... existing code ...

# Bank Balance and Credits Validation
sp_banking = Enum.reduce(sp_applicant_list || [], sp_banking, fn sp, acc ->
  # Get financial and banking info
  financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
  banking_info = Map.get(financial_info || %{}, :sole_proprietorship_bank_accounts, [])

  # Get loan amount and EMI from application-level loan_requirement (not from individual SP)
  # loan_requirement is already defined globally at line ~189
  loan_amount = return_amount.(Map.get(loan_requirement || %{}, :applied_loan_amount, %{amount: 0}))
  applied_loan_interest = Map.get(loan_requirement || %{}, :applied_loan_interest, 0)
  applied_loan_tenure = Map.get(loan_requirement || %{}, :applied_loan_tenure, 0)

  # Calculate EMI using formula: [P x R x (1+R)^N] / [(1+R)^N-1]
  monthly_emi = if loan_amount > 0 and applied_loan_interest > 0 and applied_loan_tenure > 0 do
    monthly_rate = applied_loan_interest / 12 / 100
    numerator = loan_amount * monthly_rate * :math.pow(1 + monthly_rate, applied_loan_tenure)
    denominator = :math.pow(1 + monthly_rate, applied_loan_tenure) - 1
    numerator / denominator
  else
    0
  end

  # Calculate required threshold for ABC only (ABB is checked separately)
  min_abc = if loan_amount > 300_000, do: monthly_emi * 2, else: 0

  # Calculate ABC across all bank accounts by summing credits from breakdown records and averaging
  {total_credits_sum, breakdown_count} = Enum.reduce(banking_info || [], {0, 0}, fn bank_account, {credits_acc, count_acc} ->
    analysis_list = Map.get(bank_account || %{}, :sole_proprietorship_banking_analysis, [])

    # Get credits from all breakdown records within this banking analysis
    Enum.reduce(analysis_list || [], {credits_acc, count_acc}, fn analysis, {inner_credits, inner_count} ->
      # Get breakdown records for this analysis
      breakdown_records = case Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                              Map.get(analysis, :sole_proprietorship_banking_analysis_breakdown) ||
                              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdown") do
        nil -> []
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end

      # Sum all credits from breakdown records
      {breakdown_credits, breakdown_records_count} = Enum.reduce(breakdown_records, {0, 0}, fn record, {acc_credits, acc_count} ->
        credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                 Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") || %{}

        # Try multiple field names for credits
        credits_value = Map.get(credit, :total_credits) ||
                        Map.get(credit, "total_credits") ||
                        Map.get(credit, :business_credits) ||
                        Map.get(credit, "business_credits") ||
                        %{amount: 0}

        # Use return_amount to properly convert from paisa to rupees
        credits_amount = return_amount.(credits_value)

        if credits_amount > 0 do
          {acc_credits + credits_amount, acc_count + 1}
        else
          {acc_credits, acc_count}
        end
      end)

      {inner_credits + breakdown_credits, inner_count + breakdown_records_count}
    end)
  end)

  # Calculate average ABC
  total_abc = if breakdown_count > 0, do: total_credits_sum / breakdown_count, else: 0

  cond do
    # No loan amount or EMI specified
    loan_amount == 0 or monthly_emi == 0 ->
      missing_details = cond do
        loan_amount == 0 and monthly_emi == 0 -> "Both loan amount and EMI calculation params (applied_loan_interest, applied_loan_tenure) missing"
        loan_amount == 0 -> "Loan amount (applied_loan_amount) not specified"
        true -> "EMI cannot be calculated - need applied_loan_interest and applied_loan_tenure"
      end
      acc ++ [["Average Banking Credits (ABC)",
              "Missing Loan Details - " <> (sp.name || "Unknown"),
              ["badge-warning", "Deviation"],
              missing_details,
              "Banking Analysis Section"]]

    # No banking data available
    length(banking_info || []) == 0 ->
      acc ++ [["Average Banking Credits (ABC)",
              "Missing Banking Data - " <> (sp.name || "Unknown"),
              ["badge-warning", "Deviation"],
              "Bank account details not available",
              "Banking Analysis Section"]]

    # Loan <= 3L, no minimum requirements
    loan_amount <= 300_000 ->
      acc ++ [["Average Banking Credits (ABC)",
              "No Minimum Requirements - " <> (sp.name || "Unknown"),
              ["badge-success", "Pass"],
              "Loan amount ≤ ₹3L, no minimum ABC requirements",
              "Banking Analysis Section"]]

    # ABC below threshold
    total_abc < min_abc ->
      acc ++ [["Average Banking Credits (ABC)",
              "Low Average Credits - " <> (sp.name || "Unknown"),
              ["badge-warning", "Deviation"],
              "ABC (#{Float.round(total_abc, 2)}) below required #{Float.round(min_abc, 2)} (2x EMI)",
              "Banking Analysis Section"]]

    # ABC requirement met
    true ->
      acc ++ [["Average Banking Credits (ABC)",
              "Banking Credits Sufficient - " <> (sp.name || "Unknown"),
              ["badge-success", "Pass"],
              "ABC (#{Float.round(total_abc, 2)}) meets minimum requirement",
              "Banking Analysis Section"]]
  end
end)

# Enhanced ABB and ABC Checks - Separate Detailed Assessments
sp_banking = Enum.reduce(sp_applicant_list || [], sp_banking, fn sp, acc ->
  # Get financial and banking info
  financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
  banking_info = Map.get(financial_info || %{}, :sole_proprietorship_bank_accounts, [])

  # Get loan amount and EMI from application-level loan_requirement (not from individual SP)
  # loan_requirement is already defined globally at line ~189
  loan_amount = return_amount.(Map.get(loan_requirement || %{}, :applied_loan_amount, %{amount: 0}))
  applied_loan_interest = Map.get(loan_requirement || %{}, :applied_loan_interest, 0)
  applied_loan_tenure = Map.get(loan_requirement || %{}, :applied_loan_tenure, 0)

  # Calculate EMI using formula: [P x R x (1+R)^N] / [(1+R)^N-1]
  monthly_emi = if loan_amount > 0 and applied_loan_interest > 0 and applied_loan_tenure > 0 do
    monthly_rate = applied_loan_interest / 12 / 100
    numerator = loan_amount * monthly_rate * :math.pow(1 + monthly_rate, applied_loan_tenure)
    denominator = :math.pow(1 + monthly_rate, applied_loan_tenure) - 1
    numerator / denominator
  else
    0
  end

  # Calculate required threshold for ABB based on UBL Policy
  min_abb = if loan_amount > 300_000, do: monthly_emi * 0.5, else: 0

  # Calculate ABB across all bank accounts
  total_abb = Enum.reduce(banking_info || [], 0, fn bank_account, abb_acc ->
    analysis_list = Map.get(bank_account || %{}, :sole_proprietorship_banking_analysis, [])

    # Get ABB from banking analysis - using correct field names
    account_abb = Enum.reduce(analysis_list || [], 0, fn analysis, sum ->
      sum + return_amount.(Map.get(analysis || %{}, :average_bank_balance, %{amount: 0}))
    end)

    abb_acc + account_abb
  end)

  # Format amounts for display
  formatted_abb = trunc(total_abb) |> Integer.to_string() |> String.replace(~r/(\d)(?=(\d{3})+(?!\d))/, "\\1,")
  formatted_min_abb = trunc(min_abb) |> Integer.to_string() |> String.replace(~r/(\d)(?=(\d{3})+(?!\d))/, "\\1,")

  # ABB Assessment
  abb_status = cond do
    # No loan amount or EMI specified
    loan_amount == 0 or monthly_emi == 0 ->
      ["badge-warning", "Deviation"]
    # No banking data available
    length(banking_info || []) == 0 ->
      ["badge-warning", "Deviation"]
    # Loan <= 3L, no minimum requirements
    loan_amount <= 300_000 ->
      ["badge-success", "Pass"]
    # ABB meets requirement
    total_abb >= min_abb ->
      ["badge-success", "Pass"]
    # ABB below threshold
    true ->
      ["badge-warning", "Deviation"]
  end

  abb_action = cond do
    loan_amount == 0 or monthly_emi == 0 ->
      if loan_amount == 0 and monthly_emi == 0 do
        "Both loan amount and EMI calculation params (applied_loan_interest, applied_loan_tenure) missing"
      else
        if loan_amount == 0 do
          "Loan amount (applied_loan_amount) not specified"
        else
          "EMI cannot be calculated - need applied_loan_interest and applied_loan_tenure"
        end
      end
    length(banking_info || []) == 0 ->
      "Bank account details not available"
    loan_amount <= 300_000 ->
      "Loan amount ≤ ₹3L, no minimum ABB requirements"
    total_abb >= min_abb ->
      "None"
    true ->
      "ABB (₹#{formatted_abb}) below required ₹#{formatted_min_abb} (0.5x EMI)"
  end

  # Add ABB check to banking summary
  acc = acc ++ [["Average Banking Balance (ABB)",
    "₹#{formatted_abb}",
    abb_status,
    abb_action,
    "Banking Analysis Section"]]

  acc
end)

"SP BANKING DONE"

# Business Premises Check
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
  business_info_list = Map.get(sp || %{}, :sole_proprietorship_business_info, []) || []
  business_info = List.first(business_info_list) || %{}
  business_info_udf = Map.get(business_info || %{}, :udfd, %{}) || Map.get(business_info || %{}, "udfd", %{}) || %{}

  # Get "Type of Structure*" from UDF
  type_of_structure = Map.get(business_info_udf, "Type of Structure*", "") || ""
  nature_of_business = Map.get(business_info || %{}, :nature_of_business, "") || Map.get(business_info || %{}, "nature_of_business", "") || ""
  sp_name = Map.get(sp || %{}, :name, "Unknown")

  cond do
    # Missing basic information
    type_of_structure in [nil, ""] or nature_of_business in [nil, ""] ->
      missing_fields = []
      missing_fields = if type_of_structure in [nil, ""], do: missing_fields ++ ["Type of Structure*"], else: missing_fields
      missing_fields = if nature_of_business in [nil, ""], do: missing_fields ++ ["nature_of_business"], else: missing_fields
      missing_text = Enum.join(missing_fields, ", ")

      acc ++ [["Business Premises",
              "Missing Business Premises Info - " <> sp_name,
              ["badge-warning", "Deviation"],
              "Missing required fields: #{missing_text}",
              "Business Premise Section"]]

    # Check for tin shed/temporary structures
    type_of_structure in ["Shop - tin shed walls & ceilings", "Shop - Wodden structure", "Shop - Kachha structure", "Temporary set up", "Road side vendor"] ->
      if loan_amount != nil and loan_amount > 1_000_000 do
        acc ++ [["Business Premises",
                "Loan Amount Exceeds Structure Limit - " <> sp_name,
                ["badge-warning", "Deviation"],
                "Loan amount restricted to Rs. 10 lacs for tin shed/temporary structures",
                "Business Premise Section"]]
      else
        acc ++ [["Business Premises",
                "Structure Within Loan Limits - " <> sp_name,
                ["badge-success", "Pass"],
                "Business premises structure verified",
                "Business Premise Section"]]
      end

    # All checks passed
    true ->
      acc ++ [["Business Premises",
              "Business Structure Verified - " <> sp_name,
              ["badge-success", "Pass"],
              "Business premises structure verified",
              "Business Premise Section"]]
  end
end)

"SP BUSINESS DONE - 1"

# Business Vintage Check
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
  # Get business info
  business_info_list = Map.get(sp || %{}, :sole_proprietorship_business_info, []) || []
  business_info = List.first(business_info_list) || %{}
  sp_name = Map.get(sp || %{}, :name, "Unknown")

  # Get years in business
  years_in_business = Map.get(business_info || %{}, :years_in_business, 0) || 0

  cond do
    # Business has sufficient vintage (2+ years)
    years_in_business >= 2 ->
      acc ++ [["Business Vintage",
              "Business Vintage Verified - " <> sp_name,
              ["badge-success", "Pass"],
              "Business operating for #{years_in_business} years",
              "Business Vintage Section"]]

    # Business vintage less than 2 years
    years_in_business > 0 and years_in_business < 2 ->
      acc ++ [["Business Vintage",
              "Insufficient Business Vintage - " <> sp_name,
              ["badge-warning", "Deviation"],
              "Business vintage is #{years_in_business} years. Minimum 2 years required.",
              "Business Vintage Section"]]

    # No business vintage information
    true ->
      acc ++ [["Business Vintage",
              "Missing Business Vintage - " <> sp_name,
              ["badge-warning", "Deviation"],
              "Years in business not specified",
              "Business Vintage Section"]]
  end
end)

"SP BUSINESS DONE - 2"

# Add after the Cash Salary check, before FOIR calculations:

# Agricultural Income Stream Check
# sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
#  # Get business info and KYC details
#  business_info = List.first(sp.sole_proprietorship_business_info || [])
#  kyc_info = sp.sole_proprietorship_kyc_info || []

  # Check business activity and sector
#  business_activity = Map.get(business_info || %{}, :business_activity, "")
#  business_sector = Map.get(business_info || %{}, :business_sector, "")

  # Check for agricultural land proof
#  has_agri_land = Enum.any?(kyc_info, fn ki ->
#    doc_type = Map.get(ki || %{}, :document_type, "")
#    doc_type in ["Land Record", "Khasra", "7/12 Extract"] &&
#    Map.get(ki || %{}, :verification_status, "") == "Yes"
#  end)

  # Check if business is in agri/food supply chain

  #is_agri_business = String.contains?(String.downcase(business_activity || ""), "agri") ||
  #                  String.contains?(String.downcase(business_activity || ""), "food") ||
  #                  String.contains?(String.downcase(business_sector || ""), "agri") ||
  #                  String.contains?(String.downcase(business_sector || ""), "food")

 # cond do
    # Business is in agri/food supply chain
  #  is_agri_business ->
   #   acc ++ [["Agri Income Stream",
   #           "Valid Agri Business - " <> sp.name,
   #           ["badge-success", "Pass"],
   #           "Business in agricultural/food supply chain",
   #           ""]]

    # Has agricultural land proof
    #has_agri_land ->
    #  acc ++ [["Agri Income Stream",
    #          "Agri Land Verified - " <> sp.name,
    #          ["badge-success", "Pass"],
    #          "Agricultural land ownership verified",
    #          ""]]

    # No agri connection
    # true ->
    #  acc ++ [["Agri Income Stream",
    #          "Missing Agri Connection - " <> sp.name,
    #          ["badge-warning", "Deviation"],
    #          "Need alternate income stream from agriculture or agricultural land proof",
    #          ""]]
  #end
#end)

"SP BUSINESS DONE - 3"

# Cash Salary Check
# sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
#   # Get salary income from financial info, handling nil cases
#   financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
#  salary_list = Map.get(financial_info || %{}, :sole_proprietorship_salary, [])
#  salary_details = if is_list(salary_list), do: List.first(salary_list), else: %{}

  # Safely get net salary with nil handling
#  net_salary = case Map.get(salary_details || %{}, :net_salary) do
#    nil -> %{amount: 0}
#    val when is_map(val) -> val
#    _ -> %{amount: 0}
#  end
#  salary_income = return_amount.(net_salary)

  # Safely get banking info with nil handling
#  banking_info = case Map.get(financial_info || %{}, :sole_proprietorship_bank_accounts) do
#    nil -> []
#    val when is_list(val) -> val
#    _ -> []
#  end

  # Check for salary credits in bank with nil handling
#  has_salary_credits = Enum.any?(banking_info, fn ba ->
#    analysis_list = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, [])
#    analysis_list = if is_list(analysis_list), do: analysis_list, else: []

#    Enum.any?(analysis_list, fn analysis ->
#      Map.get(analysis || %{}, :salary_credits_available, false)
#    end)
#  end)

#  cond do
    # No salary income - no check required
#    salary_income == 0 ->
#      acc ++ [["Cash Salary",
#              "No Salary Income - " <> (sp.name || "Unknown"),
#              ["badge-success", "Pass"],
#              "No cash salary check required",
#              ""]]

    # Has salary income and bank credits
#    salary_income > 0 and has_salary_credits ->
#      acc ++ [["Cash Salary",
#              "Salary Credits Verified - " <> (sp.name || "Unknown"),
#              ["badge-success", "Pass"],
#              "Salary credits verified in bank statements",
#              ""]]

    # Cash salary within limit
#    salary_income > 0 and salary_income <= 15_000 ->
#      acc ++ [["Cash Salary",
#              "Cash Salary Within Limit - " <> (sp.name || "Unknown"),
#              ["badge-success", "Pass"],
#              "Cash salary within acceptable limit of 15k",
#              ""]]

    # Cash salary exceeds limit
#    true ->
#      acc ++ [["Cash Salary",
#              "High Cash Salary - " <> (sp.name || "Unknown"),
#              ["badge-warning", "Deviation"],
#              "Need to restrict cash salary to 15k",
#              ""]]
#  end
#end)

"SP BUSINESS DONE - 4"

"SP BUSINESS DONE - 5"

"WORKS -YY"

# Create per-business breakdown table
business_table_rows = Enum.map(foir_totals.business_breakdowns || [], fn business ->
  [
    business.label,
    round_value.(business.net_income_before, 2),
    (if is_number(business.factoring), do: round_value.(business.factoring, 2), else: "—"),
    round_value.(business.net_income_after, 2),
    round_value.(business.industry_margin, 2),
    round_value.(business.income_for_foir, 2)
  ]
end)

# Create salary breakdown table
salary_table_rows = Enum.map(foir_totals.salary_breakdowns || [], fn salary ->
  [
    salary.label,
    round_value.(salary.net_salary, 2),
    round_value.(salary.factoring, 2),
    "—",  # No "after factoring" for salary (it's already factored)
    "—",  # No industry margin for salary
    round_value.(salary.income_for_foir, 2)
  ]
end)

# Combine business and salary rows
all_table_rows = business_table_rows ++ salary_table_rows

business_table = if length(all_table_rows) > 0 do
  [
    ["Source", "Net Monthly Income (Before Factoring)", "Factoring", "Net Monthly Income (After Factoring)", "Industry Margin (%)", "Income Considered for FOIR"] |
    all_table_rows
  ]
else
  [
    ["Source", "Net Monthly Income (Before Factoring)", "Factoring", "Net Monthly Income (After Factoring)", "Industry Margin (%)", "Income Considered for FOIR"],
    ["No income sources found", "—", "—", "—", "—", "—"]
  ]
end

# Duplicate FOIR CALCULATION - PER INCOME SOURCE output removed (already rendered above)
# info = summary(info, "FOIR CALCULATION - PER INCOME SOURCE", :table, business_table)

# Create final summary table with totals
# Removed FOIR SUMMARY - TOTALS table as requested
# final_summary_table = [
#   ["Item", "Value"],
#   ["Total Income Considered for FOIR", round_value.(foir_totals.total_income_for_foir, 2)],
#   ["Total EMI Obligations", round_value.(total_emi_obligations, 2)],
#   ["FOIR", Float.to_string(round_value.(foir_percentage, 2)) <> "%"]
# ]

# info = summary(info, "FOIR SUMMARY - TOTALS", :table, final_summary_table)

# Determine primary income assessment type based on selected FOIR assessment
income_assessment_label = case selected_assessment do
  :business_credits -> "Business Credits"
  :kachha_bills -> "Average of L3M Kachha Bills"
  :pd_income -> "PD Based Assessment"
  :none ->
    # Fallback to most common source type if no FOIR selection
    if length(foir_totals.source_types) > 0 do
      source_type_counts = Enum.reduce(foir_totals.source_types, %{}, fn source_type, acc ->
        Map.update(acc, source_type, 1, &(&1 + 1))
      end)
      primary_source_type = source_type_counts
        |> Enum.max_by(fn {_, count} -> count end, fn -> {:pd_income, 0} end)
        |> elem(0)
      case primary_source_type do
        :pd_income -> "PD Based Assessment"
        :other_income -> "Average of L3M Kachha Bills"
        :banking_credit -> "Business Credits"
        _ -> "PD Based Assessment"
      end
    else
      "PD Based Assessment"
    end
  _ -> "PD Based Assessment"
end

# Removed: duplicate FOIR summary (old format) to avoid FOIR tables appearing twice.

# Unsecured Leverage and Cash Flow calculations are now handled in the paise-based FOIR section above
# These duplicate sections have been removed as the logic is now integrated with the FOIR calculation

"WORKS -XX"
# Checks if any of the banking check fails and adds it to checks sections
info = if Enum.any?(sp_banking || [], fn [_,_,x,_,_] -> x == ["badge-warning", "Deviation"] end) or length(sp_banking || []) == 0,
  do: check(info, "BANKING - OVERALL", :failed),
  else: check(info, "BANKING - OVERALL", :passed)

"WORKS -ZZ"

# Checks if any of the loan requirement assessment fails and adds it to checks sections
info = if Enum.any?(sp_loan_requirement || [], fn [_,_,x,_,_] -> x in [["badge-warning", "Deviation"], ["badge-error", "Failed"]] end) or length(sp_loan_requirement || []) == 0,
  do: check(info, "LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :failed),
  else: check(info, "LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :passed)

# Checks if the banking checks are not nil and adds it to summary section
info = if sp_banking != nil, do: summary(info, "BANKING-OVERALL", :table, [summary_title | sp_banking]), else: info

# Checks if the business checks are not nil and adds it to summary section
info = if sp_business != nil, do: summary(info, "BUSINESS AND REFERENCES", :table, [summary_title | sp_business]), else: info

# Checks if the loan requirement assessment is not nil and adds it to summary section
info = if sp_loan_requirement != nil, do: summary(info, "LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :table, [summary_title | sp_loan_requirement]), else: info

  # --- PROPERTY RULES MOVED ---
# LTV Assessment and Collateral Norms logic moved to:
# Demo Configs/demo-originator.mannjal/Housing Finance/bre_property_verification.exs

################### SECTION [DOCUMENT VALIDATION] ##########################

################### SECTION [APR CALCULATION] ##########################
# APR calculation and APR details output removed as requested.

# CAM Extraction validation - shows only empty fields (same structure as extract_cam_by_mannjal)

# Initialize data safely - ensure sole_proprietorships is always a list
sole_proprietorships = case info.application.sole_proprietorships do
  nil -> []
  val when is_list(val) -> val
  val when is_map(val) -> [val]  # Convert single map to list
  _ -> []
end
loan_requirement = if info.application.loan_requirement == nil, do: %{}, else: info.application.loan_requirement

# Return amount function for money fields
return_amount = fn x ->
  case x do
    nil -> 0
    %{amount: val} when is_number(val) -> val/100
    %{amount: val} when is_nil(val) -> 0
    _ -> 0
  end
end

# Function to get field value - iterate through all applicants like BRE file
get_field_value = fn field_path, display_name ->
  case field_path do
    [:applied_loan_amount] ->
      val = Map.get(loan_requirement, :applied_loan_amount, %{amount: 0}) |> return_amount.()
      if val == 0, do: ["badge-error", "empty"], else: val
    [:applied_loan_tenure] ->
      val = Map.get(loan_requirement, :applied_loan_tenure, "")
      if val == "" or val == nil, do: ["badge-error", "empty"], else: val
    [:applied_loan_interest] ->
      val = Map.get(loan_requirement, :applied_loan_interest, "")
      if val == "" or val == nil, do: ["badge-error", "empty"], else: val
    [:affordable_emi] ->
      # Check both application and sole_proprietorship levels - iterate through all applicants
      app_val = Map.get(loan_requirement, :affordable_emi, %{amount: 0}) |> return_amount.()
      sp_val = Enum.reduce(sole_proprietorships || [], 0, fn sp, acc ->
        sp_loan_req = Map.get(sp, :loan_requirement, %{})
        sp_emi = Map.get(sp_loan_req, :affordable_emi, %{amount: 0}) |> return_amount.()
        if sp_emi != 0, do: sp_emi, else: acc
      end)
      final_val = if app_val != 0, do: app_val, else: sp_val
      if final_val == 0, do: ["badge-error", "empty"], else: final_val
    [:end_use] ->
      val = Map.get(loan_requirement, :end_use, "")
      if val == "" or val == nil, do: ["badge-error", "empty"], else: val
    [:loan_amount_in_words] ->
      loan_requirement_udf = if info.application.loan_requirement != nil, do: Map.get(info.application.loan_requirement, :udfd, %{}) || %{}, else: %{}
      val = Map.get(loan_requirement_udf, "Loan Amount in Words*", "")
      if val == "" or val == nil, do: ["badge-error", "empty"], else: val
    [:processing_fee_percentage] ->
      loan_requirement_udf = if info.application.loan_requirement != nil, do: Map.get(info.application.loan_requirement, :udfd, %{}) || %{}, else: %{}
      val = Map.get(loan_requirement_udf, "Processing Fee Percentage*", "")
      if val == "" or val == nil, do: ["badge-error", "empty"], else: val
    [:product] ->
      loan_requirement_udf = if info.application.loan_requirement != nil, do: Map.get(info.application.loan_requirement, :udfd, %{}) || %{}, else: %{}
      val = Map.get(loan_requirement_udf, "Product**", "")
      if val == "" or val == nil, do: ["badge-error", "empty"], else: val
    _ ->
      ["badge-error", "empty"]
  end
end

# Function to check if field is empty
is_field_empty = fn field_path ->
  val = get_field_value.(field_path, "")
  case val do
    ["badge-error", "empty"] -> true
    _ -> false
  end
end

# Initialize summary
extract_cam_summary = []

# 1. Verify Loan requirements
# Check loan requirement fields and only add empty ones
loan_fields = [
  {[:applied_loan_amount], "Applied loan amount"},
  {[:applied_loan_tenure], "Applied loan tenure"},
  {[:applied_loan_interest], "Applied loan interest"},
  {[:end_use], "End use"},
  {[:affordable_emi], "Affordable emi"},
  {[:loan_amount_in_words], "Loan Amount in Words"},
  {[:processing_fee_percentage], "Processing Fee Percentage"},
  {[:product], "Product"}
]

# Get empty loan fields
empty_loan_fields = loan_fields
|> Enum.filter(fn {field_path, _} -> is_field_empty.(field_path) end)

# Check verification UDF
loan_requirement_udf = if info.application.loan_requirement != nil, do: Map.get(info.application.loan_requirement, :udfd, %{}) || %{}, else: %{}
loan_requirements_verified = Map.get(loan_requirement_udf, "Loan Requirements Verified*", false)

# Add loan requirements section (always show, complete or incomplete)
loan_requirements_complete = length(empty_loan_fields) == 0
empty_loan_field_names = empty_loan_fields |> Enum.map(fn {_, display_name} -> display_name end)

# Verification status based on UDF
verification_status = if loan_requirements_verified == true or loan_requirements_verified == "true" do
  ["badge-success", "Verified"]
else
  ["badge-warning", "Pending"]
end

# Check for loan requirement attachments
loan_requirement_attachments = Map.get(loan_requirement, :attachments, %{})

loan_requirement_document_status = if loan_requirement_attachments not in [nil, %{}] and map_size(loan_requirement_attachments) > 0 do
  "Completed"
else
  "Application Form missing"
end

extract_cam_summary = extract_cam_summary ++ [["Verify Loan requirements",
  if(loan_requirements_complete, do: ["badge-success", "Completed"], else: ["badge-warning", "Incomplete"]),
  verification_status,
  if(length(empty_loan_field_names) > 0, do: empty_loan_field_names |> Enum.join(", "), else: "All fields completed"),
  loan_requirement_document_status]]

# 2. Verify Applicant Information - Using same logic as bre.exs
applicant_fields = [
  {[:name], "Name"},
  {[:email], "Email"},
  {[:applicant_type], "Applicant type"},
  {[:dob], "Date of birth"},
  {[:gender], "Gender"},
  {[:mobile_number], "Mobile number"},
  {[:relationship_with_applicant], "Relationship with applicant"},
  {[:marital_status], "Marital status"},
  {[:current_address], "Current address"},
]

# UDF fields to check
udf_fields_to_check = [
  {"Occupation**", "Occupation"},
  {"Locality Type**", "Locality Type"},
  {"Type of Structure**", "Type of Structure"},
  {"Lifestyle Category**", "Lifestyle Category"}
]

family_info_fields_to_check = [
  {"accomodation_type", "Accommodation Type/Owned By"},
  {"no_earning_members", "No of Earning Members"},
  {"period_of_stay", "Period of Stay"}
]

# Check each applicant using same logic as bre.exs
applicant_statuses = []
applicant_statuses = Enum.reduce(sole_proprietorships || [], applicant_statuses, fn sp, acc ->
  applicant_name = Map.get(sp, :name, "Unknown Applicant")
  applicant_type = Map.get(sp, :applicant_type, "Unknown")

  # Check core fields for this specific applicant
  empty_core_fields = applicant_fields
  |> Enum.filter(fn {field_path, _} ->
    case field_path do
      [:name] ->
        val = Map.get(sp, :name, "")
        if val == "" or val == nil, do: true, else: false
      [:email] ->
        val = Map.get(sp, :email, "")
        if val == "" or val == nil, do: true, else: false
      [:applicant_type] ->
        val = Map.get(sp, :applicant_type, "")
        if val == "" or val == nil, do: true, else: false
      [:dob] ->
        val = Map.get(sp, :dob, "")
        if val == "" or val == nil, do: true, else: false
      [:gender] ->
        val = Map.get(sp, :gender, "")
        if val == "" or val == nil, do: true, else: false
      [:mobile_number] ->
        val = Map.get(sp, :mobile_number, "")
        if val == "" or val == nil, do: true, else: false
      [:relationship_with_applicant] ->
        val = Map.get(sp, :relationship_with_applicant, "")
        if val == "" or val == nil, do: true, else: false
      [:marital_status] ->
        val = Map.get(sp, :marital_status, "")
        if val == "" or val == nil, do: true, else: false
      [:current_address] ->
        val = Map.get(sp, :current_address, "")
        if val == "" or val == nil, do: true, else: false
      _ -> false
    end
  end)
  |> Enum.map(fn {_, display_name} -> display_name end)

  # Check UDF fields for this applicant
  udfd = Map.get(sp, :udfd, %{})
  empty_udf_fields = udf_fields_to_check
  |> Enum.filter(fn {udf_key, display_name} ->
    udf_value = Map.get(udfd, udf_key, "")
    udf_value == "" or udf_value == nil
  end)
  |> Enum.map(fn {_, display_name} -> display_name end)

  # Check family info UDF fields for this applicant (only for applicants, not co-applicants)
  empty_family_udf_fields = if applicant_type == "Applicant" do
  family_info = Map.get(sp, :sole_proprietorship_family_info, nil)
  family_info_udfd = if family_info != nil do
    Map.get(family_info, :udfd, %{}) || %{}
  else
    %{}
  end

    family_info_fields_to_check
  |> Enum.filter(fn {udf_key, display_name} ->
    udf_value = Map.get(family_info_udfd, udf_key, "")
    udf_value == "" or udf_value == nil
  end)
  |> Enum.map(fn {_, display_name} -> display_name end)
  else
    []  # Co-applicants don't need family info fields
  end

  # Check if this applicant is complete
  all_empty_fields = empty_core_fields ++ empty_udf_fields ++ empty_family_udf_fields
  is_complete = length(all_empty_fields) == 0

  # Check verification UDF for this applicant
  applicant_info_verified = Map.get(udfd, "Applicant Info Verified", false)

  # Create status for this applicant
  acc ++ [{applicant_name, applicant_type, is_complete, applicant_info_verified, all_empty_fields}]
end)

# Check if ALL applicants are complete
all_applicants_complete = Enum.all?(applicant_statuses, fn {_, _, is_complete, _, _} -> is_complete end)

# Check if ALL applicants have verification UDF marked
all_applicants_verified = Enum.all?(applicant_statuses, fn {_, _, _, verified, _} ->
  verified == true or verified == "true"
end)

# Check KYC/KYB document attachments for each applicant (needed for both Applicant Info and KYC/KYB sections)
kyc_kyb_document_statuses = []
kyc_kyb_document_statuses = Enum.reduce(sole_proprietorships || [], kyc_kyb_document_statuses, fn sp, acc ->
  applicant_name = Map.get(sp, :name, "Unknown Applicant")

  # Get KYC info for this applicant
  kyc_info_list = case Map.get(sp, :sole_proprietorship_kyc_info, []) do
    val when is_list(val) -> val
    val when is_map(val) -> [val]
    _ -> []
  end

  # Check each KYC document for attachments using fos.exs pattern
  missing_documents = []
  missing_documents = Enum.reduce(kyc_info_list, missing_documents, fn kyc, acc ->
    doc_type = Map.get(kyc, :document_type, "")
    attachments = Map.get(kyc, :attachments, %{})

    if attachments in [nil, %{}] and doc_type != "" do
      acc ++ ["#{doc_type} document not uploaded"]
    else
      acc
    end
  end)

  acc ++ [{applicant_name, missing_documents}]
end)

# Check if all KYC documents have attachments
all_kyc_documents_uploaded = Enum.all?(kyc_kyb_document_statuses, fn {_, missing_docs} -> length(missing_docs) == 0 end)

# Create missing documents message
missing_documents_messages = kyc_kyb_document_statuses
|> Enum.filter(fn {_, missing_docs} -> length(missing_docs) > 0 end)
|> Enum.map(fn {name, missing_docs} ->
  "▶ #{name}: #{missing_docs |> Enum.join(", ")}"
end)

# Check if any applicant has KYC info entries at all
any_kyc_info_exists = Enum.any?(sole_proprietorships || [], fn sp ->
  kyc_info_list = case Map.get(sp, :sole_proprietorship_kyc_info, []) do
    val when is_list(val) -> val
    val when is_map(val) -> [val]
    _ -> []
  end
  length(kyc_info_list) > 0
end)

kyc_kyb_document_status = cond do
  not any_kyc_info_exists ->
    "KYC/KYB Information not available"
  all_kyc_documents_uploaded ->
    "Completed"
  length(missing_documents_messages) > 0 ->
    missing_documents_messages |> Enum.join("; ")
  true ->
    "KYC documents missing"
end

# Check for applicant and co-applicant availability
applicants = Enum.filter(sole_proprietorships || [], fn sp -> sp.applicant_type == "Applicant" end)
co_applicants = Enum.filter(sole_proprietorships || [], fn sp -> sp.applicant_type == "Co-Applicant" end)

# Create detailed missing fields message
missing_fields_messages = applicant_statuses
|> Enum.filter(fn {_, _, _, _, empty_fields} -> length(empty_fields) > 0 end)
|> Enum.map(fn {name, type, _, _, empty_fields} ->
  "▶ #{name} (#{type}): #{empty_fields |> Enum.join(", ")}"
end)

# Add applicant/co-applicant availability check to missing fields
applicant_co_applicant_check = cond do
  length(applicants) == 0 and length(co_applicants) == 0 ->
    "▶ Missing both Applicant and Co-Applicant"
  length(applicants) == 0 ->
    "▶ Missing Applicant (Co-Applicant present)"
  length(co_applicants) == 0 ->
    "▶ Missing Co-Applicant (Applicant present)"
  true ->
    ""
end

# Combine missing fields with applicant/co-applicant check
final_missing_fields = cond do
  length(missing_fields_messages) > 0 and applicant_co_applicant_check != "" ->
    (missing_fields_messages |> Enum.join("\u2029")) <> "\u2029" <> applicant_co_applicant_check
  length(missing_fields_messages) > 0 ->
    missing_fields_messages |> Enum.join("\u2029")
  applicant_co_applicant_check != "" ->
    applicant_co_applicant_check
  true ->
    "All fields completed"
end

# Verification status - requires ALL applicants to be verified
verification_status = if all_applicants_complete and all_applicants_verified do
  ["badge-success", "Verified"]
else
  ["badge-warning", "Pending"]
end

# Create separate rows for each applicant
applicant_rows = Enum.map(applicant_statuses, fn {name, type, is_complete, verified, empty_fields} ->
  if length(empty_fields) > 0 do
    ["Verify #{name} (#{type}) Information",
      if(is_complete, do: ["badge-success", "Completed"], else: ["badge-warning", "Incomplete"]),
      if(verified, do: ["badge-success", "Verified"], else: ["badge-warning", "Pending"]),
      "▶ #{name} (#{type}): #{empty_fields |> Enum.join(", ")}",
      kyc_kyb_document_status]
  else
    ["Verify #{name} (#{type}) Information",
      ["badge-success", "Completed"],
      if(verified, do: ["badge-success", "Verified"], else: ["badge-warning", "Pending"]),
      "All fields completed",
      kyc_kyb_document_status]
  end
end)

extract_cam_summary = extract_cam_summary ++ applicant_rows

# 3. Verify KYC and KYB - Using same logic as bre.exs
kyc_kyb_statuses = []
kyc_kyb_statuses = Enum.reduce(sole_proprietorships || [], kyc_kyb_statuses, fn sp, acc ->
  applicant_name = Map.get(sp, :name, "Unknown Applicant")
  applicant_type = Map.get(sp, :applicant_type, "Unknown")

  # Get KYC info for this applicant
  kyc_info_list = Map.get(sp, :sole_proprietorship_kyc_info, [])
  kyc_info_list = if is_list(kyc_info_list), do: kyc_info_list, else: []

  # Check for Aadhar and PAN documents for this applicant
  aadhar_doc = Enum.find(kyc_info_list, fn kyc ->
    doc_type = Map.get(kyc, :document_type, "") || ""
    String.downcase(doc_type) |> String.contains?("aadhar")
  end)

  pan_doc = Enum.find(kyc_info_list, fn kyc ->
    doc_type = Map.get(kyc, :document_type, "") || ""
    String.downcase(doc_type) |> String.contains?("pan")
  end)

  # Check Aadhar document completeness for this applicant
  aadhar_complete = if aadhar_doc != nil do
    doc_type = Map.get(aadhar_doc, :document_type, "")
    doc_uid = Map.get(aadhar_doc, :document_uid, "")
    verification_status = Map.get(aadhar_doc, :verification_status, "")
    udfd = Map.get(aadhar_doc, :udfd, %{})
    self_attested = Map.get(udfd, "Self Attested*", "")
    doc_type != "" and doc_uid != "" and verification_status != "" and self_attested != ""
  else
    false
  end

  # Check PAN document completeness for this applicant
  pan_complete = if pan_doc != nil do
    doc_type = Map.get(pan_doc, :document_type, "")
    doc_uid = Map.get(pan_doc, :document_uid, "")
    verification_status = Map.get(pan_doc, :verification_status, "")
    udfd = Map.get(pan_doc, :udfd, %{})
    self_attested = Map.get(udfd, "Self Attested*", "")
    doc_type != "" and doc_uid != "" and verification_status != "" and self_attested != ""
  else
    false
  end

  # Check for Udyam document for this applicant
  udyam_doc = Enum.find(kyc_info_list, fn kyc ->
    doc_type = Map.get(kyc, :document_type, "") || ""
    String.downcase(doc_type) |> String.contains?("udhyam")
  end)

  # Check Udyam document completeness for this applicant
  udyam_complete = if udyam_doc != nil do
    doc_type = Map.get(udyam_doc, :document_type, "")
    doc_uid = Map.get(udyam_doc, :document_uid, "")
    verification_status = Map.get(udyam_doc, :verification_status, "")
    udfd = Map.get(udyam_doc, :udfd, %{})
    self_attested = Map.get(udfd, "Self Attested*", "")
    doc_type != "" and doc_uid != "" and verification_status != "" and self_attested != ""
  else
    false
  end

  # Check business name for this applicant - ensure business_info_list is always a list
  business_info_list = case Map.get(sp, :sole_proprietorship_business_info, []) do
    val when is_list(val) -> val
    val when is_map(val) -> [val]
    _ -> []
  end
  business_name_filled = if length(business_info_list) > 0 do
    business_info = List.first(business_info_list)
    business_name = Map.get(business_info, :business_name, "")
    business_name != ""
  else
    false
  end

  # Check for CPV Report Status UDF for this applicant
  udfd = Map.get(sp, :udfd, %{})
  cpv_report_status = Map.get(udfd, "CPV Report Status*", "")

  business_cpv_status = if length(business_info_list) > 0 do
    business_info = List.first(business_info_list)
    business_udfd = Map.get(business_info, :udfd, %{})
    Map.get(business_udfd, "CPV Report Status*", "")
  else
    ""
  end

  cpv_file_exists = cpv_report_status == "Uploaded" or business_cpv_status == "Uploaded"

  # Check verification status for this applicant's documents
  all_docs_verified = if applicant_type == "Applicant" do
    # Applicants need KYC + KYB verification
    if aadhar_doc != nil and pan_doc != nil and udyam_doc != nil do
      aadhar_verification_status = (Map.get(aadhar_doc, :verification_status, "") || "") |> String.downcase() == "yes"
    aadhar_udfd = Map.get(aadhar_doc, :udfd, %{})
      aadhar_self_attested = (Map.get(aadhar_udfd, "Self Attested*", "") || "") |> String.downcase() == "yes"
    aadhar_verified = aadhar_verification_status and aadhar_self_attested

      pan_verification_status = (Map.get(pan_doc, :verification_status, "") || "") |> String.downcase() == "yes"
    pan_udfd = Map.get(pan_doc, :udfd, %{})
      pan_self_attested = (Map.get(pan_udfd, "Self Attested*", "") || "") |> String.downcase() == "yes"
    pan_verified = pan_verification_status and pan_self_attested

      udyam_verification_status = (Map.get(udyam_doc, :verification_status, "") || "") |> String.downcase() == "yes"
    udyam_udfd = Map.get(udyam_doc, :udfd, %{})
      udyam_self_attested = (Map.get(udyam_udfd, "Self Attested*", "") || "") |> String.downcase() == "yes"
    udyam_verified = udyam_verification_status and udyam_self_attested

    aadhar_verified and pan_verified and udyam_verified
  else
    false
    end
  else
    # Co-applicants only need KYC verification
    if aadhar_doc != nil and pan_doc != nil do
      aadhar_verification_status = (Map.get(aadhar_doc, :verification_status, "") || "") |> String.downcase() == "yes"
      aadhar_udfd = Map.get(aadhar_doc, :udfd, %{})
      aadhar_self_attested = (Map.get(aadhar_udfd, "Self Attested*", "") || "") |> String.downcase() == "yes"
      aadhar_verified = aadhar_verification_status and aadhar_self_attested

      pan_verification_status = (Map.get(pan_doc, :verification_status, "") || "") |> String.downcase() == "yes"
      pan_udfd = Map.get(pan_doc, :udfd, %{})
      pan_self_attested = (Map.get(pan_udfd, "Self Attested*", "") || "") |> String.downcase() == "yes"
      pan_verified = pan_verification_status and pan_self_attested

      aadhar_verified and pan_verified
    else
      false
    end
  end

  # Determine completion status for this applicant
  kyc_complete = aadhar_complete and pan_complete
  kyb_complete = udyam_complete and business_name_filled and cpv_file_exists

  # KYB only required for applicants, not co-applicants
  applicant_kyc_kyb_complete = if applicant_type == "Applicant" do
    kyc_complete and kyb_complete
  else
    kyc_complete  # Co-applicants only need KYC
  end

  # Build missing fields list for this applicant
  missing_fields = []
  missing_fields = if aadhar_doc == nil do
    missing_fields ++ ["Aadhar document not found"]
  else
    if not aadhar_complete do
      missing_fields ++ ["Aadhar document (type, UID, verification status, self attested)"]
    else
      missing_fields
    end
  end

  missing_fields = if pan_doc == nil do
    missing_fields ++ ["PAN document not found"]
  else
    if not pan_complete do
      missing_fields ++ ["PAN document (type, UID, verification status, self attested)"]
    else
      missing_fields
    end
  end

  # KYB fields only required for applicants, not co-applicants
  missing_fields = if applicant_type == "Applicant" do
  missing_fields = if udyam_doc == nil do
    missing_fields ++ ["Udhyam document not found"]
  else
    if not udyam_complete do
      missing_fields ++ ["Udhyam document (type, UID, verification status, self attested)"]
    else
      missing_fields
    end
  end

  missing_fields = if not business_name_filled do
    missing_fields ++ ["Business name"]
  else
    missing_fields
  end

  missing_fields = if not cpv_file_exists do
    missing_fields ++ ["CPV file attachment"]
  else
    missing_fields
    end
  else
    missing_fields  # Co-applicants don't need KYB fields
  end

  # Create status for this applicant
  acc ++ [{applicant_name, applicant_type, applicant_kyc_kyb_complete, all_docs_verified, missing_fields}]
end)

# Check if ALL applicants are complete
all_applicants_kyc_kyb_complete = Enum.all?(kyc_kyb_statuses, fn {_, _, is_complete, _, _} -> is_complete end)

# Check if ALL applicants have verification UDF marked
all_applicants_kyc_kyb_verified = Enum.all?(kyc_kyb_statuses, fn {_, _, _, verified, _} -> verified end)

# Check for applicant and co-applicant availability
applicants = Enum.filter(sole_proprietorships || [], fn sp -> sp.applicant_type == "Applicant" end)
co_applicants = Enum.filter(sole_proprietorships || [], fn sp -> sp.applicant_type == "Co-Applicant" end)

# Create detailed missing fields message
missing_fields_messages = kyc_kyb_statuses
|> Enum.filter(fn {_, _, _, _, missing_fields} -> length(missing_fields) > 0 end)
|> Enum.map(fn {name, type, _, _, missing_fields} ->
  "▶ #{name} (#{type}): #{missing_fields |> Enum.join(", ")}"
end)

# Add applicant/co-applicant availability check to missing fields
applicant_co_applicant_check = cond do
  length(applicants) == 0 and length(co_applicants) == 0 ->
    "▶ Missing both Applicant and Co-Applicant"
  length(applicants) == 0 ->
    "▶ Missing Applicant (Co-Applicant present)"
  length(co_applicants) == 0 ->
    "▶ Missing Co-Applicant (Applicant present)"
  true ->
    ""
end

# Combine missing fields with applicant/co-applicant check
final_missing_fields = cond do
  length(missing_fields_messages) > 0 and applicant_co_applicant_check != "" ->
    (missing_fields_messages |> Enum.join("\u2029")) <> "\u2029" <> applicant_co_applicant_check
  length(missing_fields_messages) > 0 ->
    missing_fields_messages |> Enum.join("\u2029")
  applicant_co_applicant_check != "" ->
    applicant_co_applicant_check
  true ->
    "All fields completed"
end

# Set verification status - requires ALL applicants to be verified
verification_status = if all_applicants_kyc_kyb_complete and all_applicants_kyc_kyb_verified do
  ["badge-success", "Verified"]
else
  ["badge-warning", "Pending"]
end

# Create separate rows for each applicant's KYC/KYB
kyc_kyb_rows = Enum.map(kyc_kyb_statuses, fn {name, type, is_complete, verified, missing_fields} ->
  if length(missing_fields) > 0 do
    ["Verify #{name} (#{type}) KYC and KYB",
      if(is_complete, do: ["badge-success", "Completed"], else: ["badge-warning", "Incomplete"]),
      if(verified, do: ["badge-success", "Verified"], else: ["badge-warning", "Pending"]),
      "▶ #{name} (#{type}): #{missing_fields |> Enum.join(", ")}",
      kyc_kyb_document_status]
  else
    ["Verify #{name} (#{type}) KYC and KYB",
      ["badge-success", "Completed"],
      if(verified, do: ["badge-success", "Verified"], else: ["badge-warning", "Pending"]),
      "All fields completed",
      kyc_kyb_document_status]
  end
end)

extract_cam_summary = extract_cam_summary ++ kyc_kyb_rows

# 4. Analyze Credit History - Using same logic as bre.exs
credit_history_fields = [
  {[:credit_bureau], "Credit Bureau"},
  {[:credit_score], "Credit Score"},
  {[:scored_score_date], "Scored Score Date"}
]

# Check each applicant using same logic as bre.exs
credit_history_statuses = []
credit_history_statuses = Enum.reduce(sole_proprietorships || [], credit_history_statuses, fn sp, acc ->
  applicant_name = Map.get(sp, :name, "Unknown Applicant")
  applicant_type = Map.get(sp, :applicant_type, "Unknown")

  # Check credit info fields for this applicant - ensure it's always a list
  credit_info_list = case Map.get(sp, :sole_proprietorship_credit_info, []) do
    val when is_list(val) -> val
    val when is_map(val) -> [val]
    _ -> []
  end

  # Check if this applicant has credit info
  if length(credit_info_list) > 0 do
    credit_info = List.first(credit_info_list)

    # Check core credit fields for this applicant
    empty_credit_fields = credit_history_fields
    |> Enum.filter(fn {field_path, _} ->
      case field_path do
        [:credit_bureau] ->
          val = Map.get(credit_info, :credit_bureau, "")
          if val == "" or val == nil, do: true, else: false
        [:credit_score] ->
          val = Map.get(credit_info, :credit_score, "")
          if val == "" or val == nil, do: true, else: false
        [:scored_score_date] ->
          val = Map.get(credit_info, :scored_score_date, "")
          if val == "" or val == nil, do: true, else: false
        _ -> false
      end
    end)
    |> Enum.map(fn {_, display_name} -> display_name end)

    # Check verification UDF for this applicant
    udfd = if credit_info != nil, do: Map.get(credit_info, :udfd, %{}) || %{}, else: %{}
    credit_info_verified = Map.get(udfd, "Credit Info and Existing Loans Verified", false)

    # Check if this applicant's credit history is complete
    applicant_credit_history_complete = length(empty_credit_fields) == 0

    # Create status for this applicant
    acc ++ [{applicant_name, applicant_type, applicant_credit_history_complete, credit_info_verified, empty_credit_fields}]
  else
    # No credit info available for this applicant
    acc ++ [{applicant_name, applicant_type, false, false, ["Credit info not available"]}]
  end
end)

# Check if ALL applicants are complete
all_applicants_credit_history_complete = Enum.all?(credit_history_statuses, fn {_, _, is_complete, _, _} -> is_complete end)

# Check if ALL applicants have verification UDF marked
all_applicants_credit_history_verified = Enum.all?(credit_history_statuses, fn {_, _, _, verified, _} ->
  verified == true or verified == "true"
end)

# Check for applicant and co-applicant availability
applicants = Enum.filter(sole_proprietorships || [], fn sp -> sp.applicant_type == "Applicant" end)
co_applicants = Enum.filter(sole_proprietorships || [], fn sp -> sp.applicant_type == "Co-Applicant" end)

# Create detailed missing fields message
missing_fields_messages = credit_history_statuses
|> Enum.filter(fn {_, _, _, _, empty_fields} -> length(empty_fields) > 0 end)
|> Enum.map(fn {name, type, _, _, empty_fields} ->
  "▶ #{name} (#{type}): #{empty_fields |> Enum.join(", ")}"
end)

# Add applicant/co-applicant availability check to missing fields
applicant_co_applicant_check = cond do
  length(applicants) == 0 and length(co_applicants) == 0 ->
    "▶ Missing both Applicant and Co-Applicant"
  length(applicants) == 0 ->
    "▶ Missing Applicant (Co-Applicant present)"
  length(co_applicants) == 0 ->
    "▶ Missing Co-Applicant (Applicant present)"
  true ->
    ""
end

# Combine missing fields with applicant/co-applicant check
final_missing_fields = cond do
  length(missing_fields_messages) > 0 and applicant_co_applicant_check != "" ->
    (missing_fields_messages |> Enum.join("\u2029")) <> "\u2029" <> applicant_co_applicant_check
  length(missing_fields_messages) > 0 ->
    missing_fields_messages |> Enum.join("\u2029")
  applicant_co_applicant_check != "" ->
    applicant_co_applicant_check
  true ->
    "All fields completed"
end

# Set verification status - requires ALL applicants to be verified
credit_history_verification_status = if all_applicants_credit_history_complete and all_applicants_credit_history_verified do
  ["badge-success", "Verified"]
else
  ["badge-warning", "Pending"]
end

# Check credit history document attachments for each applicant
credit_history_document_statuses = []
credit_history_document_statuses = Enum.reduce(sole_proprietorships || [], credit_history_document_statuses, fn sp, acc ->
  applicant_name = Map.get(sp, :name, "Unknown Applicant")

  # Get credit info for this applicant
  credit_info_list = case Map.get(sp, :sole_proprietorship_credit_info, []) do
    val when is_list(val) -> val
    val when is_map(val) -> [val]
    _ -> []
  end

  # Check if credit info has attachments using fos.exs pattern
  has_credit_attachments = Enum.any?(credit_info_list, fn credit_info ->
    attachments = Map.get(credit_info, :attachments, %{})
    attachments not in [nil, %{}]
  end)

  missing_documents = if not has_credit_attachments and length(credit_info_list) > 0 do
    ["Credit report not uploaded"]
  else
    []
  end

  acc ++ [{applicant_name, missing_documents}]
end)

# Check if all credit documents have attachments
all_credit_documents_uploaded = Enum.all?(credit_history_document_statuses, fn {_, missing_docs} -> length(missing_docs) == 0 end)

# Create missing documents message
missing_documents_messages = credit_history_document_statuses
|> Enum.filter(fn {_, missing_docs} -> length(missing_docs) > 0 end)
|> Enum.map(fn {name, missing_docs} ->
  "▶ #{name}: #{missing_docs |> Enum.join(", ")}"
end)

# Check if any applicant has credit info entries at all
any_credit_info_exists = Enum.any?(sole_proprietorships || [], fn sp ->
  credit_info_list = case Map.get(sp, :sole_proprietorship_credit_info, []) do
    val when is_list(val) -> val
    val when is_map(val) -> [val]
    _ -> []
  end
  length(credit_info_list) > 0
end)

credit_history_document_status = cond do
  not any_credit_info_exists ->
    "Credit Info not available"
  all_credit_documents_uploaded ->
    "Completed"
  length(missing_documents_messages) > 0 ->
    missing_documents_messages |> Enum.join("; ")
  true ->
    "Credit report not uploaded"
end

# Create separate rows for each applicant's Credit History
credit_history_rows = Enum.map(credit_history_statuses, fn {name, type, is_complete, verified, empty_fields} ->
  if length(empty_fields) > 0 do
    ["Analyze #{name} (#{type}) Credit History",
      if(is_complete, do: ["badge-success", "Completed"], else: ["badge-warning", "Incomplete"]),
      if(verified, do: ["badge-success", "Verified"], else: ["badge-warning", "Pending"]),
      "▶ #{name} (#{type}): #{empty_fields |> Enum.join(", ")}",
      credit_history_document_status]
  else
    ["Analyze #{name} (#{type}) Credit History",
      ["badge-success", "Completed"],
      if(verified, do: ["badge-success", "Verified"], else: ["badge-warning", "Pending"]),
      "All fields completed",
      credit_history_document_status]
  end
end)

extract_cam_summary = extract_cam_summary ++ credit_history_rows

# 6. Income Assessment - Using same logic as bre.exs
# Check mandatory bank account fields
bank_account_fields = [
  {[:account_holder_name], "Account Holder Name"},
  {[:account_number], "Account Number"},
  {[:account_type], "Account Type"},
  {[:bank_name], "Bank Name"},
  {[:account_age], "Vintage / Account Age"}
]

# Check mandatory banking analysis fields
banking_analysis_fields = [
  {[:statement_from], "Statement From"},
  {[:statement_to], "Statement To"},
  {[:last_transaction_date], "Last Transaction Date"},
  {[:average_bank_balance], "Average Bank Balance (ABB)"}
]

# Check income source fields - at least one should be present
income_source_fields = [
  {[:gross_total_income], "Gross Total Income (ITR and Financials)"},
  {[:annual_turnover], "Annual Turnover (Other Income and Expenses)"},
  {[:net_monthly_income], "Net Monthly Income (Other Income and Expenses)"},
  {[:net_salary], "Net Salary (Salary Section)"}
]

# Check bank accounts across ALL applicants - find the first one with bank account
first_bank_account_applicant = Enum.find(sole_proprietorships || [], fn sp ->
  financial_info = Map.get(sp, :sole_proprietorship_financial_info, %{})
  bank_accounts_list = case Map.get(financial_info, :sole_proprietorship_bank_accounts, []) do
    val when is_list(val) -> val
    val when is_map(val) -> [val]
    _ -> []
  end
  length(bank_accounts_list) > 0
end)

# Check income sources across ALL applicants - find if ANY applicant has income sources
any_income_source_found = Enum.any?(sole_proprietorships || [], fn sp ->
  financial_info = Map.get(sp, :sole_proprietorship_financial_info, %{})

  # Check if any income source is available
  income_source_fields
  |> Enum.any?(fn {field_path, _} ->
    case field_path do
      [:gross_total_income] ->
        itr_financials_list = case Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) do
          val when is_list(val) -> val
          val when is_map(val) -> [val]
          _ -> []
        end
        if length(itr_financials_list) > 0 do
          itr_financials = List.first(itr_financials_list)
          val = Map.get(itr_financials, :gross_total_income, %{amount: 0}) |> return_amount.()
          val > 0
        else
          false
        end
      [:annual_turnover] ->
        other_income_list = case Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) do
          val when is_list(val) -> val
          val when is_map(val) -> [val]
          _ -> []
        end
        if length(other_income_list) > 0 do
          other_income = List.first(other_income_list)
          val = Map.get(other_income, :annual_turnover, %{amount: 0}) |> return_amount.()
          val > 0
        else
          false
        end
      [:net_monthly_income] ->
        other_income_list = case Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) do
          val when is_list(val) -> val
          val when is_map(val) -> [val]
          _ -> []
        end
        if length(other_income_list) > 0 do
          other_income = List.first(other_income_list)
          val = Map.get(other_income, :net_monthly_income, %{amount: 0}) |> return_amount.()
          val > 0
        else
          false
        end
      [:net_salary] ->
        income_info_list = case Map.get(financial_info, :sole_proprietorship_salary, []) do
          val when is_list(val) -> val
          val when is_map(val) -> [val]
          _ -> []
        end
        if length(income_info_list) > 0 do
          income_info = List.first(income_info_list)
          val = Map.get(income_info, :net_salary, %{amount: 0}) |> return_amount.()
          val > 0
        else
          false
        end
      _ -> false
    end
  end)
end)

# Now check bank account fields for the first applicant with bank account
empty_bank_account_fields = if first_bank_account_applicant do
  financial_info = Map.get(first_bank_account_applicant, :sole_proprietorship_financial_info, %{})
  bank_accounts_list = case Map.get(financial_info, :sole_proprietorship_bank_accounts, []) do
    val when is_list(val) -> val
    val when is_map(val) -> [val]
    _ -> []
  end

  # Check which fields are missing in the first bank account
  bank_account_fields
  |> Enum.filter(fn {field_path, _} ->
    case field_path do
      [:account_holder_name] ->
        bank_account = List.first(bank_accounts_list)
        val = Map.get(bank_account, :account_holder_name, "")
        val == "" or val == nil
      [:account_number] ->
        bank_account = List.first(bank_accounts_list)
        val = Map.get(bank_account, :account_number, "")
        val == "" or val == nil
      [:account_type] ->
        bank_account = List.first(bank_accounts_list)
        val = Map.get(bank_account, :account_type, "")
        val == "" or val == nil
      [:bank_name] ->
        bank_account = List.first(bank_accounts_list)
        val = Map.get(bank_account, :bank_name, "")
        val == "" or val == nil
      [:vintage] ->
        bank_account = List.first(bank_accounts_list)
        val = Map.get(bank_account, :vintage, "")
        val == "" or val == nil
      _ -> false
    end
  end)
  |> Enum.map(fn {_, display_name} -> display_name end)
else
  # If no bank account exists in any applicant, all bank account fields are missing
  bank_account_fields |> Enum.map(fn {_, display_name} -> display_name end)
end

bank_account_complete = length(empty_bank_account_fields) == 0

# Check banking analysis fields for the first applicant with bank account
banking_analysis_list = if first_bank_account_applicant do
  financial_info = Map.get(first_bank_account_applicant, :sole_proprietorship_financial_info, %{})
  bank_accounts_list = case Map.get(financial_info, :sole_proprietorship_bank_accounts, []) do
    val when is_list(val) -> val
    val when is_map(val) -> [val]
    _ -> []
  end

  if length(bank_accounts_list) > 0 do
    bank_account = List.first(bank_accounts_list)
    case Map.get(bank_account, :sole_proprietorship_banking_analysis, []) do
      val when is_list(val) -> val
      val when is_map(val) -> [val]
      _ -> []
    end
  else
    []
  end
else
  []
end

# Check banking analysis fields for the first applicant with bank account
empty_banking_analysis_fields = if length(banking_analysis_list) > 0 do
  banking_analysis_fields
  |> Enum.filter(fn {field_path, _} ->
    case field_path do
      [:statement_from] ->
        banking_analysis = List.first(banking_analysis_list)
        val = Map.get(banking_analysis, :statement_from, "")
        val == "" or val == nil
      [:statement_to] ->
        banking_analysis = List.first(banking_analysis_list)
        val = Map.get(banking_analysis, :statement_to, "")
        val == "" or val == nil
      [:last_transaction_date] ->
        banking_analysis = List.first(banking_analysis_list)
        val = Map.get(banking_analysis, :last_transaction_date, "")
        val == "" or val == nil
      [:average_bank_balance] ->
        banking_analysis = List.first(banking_analysis_list)
        val = Map.get(banking_analysis, :average_bank_balance, %{amount: 0}) |> return_amount.()
        val == 0
      _ -> false
    end
  end)
  |> Enum.map(fn {_, display_name} -> display_name end)
else
  # If no banking analysis exists, all banking analysis fields are missing
  banking_analysis_fields |> Enum.map(fn {_, display_name} -> display_name end)
end

banking_analysis_complete = length(empty_banking_analysis_fields) == 0

# Overall income assessment completion
overall_income_complete = bank_account_complete and banking_analysis_complete and any_income_source_found

# Create missing fields message collectively
bank_account_field_names = ["Account Holder Name", "Account Number", "Account Type", "Bank Name", "Vintage", "Statement From", "Statement To", "Last Transaction Date", "Average Bank Balance (ABB)"]
income_source_field_names = ["Gross Total Income", "Annual Turnover", "Net Monthly Income", "Net Salary"]

# Create final missing fields message
final_income_missing_fields = cond do
  length(empty_bank_account_fields) > 0 and length(empty_banking_analysis_fields) > 0 and not any_income_source_found ->
    "#{empty_bank_account_fields |> Enum.join(", ")}; #{empty_banking_analysis_fields |> Enum.join(", ")}; At least one income source required"
  length(empty_bank_account_fields) > 0 and length(empty_banking_analysis_fields) > 0 ->
    "#{empty_bank_account_fields |> Enum.join(", ")}; #{empty_banking_analysis_fields |> Enum.join(", ")}"
  length(empty_bank_account_fields) > 0 and not any_income_source_found ->
    "#{empty_bank_account_fields |> Enum.join(", ")}; At least one income source required"
  length(empty_banking_analysis_fields) > 0 and not any_income_source_found ->
    "#{empty_banking_analysis_fields |> Enum.join(", ")}; At least one income source required"
  length(empty_bank_account_fields) > 0 ->
    "#{empty_bank_account_fields |> Enum.join(", ")}"
  length(empty_banking_analysis_fields) > 0 ->
    "#{empty_banking_analysis_fields |> Enum.join(", ")}"
  not any_income_source_found ->
    "At least one income source required"
  true ->
    "All fields completed"
end

extract_cam_summary = extract_cam_summary ++ [["Income Assessment",
  if(overall_income_complete, do: ["badge-success", "Completed"], else: ["badge-warning", "Incomplete"]),
  if(overall_income_complete, do: ["badge-success", "Verified"], else: ["badge-warning", "Pending"]),
  final_income_missing_fields,
  "Completed"]]

# Check overall status - all tasks must be complete
overall_complete = loan_requirements_complete and all_applicants_complete and all_applicants_kyc_kyb_complete and all_applicants_credit_history_complete and overall_income_complete

# Application Checklist output/check disabled as requested


#>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>


info = %{ info | extract_file: "cam.xlsx" }

template = ~S"""
{
  "property_info": {
    "udfd": {
      "Residential Plot Eligible": "<%= if @cell.("cam:B462") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Land Use Type": "<%= @cell.("cam:B463") %>",
      "NA Order Available": "<%= if @cell.("cam:B464") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Municipal Approval Available": "<%= if @cell.("cam:B465") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Sanctioned Plan Available": "<%= if @cell.("cam:B466") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Is Flood Prone": "<%= if @cell.("cam:B467") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Is Disputed Property": "<%= if @cell.("cam:B468") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Is Encroached Property": "<%= if @cell.("cam:B469") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Is Legally Restricted Zone": "<%= if @cell.("cam:B470") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Has Motorable Road Access": "<%= if @cell.("cam:B471") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Marketability Rating": "<%= @cell.("cam:B472") %>",
      "Resale Demand Rating": "<%= @cell.("cam:B473") %>",
      "Site Address Matches Legal Docs": "<%= if @cell.("cam:B474") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Boundary Match Status": "<%= @cell.("cam:B475") %>",
      "Location Match Status": "<%= if @cell.("cam:B476") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Structural Soundness Status": "<%= @cell.("cam:B477") %>",
      "Verified Construction Progress": "<%= @cell.("cam:B478") %>",
      "Approved Plan Compliance Status": "<%= @cell.("cam:B479") %>",
      "Market Value 1": "<%= @cell.("cam:B480") %>",
      "Realizable Value 1": "<%= @cell.("cam:B481") %>",
      "Transaction Value": "<%= @cell.("cam:B482") %>",
      "Second Valuation Threshold": "<%= @cell.("cam:B483") %>",
      "Second Valuation Required": "<%= if @cell.("cam:B484") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Market Value 2": "<%= @cell.("cam:B485") %>",
      "Final Valuation Considered": "<%= @cell.("cam:B486") %>",
      "Technical Deviation Severity": "<%= @cell.("cam:B487") %>",
      "Technical Deviation Approved": "<%= if @cell.("cam:B488") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Disbursement Type": "<%= @cell.("cam:B489") %>",
      "Builder Demand Stage": "<%= @cell.("cam:B490") %>",
      "Construction Milestone Verified": "<%= if @cell.("cam:B491") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Next Tranche Allowed": "<%= if @cell.("cam:B492") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Plot Purchase Date": "<%= @cell_date.("cam:B493") %>",
      "Construction Start Date": "<%= @cell_date.("cam:B494") %>",
      "Construction Start Deadline": "<%= @cell_date.("cam:B495") %>",
      "Borrower Margin Required": "<%= @cell.("cam:B496") %>",
      "Borrower Margin Received": "<%= @cell.("cam:B497") %>",
      "Borrower Margin Verified": "<%= if @cell.("cam:B498") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "End Use Verified": "<%= if @cell.("cam:B499") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Property Documents Complete": "<%= if @cell.("cam:B500") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Legal Docs Verified": "<%= if @cell.("cam:B501") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Technical Docs Verified": "<%= if @cell.("cam:B502") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
      "Pre-Disbursement Docs Verified": "<%= if @cell.("cam:B503") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>"
    },
    "nature_of_property": "<%= @cell.("cam:B441") %>",
    "property_type": "<%= @cell.("cam:B430") %>",
    "property_location_type": "<%= @cell.("cam:B442") %>",
    "occupancy_type": "<%= @cell.("cam:B443") %>",
    "structure_type": "<%= @cell.("cam:B444") %>",
    "distance_from_branch": "<%= @cell.("cam:B445") %>",
    "property_seller_name": "<%= @cell.("cam:B446") %>",
    "is_first_property": "<%= if @cell.("cam:B447") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
    "agreement_value": "<%= @cell.("cam:B448") %>",
    "cost_of_land": "<%= @cell.("cam:B438") %>",
    "cost_of_construction": "<%= @cell.("cam:B439") %>",
    "cost_of_registry": "<%= @cell.("cam:B449") %>",
    "stamp_duty_and_fees": "<%= @cell.("cam:B450") %>",
    "cost_of_interiors_and_improvements": "<%= @cell.("cam:B440") %>",
    "final_collateral_value": "<%= @cell.("cam:B437") %>",
    "distress_value": "<%= @cell.("cam:B437") %>",
    "property_age": "<%= @cell.("cam:B451") %>",
    "legal_ownership_title_document": "<%= @cell.("cam:B436") %>",
    "date_of_purchase": "<%= @cell_date.("cam:B452") %>",
    "type_of_mortgage": "<%= @cell.("cam:B453") %>",
    "mortgage_registration_date": "<%= @cell_date.("cam:B454") %>",
    "legal_status": "<%= @cell.("cam:B433") %>",
    "technical_status": "<%= @cell.("cam:B434") %>",
    "verification_status": "<%= @cell.("cam:B435") %>",
    "tpc_reference": "<%= @cell.("cam:B455") %>",
    "verification_comments": "<%= @cell.("cam:B456") %>",
    "visit_by": "<%= @cell.("cam:B457") %>",
    "visit_on": "<%= @cell_date.("cam:B458") %>",
    "visit_at": "<%= @cell.("cam:B459") %>",
    "verification_by": "<%= @cell.("cam:B460") %>",
    "verification_on": "<%= @cell_date.("cam:B461") %>",
    "property_access": "<%= if @cell.("cam:B431") in ["true", "TRUE", "Yes", "yes"], do: "true", else: "" %>",
    "construction_progress": "<%= @cell.("cam:B432") %>"
  },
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
  "sole_proprietorships": [
    {
      "udfd": {
        "Occupation*": "<%= @cell.("cam:K11") %>",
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
            "account_holder_name": "<%= @cell.("cam:D100") %>",
            "account_number": "<%= @cell.("cam:B100") %>",
            "account_type": "<%= @cell.("cam:F100") %>",
            "bank_name": "<%= @cell.("cam:A100") %>",
            "account_age": "<%= @cell.("cam:G100") |> to_months() %>",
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
            "account_age": "<%= @cell.("cam:G101") |> to_months() %>",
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
          "verified_vintage": "<%= @cell.("cam:E112") |> to_years() %>",
          "verification_status": "<%= @cell.("cam:M112") %>",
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
          "verified_vintage": "<%= @cell.("cam:E113") |> to_years() %>",
          "verification_status": "<%= @cell.("cam:M113") %>",
          "tpc_reference": "",
          "verification_comments": "<%= @cell.("cam:B116") %>",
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
              "obligated_for_foir": "<%= if @cell.("cam:F84") == "Yes", do: "true", else: "" %>",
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
              "obligated_for_foir": "<%= if @cell.("cam:F85") == "Yes", do: "true", else: "" %>",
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
              "obligated_for_foir": "<%= if @cell.("cam:F86") == "Yes", do: "true", else: "" %>",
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
              "obligated_for_foir": "<%= if @cell.("cam:F87") == "Yes", do: "true", else: "" %>",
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
              "obligated_for_foir": "<%= if @cell.("cam:F88") == "Yes", do: "true", else: "" %>",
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
              "obligated_for_foir": "<%= if @cell.("cam:F89") == "Yes", do: "true", else: "" %>",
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
              "obligated_for_foir": "<%= if @cell.("cam:F90") == "Yes", do: "true", else: "" %>",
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
              "obligated_for_foir": "<%= if @cell.("cam:F91") == "Yes", do: "true", else: "" %>",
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
              "obligated_for_foir": "<%= if @cell.("cam:F92") == "Yes", do: "true", else: "" %>",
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
  check info, "CAM Extraction Failed", :failed, required: true
end
