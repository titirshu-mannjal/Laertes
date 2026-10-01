
################################ BRE LOGIC START #################################
# MHFCL Housing Finance (HL / LAP) demo BRE — aligned to:
#   • Credit Policy (incl. 06.11.2025 modifications; Feb 2026 issued copy) — Section 4 products, Section 6.7 bureau (≥600), Section 7 FOIR/LTV/DIR/banking/income, Section 13 deviations
#   • Technical Policy (Board-approved Aug 2024) — Section 4 technical appraisal, valuation, disbursement discipline
#
# Policy regression tests: `cd muthoot_hf_policy_tests && mix test` (same folder as this file).

# Recursively normalise attachment structs so JSON encoding and nested reads stay stable.
comprehensive_cleanup = fn cleanup_fn, value ->
  cond do
    is_struct(value) and value.__struct__ == Dash.Applications.ApplicationAttachment ->
      %{
        id: Map.get(value, :id, ""),
        key: Map.get(value, :key, ""),
        attachment: Map.get(value, :attachment, %{}),
        marked_for_deletion: Map.get(value, :marked_for_deletion, false),
        local_deleted: Map.get(value, :local_deleted, false),
        source: Map.get(value, :source, ""),
        local_sync_status: Map.get(value, :local_sync_status, nil),
        application_id: Map.get(value, :application_id, ""),
        inserted_at: Map.get(value, :inserted_at, nil),
        updated_at: Map.get(value, :updated_at, nil)
      }

    is_struct(value) ->
      cleaned_struct =
        value
        |> Map.from_struct()
        |> Enum.reduce(%{}, fn {k, v}, acc ->
          Map.put(acc, k, cleanup_fn.(cleanup_fn, v))
        end)

      Map.merge(value, cleaned_struct)

    is_list(value) ->
      Enum.map(value, fn item -> cleanup_fn.(cleanup_fn, item) end)

    is_map(value) ->
      Enum.reduce(value, %{}, fn {k, v}, acc ->
        Map.put(acc, k, cleanup_fn.(cleanup_fn, v))
      end)

    true ->
      value
  end
end

info = comprehensive_cleanup.(comprehensive_cleanup, info)
info = Map.delete(info, :application_attachments)


# ── Data-capture (UDC) alignment helpers ──────────────────────────────────────
# The capture config writes a field as an atom key, a string key, a Money struct,
# a plain number or free text depending on the entry path (form, CAM import, GPT
# extraction). Nested collections likewise arrive as a list or as a single map.
# Every read below is funnelled through these normalisers so a field the user has
# filled is never reported as missing.
read_field = fn record, keys ->
  Enum.reduce_while(keys, nil, fn key, _acc ->
    value =
      cond do
        is_struct(record) or is_map(record) ->
          Map.get(record, key) ||
            (if is_atom(key), do: Map.get(record, Atom.to_string(key)), else: nil)

        true ->
          nil
      end

    # An unloaded association has to read as absent so the next key in the list is tried.
    value =
      case value do
        v when is_struct(v) ->
          if Map.has_key?(v, :__cardinality__), do: nil, else: v

        v ->
          v
      end

    if value in [nil, ""], do: {:cont, nil}, else: {:halt, value}
  end)
end

to_records = fn value ->
  case value do
    v when is_struct(v) ->
      if Map.has_key?(v, :__cardinality__), do: [], else: [v |> Map.from_struct()]

    list when is_list(list) ->
      Enum.filter(list, fn item ->
        is_map(item) or (is_struct(item) and Map.has_key?(item, :__meta__))
      end)

    %{} = record ->
      [record]

    _ ->
      []
  end
end

to_record = fn value ->
  case value do
    list when is_list(list) -> Enum.find(list, %{}, &is_map/1)
    %{} = record -> record
    _ -> %{}
  end
end

udfd_of = fn record ->
  case record do
    r when is_struct(r) or is_map(r) ->
      Map.get(r, :udfd) || Map.get(r, "udfd") || %{}

    _ ->
      %{}
  end
end

# The capture config suffixes mandatory labels with "*" and CAM templates use "**",
# so a UDF lookup has to try the bare label and both suffixed variants.
read_udf = fn udfd, labels ->
  read_field.(udfd, Enum.flat_map(labels, fn label -> [label, label <> "*", label <> "**"] end))
end

# Nested collections carry the owning entity type as a prefix
# (sole_proprietorship_kyc_info, borrower_kyc_info, …). Resolving children by suffix
# keeps every check working regardless of which applicant collection the application
# was captured under.
entity_prefixes = ["sole_proprietorship", "borrower", "company", "partnership_firm"]

read_child = fn record, suffix ->
  bare_suffix =
    try do
      [String.to_existing_atom(suffix)]
    rescue
      ArgumentError -> []
    end

  read_field.(record, Enum.map(entity_prefixes, fn prefix -> :"#{prefix}_#{suffix}" end) ++ bare_suffix ++ [suffix])
end

text_norm = fn value -> (value || "") |> to_string() |> String.trim() |> String.downcase() end

text_matches? = fn value, candidates ->
  needle = text_norm.(value)
  needle != "" and Enum.any?(candidates, fn candidate -> text_norm.(candidate) == needle end)
end

# Applicant role is not always written back as the exact "Co-Applicant" option — imports and
# older captures leave it blank on additional borrowers even though they are on the file.
is_primary_applicant? = fn sp ->
  text_matches?.(read_field.(sp, [:applicant_type]), ["Applicant", "Primary Applicant", "Borrower"])
end

is_co_applicant? = fn sp ->
  type = text_norm.(read_field.(sp, [:applicant_type]))

  cond do
    type == "" -> false
    is_primary_applicant?.(sp) -> false
    text_matches?.(read_field.(sp, [:applicant_type]), ["Co-Applicant", "Co Applicant", "Coapplicant", "Guarantor", "Secondary Applicant"]) -> true
    String.contains?(type, "co-applicant") -> true
    String.contains?(type, "co applicant") -> true
    String.contains?(type, "coapplicant") -> true
    String.contains?(type, "guarantor") -> true
    true -> false
  end
end

resolve_co_applicants = fn applicants ->
  applicant_list = applicants || []
  explicit = Enum.filter(applicant_list, is_co_applicant?)

  case explicit do
    [] ->
      if length(applicant_list) > 1 do
        primary =
          Enum.find(applicant_list, is_primary_applicant?) ||
            List.first(applicant_list)

        Enum.reject(applicant_list, fn sp -> sp == primary end)
      else
        []
      end

    records ->
      records
  end
end

resolve_applicants = fn applicants ->
  case Enum.filter(applicants || [], is_primary_applicant?) do
    [] -> case applicants || [] do
      [only] -> [only]
      [first | _rest] -> [first]
      _ -> []
    end
    records -> records
  end
end

# Capture forms record confirmations as booleans, "Yes"/"No" options or free text.
flag_true? = fn value ->
  case value do
    true -> true
    value when is_number(value) -> value > 0
    value when is_binary(value) ->
      text_norm.(value) in ["yes", "y", "true", "1", "verified", "done", "completed", "complete", "received", "available", "ok", "positive"]
    _ -> false
  end
end

# Plain numeric fields (interest rate, tenure, counts) can arrive as text. Reading them raw
# left nil or a string in an arithmetic expression: nil > 0 is true in Elixir term ordering,
# so an unfilled rate passed the guard and then raised on the division.
to_number = fn value ->
  case value do
    value when is_number(value) -> value
    value when is_binary(value) ->
      cleaned = String.replace(value, ~r/[^0-9.\-]/u, "")

      case Float.parse(cleaned) do
        {parsed, _} -> parsed
        :error -> 0
      end
    _ -> 0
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
      # Free-text and UDF amounts arrive formatted ("₹5,00,000", "12,500 /-"), so strip
      # everything that is not part of the number before parsing.
      cleaned = amount |> String.replace(~r/[^0-9.\-]/u, "")

      case Integer.parse(cleaned) do
        {int_value, ""} -> int_value
        _ ->
          case Float.parse(cleaned) do
            {float_value, _} -> trunc(float_value)
            :error -> 0
          end
      end
    _ -> 0
  end
end

attachments_present? = fn record ->
  attachments = read_field.(record, [:attachments])
  is_map(attachments) and map_size(attachments) > 0
end

# A KYC row counts as verified when the status says so, when the uploaded/attested
# UDF flag is set, or when the document itself has been attached.
kyc_verified? = fn kyc_record ->
  flag_true?.(read_field.(kyc_record, [:verification_status])) or
    flag_true?.(read_udf.(udfd_of.(kyc_record), ["Document Uploaded", "Self Attested"])) or
    attachments_present?.(kyc_record)
end

kyc_verified_any? = fn kyc_list, document_types ->
  Enum.any?(to_records.(kyc_list), fn record ->
    text_matches?.(read_field.(record, [:document_type]), document_types) and kyc_verified?.(record)
  end)
end

# Document type aliases, matched case-insensitively against the capture config's option list.
pan_documents = ["PAN"]
aadhaar_documents = ["Aadhar", "Aadhaar"]
form_60_documents = ["Form60", "Form 60"]
voter_id_documents = ["Voter ID", "Voter Id", "VoterID"]
bkyc_documents = ["Udhyam", "Udyam"]
ownership_proof_documents = [
  "Electricity Bill",
  "Telephone Bill",
  "Water Bill",
  "Broadband Bill",
  "Gas Bill",
  "Property Tax Receipt",
  "Certificate from governing body",
  "Rental agreement / Lease deed"
]

fin_info_of = fn sp ->
  raw =
    read_child.(sp, "financial_info") ||
      if is_struct(sp) or is_map(sp) do
        Map.get(sp, :sole_proprietorship_financial_info) ||
          Map.get(sp, "sole_proprietorship_financial_info")
      end

  to_record.(raw)
end

financial_infos_of = fn sp ->
  case read_child.(sp, "financial_info") ||
         (if is_struct(sp) or is_map(sp) do
            Map.get(sp, :sole_proprietorship_financial_info) ||
              Map.get(sp, "sole_proprietorship_financial_info")
          end) do
    nil -> []
    list when is_list(list) -> to_records.(list)
    rec -> to_records.(rec)
  end
end
business_infos_of = fn sp ->
  to_records.(
    read_child.(sp, "business_info") ||
      if is_struct(sp) or is_map(sp) do
        Map.get(sp, :sole_proprietorship_business_info) ||
          Map.get(sp, "sole_proprietorship_business_info")
      end
  )
end
credit_infos_of = fn sp ->
  to_records.(
    read_child.(sp, "credit_info") ||
      if is_struct(sp) or is_map(sp) do
        Map.get(sp, :sole_proprietorship_credit_info) ||
          Map.get(sp, "sole_proprietorship_credit_info")
      end
  )
end
other_income_of = fn sp -> to_records.(read_child.(fin_info_of.(sp), "other_income_and_expenses")) end
itr_records_of = fn sp -> to_records.(read_child.(fin_info_of.(sp), "itr_and_financials")) end
salary_records_of = fn sp -> to_records.(read_child.(fin_info_of.(sp), "salary")) end
bank_accounts_of = fn sp -> to_records.(read_child.(fin_info_of.(sp), "bank_accounts")) end

# Average of the monthly revenues actually captured on an other-income row.
# Averaging over three months regardless of how many were filled understates income.
monthly_revenue_of = fn record ->
  udfd = udfd_of.(record)

  amounts =
    [{"Month 1 Revenue", :month_1_revenue}, {"Month 2 Revenue", :month_2_revenue}, {"Month 3 Revenue", :month_3_revenue}]
    |> Enum.map(fn {label, struct_key} ->
      extract_amount_rupees.(read_udf.(udfd, [label]) || read_field.(record, [struct_key]))
    end)
    |> Enum.filter(fn amount -> amount > 0 end)

  case amounts do
    [] -> 0
    values -> Enum.sum(values) / length(values)
  end
end

# Monthly business expenses for an other-income row. The capture config nests these
# under sole_proprietorship_business_expenses; older payloads keep them flat or in UDF.
business_expenses_of = fn record ->
  nested = to_records.(read_child.(record, "business_expenses"))
  expense_records = if nested == [], do: [record], else: nested
  parent_udfd = udfd_of.(record)

  Enum.reduce(expense_records, 0, fn expense_record, total ->
    expense_udfd = udfd_of.(expense_record)

    total +
      Enum.reduce(1..4, 0, fn index, sum ->
        value =
          read_field.(expense_record, [:"monthly_expense_amount_#{index}"]) ||
            read_udf.(expense_udfd, ["Monthly expense amount #{index}"]) ||
            read_udf.(parent_udfd, ["Monthly expense amount #{index}"])

        sum + extract_amount_rupees.(value)
      end)
  end)
end

# PD / field-assessed income rows: units per month × price per unit, less operating expense.
pd_revenue_of = fn record ->
  udfd = udfd_of.(record)

  units =
    extract_amount_rupees.(
      read_field.(record, [:value_1]) || read_udf.(udfd, ["Per month Sale[Units/Quantity]", "Per month Sale"])
    )

  sale_price =
    extract_amount_rupees.(
      read_field.(record, [:field_2]) || read_udf.(udfd, ["Sale Price[Price per unit]", "Sale Price"])
    )

  units * sale_price
end

pd_expense_of = fn record ->
  extract_amount_rupees.(
    read_udf.(udfd_of.(record), ["Operating Expense"]) || read_field.(record, [:operating_expenses, :value_3])
  )
end

# Average monthly business credits captured in banking analysis breakdowns.
banking_credits_of = fn sp ->
  {total, count} =
    bank_accounts_of.(sp)
    |> Enum.reduce({0, 0}, fn account, acc ->
      to_records.(read_child.(account, "banking_analysis"))
      |> Enum.reduce(acc, fn analysis, acc2 ->
        (read_child.(analysis, "banking_analysis_breakdowns") || read_child.(analysis, "banking_analysis_breakdown"))
        |> to_records.()
        |> Enum.reduce(acc2, fn breakdown, {sum, rows} ->
          credit = to_record.(read_child.(breakdown, "banking_analysis_breakdown_credit"))
          amount = extract_amount_rupees.(read_field.(credit, [:business_credits, :total_credits]))
          if amount > 0, do: {sum + amount, rows + 1}, else: {sum, rows}
        end)
      end)
    end)

  if count > 0, do: total / count, else: 0
end

# Monthly income per applicant, built only from fields the capture config can populate:
# P&L EBITDA, ITR gross total income, PD income sources, kaccha-bill revenue and banking
# credits. Business income takes the lowest non-zero stream, mirroring the FOIR engine's
# min-FOIR selection, so the household figure is never more generous than FOIR.
monthly_income_of = fn sp ->
  itr_records = itr_records_of.(sp)
  other_income_records = other_income_of.(sp)

  total_business_expenses =
    Enum.reduce(other_income_records, 0, fn record, acc -> acc + business_expenses_of.(record) end)

  # ITR / P&L figures are annual and captured once per financial year, so only the
  # latest year is annualised — summing the years would multiply the income.
  latest_itr =
    itr_records
    |> Enum.sort_by(fn itr -> to_string(read_field.(itr, [:financial_year]) || "") end, :desc)
    |> List.first()
    |> then(fn record -> record || %{} end)

  pnl_monthly =
    latest_itr
    |> then(fn itr -> to_record.(read_child.(itr, "profit_and_loss_account")) end)
    |> then(fn pnl -> to_record.(read_child.(pnl, "debits")) end)
    |> then(fn debits -> extract_amount_rupees.(read_field.(debits, [:ebidta])) / 12 end)

  itr_monthly =
    latest_itr
    |> then(fn itr -> to_record.(read_child.(itr, "itr")) end)
    |> then(fn itr_detail -> extract_amount_rupees.(read_field.(itr_detail, [:gross_total_income])) / 12 end)

  pd_monthly =
    itr_records
    |> Enum.flat_map(fn itr -> to_records.(read_child.(itr, "income_sources")) end)
    |> Enum.reduce(0, fn record, acc -> acc + max(pd_revenue_of.(record) - pd_expense_of.(record), 0) end)

  kachha_monthly =
    Enum.reduce(other_income_records, 0, fn record, acc ->
      acc + max(monthly_revenue_of.(record) - business_expenses_of.(record), 0)
    end)

  banking_monthly = max(banking_credits_of.(sp) - total_business_expenses, 0)

  business_monthly =
    [pnl_monthly, itr_monthly, pd_monthly, kachha_monthly, banking_monthly]
    |> Enum.filter(fn amount -> is_number(amount) and amount > 0 end)
    |> case do
      [] -> 0
      streams -> Enum.min(streams)
    end

  other_monthly =
    Enum.reduce(other_income_records, 0, fn record, acc ->
      acc + extract_amount_rupees.(read_field.(record, [:net_monthly_income]))
    end)

  salary_monthly =
    Enum.reduce(salary_records_of.(sp), 0, fn record, acc ->
      acc + extract_amount_rupees.(read_field.(record, [:net_salary]))
    end)

  %{
    business: business_monthly,
    other: other_monthly,
    salary: salary_monthly,
    total: business_monthly + other_monthly + salary_monthly
  }
end

# ── Applicant record normalisation ────────────────────────────────────────────
# Applicant payloads reach this script in several shapes: schema structs, atom-keyed maps
# or string-keyed maps (CAM / extraction imports), with the nested collections prefixed by
# whichever entity type they were captured under (borrower_kyc_info, company_credit_info …).
# Every applicant is rewritten once here into an atom-keyed map using the
# sole_proprietorship_* names, so the checks further down read the captured data instead of
# silently missing it. Amount/date structs and the free-text UDF and attachment maps are
# passed through untouched, since their keys are data rather than field names.
canonical_key = fn key ->
  name = to_string(key)

  canonical =
    Enum.reduce(["borrower", "company", "partnership_firm"], name, fn prefix, acc ->
      if String.starts_with?(acc, prefix <> "_"),
        do: "sole_proprietorship_" <> String.replace_prefix(acc, prefix <> "_", ""),
        else: acc
    end)

  try do
    String.to_existing_atom(canonical)
  rescue
    ArgumentError -> key
  end
end

opaque_keys = [:udfd, :attachments, :meta, :metadata, :__meta__]

normalize_value = fn normalize_value, value ->
  if is_struct(value) do
    if Map.has_key?(value, :__cardinality__) do
      nil
    else
      if Map.has_key?(value, :__meta__) do
        normalize_value.(normalize_value, value |> Map.from_struct() |> Map.drop([:__meta__]))
      else
        value
      end
    end
  else
    case value do
      v when is_map(v) ->
        Enum.reduce(v, %{}, fn {key, child}, acc ->
          new_key = canonical_key.(key)
          new_child = if new_key in opaque_keys, do: child, else: normalize_value.(normalize_value, child)
          Map.put(acc, new_key, new_child)
        end)

      v when is_list(v) ->
        Enum.map(v, fn item -> normalize_value.(normalize_value, item) end)

      v ->
        v
    end
  end
end

normalize_records = fn value ->
  value
  |> to_records.()
  |> Enum.map(fn record ->
    case record do
      v when is_struct(v) ->
        if Map.has_key?(v, :__meta__) do
          normalize_value.(normalize_value, v |> Map.from_struct() |> Map.drop([:__meta__]))
        else
          normalize_value.(normalize_value, v |> Map.from_struct())
        end

      %{} = map ->
        normalize_value.(normalize_value, map)

      _ ->
        nil
    end
  end)
  |> Enum.filter(&is_map/1)
end

