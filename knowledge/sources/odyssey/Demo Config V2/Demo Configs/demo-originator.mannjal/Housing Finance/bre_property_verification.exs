# Property Verification BRE (Housing Finance)

return_amount = fn x ->
  case x do
    nil -> 0
    %{amount: val} when is_number(val) -> val / 100
    %{amount: val} when is_nil(val) -> 0
    n when is_number(n) -> n
    _ -> 0
  end
end

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"]

property_info = List.first(Map.get(info.application || %{}, :property_info, []) || []) || %{}
property_udf = Map.get(property_info, :udfd, %{}) || %{}
loan_requirement = Map.get(info.application || %{}, :loan_requirement, %{}) || %{}
loan_amount = Map.get(loan_requirement, :applied_loan_amount, %{amount: 0}) |> return_amount.()

fetch_udf = fn key ->
  Map.get(property_udf, key) || Map.get(property_udf, to_string(key))
end

to_bool = fn v ->
  cond do
    v in [true, "true", "True", "YES", "Yes", "yes", 1, "1"] -> true
    true -> false
  end
end

to_num = fn v ->
  cond do
    is_nil(v) -> 0.0
    is_number(v) -> v * 1.0
    is_map(v) and Map.has_key?(v, :amount) -> return_amount.(v) * 1.0
    is_binary(v) ->
      cleaned = v |> String.replace(~r/[^0-9.\-]/, "")
      case Float.parse(cleaned) do
        {n, _} -> n
        :error -> 0.0
      end
    true -> 0.0
  end
end

status = fn ok -> if ok, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"] end

add_rule = fn rows, name, ok, result, action, policy ->
  rows ++ [[name, result, status.(ok), action, policy]]
end

property_eligibility_rows = []
technical_appraisal_rows = []
valuation_rows = []
deviation_rows = []
disbursment_rows = []
compliance_rows = []

# 1. Property Type Eligibility
property_type = Map.get(property_info, :property_type, "")
res_plot_eligible = to_bool.(fetch_udf.("Residential Plot Eligible"))
r1_ok = property_type == "Residential" or res_plot_eligible
property_eligibility_rows = add_rule.(property_eligibility_rows, "Property Type Eligibility", r1_ok,
  if(r1_ok, do: "Eligible property type", else: "Ineligible property type"),
  if(r1_ok, do: "None", else: "Only residential house/apartment/eligible residential plot allowed"),
  "Property Eligibility Rules")

# 2. Land Use Approval
land_use = fetch_udf.("Land Use Type")
a1 = to_bool.(fetch_udf.("NA Order Available"))
a2 = to_bool.(fetch_udf.("Municipal Approval Available"))
a3 = to_bool.(fetch_udf.("Sanctioned Plan Available"))
r2_ok = land_use in ["Residential", "Converted Residential"] and (a1 or a2 or a3)
property_eligibility_rows = add_rule.(property_eligibility_rows, "Land Use Approval", r2_ok,
  if(r2_ok, do: "Land use approvals valid", else: "Land use approvals missing/invalid"),
  if(r2_ok, do: "None", else: "Provide NA order/municipal approval/sanctioned plan"),
  "Property Eligibility Rules")

# 3. Negative Location Check
neg_flags = [
  to_bool.(fetch_udf.("Is Flood Prone")),
  to_bool.(fetch_udf.("Is Disputed Property")),
  to_bool.(fetch_udf.("Is Encroached Property")),
  to_bool.(fetch_udf.("Is Legally Restricted Zone"))
]
r3_ok = Enum.all?(neg_flags, &(&1 == false))
property_eligibility_rows = add_rule.(property_eligibility_rows, "Negative Location Check", r3_ok,
  if(r3_ok, do: "No negative location risks", else: "Negative location risk identified"),
  if(r3_ok, do: "None", else: "Property in restricted/flood/disputed/encroached zone"),
  "Property Eligibility Rules")

# 4. Access Road Requirement
access = Map.get(property_info, :property_access, false) || to_bool.(fetch_udf.("Has Motorable Road Access"))
r4_ok = access == true
property_eligibility_rows = add_rule.(property_eligibility_rows, "Access Road Requirement", r4_ok,
  if(r4_ok, do: "Motorable access available", else: "Access road not available"),
  if(r4_ok, do: "None", else: "Property must have proper motorable access"),
  "Property Eligibility Rules")

