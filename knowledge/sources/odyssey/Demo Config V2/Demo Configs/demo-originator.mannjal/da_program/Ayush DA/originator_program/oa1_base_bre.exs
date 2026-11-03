# OA1 — DA Originator base validation. Local draft; thresholds are policy
# placeholders where the attached spec identifies no public benchmark.
application = Map.get(info, :application) || Map.get(info, "application") || %{}
companies = Map.get(application, :companies) || Map.get(application, "companies") || []
company = case companies do
  [first | _] -> first
  %{} = company -> company
  _ -> %{}
end
udfd = Map.get(company, :udfd) || Map.get(company, "udfd") || %{}
attachments = Map.get(application, :attachments) || Map.get(application, "attachments") || %{}

get = fn map, key ->
  Map.get(map, key) || Enum.find_value(map, fn {candidate, value} ->
    if to_string(candidate) == key, do: value
  end)
end

field = fn key -> get.(udfd, key) end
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
  %DateTime{} = value -> DateTime.to_date(value)
  %NaiveDateTime{} = value -> NaiveDateTime.to_date(value)
  value when is_binary(value) ->
    case Date.from_iso8601(value) do
      {:ok, parsed} -> parsed
      _ -> nil
    end
  _ -> nil
end
missing = fn value -> value in [nil, "", []] end
show = fn nil -> "Not supplied"; value -> to_string(value) end

thresholds = %{
  nof_pass_cr: 10,
  nof_glide_floor_cr: 5,
  crar_pct: 15,
  tier1_pct: 10,
  vintage_pass_years: 3,
  vintage_fail_years: 2,
  nnpa_pct: 4,
  gnpa_par90_pass_pct: 5,
  gnpa_par90_fail_pct: 6.9,
  par30_pct: 8,
  leverage_pass_x: 5,
  leverage_fail_x: 10,
  own_aum_cr: 25,
  roa_pct: 1.25,
  collection_efficiency_pct: 95,
  top_state_share_pct: 80,
  rating_floor: "BBB-",
  lender_history_years: 2,
  fy_recency_months: 18
}

as_number = fn key -> number.(field.(key)) end
pat1 = as_number.("og_pat_fy1")
pat2 = as_number.("og_pat_fy2")
pat3 = as_number.("og_pat_fy3")
nof = as_number.("og_nof_fy1")
net_worth = as_number.("og_net_worth_fy1")
borrowings = as_number.("og_total_borrowings_fy1")
assets1 = as_number.("og_total_assets_fy1")
assets2 = as_number.("og_total_assets_fy2")
gnpa = as_number.("og_gnpa_fy1_pct")
par90 = as_number.("og_par90_fy1_pct")
nnpa = as_number.("og_nnpa_fy1_pct")
par30 = as_number.("og_par30_fy1_pct")
crar = as_number.("og_crar_pct")
tier1 = as_number.("og_tier1_pct")
vintage = case as_number.("og_lending_start_year") do
  nil -> nil
  start_year -> Date.utc_today().year - trunc(start_year)
end
leverage = if net_worth not in [nil, 0] and borrowings != nil, do: borrowings / net_worth, else: nil
average_assets = if assets1 != nil and assets2 != nil, do: (assets1 + assets2) / 2, else: nil
roa = if average_assets not in [nil, 0] and pat1 != nil, do: pat1 / average_assets * 100, else: nil
own_aum = as_number.("og_aum_own_fy1")
collection_efficiency = as_number.("og_ce_3m_avg_pct")
top_state_share = as_number.("og_top_state_share_pct")
lender_history = as_number.("og_oldest_lender_years")
institutional_investor = field.("og_institutional_investor")

rule = fn id, area, name, status, metric, criterion, source, reason ->
  {id, area, name, status, metric, criterion, source, reason}
end

