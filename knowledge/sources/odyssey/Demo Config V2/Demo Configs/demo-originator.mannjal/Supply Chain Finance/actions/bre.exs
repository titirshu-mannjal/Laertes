borrowers = Map.get(info.application, :borrowers, []) || []
companies = Map.get(info.application, :companies, []) || []
partnership_firms = Map.get(info.application, :partnership_firms, []) || []
sole_proprietorships = Map.get(info.application, :sole_proprietorships, []) || []

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps"]

# Enrich the existing check with the first failing summary rule; do not create another check.
reference_check = fn current_info, title, status, rows ->
  failed_row = Enum.find(rows || [], fn row ->
    case Enum.at(row, 2) do
      [_, row_status] when row_status in ["Deviation", "Fail", "Failed", "Incomplete", "Incomplete Data"] -> true
      _ -> false
    end
  end)
  {failure_reason, next_step, expected, actual} = case {status, failed_row} do
    {:failed, [rule, result, _row_status, next_step | rest]} -> {"#{rule}: #{result}", next_step, List.first(rest) || "", result}
    {:failed, _} -> {"One or more rules in this section did not pass.", "Review the section summary and correct the failing data.", "All configured rules pass", "One or more rules did not pass"}
    _ -> {nil, "No action required.", "All configured rules pass", "All configured rules passed"}
  end
  details = %{"title" => title, "status" => if(status == :failed, do: "failed", else: "passed"), "required" => true, "failure_reason" => failure_reason, "impact" => if(failure_reason, do: "A configured rule did not meet its reference.", else: "All configured rules passed."), "next_step" => next_step, "expected" => expected, "actual" => actual}
  result = fn _application, _current_user -> details end
  func_check(current_info, title, result, required: true, failure_reason: failure_reason, impact: details["impact"], next_step: next_step)
end


as_list = fn
  list when is_list(list) -> list
  nil -> []
  map when is_map(map) -> [map]
  _ -> []
end

get_value = fn data, key ->
  Map.get(data || %{}, key) || Map.get(data || %{}, to_string(key))
end

present_value = fn value ->
  cond do
    value in [nil, ""] -> false
    is_binary(value) -> String.trim(value) != ""
    true -> true
  end
end

to_number = fn value ->
  cond do
    value in [nil, ""] ->
      0.0

    match?(%Money{}, value) ->
      value.amount / 100.0

    is_map(value) and Map.has_key?(value, :amount) ->
      Map.get(value, :amount, 0) / 100.0

    is_map(value) and Map.has_key?(value, "amount") ->
      Map.get(value, "amount", 0) / 100.0

    is_integer(value) or is_float(value) ->
      value * 1.0

    is_binary(value) ->
      case Float.parse(String.trim(value)) do
        {num, _} -> num
        :error -> 0.0
      end

    true ->
      0.0
  end
end

format_num = fn value -> :erlang.float_to_binary(value * 1.0, decimals: 2) end

get_udfd = fn record -> get_value.(record || %{}, :udfd) || %{} end

get_nested = fn data, keys ->
  Enum.reduce(keys, data, fn key, acc ->
    if is_map(acc), do: get_value.(acc, key), else: nil
  end)
end

unsecured_types = MapSet.new([
  "Personal Loan",
  "Business Loan",
  "Credit Card",
  "BNPL",
  "Cash Credit",
  "Overdraft",
  "Mudra Loan",
  "JLG / MFI loan",
  "Consumer Durable loan",
  "Other Unsecured Term loan",
  "Other unsecured loan"
])

entity_records =
  [
    Enum.map(as_list.(companies), fn e -> {"Company", e} end),
    Enum.map(as_list.(partnership_firms), fn e -> {"Partnership Firm", e} end),
    Enum.map(as_list.(sole_proprietorships), fn e -> {"Sole Proprietorship", e} end)
  ]
  |> List.flatten()

