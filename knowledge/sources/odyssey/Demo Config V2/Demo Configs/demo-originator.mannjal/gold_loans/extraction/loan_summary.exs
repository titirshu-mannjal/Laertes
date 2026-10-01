# =============================================================================
# Gold Loans BRE
# =============================================================================

# Extract application data
app_data = info.application || %{}

# Safe map coercion: [] and nil are truthy/falsy edge cases
to_map = fn
  %{} = m -> m
  _ -> %{}
end

to_list = fn
  l when is_list(l) -> l
  _ -> []
end

borrowers = to_list.(Map.get(app_data, :borrowers, []))
sole_proprietorships = to_list.(Map.get(app_data, :sole_proprietorships, []))

loan_requirement = to_map.(Map.get(app_data, :loan_requirement, %{}))
sanction_details = to_map.(Map.get(app_data, :sanction_details, %{}))
disbursal_details = to_map.(Map.get(app_data, :disbursal_details, %{}))

# Summary title for table generation
summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"]

# All rows: [action, result, status, actions, policy] - 5 elements matching summary_title
row_status = fn row -> Enum.at(row, 2) end

section_status = fn rows ->
  cond do
    Enum.any?(rows || [], fn row -> row_status.(row) == ["badge-error", "Fail"] end) ->
      ["badge-error", "Fail"]
    Enum.any?(rows || [], fn row -> row_status.(row) == ["badge-warning", "Deviation"] end) ->
      ["badge-warning", "Deviation"]
    true ->
      ["badge-success", "Pass"]
  end
end

# =============================================================================
# UTILITY FUNCTIONS
# =============================================================================

return_amount = fn
  nil -> 0
  %{amount: val} when is_number(val) -> val / 100
  %Money{amount: val} when is_number(val) -> val / 100
  _ -> 0
end

parse_number = fn
  nil -> 0
  val when is_number(val) -> val * 1.0
  val when is_binary(val) ->
    cleaned = String.replace(val, ",", "")
    case Float.parse(cleaned) do
      {num, _} -> num
      _ -> 0
    end
  _ -> 0
end

parse_integer = fn
  nil -> 0
  val when is_integer(val) -> val
  val when is_float(val) -> trunc(val)
  val when is_binary(val) ->
    case Integer.parse(String.replace(val, ",", "")) do
      {num, _} -> num
      _ -> 0
    end
  _ -> 0
end

format_amount = fn
  nil -> "-"
  val when is_integer(val) ->
    :erlang.float_to_binary(val * 1.0, [decimals: 2])
  val when is_float(val) ->
    :erlang.float_to_binary(val, [decimals: 2])
  val when is_binary(val) ->
    parsed = parse_number.(val)
    :erlang.float_to_binary(parsed, [decimals: 2])
  _ -> "-"
end

to_bool = fn
  val when val in [true, "true", "TRUE", "yes", "YES", 1, "1"] -> true
  _ -> false
end

udf = fn
  %{} = data -> Map.get(data, :udfd, %{}) || %{}
  _ -> %{}
end

get_udf = fn data, key ->
  udf_data = udf.(data)
  case udf_data do
    %{} = m -> Map.get(m, key) || Map.get(m, String.to_atom(key))
    _ -> nil
  end
end

date_diff_today = fn
  nil -> 0
  x -> Date.diff(Date.utc_today(), x)
end

# =============================================================================
# DATA EXTRACTION
# =============================================================================

loan_amount =
  Map.get(loan_requirement, :applied_loan_amount, %{amount: 0})
  |> return_amount.()

current_gold_rate = parse_number.(get_udf.(app_data, "Current Gold Rate (₹/g)"))
ho_gold_rate = parse_number.(get_udf.(loan_requirement, "HO Gold Rate (₹/g)"))
ho_gold_rate_date = get_udf.(loan_requirement, "HO Gold Rate Date")
applicable_gold_rate = parse_number.(get_udf.(loan_requirement, "Applicable Gold Rate (₹/g)"))

policy_version = get_udf.(loan_requirement, "Policy Version")
policy_min_impurity_pct = parse_number.(get_udf.(loan_requirement, "Policy Min Impurity %"))
policy_max_ltv_pct = parse_number.(get_udf.(loan_requirement, "Policy Max LTV %"))
policy_margin_grace_days = parse_integer.(get_udf.(loan_requirement, "Policy Margin Grace Days"))
policy_auction_trigger_days = parse_integer.(get_udf.(loan_requirement, "Policy Auction Trigger Days"))

impurity_pct = parse_number.(get_udf.(loan_requirement, "Impurity %"))
gross_weight = parse_number.(get_udf.(loan_requirement, "Gross Weight (g)"))
stone_weight = parse_number.(get_udf.(loan_requirement, "Stone/Non-gold Weight (g)"))
net_weight = parse_number.(get_udf.(loan_requirement, "Net Gold Weight (g)"))
equiv_22k_weight = parse_number.(get_udf.(loan_requirement, "22K Equivalent Weight (g)"))

total_gold_value = parse_number.(get_udf.(loan_requirement, "Total Gold Value (₹)"))
eligible_loan_amount = parse_number.(get_udf.(loan_requirement, "Eligible Loan Amount (₹)"))
max_permissible_ltv = parse_number.(get_udf.(loan_requirement, "Max Permissible LTV (%)"))

scheme_type = get_udf.(loan_requirement, "Scheme Type")
tenor_days = parse_integer.(get_udf.(loan_requirement, "Tenor (Days)"))
repayment_type = get_udf.(loan_requirement, "Repayment Type")

is_existing_customer = to_bool.(get_udf.(List.first(sole_proprietorships || []), "Is Existing Customer"))
total_active_gold_loans = parse_integer.(get_udf.(List.first(sole_proprietorships || []), "Total Active Gold Loans"))

digital_consent = to_bool.(get_udf.(sanction_details, "Digital Consent"))
approval_authority = get_udf.(sanction_details, "Approval Authority")
approval_reason_code = get_udf.(sanction_details, "Approval Reason Code")
approval_decision_ts = get_udf.(sanction_details, "Approval Decision Timestamp")
interest_rate = parse_number.(get_udf.(sanction_details, "Interest Rate (% p.a.)"))