# Read a top-level application association directly off the struct/map. read_field turns
# NotLoaded into nil, which made a preloaded applicant list look empty.
app_assoc = fn app, key ->
  cond do
    is_struct(app) -> Map.get(app, key)
    is_map(app) -> Map.get(app, key) || Map.get(app, Atom.to_string(key))
    true -> nil
  end
end

# Same loading pattern as the working Housing Finance / UBL BRE configs: direct
# Map.get on the application struct, with NotLoaded treated as absent.
assoc_loaded_list = fn app, key ->
  case app_assoc.(app, key) do
    nil ->
      []

    list when is_list(list) ->
      list

    %_{} = assoc ->
      if Map.has_key?(assoc, :__cardinality__), do: [], else: [assoc]

    single when is_map(single) ->
      [single]

    single when is_struct(single) ->
      [single]

    _ ->
      []
  end
end

read_app_record = fn app, key ->
  case app_assoc.(app, key) do
    v when is_struct(v) ->
      if Map.has_key?(v, :__cardinality__), do: %{}, else: v

    list when is_list(list) ->
      List.first(list) || %{}

    %{} = m ->
      m

    _ ->
      %{}
  end
end
# The application itself can arrive atom-keyed or string-keyed, so resolve it through
# the same tolerant read used elsewhere instead of assuming atom keys only.
application =
  case info do
    %{application: app} when not is_nil(app) -> app
    %{"application" => app} when not is_nil(app) -> app
    _ -> %{}
  end

sole_proprietorships =
  [:sole_proprietorships, :borrowers, :companies, :partnership_firms]
  |> Enum.flat_map(fn key -> assoc_loaded_list.(application, key) end)
  |> Enum.uniq_by(fn sp ->
    read_field.(sp, [:id]) || text_norm.(read_field.(sp, [:name])) || :erlang.phash2(sp)
  end)

normalize_record = fn value -> to_record.(normalize_value.(normalize_value, to_record.(value))) end

read_loan_requirement = fn app ->
  read_app_record.(app, :loan_requirement)
end

loan_requirement_filled? = fn lr ->
  lr not in [%{}, nil] and
    Enum.any?(
      [
        read_field.(lr, [:applied_loan_amount]),
        read_field.(lr, [:applied_loan_tenure]),
        read_field.(lr, [:applied_loan_interest]),
        read_field.(lr, [:end_use]),
        read_field.(lr, [:loan_type]),
        read_field.(lr, [:sub_product]),
        read_udf.(udfd_of.(lr), ["Product"]),
        read_udf.(udfd_of.(lr), ["Sub Product"])
      ],
      fn value -> value not in [nil, ""] end
    )
end

loan_requirement = read_loan_requirement.(application)
sanction_details = read_app_record.(application, :sanction_details)

cm_average_bank_balance = 100_000
pf_average_bank_balance = 100_000
sp_average_bank_balance = 100_000
sales_threshold = 10_000
credit_score = 725
avg_monthly_credits = 10
avg_monthly_debits = 5
account_balance_threshold = 50_000
loan_amount_limiter = 500_000
# End-use gate: fail only on clearly non-permissible wording (Credit Policy Section 4 purpose / declared use).
illegal_loan_purpose? = fn eu ->
  p = (eu || "") |> to_string() |> String.downcase()
  Regex.match?(~r/(illegal|speculative|betting|gambling|hawala|money laundering)/, p)
end

bkyc_list = ["Udhyam"]

# Util functions - TODO - move to code base
# Converts money struct to amount value
return_amount = fn x ->
  case x do
    nil -> 0
    %{amount: val} when is_number(val) -> val / 100
    %{amount: val} when is_nil(val) -> 0
    # CAM / extraction paths deliver the same field as a plain number or formatted text,
    # which used to be read as zero.
    val when is_number(val) -> val
    val when is_binary(val) ->
      case Float.parse(String.replace(val, ~r/[^0-9.\-]/u, "")) do
        {parsed, _} -> parsed
        :error -> 0
      end
    _ -> 0
  end
end

# Loan amount converted from money struct. The loan requirement may be absent, string-keyed
# or hold the amount as a plain number, so read it through the normaliser.
loan_amount =
  loan_requirement
  |> read_field.([:applied_loan_amount])
  |> return_amount.()

# Dates reach this script as Date structs from the forms but as ISO strings or timestamps
# from CAM / extraction imports, so every date read is funnelled through this converter
# instead of being handed straight to Date.diff.
to_date = fn value ->
  case value do
    %Date{} = date -> date
    %DateTime{} = datetime -> DateTime.to_date(datetime)
    %NaiveDateTime{} = naive -> NaiveDateTime.to_date(naive)
    value when is_binary(value) ->
      trimmed = String.trim(value)

      case Date.from_iso8601(trimmed) do
        {:ok, date} -> date
        _ ->
          case NaiveDateTime.from_iso8601(trimmed) do
            {:ok, naive} -> NaiveDateTime.to_date(naive)
            _ -> nil
          end
      end
    _ -> nil
  end
end

# Date difference from today
date_diff_today = fn
  x ->
    case to_date.(x) do
      nil -> 0
      date -> Date.diff(Date.utc_today(), date)
    end
end

# Date difference between 2 dates
date_diff = fn
  x, y ->
    case {to_date.(x), to_date.(y)} do
      {nil, _} -> 0
      {_, nil} -> 0
      {from, to} -> Date.diff(to, from)
    end
end

# Calculate Age from birthday
calculate_age = fn
  x ->
    case to_date.(x) do
      nil -> 0
      date -> ((Date.diff(Date.utc_today(), date)) / 365) |> floor
    end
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

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy ref. (HL/LAP)"]

summary_title_with_deviation = summary_title ++ ["Deviation Status", "Comments"]

application_attachment_export = :file_download

application_export_files =
  Enum.reduce(read_field.(application, [:attachments]) || %{}, %{}, fn {key, attachment_item}, acc ->
    file_key = Map.get(attachment_item, "s3_path", key)
    if is_nil(file_key), do: acc, else: Map.put(acc, file_key, attachment_item)
  end)

merge_attachments = fn records, acc ->
  Enum.reduce(to_records.(records), acc, fn record, merged ->
    attachments = read_field.(record, [:attachments])
    if is_map(attachments), do: Map.merge(merged, attachments), else: merged
  end)
end

demographics_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  merge_attachments.(read_child.(sp, "kyc_info"), acc)
end)

banking_income_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  financial_info = to_record.(read_child.(sp, "financial_info"))
  bank_accounts = to_records.(read_child.(financial_info, "bank_accounts"))

  banking_files = merge_attachments.(bank_accounts, acc)

  banking_files = Enum.reduce(bank_accounts, banking_files, fn ba, a ->
    merge_attachments.(read_child.(ba, "banking_analysis"), a)
  end)

  ["itr_and_financials", "salary", "other_income_and_expenses"]
  |> Enum.reduce(banking_files, fn suffix, a ->
    merge_attachments.(read_child.(financial_info, suffix), a)
  end)
end)

business_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  acc = merge_attachments.(read_child.(sp, "business_info"), acc)
  merge_attachments.(read_child.(sp, "verification_details"), acc)
end)

credit_bureau_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  merge_attachments.(read_child.(sp, "credit_info"), acc)
end)


# Four-state Status column (shared across BRE table summaries).
# UI colours (Tailwind / DaisyUI badges): Pass → green (badge-success); Missing & Deviation → orange/amber (badge-warning);
# Fail → red (badge-error). Other blocks in this file (CAM empties, checklist “Verified/Pending”) use ad-hoc badges and are not this model.
bre_status_missing = ["badge-warning", "Incomplete"]
bre_status_pass = ["badge-success", "Pass"]
bre_status_fail = ["badge-error", "Fail"]
bre_status_deviation = ["badge-warning", "Deviation"]

summary_row_status = fn row -> Enum.at(row, 2) end

deviations_raw = read_field.(application, [:deviations])

pre_sanction_deviation_rows =
  case deviations_raw do
    nil -> []
    list when is_list(list) -> list
    m when is_map(m) -> [m]
    _ -> []
  end

# Match BRE/Action (first column) to deviations[].reason; append disposition for CAM summary.
enrich_summary_row_with_deviation = fn row, devs ->
  normalize_key = fn value ->
    value
    |> to_string()
    |> String.downcase()
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  comparable_key = fn value ->
    normalized = normalize_key.(value)

    normalized
    |> String.replace(~r/\s*-\s*(applicant|co-applicant)\b.*/i, "")
    |> String.trim()
  end

  bre_action = List.first(row)
  bre_action_norm = normalize_key.(bre_action)
  bre_action_comp = comparable_key.(bre_action)

  matched =
    Enum.find(devs || [], fn dev ->
      v = Map.get(dev, :reason) || Map.get(dev, "reason")

      if v in [nil, ""] do
        false
      else
        v_norm = normalize_key.(v)
        v_comp = comparable_key.(v)

        v_norm == bre_action_norm or
          v_comp == bre_action_comp or
          String.contains?(bre_action_norm, v_norm) or
          String.contains?(v_norm, bre_action_norm) or
          String.contains?(bre_action_comp, v_comp) or
          String.contains?(v_comp, bre_action_comp)
      end
    end)

  case matched do
    nil ->
      row ++ ["—", "—"]

    rec ->
      ds = Map.get(rec, :review_status) || Map.get(rec, "review_status")
      dc = Map.get(rec, :reviewer_comments) || Map.get(rec, "reviewer_comments")

      ds_out =
        case ds do
          nil -> "Pending"
          "" -> "Pending"
          x -> to_string(x)
        end

      dc_out =
        case dc do
          nil -> "—"
          "" -> "—"
          x ->
            s = to_string(x)
            if String.length(s) > 80, do: String.slice(s, 0, 77) <> "...", else: s
        end

      row ++ [ds_out, dc_out]
  end
end

# Canonical option list for reason / "Deviation Related to" (keep in sync with deviations_udl + BRE join text).
deviation_related_to_options_by_type_pre_sanction = %{
  "DEMOGRAPHICS-OVERALL" => [
    "Identity & Address Proof",
    "Age Validation",
    "Gender & Co-Applicant",
    "Resi Ownership",
    "Minimum Household Income"
  ],
  "CREDIT BUREAU-OVERALL (per-applicant — match exact name in table)" => [
    "Credit Score(CIBIL) - Applicant",
    "Credit Score(CIBIL) - Co-Applicant",
    "Credit Score(Equifax) - Applicant",
    "Credit Score(Equifax) - Co-Applicant",
    "Credit Score(CRIF) - Applicant",
    "Credit Score(CRIF) - Co-Applicant",
    "Credit Score - Applicant",
    "Credit Score - Co-Applicant",
    "Credit Overdue - Applicant",
    "Credit Overdue - Co-Applicant",
    "DPD 30+ (Last 12 Months) - Applicant",
    "DPD 30+ (Last 12 Months) - Co-Applicant",
    "DPD 90+ (Last 2 Years) - Applicant",
    "DPD 90+ (Last 2 Years) - Co-Applicant"
  ],
  "BANKING-OVERALL" => [
    "Bank Account Verification",
    "Average Banking Balance (ABB)",
    "Average Banking Credits (ABC)",
    "Cash Flow Assessment",
    "Net Cash Flow",
    "Net Monthly Income",
    "Transaction Activity",
    "EMI/Chq Bounce Check 1",
    "EMI/Chq Bounce Check 2",
    "Surrogate — Bank Vintage",
    "Surrogate — EMI vs ABB",
    "Surrogate — Bank Account Count"
  ],
  "BUSINESS AND REFERENCES" => [
    "Income Documentation",
    "BKYC",
    "Income Assessment",
    "Industry Margin",
    "Agri Income Stream",
    "Net Monthly Income Validation",
    "Business Premises",
    "Business Vintage",
    "Total Business Stability",
    "Cash Salary",
    "Loan Purpose Verification",
    "Max Unsecured Leverage",
    "Verify Loan requirements"
  ],
  "LOAN REQUIREMENT ASSESSMENT" => [
    "Product",
    "Sub Product",
    "Loan Amount",
    "Tenure",
    "Interest Rate"
  ],
  "PRODUCT & LOAN STRUCTURING (Property BRE)" => [
    "Product Type",
    "Sub-Product",
    "Min Loan Amount",
    "Max Loan Amount",
    "Tenure Range",
    "Balance Transfer LTV",
    "Plot+Construction Timeline Rule"
  ],
  "PROPERTY ELIGIBILITY & HAZARD FLAGS" => [
    "Property Type",
    "Residential Property Only",
    "Land Use Approval",
    "Negative Property Check",
    "Property Access",
    "Property Identification Match"
  ],
  "TECHNICAL APPRAISAL" => [
    "Legal Clearance",
    "Technical Approval",
    "Structural Soundness",
    "Property Age",
    "Plan Compliance",
    "Technical Deviation Classification",
    "Dual Technical Visit"
  ],
  "VALUATION & LTV" => [
    "Valuation Basis",
    "Conservative Valuation Principle",
    "Second Valuation Trigger",
    "Second Valuation Completion",
    "Final Valuation Considered",
    "Marketability & Resale",
    "LAP — Minimum Property Value",
    "LTV — Policy Grid",
    "LTV Check",
    "LTV vs Agreement Value"
  ],
  "FOIR — result (calculation card params)" => [
    "INCOME ASSESSMENT (selected stream)",
    "TOTAL INCOME CONSIDERED FOR FOIR",
    "POLICY FOIR CEILING (monthly income band)",
    "FIXED OBLIGATIONS FOR FOIR",
    "EMI FOR PROPOSED LOAN",
    "SUM OF OBLIGATION AND EMI",
    "FOIR %"
  ],
  "Turnover Summary (calculation card param)" => [
    "Gross Assessed Annual Turnover"
  ],
  "Cash Flows After Obligations (calculation card params)" => [
    "Total Income (Considered for FOIR)",
    "Fixed EMI Obligations",
    "EMI for Proposed Loan",
    "Personal Expenses",
    "Cash Flow"
  ],
  "DIR — Debt Income Ratio (calculation card params)" => [
    "Approved EMI (Proposed Loan)",
    "Fixed EMI Obligations (Existing)",
    "Household / Personal Expenses",
    "Total Income (for DIR)",
    "DIR %",
    "Max DIR (Policy)"
  ],
  "Income Assessment — Applicant Consolidation (calculation card params)" => [
    "Total Household Income (all applicants, pm)",
    "Income Considered for FOIR (selected stream)",
    "Income Considered for DIR"
  ],
  "LTV — Calculation Detail (calculation card params)" => [
    "Product / Sub-Product",
    "Realizable Value 1 (Primary Valuer)",
    "Realizable Value 2 (Second Valuer)",
    "Final Valuation Considered (Lower-of Rule)",
    "Transaction / Agreement Value (HL Purchase)",
    "Sanctioned / Applied Loan Amount",
    "Applicable LTV Grid (Policy)",
    "Computed LTV %",
    "Permissible LTV % (Policy Cap)",
    "Max Eligible Loan at Policy LTV"
  ]
}

deviation_type_options_pre_sanction = [
  "DEMOGRAPHICS-OVERALL",
  "CREDIT BUREAU-OVERALL (per-applicant — match exact name in table)",
  "BANKING-OVERALL",
  "BUSINESS AND REFERENCES",
  "LOAN REQUIREMENT ASSESSMENT",
  "PRODUCT & LOAN STRUCTURING (Property BRE)",
  "PROPERTY ELIGIBILITY & HAZARD FLAGS",
  "TECHNICAL APPRAISAL",
  "VALUATION & LTV",
  "FOIR — result (calculation card params)",
  "Turnover Summary (calculation card param)",
  "Cash Flows After Obligations (calculation card params)",
  "DIR — Debt Income Ratio (calculation card params)",
  "Income Assessment — Applicant Consolidation (calculation card params)",
  "LTV — Calculation Detail (calculation card params)"
]

deviation_related_to_options_pre_sanction =
  Enum.flat_map(deviation_type_options_pre_sanction, fn type ->
    Map.get(deviation_related_to_options_by_type_pre_sanction, type, [])
  end)

deviation_related_to_options_for_type_pre_sanction = fn type ->
  normalized_type =
    case type do
      nil -> nil
      "" -> nil
      v when is_binary(v) -> String.trim(v)
      v -> to_string(v) |> String.trim()
    end

  case normalized_type do
    nil -> deviation_related_to_options_pre_sanction
    t -> Map.get(deviation_related_to_options_by_type_pre_sanction, t, deviation_related_to_options_pre_sanction)
  end
end

# Pre-sanction deviation capture (BRE CAM action row). Keep in sync with same block in udc.exs.
pre_sanction_deviation_lr_field_names_bre = [
  :type,
  :reason,
  :comments,
  :level
]

pre_sanction_deviation_lr_udf_defs_bre = [
  %{
    "name" => "type",
    "type" => "options",
    "prompt" => "Select deviation type",
    "options" => deviation_type_options_pre_sanction
  },
  %{
    "name" => "reason",
    "type" => "options",
    "prompt" =>
      "Select the BRE check this deviation relates to. For per-applicant rows (Credit Score, DPD, Credit Overdue, Negative/Caution Profile) the option text must match the exact applicant name shown in the BRE table — type it manually if the exact variant is not in this list.",
    "options" => deviation_related_to_options_pre_sanction
  },
  %{"name" => "comments", "type" => "text"},
  %{
    "name" => "level",
    "type" => "options",
    "prompt" => "Select level",
    "options" => [
      "L1 – Branch / Sales Manager",
      "L2 – Region / Credit Manager",
      "L3 – Central / Credit Head"
    ]
  }
]


