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




info = %{ info | extract_file: "Input Sheet.xlsx" }

template = ~S"""
{
  "loan_requirement": {
    "udfd": {},
    "applied_loan_amount": "",
    "applied_loan_tenure": "",
    "applied_loan_interest": "",
    "affordable_emi": "",
    "end_use": ""
  },
  "companies": [
    {
      "udfd": {
        "Company Name**": "<%= @cell.("EntityInfo:B5") %>",
        "Company Registration Date**": "<%= (fn date -> if date, do: date, else: "" end).(@cell_date.("EntityInfo:B7")) %>"
      },
      "name": "<%= @cell.("EntityInfo:B5")%>",
      "email": "",
      "alternate_mobile_number": "",
      "applicant_type": "Applicant",
      "mobile_number": "",
      "registration_date": "<%= (fn date -> if date, do: date, else: "" end).(@cell_date.("EntityInfo:B7")) %>",
      "ownership_info": [
        {
          "udfd": {
          "Comments on ownership": "<%= @cell.("EntityInfo:A50") %>",
          "Number of shares": "<%= @cell.("EntityInfo:I18") %>",
          "Type of Shares": "<%= @cell.("EntityInfo:H18") %>"
          },
          "name": "<%= @cell.("EntityInfo:A18") %>",
          "share_in_profit": "<%= @cell.("EntityInfo:D18") %>",
          "owner_type": "<%= @cell.("EntityInfo:C18") %>"
        },
        {
          "udfd": {
          "Number of shares": "<%= @cell.("EntityInfo:I18") %>",
          "Type of Shares": "<%= @cell.("EntityInfo:H18") %>"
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
          "document_uid": "<%= @cell.("EntityInfo:B10") %>",
          "document_uid_v1": "",
          "issued_by": "",
          "issuing_date": "",
          "verification_status": "",
          "verifier_remarks": "",
          "valid_till": "",
          "last_renewal_date": ""
        },
        {
          "udfd": {},
          "document_type": "PAN",
          "document_uid": "<%= @cell.("EntityInfo:B9") %>",
          "document_uid_v1": "",
          "issued_by": "",
          "issuing_date": "",
          "verification_status": "",
          "verifier_remarks": "",
          "valid_till": "",
          "last_renewal_date": ""
        },
        {
          "udfd": {},
          "document_type": "Udhyam",
          "document_uid": "<%= @cell.("EntityInfo:B11") %>",
          "document_uid_v1": "",
          "issued_by": "",
          "issuing_date": "",
          "verification_status": "",
          "verifier_remarks": "",
          "valid_till": "",
          "last_renewal_date": ""
        }
      ],
      "company_business_info": [
        {
          "udfd": {
          "Anchor Name": "<%= @cell.("EntityInfo:C6") %>",
          "Relationship Since (in months)": "<%= @cell.("EntityInfo:D6") %>",
          "Average purchases from the Anchor": "<%= @cell.("EntityInfo:E6") %>",
          "Comments on Business": "<%= @cell.("EntityInfo:A48") %>",
          "Comments on Products & Services": "<%= @cell.("EntityInfo:A56") %>",
          "Products": "<%= @cell.("EntityInfo:C6") %>",
          "Services": "<%= @cell.("EntityInfo:D6") %>"
          },
          "business_name": "<%= @cell.("EntityInfo:B5") %>",
          "nature_of_business": "<%= @cell.("EntityInfo:B14") %>",
          "number_of_employees": "",
          "office_type": "",
          "years_in_business": "",
          "subprofile": "",
          "company_office_address": [
            {
              "udfd": {},
              "address_type": "<%= @cell.("EntityInfo:A12") %>",
              "address": "<%= @cell.("EntityInfo:B12") %>",
              "landmark": "",
              "district": "",
              "city": "",
              "state": "",
              "pincode": "",
              "lat_long": ""
            },
            {
              "udfd": {},
              "address_type": "<%= @cell.("EntityInfo:A15") %>",
              "address": "<%= @cell.("EntityInfo:B15") %>",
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
          "udfd": {},
          "credit_bureau": "",
          "credit_score": "",
          "scored_score_date": "",
          "company_existing_loans": [
            {
              "udfd": {},
              "loan_type": "",
              "loan_subtype": "",
              "lender_name": "",
              "loan_amount": "",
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
              "comments_on_profit_and_loss_account": "<%= @cell.("EntityInfo:A52") %>",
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
              "comments_on_balance_sheet": "<%= @cell.("EntityInfo:A54") %>",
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
            "bank_name": "<%= @cell.("EntityInfo:B34") %>",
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
            "bank_name": "<%= @cell.("EntityInfo:B35") %>",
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
  ]
}
"""
info = %{ info | extraction_config: template}

info = if info.application.gpt_extract do
  check info, "Input sheet extraction Completed", :passed, required: true
else
  check info, "Input sheet extraction Failed", :failed, required: true
end