rating_order = ["D", "C", "CC", "CCC-", "CCC", "CCC+", "B-", "B", "B+", "BB-", "BB", "BB+", "BBB-", "BBB", "BBB+", "A-", "A", "A+", "AA-", "AA", "AA+", "AAA"]
rating = field.("og_rating") |> show.() |> String.trim() |> String.upcase()
rating_rank = Enum.find_index(rating_order, &(&1 == rating))
rating_floor_rank = Enum.find_index(rating_order, &(&1 == thresholds.rating_floor))
rating_supported = lender_history != nil and lender_history >= thresholds.lender_history_years or institutional_investor == "Y"
rating_status = cond do
  rating in ["C", "D"] -> :failed
  rating == "UNRATED" and rating_supported -> :warning
  rating == "UNRATED" -> :failed
  rating_rank == nil -> :warning
  rating_rank >= rating_floor_rank -> :passed
  rating_supported -> :warning
  true -> :failed
end
rating_reason = cond do
  rating in ["C", "D"] -> "C and D ratings fail regardless of lender history or institutional investment"
  rating_status == :passed -> nil
  rating_status == :warning and rating == "UNRATED" -> "Unrated; qualifying lender history or institutional investor is present"
  rating_status == :warning and rating_rank == nil -> "Rating missing or outside the recognized grade list"
  rating_status == :warning -> "Below BBB-; qualifying lender history or institutional investor is present"
  rating == "UNRATED" -> "Unrated with no qualifying lender history or institutional investor"
  true -> "Rating below BBB- with no qualifying lender history or institutional investor"
end

latest_date = date.(field.("og_fy_end_fy1"))
today = Date.utc_today()
fy_age_months = if latest_date do
  (today.year - latest_date.year) * 12 + today.month - latest_date.month - if(today.day < latest_date.day, do: 1, else: 0)
else
  nil
end

# File-upload controls use these labels. R21 assumes Dash stores attachment
# buckets under their configured labels; confirm the exact persisted shape in a
# test application before relying on document presence as a release gate.
required_documents = [
  {"Audited Financial Statements FY1", ["audited financial statements fy1", "audited_financial_statements_fy1"]},
  {"Audited Financial Statements FY2", ["audited financial statements fy2", "audited_financial_statements_fy2"]},
  {"Audited Financial Statements FY3", ["audited financial statements fy3", "audited_financial_statements_fy3"]},
  {"Certificate of Incorporation", ["certificate of incorporation", "certificate_of_incorporation"]},
  {"RBI Certificate of Registration", ["rbi certificate of registration", "rbi_certificate_of_registration"]},
  {"Company PAN", ["company pan", "company_pan"]},
  {"AoA and MoA", ["aoa and moa", "aoa_and_moa"]},
  {"Shareholding Pattern", ["shareholding pattern", "shareholding_pattern"]},
  {"Directors KYC", ["directors kyc", "directors_kyc"]},
  {"KYC and AML Policy", ["kyc and aml policy", "kyc_and_aml_policy"]},
  {"NBFC Data Template MIS", ["nbfc data template mis", "nbfc_data_template_mis"]}
]
attached? = fn aliases ->
  Enum.any?(attachments, fn {key, item} ->
    present = item not in [nil, %{}, []]
    label = key |> to_string() |> String.downcase()
    present and label in aliases
  end)
end
missing_documents = Enum.filter(required_documents, fn {_label, aliases} -> not attached?.(aliases) end) |> Enum.map(&elem(&1, 0))

# GNPA is mandatory. PAR90 is optional; when absent, R11 uses GNPA and says so.
gnpa_par90 = cond do
  gnpa == nil -> nil
  par90 == nil -> gnpa
  true -> max(gnpa, par90)
end
r11_metric = if par90 == nil, do: "GNPA #{show.(gnpa)}%; PAR90 not provided", else: "GNPA #{show.(gnpa)}%; PAR90 #{show.(par90)}%"
r11_reason = cond do
  gnpa == nil -> "Mandatory GNPA FY1 missing"
  gnpa_par90 <= thresholds.gnpa_par90_pass_pct and par90 == nil -> "PAR90 not provided"
  gnpa_par90 <= thresholds.gnpa_par90_pass_pct -> nil
  gnpa_par90 <= thresholds.gnpa_par90_fail_pct and par90 == nil -> "Above pass benchmark; PAR90 not provided"
  gnpa_par90 <= thresholds.gnpa_par90_fail_pct -> "Above pass benchmark"
  par90 == nil -> "Above #{thresholds.gnpa_par90_fail_pct}%; PAR90 not provided"
  true -> "Above #{thresholds.gnpa_par90_fail_pct}%"