# New data extractions for BRE rules
negative_list_status = get_udf.(app_data, "Negative List Status")
aml_status = get_udf.(app_data, "AML Screening Status")
internal_exposure_check = get_udf.(app_data, "Internal Exposure Check")

# Borrower DOB for age eligibility
borrower_dob =
  sole_proprietorships
  |> Enum.map(fn sp -> Map.get(sp, :dob) || Map.get(sp, "dob") || Map.get(sp, :date_of_birth) || Map.get(sp, "date_of_birth") end)
  |> Enum.reject(&is_nil/1)
  |> List.first()

borrower_age =
  case borrower_dob do
    %Date{} = d -> Date.diff(Date.utc_today(), d) / 365.25
    s when is_binary(s) ->
      case Date.from_iso8601(s) do
        {:ok, d} -> Date.diff(Date.utc_today(), d) / 365.25
        _ -> nil
      end
    _ -> nil
  end

maturity_date_raw = get_udf.(sanction_details, "Maturity Date")
age_at_maturity =
  case {borrower_dob, maturity_date_raw} do
    {nil, _} -> nil
    {_, nil} -> nil
    {dob_val, mat_val} ->
      dob_date = case dob_val do
        %Date{} = d -> d
        s when is_binary(s) -> case Date.from_iso8601(s) do {:ok, d} -> d; _ -> nil end
        _ -> nil
      end
      mat_date = case mat_val do
        %Date{} = d -> d
        s when is_binary(s) -> case Date.from_iso8601(s) do {:ok, d} -> d; _ -> nil end
        _ -> nil
      end
      case {dob_date, mat_date} do
        {nil, _} -> nil
        {_, nil} -> nil
        {d, m} -> Date.diff(m, d) / 365.25
      end
  end

# Post-disbursement / MTM data
mtm_value = parse_number.(get_udf.(disbursal_details, "MTM Value (₹)"))
outstanding_amount = parse_number.(get_udf.(disbursal_details, "Outstanding Amount (₹)"))
current_outstanding = parse_number.(get_udf.(disbursal_details, "Current Outstanding (₹)"))
effective_outstanding = if current_outstanding > 0, do: current_outstanding, else: outstanding_amount

dpd = parse_integer.(get_udf.(disbursal_details, "Days Past Due (DPD)"))
delinquency_bucket = get_udf.(disbursal_details, "Delinquency Bucket")

notice_issued = to_bool.(get_udf.(disbursal_details, "Notice Issued"))
auction_notice_date = get_udf.(disbursal_details, "Auction Notice Date")
auction_cure_deadline = get_udf.(disbursal_details, "Auction Cure Deadline")

accrued_interest = parse_number.(get_udf.(disbursal_details, "Accrued Interest (₹)"))
accrued_interest_paid = to_bool.(get_udf.(disbursal_details, "Accrued Interest Paid"))

renewal_eligibility = to_bool.(get_udf.(disbursal_details, "Renewal Eligibility Check"))
reval_date = get_udf.(disbursal_details, "Reval Date")
margin_call_status = get_udf.(disbursal_details, "Margin Call Status")

credit_info_first =
  sole_proprietorships
  |> Enum.flat_map(fn sp ->
    case Map.get(sp, :sole_proprietorship_credit_info) do
      nil -> []
      list when is_list(list) -> list
      record -> [record]
    end
  end)
  |> List.first()

bureau_score = get_udf.(credit_info_first || %{}, "Credit Bureau Score")

kyc_valid_till =
  sole_proprietorships
  |> Enum.flat_map(fn sp -> Map.get(sp, :sole_proprietorship_kyc_info, []) end)
  |> Enum.map(&Map.get(&1, :valid_till))
  |> Enum.reject(&is_nil/1)
  |> List.first()

# =============================================================================
# BRE: POLICY & RATE INPUTS
# =============================================================================

policy_and_rates = []