pre_sanction_deviation_raising_ast_bre = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    deviations_raw =
      Map.get(application, :deviations) ||
        Map.get(application, "deviations")

    deviation_related_to_options_by_type =
      unquote(Macro.escape(deviation_related_to_options_by_type_pre_sanction))

    default_reason_options =
      unquote(Macro.escape(deviation_related_to_options_pre_sanction))

    reason_options_for_type = fn type ->
      normalized_type =
        case type do
          nil -> nil
          "" -> nil
          v when is_binary(v) -> String.trim(v)
          v -> to_string(v) |> String.trim()
        end

      case normalized_type do
        nil -> default_reason_options
        t -> Map.get(deviation_related_to_options_by_type, t, default_reason_options)
      end
    end

    deviation_udv = fn changeset ->
      changeset_with_required =
        Enum.reduce(
          unquote(Macro.escape(pre_sanction_deviation_lr_field_names_bre)),
          changeset,
          fn field_name, acc ->
            v = Ecto.Changeset.get_field(acc, field_name)

            if v in [nil, "", []] do
              Ecto.Changeset.add_error(acc, field_name, to_string(field_name) <> " is required")
            else
              acc
            end
          end
        )

      selected_type = Ecto.Changeset.get_field(changeset_with_required, :type)
      selected_reason = Ecto.Changeset.get_field(changeset_with_required, :reason)
      allowed_reasons = reason_options_for_type.(selected_type)

      validated_changeset =
        if selected_reason in [nil, ""] or selected_reason in allowed_reasons do
          changeset_with_required
        else
          Ecto.Changeset.add_error(
            changeset_with_required,
            :reason,
            "reason must match selected deviation type"
          )
        end

      existing_udfd = Ecto.Changeset.get_field(validated_changeset, :udfd) || %{}
      scoped_udfd = Map.put(existing_udfd, "scope", "pre_sanction")
      Ecto.Changeset.put_change(validated_changeset, :udfd, scoped_udfd)
    end

    records =
      case deviations_raw do
        nil -> []
        list when is_list(list) -> list
        record when is_map(record) -> [record]
        _ -> []
      end
      |> Enum.filter(fn rec ->
        rec_udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
        scope = Map.get(rec_udfd, "scope") || Map.get(rec_udfd, :scope)
        scope == "pre_sanction"
      end)

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    field_val = fn rec, atom, str ->
      format_text.(Map.get(rec, atom) || Map.get(rec, str))
    end

    pre_sanction_deviation_udf_defs = unquote(Macro.escape(pre_sanction_deviation_lr_udf_defs_bre))

    pre_sanction_deviation_layout =
      [
        [
          "type",
          "Deviation Type",
          ["options", unquote(Macro.escape(deviation_type_options_pre_sanction))]
        ],
        [
          "reason",
          "Deviation Related to",
          ["options", unquote(Macro.escape(deviation_related_to_options_pre_sanction))]
        ],
        ["comments", "Deviation[Description]", "text"],
        [
          "level",
          "Level",
          [
            "options",
            [
              "L1 – Branch / Sales Manager",
              "L2 – Region / Credit Manager",
              "L3 – Central / Credit Head"
            ]
          ]
        ],
        ["attachments", "Attachments", "files"]
      ]

    table_form =
      [
        "table_form",
        %{
          title: "Pre-Sanction Deviations",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{label: "Deviation Type", render: fn rec -> field_val.(rec, :type, "type") end},
            %{label: "Deviation Related to", render: fn rec -> field_val.(rec, :reason, "reason") end},
            %{label: "Deviation (Description)", render: fn rec -> field_val.(rec, :comments, "comments") end},
            %{label: "Level", render: fn rec -> field_val.(rec, :level, "level") end},
            AttachmentHelpers.column("deviations")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DeviationsLive.FormComponent,
              inner_id:
                "deviations-pre-sanction-" <>
                  to_string(application.id || :new) <>
                  "-" <> Integer.to_string(System.unique_integer([:positive])),
              layout_key: "deviations",
              layout: pre_sanction_deviation_layout,
              module_assigns: %{
                application_id: application.id,
                udv: deviation_udv,
                udf: pre_sanction_deviation_udf_defs
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id,
                  udv: deviation_udv,
                  udf: pre_sanction_deviation_udf_defs
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  deviations: rec,
                  deviation: rec,
                  udv: deviation_udv,
                  udf: pre_sanction_deviation_udf_defs
                }
              }
            end
          }
        }
      ]

    content_items =
      [
        [
          "text",
          "Use New to add one deviations row per BRE deviation (multiple rows allowed). Select type first, then capture reason (BRE row), description, and level.",
          [class: "text-xs text-gray-500 pb-2"]
        ],
        table_form
      ]

    [
      [
        "deviations-pre-sanction",
        ["text", "Pre-Sanction Deviations"],
        [
          "multi",
          content_items
        ]
      ]
    ]
  end
end