end
profit_years = [pat1, pat2, pat3] |> Enum.count(&(&1 != nil and &1 > 0))
profit_inputs_complete = Enum.all?([pat1, pat2, pat3], &(&1 != nil))

checks = [
  rule.("R01", "Regulatory", "RBI registration and eligible category", cond do
    missing.(field.("og_rbi_cor_no")) -> :failed
    field.("og_nbfc_category") in ["ICC", "MFI"] -> :passed
    missing.(field.("og_nbfc_category")) -> :warning
    true -> :warning
  end, "CoR #{show.(field.("og_rbi_cor_no"))}; category #{show.(field.("og_nbfc_category"))}", "CoR present and category ICC or MFI", "RBI transfer-of-loans eligibility (reference URL not supplied)", if(missing.(field.("og_rbi_cor_no")), do: "RBI CoR number missing", else: if(field.("og_nbfc_category") in ["ICC", "MFI"], do: nil, else: "HFC or Other category"))),
  rule.("R02", "Regulatory", "Net owned fund", cond do
    nof == nil -> :warning
    nof >= thresholds.nof_pass_cr -> :passed
    nof >= thresholds.nof_glide_floor_cr -> :warning
    true -> :failed
  end, "₹#{show.(nof)} Cr", "Pass ≥ ₹#{thresholds.nof_pass_cr} Cr; warning ₹#{thresholds.nof_glide_floor_cr}-#{thresholds.nof_pass_cr} Cr", "RBI SBR, Oct 2021 — https://www.rbi.org.in/scripts/NotificationUser.aspx?Id=12179", if(nof == nil, do: "NOF input missing", else: if(nof >= thresholds.nof_glide_floor_cr, do: "Within NOF glide path", else: "NOF below glide-path floor"))),
  rule.("R03", "Regulatory", "CRAR", cond do
    crar == nil -> :warning
    crar >= thresholds.crar_pct -> :passed
    true -> :failed
  end, "#{show.(crar)}%", "≥ #{thresholds.crar_pct}%", "SBR Master Direction reg. 81 — https://taxguru.in/rbi/middle-layer-nbfcs-navigating-scale-based-regulations.html; SIDBI IMEF — https://www.sidbi.in/uploads/IMEF_eligibility_criteria.pdf", if(crar == nil, do: "CRAR input missing", else: "CRAR below #{thresholds.crar_pct}%")),
  rule.("R04", "Regulatory", "Tier 1 capital", cond do
    tier1 == nil -> :warning
    tier1 >= thresholds.tier1_pct -> :passed
    true -> :warning
  end, "#{show.(tier1)}%", "≥ #{thresholds.tier1_pct}%", "SBR Master Direction reg. 81 — https://taxguru.in/rbi/middle-layer-nbfcs-navigating-scale-based-regulations.html", if(tier1 == nil, do: "Tier 1 input missing", else: "Tier 1 capital below #{thresholds.tier1_pct}%")),
  rule.("R05", "Governance", "Audit opinion", cond do
    field.("og_audit_opinion") == "Unqualified" -> :passed
    field.("og_audit_opinion") == "Qualified" -> :warning
    field.("og_audit_opinion") == "Adverse" -> :failed
    true -> :warning
  end, show.(field.("og_audit_opinion")), "Unqualified", "ICRA NBFC methodology, Dec 2025 — https://www.icra.in/Rating/GetRatingMethodologyFile/1003~NBFCs", if(missing.(field.("og_audit_opinion")), do: "Audit opinion missing", else: if(field.("og_audit_opinion") == "Qualified", do: "Qualified audit opinion", else: if(field.("og_audit_opinion") == "Adverse", do: "Adverse audit opinion", else: nil)))),
  rule.("R06", "Governance", "Credit bureau membership", cond do
    field.("og_cic_member") == "Y" -> :passed
    field.("og_cic_member") == "N" -> :failed
    true -> :warning
  end, show.(field.("og_cic_member")), "Y", "SIDBI IMEF — https://www.sidbi.in/uploads/IMEF_eligibility_criteria.pdf", if(missing.(field.("og_cic_member")), do: "CIC membership input missing", else: "Not a CIC member")),
  rule.("R07", "Track record", "Lending vintage", cond do
    vintage == nil -> :warning
    vintage >= thresholds.vintage_pass_years -> :passed
    vintage >= thresholds.vintage_fail_years -> :warning
    true -> :failed
  end, "#{show.(vintage)} years", "Pass ≥ #{thresholds.vintage_pass_years} years; warning #{thresholds.vintage_fail_years}-#{thresholds.vintage_pass_years} years", "SIDBI developmental — https://development.sidbi.in/files/article/articlefiles/Eligibility_parameters_for_Scheme_of_Developmental_Assistance_to_NBFCs.pdf; SIDBI IMEF — https://www.sidbi.in/uploads/IMEF_eligibility_criteria.pdf", if(vintage == nil, do: "Lending start year missing", else: if(vintage >= thresholds.vintage_fail_years, do: "Below full vintage benchmark", else: "Lending vintage below #{thresholds.vintage_fail_years} years"))),
  rule.("R08", "Profitability", "Profit in latest FY", cond do
    pat1 == nil -> :warning
    pat1 > 0 -> :passed
    true -> :failed
  end, "₹#{show.(pat1)} Cr", "PAT FY1 > ₹0 Cr", "SIDBI developmental — https://development.sidbi.in/files/article/articlefiles/Eligibility_parameters_for_Scheme_of_Developmental_Assistance_to_NBFCs.pdf", if(pat1 == nil, do: "PAT FY1 missing", else: "PAT FY1 is not positive")),
  rule.("R09", "Profitability", "Profit track record", cond do
    not profit_inputs_complete -> :warning
    profit_years == 3 -> :passed
    profit_years > 0 -> :warning
    true -> :failed
  end, "#{profit_years} of 3 profitable years", "Pass 3/3; warning 1-2/3", "PCGS, May 2020 — https://static.investindia.gov.in/s3fs-public/2020-05/PIB1625323.pdf; SIDBI emerging NBFCs — https://development.sidbi.in/files/article/articlefiles/Eligibility-Criteria-for-Emerging_NBFCs.pdf", if(not profit_inputs_complete, do: "One or more PAT inputs missing", else: if(profit_years == 0, do: "No profitable years in the three-year period", else: "Not profitable in all three years"))),
  rule.("R10", "Asset quality", "Net NPA", cond do
    nnpa == nil -> :warning
    nnpa < thresholds.nnpa_pct -> :passed
    true -> :failed
  end, "#{show.(nnpa)}%", "< #{thresholds.nnpa_pct}%", "SIDBI developmental — https://development.sidbi.in/files/article/articlefiles/Eligibility_parameters_for_Scheme_of_Developmental_Assistance_to_NBFCs.pdf; SIDBI emerging NBFCs — https://development.sidbi.in/files/article/articlefiles/Eligibility-Criteria-for-Emerging_NBFCs.pdf", if(nnpa == nil, do: "NNPA FY1 missing", else: "NNPA is at or above #{thresholds.nnpa_pct}%")),
  rule.("R11", "Asset quality", "GNPA / PAR90", cond do
    gnpa == nil -> :failed
    gnpa_par90 <= thresholds.gnpa_par90_pass_pct -> :passed
    gnpa_par90 <= thresholds.gnpa_par90_fail_pct -> :warning
    true -> :failed
  end, r11_metric, "Score the higher available value; GNPA required (pass ≤ #{thresholds.gnpa_par90_pass_pct}%, warning through #{thresholds.gnpa_par90_fail_pct}%)", "SIDBI IMEF — https://www.sidbi.in/uploads/IMEF_eligibility_criteria.pdf; ICRA methodology — https://www.icra.in/Rating/GetRatingMethodologyFile/1003~NBFCs", r11_reason),
  rule.("R12", "Asset quality", "PAR30", cond do
    par30 == nil -> :warning
    par30 <= thresholds.par30_pct -> :passed
    true -> :warning
  end, "#{show.(par30)}%", "≤ #{thresholds.par30_pct}%", "Mannjal placeholder — buyer policy to confirm", if(par30 == nil, do: "PAR30 FY1 missing", else: "PAR30 above #{thresholds.par30_pct}%")),
  rule.("R13", "Capital", "Leverage (borrowings / net worth)", cond do
    leverage == nil -> :warning
    leverage <= thresholds.leverage_pass_x -> :passed
    leverage <= thresholds.leverage_fail_x -> :warning
    true -> :failed
  end, "#{show.(leverage)}x", "Pass ≤ #{thresholds.leverage_pass_x}x; warning through #{thresholds.leverage_fail_x}x", "SIDBI developmental — https://development.sidbi.in/files/article/articlefiles/Eligibility_parameters_for_Scheme_of_Developmental_Assistance_to_NBFCs.pdf; SIDBI IMEF — https://www.sidbi.in/uploads/IMEF_eligibility_criteria.pdf", if(leverage == nil, do: "Borrowings or positive net worth input missing", else: if(leverage <= thresholds.leverage_fail_x, do: "Above pass leverage benchmark", else: "Leverage above #{thresholds.leverage_fail_x}x"))),
  rule.("R14", "Scale", "Own loan book (AUM own)", cond do
    own_aum == nil -> :warning
    own_aum >= thresholds.own_aum_cr -> :passed
    true -> :failed
  end, "₹#{show.(own_aum)} Cr", "≥ ₹#{thresholds.own_aum_cr} Cr", "SIDBI developmental — https://development.sidbi.in/files/article/articlefiles/Eligibility_parameters_for_Scheme_of_Developmental_Assistance_to_NBFCs.pdf", if(own_aum == nil, do: "Own AUM input missing", else: "Own AUM below ₹#{thresholds.own_aum_cr} Cr")),
  rule.("R15", "Profitability", "Return on assets", cond do
    roa == nil -> :warning
    roa >= thresholds.roa_pct -> :passed
    true -> :warning
  end, "#{show.(roa)}%", "≥ #{thresholds.roa_pct}%", "ICRA NBFC methodology, Dec 2025 — https://www.icra.in/Rating/GetRatingMethodologyFile/1003~NBFCs", if(roa == nil, do: "PAT FY1 or assets FY1/FY2 missing", else: "ROA below #{thresholds.roa_pct}%")),
  rule.("R16", "Collections", "Collection efficiency (3-month average)", cond do
    collection_efficiency == nil -> :warning
    collection_efficiency >= thresholds.collection_efficiency_pct -> :passed
    true -> :warning
  end, "#{show.(collection_efficiency)}%", "≥ #{thresholds.collection_efficiency_pct}%", "Mannjal placeholder — buyer policy to confirm", if(collection_efficiency == nil, do: "Three-month collection efficiency missing", else: "Below #{thresholds.collection_efficiency_pct}%")),
  rule.("R17", "Concentration", "Largest state share of AUM", cond do
    top_state_share == nil -> :warning
    top_state_share <= thresholds.top_state_share_pct -> :passed
    true -> :warning
  end, "#{show.(top_state_share)}%", "≤ #{thresholds.top_state_share_pct}%", "ICRA NBFC methodology, Dec 2025 — https://www.icra.in/Rating/GetRatingMethodologyFile/1003~NBFCs", if(top_state_share == nil, do: "Top-state share missing", else: "Top-state share above #{thresholds.top_state_share_pct}%")),
  rule.("R18", "Rating", "External rating", rating_status, rating, "Pass BBB- or above; deviations require qualifying support", "SIDBI emerging NBFCs — https://development.sidbi.in/files/article/articlefiles/Eligibility-Criteria-for-Emerging_NBFCs.pdf; SIDBI IMEF — https://www.sidbi.in/uploads/IMEF_eligibility_criteria.pdf", rating_reason),
  rule.("R19", "Conduct", "No default or SMA in last 12 months", cond do
    field.("og_default_12m") == "N" -> :passed
    field.("og_default_12m") == "Y" -> :failed
    true -> :warning
  end, show.(field.("og_default_12m")), "N", "PCGS, May 2020 — https://static.investindia.gov.in/s3fs-public/2020-05/PIB1625323.pdf", if(missing.(field.("og_default_12m")), do: "Default/SMA history missing", else: "Default or SMA reported in the last 12 months")),
  rule.("R20", "Conduct", "No adverse promoter/director finding", cond do
    field.("og_director_adverse") == "N" -> :passed
    field.("og_director_adverse") == "Y" -> :failed
    true -> :warning
  end, show.(field.("og_director_adverse")), "N", "Mannjal placeholder — buyer KYC policy to confirm", if(missing.(field.("og_director_adverse")), do: "Director finding status missing", else: "Adverse director finding recorded")),
  rule.("R21", "Documents", "Mandatory documents attached", if(missing_documents == [], do: :passed, else: :failed), "#{length(required_documents) - length(missing_documents)} of #{length(required_documents)} attached", "All mandatory F10 files attached", "Mannjal placeholder — attachment tag check", if(missing_documents == [], do: nil, else: "Missing: #{Enum.join(missing_documents, ", ")}")),
  rule.("R22", "Data", "Latest FY end within 18 months", cond do
    fy_age_months == nil -> :warning
    fy_age_months >= 0 and fy_age_months <= thresholds.fy_recency_months -> :passed
    true -> :warning
  end, "#{show.(fy_age_months)} months", "0-#{thresholds.fy_recency_months} months old", "Mannjal placeholder — buyer policy to confirm", if(fy_age_months == nil, do: "FY1 end date missing", else: "FY1 end date is outside the recency window"))
]