policy_and_rates =
  policy_and_rates ++
    [[
       "Policy Version",
       if(policy_version not in [nil, ""], do: policy_version, else: "Missing"),
       if(policy_version not in [nil, ""], do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture policy version used for this loan",
       "POLICY_VERSION"
     ]]

policy_and_rates =
  policy_and_rates ++
    [[
       "HO Gold Rate",
       if(ho_gold_rate > 0, do: ho_gold_rate, else: "Missing"),
       if(ho_gold_rate > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture HO gold rate",
       "RATE_INPUT"
     ]]

policy_and_rates =
  policy_and_rates ++
    [[
       "HO Gold Rate Date",
       if(ho_gold_rate_date != nil, do: ho_gold_rate_date, else: "Missing"),
       if(ho_gold_rate_date != nil, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture HO gold rate date",
       "RATE_INPUT"
     ]]

policy_and_rates =
  policy_and_rates ++
    [[
       "Applicable Gold Rate",
       if(applicable_gold_rate > 0, do: applicable_gold_rate, else: "Missing"),
       if(applicable_gold_rate > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture applicable gold rate used for valuation",
       "RATE_INPUT"
     ]]

policy_and_rates =
  policy_and_rates ++
    [[
       "Current Gold Rate",
       if(current_gold_rate > 0, do: current_gold_rate, else: "Missing"),
       if(current_gold_rate > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture current market gold rate",
       "RATE_INPUT"
     ]]

policy_and_rates =
  policy_and_rates ++
    [[
       "Policy Max LTV %",
       if(policy_max_ltv_pct > 0, do: policy_max_ltv_pct, else: "Missing"),
       if(policy_max_ltv_pct > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture policy max LTV %",
       "POLICY_LTV"
     ]]

policy_and_rates =
  policy_and_rates ++
    [[
       "Policy Min Impurity %",
       if(policy_min_impurity_pct > 0, do: policy_min_impurity_pct, else: "Missing"),
       if(policy_min_impurity_pct > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture policy min impurity %",
       "POLICY_PURITY"
     ]]

policy_and_rates =
  policy_and_rates ++
    [[
       "Policy Margin Grace Days",
       if(policy_margin_grace_days > 0, do: policy_margin_grace_days, else: "Missing"),
       if(policy_margin_grace_days > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture margin grace days",
       "POLICY_MARGIN"
     ]]

policy_and_rates =
  policy_and_rates ++
    [[
       "Policy Auction Trigger Days",
       if(policy_auction_trigger_days > 0, do: policy_auction_trigger_days, else: "Missing"),
       if(policy_auction_trigger_days > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture auction trigger days",
       "POLICY_AUCTION"
     ]]

info =
  if Enum.any?(policy_and_rates, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "POLICY & RATE INPUTS", :failed),
    else: check(info, "POLICY & RATE INPUTS", :passed)

info = summary(info, "POLICY & RATE INPUTS", :table, [summary_title | policy_and_rates])

# =============================================================================
# BRE: GOLD VALUATION INPUTS
# =============================================================================

gold_valuation = []

gold_valuation =
  gold_valuation ++
    [[
       "Weights Consistency",
       "Gross: #{format_amount.(gross_weight)}, Stone: #{format_amount.(stone_weight)}, Net: #{format_amount.(net_weight)}",
       if(gross_weight >= stone_weight and (net_weight == 0 or net_weight <= gross_weight), do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Verify gross/stone/net weights",
       "VALUATION_WEIGHT"
     ]]

gold_valuation =
  gold_valuation ++
    [[
       "22K Equivalent Weight",
       if(equiv_22k_weight > 0, do: format_amount.(equiv_22k_weight), else: "Missing"),
       if(equiv_22k_weight > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture 22K equivalent weight",
       "VALUATION_WEIGHT"
     ]]

gold_valuation =
  gold_valuation ++
    [[
       "Total Gold Value (₹)",
       if(total_gold_value > 0, do: format_amount.(total_gold_value), else: "Missing"),
       if(total_gold_value > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture total gold value",
       "VALUATION_VALUE"
     ]]

info =
  if Enum.any?(gold_valuation, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "GOLD VALUATION INPUTS", :failed),
    else: check(info, "GOLD VALUATION INPUTS", :passed)

info = summary(info, "GOLD VALUATION INPUTS", :table, [summary_title | gold_valuation])

# =============================================================================
# BRE: IMPURITY & LTV CHECKS
# =============================================================================

ltv_base = if total_gold_value > 0, do: (loan_amount / total_gold_value) * 100, else: 0.0
max_ltv_limit = if max_permissible_ltv > 0, do: max_permissible_ltv, else: policy_max_ltv_pct

impurity_and_ltv = []

impurity_and_ltv =
  impurity_and_ltv ++
    [[
       "Impurity %",
       format_amount.(impurity_pct),
       if(policy_min_impurity_pct > 0 and impurity_pct > policy_min_impurity_pct, do: ["badge-warning", "Deviation"], else: ["badge-success", "Pass"]),
       "Impurity % should be less than or equal to Policy Min Impurity %",
       "POLICY_PURITY"
     ]]

impurity_and_ltv =
  impurity_and_ltv ++
    [[
       "Calculated LTV %",
       format_amount.(ltv_base),
       if(max_ltv_limit > 0 and ltv_base > max_ltv_limit, do: ["badge-error", "Fail"], else: ["badge-success", "Pass"]),
       "Ensure LTV within policy max",
       "POLICY_LTV"
     ]]

impurity_and_ltv =
  impurity_and_ltv ++
    [[
       "Eligible Loan Amount vs Applied",
       "Eligible: #{format_amount.(eligible_loan_amount)} | Applied: #{format_amount.(loan_amount)}",
       if(eligible_loan_amount > 0 and loan_amount > eligible_loan_amount, do: ["badge-error", "Fail"], else: ["badge-success", "Pass"]),
       "Applied amount should be less than or equal to eligible amount",
       "POLICY_LTV"
     ]]

info =
  if Enum.any?(impurity_and_ltv, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "IMPURITY & LTV CHECKS", :failed),
    else: check(info, "IMPURITY & LTV CHECKS", :passed)

info = summary(info, "IMPURITY & LTV CHECKS", :table, [summary_title | impurity_and_ltv])

# =============================================================================
# BRE: SCHEME & TENOR CHECKS
# =============================================================================

scheme_checks = []

scheme_checks =
  scheme_checks ++
    [[
       "Scheme Type",
       if(scheme_type not in [nil, ""], do: scheme_type, else: "Missing"),
       if(scheme_type not in [nil, ""], do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture scheme type",
       "SCHEME"
     ]]

scheme_checks =
  scheme_checks ++
    [[
       "Tenor (Days)",
       tenor_days,
       if(tenor_days > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture tenor in days",
       "SCHEME"
     ]]

scheme_checks =
  scheme_checks ++
    [[
       "Repayment Type",
       if(repayment_type not in [nil, ""], do: repayment_type, else: "Missing"),
       if(repayment_type not in [nil, ""], do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture repayment type",
       "SCHEME"
     ]]

scheme_checks =
  scheme_checks ++
    [[
       "Bullet Tenor Limit",
       tenor_days,
       if(repayment_type == "BULLET" and tenor_days > 365, do: ["badge-warning", "Deviation"], else: ["badge-success", "Pass"]),
       "Bullet tenor should be less than or equal to 365 days",
       "SCHEME"
     ]]

info =
  if Enum.any?(scheme_checks, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "SCHEME & TENOR CHECKS", :failed),
    else: check(info, "SCHEME & TENOR CHECKS", :passed)

info = summary(info, "SCHEME & TENOR CHECKS", :table, [summary_title | scheme_checks])

# =============================================================================
# BRE: KYC VALIDITY
# =============================================================================

kyc_checks = []

kyc_checks =
  kyc_checks ++
    [[
       "KYC Valid Till",
       if(kyc_valid_till != nil, do: kyc_valid_till, else: "Missing"),
       if(kyc_valid_till != nil and date_diff_today.(kyc_valid_till) <= 0, do: ["badge-success", "Pass"], else: ["badge-error", "Fail"]),
       "KYC should be valid on disbursal date",
       "KYC"
     ]]

info =
  if Enum.any?(kyc_checks, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "KYC VALIDITY", :failed),
    else: check(info, "KYC VALIDITY", :passed)

info = summary(info, "KYC VALIDITY", :table, [summary_title | kyc_checks])

# =============================================================================
# BRE: CUSTOMER & APPROVAL CONTROLS
# =============================================================================

customer_approval = []

customer_approval =
  customer_approval ++
    [[
       "Existing Customer",
       if(is_existing_customer, do: "Yes", else: "No"),
       ["badge-success", "Pass"],
       "Capture existing customer flag",
       "CUSTOMER"
     ]]

customer_approval =
  customer_approval ++
    [[
       "Total Active Gold Loans",
       total_active_gold_loans,
       if(is_existing_customer and total_active_gold_loans >= 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture total active gold loans for existing customers",
       "CUSTOMER"
     ]]

customer_approval =
  customer_approval ++
    [[
       "Approval Authority",
       if(approval_authority not in [nil, ""], do: approval_authority, else: "Missing"),
       if(approval_authority not in [nil, ""], do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture approval authority",
       "APPROVAL"
     ]]

customer_approval =
  customer_approval ++
    [[
       "Approval Reason Code",
       if(approval_reason_code not in [nil, ""], do: approval_reason_code, else: "Missing"),
       if(approval_reason_code not in [nil, ""], do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture approval reason code",
       "APPROVAL"
     ]]

customer_approval =
  customer_approval ++
    [[
       "Digital Consent",
       if(digital_consent, do: "Yes", else: "No"),
       if(digital_consent, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture digital consent",
       "APPROVAL"
     ]]

customer_approval =
  customer_approval ++
    [[
       "Approval Decision Timestamp",
       if(approval_decision_ts not in [nil, ""], do: approval_decision_ts, else: "Missing"),
       if(approval_decision_ts not in [nil, ""], do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Capture approval decision timestamp",
       "APPROVAL"
     ]]

info =
  if Enum.any?(customer_approval, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "CUSTOMER & APPROVAL CONTROLS", :failed),
    else: check(info, "CUSTOMER & APPROVAL CONTROLS", :passed)

info = summary(info, "CUSTOMER & APPROVAL CONTROLS", :table, [summary_title | customer_approval])

bre_overview = [
  ["Policy & Rate Inputs", section_status.(policy_and_rates), "HO rate/policy inputs"],
  ["Gold Valuation Inputs", section_status.(gold_valuation), "Weights/value capture"],
  ["Impurity & LTV Checks", section_status.(impurity_and_ltv), "LTV/impurity checks"],
  ["Scheme & Tenor Checks", section_status.(scheme_checks), "Scheme/tenor checks"],
  ["KYC Validity", section_status.(kyc_checks), "KYC valid till check"],
  ["Customer & Approval", section_status.(customer_approval), "Approval fields check"]
]

info = summary(info, "BRE Overview", :table, [["Section", "Status", "Notes"] | bre_overview])

# =============================================================================
# BRE: PSL ELIGIBILITY (CONFIG-DRIVEN INPUTS)
# =============================================================================

psl_inputs = fn ->
  [
    ["PSL Status", get_udf.(app_data, "PSL Status") || "Missing", ["badge-warning", "Deviation"], "Set by PSL BRE", "PSL_STATUS"],
    ["PSL Category", get_udf.(app_data, "PSL Category") || "Missing", ["badge-warning", "Deviation"], "Captured in PSL declaration", "PSL_CATEGORY"],
    ["PSL Subcategory", get_udf.(app_data, "PSL Subcategory Code") || "Missing", ["badge-warning", "Deviation"], "Captured/mapped to taxonomy", "PSL_SUBCATEGORY"],
    ["PSL Borrower Category", get_udf.(app_data, "PSL Borrower Category") || "Missing", ["badge-warning", "Deviation"], "NCF/SMF/MSME/Weaker", "PSL_BORROWER_TYPE"],
    ["PSL Purpose Code", get_udf.(app_data, "PSL Purpose Code") || "Missing", ["badge-warning", "Deviation"], "End-use purpose mapping", "PSL_PURPOSE"],
    ["End Use Declared", get_udf.(app_data, "End Use Declared") || "Missing", ["badge-warning", "Deviation"], "Borrower declaration", "PSL_END_USE"],
    ["End Use Evidence Required", get_udf.(app_data, "End Use Evidence Required") || "Missing", ["badge-warning", "Deviation"], "BRE-driven requirement", "PSL_END_USE_EVIDENCE"],
    ["SHG/JLG Flag", get_udf.(app_data, "SHG/JLG Flag") || "Missing", ["badge-warning", "Deviation"], "PSL disaggregation rule", "PSL_SHG_JLG"],
    ["SHG/JLG Disaggregation Ref", get_udf.(app_data, "SHG/JLG Disaggregation Ref") || "Missing", ["badge-warning", "Deviation"], "Required if SHG/JLG", "PSL_SHG_JLG_REF"],
    ["MSME URC ID", get_udf.(app_data, "MSME URC ID") || "Missing", ["badge-warning", "Deviation"], "Required for MSME PSL", "PSL_MSME_URC"],
    ["MSME UAP ID", get_udf.(app_data, "MSME UAP ID") || "Missing", ["badge-warning", "Deviation"], "Alternative to URC", "PSL_MSME_UAP"],
    ["Collateral Type", get_udf.(app_data, "Collateral Type") || "Missing", ["badge-warning", "Deviation"], "Gold collateral rule inputs", "PSL_COLLATERAL"],
    ["Co-Lending Flag", get_udf.(app_data, "Co-Lending Flag") || "Missing", ["badge-warning", "Deviation"], "CLM checks", "PSL_CO_LENDING"],
    ["NBFC Share %", get_udf.(app_data, "NBFC Share %") || "Missing", ["badge-warning", "Deviation"], "CLM min share 20%", "PSL_NBFC_SHARE"],
    ["Co-Lending Consent Doc ID", get_udf.(app_data, "Co-Lending Consent Doc ID") || "Missing", ["badge-warning", "Deviation"], "Borrower consent required", "PSL_CONSENT_DOC"]
  ]
end

psl_rules = [
  ["PSL Eligibility Inputs", "Captured via PSL Declaration", ["badge-info", "Info"], "BRE should compute PSL eligibility from these fields", "PSL_RULES"]
]

info = summary(info, "PSL INPUTS", :table, [summary_title | psl_inputs.()])
info = summary(info, "PSL RULES", :table, [summary_title | psl_rules])

# =============================================================================
# BRE: PSL ELIGIBILITY CHECKS (CONFIG-DRIVEN)
# =============================================================================

psl_category = get_udf.(app_data, "PSL Category")
psl_status = get_udf.(app_data, "PSL Status")
psl_borrower_category = get_udf.(app_data, "PSL Borrower Category")
psl_end_use = get_udf.(app_data, "End Use Declared")
psl_end_use_evidence_required = get_udf.(app_data, "End Use Evidence Required")
psl_shg_jlg_flag = to_bool.(get_udf.(app_data, "SHG/JLG Flag"))
psl_shg_jlg_ref = get_udf.(app_data, "SHG/JLG Disaggregation Ref")
psl_msme_urc = get_udf.(app_data, "MSME URC ID")
psl_msme_uap = get_udf.(app_data, "MSME UAP ID")
psl_co_lending_flag = to_bool.(get_udf.(app_data, "Co-Lending Flag"))
psl_nbfc_share_pct = parse_number.(get_udf.(app_data, "NBFC Share %"))
psl_consent_doc = get_udf.(app_data, "Co-Lending Consent Doc ID")

psl_checks = []

psl_checks =
  psl_checks ++
    [[
       "PSL Status Captured",
       if(psl_status not in [nil, ""], do: psl_status, else: "Missing"),
       if(psl_status not in [nil, ""], do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "PSL status should be set by BRE",
       "PSL_STATUS"
     ]]

psl_checks =
  psl_checks ++
    [[
       "End Use Declaration",
       if(psl_end_use not in [nil, ""], do: psl_end_use, else: "Missing"),
       if(psl_end_use not in [nil, ""], do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "End use declaration is mandatory for PSL",
       "PSL_END_USE"
     ]]

psl_checks =
  psl_checks ++
    [[
       "End Use Evidence Required",
       if(psl_end_use_evidence_required not in [nil, ""], do: psl_end_use_evidence_required, else: "Missing"),
       if(psl_end_use_evidence_required not in [nil, ""], do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "BRE should flag evidence requirement",
       "PSL_END_USE_EVIDENCE"
     ]]

psl_checks =
  psl_checks ++
    [[
       "MSME Proof (URC/UAP)",
       if(psl_category == "MSME", do: "#{psl_msme_urc || "None"} / #{psl_msme_uap || "None"}", else: "Not MSME"),
       if(psl_category == "MSME" and psl_msme_urc in [nil, ""] and psl_msme_uap in [nil, ""],
         do: ["badge-error", "Fail"],
         else: ["badge-success", "Pass"]
       ),
       "MSME PSL requires URC or UAP certificate",
       "PSL_MSME_DOCS"
     ]]

psl_checks =
  psl_checks ++
    [[
       "SHG/JLG Disaggregation",
       if(psl_shg_jlg_flag, do: (psl_shg_jlg_ref || "Missing"), else: "Not applicable"),
       if(psl_shg_jlg_flag and psl_shg_jlg_ref in [nil, ""],
         do: ["badge-error", "Fail"],
         else: ["badge-success", "Pass"]
       ),
       "SHG/JLG requires disaggregation reference",
       "PSL_SHG_JLG"
     ]]

psl_checks =
  psl_checks ++
    [[
       "Co-Lending NBFC Share",
       if(psl_co_lending_flag, do: psl_nbfc_share_pct, else: "Not applicable"),
       if(psl_co_lending_flag and psl_nbfc_share_pct < 20,
         do: ["badge-error", "Fail"],
         else: ["badge-success", "Pass"]
       ),
       "NBFC share must be >= 20% under CLM",
       "CLM_NBFC_SHARE"
     ]]

psl_checks =
  psl_checks ++
    [[
       "Co-Lending Consent Doc",
       if(psl_co_lending_flag, do: (psl_consent_doc || "Missing"), else: "Not applicable"),
       if(psl_co_lending_flag and psl_consent_doc in [nil, ""],
         do: ["badge-error", "Fail"],
         else: ["badge-success", "Pass"]
       ),
       "Borrower consent is mandatory for CLM",
       "CLM_CONSENT"
     ]]

psl_checks =
  psl_checks ++
    [[
       "Borrower Category",
       if(psl_borrower_category not in [nil, ""], do: psl_borrower_category, else: "Missing"),
       if(psl_borrower_category not in [nil, ""], do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Borrower category should be captured",
       "PSL_BORROWER_TYPE"
     ]]

info =
  if Enum.any?(psl_checks, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "PSL ELIGIBILITY CHECKS", :failed),
    else: check(info, "PSL ELIGIBILITY CHECKS", :passed)

info = summary(info, "PSL ELIGIBILITY CHECKS", :table, [summary_title | psl_checks])

# =============================================================================
# BRE RULE 1: AGE ELIGIBILITY
# Policy: Min age 18 on disbursal, Max age 70 at maturity
# =============================================================================

age_min = 18
age_max_maturity = 70

age_checks = []

age_checks =
  age_checks ++
    [[
       "Borrower Age (Current)",
       if(borrower_age != nil, do: trunc(borrower_age), else: "Missing DOB"),
       cond do
         borrower_age == nil -> ["badge-warning", "Deviation"]
         borrower_age < age_min -> ["badge-error", "Fail"]
         true -> ["badge-success", "Pass"]
       end,
       "Min age #{age_min} on disbursal date",
       "AGE_ELIGIBILITY"
     ]]

age_checks =
  age_checks ++
    [[
       "Age at Maturity",
       if(age_at_maturity != nil, do: trunc(age_at_maturity), else: "Missing DOB/Maturity Date"),
       cond do
         age_at_maturity == nil -> ["badge-warning", "Deviation"]
         age_at_maturity > age_max_maturity -> ["badge-error", "Fail"]
         true -> ["badge-success", "Pass"]
       end,
       "Max age #{age_max_maturity} at loan maturity",
       "AGE_ELIGIBILITY"
     ]]

info =
  if Enum.any?(age_checks, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "AGE ELIGIBILITY", :failed),
    else: check(info, "AGE ELIGIBILITY", :passed)

info = summary(info, "AGE ELIGIBILITY", :table, [summary_title | age_checks])

# =============================================================================
# BRE RULE 2: BUREAU MANDATORY THRESHOLD
# Policy: Bureau mandatory if sanction_amount >= ₹2,00,000 OR new-to-institution
# =============================================================================

bureau_mandatory_threshold = 200_000

bureau_mandatory_checks = []

bureau_mandatory = loan_amount >= bureau_mandatory_threshold or not is_existing_customer
bureau_score_present = bureau_score not in [nil, "", "-"]

bureau_mandatory_checks =
  bureau_mandatory_checks ++
    [[
       "Bureau Check Required",
       if(bureau_mandatory, do: "Yes (amount ≥ ₹#{bureau_mandatory_threshold} or new customer)", else: "No"),
       if(bureau_mandatory and not bureau_score_present,
         do: ["badge-error", "Fail"],
         else: ["badge-success", "Pass"]
       ),
       "Bureau pull mandatory if loan ≥ ₹#{bureau_mandatory_threshold} or customer is new-to-institution",
       "BUREAU_MANDATORY"
     ]]

bureau_mandatory_checks =
  bureau_mandatory_checks ++
    [[
       "Bureau Score Available",
       if(bureau_score_present, do: bureau_score, else: "Missing"),
       if(bureau_score_present, do: ["badge-success", "Pass"], else: if(bureau_mandatory, do: ["badge-error", "Fail"], else: ["badge-warning", "Deviation"])),
       "Bureau score should be captured",
       "BUREAU_MANDATORY"
     ]]

info =
  if Enum.any?(bureau_mandatory_checks, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "BUREAU MANDATORY CHECK", :failed),
    else: check(info, "BUREAU MANDATORY CHECK", :passed)

info = summary(info, "BUREAU MANDATORY CHECK", :table, [summary_title | bureau_mandatory_checks])

# =============================================================================
# BRE RULE 3: COMPLIANCE CHECKS (Negative List + AML)
# Policy: Hard stop if Flagged unless override
# =============================================================================

compliance_checks = []

compliance_checks =
  compliance_checks ++
    [[
       "Negative List Check",
       if(negative_list_status not in [nil, "", "-"], do: negative_list_status, else: "Not Checked"),
       cond do
         negative_list_status == "Flagged" -> ["badge-error", "Fail"]
         negative_list_status == "Clear" -> ["badge-success", "Pass"]
         negative_list_status == "Pending" -> ["badge-warning", "Deviation"]
         true -> ["badge-warning", "Deviation"]
       end,
       "Negative list must be Clear; Flagged = hard stop",
       "COMPLIANCE_NEG_LIST"
     ]]

compliance_checks =
  compliance_checks ++
    [[
       "AML Screening",
       if(aml_status not in [nil, "", "-"], do: aml_status, else: "Not Screened"),
       cond do
         aml_status == "Flagged" -> ["badge-error", "Fail"]
         aml_status == "Failed" -> ["badge-error", "Fail"]
         aml_status == "Clear" -> ["badge-success", "Pass"]
         aml_status == "Pending" -> ["badge-warning", "Deviation"]
         true -> ["badge-warning", "Deviation"]
       end,
       "AML screening must be Clear; Flagged = stage hold + compliance queue",
       "COMPLIANCE_AML"
     ]]

compliance_checks =
  compliance_checks ++
    [[
       "Internal Exposure",
       if(internal_exposure_check not in [nil, "", "-"], do: internal_exposure_check, else: "Not Checked"),
       cond do
         internal_exposure_check == "Exceeds Limit" -> ["badge-error", "Fail"]
         internal_exposure_check == "Within Limit" -> ["badge-success", "Pass"]
         true -> ["badge-warning", "Deviation"]
       end,
       "Internal exposure must be within limits",
       "COMPLIANCE_EXPOSURE"
     ]]

info =
  if Enum.any?(compliance_checks, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "COMPLIANCE CHECKS", :failed),
    else: check(info, "COMPLIANCE CHECKS", :passed)

info = summary(info, "COMPLIANCE CHECKS", :table, [summary_title | compliance_checks])

# =============================================================================
# BRE RULE 4: MMT / MARGIN CALL TRIGGER
# Policy: If current LTV > 75% → trigger margin call; cure period 7 days
# =============================================================================

mmt_ltv_threshold = if policy_max_ltv_pct > 0, do: policy_max_ltv_pct, else: 75.0
mmt_cure_days = if policy_margin_grace_days > 0, do: policy_margin_grace_days, else: 7

current_ltv_mmt =
  if mtm_value > 0 and effective_outstanding > 0,
    do: (effective_outstanding * 1.0 / mtm_value) * 100,
    else: 0.0

mmt_checks = []

mmt_checks =
  mmt_checks ++
    [[
       "MTM Value Captured",
       if(mtm_value > 0, do: format_amount.(mtm_value), else: "Missing"),
       if(mtm_value > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Current collateral value at market price",
       "MMT_VALUE"
     ]]

mmt_checks =
  mmt_checks ++
    [[
       "Outstanding Amount",
       if(effective_outstanding > 0, do: format_amount.(effective_outstanding), else: "Missing"),
       if(effective_outstanding > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
       "Current loan outstanding",
       "MMT_OUTSTANDING"
     ]]

mmt_checks =
  mmt_checks ++
    [[
       "Current LTV (MTM)",
       if(current_ltv_mmt > 0, do: "#{Float.round(current_ltv_mmt, 2)}%", else: "N/A"),
       cond do
         current_ltv_mmt == 0 -> ["badge-warning", "Deviation"]
         current_ltv_mmt > mmt_ltv_threshold -> ["badge-error", "Fail"]
         current_ltv_mmt > mmt_ltv_threshold - 2 -> ["badge-warning", "Deviation"]
         true -> ["badge-success", "Pass"]
       end,
       "LTV > #{mmt_ltv_threshold}% triggers margin call. Early warning at #{mmt_ltv_threshold - 2}%.",
       "MMT_LTV_BREACH"
     ]]

mmt_checks =
  mmt_checks ++
    [[
       "Margin Call Trigger",
       if(current_ltv_mmt > mmt_ltv_threshold, do: "TRIGGERED — LTV #{Float.round(current_ltv_mmt, 2)}% > #{mmt_ltv_threshold}%", else: "Not triggered"),
       if(current_ltv_mmt > mmt_ltv_threshold, do: ["badge-error", "Fail"], else: ["badge-success", "Pass"]),
       "Cure period: #{mmt_cure_days} days. Customer must repay or pledge more gold.",
       "MMT_TRIGGER"
     ]]

info =
  if Enum.any?(mmt_checks, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "MMT / MARGIN CALL", :failed),
    else: check(info, "MMT / MARGIN CALL", :passed)

info = summary(info, "MMT / MARGIN CALL", :table, [summary_title | mmt_checks])

# =============================================================================
# BRE RULE 5: NPA / DPD CLASSIFICATION
# Policy: DPD > 90 = NPA
# =============================================================================

npa_threshold = 90

npa_checks = []

npa_checks =
  npa_checks ++
    [[
       "Days Past Due (DPD)",
       dpd,
       cond do
         dpd == 0 -> ["badge-success", "Pass"]
         dpd > 0 and dpd <= 30 -> ["badge-info", "SMA-0"]
         dpd > 30 and dpd <= 60 -> ["badge-warning", "SMA-1"]
         dpd > 60 and dpd <= 90 -> ["badge-warning", "SMA-2"]
         dpd > 90 -> ["badge-error", "NPA"]
         true -> ["badge-success", "Pass"]
       end,
       "DPD > #{npa_threshold} → NPA classification",
       "DPD_CLASSIFICATION"
     ]]

npa_checks =
  npa_checks ++
    [[
       "Delinquency Bucket",
       cond do
         dpd == 0 -> "Current"
         dpd > 0 and dpd <= 30 -> "SMA-0"
         dpd > 30 and dpd <= 60 -> "SMA-1"
         dpd > 60 and dpd <= 90 -> "SMA-2"
         dpd > 90 -> "NPA"
         true -> "Current"
       end,
       if(dpd > npa_threshold, do: ["badge-error", "Fail"], else: ["badge-success", "Pass"]),
       "Auto-classify delinquency bucket based on DPD",
       "DPD_BUCKET"
     ]]

npa_checks =
  npa_checks ++
    [[
       "NPA Action Required",
       if(dpd > npa_threshold, do: "Mark NPA + start legal workflow", else: "No action"),
       if(dpd > npa_threshold, do: ["badge-error", "Fail"], else: ["badge-success", "Pass"]),
       "NPA triggers legal workflow, recall notice, and collections escalation",
       "NPA_ACTION"
     ]]

info =
  if Enum.any?(npa_checks, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "NPA / DPD CLASSIFICATION", :failed),
    else: check(info, "NPA / DPD CLASSIFICATION", :passed)

info = summary(info, "NPA / DPD CLASSIFICATION", :table, [summary_title | npa_checks])

# =============================================================================
# BRE RULE 6: AUCTION TRIGGER
# Policy: Auction eligible if DPD >= 90 AND notice served AND cure expired
# =============================================================================

auction_notice_cure_days = 14

auction_trigger_checks = []

auction_eligible =
  dpd >= (if policy_auction_trigger_days > 0, do: policy_auction_trigger_days, else: 90)

auction_trigger_checks =
  auction_trigger_checks ++
    [[
       "DPD >= Auction Threshold",
       if(auction_eligible, do: "Yes (DPD: #{dpd})", else: "No (DPD: #{dpd})"),
       if(auction_eligible, do: ["badge-warning", "Deviation"], else: ["badge-success", "Pass"]),
       "DPD must exceed policy threshold (#{if policy_auction_trigger_days > 0, do: policy_auction_trigger_days, else: 90} days)",
       "AUCTION_DPD"
     ]]

auction_trigger_checks =
  auction_trigger_checks ++
    [[
       "Legal Notice Served",
       if(notice_issued, do: "Yes", else: "No"),
       if(auction_eligible and not notice_issued, do: ["badge-error", "Fail"], else: ["badge-success", "Pass"]),
       "Notice must be served before auction can proceed",
       "AUCTION_NOTICE"
     ]]

auction_trigger_checks =
  auction_trigger_checks ++
    [[
       "Auction Notice Date",
       if(auction_notice_date not in [nil, "", "-"], do: auction_notice_date, else: "Not issued"),
       if(auction_eligible and auction_notice_date in [nil, "", "-"],
         do: ["badge-error", "Fail"],
         else: ["badge-success", "Pass"]
       ),
       "#{auction_notice_cure_days}-day notice required before auction",
       "AUCTION_NOTICE_DATE"
     ]]

auction_trigger_checks =
  auction_trigger_checks ++
    [[
       "Cure Deadline",
       if(auction_cure_deadline not in [nil, "", "-"], do: auction_cure_deadline, else: "Not set"),
       if(auction_eligible and auction_cure_deadline in [nil, "", "-"],
         do: ["badge-warning", "Deviation"],
         else: ["badge-success", "Pass"]
       ),
       "Cure deadline = notice date + #{auction_notice_cure_days} days",
       "AUCTION_CURE"
     ]]

auction_trigger_checks =
  auction_trigger_checks ++
    [[
       "Auction Readiness",
       if(auction_eligible and notice_issued and auction_notice_date not in [nil, "", "-"],
         do: "Ready for auction (subject to cure expiry + maker-checker approval)",
         else: "Not ready"
       ),
       if(auction_eligible and notice_issued, do: ["badge-warning", "Deviation"], else: ["badge-success", "Pass"]),
       "All prerequisites must be met before auction initiation",
       "AUCTION_READINESS"
     ]]

info =
  if Enum.any?(auction_trigger_checks, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "AUCTION TRIGGER", :failed),
    else: check(info, "AUCTION TRIGGER", :passed)

info = summary(info, "AUCTION TRIGGER", :table, [summary_title | auction_trigger_checks])

# =============================================================================
# BRE RULE 7: RENEWAL ELIGIBILITY
# Policy: Interest cleared + LTV headroom + fresh appraisal <= 7 days + no open margin call
# =============================================================================

renewal_appraisal_max_days = 7

renewal_checks = []

renewal_checks =
  renewal_checks ++
    [[
       "Interest Cleared",
       if(accrued_interest_paid or accrued_interest == 0, do: "Yes", else: "No (₹#{format_amount.(accrued_interest)} outstanding)"),
       if(accrued_interest_paid or accrued_interest == 0,
         do: ["badge-success", "Pass"],
         else: ["badge-error", "Fail"]
       ),
       "Accrued interest must be fully cleared before renewal",
       "RENEWAL_INTEREST"
     ]]

renewal_checks =
  renewal_checks ++
    [[
       "LTV Headroom",
       if(total_gold_value > 0, do: "Current LTV: #{Float.round(ltv_base, 2)}% / Max: #{max_ltv_limit}%", else: "No valuation"),
       cond do
         total_gold_value == 0 -> ["badge-warning", "Deviation"]
         ltv_base > max_ltv_limit -> ["badge-error", "Fail"]
         true -> ["badge-success", "Pass"]
       end,
       "Post-renewal LTV must remain within policy max",
       "RENEWAL_LTV"
     ]]

reval_age_days =
  case reval_date do
    nil -> 999
    "" -> 999
    "-" -> 999
    x ->
      case x do
        %Date{} = d -> Date.diff(Date.utc_today(), d)
        s when is_binary(s) ->
          case Date.from_iso8601(s) do
            {:ok, d} -> Date.diff(Date.utc_today(), d)
            _ -> 999
          end
        _ -> 999
      end
  end

renewal_checks =
  renewal_checks ++
    [[
       "Fresh Appraisal",
       if(reval_age_days <= renewal_appraisal_max_days, do: "#{reval_age_days} days old", else: "Stale (#{reval_age_days} days) or missing"),
       if(reval_age_days <= renewal_appraisal_max_days,
         do: ["badge-success", "Pass"],
         else: ["badge-error", "Fail"]
       ),
       "Appraisal must be less than or equal to #{renewal_appraisal_max_days} days old at renewal time",
       "RENEWAL_APPRAISAL"
     ]]

renewal_checks =
  renewal_checks ++
    [[
       "No Open Margin Call",
       if(margin_call_status in [nil, "", "-", "Closed"], do: "Clear", else: "Open margin call: #{margin_call_status}"),
       if(margin_call_status in [nil, "", "-", "Closed"],
         do: ["badge-success", "Pass"],
         else: ["badge-error", "Fail"]
       ),
       "Open margin calls must be resolved before renewal",
       "RENEWAL_MARGIN"
     ]]

info =
  if Enum.any?(renewal_checks, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
    do: check(info, "RENEWAL ELIGIBILITY", :failed),
    else: check(info, "RENEWAL ELIGIBILITY", :passed)

info = summary(info, "RENEWAL ELIGIBILITY", :table, [summary_title | renewal_checks])

# =============================================================================
# BRE RULE (BULLET): EFFECTIVE LTV ON TOTAL DUE
# Policy: For bullet loans, LTV computed on total due (principal + projected interest)
# =============================================================================

bullet_checks = []

total_due_at_maturity =
  if repayment_type == "BULLET" and loan_amount > 0 and interest_rate > 0 and tenor_days > 0,
    do: loan_amount + (loan_amount * interest_rate / 100 * tenor_days / 365),
    else: 0.0

effective_ltv_bullet =
  if repayment_type == "BULLET" and total_gold_value > 0 and total_due_at_maturity > 0,
    do: (total_due_at_maturity * 1.0 / total_gold_value) * 100,
    else: 0.0

bullet_checks =
  bullet_checks ++
    [[
       "Bullet — Total Due at Maturity",
       if(repayment_type == "BULLET", do: format_amount.(total_due_at_maturity), else: "Not Bullet"),
       if(repayment_type != "BULLET", do: ["badge-info", "N/A"], else: if(total_due_at_maturity > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"])),
       "Total due = Principal + Projected Interest (P × R × T / 365)",
       "BULLET_TOTAL_DUE"
     ]]

bullet_checks =
  bullet_checks ++
    [[
       "Bullet — Effective LTV on Total Due",
       if(repayment_type == "BULLET" and effective_ltv_bullet > 0, do: "#{Float.round(effective_ltv_bullet, 2)}%", else: "N/A"),
       cond do
         repayment_type != "BULLET" -> ["badge-info", "N/A"]
         effective_ltv_bullet > max_ltv_limit and max_ltv_limit > 0 -> ["badge-error", "Fail"]
         effective_ltv_bullet > 0 -> ["badge-success", "Pass"]
         true -> ["badge-warning", "Deviation"]
       end,
       "Effective LTV = Total Due / Collateral Value; must be less than or equal to #{max_ltv_limit}%",
       "BULLET_LTV"
     ]]

info =
  if repayment_type == "BULLET" do
    if Enum.any?(bullet_checks, fn row -> row_status.(row) == ["badge-error", "Fail"] end),
      do: check(info, "BULLET MATURITY LTV", :failed),
      else: check(info, "BULLET MATURITY LTV", :passed)
  else
    info
  end

info = summary(info, "BULLET MATURITY LTV", :table, [summary_title | bullet_checks])

# =============================================================================
# UPDATED BRE OVERVIEW (with all new sections)
# =============================================================================

full_bre_overview = [
  ["Policy & Rate Inputs", section_status.(policy_and_rates), "HO rate/policy inputs"],
  ["Gold Valuation Inputs", section_status.(gold_valuation), "Weights/value capture"],
  ["Impurity & LTV Checks", section_status.(impurity_and_ltv), "LTV/impurity checks"],
  ["Scheme & Tenor Checks", section_status.(scheme_checks), "Scheme/tenor checks"],
  ["KYC Validity", section_status.(kyc_checks), "KYC valid till check"],
  ["Customer & Approval", section_status.(customer_approval), "Approval fields check"],
  ["PSL Eligibility", section_status.(psl_checks), "PSL classification"],
  ["Age Eligibility", section_status.(age_checks), "Min 18 / Max 70 at maturity"],
  ["Bureau Mandatory", section_status.(bureau_mandatory_checks), "Bureau pull threshold"],
  ["Compliance Checks", section_status.(compliance_checks), "Neg list + AML + exposure"],
  ["MMT / Margin Call", section_status.(mmt_checks), "LTV breach + margin trigger"],
  ["NPA / DPD", section_status.(npa_checks), "Delinquency classification"],
  ["Auction Trigger", section_status.(auction_trigger_checks), "Auction prerequisites"],
  ["Renewal Eligibility", section_status.(renewal_checks), "Renewal preconditions"],
  ["Bullet Maturity LTV", section_status.(bullet_checks), "Effective LTV on total due"]
]

info = summary(info, "FULL BRE OVERVIEW", :table, [["Section", "Status", "Notes"] | full_bre_overview])
