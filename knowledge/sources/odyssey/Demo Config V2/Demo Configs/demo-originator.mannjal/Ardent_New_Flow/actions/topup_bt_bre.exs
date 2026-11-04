# ACPL UBL — Top-up / Balance Transfer BRE
# Runs after the Sanction-stage Top-up / BT capture action.

application = info.application || %{}
loan_requirement = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") || %{}
loan_udfd = Map.get(loan_requirement, :udfd) || Map.get(loan_requirement, "udfd") || %{}

get = fn map, atom_key, string_key -> Map.get(map, atom_key) || Map.get(map, string_key) end
number = fn value ->
  cond do
    is_number(value) -> value * 1.0
    is_binary(value) ->
      case Float.parse(String.trim(value)) do
        {n, ""} -> n
        _ -> nil
      end
    true -> nil
  end
end

facility_type = get.(loan_udfd, "Facility Type", "Facility Type")
assessment_program = get.(loan_udfd, "Assessment Program*", "Assessment Program*")
existing_exposure = number.(get.(loan_udfd, "Existing ACPL / Group Exposure (₹)", "Existing ACPL / Group Exposure (₹)"))
mob = number.(get.(loan_udfd, "Top-up / BT MOB", "Top-up / BT MOB"))
remaining_tenure = number.(get.(loan_udfd, "Top-up / BT Remaining Tenure (Months)", "Top-up / BT Remaining Tenure (Months)"))
emi_bounces = number.(get.(loan_udfd, "Top-up / BT EMI Bounces", "Top-up / BT EMI Bounces"))
new_live_loans = number.(get.(loan_udfd, "Top-up / BT New Live Loans (Last 6 Months)", "Top-up / BT New Live Loans (Last 6 Months)"))
treatment = get.(loan_udfd, "Top-up / BT Treatment", "Top-up / BT Treatment")

badge = fn
  :pass -> ["badge-success", "PASS"]
  :fail -> ["badge-error", "FAIL"]
  :gap -> ["badge-warning", "GAP"]
end

row = fn name, result, status, action -> [name, result, badge.(status), action, "ACPL UBL Top-up / BT Policy"] end

rows =
  if facility_type == "Fresh" do
    [row.("Top-up / Balance Transfer Eligibility", "Fresh facility", :pass, "Not applicable")]
  else
    missing =
      []
      |> then(fn acc -> if is_nil(existing_exposure), do: ["Existing ACPL / Group Exposure (₹)" | acc], else: acc end)
      |> then(fn acc -> if treatment not in ["Net-off", "Parallel"], do: ["Top-up / BT Treatment" | acc], else: acc end)
      |> then(fn acc -> if assessment_program == "DST" and is_nil(remaining_tenure), do: ["Top-up / BT Remaining Tenure (Months)" | acc], else: acc end)
      |> then(fn acc -> if assessment_program == "DST" and is_nil(new_live_loans), do: ["Top-up / BT New Live Loans (Last 6 Months)" | acc], else: acc end)
      |> then(fn acc -> if assessment_program != "DST" and is_nil(mob), do: ["Top-up / BT MOB" | acc], else: acc end)
      |> then(fn acc -> if is_nil(emi_bounces), do: ["Top-up / BT EMI Bounces" | acc], else: acc end)
      |> Enum.reverse()

    cond do
      facility_type not in ["Top-up", "Balance Transfer"] ->
        [row.("Top-up / Balance Transfer Eligibility", "Facility Type is missing or invalid", :gap, "Complete Facility Type")]

      missing != [] ->
        [row.("Top-up / Balance Transfer Eligibility", Enum.join(missing, ", "), :gap, "Complete the missing sanction-stage fields")]

      existing_exposure <= 0 ->
        [row.("Top-up / Balance Transfer Eligibility", "Existing exposure must be greater than zero", :fail, "Top-up / BT requires an existing ACPL exposure")]

      assessment_program != "DST" and mob < 9 ->
        [row.("Top-up / Balance Transfer Eligibility", "MOB #{mob}", :fail, "Retail top-up / BT requires at least 9 months on book")]

      emi_bounces > 0 ->
        [row.("Top-up / Balance Transfer Eligibility", "#{emi_bounces} EMI bounce(s)", :fail, "Top-up / BT requires no EMI bounce")]

      assessment_program == "DST" and remaining_tenure < 3 ->
        [row.("Top-up / Balance Transfer Eligibility", "Remaining tenure #{remaining_tenure} month(s)", :fail, "DST top-up / BT requires at least 3 months remaining tenure")]

      assessment_program == "DST" and new_live_loans > 0 ->
        [row.("Top-up / Balance Transfer Eligibility", "#{new_live_loans} new live loan(s)", :fail, "DST top-up / BT permits no new live loan in the last 6 months")]

      true ->
        [row.("Top-up / Balance Transfer Eligibility", "#{facility_type}; #{treatment} treatment", :pass, "Eligible for the captured Top-up / BT policy inputs")]
    end
  end

info = summary(info, "TOP-UP / BALANCE TRANSFER BRE", :table, [["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"] | rows])
info