build_rows = fn {entity_type, entity} ->
  entity_name = get_value.(entity, :name) || entity_type

  business_infos =
    case entity_type do
      "Company" -> as_list.(get_value.(entity, :company_business_info))
      "Partnership Firm" -> as_list.(get_value.(entity, :partnership_firm_business_info))
      _ -> as_list.(get_value.(entity, :sole_proprietorship_business_info))
    end

  credit_infos =
    case entity_type do
      "Company" -> as_list.(get_value.(entity, :company_credit_info))
      "Partnership Firm" -> as_list.(get_value.(entity, :partnership_firm_credit_info))
      _ -> as_list.(get_value.(entity, :sole_proprietorship_credit_info))
    end

  existing_loans =
    case entity_type do
      "Company" -> as_list.(get_value.(entity, :company_existing_loans))
      "Partnership Firm" -> as_list.(get_value.(entity, :partnership_firm_existing_loans))
      _ -> as_list.(get_value.(entity, :sole_proprietorship_existing_loans))
    end

  kyc_infos =
    case entity_type do
      "Company" -> as_list.(get_value.(entity, :company_kyc_info))
      "Partnership Firm" -> as_list.(get_value.(entity, :partnership_firm_kyc_info))
      _ -> as_list.(get_value.(entity, :sole_proprietorship_kyc_info))
    end

  bank_accounts =
    case entity_type do
      "Company" -> as_list.(get_nested.(entity, [:company_financial_info, :company_bank_accounts]))
      "Partnership Firm" -> as_list.(get_nested.(entity, [:partnership_firm_financial_info, :partnership_firm_bank_accounts]))
      _ -> as_list.(get_nested.(entity, [:sole_proprietorship_financial_info, :sole_proprietorship_bank_accounts]))
    end

  gst_returns =
    case entity_type do
      "Company" -> as_list.(get_nested.(entity, [:company_financial_info, :company_gst, :company_gst_returns]))
      "Partnership Firm" -> as_list.(get_nested.(entity, [:partnership_firm_financial_info, :partnership_firm_gst, :partnership_firm_gst_returns]))
      _ -> as_list.(get_nested.(entity, [:sole_proprietorship_financial_info, :sole_proprietorship_gst, :sole_proprietorship_gst_returns]))
    end

  business_udfd =
    business_infos
    |> List.first()
    |> get_udfd.()

  relationship_since_raw = Map.get(business_udfd, "Relationship Since (in months)")
  relationship_data_present = present_value.(relationship_since_raw)
  relationship_since = to_number.(relationship_since_raw)
  relationship_pass = relationship_data_present and relationship_since >= 6

  gst_delay_values =
    gst_returns
    |> Enum.map(fn r -> Map.get(get_udfd.(r), "Delay in GST Filing (in days)") end)
  gst_delay_data_present = Enum.any?(gst_delay_values, fn v -> present_value.(v) end)
  gst_delay_days =
    gst_delay_values
    |> Enum.map(&to_number.(&1))
    |> Enum.max(fn -> 0.0 end)
  gst_delay_pass = gst_delay_data_present and gst_delay_days <= 15

  annual_sales_values =
    gst_returns
    |> Enum.map(fn r ->
      analysis =
        case entity_type do
          "Company" -> get_value.(r, :company_gst_analysis)
          "Partnership Firm" -> get_value.(r, :partnership_firm_gst_analysis)
          _ -> get_value.(r, :sole_proprietorship_gst_analysis)
        end

      get_value.(analysis || %{}, :turnover) ||
        get_value.(analysis || %{}, :gross_sales) ||
        get_value.(analysis || %{}, :average_sales_per_customer) ||
        get_value.(analysis || %{}, :average_sales)
    end)
  annual_sales_data_present = Enum.any?(annual_sales_values, fn v -> present_value.(v) end)
  annual_sales = annual_sales_values |> Enum.reduce(0.0, fn v, acc -> acc + to_number.(v) end)

  unsecured_outstanding_values =
    existing_loans
    |> Enum.flat_map(fn loan ->
      loan_type = get_value.(loan, :loan_type) || ""
      outstanding = to_number.(get_value.(loan, :outstanding_amount))
      if MapSet.member?(unsecured_types, loan_type), do: [outstanding], else: []
    end)
  unsecured_data_present = length(unsecured_outstanding_values) > 0
  unsecured_pos = Enum.sum(unsecured_outstanding_values)

  unsecured_threshold = annual_sales * 0.25
  unsecured_rule_pass = unsecured_data_present and annual_sales_data_present and unsecured_pos <= unsecured_threshold

  credit_score_values =
    credit_infos
    |> Enum.map(fn c -> get_value.(c, :credit_score) end)
  credit_score_data_present = Enum.any?(credit_score_values, fn v -> present_value.(v) end)
  credit_score =
    credit_score_values
    |> Enum.map(&to_number.(&1))
    |> Enum.max(fn -> 0.0 end)

  bureau_multiplier = if credit_score < 750, do: 1.0, else: 1.2
  banking_multiplier = 1.0

  sales_multiplier_values =
    gst_returns
    |> Enum.map(fn r -> Map.get(get_udfd.(r), "Sales multiplier") end)
  sales_multiplier_data_present = Enum.any?(sales_multiplier_values, fn v -> present_value.(v) end)
  sales_multiplier =
    sales_multiplier_values
    |> Enum.map(&to_number.(&1))
    |> Enum.max(fn -> 0.0 end)

  avg_purchases_anchor_raw = Map.get(business_udfd, "Average purchases from the Anchor")
  avg_purchases_data_present = present_value.(avg_purchases_anchor_raw)
  avg_purchases_anchor = to_number.(avg_purchases_anchor_raw)

  sanction_details = get_value.(info.application, :sanction_details) || %{}
  sanction_udfd = get_udfd.(sanction_details)
  tranche_days_raw =
    Map.get(sanction_udfd, "Tranche Tenure (in days)") ||
      get_value.(sanction_details, :tenure)
  tranche_data_present = present_value.(tranche_days_raw)
  tranche_days =
    to_number.(
      tranche_days_raw
    )

  limit_required_data_present = avg_purchases_data_present and sales_multiplier_data_present and tranche_data_present
  limit_required = avg_purchases_anchor * sales_multiplier * tranche_days / 360.0
  limit_required_pass = limit_required_data_present and limit_required > 0
  eligible_limit_data_present = limit_required_data_present and credit_score_data_present
  eligible_limit = limit_required * bureau_multiplier * banking_multiplier
  eligible_limit_pass = eligible_limit_data_present and eligible_limit > 0

  kyc_verified_count =
    Enum.count(kyc_infos, fn k ->
      status = get_value.(k, :verification_status)
      status in ["Yes", "Verified", true]
    end)
  kyc_data_present = length(kyc_infos) > 0
  kyc_pass = kyc_data_present and kyc_verified_count == length(kyc_infos)

  business_vintage_years =
    business_infos
    |> Enum.map(fn b -> to_number.(get_value.(b, :years_in_business)) end)
    |> Enum.max(fn -> 0.0 end)
  business_vintage_data_present =
    Enum.any?(business_infos, fn b -> present_value.(get_value.(b, :years_in_business)) end)
  business_vintage_pass = business_vintage_data_present and business_vintage_years >= 3

  avg_bank_balance =
    bank_accounts
    |> Enum.reduce(0.0, fn ba, acc ->
      analyses =
        as_list.(
          get_value.(ba, :company_banking_analysis) ||
            get_value.(ba, :partnership_firm_banking_analysis) ||
            get_value.(ba, :sole_proprietorship_banking_analysis)
        )

      total =
        Enum.reduce(analyses, 0.0, fn an, a ->
          a + to_number.(get_value.(an, :average_bank_balance))
        end)

      acc + total
    end)
  cash_flow_data_present =
    bank_accounts
    |> Enum.any?(fn ba ->
      analyses =
        as_list.(
          get_value.(ba, :company_banking_analysis) ||
            get_value.(ba, :partnership_firm_banking_analysis) ||
            get_value.(ba, :sole_proprietorship_banking_analysis)
        )

      Enum.any?(analyses, fn an -> present_value.(get_value.(an, :average_bank_balance)) end)
    end)
  cash_flow_pass = cash_flow_data_present and avg_bank_balance >= 100_000
  sales_verification_pass = annual_sales_data_present and annual_sales >= 10_000

  monthly_transaction_data_present =
    bank_accounts
    |> Enum.any?(fn ba ->
      analyses =
        as_list.(
          get_value.(ba, :company_banking_analysis) ||
            get_value.(ba, :partnership_firm_banking_analysis) ||
            get_value.(ba, :sole_proprietorship_banking_analysis)
        )

      Enum.any?(analyses, fn an ->
        debit_rec =
          get_value.(an, :company_banking_debit) ||
            get_value.(an, :partnership_firm_banking_debits) ||
            get_value.(an, :sole_proprietorship_banking_debit) ||
            %{}
        credit_rec =
          get_value.(an, :company_banking_credit) ||
            get_value.(an, :partnership_firm_banking_credits) ||
            get_value.(an, :sole_proprietorship_banking_credit) ||
            %{}

        present_value.(get_value.(debit_rec, :no_of_debit_transactions)) and
          present_value.(get_value.(credit_rec, :no_of_credit_transactions))
      end)
    end)

  monthly_transaction_pass =
    bank_accounts
    |> Enum.any?(fn ba ->
      analyses =
        as_list.(
          get_value.(ba, :company_banking_analysis) ||
            get_value.(ba, :partnership_firm_banking_analysis) ||
            get_value.(ba, :sole_proprietorship_banking_analysis)
        )

      Enum.any?(analyses, fn an ->
        debit_rec =
          get_value.(an, :company_banking_debit) ||
            get_value.(an, :partnership_firm_banking_debits) ||
            get_value.(an, :sole_proprietorship_banking_debit) ||
            %{}
        credit_rec =
          get_value.(an, :company_banking_credit) ||
            get_value.(an, :partnership_firm_banking_credits) ||
            get_value.(an, :sole_proprietorship_banking_credit) ||
            %{}

        debits = to_number.(get_value.(debit_rec, :no_of_debit_transactions))
        credits = to_number.(get_value.(credit_rec, :no_of_credit_transactions))
        debits >= 5 and credits >= 10
      end)
    end)
  monthly_transaction_pass = monthly_transaction_data_present and monthly_transaction_pass

  ledger_data_present = length(bank_accounts) > 0
  ledger_bank_statement_pass =
    Enum.any?(bank_accounts, fn ba ->
      account_number = get_value.(ba, :account_number)
      account_number not in [nil, ""]
    end)
  ledger_bank_statement_pass = ledger_data_present and ledger_bank_statement_pass

  credit_history_data_present =
    bank_accounts
    |> Enum.any?(fn ba ->
      present_value.(get_value.(ba, :account_type)) and
        present_value.(get_value.(ba, :account_age)) and
        present_value.(get_value.(ba, :account_balance))
    end)

  credit_history_pass =
    bank_accounts
    |> Enum.any?(fn ba ->
      account_type = get_value.(ba, :account_type) || ""
      account_age = to_number.(get_value.(ba, :account_age))
      account_balance = to_number.(get_value.(ba, :account_balance))
      account_type == "CC/OD" and account_age > 6 and account_balance > 50_000
    end)
  credit_history_pass = credit_history_data_present and credit_history_pass

  credit_score_pass = credit_score_data_present and credit_score >= 725

  write_off_overdue_pass =
    length(credit_infos) > 0 and
      Enum.all?(credit_infos, fn ci ->
        udfd = get_udfd.(ci)
        Map.get(udfd, "Write-off / DBT / LSS / settled OR Account is > 90 dpd") == "Very Low"
      end)
  write_off_data_present =
    length(credit_infos) > 0 and
      Enum.any?(credit_infos, fn ci ->
        present_value.(Map.get(get_udfd.(ci), "Write-off / DBT / LSS / settled OR Account is > 90 dpd"))
      end)
  write_off_overdue_pass = write_off_data_present and write_off_overdue_pass

  overdue_payment_pass =
    length(credit_infos) > 0 and
      Enum.all?(credit_infos, fn ci ->
        udfd = get_udfd.(ci)
        Map.get(udfd, "No of times Overdue > 30 dpd < 90 dpd over last 12m") == "Very Low"
      end)
  overdue_data_present =
    length(credit_infos) > 0 and
      Enum.any?(credit_infos, fn ci ->
        present_value.(Map.get(get_udfd.(ci), "No of times Overdue > 30 dpd < 90 dpd over last 12m"))
      end)
  overdue_payment_pass = overdue_data_present and overdue_payment_pass

  legal_issue_pass =
    length(credit_infos) > 0 and
      Enum.all?(credit_infos, fn ci ->
        udfd = get_udfd.(ci)
        Map.get(udfd, "Suite Filed (SF), Willful Default (WD) etc over 36 months") == "Very Low"
      end)
  legal_data_present =
    length(credit_infos) > 0 and
      Enum.any?(credit_infos, fn ci ->
        present_value.(Map.get(get_udfd.(ci), "Suite Filed (SF), Willful Default (WD) etc over 36 months"))
      end)
  legal_issue_pass = legal_data_present and legal_issue_pass

  counterparty_rows = [
    [
      "Relationship with Counterparty",
      cond do
        not relationship_data_present -> "Relationship tenure data is unavailable"
        relationship_pass -> "Relationship vintage is within policy threshold"
        true -> "Relationship vintage is below policy threshold"
      end,
      if(relationship_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
      if(relationship_data_present, do: "Relationship Since = #{format_num.(relationship_since)} months (required >= 6)", else: "Please capture 'Relationship Since (in months)' in Business Info")
    ],
    [
      "GST Filing Delay",
      cond do
        not gst_delay_data_present -> "GST filing delay data is unavailable"
        gst_delay_pass -> "GST filing delay is within policy threshold"
        true -> "GST filing delay exceeds policy threshold"
      end,
      if(gst_delay_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
      if(gst_delay_data_present, do: "Delay = #{format_num.(gst_delay_days)} days (allowed <= 15)", else: "Please capture 'Delay in GST Filing (in days)' in GST Returns")
    ],
    [
      "Unsecured Loan POS vs Sales",
      cond do
        not (unsecured_data_present and annual_sales_data_present) -> "Required exposure/sales data is unavailable"
        unsecured_rule_pass -> "Unsecured exposure is within policy threshold"
        true -> "Unsecured exposure exceeds policy threshold"
      end,
      if(unsecured_rule_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
      if(unsecured_data_present and annual_sales_data_present, do: "Computed unsecured POS = #{format_num.(unsecured_pos)}; policy cap (25% of annual sales) = #{format_num.(unsecured_threshold)}", else: "Please capture unsecured outstanding amounts and GST sales analysis")
    ],
    [
      "Ledger Checked against Bank Statements",
      cond do
        not ledger_data_present -> "Bank account data is unavailable"
        ledger_bank_statement_pass -> "Ledger verification evidence is available"
        true -> "Ledger verification evidence is not available"
      end,
      if(ledger_bank_statement_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
      if(ledger_data_present, do: "Validation based on presence of Account Number in bank account records", else: "Please add bank account records before ledger validation")
    ]
  ]

  eligibility_rows = [
    [
      "Limit Required for the Anchor",
      format_num.(limit_required),
      if(limit_required_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
      if(limit_required_data_present, do: "Avg Purchases from Anchor (#{format_num.(avg_purchases_anchor)}) * Sales Multiplier (#{format_num.(sales_multiplier)}) * Tranche Period Days (#{format_num.(tranche_days)}) / 360", else: "Please capture average purchases, sales multiplier and tranche tenure")
    ],
    [
      "Eligible Limit for the Anchor",
      format_num.(eligible_limit),
      if(eligible_limit_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
      if(eligible_limit_data_present, do: "Limit Required (#{format_num.(limit_required)}) * Bureau Score Multiplier (#{format_num.(bureau_multiplier)}) * Banking Score Multiplier (#{format_num.(banking_multiplier)})", else: "Please ensure limit-required inputs and credit score are available")
    ]
  ]

  foundational_rows = [
    ["KYC/KYB Verification", cond do not kyc_data_present -> "KYC/KYB records are unavailable"; kyc_pass -> "KYC/KYB verified"; true -> "KYC/KYB verification is incomplete" end, if(kyc_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(kyc_data_present, do: "Verified records #{kyc_verified_count}/#{length(kyc_infos)}", else: "Please upload and verify KYC/KYB records")],
    ["Business Vintage", cond do not business_vintage_data_present -> "Business vintage data is unavailable"; business_vintage_pass -> "Business vintage is within policy threshold"; true -> "Business vintage is below policy threshold" end, if(business_vintage_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(business_vintage_data_present, do: "Years in business = #{format_num.(business_vintage_years)} (required >= 3)", else: "Please capture years in business in Business Info")]
  ]

  bureau_rows = [
    ["Credit History Check", cond do not credit_history_data_present -> "Credit history inputs are unavailable"; credit_history_pass -> "Credit history evidence is satisfactory"; true -> "Credit history evidence is not satisfactory" end, if(credit_history_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(credit_history_data_present, do: "Requires at least one CC/OD account with age > 6 months and balance > 50,000", else: "Please capture account type, age and balance in Bank Accounts")],
    ["Credit Score", cond do not credit_score_data_present -> "Credit score data is unavailable"; credit_score_pass -> "Credit score is within policy threshold"; true -> "Credit score is below policy threshold" end, if(credit_score_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(credit_score_data_present, do: "Observed credit score = #{format_num.(credit_score)} (minimum required 725)", else: "Please capture credit score in Credit Information")],
    ["Write-Off/Overdue Check", cond do not write_off_data_present -> "Write-off / severe overdue marker is unavailable"; write_off_overdue_pass -> "No adverse write-off/90+ DPD signals observed"; true -> "Adverse write-off/90+ DPD signals observed" end, if(write_off_overdue_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(write_off_data_present, do: "Evaluated from bureau UDF marker: 'Write-off / DBT / LSS / settled OR Account is > 90 dpd'", else: "Please capture write-off / 90+ DPD marker in Credit Information UDF")],
    ["Overdue Payment Check", cond do not overdue_data_present -> "Overdue frequency marker is unavailable"; overdue_payment_pass -> "Overdue behaviour is within acceptable range"; true -> "Overdue behaviour is outside acceptable range" end, if(overdue_payment_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(overdue_data_present, do: "Evaluated from bureau UDF marker: 'No of times Overdue > 30 dpd < 90 dpd over last 12m'", else: "Please capture overdue frequency marker in Credit Information UDF")],
    ["Legal Issue Check", cond do not legal_data_present -> "Legal issue marker is unavailable"; legal_issue_pass -> "No adverse legal bureau flags observed"; true -> "Adverse legal bureau flags observed" end, if(legal_issue_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(legal_data_present, do: "Evaluated from bureau UDF marker: 'Suite Filed (SF), Willful Default (WD) etc over 36 months'", else: "Please capture legal issue marker in Credit Information UDF")]
  ]

  banking_sales_rows = [
    ["Cash Flow Validation", cond do not cash_flow_data_present -> "Cash flow data is unavailable"; cash_flow_pass -> "Cash flow is within policy threshold"; true -> "Cash flow is below policy threshold" end, if(cash_flow_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(cash_flow_data_present, do: "Aggregate average bank balance = #{format_num.(avg_bank_balance)} (required >= 100000)", else: "Please capture average bank balance in Banking Analysis")],
    ["Sales Verification", cond do not annual_sales_data_present -> "Sales data is unavailable"; sales_verification_pass -> "Sales threshold is met"; true -> "Sales threshold is not met" end, if(sales_verification_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(annual_sales_data_present, do: "Annual sales from GST analysis = #{format_num.(annual_sales)}", else: "Please capture GST sales analysis values")],
    ["Monthly Transaction Check", cond do not monthly_transaction_data_present -> "Monthly transaction data is unavailable"; monthly_transaction_pass -> "Transaction behaviour is within policy threshold"; true -> "Transaction behaviour is below policy threshold" end, if(monthly_transaction_pass, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(monthly_transaction_data_present, do: "Requires >= 5 debits and >= 10 credits in monthly banking analysis", else: "Please capture debit and credit transaction counts in Banking Analysis")]
  ]

  {entity_name, counterparty_rows, eligibility_rows, foundational_rows, bureau_rows, banking_sales_rows}
end

info =
  if length(entity_records) == 0 do
    info
    |> then(fn acc -> reference_check.(acc, "SUPPLY CHAIN - OVERALL", :failed, [["Entities", "No applicant entities found", ["badge-warning", "Deviation"], "Create company / partnership / sole proprietorship details first"]]) end)
    |> summary("SUPPLY CHAIN - OVERALL", :table, [
      summary_title |
        [["Entities", "No applicant entities found", ["badge-warning", "Deviation"], "Create company / partnership / sole proprietorship details first"]]
    ])
  else
    Enum.reduce(entity_records, info, fn rec, acc ->
      {name, counterparty_rows, eligibility_rows, foundational_rows, bureau_rows, banking_sales_rows} = build_rows.(rec)

      counterparty_failed = Enum.any?(counterparty_rows, fn [_, _, status, _] -> status == ["badge-warning", "Deviation"] end)
      foundational_failed = Enum.any?(foundational_rows, fn [_, _, status, _] -> status == ["badge-warning", "Deviation"] end)
      bureau_failed = Enum.any?(bureau_rows, fn [_, _, status, _] -> status == ["badge-warning", "Deviation"] end)
      eligibility_failed = Enum.any?(eligibility_rows, fn [_, _, status, _] -> status == ["badge-warning", "Deviation"] end)
      banking_sales_failed = Enum.any?(banking_sales_rows, fn [_, _, status, _] -> status == ["badge-warning", "Deviation"] end)

      acc
      |> then(fn acc -> reference_check.(acc, "COUNTERPARTY CHECKS - " <> name, if(counterparty_failed, do: :failed, else: :passed), counterparty_rows) end)
      |> then(fn acc -> reference_check.(acc, "FOUNDATIONAL CHECKS - " <> name, if(foundational_failed, do: :failed, else: :passed), foundational_rows) end)
      |> then(fn acc -> reference_check.(acc, "BUREAU CHECKS - " <> name, if(bureau_failed, do: :failed, else: :passed), bureau_rows) end)
      |> then(fn acc -> reference_check.(acc, "ELIGIBILITY CHECK - " <> name, if(eligibility_failed, do: :failed, else: :passed), eligibility_rows) end)
      |> then(fn acc -> reference_check.(acc, "BANKING & SALES CHECKS - " <> name, if(banking_sales_failed, do: :failed, else: :passed), banking_sales_rows) end)
      |> summary("COUNTERPARTY CHECKS - " <> name, :table, [summary_title | counterparty_rows])
      |> summary("FOUNDATIONAL CHECKS - " <> name, :table, [summary_title | foundational_rows])
      |> summary("BUREAU CHECKS - " <> name, :table, [summary_title | bureau_rows])
      |> summary("ELIGIBILITY CHECK - " <> name, :table, [summary_title | eligibility_rows])
      |> summary("BANKING & SALES CHECKS - " <> name, :table, [summary_title | banking_sales_rows])
    end)
  end

info