info = Enum.reduce(checks, info, fn {id, area, name, status, _metric, _criterion, _source, reason}, current_info ->
  check(current_info, "#{id} #{name}", status, required: true, failure_reason: reason || "")
end)

failed_count = Enum.count(checks, &(elem(&1, 3) == :failed))
warning_count = Enum.count(checks, &(elem(&1, 3) == :warning))
outcome = cond do
  failed_count > 0 -> "Does not meet"
  warning_count > 0 -> "Meets with deviations"
  true -> "Meets base criteria"
end
outcome_status = cond do
  failed_count > 0 -> :failed
  warning_count > 0 -> :warning
  true -> :passed
end
info = check(info, "OA1 outcome — #{outcome}", outcome_status, required: true)

area_rows = checks
  |> Enum.group_by(&elem(&1, 1))
  |> Enum.map(fn {area, rows} ->
    [area, Enum.count(rows, &(elem(&1, 3) == :passed)), Enum.count(rows, &(elem(&1, 3) == :warning)), Enum.count(rows, &(elem(&1, 3) == :failed))]
  end)
  |> Enum.sort()

scorecard_rows = Enum.map(checks, fn {id, area, name, status, metric, criterion, source, reason} ->
  [id, area, name, Atom.to_string(status), metric, criterion, source, reason || "—"]
end)