# 5. Marketability Check
marketability = fetch_udf.("Marketability Rating")
resale = fetch_udf.("Resale Demand Rating")
r5_ok = marketability in ["High", "Medium"] and resale in ["High", "Medium"]
property_eligibility_rows = add_rule.(property_eligibility_rows, "Marketability Check", r5_ok,
  if(r5_ok, do: "Marketability acceptable", else: "Marketability weak"),
  if(r5_ok, do: "None", else: "Low resale demand / weak locality marketability"),
  "Property Eligibility Rules")

# 6. Property Identification Match
addr_match = to_bool.(fetch_udf.("Site Address Matches Legal Docs"))
boundary_match = fetch_udf.("Boundary Match Status")
loc_match = to_bool.(fetch_udf.("Location Match Status"))
r6_ok = addr_match and boundary_match == "Match" and loc_match
technical_appraisal_rows = add_rule.(technical_appraisal_rows, "Property Identification Match", r6_ok,
  if(r6_ok, do: "Physical and legal identification matched", else: "Identification mismatch"),
  if(r6_ok, do: "None", else: "Address/boundary/location mismatch to be resolved"),
  "Technical Appraisal Rules")

# 7. Structural Soundness
struct_sound = fetch_udf.("Structural Soundness Status")
r7_ok = struct_sound == "Sound"
technical_appraisal_rows = add_rule.(technical_appraisal_rows, "Structural Soundness", r7_ok,
  if(r7_ok, do: "Structure technically sound", else: "Structure unsafe/defective"),
  if(r7_ok, do: "None", else: "Technical remediation or reject"),
  "Technical Appraisal Rules")

# 8. Construction Stage Verification
reported_progress = to_num.(Map.get(property_info, :construction_progress, 0))
verified_progress = to_num.(fetch_udf.("Verified Construction Progress"))
r8_ok = abs(reported_progress - verified_progress) <= 10
technical_appraisal_rows = add_rule.(technical_appraisal_rows, "Construction Stage Verification", r8_ok,
  if(r8_ok, do: "Reported stage aligns with inspection", else: "Reported stage mismatch"),
  if(r8_ok, do: "None", else: "Re-verify site stage and update records"),
  "Technical Appraisal Rules")

# 9. Approved Plan Compliance
plan_status = fetch_udf.("Approved Plan Compliance Status")
r9_ok = plan_status == "Compliant"
technical_appraisal_rows = add_rule.(technical_appraisal_rows, "Approved Plan Compliance", r9_ok,
  if(r9_ok, do: "Construction complies with approved plan", else: "Plan compliance issue"),
  if(r9_ok, do: "None", else: "Resolve plan deviation before approval"),
  "Technical Appraisal Rules")

# 10. Market Value Determination
mv1 = to_num.(fetch_udf.("Market Value 1"))
rv1 = to_num.(fetch_udf.("Realizable Value 1"))
r10_ok = mv1 > 0 and rv1 > 0
valuation_rows = add_rule.(valuation_rows, "Market Value Determination", r10_ok,
  if(r10_ok, do: "Market and realizable values captured", else: "Valuation incomplete"),
  if(r10_ok, do: "None", else: "Capture both market and realizable values"),
  "Valuation Rules")

# 11. Conservative Valuation Principle
txn_value = to_num.(fetch_udf.("Transaction Value"))
eligibility_candidates = Enum.filter([mv1, txn_value], &(&1 > 0))
eligibility_value = Enum.min(eligibility_candidates, fn -> 0 end)
r11_ok = eligibility_value > 0 and loan_amount <= eligibility_value
valuation_rows = add_rule.(valuation_rows, "Conservative Valuation Principle", r11_ok,
  if(r11_ok, do: "Loan within lower of market/transaction value", else: "Loan exceeds conservative value"),
  if(r11_ok, do: "None", else: "Restrict loan to lower of market and transaction value"),
  "Valuation Rules")

# 12. Second Valuation Trigger
threshold = to_num.(fetch_udf.("Second Valuation Threshold"))
threshold = if threshold > 0, do: threshold, else: 1_500_000.0
second_required = to_bool.(fetch_udf.("Second Valuation Required"))
r12_ok = if loan_amount > threshold, do: second_required, else: true
valuation_rows = add_rule.(valuation_rows, "Second Valuation Trigger", r12_ok,
  if(r12_ok, do: "Second valuation trigger handled", else: "Second valuation required but not triggered"),
  if(r12_ok, do: "None", else: "Trigger second valuation for high loan amount"),
  "Valuation Rules")