# Create Sole Proprietorship AST for DEMOGRAPHICS
create_sole_prop_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = Map.get(application, :sole_proprietorships, []) || []

    table_form =
      [
        "table_form",
        %{
          title: "Sole Proprietorships",
          records: sole_props,
          row_id: fn record ->
            record_id =
              Map.get(record, :id) ||
                Map.get(record, "id") ||
                Map.get(record, :uuid) ||
                Map.get(record, "uuid") ||
                Map.get(record, :temp_id) ||
                Map.get(record, "temp_id")

            record_id
            |> case do
              nil -> to_string(System.unique_integer([:positive]))
              other -> to_string(other)
            end
          end,
          columns: [
            %{label: "Name(Applicant Type)", render: fn record ->
                name = Map.get(record, :name) ||
                       Map.get(record, "name") ||
                       "-"

                applicant_type = Map.get(record, :applicant_type) ||
                                 Map.get(record, "applicant_type")

                case {name, applicant_type} do
                  {"-", _} -> "-"
                  {name_val, nil} -> name_val
                  {name_val, type} -> name_val <> " (" <> to_string(type) <> ")"
                end
              end},
            %{label: "Mobile", render: fn record ->
                Map.get(record, :mobile_number) ||
                  Map.get(record, "mobile_number") ||
                  "-"
              end},
            %{label: "Gender", render: fn record ->
                Map.get(record, :gender) ||
                  Map.get(record, "gender") ||
                  "-"
              end},
            %{label: "Age", render: fn record ->
                calculate_age = fn dob ->
                  case dob do
                    %Date{} = date ->
                      today = Date.utc_today()
                      age = Date.diff(today, date) / 365.25
                      trunc(age)
                    date_string when is_binary(date_string) ->
                      case Date.from_iso8601(date_string) do
                        {:ok, date} ->
                          today = Date.utc_today()
                          age = Date.diff(today, date) / 365.25
                          trunc(age)
                        _ -> nil
                      end
                    _ -> nil
                  end
                end

                dob = Map.get(record, :dob) ||
                      Map.get(record, "dob") ||
                      Map.get(record, :date_of_birth) ||
                      Map.get(record, "date_of_birth")

                case dob do
                  nil ->
                    # Fallback to age if DOB is not available
                    Map.get(record, :age) ||
                      Map.get(record, "age") ||
                      "-"
                  dob_value ->
                    calculated_age = calculate_age.(dob_value)
                    case calculated_age do
                      nil -> "-"
                      age -> to_string(age)
                    end
                end
              end},
            %{label: "Relationship with Applicant", render: fn record ->
                Map.get(record, :relationship_with_applicant) ||
                  Map.get(record, "relationship_with_applicant") ||
                  "-"
            end},
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorships")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SoleProprietorship.SoleProprietorshipLive.FormComponent,
              inner_id: "sole-proprietorship-" <> to_string(application.id || :new),
              layout_key: "sole_proprietorships",
              module_assigns: %{
                application_id: application.id
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  sole_proprietorship: record
                }
              }
            end
          }
        }
      ]

    [
      [
        "create_sp",
        ["text", "Create Sole Proprietorship"],
        [
          "multi",
          [
            ["text", "Review existing sole proprietorships and add or edit records.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

# Serialize the create sole prop AST
create_sole_prop_encoded = create_sole_prop_ast |> Macro.to_string() |> Base.encode64()

# Bank Info AST for BANKING-OVERALL
sole_prop_bank_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = sp.id || :new
        tab_id = to_string(sp_id)

        financial_info =
          case Map.get(sp, :sole_proprietorship_financial_info) do
            list when is_list(list) -> List.first(list)
            %{} = info -> info
            _ -> nil
          end

        financial_info_id = financial_info && financial_info.id

        bank_accounts =
          case financial_info do
            nil -> []
            info ->
              case Map.get(info, :sole_proprietorship_bank_accounts) do
                list when is_list(list) -> list
                %{} = account -> [account]
                _ -> []
              end
          end

        table_form =
          [
            "table_form",
            %{
              title: "Bank Accounts",
              records: bank_accounts,
              row_id: &(&1.id),
              columns: [
                %{label: "Bank", render: fn record -> record.bank_name || "-" end},
                %{label: "Account Number", render: fn record -> record.account_number || "-" end},
                %{label: "Type", render: fn record -> record.account_type || "-" end},
                %{label: "Repayment?", render: fn record -> if(record.repayment_account, do: "Yes", else: "No") end},
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_bank_accounts")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.FormComponent,
                  inner_id: "bank-account-" <> tab_id,
                  layout_key: "sole_proprietorship_bank_accounts",
                  module_assigns: %{
                    sole_proprietorship_id: sp.id,
                    sole_proprietorship_name: sp.name,
                    sole_proprietorship_financial_info_id: financial_info_id
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: sp.id,
                      sole_proprietorship_name: sp.name,
                      sole_proprietorship_financial_info_id: financial_info_id
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: sp.id,
                      sole_proprietorship_name: sp.name,
                      sole_proprietorship_financial_info_id: financial_info_id,
                      sole_proprietorship_bank_account: record
                    }
                  }
                end
              }
            }
          ]

        table_section =
          [
            "multi",
            [
              ["text", "Review and manage bank account details for this sole proprietorship.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]

        [
          "bank-accounts-" <> tab_id,
          ["text", sp.name || "Sole Proprietor"],
          table_section
        ]
      end)
      |> case do
        [] ->
          [[
            "no-bank-info",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding banking information."]
          ]]

        data ->
          data
      end

    [["sole-prop-bank", ["text", "Banking Information"], ["tabs", tabs]]]
  end
end

# Serialize the bank info AST
sole_prop_bank_info_encoded = sole_prop_bank_info_ast |> Macro.to_string() |> Base.encode64()

# Credit Info AST for form actions
sole_prop_credit_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = sp.id || :new
        tab_id = to_string(sp_id)

        credit_infos =
          case Map.get(sp, :sole_proprietorship_credit_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        table_form =
          [
            "table_form",

            %{
              title: "Credit Information",
              records: credit_infos,
              row_id: &(&1 && (&1.id || Map.get(&1, "id")) || to_string(System.unique_integer([:positive]))),
              columns: [
                %{label: "Bureau", render: fn record -> Map.get(record, :credit_bureau) || Map.get(record, "credit_bureau") || "-" end},
                %{label: "Score", render: fn record -> Map.get(record, :credit_score) || Map.get(record, "credit_score") || "-" end},
                %{label: "Score Date", render: fn record ->
                    case Map.get(record, :scored_score_date) || Map.get(record, "scored_score_date") do
                      nil -> "-"
                      date -> Date.to_string(date)
                    end
                  end},
                  %{label: "Consent", render: fn record ->
                    # Check atom key first, fallback to string key only if atom key is nil
                    value = case record.udfd do
                      %{} = udfd -> Map.get(udfd, "Consent to share credit information")
                      _ -> nil
                    end
                    value = value || Map.get(record, "Consent to share credit information")
                    case value do
                      true -> "Yes"
                      false -> "No"
                      nil -> "-"
                      other -> to_string(other)
                    end
                end},
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_credit_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.CreditInfoLive.FormComponent,
                  inner_id: "credit-info-" <> tab_id,
                  layout_key: "sole_proprietorship_credit_info",
                  module_assigns: %{
                    sole_proprietorship_id: sp.id,
                    sole_proprietorship_name: sp.name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{}
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      credit_info: record
                    }
                  }
                end
              }
            }
          ]

        section =
          [
            "multi",
            [
              ["text", "Capture bureau pulls, scores, and consent history for this proprietor.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]

        [
          "credit-info-" <> tab_id,
          ["text", sp.name || "Sole Proprietor"],
          section
        ]
      end)
      |> case do
        [] ->
          [[
            "no-credit-info",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding credit information."]
          ]]

        data ->
          data
      end

    [["sole-prop-credit", ["text", "Credit Information"], ["tabs", tabs]]]
  end
end

# Serialize the credit info AST
sole_prop_credit_info_encoded = sole_prop_credit_info_ast |> Macro.to_string() |> Base.encode64()

full_application_export_ast = quote do
  fn application, user ->
    export_documents_config =
      try do
        Dash.Automation.Helpers.DocumentExportHelper.export_documents_config(application, user, [])
      rescue
        UndefinedFunctionError -> nil
      end

    export_documents_config =
      case export_documents_config do
        nil -> ["download_link", [["zip", "application.zip", []]]]
        cfg -> cfg
      end

    [
      [
        "export_application",
        ["text", "Export Full Application"],
        [
          "multi",
          [
            [
              "text",
              "Complete application export with all documents and data sections.",
              [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
            ],
            [
              "live_component",
              %{
                module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                id: "full-export-" <> to_string(application.id || "") <> "-" <> Ecto.UUID.generate(),
                export_documents_config: export_documents_config
              }
            ]
          ]
        ]
      ]
    ]
  end
end

full_application_export_encoded = full_application_export_ast |> Macro.to_string() |> Base.encode64()

validate_bre_action_encoded = fn name, encoded ->
  cond do
    is_nil(encoded) or encoded == "" ->
      raise ArgumentError, "#{name} is nil or empty — form action will fail at runtime"

    true ->
      decoded = Base.decode64!(encoded)
      _ = Code.compile_string(decoded)
      :ok
  end
end

validate_bre_action_encoded.("create_sole_prop_encoded", create_sole_prop_encoded)
validate_bre_action_encoded.("sole_prop_bank_info_encoded", sole_prop_bank_info_encoded)
validate_bre_action_encoded.("sole_prop_credit_info_encoded", sole_prop_credit_info_encoded)
validate_bre_action_encoded.("full_application_export_encoded", full_application_export_encoded)

pre_sanction_deviation_raising_encoded =
  pre_sanction_deviation_raising_ast_bre |> Macro.to_string() |> Base.encode64()

validate_bre_action_encoded.("pre_sanction_deviation_raising_encoded", pre_sanction_deviation_raising_encoded)

pre_sanction_deviation_bre_capture_rows = [
  [
    "Record pre-sanction deviations",
    "Open the Action",
    ["badge-info", "Action"],
    ["form", "Raise/Record Deviation", pre_sanction_deviation_raising_encoded],
    "Pre-Sanction Deviation (deviations)"
  ]
]

sp_demographics = []
sp_banking = []
sp_business = []
sp_income = []
net_income = 0
obligations = 0

# Applicant-scoped checks (KYC, BKYC, ownership proof, income documents) run on records
# marked as the applicant. When no record carries that selection yet, every captured record
# is assessed instead — otherwise those checks silently disappear from the summary rather
# than reporting on the data that has been filled.
sp_applicant_list = resolve_applicants.(sole_proprietorships)

# Income, obligations and expenses are assessed on the household, so every captured
# applicant counts. Restricting these to applicant_type == "Applicant" dropped every
# co-applicant's salary, EMIs and expenses while still counting their business income.
income_assessment_sps = sole_proprietorships || []

# Immediate family relationships, mirroring the relationship options offered by the
# data-capture config (in-laws and grandparents included) so a valid selection there
# is never reported as an invalid co-applicant relationship.
immediate_family = [
  "Parent", "Child", "Spouse", "Sibling", "Wife", "Husband",
  "Mother", "Father", "Son", "Daughter", "Brother", "Sister",
  "Father-in-law", "Mother-in-law", "Daughter-in-law", "Son-in-law",
  "Brother-in-law", "Sister-in-law", "Grand Mother", "Grand Father"
]

relationship_valid? = fn relationship ->
  rel = text_norm.(relationship)

  rel not in ["", "self"] and
    Enum.any?(immediate_family, fn family -> text_norm.(family) == rel end)
end

# Gender and Co-Applicant Relationship Check (executed once, not per sole_proprietorship)
household_borrowers = sole_proprietorships || []
co_applicants = resolve_co_applicants.(household_borrowers)

# Multiple borrowers on the file means a co-applicant is present even when applicant_type
# was never written back on the additional records.
has_co_applicant? = length(co_applicants) > 0 or length(household_borrowers) > 1

# Check for female applicant/co-applicant
has_female =
  Enum.any?(household_borrowers, fn x ->
    String.contains?(text_norm.(read_field.(x, [:gender])), "female")
  end)

# Check co-applicant relationships (explicit or inferred additional borrowers)
valid_relationship =
  Enum.any?(co_applicants, fn co_app ->
    relationship_valid?.(read_field.(co_app, [:relationship_with_applicant, :relationship_with_borrower]))
  end)

gender_coapplicant_result = cond do
  # All conditions met
  has_co_applicant? and has_female and valid_relationship ->
    [["Gender & Co-Applicant",
      "All Requirements Met",
      bre_status_pass,
      "Female applicant and valid co-applicant relationship verified",
      "Co-Applicant Required Section"]]

  # No co-applicant
  not has_co_applicant? ->
    [["Gender & Co-Applicant",
      "Missing Co-Applicant",
      bre_status_missing,
      "Co-applicant is mandatory",
      "Co-Applicant Required Section"]]

  # No female applicant/co-applicant
  not has_female ->
    [["Gender & Co-Applicant",
      "No Female Applicant",
      bre_status_deviation,
      "At least one female applicant/co-applicant required",
      "Co-Applicant Required Section"]]

  # Invalid relationship
  not valid_relationship ->
    [["Gender & Co-Applicant",
      "Invalid Co-Applicant Relationship",
      bre_status_deviation,
      "Co-applicant must be an immediate family member",
      "Co-Applicant Required Section"]]

  # Catch all other cases
  true ->
    [["Gender & Co-Applicant",
      "Requirements Not Met",
      bre_status_deviation,
      "Check female applicant and co-applicant relationship requirements",
      "Co-Applicant Required Section"]]
end

sp_demographics = sp_demographics ++ gender_coapplicant_result

# Residential Ownership Check
sp_demographics = Enum.reduce(sp_applicant_list || [], sp_demographics, fn sp, acc ->
  kyc_info = to_records.(read_child.(sp, "kyc_info"))

  has_ownership_proof = kyc_verified_any?.(kyc_info, ownership_proof_documents)

  sp_name = Map.get(sp || %{}, :name, "Unknown")
  if has_ownership_proof do
    acc ++ [["Resi Ownership",
            "Ownership Proof Verified - " <> sp_name,
            bre_status_pass,
            "Residence ownership proof verified",
            "Negative/Caution Profiles Section & Business & Reference Section"]]
  else
    acc ++ [["Resi Ownership",
            "Missing Ownership Proof - " <> sp_name,
            bre_status_missing,
            "ownership proof not available/verified",
            "Negative/Caution Profiles Section & Business & Reference Section"]]
  end
end)

# ========== FOIR CALCULATION - COMPREHENSIVE LOGIC ==========
# Helper function to round numbers (handles both integers and floats)
round_value = fn value, decimals ->
  case value do
    nil -> 0.0
    val when is_number(val) -> val |> Kernel.*(1.0) |> Float.round(decimals)
    _ -> 0.0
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

  # "semi-urban" contains "urban", so it has to be tested first; the capture config groups
  # semi-urban with rural.
  is_semi_urban = String.contains?(locality_lower, "semi-urban") or String.contains?(locality_lower, "semi urban")
  is_rural = String.contains?(locality_lower, "rural")
  is_urban = String.contains?(locality_lower, "urban")

  # Match udc.exs logic: check rural first, then urban, default to urban
  cond do
    is_rural or is_semi_urban -> Map.get(margins, :rural, 25)
    is_urban -> Map.get(margins, :urban, 20)
    true -> Map.get(margins, :urban, 20)  # Default to urban if neither found
  end
end

# HL / LAP only — amount, tenure, and sub-product bands follow Credit Policy Section 4 (enforced in checks below).

# Calculate Banking Credit Assessment Income Summary from raw data
# Returns list of {business_name, avg_business_credits, operating_expenses, net_income_before_factoring}
calculate_banking_credit_summaries = fn sp ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  bank_accounts = to_records.(read_child.(financial_info, "bank_accounts"))
  other_income_entries = to_records.(read_child.(financial_info, "other_income_and_expenses"))

  # Get all banking analyses from all bank accounts
  Enum.flat_map(bank_accounts, fn bank_account ->
    analyses = to_records.(read_child.(bank_account, "banking_analysis"))

    Enum.map(analyses, fn analysis ->
      label = read_field.(analysis, [:label]) || "Banking Analysis"

      # Get breakdown records for this analysis - IT'S PLURAL: breakdowns (with 's')
      breakdown_records =
        to_records.(read_child.(analysis, "banking_analysis_breakdowns") || read_child.(analysis, "banking_analysis_breakdown"))

      # Calculate average business credits from breakdown records (convert to rupees)
      {total_business_credits_rupees, record_count} = Enum.reduce(breakdown_records, {0, 0}, fn record, {acc_total, acc_count} ->
        credit = to_record.(read_child.(record, "banking_analysis_breakdown_credit"))
        business_credits_rupees = extract_amount_rupees.(read_field.(credit, [:business_credits, :total_credits]))

        case business_credits_rupees do
          0 -> {acc_total, acc_count}
          amount -> {acc_total + amount, acc_count + 1}
        end
      end)

      average_business_credits_rupees = case record_count do
        0 -> 0
        count -> total_business_credits_rupees / count
      end

      total_operating_expenses_rupees =
        Enum.reduce(other_income_entries, 0, fn record, acc -> acc + business_expenses_of.(record) end)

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

  itr_financials = to_records.(read_child.(financial_info, "itr_and_financials"))

  Enum.map(itr_financials, fn itr_entry ->
    # Get income sources from this ITR entry
    income_sources = to_records.(read_child.(itr_entry, "income_sources"))

    # Calculate Total Net Revenue = sum of (Per month Sale * Sale Price) for all income sources (in rupees)
    total_net_revenue_rupees = Enum.reduce(income_sources, 0, fn record, acc ->
      acc + pd_revenue_of.(record)
    end)

    # Calculate total Operating Expenses from all income source records (in rupees)
    total_operating_expenses_rupees = Enum.reduce(income_sources, 0, fn record, acc ->
      acc + pd_expense_of.(record)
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

  other_income_entries = to_records.(read_child.(financial_info, "other_income_and_expenses"))

  Enum.map(other_income_entries, fn record ->
    business_name =
      read_udf.(udfd_of.(record), ["Business Name"]) ||
        read_field.(record, [:business_name]) ||
        "Business"

    avg_revenue = monthly_revenue_of.(record)
    operating_expenses = business_expenses_of.(record)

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

IO.inspect(sp_banking)

# Business rules
# Checks if the loan purpose is one of the allowed list

loan_requirement_udfd_for_purpose = udfd_of.(loan_requirement)

end_use =
  read_field.(loan_requirement, [:end_use]) ||
    read_udf.(loan_requirement_udfd_for_purpose, ["end_use"]) ||
    read_udf.(loan_requirement_udfd_for_purpose, ["Sub Product"]) ||
    read_field.(loan_requirement, [:sub_product])

sp_business =
  if loan_requirement_filled?.(loan_requirement) and end_use != nil and illegal_loan_purpose?.(end_use) do
    sp_business ++
      [["Loan Purpose Verification", "Non-Permissible Loan Purpose", bre_status_fail,
        "Declared purpose contains non-permissible terms (Credit Policy Section 4 — no speculative/illegal end-use).",
        "Credit Policy Section 4"]]
  else
    sp_business ++ [["Loan Purpose Verification", "Loan Purpose Cleared", bre_status_pass, "None", "Credit Policy Section 4"]]
  end

# Loan Requirement Assessment Summary Section (Policy-driven, 4-state BRE)
sp_loan_requirement = []
sp_loan_requirement =
  if loan_requirement_filled?.(loan_requirement) do
    loan_requirement_udfd = udfd_of.(loan_requirement)

    product_raw =
      read_field.(sanction_details, [:loan_type]) ||
        read_field.(loan_requirement, [:loan_type]) ||
        read_udf.(loan_requirement_udfd, ["Product"])

    # HL/LAP variant stored on loan_requirement as `end_use` (UI label remains "Sub Product*" / "Sub Product").
    sub_product_raw =
      read_field.(loan_requirement, [:end_use]) ||
        read_udf.(loan_requirement_udfd, ["end_use"]) ||
        read_field.(loan_requirement, [:sub_product]) ||
        read_udf.(loan_requirement_udfd, ["Sub Product"])

    loan_amount_value = extract_amount_rupees.(read_field.(loan_requirement, [:applied_loan_amount]))

    # Kept nil when nothing is captured so the row reads "Not Specified", but coerced to a
    # number for the range comparisons — comparing a captured "180" as text against 36 passes
    # on Elixir term ordering regardless of the value.
    tenure_months = if is_nil(read_field.(loan_requirement, [:applied_loan_tenure])), do: nil, else: to_number.(read_field.(loan_requirement, [:applied_loan_tenure]))

    interest_value = if is_nil(read_field.(loan_requirement, [:applied_loan_interest])), do: nil, else: to_number.(read_field.(loan_requirement, [:applied_loan_interest]))

    normalize_text = fn value ->
      value
      |> case do
        nil -> nil
        v when is_binary(v) -> String.trim(v)
        v -> to_string(v) |> String.trim()
      end
      |> case do
        nil -> nil
        "" -> nil
        v -> String.downcase(v)
      end
    end

    product_key =
      case normalize_text.(product_raw) do
        "hl" -> "HL"
        "lap" -> "LAP"
        _ -> nil
      end

    sub_product_value =
      case sub_product_raw do
        nil -> nil
        v when is_binary(v) -> String.trim(v)
        v -> to_string(v) |> String.trim()
      end

    missing_state = bre_status_missing
    pass_state = bre_status_pass
    fail_state = bre_status_fail
    deviation_state = bre_status_deviation

    format_rupees = fn value ->
      if is_number(value) and value > 0 do
        "₹" <>
          (trunc(value)
           |> Integer.to_string()
           |> String.reverse()
           |> String.replace(~r/(\d{3})(?=\d)/, "\\1,")
           |> String.reverse()
           |> String.replace(~r/^,/, "")
           |> String.replace(~r/(\d+)(\d{2},\d{3})$/, "\\1,\\2"))
      else
        "Not Specified"
      end
    end

    # Keep HL/LAP option strings aligned to Product* / Sub Product* (stored as `end_use`) config options.
    hl_sub_products = %{
      "Builder Purchase property[HL]" => :hl_builder_purchase,
      "Resale Purchase property[HL]" => :hl_resale_purchase,
      "Self-construction property[HL]" => :hl_self_construction,
      "Home Improvement Loan[HL]" => :hl_home_improvement,
      "Home Extension Loan[HL]" => :hl_home_extension,
      "Purchase for Plot and Construction[HL]" => :hl_plot_construction,
      "Home Loan Balance Transfer[HL]" => :hl_bt
    }

    lap_sub_products = %{
      "Property Loan[LAP]" => :lap_property_loan,
      "Balance Transfer[LAP]" => :lap_bt,
      " Balance Transfer and Top-Up[LAP]" => :lap_bt_topup,
      "Balance Transfer and Top-Up[LAP]" => :lap_bt_topup,
      "Existing Top Up for Internal Customer - HL[LAP]" => :lap_existing_topup_internal_hl,
      "Existing Top Up for Internal Customer[LAP]" => :lap_existing_topup_internal_lap,
      "Top Up for Home Loan Balance Transfer Customer[LAP]" => :lap_topup_hl_bt_customer
    }

    # The stored option can differ from the table key by case or stray spacing (one key in the
    # LAP list is only there because of a leading space), so match on the normalised text.
    lookup_sub_product = fn table ->
      Enum.find_value(table, fn {option, symbol} ->
        if text_norm.(option) == text_norm.(sub_product_value), do: symbol
      end)
    end

    sub_product_symbol =
      case product_key do
        "HL" -> lookup_sub_product.(hl_sub_products)
        "LAP" -> lookup_sub_product.(lap_sub_products)
        _ -> nil
      end

    top_up_case? = fn product, sub_product_sym ->
      product == "LAP" and sub_product_sym in [:lap_bt_topup, :lap_existing_topup_internal_hl, :lap_existing_topup_internal_lap, :lap_topup_hl_bt_customer]
    end

    # ASSUMPTION: replace these placeholders with pricing engine/grid integration.
    pricing_grid_match? = fn product, sub_product_sym, interest ->
      is_number(interest) and interest > 0 and product in ["HL", "LAP"] and not is_nil(sub_product_sym)
    end

    deviation_allowed_for_pricing? = fn product, sub_product_sym, _interest ->
      top_up_case?.(product, sub_product_sym)
    end

    valid_purpose? = fn product, sub_product_sym, end_use ->
      purpose = normalize_text.(end_use) || ""
      illegal = Regex.match?(~r/(illegal|speculative|betting|gambling|hawala|money laundering)/, purpose)

      if illegal do
        false
      else
        case {product, sub_product_sym} do
          {"HL", :hl_builder_purchase} -> String.contains?(purpose, "builder") or String.contains?(purpose, "purchase")
          {"HL", :hl_resale_purchase} -> String.contains?(purpose, "resale") or String.contains?(purpose, "purchase")
          {"HL", :hl_self_construction} -> String.contains?(purpose, "construction")
          {"HL", :hl_home_improvement} -> String.contains?(purpose, "improvement") or String.contains?(purpose, "renovation")
          {"HL", :hl_home_extension} -> String.contains?(purpose, "extension")
          {"HL", :hl_plot_construction} -> String.contains?(purpose, "plot") and String.contains?(purpose, "construction")
          {"HL", :hl_bt} -> String.contains?(purpose, "balance transfer") or String.contains?(purpose, "bt")
          {"LAP", _} ->
            String.contains?(purpose, "business") or
              String.contains?(purpose, "closure") or
              String.contains?(purpose, "high cost") or
              String.contains?(purpose, "education") or
              String.contains?(purpose, "medical") or
              String.contains?(purpose, "other")
          _ ->
            false
        end
      end
    end

    # 1) Product Type
    {product_state, product_action, product_result} =
      cond do
        is_nil(product_key) ->
          {missing_state, "Capture Product as HL or LAP.", "Not Specified"}
        product_key in ["HL", "LAP"] ->
          {pass_state, "None", product_key}
        true ->
          {fail_state, "Selected product is not policy-permitted. Choose HL or LAP.", product_raw |> to_string()}
      end

    # 2) Sub Product (field `end_use`, labels "Sub Product*" / "Sub Product")
    {sub_product_state, sub_product_action} =
      cond do
        is_nil(product_key) or is_nil(sub_product_value) ->
          {missing_state, "Capture Sub Product (loan_requirement.end_use; UI label Sub Product*)."}
        is_nil(sub_product_symbol) ->
          {fail_state, "Selected Sub Product is invalid for chosen product."}
        not valid_purpose?.(product_key, sub_product_symbol, sub_product_raw) ->
          {fail_state, "Sub Product / end_use selection does not satisfy purpose rules for this HL or LAP variant (Credit Policy Section 4)."}
        true ->
          {pass_state, "None"}
      end

    # 3) Loan Amount
    {min_amount, max_amount} =
      case {product_key, sub_product_symbol} do
        {"HL", :hl_home_improvement} -> {75_000, 7_500_000}
        {"HL", :hl_self_construction} -> {200_000, 7_500_000}
        {"HL", :hl_home_extension} -> {200_000, 7_500_000}
        {"HL", _} -> {300_000, 7_500_000}
        {"LAP", _} -> {300_000, 5_000_000}
        _ -> {nil, nil}
      end

    {loan_amount_state, loan_amount_action} =
      cond do
        is_nil(loan_amount_value) or loan_amount_value <= 0 ->
          {missing_state, "Capture a valid loan amount greater than 0."}
        is_nil(min_amount) or is_nil(max_amount) ->
          {fail_state, "Policy band cannot be derived until product and sub-product are valid."}
        loan_amount_value >= min_amount and loan_amount_value <= max_amount ->
          {pass_state, "None"}
        loan_amount_value < min_amount and top_up_case?.(product_key, sub_product_symbol) ->
          {deviation_state, "Below minimum amount for standard policy. Route to deviation as this is a top-up case."}
        loan_amount_value < min_amount ->
          {fail_state, "Below minimum policy amount for this product/sub-product. Fresh case cannot be moved."}
        loan_amount_value > max_amount ->
          {fail_state, "Above maximum policy amount for this product/sub-product. Move only via configured exception path."}
        true ->
          {fail_state, "Loan amount is not policy-permissible."}
      end

    # 4) Tenure
    {min_tenure, max_tenure} =
      case product_key do
        "HL" -> {36, 240}
        "LAP" -> {36, 180}
        _ -> {nil, nil}
      end

    {tenure_state, tenure_action} =
      cond do
        is_nil(tenure_months) ->
          {missing_state, "Capture tenure in months."}
        is_nil(min_tenure) or is_nil(max_tenure) ->
          {fail_state, "Product selection is invalid; tenure policy cannot be derived."}
        tenure_months >= min_tenure and tenure_months <= max_tenure ->
          {pass_state, "None"}
        true ->
          {fail_state, "Tenure is outside allowed policy range (#{min_tenure}-#{max_tenure} months)."}
      end

    # 5) Interest Rate / Pricing Availability
    {interest_state, interest_action} =
      cond do
        is_nil(interest_value) ->
          {missing_state, "Select an interest rate / pricing."}
        pricing_grid_match?.(product_key, sub_product_symbol, interest_value) ->
          {pass_state, "None"}
        deviation_allowed_for_pricing?.(product_key, sub_product_symbol, interest_value) ->
          {deviation_state, "Selected ROI is outside configured pricing grid; raise pricing deviation."}
        true ->
          {fail_state, "Pricing not available for selected product/sub-product/ROI combination."}
      end

    [
      ["Product", product_result, product_state, product_action, "Credit Policy Section 4 (product)"],
      ["Sub Product", sub_product_raw || "Not Specified", sub_product_state, sub_product_action, "Credit Policy Section 4 (product)"],
      ["Loan Amount", format_rupees.(loan_amount_value), loan_amount_state, loan_amount_action, "Credit Policy Section 4 (amount)"],
      ["Tenure", if(tenure_months != nil, do: "#{tenure_months} months", else: "Not Specified"), tenure_state, tenure_action, "Credit Policy Section 4 (tenure)"],
      ["Interest Rate", if(interest_value != nil, do: "#{interest_value}%", else: "Not Specified"), interest_state, interest_action, "Credit Policy Section 5.1 (ROI / pricing)"]
    ]
  else
    [
      ["Product", "Not Specified", bre_status_missing, "Capture loan requirement details.", "Credit Policy Section 4 (product)"],
      ["Sub Product", "Not Specified", bre_status_missing, "Capture Sub Product (loan_requirement.end_use).", "Credit Policy Section 4 (product)"],
      ["Loan Amount", "Not Specified", bre_status_missing, "Capture loan amount.", "Credit Policy Section 4 (amount)"],
      ["Tenure", "Not Specified", bre_status_missing, "Capture tenure in months.", "Credit Policy Section 4 (tenure)"],
      ["Interest Rate", "Not Specified", bre_status_missing, "Select pricing / interest.", "Credit Policy Section 5.1 (ROI / pricing)"]
    ]
  end

# Income documentation is required for the primary applicant only.
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sole_proprietorship, b ->
  # Check for income documents
  has_itr = itr_records_of.(sole_proprietorship) != []
  has_salary = salary_records_of.(sole_proprietorship) != []
  has_other_income = other_income_of.(sole_proprietorship) != []
  has_banking = bank_accounts_of.(sole_proprietorship) != []

  has_income_docs = has_itr or has_salary or has_other_income or has_banking
  sp_name = Map.get(sole_proprietorship || %{}, :name, "Unknown")

  cond do
    # Pass if income docs available
    has_income_docs ->
      b ++ [["Income Documentation",
             sp_name <> " - Income Documents Verified",
             bre_status_pass,
             "None",
             "Credit Policy Section 7.5"]]

    # Small-ticket / informal path: deviation only below standard HL ₹3L minimum ticket (Credit Policy Section 4.1 / Section 7.5)
    loan_amount < 300_000 ->
      b ++ [["Income Documentation",
             sp_name <> " - Income Documents Missing",
             bre_status_deviation,
             "Formal income proofs missing; record PD / bank-statement–based assessment (Credit Policy Section 7.5). Deviation band: applied loan below ₹3,00,000.",
             "Credit Policy Section 7.5"]]

    # At/above standard HL minimum ticket — full documentation expected
    true ->
      b ++ [["Income Documentation",
             sp_name <> " - Income Documents Missing",
             bre_status_fail,
             "Income documentation mandatory for applied loan above ₹3,00,000 (Credit Policy Section 7.5).",
             "Credit Policy Section 7.5"]]
  end
end)

# Exactly two demographics rows — Identity & Address Proof and Age Validation — covering
# all borrowers. Deviations name the specific person in the Result column.
primary_borrower = resolve_applicants.(sole_proprietorships) |> List.first()

borrower_role_label = fn sp ->
  cond do
    is_primary_applicant?.(sp) -> "Applicant"
    is_co_applicant?.(sp) -> "Co-Applicant"
    primary_borrower != nil and sp == primary_borrower -> "Applicant"
    true -> "Co-Applicant"
  end
end

demographics_borrowers =
  (sole_proprietorships || [])
  |> Enum.sort_by(fn sp ->
    {if(borrower_role_label.(sp) == "Applicant", do: 0, else: 1), text_norm.(read_field.(sp, [:name]))}
  end)

worst_bre_status = fn statuses ->
  cond do
    Enum.any?(statuses, &(&1 == bre_status_fail)) -> bre_status_fail
    Enum.any?(statuses, &(&1 == bre_status_missing)) -> bre_status_missing
    Enum.any?(statuses, &(&1 == bre_status_deviation)) -> bre_status_deviation
    true -> bre_status_pass
  end
end

identity_results =
  Enum.map(demographics_borrowers, fn sp ->
    kyc_info = to_records.(read_child.(sp, "kyc_info"))
    sp_name = read_field.(sp, [:name]) || "Unknown"

    has_pan = kyc_verified_any?.(kyc_info, pan_documents)
    has_aadhaar = kyc_verified_any?.(kyc_info, aadhaar_documents)
    has_form60 = kyc_verified_any?.(kyc_info, form_60_documents)
    has_voter_id = kyc_verified_any?.(kyc_info, voter_id_documents)

    has_address =
      [:current_address, :permanent_address]
      |> Enum.any?(fn address_key ->
        address_record = to_record.(read_field.(sp, [address_key]))
        read_field.(address_record, [:address, :address_line_1, :city, :district, :state, :pincode]) != nil
      end) or read_field.(sp, [:address_line_1, :address]) != nil

    valid_kyc = ((has_pan and has_aadhaar) or (has_form60 and has_voter_id and has_aadhaar)) and has_address

    cond do
      valid_kyc ->
        {bre_status_pass, sp_name, nil, "None"}

      not has_address ->
        {bre_status_missing, sp_name,
         "#{sp_name} — Address Missing",
         "Address information required in borrower info"}

      true ->
        {bre_status_deviation, sp_name,
         "#{sp_name} — Missing or Incorrect Proof",
         "Required: (PAN + Aadhaar) OR (Form 60 + Voter ID + Aadhaar) + Address"}
    end
  end)

{identity_status, identity_result, identity_next} =
  case Enum.filter(identity_results, fn {status, _, _, _} -> status != bre_status_pass end) do
    [] ->
      verified =
        identity_results
        |> Enum.map(fn {_, name, _, _} -> name end)
        |> Enum.join(", ")

      {bre_status_pass, "Verified for all borrowers — #{verified}", "None"}

    failures ->
      combined =
        failures
        |> Enum.map(fn {_, _, result, _} -> result end)
        |> Enum.uniq()
        |> Enum.join("; ")

      {worst_bre_status.(Enum.map(failures, fn {status, _, _, _} -> status end)), combined,
       failures |> List.first() |> then(fn {_, _, _, next} -> next end)}
  end

age_results =
  Enum.map(demographics_borrowers, fn sp ->
    sp_name = read_field.(sp, [:name]) || "Unknown"
    role_label = borrower_role_label.(sp)
    is_applicant_role = role_label == "Applicant"
    dob = to_date.(read_field.(sp, [:dob, :date_of_birth]))

    if dob == nil do
      {bre_status_missing, sp_name, "#{sp_name} — Age data not present", "Please provide date of birth"}
    else
      age = calculate_age.(dob)

      cond do
        is_applicant_role and age in 21..60 ->
          {bre_status_pass, sp_name, "#{sp_name} (#{role_label}) — #{age} yrs", "None"}

        not is_applicant_role and age in 18..70 ->
          {bre_status_pass, sp_name, "#{sp_name} (#{role_label}) — #{age} yrs", "None"}

        is_applicant_role ->
          {bre_status_deviation, sp_name,
           "#{sp_name} — Age #{age} years not within 21–60 range",
           "Applicant age must be between 21-60 years"}

        true ->
          {bre_status_deviation, sp_name,
           "#{sp_name} — Age #{age} years not within 18–70 range",
           "Co-applicant age must be between 18-70 years"}
      end
    end
  end)

{age_status, age_result, age_next} =
  case Enum.filter(age_results, fn {status, _, _, _} -> status != bre_status_pass end) do
    [] ->
      summary =
        age_results
        |> Enum.map(fn {_, _, result, _} -> result end)
        |> Enum.join("; ")

      {bre_status_pass, "All ages within policy limits — #{summary}", "None"}

    failures ->
      combined =
        failures
        |> Enum.map(fn {_, _, result, _} -> result end)
        |> Enum.uniq()
        |> Enum.join("; ")

      {worst_bre_status.(Enum.map(failures, fn {status, _, _, _} -> status end)), combined,
       failures |> List.first() |> then(fn {_, _, _, next} -> next end)}
  end

sp_demographics =
  sp_demographics ++
    [
      ["Identity & Address Proof", identity_result, identity_status, identity_next, "KYC Policy Section"],
      ["Age Validation", age_result, age_status, age_next, "Age Validation Section"]
    ]

IO.inspect("WORKS - 2")

sp_applicant = resolve_applicants.(sole_proprietorships) |> List.first() || %{}

# Udhyam can be captured on the primary applicant or a co-applicant, so the BKYC row passes
# when any borrower on the file has a verified Udhyam/Udyam document.
sp_business =
  if Enum.any?(sole_proprietorships || [], fn sp ->
       kyc_verified_any?.(to_records.(read_child.(sp, "kyc_info")), bkyc_documents ++ bkyc_list)
     end) do
    sp_business ++ [["BKYC", "Business KYC Verified", bre_status_pass, "None", "KYC Policy Section"]]
  else
    sp_business ++ [["BKYC", "Missing Business KYC Documents", bre_status_deviation, "Udhyam Required for Business KYC", "KYC Policy Section"]]
  end

# Checks if any business checks fail and adds it to checks section
info =
  if Enum.any?(sp_business, fn row ->
       status = summary_row_status.(row)
       status in [bre_status_deviation, bre_status_fail, bre_status_missing]
     end),
     do: check(info, "BUSINESS AND REFERENCES", :failed),
     else: check(info, "BUSINESS AND REFERENCES", :passed)

IO.inspect("WORKS - 3")


# NET INCOME CALCULATIONS
# Household monthly income across every captured applicant, assembled from whichever
# income streams the data-capture config has populated (P&L, ITR, PD income sources,
# kaccha bills, banking credits, salary and other income).
net_income =
  Enum.reduce(sole_proprietorships || [], 0, fn sole_proprietorship, income ->
    income + monthly_income_of.(sole_proprietorship).total
  end)

# Minimum Household Income Check — ≥ ₹15,000 pm (Credit Policy Section 6, Eligibility)
# Deviation band: ₹7,500 – ₹15,000 (L2A approval); Below ₹7,500 = Fail
sp_demographics =
  cond do
    net_income <= 0 ->
      sp_demographics ++ [["Minimum Household Income",
        "Income data not available",
        bre_status_missing,
        "Capture income details for all applicants.",
        "Credit Policy Section 6 (minimum income eligibility)"]]

    net_income >= 15_000 ->
      sp_demographics ++ [["Minimum Household Income",
        "₹#{trunc(net_income) |> Integer.to_string()} pm — meets policy minimum of ₹15,000",
        bre_status_pass,
        "None",
        "Credit Policy Section 6 (minimum income eligibility)"]]

    net_income >= 7_500 ->
      sp_demographics ++ [["Minimum Household Income",
        "₹#{trunc(net_income) |> Integer.to_string()} pm — below policy minimum of ₹15,000",
        bre_status_deviation,
        "Household income is between ₹7,500 and ₹15,000. L2A deviation approval required. (Credit Policy Section 6)",
        "Credit Policy Section 6 (minimum income eligibility)"]]

    true ->
      sp_demographics ++ [["Minimum Household Income",
        "₹#{trunc(net_income) |> Integer.to_string()} pm — below deviation floor of ₹7,500",
        bre_status_fail,
        "Household income is below ₹7,500. Case does not meet policy minimum and cannot be deviated. (Credit Policy Section 6)",
        "Credit Policy Section 6 (minimum income eligibility)"]]
  end

net_monthly_business_income =
  Enum.reduce(sole_proprietorships || [], 0, fn sole_proprietorship, income ->
    breakdown = monthly_income_of.(sole_proprietorship)
    income + breakdown.business + breakdown.other
  end)


total_outstanding = Enum.reduce(sole_proprietorships || [], 0, fn sole_proprietorship, obligation ->
  credit_info = credit_infos_of.(sole_proprietorship)
  ob = Enum.reduce(credit_info, 0, fn ci, sum ->
    existing_loans = to_records.(read_child.(ci, "existing_loans"))
    valid_loans = Enum.filter(existing_loans, fn vl ->
      flag_true?.(read_field.(vl, [:obligated_for_foir])) and
        text_matches?.(read_field.(vl, [:loan_type]), ["Unsecured"])
    end)
    sum_obliged = Enum.reduce(valid_loans, 0, fn vl, s ->
      s + return_amount.(read_field.(vl, [:outstanding_amount]))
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

IO.inspect("WORKS - 4")
# OBLIGATIONS

obligations = Enum.reduce(sole_proprietorships || [], 0, fn sole_proprietorship, obligation ->
  credit_info = to_records.(read_child.(sole_proprietorship, "credit_info"))
  ob = Enum.reduce(credit_info, 0, fn ci, sum ->
    existing_loans = to_records.(read_child.(ci, "existing_loans"))
    valid_loans = Enum.filter(existing_loans, fn vl ->
      flag_true?.(read_field.(vl, [:obligated_for_foir]))
    end)
    sum_obliged = Enum.reduce(valid_loans, 0, fn vl, s ->
      s = s + return_amount.(read_field.(vl, [:monthly_obligations]))
    end)
    sum = sum + sum_obliged
  end)
  obligation = obligation + ob
end)

IO.inspect("WORKS - 5")
monthly_emi =
  case {to_number.(loan_amount), to_number.(read_field.(loan_requirement, [:applied_loan_interest])),
        to_number.(read_field.(loan_requirement, [:applied_loan_tenure]))} do
    {amount, interest, tenure} when amount > 0 and interest > 0 and tenure > 0 ->
      calculate_emi.(amount, interest, tenure)

    _ ->
      0
  end

IO.inspect("WORKS - 6")

# ========== COMPREHENSIVE FOIR CALCULATION (UDC-aligned, paise math) ==========
# Money parsing helpers (paise/rupees)
parse_money_paise = fn value ->
  cond do
    match?(%Money{}, value) ->
      value.amount

    is_map(value) ->
      case Map.get(value, :amount) || Map.get(value, "amount") do
        amount when is_number(amount) ->
          amount

        _ ->
          if Map.has_key?(value, :amount) or Map.has_key?(value, "amount"), do: 0, else: 0
      end

    is_integer(value) ->
      value

    is_float(value) ->
      trunc(value)

    is_binary(value) ->
      # Formatted amounts ("₹5,00,000") have to be stripped before parsing.
      case Float.parse(String.replace(value, ~r/[^0-9.\-]/u, "")) do
        {val, _} -> trunc(val)
        :error -> 0
      end

    true ->
      0
  end
end

parse_money_rupees = fn value ->
  cond do
    match?(%Money{}, value) ->
      value.amount / 100

    is_map(value) ->
      case Map.get(value, :amount) || Map.get(value, "amount") do
        amount when is_number(amount) ->
          amount / 100

        _ ->
          if Map.has_key?(value, :amount) or Map.has_key?(value, "amount"), do: 0, else: 0
      end

    is_integer(value) ->
      value

    is_float(value) ->
      value

    is_binary(value) ->
      # Formatted amounts ("₹5,00,000") have to be stripped before parsing.
      case Float.parse(String.replace(value, ~r/[^0-9.\-]/u, "")) do
        {val, _} -> val
        :error -> 0
      end

    true ->
      0
  end
end

# Operating expenses helper — reads the nested business-expenses record written by the
# capture config, falling back to flat struct fields and UDF entries.
extract_operating_expenses_rupees = fn other_income_records ->
  Enum.reduce(to_records.(other_income_records), 0, fn record, acc ->
    acc + business_expenses_of.(record)
  end)
end

# Shared banking / margin helpers for the FOIR engine — every income stream below reads
# nested financial data through read_child so a string-keyed or alternate-prefix payload
# is not treated as empty.
breakdown_credit_paise = fn breakdown ->
  credit = to_record.(read_child.(breakdown, "banking_analysis_breakdown_credit"))
  amount = parse_money_paise.(read_field.(credit, [:business_credits, :total_credits]))
  if amount > 0, do: amount, else: nil
end

breakdown_records_of = fn analysis ->
  to_records.(
    read_child.(analysis, "banking_analysis_breakdowns") ||
      read_child.(analysis, "banking_analysis_breakdown")
  )
end

banking_analyses_with_expenses_of = fn sp ->
  financial_infos_of.(sp)
  |> Enum.flat_map(fn info ->
    other_income_records = to_records.(read_child.(info, "other_income_and_expenses"))
    total_operating_expenses_rupees = extract_operating_expenses_rupees.(other_income_records)

    to_records.(read_child.(info, "bank_accounts"))
    |> Enum.flat_map(fn account ->
      to_records.(read_child.(account, "banking_analysis"))
      |> Enum.map(fn analysis -> {analysis, total_operating_expenses_rupees} end)
    end)
  end)
end

industry_margin_for_sp = fn sp, idx ->
  business_info =
    business_infos_of.(sp)
    |> then(fn list -> Enum.at(list, idx) || List.first(list) || %{} end)

  nob = read_field.(business_info, [:nature_of_business])
  locality = read_udf.(udfd_of.(business_info), ["Locality Type"]) || read_udf.(udfd_of.(sp), ["Locality Type"])
  get_industry_margin.(nob, locality)
end

# Global average business credits in rupees (used for factoring)
compute_avg_business_credits_rupees = fn ->
  income_assessment_sps
  |> Enum.reduce({0, 0}, fn sp, {total_credits, total_count} ->
    banking_analyses_with_expenses_of.(sp)
    |> Enum.reduce({total_credits, total_count}, fn {analysis, _expenses}, {credits_acc, count_acc} ->
      breakdown_records_of.(analysis)
      |> Enum.reduce({credits_acc, count_acc}, fn record, {br_credits, br_count} ->
        case breakdown_credit_paise.(record) do
          nil -> {br_credits, br_count}
          amount -> {br_credits + amount, br_count + 1}
        end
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
    banking_analyses_with_expenses_of.(sp)
    |> Enum.with_index()
    |> Enum.reduce(acc, fn {{analysis, total_operating_expenses_rupees}, analysis_idx}, acc2 ->
      {total_business_credits_paise, record_count} =
        breakdown_records_of.(analysis)
        |> Enum.reduce({0, 0}, fn record, {sum, count} ->
          case breakdown_credit_paise.(record) do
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

      industry_margin = industry_margin_for_sp.(sp, analysis_idx)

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
    other_income_of.(sp)
    |> Enum.with_index()
    |> Enum.reduce(acc, fn {record, record_idx}, acc2 ->
      average_net_monthly_revenue_rupees = monthly_revenue_of.(record)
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

      industry_margin = industry_margin_for_sp.(sp, record_idx)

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
  income_assessment_sps
  |> Enum.reduce(0, fn sp, acc ->
    itr_records_of.(sp)
    |> Enum.with_index()
    |> Enum.reduce(acc, fn {itr, itr_idx}, acc2 ->
      to_records.(read_child.(itr, "income_sources"))
      |> Enum.reduce(acc2, fn record, acc3 ->
        revenue_rupees = pd_revenue_of.(record)
        expense_rupees = pd_expense_of.(record)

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

        industry_margin = industry_margin_for_sp.(sp, itr_idx)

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
  income_assessment_sps
  |> Enum.reduce(0, fn sp, acc ->
    salary_records_of.(sp)
    |> Enum.reduce(acc, fn salary_record, acc2 ->
      net_salary = read_field.(salary_record, [:net_salary])
      # A "No"/"false" selection is a truthy string, so the flag has to be interpreted.
      credited_to_bank = flag_true?.(read_field.(salary_record, [:credited_to_bank]))
      salary_amount_paise = parse_money_paise.(net_salary)
      factoring_ratio = if credited_to_bank, do: 1.0, else: 0.75
      acc2 + trunc(salary_amount_paise * factoring_ratio)
    end)
  end)
end

compute_existing_emi_paise = fn ->
  income_assessment_sps
  |> Enum.reduce(0, fn sp, acc ->
    credit_infos_of.(sp)
    |> Enum.reduce(acc, fn credit_info, acc2 ->
      to_records.(read_child.(credit_info, "existing_loans"))
      |> Enum.reduce(acc2, fn loan, acc3 ->
        # obligated_for_foir marks a loan as already accounted for, so it is excluded here.
        # A "No"/"false" selection is a truthy string and used to drop the EMI silently.
        if flag_true?.(read_field.(loan, [:obligated_for_foir])) do
          acc3
        else
          acc3 + parse_money_paise.(read_field.(loan, [:monthly_obligations]))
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
business_credits_breakdown =
  sole_proprietorships
  |> Enum.reduce(%{net_income_before: 0, net_income_after: 0, income_for_foir: 0, industry_margins: []}, fn sp, acc ->
    banking_analyses_with_expenses_of.(sp)
    |> Enum.with_index()
    |> Enum.reduce(acc, fn {{analysis, total_operating_expenses_rupees}, analysis_idx}, acc2 ->
      {total_business_credits_paise, record_count} =
        breakdown_records_of.(analysis)
        |> Enum.reduce({0, 0}, fn record, {sum, count} ->
          case breakdown_credit_paise.(record) do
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

      industry_margin = industry_margin_for_sp.(sp, analysis_idx)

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

      updated_industry_margins =
        if industry_margin != nil do
          acc2.industry_margins ++ [industry_margin]
        else
          acc2.industry_margins
        end

      %{
        net_income_before: acc2.net_income_before + net_income_rupees,
        net_income_after: acc2.net_income_after + net_income_rupees,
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
pd_income_breakdown =
  sole_proprietorships
  |> Enum.filter(fn sp ->
    Enum.any?(itr_records_of.(sp), fn itr ->
      to_records.(read_child.(itr, "income_sources")) != []
    end)
  end)
  |> Enum.reduce(%{net_income_before: 0, net_income_after: 0, income_for_foir: 0, industry_margins: [], total_revenue: 0}, fn sp, acc ->
    itr_records_of.(sp)
    |> Enum.with_index()
    |> Enum.reduce(acc, fn {itr, itr_idx}, acc2 ->
      to_records.(read_child.(itr, "income_sources"))
      |> Enum.reduce(acc2, fn record, acc3 ->
        revenue_rupees = pd_revenue_of.(record)
        expense_rupees = pd_expense_of.(record)
        net_income_before_rupees = revenue_rupees - expense_rupees

        factor =
          if revenue_rupees > 0 and avg_business_credits_rupees / revenue_rupees > 0.75 do
            1.0
          else
            0.75
          end

        net_income_after_rupees = net_income_before_rupees * factor

        net_margin =
          if revenue_rupees > 0 do
            ((revenue_rupees - expense_rupees) * factor / revenue_rupees) * 100
          else
            nil
          end

        industry_margin = industry_margin_for_sp.(sp, itr_idx)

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

        updated_industry_margins =
          if industry_margin != nil do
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

applied_loan_amount_val = read_field.(loan_requirement, [:applied_loan_amount])
# Rate and tenure are captured as plain numbers but can arrive as text from imports, so both
# are coerced before the EMI maths rather than being guarded on is_number.
applied_loan_interest = to_number.(read_field.(loan_requirement, [:applied_loan_interest]))
applied_loan_tenure = to_number.(read_field.(loan_requirement, [:applied_loan_tenure]))

prospective_emi_paise =
  case {parse_money_rupees.(applied_loan_amount_val), applied_loan_interest, applied_loan_tenure} do
    {amount_rupees, interest_val, tenure_val} when amount_rupees > 0 and interest_val > 0 and tenure_val > 0 ->
      monthly_rate = interest_val / 12 / 100
      numerator = amount_rupees * monthly_rate * :math.pow(1 + monthly_rate, tenure_val)
      denominator = :math.pow(1 + monthly_rate, tenure_val) - 1
      trunc(numerator / denominator * 100)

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
    ["text", "Kaccha bills (informal turnover) FOIR"],
    ["text", format_foir.(foir_kachha) <> selected_indicator.(:kachha_bills)]
  ],
  [
    ["text", "PD / field-assessed income FOIR"],
    ["text", format_foir.(foir_pd) <> selected_indicator.(:pd_income)]
  ]
]

comparison_table = [
  "list",
  ["Assessment selection — FOIR (Credit Policy Section 7.5)", comparison_table_rows],
  [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
]

total_income_considered_paise = salary_income_paise + selected_income_paise

# Personal expenses (paise)
total_personal_expenses_paise =
  income_assessment_sps
  |> Enum.reduce(0, fn sp, total ->
    sp_personal_expenses =
      other_income_of.(sp)
      |> Enum.reduce(0, fn entry, sum ->
        to_records.(read_child.(entry, "personal_expenses"))
        |> Enum.reduce(sum, fn pe_record, acc ->
          house_rent = read_field.(pe_record, [:house_rent_per_month])
          children_education = read_field.(pe_record, [:children_education_per_month])
          medical_cost = read_field.(pe_record, [:medical_cost_per_month])
          other_personal_expense = read_field.(pe_record, [:other_personal_expense_per_month])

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
              field_value = read_udf.(udfd_of.(pe_record), [field_name])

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
    "Samruthi Loan",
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

# Turnover inputs — same streams as FOIR selection (Credit Policy Section 7.5 income assessment)
turnover_assessment_options =
  [{:banking_credit, business_income_for_foir_paise}, {:other_income, kachha_income_for_foir_paise}, {:pd_income, pd_income_for_foir_paise}]
  |> Enum.filter(fn {_k, v} -> is_number(v) and v > 0 end)

{overall_source_type_for_turnover, _} =
  case turnover_assessment_options do
    [] -> {:banking_credit, business_income_for_foir_paise}
    options -> Enum.max_by(options, fn {_k, v} -> v end)
  end

monthly_base_revenue_rupees =
  case overall_source_type_for_turnover do
    :other_income ->
      income_assessment_sps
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
          acc2 + monthly_revenue_of.(record)
        end)
      end)

    :banking_credit ->
      income_assessment_sps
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
      income_assessment_sps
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
              net_revenue_rupees = max(pd_revenue_of.(record) - pd_expense_of.(record), 0)
              revenue_acc + net_revenue_rupees
            end)

            acc2 + total_revenue_rupees
          end)
      end)
  end

# Annual salary (rupees)
total_salary_annual_rupees =
  income_assessment_sps
  |> Enum.reduce(0, fn sp, total ->
    sp_salary =
      salary_records_of.(sp)
      |> Enum.reduce(0, fn salary_record, sum ->
        sum + parse_money_rupees.(read_field.(salary_record, [:net_salary]))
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

foir_selected_stream_label =
  case selected_assessment do
    :business_credits -> "Banking credits (business)"
    :kachha_bills -> "Kaccha / informal bills (3-month pattern)"
    :pd_income -> "PD / field-assessed income"
    _ -> "—"
  end

# Credit Policy Section 7.1 — max FOIR by assessed monthly income band (₹; insurance / group-credit add-on not modeled here)
foir_policy_ceiling_pct =
  cond do
    not is_number(selected_income_for_foir_rupees) or selected_income_for_foir_rupees <= 0 ->
      nil
    selected_income_for_foir_rupees <= 20_000 -> 40
    selected_income_for_foir_rupees <= 50_000 -> 50
    true -> 55
  end

foir_status =
  cond do
    selected_assessment == :none -> bre_status_missing
    not is_number(selected_foir) -> bre_status_missing
    is_number(foir_policy_ceiling_pct) and selected_foir > foir_policy_ceiling_pct ->
      bre_status_deviation
    true ->
      bre_status_pass
  end

# Backfill legacy summary variables with aggregates for downstream UI
business_breakdowns = [
  %{label: "Business Credits", net_income_before: business_credits_breakdown.net_income_before, factoring: nil, net_income_after: business_credits_breakdown.net_income_after, industry_margin: avg_business_credits_industry_margin, income_for_foir: business_income_for_foir_paise / 100},
  %{label: "Kaccha bills (informal)", net_income_before: nil, factoring: nil, net_income_after: nil, industry_margin: nil, income_for_foir: kachha_income_for_foir_paise / 100},
  %{label: "PD / field-assessed income", net_income_before: pd_income_breakdown.net_income_before, factoring: pd_total_factor, net_income_after: pd_income_breakdown.net_income_after, industry_margin: avg_pd_industry_margin, income_for_foir: pd_income_for_foir_paise / 100}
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
  person_name = read_field.(sp, [:name]) || "Unknown"
  applicant_type = read_field.(sp, [:applicant_type]) || ""
  person_label = "#{person_name} (#{applicant_type})"

  person_kaccha_data =
    other_income_of.(sp)
    |> Enum.with_index()
    |> Enum.reduce(%{net_income_before: 0, net_income_after: 0, income_for_foir: 0, industry_margins: [], factors: []}, fn {record, record_idx}, acc ->
      average_net_monthly_revenue_rupees = monthly_revenue_of.(record)
      total_operating_expenses_rupees = extract_operating_expenses_rupees.([record])
      base_revenue_rupees = average_net_monthly_revenue_rupees
      net_income_before_rupees = average_net_monthly_revenue_rupees - total_operating_expenses_rupees

      factor =
        if base_revenue_rupees > 0 and avg_business_credits_rupees / base_revenue_rupees > 0.75 do
          1.0
        else
          0.75
        end

      net_income_after_rupees = net_income_before_rupees * factor

      net_margin =
        if base_revenue_rupees > 0 do
          ((base_revenue_rupees - total_operating_expenses_rupees) * factor / base_revenue_rupees) * 100
        else
          nil
        end

      industry_margin = industry_margin_for_sp.(sp, record_idx)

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
  # Skip aggregate kaccha row — per-person lines follow (Credit Policy Section 7.5)
  if business.label == "Kaccha bills (informal)" do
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
    "Kaccha bills - #{person_data.label}",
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
info = summary(info, "FOIR — per income source (Credit Policy Section 7.5)", :table, business_table)

foir_ceiling_display =
  if is_number(foir_policy_ceiling_pct), do: "#{foir_policy_ceiling_pct}%", else: "—"

info =
  case {show_foir_table_global, foir_unavailable_message} do
    {true, _} ->
      summary(info, "FOIR — result (Credit Policy Section 7.1)", :list, [
        %{key: "INCOME ASSESSMENT (selected stream)", value: foir_selected_stream_label},
        %{key: "TOTAL INCOME CONSIDERED FOR FOIR", value: round_value.(selected_income_for_foir_rupees, 2)},
        %{key: "POLICY FOIR CEILING (monthly income band)", value: foir_ceiling_display},
        %{key: "FIXED OBLIGATIONS FOR FOIR", value: round_value.(total_existing_loan_emi_rupees, 2)},
        %{key: "EMI FOR PROPOSED LOAN", value: round_value.(monthly_emi_rupees, 2)},
        %{key: "SUM OF OBLIGATION AND EMI", value: round_value.(total_emi_paise / 100, 2)},
        %{key: "FOIR %", value: round_value.(foir_percentage_value, 2)},
        %{key: "STATUS", value: foir_status}
      ])

    {false, [msg]} ->
      summary(info, "FOIR — notice (Credit Policy Section 7.1)", :list, [%{key: "NOTICE", value: msg}])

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
info = summary(info, "Turnover summary — gross assessed annual (Credit Policy Section 7.5)", :list, [
  %{key: "Gross Assessed Annual Turnover", value: round_value.(gross_assessed_annual_turnover_rupees, 2)}
])

# Free cash flow summary
cash_flow = free_cash_flows_paise / 100

# A negative cash flow is only a deviation once income has actually been assessed;
# with no assessable income the row is incomplete rather than breaching policy.
cash_flow_status =
  cond do
    total_income_considered_paise <= 0 -> bre_status_missing
    cash_flow > 0 -> bre_status_pass
    true -> bre_status_deviation
  end

info =
  summary(info, "Cash flows after obligations (Credit Policy Section 7.2 / FOIR context)", :list, [
    %{key: "Total Income (Considered for FOIR)", value: round_value.(selected_income_for_foir_rupees, 2)},
    %{key: "Fixed EMI Obligations", value: round_value.(total_existing_loan_emi_rupees, 2)},
    %{key: "EMI for Proposed Loan", value: round_value.(monthly_emi_rupees, 2)},
    %{key: "Personal Expenses", value: round_value.(total_personal_expenses_rupees, 2)},
    %{key: "Cash Flow", value: round_value.(cash_flow, 2)},
    %{key: "STATUS", value: cash_flow_status}
  ])

# Checks alignment
info = if foir_status == bre_status_pass, do: check(info, "FOIR", :passed), else: check(info, "FOIR", :failed)

# DIR Calculation — Debt Income Ratio (Credit Policy Section 7.2)
# DIR = (Approved EMI + Fixed Obligations + Household Expenses) / Monthly Income × 100; Max 90%
dir_numerator = monthly_emi_rupees + total_existing_loan_emi_rupees + total_personal_expenses_rupees
dir_value =
  if selected_income_for_foir_rupees > 0 do
    (dir_numerator / selected_income_for_foir_rupees) * 100
  else
    nil
  end

dir_status =
  cond do
    is_nil(dir_value) -> bre_status_missing
    dir_value <= 90 -> bre_status_pass
    true -> bre_status_deviation
  end

dir_action =
  cond do
    is_nil(dir_value) -> "Income data unavailable; DIR cannot be computed."
    dir_value <= 90 -> "None"
    true -> "DIR exceeds 90%. Review expenses and obligations. Deviation approval required per Credit Policy Section 7.2."
  end

info =
  summary(info, "DIR — Debt Income Ratio (Credit Policy Section 7.2)", :list, [
    %{key: "Approved EMI (Proposed Loan)", value: "₹#{round_value.(monthly_emi_rupees, 2)}"},
    %{key: "Fixed EMI Obligations (Existing)", value: "₹#{round_value.(total_existing_loan_emi_rupees, 2)}"},
    %{key: "Household / Personal Expenses", value: "₹#{round_value.(total_personal_expenses_rupees, 2)}"},
    %{key: "Total Income (for DIR)", value: "₹#{round_value.(selected_income_for_foir_rupees, 2)}"},
    %{key: "DIR %", value: if(is_number(dir_value), do: "#{round_value.(dir_value, 2)}%", else: "—")},
    %{key: "Max DIR (Policy)", value: "90%"},
    %{key: "Status", value: dir_status},
    %{key: "Action", value: dir_action}
  ])

info = if dir_status == bre_status_pass, do: check(info, "DIR", :passed), else: check(info, "DIR", :failed)

# ── Income Assessment — Applicant Consolidation Card ────────────────────────────────────────
# Compact summary: assessment type selected for FOIR + household totals (bre_summary pattern).
total_household_income_pm =
  Enum.reduce(sole_proprietorships || [], 0, fn sp, acc ->
    acc + monthly_income_of.(sp).total
  end)

income_assessment_label =
  case selected_assessment do
    :business_credits -> "Business Credits"
    :kachha_bills -> "Average of L3M Kachha Bills"
    :pd_income -> "PD Based Assessment"
    :none ->
      if length(foir_totals.source_types) > 0 do
        source_type_counts =
          Enum.reduce(foir_totals.source_types, %{}, fn source_type, acc ->
            Map.update(acc, source_type, 1, &(&1 + 1))
          end)

        primary_source_type =
          source_type_counts
          |> Enum.max_by(fn {_, count} -> count end, fn -> {:pd_income, 0} end)
          |> elem(0)

        case primary_source_type do
          :pd_income -> "PD Based Assessment"
          :other_income -> "Average of L3M Kachha Bills"
          :banking_credit -> "Business Credits"
          _ -> "PD Based Assessment"
        end
      else
        "Not available"
      end

    _ ->
      "PD Based Assessment"
  end

income_card_rows = [
  %{key: "Income Assessment", value: income_assessment_label},
  %{key: "Total Household Income (all applicants, pm)", value: "₹#{round_value.(total_household_income_pm, 2)}"},
  %{key: "Income Considered for FOIR (selected stream)", value: "₹#{round_value.(selected_income_for_foir_rupees, 2)}"},
  %{key: "Income Considered for DIR", value: "₹#{round_value.(selected_income_for_foir_rupees, 2)}"}
]

info = summary(info, "Income Assessment — Applicant Consolidation (Credit Policy Section 7)", :list, income_card_rows)

# Checks if any of the demographics check fails and adds it to checks section
info =
  if Enum.any?(sp_demographics || [], fn row ->
       summary_row_status.(row) in [bre_status_deviation, bre_status_fail, bre_status_missing]
     end) or length(sp_demographics || []) == 0,
     do: check(info, "DEMOGRAPHICS - OVERALL", :failed),
     else: check(info, "DEMOGRAPHICS - OVERALL", :passed)

# Adds Demographics checks to summary section with upload action and attachment download
sp_demographics_with_action =
  (sp_demographics || []) ++
    [
      [
        "Manage Applicants",
        "Add/Edit Sole Proprietorships",
        ["badge-info", "Action"],
        ["form", "Upload", create_sole_prop_encoded],
        "Demographics Section"
      ]
    ] ++
    pre_sanction_deviation_bre_capture_rows

info =
  summary(info, ["DEMOGRAPHICS-OVERALL", "", [application_attachment_export, "Download", [demographics_files]]], :table, [
    summary_title_with_deviation
    | Enum.map(sp_demographics_with_action, &enrich_summary_row_with_deviation.(&1, pre_sanction_deviation_rows))
  ])


IO.inspect("WORKS - 8")

# Evaluate one bureau record; returns tagged tuples consolidated into four summary rows below.
check_credit_bureau = fn credit_info, sp_name, role_label ->
  co_applicant? = role_label == "Co-Applicant"

  if credit_info in [%{}, nil] do
    []
  else
    credit_bureau = to_string(read_field.(credit_info, [:credit_bureau]) || "") |> String.trim()
    credit_score_raw = read_field.(credit_info, [:credit_score])

    credit_score =
      case credit_score_raw do
        val when is_integer(val) -> val
        val when is_float(val) -> trunc(val)
        val when is_binary(val) ->
          case Integer.parse(String.trim(val)) do
            {int_val, _} -> int_val
            :error -> nil
          end
        _ -> credit_score_raw
      end

    bureau_needle = String.downcase(credit_bureau)

    bureau_label =
      cond do
        String.contains?(bureau_needle, "cibil") or String.contains?(bureau_needle, "transunion") -> "CIBIL"
        String.contains?(bureau_needle, "equifax") -> "Equifax"
        String.contains?(bureau_needle, "crif") or String.contains?(bureau_needle, "highmark") -> "CRIF"
        String.contains?(bureau_needle, "experian") -> "Experian"
        credit_bureau != "" -> credit_bureau
        true -> nil
      end

    score_eval =
      cond do
        is_nil(bureau_label) and is_nil(credit_score) ->
          {:credit_score, bre_status_missing, "#{sp_name} — Bureau report not captured",
           "Capture bureau report (CIBIL / Equifax / CRIF) — Credit Policy Section 6.7 (score ≥ 600).",
           "Credit Policy Section 6.7"}

        is_nil(credit_score) ->
          {:credit_score, bre_status_missing, "#{sp_name} — Credit score not captured",
           "Capture the bureau score — Credit Policy Section 6.7 (score ≥ 600).",
           "Credit Policy Section 6.7"}

        credit_score == -1 ->
          {status, next} =
            if co_applicant?,
              do: {bre_status_pass, "None"},
              else: {bre_status_deviation, "No credit history. Additional assessment required."}

          {:credit_score, status, "#{sp_name} — New to credit (#{bureau_label || "Bureau"})", next,
           "Credit Policy Section 6.7"}

        credit_score >= 600 and credit_score <= 900 ->
          {:credit_score, bre_status_pass, "#{sp_name} — Credit score verified (#{bureau_label})", "None",
           "Credit Policy Section 6.7"}

        credit_score >= 575 and credit_score <= 599 ->
          {:credit_score, bre_status_deviation, "#{sp_name} — Score #{credit_score} in deviation range (#{bureau_label})",
           "Below policy minimum 600; treat as deviation pending DOA / Section 13 matrix.",
           "Credit Policy Section 6.7 / Section 13"}

        true ->
          {:credit_score, bre_status_fail, "#{sp_name} — Score below minimum (#{bureau_label})",
           "Below Credit Policy Section 6.7 minimum (600) and outside deviation band.",
           "Credit Policy Section 6.7"}
      end

    existing_loans = to_records.(read_child.(credit_info, "existing_loans"))

    overdue_and_dpd =
      if length(existing_loans) > 0 or (credit_score != nil and credit_score < 299) do
        och =
          Enum.filter(existing_loans, fn sp_existing_loan ->
            overdue_rupees = extract_amount_rupees.(read_field.(sp_existing_loan, [:overdue]))
            last_report_date = read_field.(sp_existing_loan, [:last_report_date])
            overdue_rupees > 5000 and date_diff_today.(last_report_date) < 365
          end)

        overdue_eval =
          if length(och) > 0 do
            {:credit_overdue, bre_status_deviation, "#{sp_name} — Significant overdue",
             "Need clearance proof", "Bureau Section & Bureau Overdue Section"}
          else
            {:credit_overdue, bre_status_pass, "#{sp_name} — No significant overdue", "None",
             "Bureau Section & Bureau Overdue Section"}
          end

        dpd_30_loans =
          Enum.filter(existing_loans, fn loan ->
            flag_true?.(read_field.(loan, [:dpd_over_60_in_12m, :dpd_over_30_in_12m, :dpd_over_30_in_12_months]))
          end)

        dpd_30_eval =
          cond do
            length(dpd_30_loans) > 0 ->
              {:dpd_30, bre_status_deviation,
               "#{sp_name} — #{length(dpd_30_loans)} loan(s) with 30+ DPD in last 12 months",
               "L1A deviation approval required. Collect clearance proof and sanction history. (Credit Policy Section 13, Row 25)",
               "Credit Policy Section 13 (Row 25)"}

            length(existing_loans) > 0 ->
              {:dpd_30, bre_status_pass, "#{sp_name} — No 30+ DPD in last 12 months", "None",
               "Credit Policy Section 13 (Row 25)"}

            true ->
              nil
          end

        dpd_90_loans =
          Enum.filter(existing_loans, fn loan ->
            flag_true?.(read_field.(loan, [:dpd_over_90_in_12m, :dpd_over_90_in_36m, :dpd_over_90_in_24m]))
          end)

        dpd_90_eval =
          cond do
            length(dpd_90_loans) > 0 ->
              {:dpd_90, bre_status_deviation,
               "#{sp_name} — #{length(dpd_90_loans)} loan(s) with 90+ DPD in last 2 years",
               "L2A deviation approval required. Case must be referred to higher sanctioning authority. (Credit Policy Section 13, Row 24)",
               "Credit Policy Section 13 (Row 24)"}

            length(existing_loans) > 0 ->
              {:dpd_90, bre_status_pass, "#{sp_name} — No 90+ DPD in last 2 years", "None",
               "Credit Policy Section 13 (Row 24)"}

            true ->
              nil
          end

        [overdue_eval, dpd_30_eval, dpd_90_eval] |> Enum.filter(& &1)
      else
        [
          {:credit_overdue, bre_status_pass, "#{sp_name} — No existing loan details present", "None",
           "Bureau Section & Bureau Overdue Section"}
        ]
      end

    [score_eval | overdue_and_dpd]
  end
end

consolidate_bureau_check = fn kind, action_label, evaluations, pass_summary ->
  matching = Enum.filter(evaluations, fn {k, _, _, _, _} -> k == kind end)

  case matching do
    [] ->
      []

    items ->
      failures = Enum.filter(items, fn {_, status, _, _, _} -> status != bre_status_pass end)

      case failures do
        [] ->
          summary =
            pass_summary ||
              (items |> Enum.map(fn {_, _, result, _, _} -> result end) |> Enum.uniq() |> Enum.join("; "))

          [[action_label, summary, bre_status_pass, "None", elem(List.first(items), 4)]]

        issue_items ->
          combined = issue_items |> Enum.map(fn {_, _, result, _, _} -> result end) |> Enum.uniq() |> Enum.join("; ")

          [[action_label, combined,
            worst_bre_status.(Enum.map(issue_items, fn {_, status, _, _, _} -> status end)),
            elem(List.first(issue_items), 3), elem(List.first(issue_items), 4)]]
      end
  end
end

bureau_pass_label =
  case length(demographics_borrowers || []) do
    n when n > 1 -> "Verified for applicant and co-applicant"
    _ -> "Verified for applicant"
  end

credit_bureau_evaluations =
  (demographics_borrowers || sole_proprietorships || [])
  |> Enum.flat_map(fn sp ->
    sp_name = read_field.(sp, [:name]) || "Unknown"
    role_label = borrower_role_label.(sp)
    credit_info_list = to_records.(read_child.(sp, "credit_info"))

    case credit_info_list do
      [] ->
        [{:credit_score, bre_status_missing, "#{sp_name} — No credit information captured",
          "Upload bureau report / credit info for this borrower", "Credit Policy Section 6.7"}]

      records ->
        Enum.flat_map(records, fn credit_info ->
          check_credit_bureau.(credit_info, sp_name, role_label)
        end)
    end
  end)

all_credit_checks =
  consolidate_bureau_check.(:credit_score, "Credit Score (Bureau)", credit_bureau_evaluations, bureau_pass_label) ++
    consolidate_bureau_check.(:credit_overdue, "Credit Overdue", credit_bureau_evaluations, "No significant overdue — all borrowers") ++
    consolidate_bureau_check.(:dpd_30, "DPD 30+ (Last 12 Months)", credit_bureau_evaluations, "No 30+ DPD — all borrowers") ++
    consolidate_bureau_check.(:dpd_90, "DPD 90+ (Last 2 Years)", credit_bureau_evaluations, "No 90+ DPD — all borrowers")

info =
  if Enum.any?(all_credit_checks || [], fn row ->
       summary_row_status.(row) in [bre_status_deviation, bre_status_fail, bre_status_missing]
     end) or length(all_credit_checks || []) == 0,
     do: check(info, "CREDIT BUREAU - OVERALL", :failed),
     else: check(info, "CREDIT BUREAU - OVERALL", :passed)

all_credit_checks_with_action =
  if sole_proprietorships != [] and all_credit_checks != [] do
    all_credit_checks ++
      [
        [
          "Manage Credit Info",
          "Add/Edit Credit Information",
          ["badge-info", "Action"],
          ["form", "Upload", sole_prop_credit_info_encoded],
          "Credit Information Section"
        ]
      ] ++
      pre_sanction_deviation_bre_capture_rows
  else
    [
      [
        "No credit information available",
        "—",
        bre_status_deviation,
        "Credit information not found",
        "Bureau Section"
      ],
      [
        "Manage Credit Info",
        "Add/Edit Credit Information",
        ["badge-info", "Action"],
        ["form", "Upload", sole_prop_credit_info_encoded],
        "Credit Information Section"
      ]
    ] ++ pre_sanction_deviation_bre_capture_rows
  end

info =
  summary(info, ["CREDIT BUREAU - OVERALL", "", [application_attachment_export, "Download", [credit_bureau_files]]], :table, [
    summary_title_with_deviation
    | Enum.map(all_credit_checks_with_action, &enrich_summary_row_with_deviation.(&1, pre_sanction_deviation_rows))
  ])

IO.inspect(sp_banking, label: "SP BANKING")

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
#               "Missing Income Data - " <> (read_field.(sp, [:name]) || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Income data not available",
#               "Free Cash Flow Section"]]

#     # High household expenses but manageable
#     monthly_household_expenses > 0.4 * total_monthly_income and free_cash_flow > 0.8 * monthly_emi ->
#       acc ++ [["Net Cash Flow",
#               "High Household Expenses - " <> (read_field.(sp, [:name]) || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Verify if abnormal household expenses of #{if monthly_household_expenses == 0, do: 0, else: Float.round(monthly_household_expenses, 2)} are hampering free cash flow",
#               "Free Cash Flow Section"]]

#     # Sufficient free cash flow
#     free_cash_flow > monthly_emi ->
#       acc ++ [["Net Cash Flow",
#               "Sufficient Cash Flow - " <> (read_field.(sp, [:name]) || "Unknown"),
#               ["badge-success", "Pass"],
#               "Free cash flow of #{if free_cash_flow in [nil, 0.0], do: 0, else: Float.round(free_cash_flow, 2)} exceeds proposed obligation of #{if monthly_emi == 0.0, do: 0, else: Float.round(monthly_emi, 2)}",
#               "Free Cash Flow Section"]]

#     # Insufficient free cash flow
#     true ->
#       acc ++ [["Net Cash Flow",
#               "Insufficient Cash Flow - " <> (read_field.(sp, [:name]) || "Unknown"),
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
#               "Missing Financial Data - " <> (read_field.(sp, [:name]) || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Revenue or income data not available",
#               "Income Assessment Section"]]

#     # Revenue below threshold - no check needed
#     monthly_revenue <= 150_000 ->
#       acc ++ [["Industry Margin",
#               "Low Revenue Business - " <> (read_field.(sp, [:name]) || "Unknown"),
#               ["badge-success", "Pass"],
#               "Monthly revenue below 1.5L threshold",
#               "Income Assessment Section"]]

#     # Margin within industry standard
#     margin_difference <= 0 ->
#       acc ++ [["Industry Margin",
#               "Standard Margins - " <> (read_field.(sp, [:name]) || "Unknown"),
#               ["badge-success", "Pass"],
#               "Business margins within industry standards",
#               "Income Assessment Section"]]

#     # Margin slightly higher than industry
#     margin_difference > 0 and margin_difference <= 10 ->
#       acc ++ [["Industry Margin",
#               "Higher Margins - " <> (read_field.(sp, [:name]) || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Business margins are #{Float.round(margin_difference, 2)}% higher than defined industry margins; justification with risk mitigants is required",
#               "Income Assessment Section"]]

#     # Margin significantly higher than industry
#     true ->
#       acc ++ [["Industry Margin",
#               "Excessive Margins - " <> (read_field.(sp, [:name]) || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Business margins exceed industry standards by #{Float.round(margin_difference || 0.0, 2)}%",
#               "Income Assessment Section"]]
#   end
# end)

# Income assessment table output removed as requested (keep checks/logic intact)
# info = if sp_income != nil, do: summary(info, "INCOME ASSESSMENT", :table, [summary_title | sp_income]), else: info

info =
  if Enum.any?(sp_income || [], fn row -> summary_row_status.(row) != bre_status_pass end) or length(sp_income || []) == 0,
     do: check(info, "INCOME & ELIGIBILITY CHECKS", :failed),
     else: check(info, "INCOME & ELIGIBILITY CHECKS", :passed)

# Banking norms (statement period, activity, bounces) — primary applicant only.
sp_banking = Enum.reduce(sp_applicant_list || [], sp_banking, fn sp, spb ->
  bank_accounts = bank_accounts_of.(sp)
  sp_name = read_field.(sp, [:name]) || "Unknown"

  ba = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = to_records.(read_child.(ba, "banking_analysis"))
    Enum.any?(banking_analysis, fn analysis ->
      statement_from = read_field.(analysis, [:statement_from])
      statement_to = read_field.(analysis, [:statement_to])
      (date_diff.(statement_from, statement_to) > 180 and loan_amount > 100_000) or (date_diff.(statement_from, statement_to) > 90 and loan_amount <= 100_000)
    end)
  end)

  bb = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = to_records.(read_child.(ba, "banking_analysis"))
    Enum.any?(banking_analysis, fn analysis ->
      last_transaction_date = read_field.(analysis, [:last_transaction_date])
      if last_transaction_date, do: date_diff_today.(last_transaction_date) <= 31, else: false
    end)
  end)

  # Check EMI/Cheque bounces in last 6 months
  bc = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = to_records.(read_child.(ba, "banking_analysis"))
    Enum.any?(banking_analysis, fn analysis ->
      hygiene_check = to_record.(read_child.(analysis, "hygiene_check"))

      # The capture config records these as no_of_emi_bounces / no_of_iw_cheque_returns
      # over the statement period; the l6m_* names it never writes are kept as fallbacks.
      emi_bounces = extract_amount_rupees.(read_field.(hygiene_check, [:no_of_emi_bounces, :l6m_emi_bounces]))
      cheque_returns = extract_amount_rupees.(read_field.(hygiene_check, [:no_of_iw_cheque_returns, :l6m_cheque_returns]))

      # Check if either bounce type exceeds 2 in last 6 months
      emi_bounces > 2 or cheque_returns > 2
    end)
  end)

  IO.inspect(bc, label: "BA ANALYSIS")

  spb = if length(ba) > 0,
    do: spb ++ [["Bank Account Verification", "Bank Statement Period Verified - " <> sp_name, bre_status_pass, "None", "Banking Norms Section"]],
    else: spb ++ [["Bank Account Verification", "Insufficient Bank Statement - " <> sp_name, bre_status_missing, "Need Bank Statement for 6 Months", "Banking Norms Section"]]

  spb = if length(bb) > 0,
    do: spb ++ [["Transaction Activity", "Active Transaction Activity Verified - " <> sp_name, bre_status_pass, "None", "Banking Norms Section"]],
    else: spb ++ [["Transaction Activity", "No Recent Transaction Activity - " <> sp_name, bre_status_deviation, "Deviation at L2/L3 if Justified", "Banking Norms Section"]]

  spb = if length(bc) == 0,
    do: spb ++ [["EMI/Chq Bounce Check 1",
                 "EMI/Cheque Bounce Check Verified - " <> sp_name,
                 bre_status_pass,
                 "None",
                 "Banking Norms Section"]],
    else: spb ++ [["EMI/Chq Bounce Check 1",
                   "High Bounce Rate - " <> sp_name,
                   bre_status_deviation,
                   "EMI/Chq bounce >2 in L6M",
                   "Banking Norms Section"]]

  # Check EMI/Cheque bounces in last 1 month
  bd = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = to_records.(read_child.(ba, "banking_analysis"))
    Enum.any?(banking_analysis, fn analysis ->
      hygiene_check = to_record.(read_child.(analysis, "hygiene_check"))

      # Latest-month bounce counts are not captured separately; fall back to the
      # statement-period counts the capture config does write.
      emi_bounces = extract_amount_rupees.(read_field.(hygiene_check, [:l1m_emi_bounces, :no_of_emi_bounces]))
      cheque_returns = extract_amount_rupees.(read_field.(hygiene_check, [:l1m_cheque_returns, :no_of_iw_cheque_returns]))

      # Check if there are any bounces in last month
      emi_bounces > 0 or cheque_returns > 0
    end)
  end)

  spb = if length(bd) == 0,
    do: spb ++ [["EMI/Chq Bounce Check 2",
                 "No Recent Bounces - " <> sp_name,
                 bre_status_pass,
                 "None",
                 "Banking Norms Section"]],
    else: spb ++ [["EMI/Chq Bounce Check 2",
                   "Recent Bounces Present - " <> sp_name,
                   bre_status_deviation,
                   "EMI/Chq bounce in L1M",
                   "Banking Norms Section"]]
end)

#ABB & ABC checks

# ... existing code ...

# Bank Balance and Credits Validation
# ABC is assessed on the primary applicant's banking only — co-applicants' empty accounts
# should not generate duplicate Incomplete rows.
sp_banking = Enum.reduce(sp_applicant_list || [], sp_banking, fn sp, acc ->
  # Get financial and banking info
  financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
  banking_info = Map.get(financial_info || %{}, :sole_proprietorship_bank_accounts, [])

  # Get loan amount and EMI from application-level loan_requirement (not from individual SP)
  loan_amount = return_amount.(read_field.(loan_requirement, [:applied_loan_amount]))
  applied_loan_interest = to_number.(read_field.(loan_requirement, [:applied_loan_interest]))
  applied_loan_tenure = to_number.(read_field.(loan_requirement, [:applied_loan_tenure]))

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

        # The capture config records Business Credits* on the breakdown; total_credits
        # only arrives from CAM imports. return_amount ignored plain numbers, so a
        # credit captured as a bare amount was counted as zero.
        credits_amount = extract_amount_rupees.(read_field.(credit, [:total_credits, :business_credits]))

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
              "Missing Loan Details - " <> (read_field.(sp, [:name]) || "Unknown"),
              bre_status_missing,
              missing_details,
              "Credit Policy Section 7.4 (banking conduct)"]]

    # No banking data available
    length(banking_info || []) == 0 ->
      acc ++ [["Average Banking Credits (ABC)",
              "Missing Banking Data - " <> (read_field.(sp, [:name]) || "Unknown"),
              bre_status_missing,
              "Bank account details not available",
              "Credit Policy Section 7.4 (banking conduct)"]]

    # Loan <= 3L, no minimum requirements
    loan_amount <= 300_000 ->
      acc ++ [["Average Banking Credits (ABC)",
              "No Minimum Requirements - " <> (read_field.(sp, [:name]) || "Unknown"),
              bre_status_pass,
              "Loan amount ≤ ₹3L, no minimum ABC requirements",
              "Credit Policy Section 7.4 (banking conduct)"]]

    # ABC below threshold
    total_abc < min_abc ->
      acc ++ [["Average Banking Credits (ABC)",
              "Low Average Credits - " <> (read_field.(sp, [:name]) || "Unknown"),
              bre_status_deviation,
              "ABC (#{round_value.(total_abc, 2)}) below required #{round_value.(min_abc, 2)} (2x EMI)",
              "Credit Policy Section 7.4 (banking conduct)"]]

    # ABC requirement met
    true ->
      acc ++ [["Average Banking Credits (ABC)",
              "Banking Credits Sufficient - " <> (read_field.(sp, [:name]) || "Unknown"),
              bre_status_pass,
              "ABC (#{round_value.(total_abc, 2)}) meets minimum requirement",
              "Credit Policy Section 7.4 (banking conduct)"]]
  end
end)

# ABB is assessed on the primary applicant's banking only.
sp_banking = Enum.reduce(sp_applicant_list || [], sp_banking, fn sp, acc ->
  # Get financial and banking info
  financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
  banking_info = Map.get(financial_info || %{}, :sole_proprietorship_bank_accounts, [])

  # Get loan amount and EMI from application-level loan_requirement (not from individual SP)
  # loan_requirement is already defined globally at line ~189
  loan_amount = return_amount.(read_field.(loan_requirement, [:applied_loan_amount]))
  applied_loan_interest = to_number.(read_field.(loan_requirement, [:applied_loan_interest]))
  applied_loan_tenure = to_number.(read_field.(loan_requirement, [:applied_loan_tenure]))

  # Calculate EMI using formula: [P x R x (1+R)^N] / [(1+R)^N-1]
  monthly_emi = if loan_amount > 0 and applied_loan_interest > 0 and applied_loan_tenure > 0 do
    monthly_rate = applied_loan_interest / 12 / 100
    numerator = loan_amount * monthly_rate * :math.pow(1 + monthly_rate, applied_loan_tenure)
    denominator = :math.pow(1 + monthly_rate, applied_loan_tenure) - 1
    numerator / denominator
  else
    0
  end

  # ABB floor: for loan amount above ₹3L, minimum ABB is 50% of monthly EMI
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
      bre_status_missing
    # No banking data available
    length(banking_info || []) == 0 ->
      bre_status_missing
    # Loan <= 3L, no minimum requirements
    loan_amount <= 300_000 ->
      bre_status_pass
    # ABB meets requirement
    total_abb >= min_abb ->
      bre_status_pass
    # ABB below threshold
    true ->
      bre_status_deviation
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
    "Credit Policy Section 7.4 (banking conduct)"]]

  acc
end)

IO.inspect("SP BANKING DONE")

# Surrogate Program BRE — Banking Surrogate & Low LTV Surrogate (Credit Policy Section 8)
# Banking Surrogate conditions: primary bank vintage ≥ 24m, EMI ≤ 1.5× ABB, max 3 accounts
surrogate_udf = udfd_of.(loan_requirement)
program_type = read_udf.(surrogate_udf, ["Program Type", "Surrogate Program"])

sp_banking =
  if program_type in ["Banking Surrogate", "Low LTV Surrogate", "banking_surrogate", "low_ltv_surrogate"] do
    # Gather total ABB and bank account count across applicants
    {total_abb_surr, total_accounts_surr, primary_vintage_months} =
      Enum.reduce(income_assessment_sps || [], {0, 0, 0}, fn sp, {abb_acc, acct_acc, vintage_acc} ->
        fin_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{}) || %{}
        banking_info_s = Map.get(fin_info, :sole_proprietorship_bank_accounts, []) || []
        acct_count = length(banking_info_s)

        {sp_abb, sp_vintage} = Enum.reduce(banking_info_s, {0, vintage_acc}, fn ba, {ab, vint} ->
          analysis_list = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
          ba_abb = Enum.reduce(analysis_list, 0, fn an, s ->
            s + return_amount.(Map.get(an || %{}, :average_bank_balance, %{amount: 0}))
          end)
          # Primary bank (first one) vintage
          statement_months = Enum.reduce(analysis_list, 0, fn an, s ->
            m = Map.get(an || %{}, :statement_months, 0) || 0
            max(s, m)
          end)
          {ab + ba_abb, max(vint, statement_months)}
        end)
        {abb_acc + sp_abb, acct_acc + acct_count, max(vintage_acc, sp_vintage)}
      end)

    loan_amount_surr = return_amount.(read_field.(loan_requirement, [:applied_loan_amount]))
    applied_interest_surr = to_number.(read_field.(loan_requirement, [:applied_loan_interest]))
    applied_tenure_surr = to_number.(read_field.(loan_requirement, [:applied_loan_tenure]))

    emi_surr = if loan_amount_surr > 0 and applied_interest_surr > 0 and applied_tenure_surr > 0 do
      monthly_rate = applied_interest_surr / 12 / 100
      (loan_amount_surr * monthly_rate * :math.pow(1 + monthly_rate, applied_tenure_surr)) /
        (:math.pow(1 + monthly_rate, applied_tenure_surr) - 1)
    else 0 end

    emi_to_abb_ratio = if total_abb_surr > 0, do: emi_surr / total_abb_surr, else: nil

    surr_rows = []

    # Banking Surrogate: Bank Vintage ≥ 24 months
    surr_rows = surr_rows ++ [
      cond do
        primary_vintage_months <= 0 ->
          ["Surrogate — Bank Vintage", "Bank statement duration not available", bre_status_missing,
           "Capture banking statement covering at least 24 months.", "Credit Policy Section 8 (Banking Surrogate)"]
        primary_vintage_months >= 24 ->
          ["Surrogate — Bank Vintage", "#{primary_vintage_months} months — meets 24-month requirement", bre_status_pass,
           "None", "Credit Policy Section 8 (Banking Surrogate)"]
        true ->
          ["Surrogate — Bank Vintage", "#{primary_vintage_months} months — below 24-month requirement", bre_status_fail,
           "Banking surrogate requires primary bank vintage ≥ 24 months. (Credit Policy Section 8)", "Credit Policy Section 8 (Banking Surrogate)"]
      end
    ]

    # Banking Surrogate: EMI ≤ 1.5× ABB
    surr_rows = surr_rows ++ [
      cond do
        is_nil(emi_to_abb_ratio) or total_abb_surr == 0 ->
          ["Surrogate — EMI vs ABB", "ABB not available", bre_status_missing,
           "Capture average bank balance to validate EMI-to-ABB ratio.", "Credit Policy Section 8 (Banking Surrogate)"]
        emi_to_abb_ratio <= 1.5 ->
          ["Surrogate — EMI vs ABB", "EMI / ABB = #{round_value.(emi_to_abb_ratio, 2)} — within 1.5× limit", bre_status_pass,
           "None", "Credit Policy Section 8 (Banking Surrogate)"]
        true ->
          ["Surrogate — EMI vs ABB", "EMI / ABB = #{round_value.(emi_to_abb_ratio, 2)} — exceeds 1.5× limit", bre_status_fail,
           "Banking surrogate requires EMI ≤ 1.5× ABB. (Credit Policy Section 8)", "Credit Policy Section 8 (Banking Surrogate)"]
      end
    ]

    # Banking Surrogate: Max 3 active bank accounts
    surr_rows = surr_rows ++ [
      cond do
        total_accounts_surr == 0 ->
          ["Surrogate — Bank Account Count", "No bank accounts found", bre_status_missing,
           "Capture bank account details.", "Credit Policy Section 8 (Banking Surrogate)"]
        total_accounts_surr <= 3 ->
          ["Surrogate — Bank Account Count", "#{total_accounts_surr} account(s) — within 3-account limit", bre_status_pass,
           "None", "Credit Policy Section 8 (Banking Surrogate)"]
        true ->
          ["Surrogate — Bank Account Count", "#{total_accounts_surr} accounts — exceeds 3-account limit", bre_status_deviation,
           "Banking surrogate allows maximum 3 active bank accounts. (Credit Policy Section 8)", "Credit Policy Section 8 (Banking Surrogate)"]
      end
    ]

    sp_banking ++ surr_rows
  else
    sp_banking
  end

IO.inspect("SP BANKING DONE - SURROGATE")

# Business premises is captured on the primary applicant only.
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
  business_info_list = Map.get(sp || %{}, :sole_proprietorship_business_info, []) || []
  business_info = List.first(business_info_list) || %{}
  # Get "Type of Structure" from the business premises UDF (registered with a "*" suffix)
  type_of_structure = read_udf.(udfd_of.(business_info), ["Type of Structure"]) || ""
  nature_of_business = read_field.(business_info, [:nature_of_business]) || ""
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
              bre_status_missing,
              "Missing required fields: #{missing_text}",
              "Business Premise Section"]]

    # Check for tin shed/temporary structures
    type_of_structure in ["Shop - tin shed walls & ceilings", "Shop - Wodden structure", "Shop - Kachha structure", "Temporary set up", "Road side vendor"] ->
      if loan_amount != nil and loan_amount > 1_000_000 do
        acc ++ [["Business Premises",
                "Loan Amount Exceeds Structure Limit - " <> sp_name,
                bre_status_fail,
                "Loan amount restricted to Rs. 10 lacs for tin shed/temporary structures",
                "Business Premise Section"]]
      else
        acc ++ [["Business Premises",
                "Structure Within Loan Limits - " <> sp_name,
                bre_status_pass,
                "Business premises structure verified",
                "Business Premise Section"]]
      end

    # All checks passed
    true ->
      acc ++ [["Business Premises",
              "Business Structure Verified - " <> sp_name,
              bre_status_pass,
              "Business premises structure verified",
              "Business Premise Section"]]
  end
end)

IO.inspect("SP BUSINESS DONE - 1")

# Business vintage is captured on the primary applicant only.
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
  # Get business info
  business_info_list = to_records.(read_child.(sp, "business_info"))
  sp_name = read_field.(sp, [:name]) || "Unknown"

  # Get years in business — captured per business, so the longest-running one counts
  years_in_business =
    business_info_list
    |> Enum.map(fn business_info -> extract_amount_rupees.(read_field.(business_info, [:years_in_business])) end)
    |> Enum.max(fn -> 0 end)

  cond do
    # Business has sufficient vintage (2+ years)
    years_in_business >= 2 ->
      acc ++ [["Business Vintage",
              "Business Vintage Verified - " <> sp_name,
              bre_status_pass,
              "Business operating for #{years_in_business} years",
              "Business Vintage Section"]]

    # Business vintage less than 2 years
    years_in_business > 0 and years_in_business < 2 ->
      acc ++ [["Business Vintage",
              "Insufficient Business Vintage - " <> sp_name,
              bre_status_deviation,
              "Business vintage is #{years_in_business} years. Minimum 2 years required.",
              "Business Vintage Section"]]

    # No business vintage information
    true ->
      acc ++ [["Business Vintage",
              "Missing Business Vintage - " <> sp_name,
              bre_status_missing,
              "Years in business not specified",
              "Business Vintage Section"]]
  end
end)

IO.inspect("SP BUSINESS DONE - 2")

# Total Business Stability Check — aggregate vintage across all applicants must be ≥ 5 years
# Credit Policy Section 6 (stability), Deviation Matrix (L1A)
total_years_in_business =
  Enum.reduce(income_assessment_sps || [], 0, fn sp, acc ->
    # Vintage is captured per business, and can arrive as text, so take the longest-running
    # business per applicant through the numeric parser rather than adding the raw value.
    years =
      to_records.(read_child.(sp, "business_info"))
      |> Enum.map(fn business_info -> extract_amount_rupees.(read_field.(business_info, [:years_in_business])) end)
      |> Enum.max(fn -> 0 end)

    acc + years
  end)

sp_business =
  cond do
    total_years_in_business >= 5 ->
      sp_business ++ [["Total Business Stability",
        "Combined business vintage: #{total_years_in_business} years — meets 5-year policy threshold",
        bre_status_pass,
        "None",
        "Credit Policy Section 6 (business stability)"]]

    total_years_in_business > 0 ->
      sp_business ++ [["Total Business Stability",
        "Combined business vintage: #{total_years_in_business} years — below 5-year policy threshold",
        bre_status_deviation,
        "Total business vintage across all applicants is below 5 years. L1A deviation approval required. (Credit Policy Section 6)",
        "Credit Policy Section 6 (business stability)"]]

    true ->
      sp_business ++ [["Total Business Stability",
        "Business vintage data not available",
        bre_status_missing,
        "Capture years in business for all applicants.",
        "Credit Policy Section 6 (business stability)"]]
  end

IO.inspect("SP BUSINESS DONE - 2B")

# Add after the Cash Salary check, before FOIR calculations:

# Agricultural Income Stream Check
# sp_business = Enum.reduce(income_assessment_sps || [], sp_business, fn sp, acc ->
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

IO.inspect("SP BUSINESS DONE - 3")

# Cash salary cap applies to the primary applicant's salary income only.
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
  # Get salary income from financial info, handling nil cases
  financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
  salary_list = Map.get(financial_info || %{}, :sole_proprietorship_salary, [])
  salary_details = if is_list(salary_list), do: List.first(salary_list), else: %{}
  sp_name = Map.get(sp || %{}, :name, "Unknown")

  # Safely get net salary with nil handling
  net_salary = case Map.get(salary_details || %{}, :net_salary) do
    nil -> %{amount: 0}
    val when is_map(val) -> val
    _ -> %{amount: 0}
  end
  salary_income = return_amount.(net_salary)

  # Safely get banking info with nil handling
  banking_info = case Map.get(financial_info || %{}, :sole_proprietorship_bank_accounts) do
    nil -> []
    val when is_list(val) -> val
    _ -> []
  end

  # Check for salary credits in bank with nil handling
  has_salary_credits = Enum.any?(banking_info, fn ba ->
    analysis_list = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, [])
    analysis_list = if is_list(analysis_list), do: analysis_list, else: []

    Enum.any?(analysis_list, fn analysis ->
      Map.get(analysis || %{}, :salary_credits_available, false)
    end)
  end)

  cond do
    # No salary income - no check required
    salary_income == 0 ->
      acc ++ [["Cash Salary",
              "No Salary Income - " <> sp_name,
              bre_status_pass,
              "No cash salary restriction applicable.",
              "Credit Policy Section 7.5"]]

    # Has salary income and bank credits — verified
    salary_income > 0 and has_salary_credits ->
      acc ++ [["Cash Salary",
              "Salary Credits Verified - " <> sp_name,
              bre_status_pass,
              "Salary credits confirmed in bank statements.",
              "Credit Policy Section 7.5"]]

    # Cash salary within ₹20,000 limit (policy cap)
    salary_income > 0 and salary_income <= 20_000 ->
      acc ++ [["Cash Salary",
              "Cash Salary Within Limit - " <> sp_name,
              bre_status_pass,
              "Cash salary of ₹#{trunc(salary_income)} is within the acceptable policy limit of ₹20,000.",
              "Credit Policy Section 7.5"]]

    # Cash salary exceeds ₹20,000 — deviation required
    true ->
      acc ++ [["Cash Salary",
              "Cash Salary Exceeds Policy Limit - " <> sp_name,
              bre_status_deviation,
              "Cash salary of ₹#{trunc(salary_income)} exceeds ₹20,000 policy cap. Bank statement verification or deviation approval required. (Credit Policy Section 7.5)",
              "Credit Policy Section 7.5"]]
  end
end)

IO.inspect("SP BUSINESS DONE - 4")

IO.inspect("SP BUSINESS DONE - 5")

IO.inspect("WORKS -YY")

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

# Removed: duplicate FOIR summary (old format) to avoid FOIR tables appearing twice.

# Unsecured Leverage and Cash Flow calculations are now handled in the paise-based FOIR section above
# These duplicate sections have been removed as the logic is now integrated with the FOIR calculation

IO.inspect("WORKS -XX")
# Checks if any of the banking check fails and adds it to checks sections
info =
  if Enum.any?(sp_banking || [], fn row ->
       summary_row_status.(row) in [bre_status_deviation, bre_status_fail, bre_status_missing]
     end) or length(sp_banking || []) == 0,
     do: check(info, "BANKING - OVERALL", :failed),
     else: check(info, "BANKING - OVERALL", :passed)

IO.inspect("WORKS -ZZ")

# Checks if any of the loan requirement assessment fails and adds it to checks sections
info =
  if Enum.any?(sp_loan_requirement || [], fn row ->
       summary_row_status.(row) in [bre_status_deviation, bre_status_fail, bre_status_missing]
     end) or length(sp_loan_requirement || []) == 0,
     do: check(info, "LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :failed),
     else: check(info, "LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :passed)

# Checks if the banking checks are not nil and adds upload action to summary section
sp_banking_with_action =
  (sp_banking || []) ++
    [
      [
        "Manage Bank Accounts",
        "Add/Edit Bank Account Information",
        ["badge-info", "Action"],
        ["form", "Upload", sole_prop_bank_info_encoded],
        "Banking Section"
      ]
    ] ++
    pre_sanction_deviation_bre_capture_rows

info =
  if sp_banking != nil,
    do:
      summary(info, ["BANKING-OVERALL", "", [application_attachment_export, "Download", [banking_income_files]]], :table, [
        summary_title_with_deviation
        | Enum.map(sp_banking_with_action, &enrich_summary_row_with_deviation.(&1, pre_sanction_deviation_rows))
      ]),
    else: info

# Checks if the business checks are not nil and adds attachment download to summary section
info =
  if sp_business != nil,
    do:
      summary(info, ["BUSINESS AND REFERENCES", "", [application_attachment_export, "Download", [business_files]]], :table, [
        summary_title_with_deviation
        | Enum.map(
            sp_business ++ pre_sanction_deviation_bre_capture_rows,
            &enrich_summary_row_with_deviation.(&1, pre_sanction_deviation_rows)
          )
      ]),
    else: info

# Checks if the loan requirement assessment is not nil and adds it to summary section
info =
  if sp_loan_requirement != nil,
    do:
      summary(info, "LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :table, [
        summary_title_with_deviation
        | Enum.map(
            sp_loan_requirement ++ pre_sanction_deviation_bre_capture_rows,
            &enrich_summary_row_with_deviation.(&1, pre_sanction_deviation_rows)
          )
      ]),
    else: info

  # --- PROPERTY RULES MOVED ---
# LTV Assessment and Collateral Norms logic moved to:
# Demo Configs/demo-originator.mannjal/Housing Finance/bre_property_verification.exs

################### SECTION [DOCUMENT VALIDATION] ##########################

################### SECTION [APR CALCULATION] ##########################
# APR calculation and APR details output removed as requested.

# CAM Extraction validation - shows only empty fields (same structure as extract_cam_by_mannjal)

# The applicant list and loan requirement resolved at the top of this file are reused here.
# Re-reading them straight off the application undid the key/prefix normalisation, which made
# this checklist report captured fields as empty.

# Return amount function for money fields
return_amount = fn x ->
  case x do
    nil -> 0
    %{amount: val} when is_number(val) -> val / 100
    %{amount: val} when is_nil(val) -> 0
    # CAM / extraction paths deliver the same field as a plain number or formatted text,
    # which used to be read as zero.
    val when is_number(val) -> val
    val when is_binary(val) ->
      case Float.parse(String.replace(val, ~r/[^0-9.\-]/u, "")) do
        {parsed, _} -> parsed
        :error -> 0
      end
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
      loan_requirement_udf = udfd_of.(loan_requirement)
      val = read_udf.(loan_requirement_udf, ["Loan Amount in Words"]) || ""
      if val == "" or val == nil, do: ["badge-error", "empty"], else: val
    [:processing_fee_percentage] ->
      loan_requirement_udf = udfd_of.(loan_requirement)
      val = read_udf.(loan_requirement_udf, ["Processing Fee Percentage"]) || ""
      if val == "" or val == nil, do: ["badge-error", "empty"], else: val
    [:product] ->
      loan_requirement_udf = udfd_of.(loan_requirement)
      val = read_udf.(loan_requirement_udf, ["Product"]) || ""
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
  {[:end_use], "Sub Product*"},
  {[:affordable_emi], "Affordable emi"},
  {[:loan_amount_in_words], "Loan Amount in Words"},
  {[:processing_fee_percentage], "Processing Fee Percentage"},
  {[:product], "Product"}
]

# Get empty loan fields
empty_loan_fields = loan_fields
|> Enum.filter(fn {field_path, _} -> is_field_empty.(field_path) end)

# Check verification UDF
loan_requirement_udf = udfd_of.(loan_requirement)
loan_requirements_verified = flag_true?.(read_udf.(loan_requirement_udf, ["Loan Requirements Verified"]))

# Add loan requirements section (always show, complete or incomplete)
loan_requirements_complete = length(empty_loan_fields) == 0
empty_loan_field_names = empty_loan_fields |> Enum.map(fn {_, display_name} -> display_name end)

# Verification status based on UDF
verification_status = if loan_requirements_verified do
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

# UDF fields to check. The label is matched against the bare name and its "*"/"**"
# variants, because the capture config registers these as single-asterisk fields.
udf_fields_to_check = [
  {"Occupation", "Occupation"},
  {"Locality Type", "Locality Type"},
  {"Type of Structure", "Type of Structure"},
  {"Lifestyle Category", "Lifestyle Category"},
  {"Personal & Family Info", "Personal & Family Info"},
  {"Property Owner", "Property Owner"}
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
        # Addresses are nested records, so check for actual content rather than presence.
        address_record = to_record.(read_field.(sp, [:current_address]))
        read_field.(address_record, [:address, :city, :district, :state, :pincode]) == nil
      _ -> false
    end
  end)
  |> Enum.map(fn {_, display_name} -> display_name end)

  # Check UDF fields for this applicant
  udfd = udfd_of.(sp)
  empty_udf_fields = udf_fields_to_check
  |> Enum.filter(fn {udf_key, _display_name} -> read_udf.(udfd, [udf_key]) == nil end)
  |> Enum.map(fn {_, display_name} -> display_name end)

  # Check family info UDF fields for this applicant (only for applicants, not co-applicants)
  empty_family_udf_fields = if text_matches?.(applicant_type, ["Applicant"]) do
    family_info = to_record.(read_child.(sp, "family_info"))
    family_info_udfd = udfd_of.(family_info)

    family_info_fields_to_check
    |> Enum.filter(fn {udf_key, _display_name} ->
      # These are plain schema fields on family info, with UDF entries as a fallback.
      read_field.(family_info, [String.to_atom(udf_key)]) == nil and read_udf.(family_info_udfd, [udf_key]) == nil
    end)
    |> Enum.map(fn {_, display_name} -> display_name end)
  else
    []  # Co-applicants don't need family info fields
  end

  # Check if this applicant is complete
  all_empty_fields = empty_core_fields ++ empty_udf_fields ++ empty_family_udf_fields
  is_complete = length(all_empty_fields) == 0

  # Check verification UDF for this applicant
  applicant_info_verified = flag_true?.(read_udf.(udfd, ["Applicant Info Verified"]))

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
applicants = resolve_applicants.(sole_proprietorships)
co_applicants = resolve_co_applicants.(sole_proprietorships)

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
  kyc_info_list = to_records.(read_child.(sp, "kyc_info"))

  find_kyc_doc = fn needles ->
    Enum.find(kyc_info_list, fn kyc ->
      doc_type = text_norm.(read_field.(kyc, [:document_type]))
      doc_type != "" and Enum.any?(needles, fn needle -> String.contains?(doc_type, needle) end)
    end)
  end

  # "Aadhar"/"Aadhaar" and "Udhyam"/"Udyam" are both spelled either way in the option lists.
  aadhar_doc = find_kyc_doc.(["aadhar", "aadhaar"])
  pan_doc = find_kyc_doc.(["pan"])

  # A KYC row is complete when the type, number, verification outcome and the self-attested
  # UDF are all captured. The UDF is registered with a "*" suffix, so it is matched through
  # read_udf rather than by an exact key.
  kyc_row_complete? = fn kyc_record ->
    kyc_record != nil and
      read_field.(kyc_record, [:document_type]) != nil and
      read_field.(kyc_record, [:document_uid]) != nil and
      read_field.(kyc_record, [:verification_status]) != nil and
      read_udf.(udfd_of.(kyc_record), ["Self Attested"]) != nil
  end

  # A KYC row counts as verified when the status and the self-attested flag both read true.
  kyc_row_verified? = fn kyc_record ->
    flag_true?.(read_field.(kyc_record, [:verification_status])) and
      flag_true?.(read_udf.(udfd_of.(kyc_record), ["Self Attested"]))
  end

  aadhar_complete = kyc_row_complete?.(aadhar_doc)
  pan_complete = kyc_row_complete?.(pan_doc)

  # Check for Udyam document for this applicant
  udyam_doc = find_kyc_doc.(["udhyam", "udyam"])

  udyam_complete = kyc_row_complete?.(udyam_doc)

  # Check business name for this applicant
  business_info_list = to_records.(read_child.(sp, "business_info"))
  business_name_filled = read_field.(List.first(business_info_list), [:business_name]) != nil

  # Check for CPV Report Status UDF for this applicant
  udfd = udfd_of.(sp)
  cpv_report_status = read_udf.(udfd, ["CPV Report Status"]) || ""

  business_cpv_status =
    business_info_list
    |> List.first()
    |> udfd_of.()
    |> then(fn business_udfd -> read_udf.(business_udfd, ["CPV Report Status"]) || "" end)

  cpv_file_exists =
    text_matches?.(cpv_report_status, ["Uploaded", "Received", "Available"]) or
      text_matches?.(business_cpv_status, ["Uploaded", "Received", "Available"])

  # Check verification status for this applicant's documents
  all_docs_verified =
    if text_matches?.(applicant_type, ["Applicant"]) do
      # Applicants need KYC + KYB verification
      kyc_row_verified?.(aadhar_doc) and kyc_row_verified?.(pan_doc) and kyc_row_verified?.(udyam_doc)
    else
      # Co-applicants only need KYC verification
      kyc_row_verified?.(aadhar_doc) and kyc_row_verified?.(pan_doc)
    end

  # Determine completion status for this applicant
  kyc_complete = aadhar_complete and pan_complete
  kyb_complete = udyam_complete and business_name_filled and cpv_file_exists

  # KYB only required for applicants, not co-applicants
  applicant_kyc_kyb_complete = if text_matches?.(applicant_type, ["Applicant"]) do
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
  missing_fields = if text_matches?.(applicant_type, ["Applicant"]) do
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
applicants = resolve_applicants.(sole_proprietorships)
co_applicants = resolve_co_applicants.(sole_proprietorships)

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
    udfd = udfd_of.(credit_info)
    credit_info_verified = flag_true?.(read_udf.(udfd, ["Credit Info and Existing Loans Verified"]))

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
  flag_true?.(verified)
end)

# Check for applicant and co-applicant availability
applicants = resolve_applicants.(sole_proprietorships)
co_applicants = resolve_co_applicants.(sole_proprietorships)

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
            "account_age": "<%= @to_months.(@cell.("cam:G100")) %>",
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
            "account_age": "<%= @to_months.(@cell.("cam:G101")) %>",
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
          "verified_vintage": "<%= @to_years.(@cell.("cam:E112")) %>",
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
          "verified_vintage": "<%= @to_years.(@cell.("cam:E113")) %>",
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

info = if read_field.(application, [:gpt_extract]) do
  check info, "Borrower Information Extraction Completed", :passed, required: true
else
  check info, "Borrower Information Extraction Failed", :failed, required: true
end


application_export_summary_title = ["Description", "Download"]

application_export_rows = [
  [
    "Complete export of application data, documents, financials, workflow, queries, and linked entities.",
    ["form", "Full Application Download", full_application_export_encoded]
  ]
]

info = summary(info, "Application Export", :table, [application_export_summary_title | application_export_rows])

info