as_of_dates = ["og_f1_as_of", "og_f2_as_of", "og_f3_as_of", "og_f4_as_of", "og_f5_as_of", "og_f6_as_of", "og_f7_as_of", "og_f8_as_of", "og_f9_as_of", "og_f10_as_of"]
  |> Enum.map(&(date.(field.(&1))))
  |> Enum.reject(&is_nil/1)
  |> Enum.sort(fn left, right -> Date.compare(left, right) != :gt end)
latest_as_of = List.last(as_of_dates)

ratio_rows = [
  ["Leverage", if(leverage == nil, do: "Not available", else: "#{Float.round(leverage, 2)}x")],
  ["ROA", if(roa == nil, do: "Not available", else: "#{Float.round(roa, 2)}%")],
  ["NOF headroom to ₹10 Cr", if(nof == nil, do: "Not available", else: "₹#{Float.round(nof - thresholds.nof_pass_cr, 2)} Cr")],
  ["Data as of", if(latest_as_of == nil, do: "Not supplied", else: Date.to_iso8601(latest_as_of))]
]

info = summary(info, "OA1 Base Validation", :list, [
  %{key: "Outcome", value: outcome},
  %{key: "Passed", value: Enum.count(checks, &(elem(&1, 3) == :passed))},
  %{key: "Warnings", value: warning_count},
  %{key: "Failed", value: failed_count}
])
info = summary(info, "Rule counts by area", :table, [["Area", "Passed", "Warnings", "Failed"] | area_rows])
info = summary(info, "Derived ratios and freshness", :table, [["Metric", "Value"] | ratio_rows])
info = summary(info, "OA1 rule scorecard", :table, [["ID", "Area", "Rule", "Status", "Input", "Criteria", "Source", "Result"] | scorecard_rows])
info