# 13. Dual Valuation Finalization
mv2 = to_num.(fetch_udf.("Market Value 2"))
final_val = to_num.(fetch_udf.("Final Valuation Considered"))
expected_final = if mv1 > 0 and mv2 > 0, do: min(mv1, mv2), else: 0
r13_ok = if second_required and expected_final > 0, do: abs(final_val - expected_final) <= 1, else: true
valuation_rows = add_rule.(valuation_rows, "Dual Valuation Finalization", r13_ok,
  if(r13_ok, do: "Final valuation aligned", else: "Final valuation not set to lower of dual valuations"),
  if(r13_ok, do: "None", else: "Use lower of both valuation reports"),
  "Valuation Rules")

# 14. Technical Deviation Classification
dev_severity = fetch_udf.("Technical Deviation Severity") || "None"
dev_approved = to_bool.(fetch_udf.("Technical Deviation Approved"))
r14_ok = cond do
  dev_severity == "Major" -> false
  dev_severity == "Minor" -> dev_approved
  true -> true
end
deviation_rows = add_rule.(deviation_rows, "Technical Deviation Classification", r14_ok,
  if(r14_ok, do: "Deviation treatment compliant", else: "Deviation classification breach"),
  if(r14_ok, do: "None", else: "Minor deviation needs approval; major deviation reject"),
  "Deviation Handling")

# 15-20 Disbursement rule set
disb_type = fetch_udf.("Disbursement Type") || ""
builder_stage = fetch_udf.("Builder Demand Stage")
milestone_verified = to_bool.(fetch_udf.("Construction Milestone Verified"))
next_tranche_allowed = to_bool.(fetch_udf.("Next Tranche Allowed"))

plot_purchase_date = fetch_udf.("Plot Purchase Date")
construction_start_date = fetch_udf.("Construction Start Date")
construction_start_deadline = fetch_udf.("Construction Start Deadline")

margin_required = to_num.(fetch_udf.("Borrower Margin Required"))
margin_received = to_num.(fetch_udf.("Borrower Margin Received"))
margin_verified = to_bool.(fetch_udf.("Borrower Margin Verified"))

legal_clear = Map.get(property_info, :legal_status) == "Clear"
tech_clear = Map.get(property_info, :technical_status) == "Clear"
verify_positive = Map.get(property_info, :verification_status) == "Positive"

r15_ok = if disb_type == "Ready Property", do: legal_clear and tech_clear and verify_positive, else: true
disbursment_rows = add_rule.(disbursment_rows, "Ready Property Disbursement", r15_ok,
  if(r15_ok, do: "Ready property disbursement condition met", else: "Ready property clearance missing"),
  if(r15_ok, do: "None", else: "Require legal + technical + verification clearances"),
  "Disbursement Rules")

r16_ok = if disb_type == "Builder Under-Construction", do: milestone_verified and is_binary(builder_stage) and String.trim(builder_stage) != "", else: true
disbursment_rows = add_rule.(disbursment_rows, "Builder Under-Construction Disbursement", r16_ok,
  if(r16_ok, do: "Builder UC conditions met", else: "Builder demand stage/milestone missing"),
  if(r16_ok, do: "None", else: "Capture builder demand stage and verify milestone"),
  "Disbursement Rules")

r17_ok = if disb_type == "Self Construction", do: milestone_verified, else: true
disbursment_rows = add_rule.(disbursment_rows, "Self Construction Disbursement", r17_ok,
  if(r17_ok, do: "Self construction milestone verified", else: "Self construction milestone not verified"),
  if(r17_ok, do: "None", else: "Disburse only against verified milestones"),
  "Disbursement Rules")

timeline_ok =
  if disb_type == "Plot + Construction" do
    is_struct(construction_start_date, Date) and is_struct(construction_start_deadline, Date) and
      Date.compare(construction_start_date, construction_start_deadline) != :gt
  else
    true
  end

disbursment_rows = add_rule.(disbursment_rows, "Plot + Construction Condition", timeline_ok,
  if(timeline_ok, do: "Construction timeline condition met", else: "Construction start timeline breached"),
  if(timeline_ok, do: "None", else: "Start construction within policy timeline"),
  "Disbursement Rules")

r19_ok = margin_verified and margin_received >= margin_required and margin_required > 0
disbursment_rows = add_rule.(disbursment_rows, "Borrower Contribution Requirement", r19_ok,
  if(r19_ok, do: "Borrower margin fulfilled", else: "Borrower margin pending/insufficient"),
  if(r19_ok, do: "None", else: "Collect and verify margin before disbursement"),
  "Disbursement Rules")

