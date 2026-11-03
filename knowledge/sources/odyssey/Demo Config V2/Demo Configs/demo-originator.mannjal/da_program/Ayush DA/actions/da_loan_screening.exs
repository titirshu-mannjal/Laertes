get = fn map, key -> Map.get(map, key, Map.get(map, Atom.to_string(key))) end
application = get.(info, :application) || %{}
udfd = get.(application, :udfd) || %{}
loan_requirement = get.(application, :loan_requirement) || %{}
number = fn
  %Decimal{} = value -> Decimal.to_float(value)
  value when is_number(value) -> value
  value when is_binary(value) ->
    case Integer.parse(value) do
      {integer, ""} -> integer
      _ ->
        case Float.parse(value) do
          {float, ""} -> float
          _ -> nil
        end
    end
  _ -> nil
end
date = fn
  %Date{} = value -> value
  value when is_binary(value) ->
    case Date.from_iso8601(value) do
      {:ok, parsed} -> parsed
      _ -> nil
    end
  _ -> nil
end
format_number = fn
  value when is_integer(value) -> Integer.to_string(value)
  value when is_float(value) and value == trunc(value) -> Integer.to_string(trunc(value))
  value -> to_string(value)
end
full_months = fn start_date, end_date ->
  (end_date.year - start_date.year) * 12 + (end_date.month - start_date.month) - if(end_date.day < start_date.day, do: 1, else: 0)
end
missing = fn value -> value in [nil, "", []] end
rule = fn code, value, passes?, failure_reason ->
  cond do
    missing.(value) -> {:warning, "#{code} input missing"}
    passes?.(value) -> {:passed, nil}
    true -> {:failed, failure_reason.(value)}
  end
end

udf_value = fn key -> get.(udfd, key) end
cutoff = date.(udf_value.(:pool_cutoff_date))
current_dpd = number.(udf_value.(:current_dpd))
highest_dpd = number.(udf_value.(:highest_dpd_lifetime))
original_tenure = number.(get.(loan_requirement, :applied_loan_tenure))
tenure_remaining = number.(udf_value.(:tenure_remaining_months))
first_emi_date = date.(udf_value.(:first_emi_date))
disbursement_date = date.(udf_value.(:disbursement_date))
emi_frequency = udf_value.(:emi_frequency)
restructured = udf_value.(:restructured)
asset_classification = udf_value.(:asset_classification)
kyc_status = udf_value.(:kyc_status)
psl_eligible = udf_value.(:psl_eligible)
fully_disbursed = udf_value.(:fully_disbursed)
district = udf_value.(:district)
pos = number.(udf_value.(:pos))

mhp_months = if first_emi_date && cutoff, do: full_months.(first_emi_date, cutoff), else: nil
mhp_required = if original_tenure && original_tenure <= 24, do: 3, else: 6
seasoning_months = if disbursement_date && cutoff, do: full_months.(disbursement_date, cutoff), else: nil

mhp_result = cond do
  mhp_months == nil or original_tenure == nil -> {:warning, "L3 input missing"}
  mhp_months >= mhp_required -> {:passed, nil}
  true -> {:failed, "MHP not met: #{mhp_months} m since 1st EMI < #{mhp_required} m"}
end

seasoning_result = cond do
  seasoning_months == nil -> {:warning, "L3A input missing"}
  seasoning_months >= 6 -> {:passed, nil}
  true -> {:failed, "Months on book #{seasoning_months} < 6"}
end

checks = [
  {"L1 HARD — Not overdue at cut-off", rule.("L1", current_dpd, fn value -> value == 0 end, fn value -> "Current DPD #{format_number.(value)} > 0" end)},
  {"L2 SOFT — Highest DPD in loan life", rule.("L2", highest_dpd, fn value -> value <= 15 end, fn value -> "Highest DPD #{format_number.(value)} > 15" end)},
  {"L3 HARD — RBI minimum holding period", mhp_result},
  {"L3A SOFT — Seasoning", seasoning_result},
  {"L4 SOFT — Original tenure", rule.("L4", original_tenure, fn value -> value <= 24 end, fn value -> "Original tenure #{format_number.(value)} m > 24 m" end)},
  {"L5 SOFT — Balance tenure", rule.("L5", tenure_remaining, fn value -> value <= 18 end, fn value -> "Balance tenure #{format_number.(value)} m > 18 m" end)},
  {"L6 SOFT — Monthly repayment", rule.("L6", emi_frequency, fn value -> value == "Monthly" end, fn value -> "EMI frequency #{value} not Monthly" end)},
  {"L7 HARD — Not restructured", rule.("L7", restructured, fn value -> value == "N" end, fn _value -> "Restructured loan" end)},
  {"L8 HARD — Standard asset", rule.("L8", asset_classification, fn value -> value == "Standard" end, fn value -> "Asset class #{value}" end)},
  {"L9 HARD — KYC compliant", rule.("L9", kyc_status, fn value -> value == "Verified" end, fn value -> "KYC #{value}" end)},
  {"L10 SOFT — PSL eligible", rule.("L10", psl_eligible, fn value -> value == "Y" end, fn _value -> "Not PSL eligible" end)},
  {"L11 SOFT — Fully disbursed", rule.("L11", fully_disbursed, fn value -> value == "Y" end, fn _value -> "Not fully disbursed" end)},
  {"L12 SOFT — Not negative-list district", rule.("L12", district, fn value -> String.downcase(to_string(value)) not in ["beed", "latur", "osmanabad"] end, fn value -> "District #{value} on negative list" end)},
  {"L13 HARD — Live loan", rule.("L13", pos, fn value -> value > 0 end, fn _value -> "Closed / POS nil" end)}
]

# Future rule hooks: B1/B2 bureau checks and the bounces rule remain out of this baseline.
Enum.reduce(checks, info, fn {title, {status, reason}}, current_info ->
  check(current_info, title, status, required: true, failure_reason: reason)
end)