r20_ok = not (next_tranche_allowed and not milestone_verified)
disbursment_rows = add_rule.(disbursment_rows, "Construction Progress Monitoring", r20_ok,
  if(r20_ok, do: "Tranche control aligned with progress", else: "Next tranche allowed without milestone verification"),
  if(r20_ok, do: "None", else: "Allow next tranche only after technical stage confirmation"),
  "Disbursement Rules")

# 21. End Use Verification
end_use_verified = to_bool.(fetch_udf.("End Use Verified"))
housing_end_uses = [
  "Construction of Residential Property",
  "Renovation / Extension of Residence"
]
r21_ok = end_use_verified or Map.get(loan_requirement, :end_use, "") in housing_end_uses
compliance_rows = add_rule.(compliance_rows, "End Use Verification", r21_ok,
  if(r21_ok, do: "End-use verified for sanctioned purpose", else: "End-use verification failed"),
  if(r21_ok, do: "None", else: "Validate utilization strictly for sanctioned property purpose"),
  "Compliance Rules")

# 22. Property Documentation Verification
prop_docs_complete = to_bool.(fetch_udf.("Property Documents Complete"))
legal_docs_verified = to_bool.(fetch_udf.("Legal Docs Verified"))
technical_docs_verified = to_bool.(fetch_udf.("Technical Docs Verified"))
pre_disb_docs_verified = to_bool.(fetch_udf.("Pre-Disbursement Docs Verified"))
title_doc_present = (Map.get(property_info, :legal_ownership_title_document) || "") != ""
r22_ok = prop_docs_complete and legal_docs_verified and technical_docs_verified and pre_disb_docs_verified and title_doc_present
compliance_rows = add_rule.(compliance_rows, "Property Documentation Verification", r22_ok,
  if(r22_ok, do: "Documentation complete and verified", else: "Documentation incomplete"),
  if(r22_ok, do: "None", else: "Complete and verify all legal/technical/disbursement docs"),
  "Compliance Rules")

# Grouped summaries (as requested)
info = summary(info, "Property Eligibility Rules", :table, [summary_title | property_eligibility_rows])
info = summary(info, "Technical Appraisal Rules", :table, [summary_title | technical_appraisal_rows])
info = summary(info, "Valuation Rules", :table, [summary_title | valuation_rows])
info = summary(info, "Deviation Handling", :table, [summary_title | deviation_rows])
info = summary(info, "Disbursement Rules", :table, [summary_title | disbursment_rows])
info = summary(info, "Compliance Rules", :table, [summary_title | compliance_rows])

all_rows = property_eligibility_rows ++ technical_appraisal_rows ++ valuation_rows ++ deviation_rows ++ disbursment_rows ++ compliance_rows
overall_failed = Enum.any?(all_rows, fn [_, _, st, _, _] -> st == ["badge-warning", "Deviation"] end)
info = if overall_failed, do: check(info, "PROPERTY VERIFICATION - OVERALL", :failed), else: check(info, "PROPERTY VERIFICATION - OVERALL", :passed)

# --- LTV ASSESSMENT (kept in property BRE) ---
sp_ltv_assessment = []
property_valuation =
  to_num.(Map.get(property_info, :final_collateral_value)) +
  to_num.(Map.get(property_info, :cost_of_land)) +
  to_num.(Map.get(property_info, :cost_of_construction)) +
  to_num.(Map.get(property_info, :cost_of_interiors_and_improvements))

ltv_percentage = if property_valuation > 0, do: (loan_amount / property_valuation) * 100, else: 0.0
max_ltv = case Map.get(property_info, :property_type) do
  "Residential" -> 60.0
  "Commercial" -> 55.0
  "Mixed Use" -> 50.0
  _ -> 50.0
end
ltv_ok = property_valuation > 0 and ltv_percentage <= max_ltv
sp_ltv_assessment = sp_ltv_assessment ++ [[
  "Loan to Value (LTV) Validation",
  if(ltv_ok, do: "LTV #{Float.round(ltv_percentage, 2)}% within #{max_ltv}%", else: "LTV #{Float.round(ltv_percentage, 2)}% exceeds #{max_ltv}% or valuation missing"),
  if(ltv_ok, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
  if(ltv_ok, do: "None", else: "Reduce loan / revise valuation"),
  "LTV Norms Section"
]]

info = summary(info, "LTV Assessment", :table, [summary_title | sp_ltv_assessment])
overall_ltv_failed? = Enum.any?(sp_ltv_assessment, fn [_, _, st, _, _] -> st == ["badge-warning", "Deviation"] end)
info = if overall_ltv_failed?, do: check(info, "LTV ASSESSMENT - OVERALL", :failed), else: check(info, "LTV ASSESSMENT - OVERALL", :passed)

info
