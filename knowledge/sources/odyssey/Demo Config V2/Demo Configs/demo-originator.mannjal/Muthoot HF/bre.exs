
################################ BRE LOGIC START #################################
# MHFCL Housing Finance (HL / LAP) demo BRE — aligned to:
#   • Credit Policy (incl. 06.11.2025 modifications; Feb 2026 issued copy) — Section 4 products, Section 6.7 bureau (≥600), Section 7 FOIR/LTV/DIR/banking/income, Section 13 deviations
#   • Technical Policy (Board-approved Aug 2024) — Section 4 technical appraisal, valuation, disbursement discipline
#
# Policy regression tests: `cd muthoot_hf_policy_tests && mix test` (same folder as this file).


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
    case data do
      map when is_map(map) ->
        case Map.get(map, :udfd) || Map.get(map, "udfd") do
          udfd when is_map(udfd) -> udfd
          _ -> %{}
        end

      _ ->
        %{}
    end
end

self_attested? = fn udfd ->
  value =
    Map.get(udfd, "Self Attested*") ||
      Map.get(udfd, "Self Attested") ||
      Map.get(udfd, "Self Attested**") ||
      ""

  (value || "") |> to_string() |> String.trim() |> String.downcase() == "yes"
end

self_attested_filled? = fn record ->
  udfd = udf.(record)

  (Map.get(udfd, "Self Attested*") ||
     Map.get(udfd, "Self Attested") ||
     Map.get(udfd, "Self Attested**") ||
     "") not in [nil, ""]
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
  Enum.reduce(Map.get(info.application || %{}, :attachments, %{}) || %{}, %{}, fn {key, attachment_item}, acc ->
    file_key = Map.get(attachment_item, "s3_path", key)
    if is_nil(file_key), do: acc, else: Map.put(acc, file_key, attachment_item)
  end)

demographics_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  Enum.reduce(sp.sole_proprietorship_kyc_info || [], acc, fn kyc_info, acc2 ->
    if kyc_info.attachments && is_map(kyc_info.attachments), do: Map.merge(acc2, kyc_info.attachments), else: acc2
  end)
end)

banking_income_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  financial_info = sp.sole_proprietorship_financial_info || %{}
  banking_files = acc
  banking_files = Enum.reduce(Map.get(financial_info, :sole_proprietorship_bank_accounts, []) || [], banking_files, fn ba, a ->
    if ba.attachments && is_map(ba.attachments), do: Map.merge(a, ba.attachments), else: a
  end)
  banking_files = Enum.reduce(Map.get(financial_info, :sole_proprietorship_bank_accounts, []) || [], banking_files, fn ba, a ->
    Enum.reduce(ba.sole_proprietorship_banking_analysis || [], a, fn analysis, a2 ->
      if analysis.attachments && is_map(analysis.attachments), do: Map.merge(a2, analysis.attachments), else: a2
    end)
  end)
  banking_files = Enum.reduce(Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || [], banking_files, fn x, a ->
    if x.attachments && is_map(x.attachments), do: Map.merge(a, x.attachments), else: a
  end)
  banking_files = Enum.reduce(Map.get(financial_info, :sole_proprietorship_salary, []) || [], banking_files, fn x, a ->
    if x.attachments && is_map(x.attachments), do: Map.merge(a, x.attachments), else: a
  end)
  banking_files = Enum.reduce(Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || [], banking_files, fn x, a ->
    if x.attachments && is_map(x.attachments), do: Map.merge(a, x.attachments), else: a
  end)
  banking_files
end)

business_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  acc = Enum.reduce(sp.sole_proprietorship_business_info || [], acc, fn x, a ->
    if x.attachments && is_map(x.attachments), do: Map.merge(a, x.attachments), else: a
  end)
  Enum.reduce(sp.sole_proprietorship_verification_details || [], acc, fn x, a ->
    if x.attachments && is_map(x.attachments), do: Map.merge(a, x.attachments), else: a
  end)
end)

credit_bureau_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  Enum.reduce(sp.sole_proprietorship_credit_info || [], acc, fn x, a ->
    if x.attachments && is_map(x.attachments), do: Map.merge(a, x.attachments), else: a
  end)
end)


# Four-state Status column (shared across BRE table summaries).
# UI colours (Tailwind / DaisyUI badges): Pass → green (badge-success); Missing & Deviation → orange/amber (badge-warning);
# Fail → red (badge-error). Other blocks in this file (CAM empties, checklist “Verified/Pending”) use ad-hoc badges and are not this model.
bre_status_missing = ["badge-warning", "Incomplete"]
bre_status_pass = ["badge-success", "Pass"]
bre_status_fail = ["badge-error", "Fail"]
bre_status_deviation = ["badge-warning", "Deviation"]

summary_row_status = fn row -> Enum.at(row, 2) end

# Enrich the existing check with the first failing summary rule; do not create another check.
reference_check = fn current_info, title, status, rows ->
  failed_row = Enum.find(rows || [], fn row ->
    case Enum.at(row, 2) do
      [_, row_status] when row_status in ["Deviation", "Fail", "Failed", "Incomplete", "Incomplete Data"] -> true
      _ -> false
    end
  end)

  details =
    case {status, failed_row} do
      {:failed, [rule, result, _row_status, next_step | rest]} ->
        policy_reference = List.first(rest) || ""
        %{
          "failure_reason" => "#{rule}: #{result}",
          "impact" => "#{rule} did not meet the configured reference#{if policy_reference != "", do: " (#{policy_reference})", else: ""}.",
          "next_step" => if(is_binary(next_step), do: next_step, else: "Review the related rule and supporting data."),
          "expected" => policy_reference,
          "actual" => result
        }
      {:failed, _} ->
        %{"failure_reason" => "One or more rules in this section did not pass.", "impact" => "This section requires attention before related work can proceed.", "next_step" => "Review the section summary and correct the failing data.", "expected" => "All configured rules pass", "actual" => "One or more rules did not pass"}
      _ ->
        %{"impact" => "All configured rules for this section passed.", "expected" => "All configured rules pass", "actual" => "All configured rules passed"}
    end

  check_result = fn _application, _current_user ->
    Map.merge(%{"title" => title, "status" => if(status == :failed, do: "failed", else: "passed"), "required" => true}, details)
  end

  func_check(current_info, title, check_result, required: true, failure_reason: Map.get(details, "failure_reason"), impact: Map.get(details, "impact"), next_step: Map.get(details, "next_step"))
end


deviations_raw =
  Map.get(info.application || %{}, :deviations) ||
    Map.get(info.application || %{}, "deviations")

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
    "Surrogate — HL Ticket",
    "Surrogate — ITR",
    "Surrogate — Income Assessment",
    "Surrogate — Bank Statement RCU",
    "Surrogate — Primary Bank Vintage",
    "Surrogate — Other Bank Vintage",
    "Surrogate — EMI vs ABB",
    "Surrogate — EMI / ABB",
    "Surrogate — Bank Account Count",
    "Surrogate — Monthly Activity",
    "Surrogate — Inward Bounces",
    "Surrogate — Outward Bounces",
    "Surrogate — CC/OD Exclusion",
    "Surrogate — Loan Credits Removed",
    "Surrogate — ABB Floor"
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
    "Surrogate — HL LTV",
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
      bre_status_pass,
      "Female applicant and valid co-applicant relationship verified",
      "Co-Applicant Required Section"]]

  # No co-applicant
  length(co_applicants) == 0 ->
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

# Banking rules
loan_requirement = Map.get(info.application || %{}, :loan_requirement, %{}) || %{}
sanction_details =
  case Map.get(info.application || %{}, :sanction_details, %{}) || %{} do
    list when is_list(list) -> List.first(list) || %{}
    %{} = rec -> rec
    _ -> %{}
  end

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

# HL / LAP only — amount, tenure, and sub-product bands follow Credit Policy Section 4 (enforced in checks below).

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

IO.inspect(sp_banking)

# Business rules
# Checks if the loan purpose is one of the allowed list

loan_requirement_udfd_for_purpose =
  Map.get(loan_requirement || %{}, :udfd, %{}) ||
    Map.get(loan_requirement || %{}, "udfd", %{}) ||
    %{}

end_use =
  Map.get(loan_requirement || %{}, :end_use, nil) ||
    Map.get(loan_requirement || %{}, "end_use", nil) ||
    Map.get(loan_requirement_udfd_for_purpose, "end_use", nil) ||
    Map.get(loan_requirement_udfd_for_purpose, "Sub Product*") ||
    Map.get(loan_requirement_udfd_for_purpose, "Sub Product") ||
    Map.get(loan_requirement || %{}, :sub_product, nil) ||
    Map.get(loan_requirement || %{}, "sub_product", nil)

sp_business =
  if loan_requirement not in [%{}, nil] and end_use != nil and illegal_loan_purpose?.(end_use) do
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
  if loan_requirement not in [%{}, nil] do
    loan_requirement_udfd =
      Map.get(loan_requirement || %{}, :udfd, %{}) ||
        Map.get(loan_requirement || %{}, "udfd", %{}) ||
        %{}

    product_raw =
      Map.get(sanction_details || %{}, :loan_type, nil) ||
        Map.get(sanction_details || %{}, "loan_type", nil) ||
        Map.get(loan_requirement || %{}, :loan_type, nil) ||
        Map.get(loan_requirement || %{}, "loan_type", nil) ||
        Map.get(loan_requirement_udfd, "Product*", nil) ||
        Map.get(loan_requirement_udfd, "Product", nil)

    # HL/LAP variant stored on loan_requirement as `end_use` (UI label remains "Sub Product*" / "Sub Product").
    sub_product_raw =
      Map.get(loan_requirement || %{}, :end_use, nil) ||
        Map.get(loan_requirement || %{}, "end_use", nil) ||
        Map.get(loan_requirement_udfd, "end_use", nil) ||
        Map.get(loan_requirement || %{}, :sub_product, nil) ||
        Map.get(loan_requirement || %{}, "sub_product", nil) ||
        Map.get(loan_requirement_udfd, "Sub Product*") ||
        Map.get(loan_requirement_udfd, "Sub Product")

    loan_amount_value =
      (Map.get(loan_requirement || %{}, "applied_loan_amount", nil) ||
         Map.get(loan_requirement || %{}, :applied_loan_amount, nil))
      |> extract_amount_rupees.()

    tenure_months =
      Map.get(loan_requirement || %{}, "applied_loan_tenure", nil) ||
        Map.get(loan_requirement || %{}, :applied_loan_tenure, nil)

    interest_value =
      Map.get(loan_requirement || %{}, "applied_loan_interest", nil) ||
        Map.get(loan_requirement || %{}, :applied_loan_interest, nil)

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

    sub_product_symbol =
      case product_key do
        "HL" -> Map.get(hl_sub_products, sub_product_value)
        "LAP" -> Map.get(lap_sub_products, sub_product_value)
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

# Checks if kyc info entries exists for sole proprietorships and if there are no failed KYC checks
sp_demographics = Enum.reduce(sole_proprietorships || [], sp_demographics, fn sp, acc ->
  kyc_info = Map.get(sp || %{}, :sole_proprietorship_kyc_info, []) || []
  sp_name = Map.get(sp || %{}, :name, "Unknown")
  applicant_type = Map.get(sp || %{}, :applicant_type) || Map.get(sp || %{}, "applicant_type") || ""
  financial_party = Map.get(udf.(sp), "Financial Party*") || Map.get(udf.(sp), "Financial Party")

  verified_document_types =
    kyc_info
    |> Enum.filter(fn x ->
      (Map.get(x || %{}, :verification_status) || Map.get(x || %{}, "verification_status")) == "Yes"
    end)
    |> Enum.map(fn x -> Map.get(x || %{}, :document_type) || Map.get(x || %{}, "document_type") || "" end)
    |> MapSet.new()

  has_doc = fn aliases -> Enum.any?(aliases, &MapSet.member?(verified_document_types, &1)) end

  has_pan = has_doc.(["PAN"])
  has_aadhaar = has_doc.(["Aadhaar", "Aadhar"])
  has_form60 = has_doc.(["Form60", "Form 60"])

  identity_proof_count =
    [
      has_doc.(["Passport"]),
      has_pan,
      has_doc.(["Driving License"]),
      has_doc.(["Voter ID", "Voter Id", "VoterID"]),
      has_doc.(["Government Photo ID"]),
      has_aadhaar
    ]
    |> Enum.count(& &1)

  affidavit_allowed = applicant_type in ["Co-Applicant", "Co Applicant", "Coapplicant"] and has_doc.(["Notarized Affidavit"])
  residence_proof = has_doc.(["Passport", "Driving License", "Voter ID", "Electricity Bill", "Telephone Bill", "Registered Sale Agreement / Sale Deed", "Rental agreement / Lease deed", "Pension Payment Card", "Banker Photo and Signature Verification", "Bank Passbook", "Certificate from governing body", "Post Office Passbook", "Aadhar", "Aadhaar"]) or affidavit_allowed
  age_proof = has_doc.(["Passport", "PAN", "Driving License", "Voter ID", "Birth Certificate", "School Leaving Certificate", "Aadhar", "Aadhaar"]) or affidavit_allowed
  signature_proof = has_doc.(["Passport", "PAN", "Driving License", "Banker Photo and Signature Verification"]) or affidavit_allowed
  pan_rule_satisfied = (financial_party == "Yes" and has_pan) or (financial_party == "No" and (has_pan or has_form60))

  # Check if address is present in borrower info
  current_address = Map.get(sp || %{}, :current_address, "")
  permanent_address = Map.get(sp || %{}, :permanent_address, "")
  address_line_1 = Map.get(sp || %{}, :address_line_1, "")
  address = Map.get(sp || %{}, :address, "")

  has_address = current_address not in [nil, ""] or
                permanent_address not in [nil, ""] or
                address_line_1 not in [nil, ""] or
                address not in [nil, ""]

  valid_kyc = has_aadhaar and identity_proof_count >= 2 and pan_rule_satisfied and residence_proof and age_proof and signature_proof and has_address

  missing_kyc_groups =
    [
      if(financial_party not in ["Yes", "No"], do: "financial/non-financial party classification", else: nil),
      if(not has_aadhaar, do: "mandatory Aadhaar", else: nil),
      if(identity_proof_count < 2, do: "two identity proofs", else: nil),
      if(not pan_rule_satisfied, do: "PAN for financial party or PAN/Form 60 for non-financial party", else: nil),
      if(not residence_proof, do: "residence proof", else: nil),
      if(not age_proof, do: "age proof", else: nil),
      if(not signature_proof, do: "signature proof", else: nil),
      if(not has_address, do: "captured address", else: nil)
    ]
    |> Enum.reject(&is_nil/1)

  # Determine appropriate message
  {status, message, action} = cond do
    valid_kyc ->
      {bre_status_pass, sp_name <> " - KYC proof groups verified", "None"}

    true ->
      {bre_status_missing, sp_name <> " - KYC evidence incomplete", "Capture/verify: #{Enum.join(missing_kyc_groups, ", ")}."}
  end

  acc = acc ++ [["Identity & Address Proof", message, status, action, "CP-037 / CP-038 — Credit Policy Section 9"]]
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
        acc ++ [["Age Validation", "Age Verified - #{age} years", bre_status_pass, "None", "Age Validation Section"]]
      # Co-Applicant/Guarantor: 18-70 years
      applicant_type in ["Co-Applicant", "Guarantor"] and age in 18..70 ->
        acc ++ [["Age Validation", "Age Verified - #{age} years", bre_status_pass, "None", "Age Validation Section"]]
      # Deviation cases
      applicant_type == "Applicant" ->
        expected_range = "21-60 years"
        acc ++ [["Age Validation", "Age Not Within Required Range - #{age} years", bre_status_deviation, "Age must be between #{expected_range}", "Age Validation Section"]]
      applicant_type in ["Co-Applicant", "Guarantor"] ->
        expected_range = "18-70 years"
        acc ++ [["Age Validation", "Age Not Within Required Range - #{age} years", bre_status_deviation, "Age must be between #{expected_range}", "Age Validation Section"]]
      true ->
        acc ++ [["Age Validation", "Age Not Within Required Range - #{age} years", bre_status_deviation, "Please verify applicant type and age requirements", "Age Validation Section"]]
    end
  else
    acc ++ [["Age Validation", "Age Data Not Present", bre_status_missing, "Please provide age data", "Age Validation Section"]]
  end

end)

IO.inspect("WORKS - 2")

captured_product_key =
  (Map.get(loan_requirement_udfd_for_purpose, "Product*") ||
     Map.get(loan_requirement_udfd_for_purpose, "Product") ||
     Map.get(loan_requirement || %{}, :loan_type) ||
     Map.get(loan_requirement || %{}, "loan_type") ||
     "")
  |> to_string()
  |> String.trim()
  |> String.upcase()

sp_applicant = Enum.find(sole_proprietorships || [], fn sp ->
  Map.get(sp || %{}, :applicant_type, "") == "Applicant"
end) || %{}
# Checks if an applicant is present and if they have the kyc docs in the bkyc list and they are verified
sp_business = if captured_product_key == "LAP" do
  if sp_applicant not in [nil, %{}] do
    kyc_info = Map.get(sp_applicant, :sole_proprietorship_kyc_info, []) || []
    if Enum.any?(kyc_info, fn ki ->
      Map.get(ki || %{}, :document_type, "") in bkyc_list and Map.get(ki || %{}, :verification_status, "") == "Yes"
    end),
      do: sp_business ++ [["BKYC", "Business KYC Verified", bre_status_pass, "None", "KYC Policy Section"]],
      else: sp_business ++ [["BKYC", "Missing Business KYC Documents", bre_status_deviation, "Udyam Required for Business KYC", "KYC Policy Section"]]
  else
    sp_business ++ [["BKYC", "Missing Business KYC Documents", bre_status_deviation, "Udyam Required for Business KYC", "KYC Policy Section"]]
  end
else
  sp_business ++ [["BKYC", "Not applicable to the individual HL path", bre_status_pass, "None", "Phase-one HL scope (pending D01)"]]
end

# Checks if any business checks fail and adds it to checks section
info =
  if Enum.any?(sp_business, fn row ->
       status = summary_row_status.(row)
       status in [bre_status_deviation, bre_status_fail, bre_status_missing]
     end),
     do: reference_check.(info, "BUSINESS AND REFERENCES", :failed, sp_business),
     else: reference_check.(info, "BUSINESS AND REFERENCES", :passed, sp_business)

IO.inspect("WORKS - 3")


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

IO.inspect("WORKS - 4")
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

IO.inspect("WORKS - 5")
monthly_emi = if loan_requirement not in [%{}, nil] do
  applied_loan_interest = Map.get(loan_requirement, :applied_loan_interest, nil)
  applied_loan_tenure = Map.get(loan_requirement, :applied_loan_tenure, nil)
  if loan_amount != nil and loan_amount != 0 and applied_loan_interest != nil and applied_loan_interest != 0 and applied_loan_tenure != nil and applied_loan_tenure != 0,
    do: calculate_emi.(loan_amount, applied_loan_interest, applied_loan_tenure),
    else: 0
else
  0
end

IO.inspect("WORKS - 6")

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

      # UDF labels may be persisted with or without the required-field `*` suffix.
      # Accept both forms so FOIR uses the same income data shown by consolidation.
      month1 = Map.get(udfd_record, "Month 1 Revenue*") ||
        Map.get(udfd_record, "Month 1 Revenue") ||
        Map.get(record, :month_1_revenue) ||
        Map.get(record, "month_1_revenue")
      month2 = Map.get(udfd_record, "Month 2 Revenue*") ||
        Map.get(udfd_record, "Month 2 Revenue") ||
        Map.get(record, :month_2_revenue) ||
        Map.get(record, "month_2_revenue")
      month3 = Map.get(udfd_record, "Month 3 Revenue*") ||
        Map.get(udfd_record, "Month 3 Revenue") ||
        Map.get(record, :month_3_revenue) ||
        Map.get(record, "month_3_revenue")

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

format_rupees_display = fn amount_rupees ->
  cond do
    is_nil(amount_rupees) -> "-"
    amount_rupees == 0 -> "₹0.00"
    true -> "₹" <> :erlang.float_to_binary(amount_rupees * 1.0, decimals: 2)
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
cash_flow_status = if cash_flow > 0, do: bre_status_pass, else: bre_status_deviation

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
info = if foir_status == bre_status_pass, do: reference_check.(info, "FOIR", :passed, sp_demographics), else: reference_check.(info, "FOIR", :failed, sp_demographics)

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
    %{key: "Approved EMI (Proposed Loan)", value: format_money_from_paise.(prospective_emi_paise)},
    %{key: "Fixed EMI Obligations (Existing)", value: format_money_from_paise.(existing_emi_paise)},
    %{key: "Household / Personal Expenses", value: format_money_from_paise.(total_personal_expenses_paise)},
    %{key: "Total Income (for DIR)", value: format_money_from_paise.(total_income_considered_paise)},
    %{key: "DIR %", value: if(is_number(dir_value), do: "#{round_value.(dir_value, 2)}%", else: "—")},
    %{key: "Max DIR (Policy)", value: "90%"},
    %{key: "Status", value: dir_status},
    %{key: "Action", value: dir_action}
  ])

dir_reference_rows = [["DIR", if(is_number(dir_value), do: "#{round_value.(dir_value, 2)}%", else: "Not available"), dir_status, dir_action, "Maximum DIR 90% (Credit Policy Section 7.2)"]]
info = if dir_status == bre_status_pass, do: reference_check.(info, "DIR", :passed, dir_reference_rows), else: reference_check.(info, "DIR", :failed, dir_reference_rows)

# ── Income Assessment — Applicant Consolidation Card ────────────────────────────────────────
# Per-applicant breakdown of business P&L, salary, and other income, then the totals used
# for FOIR and DIR so analysts can audit income selection in one place.
income_per_applicant =
  Enum.map(sole_proprietorships || [], fn sp ->
    sp_name        = Map.get(sp || %{}, :name, "Unknown")
    applicant_type = Map.get(sp || %{}, :applicant_type, "") || ""

    financial_info =
      case Map.get(sp || %{}, :sole_proprietorship_financial_info) do
        list when is_list(list) -> List.first(list) || %{}
        %{} = m                 -> m
        _                       -> %{}
      end

    itr_financials = Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []

    # Business / P&L income (EBITDA ÷ 12 → monthly)
    income_pnl_raw =
      List.first(itr_financials)
      |> then(fn x -> if(x == nil, do: %{}, else: x) end)
      |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
      |> then(fn x -> if(x == nil, do: %{}, else: x) end)
      |> Map.get(:sole_proprietorship_debits, %{})
      |> then(fn x -> if(x == nil, do: %{}, else: x) end)
      |> Map.get(:ebidta, %{amount: 0}) || %{amount: 0}

    business_income_pm = return_amount.(income_pnl_raw) / 12

    # Other income (monthly net)
    other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []
    other_income_pm = Enum.reduce(other_income_entries, 0, fn ie, acc ->
      net = Map.get(ie || %{}, :net_monthly_income, %{amount: 0}) || %{amount: 0}
      acc + return_amount.(net)
    end)

    # Salary income (net monthly)
    salary_entries = Map.get(financial_info, :sole_proprietorship_salary, []) || []
    salary_pm = Enum.reduce(salary_entries, 0, fn s, acc ->
      net = Map.get(s || %{}, :net_salary, %{amount: 0}) || %{amount: 0}
      acc + return_amount.(net)
    end)

    total_pm = business_income_pm + salary_pm + other_income_pm
    {sp_name, applicant_type, business_income_pm, salary_pm, other_income_pm, total_pm}
  end)

total_household_income_pm =
  Enum.reduce(income_per_applicant, 0, fn {_, _, _, _, _, t}, acc -> acc + t end)

primary_applicant_income_pm =
  income_per_applicant
  |> Enum.filter(fn {_, type, _, _, _, _} -> type == "Applicant" end)
  |> Enum.reduce(0, fn {_, _, _, _, _, total}, acc -> acc + total end)

co_applicant_income_pm =
  income_per_applicant
  |> Enum.filter(fn {_, type, _, _, _, _} -> type != "Applicant" end)
  |> Enum.reduce(0, fn {_, _, _, _, _, total}, acc -> acc + total end)

income_card_rows =
  Enum.flat_map(income_per_applicant, fn {name, type, business, salary, other, total} ->
    label = "#{name}#{if type != "", do: " (#{type})", else: ""}"
    [
      %{key: "#{label} — Business / P&L Income (pm)", value: format_rupees_display.(business)},
      %{key: "#{label} — Salary Income (pm)",          value: format_rupees_display.(salary)},
      %{key: "#{label} — Other Income (pm)",            value: format_rupees_display.(other)},
      %{key: "#{label} — Sub-Total (pm)",               value: format_rupees_display.(total)}
    ]
  end)

income_card_rows =
  income_card_rows ++
  [
    %{key: "Primary Applicant — Total Income (pm)",          value: format_rupees_display.(primary_applicant_income_pm)},
    %{key: "Co-Applicants — Total Income (pm)",              value: format_rupees_display.(co_applicant_income_pm)},
    %{key: "Total Household Income (all applicants, pm)",    value: format_rupees_display.(total_household_income_pm)},
    %{key: "Income Considered for FOIR (selected stream)",   value: format_rupees_display.(selected_income_for_foir_rupees)},
    %{key: "Income Considered for DIR",                      value: format_rupees_display.(selected_income_for_foir_rupees)}
  ]

info = summary(info, "Income Assessment — Applicant Consolidation (Credit Policy Section 7)", :list, income_card_rows)

# Caution / Restricted Profile Check (Credit Policy Sections 10 & 11)
# Checks UDF flags for negative list / caution list indicators
caution_udf = Map.get(loan_requirement || %{}, :udfd, %{}) || %{}
sp_demographics =
  Enum.reduce(sole_proprietorships || [], sp_demographics, fn sp, acc ->
    sp_name = Map.get(sp || %{}, :name, "Unknown")
    sp_udf = Map.get(sp || %{}, :udfd, %{}) || Map.get(sp || %{}, "udfd", %{}) || %{}

    # Check negative list flag (declined once before, fraud, or CIBIL -1)
    on_negative_list =
      Map.get(sp_udf, "Negative List*", nil) ||
      Map.get(sp_udf, "Negative List", nil) ||
      Map.get(sp_udf, "negative_list", nil)

    # Check caution list flag (declined once, irregular conduct, area risk)
    on_caution_list =
      Map.get(sp_udf, "Caution List*", nil) ||
      Map.get(sp_udf, "Caution List", nil) ||
      Map.get(sp_udf, "caution_list", nil)

    cond do
      on_negative_list in ["Yes", "yes", true, "true"] ->
        acc ++ [["Negative / Caution Profile - #{sp_name}",
          "Applicant flagged on Negative List",
          bre_status_fail,
          "Case cannot proceed. Applicant is on MHFCL Negative List. (Credit Policy Section 10)",
          "Credit Policy Sections 10 & 11"]]

      on_caution_list in ["Yes", "yes", true, "true"] ->
        acc ++ [["Negative / Caution Profile - #{sp_name}",
          "Applicant flagged on Caution List",
          bre_status_deviation,
          "Enhanced due diligence required. Escalate to Branch Credit Manager with full background check. (Credit Policy Section 11)",
          "Credit Policy Sections 10 & 11"]]

      on_negative_list == nil and on_caution_list == nil ->
        acc ++ [["Negative / Caution Profile - #{sp_name}",
          "Caution / negative list flag not captured",
          bre_status_missing,
          "Capture Negative List and Caution List screening status in UDF fields.",
          "Credit Policy Sections 10 & 11"]]

      true ->
        acc ++ [["Negative / Caution Profile - #{sp_name}",
          "No adverse flags",
          bre_status_pass,
          "None",
          "Credit Policy Sections 10 & 11"]]
    end
  end)

# Checks if any of the demographics check fails and adds it to checks section
info =
  if Enum.any?(sp_demographics || [], fn row ->
       summary_row_status.(row) in [bre_status_deviation, bre_status_fail, bre_status_missing]
     end) or length(sp_demographics || []) == 0,
     do: reference_check.(info, "DEMOGRAPHICS - OVERALL", :failed, sp_demographics),
     else: reference_check.(info, "DEMOGRAPHICS - OVERALL", :passed, sp_demographics)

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
          credit_score != nil and credit_score in 600..900 ->
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "Credit Score Verified",
                             bre_status_pass,
                             "Meets Credit Policy Section 6.7 — bureau score ≥ 600.",
                             "Credit Policy Section 6.7"]]
          credit_score != nil and credit_score in 575..599 ->
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "Score In Deviation Range",
                             bre_status_deviation,
                             "Below policy minimum 600; treat as deviation pending DOA / Section 13 matrix.",
                             "Credit Policy Section 6.7 / Section 13"]]
          credit_score == -1 ->
            # New to Credit logic (no product): Co-Applicant Pass, Applicant Deviation
            {status, action} = cond do
              person_type == "Co-Applicant" ->
                {bre_status_pass, "None"}
              true ->
                {bre_status_deviation, "No credit history. Additional assessment required."}
            end
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "New to Credit",
                             status,
                             action,
                             "Credit Policy Section 6.7"]]
          true ->
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "Score Below Minimum",
                             bre_status_fail,
                             "Below Credit Policy Section 6.7 minimum (600) and outside deviation band.",
                             "Credit Policy Section 6.7"]]
        end

      "Equifax" ->
        cond do
          credit_score != nil and credit_score in 600..900 ->
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "Credit Score Verified",
                             bre_status_pass,
                             "Meets Credit Policy Section 6.7 — bureau score ≥ 600.",
                             "Credit Policy Section 6.7"]]
          credit_score != nil and credit_score in 575..599 ->
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "Score In Deviation Range",
                             bre_status_deviation,
                             "Below policy minimum 600; treat as deviation pending DOA / Section 13 matrix.",
                             "Credit Policy Section 6.7 / Section 13"]]
          credit_score == -1 ->
            # New to Credit logic (no product): Co-Applicant Pass, Applicant Deviation
            {status, action} = cond do
              person_type == "Co-Applicant" ->
                {bre_status_pass, "None"}
              true ->
                {bre_status_deviation, "No credit history. Additional assessment required."}
            end
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "New to Credit",
                             status,
                             action,
                             "Credit Policy Section 6.7"]]
          true ->
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "Score Below Minimum",
                             bre_status_fail,
                             "Below Credit Policy Section 6.7 minimum (600) and outside deviation band.",
                             "Credit Policy Section 6.7"]]
        end

      "CRIF" ->
        cond do
          credit_score != nil and credit_score in 600..900 ->
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "Credit Score Verified",
                             bre_status_pass,
                             "Meets Credit Policy Section 6.7 — bureau score ≥ 600.",
                             "Credit Policy Section 6.7"]]
          credit_score != nil and credit_score in 575..599 ->
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "Score In Deviation Range",
                             bre_status_deviation,
                             "Below policy minimum 600; treat as deviation pending DOA / Section 13 matrix.",
                             "Credit Policy Section 6.7 / Section 13"]]
          credit_score == -1 ->
            # New to Credit logic (no product): Co-Applicant Pass, Applicant Deviation
            {status, action} = cond do
              person_type == "Co-Applicant" ->
                {bre_status_pass, "None"}
              true ->
                {bre_status_deviation, "No credit history. Additional assessment required."}
            end
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "New to Credit",
                             status,
                             action,
                             "Credit Policy Section 6.7"]]
          true ->
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "Score Below Minimum",
                             bre_status_fail,
                             "Below Credit Policy Section 6.7 minimum (600) and outside deviation band.",
                             "Credit Policy Section 6.7"]]
        end

      # Unsupported bureau
      _ ->
        credit_checks ++ [["Credit Score - #{person_type}",
                          "Unsupported Credit Bureau",
                          bre_status_missing,
                          "Capture bureau report (CIBIL / Equifax / CRIF) — Credit Policy Section 6.7 (score ≥ 600).",
                          "Credit Policy Section 6.7"]]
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
        do: credit_checks ++ [["Credit Overdue - #{person_type}", "Significant Overdue", bre_status_deviation, "Need Clearance Proof", "Bureau Section & Bureau Overdue Section"]],
        else: credit_checks ++ [["Credit Overdue - #{person_type}", "No Significant Overdue", bre_status_pass, "None", "Bureau Section & Bureau Overdue Section"]]

      # DPD 30+ in Last 12 Months — L1A Deviation (Credit Policy Section 13, Row 25)
      dpd_30_loans = Enum.filter(existing_loans, fn loan ->
        dpd_30 = Map.get(loan || %{}, :dpd_over_30_in_12m, false)
        dpd_30 == true or dpd_30 == "true" or dpd_30 == 1
      end)
      credit_checks =
        cond do
          length(dpd_30_loans) > 0 ->
            credit_checks ++ [["DPD 30+ (Last 12 Months) - #{person_type}",
              "#{length(dpd_30_loans)} loan(s) with 30+ DPD in last 12 months",
              bre_status_deviation,
              "L1A deviation approval required. Collect clearance proof and sanction history. (Credit Policy Section 13, Row 25)",
              "Credit Policy Section 13 (Row 25)"]]
          length(existing_loans) > 0 ->
            credit_checks ++ [["DPD 30+ (Last 12 Months) - #{person_type}",
              "No 30+ DPD in last 12 months",
              bre_status_pass,
              "None",
              "Credit Policy Section 13 (Row 25)"]]
          true ->
            credit_checks
        end

      # DPD 90+ in Last 2 Years — L2A Deviation (Credit Policy Section 13, Row 24)
      dpd_90_loans = Enum.filter(existing_loans, fn loan ->
        dpd_90 = Map.get(loan || %{}, :dpd_over_90_in_36m, false)
        dpd_90 == true or dpd_90 == "true" or dpd_90 == 1
      end)
      credit_checks =
        cond do
          length(dpd_90_loans) > 0 ->
            credit_checks ++ [["DPD 90+ (Last 2 Years) - #{person_type}",
              "#{length(dpd_90_loans)} loan(s) with 90+ DPD in last 2 years",
              bre_status_deviation,
              "L2A deviation approval required. Case must be referred to higher sanctioning authority. (Credit Policy Section 13, Row 24)",
              "Credit Policy Section 13 (Row 24)"]]
          length(existing_loans) > 0 ->
            credit_checks ++ [["DPD 90+ (Last 2 Years) - #{person_type}",
              "No 90+ DPD in last 2 years",
              bre_status_pass,
              "None",
              "Credit Policy Section 13 (Row 24)"]]
          true ->
            credit_checks
        end

      credit_checks
    else
      credit_checks = credit_checks ++ [["Credit Overdue - #{person_type}", "No Existing Loan Details Present", bre_status_pass, "None", "Bureau Section & Bureau Overdue Section"]]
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
  if Enum.any?(all_credit_checks || [], fn row ->
       summary_row_status.(row) in [bre_status_deviation, bre_status_fail, bre_status_missing]
     end) or length(all_credit_checks || []) == 0,
     do: reference_check.(info, "CREDIT BUREAU - OVERALL", :failed, all_credit_checks),
     else: reference_check.(info, "CREDIT BUREAU - OVERALL", :passed, all_credit_checks)

all_credit_checks_with_action =
  if all_credit_checks != [] do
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

info =
  if Enum.any?(sp_income || [], fn row -> summary_row_status.(row) != bre_status_pass end) or length(sp_income || []) == 0,
     do: reference_check.(info, "INCOME & ELIGIBILITY CHECKS", :failed, sp_loan_requirement),
     else: reference_check.(info, "INCOME & ELIGIBILITY CHECKS", :passed, sp_loan_requirement)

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
              bre_status_missing,
              missing_details,
              "Credit Policy Section 7.4 (banking conduct)"]]

    # No banking data available
    length(banking_info || []) == 0 ->
      acc ++ [["Average Banking Credits (ABC)",
              "Missing Banking Data - " <> (sp.name || "Unknown"),
              bre_status_missing,
              "Bank account details not available",
              "Credit Policy Section 7.4 (banking conduct)"]]

    # Loan <= 3L, no minimum requirements
    loan_amount <= 300_000 ->
      acc ++ [["Average Banking Credits (ABC)",
              "No Minimum Requirements - " <> (sp.name || "Unknown"),
              bre_status_pass,
              "Loan amount ≤ ₹3L, no minimum ABC requirements",
              "Credit Policy Section 7.4 (banking conduct)"]]

    # ABC below threshold
    total_abc < min_abc ->
      acc ++ [["Average Banking Credits (ABC)",
              "Low Average Credits - " <> (sp.name || "Unknown"),
              bre_status_deviation,
              "ABC (#{round_value.(total_abc, 2)}) below required #{round_value.(min_abc, 2)} (2x EMI)",
              "Credit Policy Section 7.4 (banking conduct)"]]

    # ABC requirement met
    true ->
      acc ++ [["Average Banking Credits (ABC)",
              "Banking Credits Sufficient - " <> (sp.name || "Unknown"),
              bre_status_pass,
              "ABC (#{round_value.(total_abc, 2)}) meets minimum requirement",
              "Credit Policy Section 7.4 (banking conduct)"]]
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

# Surrogate Program BRE — explicit CP-034 / CP-036 controls.
surrogate_udf = Map.get(loan_requirement || %{}, :udfd, %{}) || Map.get(loan_requirement || %{}, "udfd", %{}) || %{}
program_type = Map.get(surrogate_udf, "Program Type", nil) || Map.get(surrogate_udf, "Surrogate Program", nil)

sp_banking =
  if program_type in ["Banking Surrogate", "Low LTV Surrogate", "banking_surrogate", "low_ltv_surrogate"] do
    number_value = fn
      value when is_number(value) -> value
      value when is_binary(value) ->
        case Float.parse(String.replace(value, ~r/[^0-9.\-]/u, "")) do
          {parsed, _} -> parsed
          :error -> 0
        end
      _ -> 0
    end

    bank_accounts_surr =
      Enum.flat_map(sp_applicant_list || [], fn sp ->
        fin_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{}) || %{}
        Map.get(fin_info, :sole_proprietorship_bank_accounts, []) || Map.get(fin_info, "sole_proprietorship_bank_accounts", []) || []
      end)

    account_metrics =
      Enum.map(bank_accounts_surr, fn account ->
        analyses = Map.get(account || %{}, :sole_proprietorship_banking_analysis, []) || Map.get(account || %{}, "sole_proprietorship_banking_analysis", []) || []

        Enum.reduce(analyses, %{
          abb: 0, credits: [], debits: [], inward_bounces: 0, outward_bounces: 0,
          inward_captured?: false, outward_captured?: false
        }, fn analysis, metrics ->
          credit = Map.get(analysis || %{}, :sole_proprietorship_banking_credit, %{}) || Map.get(analysis || %{}, "sole_proprietorship_banking_credit", %{}) || %{}
          debit = Map.get(analysis || %{}, :sole_proprietorship_banking_debit, %{}) || Map.get(analysis || %{}, "sole_proprietorship_banking_debit", %{}) || %{}
          hygiene = Map.get(analysis || %{}, :sole_proprietorship_hygiene_check, %{}) || Map.get(analysis || %{}, "sole_proprietorship_hygiene_check", %{}) || %{}
          credit_count = number_value.(Map.get(credit, :no_of_credit_transactions) || Map.get(credit, "no_of_credit_transactions"))
          debit_count = number_value.(Map.get(debit, :no_of_debit_transactions) || Map.get(debit, "no_of_debit_transactions"))
          inward_raw = Map.get(hygiene, :no_of_iw_cheque_returns) || Map.get(hygiene, "no_of_iw_cheque_returns")
          outward_raw = Map.get(hygiene, :no_of_ow_cheque_returns) || Map.get(hygiene, "no_of_ow_cheque_returns")

          %{
            abb: metrics.abb + return_amount.(Map.get(analysis || %{}, :average_bank_balance, %{amount: 0}) || Map.get(analysis || %{}, "average_bank_balance", %{amount: 0})),
            credits: if(credit_count > 0, do: metrics.credits ++ [credit_count], else: metrics.credits),
            debits: if(debit_count > 0, do: metrics.debits ++ [debit_count], else: metrics.debits),
            inward_bounces: max(metrics.inward_bounces, number_value.(inward_raw)),
            outward_bounces: max(metrics.outward_bounces, number_value.(outward_raw)),
            inward_captured?: metrics.inward_captured? or inward_raw not in [nil, ""],
            outward_captured?: metrics.outward_captured? or outward_raw not in [nil, ""]
          }
        end)
        |> Map.merge(%{
          vintage: number_value.(Map.get(account || %{}, :account_age) || Map.get(account || %{}, "account_age")),
          primary?: (Map.get(account || %{}, :repayment_account) || Map.get(account || %{}, "repayment_account")) in [true, "true", "Yes"],
          cc_od?: String.upcase(to_string(Map.get(account || %{}, :account_type) || Map.get(account || %{}, "account_type") || "")) in ["CC", "OD", "CC/OD", "CASH CREDIT", "OVERDRAFT"]
        })
      end)

    total_abb_surr = Enum.reduce(account_metrics, 0, &(&2 + &1.abb))
    total_accounts_surr = length(account_metrics)
    primary_metric = Enum.find(account_metrics, & &1.primary?) || List.first(account_metrics) || %{vintage: 0}
    other_vintages = account_metrics |> Enum.reject(&(&1 == primary_metric)) |> Enum.map(& &1.vintage)
    minimum_monthly_credits = account_metrics |> Enum.flat_map(& &1.credits) |> Enum.min(fn -> 0 end)
    minimum_monthly_debits = account_metrics |> Enum.flat_map(& &1.debits) |> Enum.min(fn -> 0 end)
    max_inward_bounces = account_metrics |> Enum.map(& &1.inward_bounces) |> Enum.max(fn -> 0 end)
    max_outward_bounces = account_metrics |> Enum.map(& &1.outward_bounces) |> Enum.max(fn -> 0 end)
    inward_bounces_captured = account_metrics != [] and Enum.all?(account_metrics, & &1.inward_captured?)
    outward_bounces_captured = account_metrics != [] and Enum.all?(account_metrics, & &1.outward_captured?)

    loan_amount_surr = return_amount.(Map.get(loan_requirement || %{}, :applied_loan_amount, %{amount: 0}))
    applied_interest_surr = Map.get(loan_requirement || %{}, :applied_loan_interest, 0)
    applied_tenure_surr = Map.get(loan_requirement || %{}, :applied_loan_tenure, 0)

    emi_surr = if loan_amount_surr > 0 and applied_interest_surr > 0 and applied_tenure_surr > 0 do
      monthly_rate = applied_interest_surr / 12 / 100
      (loan_amount_surr * monthly_rate * :math.pow(1 + monthly_rate, applied_tenure_surr)) /
        (:math.pow(1 + monthly_rate, applied_tenure_surr) - 1)
    else 0 end

    policy_id = if program_type in ["Banking Surrogate", "banking_surrogate"], do: "CP-034", else: "CP-036"
    income_assessed = Map.get(surrogate_udf, "Income Assessment Completed")
    latest_itr_available = Map.get(surrogate_udf, "Latest ITR Available")
    rcu_verified = Map.get(surrogate_udf, "Bank Statement RCU Verified")
    loan_credits_removed = Map.get(surrogate_udf, "Loan Credits Removed From ABB")

    surr_rows = [
      cond do
        loan_amount_surr >= 1_000_000 and loan_amount_surr <= 7_500_000 ->
          ["Surrogate — HL Ticket", "#{format_rupees_display.(loan_amount_surr)} — within ₹10L–₹75L", bre_status_pass, "None", "#{policy_id} — Credit Policy Section 8"]
        true ->
          ["Surrogate — HL Ticket", "#{format_rupees_display.(loan_amount_surr)} — outside ₹10L–₹75L", bre_status_fail, "Surrogate program is available only for HL tickets from ₹10 lakh through ₹75 lakh.", "#{policy_id} — Credit Policy Section 8"]
      end,
      cond do
        loan_amount_surr <= 2_000_000 -> ["Surrogate — ITR", "Loan ≤ ₹20L — ITR not mandatory", bre_status_pass, "None", "#{policy_id} — Credit Policy Section 8"]
        latest_itr_available in [true, "true", "Yes"] -> ["Surrogate — ITR", "Latest ITR captured for loan > ₹20L", bre_status_pass, "None", "#{policy_id} — Credit Policy Section 8"]
        true ->
          ["Surrogate — ITR", "Latest ITR missing for loan > ₹20L", bre_status_fail, "Capture the latest ITR before surrogate eligibility is accepted.", "#{policy_id} — Credit Policy Section 8"]
      end,
      ["Surrogate — Income Assessment", if(income_assessed in [true, "true", "Yes"], do: "Income assessment completed", else: "Income assessment not evidenced"), if(income_assessed in [true, "true", "Yes"], do: bre_status_pass, else: bre_status_fail), if(income_assessed in [true, "true", "Yes"], do: "None", else: "Complete and record the income assessment."), "#{policy_id} — Credit Policy Section 8"],
      ["Surrogate — Bank Statement RCU", if(rcu_verified in [true, "true", "Yes"], do: "RCU verification recorded", else: "RCU verification missing"), if(rcu_verified in [true, "true", "Yes"], do: bre_status_pass, else: bre_status_fail), if(rcu_verified in [true, "true", "Yes"], do: "None", else: "Complete bank-statement RCU verification."), "#{policy_id} — Credit Policy Section 8"]
    ]

    banking_rows =
      if program_type in ["Banking Surrogate", "banking_surrogate"] do
        [
          ["Surrogate — Primary Bank Vintage", "#{primary_metric.vintage} months", if(total_accounts_surr == 0, do: bre_status_missing, else: if(primary_metric.vintage >= 24, do: bre_status_pass, else: bre_status_fail)), if(primary_metric.vintage >= 24, do: "None", else: "Primary account must have at least 24 months' vintage."), "CP-034 — Credit Policy Section 8.1"],
          ["Surrogate — Other Bank Vintage", if(other_vintages == [], do: "No other account", else: "Minimum #{Enum.min(other_vintages)} months"), if(Enum.all?(other_vintages, &(&1 >= 12)), do: bre_status_pass, else: bre_status_deviation), if(Enum.all?(other_vintages, &(&1 >= 12)), do: "None", else: "Every other clubbed account requires at least 12 months' vintage."), "CP-034 — Credit Policy Section 8.1"],
          ["Surrogate — Bank Account Count", "#{total_accounts_surr} account(s)", if(total_accounts_surr in 1..3, do: bre_status_pass, else: if(total_accounts_surr == 0, do: bre_status_missing, else: bre_status_deviation)), if(total_accounts_surr in 1..3, do: "None", else: "Banking surrogate permits at most three clubbed accounts."), "CP-034 — Credit Policy Section 8.1"],
          ["Surrogate — Monthly Activity", "Minimum #{minimum_monthly_credits} credits / #{minimum_monthly_debits} debits", if(minimum_monthly_credits == 0 or minimum_monthly_debits == 0, do: bre_status_missing, else: if(minimum_monthly_credits >= 5 and minimum_monthly_debits >= 3, do: bre_status_pass, else: bre_status_deviation)), if(minimum_monthly_credits >= 5 and minimum_monthly_debits >= 3, do: "None", else: "Each month requires at least five credits and three debits; capture zero/missing counts explicitly."), "CP-034 — Credit Policy Section 8.1"],
          ["Surrogate — Inward Bounces", if(inward_bounces_captured, do: "Maximum #{max_inward_bounces}", else: "Not captured for every account"), if(not inward_bounces_captured, do: bre_status_missing, else: if(max_inward_bounces <= 4, do: bre_status_pass, else: bre_status_deviation)), if(inward_bounces_captured and max_inward_bounces <= 4, do: "None", else: "Capture and enforce maximum four inward cheque bounces in the last 12 months per account."), "CP-034 — Credit Policy Section 8.1"],
          ["Surrogate — Outward Bounces", if(outward_bounces_captured, do: "Maximum #{max_outward_bounces}", else: "Not captured for every account"), if(not outward_bounces_captured, do: bre_status_missing, else: if(max_outward_bounces <= 4, do: bre_status_pass, else: bre_status_deviation)), if(outward_bounces_captured and max_outward_bounces <= 4, do: "None", else: "Capture and enforce maximum four outward cheque bounces in the last 12 months per account."), "CP-034 — Credit Policy Section 8.1"],
          ["Surrogate — CC/OD Exclusion", if(Enum.any?(account_metrics, & &1.cc_od?), do: "CC/OD account included", else: "No CC/OD account included"), if(Enum.any?(account_metrics, & &1.cc_od?), do: bre_status_fail, else: bre_status_pass), if(Enum.any?(account_metrics, & &1.cc_od?), do: "Remove CC/OD accounts from this eligibility method.", else: "None"), "CP-034 — Credit Policy Section 8.1"],
          ["Surrogate — Loan Credits Removed", if(loan_credits_removed in [true, "true", "Yes"], do: "Confirmed", else: "Not confirmed"), if(loan_credits_removed in [true, "true", "Yes"], do: bre_status_pass, else: bre_status_fail), if(loan_credits_removed in [true, "true", "Yes"], do: "None", else: "Remove one-time loan-disbursal credits before calculating ABB."), "CP-034 — Credit Policy Section 8.1"],
          ["Surrogate — ABB Floor", format_rupees_display.(total_abb_surr), if(total_abb_surr >= 10_000, do: bre_status_pass, else: bre_status_fail), if(total_abb_surr >= 10_000, do: "None", else: "Minimum ABB is ₹10,000 per month."), "CP-034 — Credit Policy Section 8.1"],
          ["Surrogate — EMI vs ABB", "EMI #{format_rupees_display.(emi_surr)} / ABB #{format_rupees_display.(total_abb_surr)}", if(total_abb_surr > 0 and emi_surr <= 1.5 * total_abb_surr, do: bre_status_pass, else: bre_status_fail), if(total_abb_surr > 0 and emi_surr <= 1.5 * total_abb_surr, do: "None", else: "Eligible EMI cannot exceed 1.5 times ABB."), "CP-034 — Credit Policy Section 8.1"]
        ]
      else
        [["Surrogate — EMI / ABB", "EMI #{format_rupees_display.(emi_surr)} / ABB #{format_rupees_display.(total_abb_surr)}", if(total_abb_surr > 0 and total_abb_surr >= 0.5 * emi_surr, do: bre_status_pass, else: bre_status_fail), if(total_abb_surr > 0 and total_abb_surr >= 0.5 * emi_surr, do: "None", else: "Low-LTV surrogate requires ABB of at least 0.5 times EMI."), "CP-036 — Credit Policy Section 8.2"]]
      end

    sp_banking ++ surr_rows ++ banking_rows
  else
    sp_banking
  end

IO.inspect("SP BANKING DONE - SURROGATE")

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
  Enum.reduce(sp_applicant_list || [], 0, fn sp, acc ->
    business_info_list = Map.get(sp || %{}, :sole_proprietorship_business_info, []) || []
    business_info = List.first(business_info_list) || %{}
    years = Map.get(business_info || %{}, :years_in_business, 0) || 0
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

IO.inspect("SP BUSINESS DONE - 3")

# Cash Salary Check — max ₹20,000 per Credit Policy Section 7.5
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
     do: reference_check.(info, "BANKING - OVERALL", :failed, sp_banking),
     else: reference_check.(info, "BANKING - OVERALL", :passed, sp_banking)

IO.inspect("WORKS -ZZ")

# Checks if any of the loan requirement assessment fails and adds it to checks sections
info =
  if Enum.any?(sp_loan_requirement || [], fn row ->
       summary_row_status.(row) in [bre_status_deviation, bre_status_fail, bre_status_missing]
     end) or length(sp_loan_requirement || []) == 0,
     do: reference_check.(info, "LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :failed, sp_loan_requirement),
     else: reference_check.(info, "LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :passed, sp_loan_requirement)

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
      val = Map.get(loan_requirement_udf, "Product*", "")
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
  udfd = udf.(sp)
  empty_udf_fields = udf_fields_to_check
  |> Enum.filter(fn {udf_key, display_name} ->
    udf_value = Map.get(udfd, udf_key, "")
    udf_value == "" or udf_value == nil
  end)
  |> Enum.map(fn {_, display_name} -> display_name end)

  # Check family info UDF fields for this applicant (only for applicants, not co-applicants)
  empty_family_udf_fields = if applicant_type == "Applicant" do
  family_info = Map.get(sp, :sole_proprietorship_family_info, nil)
  family_info_udfd = if family_info != nil, do: udf.(family_info), else: %{}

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

# 3. Verify KYC and KYB - business KYB remains only for legacy LAP evaluation
requires_business_kyb = captured_product_key == "LAP"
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
    self_attested = self_attested_filled?.(aadhar_doc)
    doc_type != "" and doc_uid != "" and verification_status != "" and self_attested
  else
    false
  end

  # Check PAN document completeness for this applicant
  pan_complete = if pan_doc != nil do
    doc_type = Map.get(pan_doc, :document_type, "")
    doc_uid = Map.get(pan_doc, :document_uid, "")
    verification_status = Map.get(pan_doc, :verification_status, "")
    self_attested = self_attested_filled?.(pan_doc)
    doc_type != "" and doc_uid != "" and verification_status != "" and self_attested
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
    self_attested = self_attested_filled?.(udyam_doc)
    doc_type != "" and doc_uid != "" and verification_status != "" and self_attested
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
  udfd = udf.(sp)
  cpv_report_status = Map.get(udfd, "CPV Report Status*", "") || Map.get(udfd, "CPV Report Status", "")

  business_cpv_status = if length(business_info_list) > 0 do
    business_info = List.first(business_info_list)
    business_udfd = udf.(business_info)
    Map.get(business_udfd, "CPV Report Status*", "") || Map.get(business_udfd, "CPV Report Status", "")
  else
    ""
  end

  cpv_file_exists = cpv_report_status == "Uploaded" or business_cpv_status == "Uploaded"

  # Check verification status for this applicant's documents
  all_docs_verified = if applicant_type == "Applicant" and requires_business_kyb do
    if aadhar_doc != nil and pan_doc != nil and udyam_doc != nil do
      aadhar_verification_status = (Map.get(aadhar_doc, :verification_status, "") || "") |> String.downcase() == "yes"
      aadhar_verified = aadhar_verification_status and self_attested?.(udf.(aadhar_doc))

      pan_verification_status = (Map.get(pan_doc, :verification_status, "") || "") |> String.downcase() == "yes"
      pan_verified = pan_verification_status and self_attested?.(udf.(pan_doc))

      udyam_verification_status = (Map.get(udyam_doc, :verification_status, "") || "") |> String.downcase() == "yes"
      udyam_verified = udyam_verification_status and self_attested?.(udf.(udyam_doc))

      aadhar_verified and pan_verified and udyam_verified
  else
    false
    end
  else
    # Individual HL applicants and co-applicants need personal KYC verification.
    if aadhar_doc != nil and pan_doc != nil do
      aadhar_verification_status = (Map.get(aadhar_doc, :verification_status, "") || "") |> String.downcase() == "yes"
      aadhar_verified = aadhar_verification_status and self_attested?.(udf.(aadhar_doc))

      pan_verification_status = (Map.get(pan_doc, :verification_status, "") || "") |> String.downcase() == "yes"
      pan_verified = pan_verification_status and self_attested?.(udf.(pan_doc))

      aadhar_verified and pan_verified
    else
      false
    end
  end

  # Determine completion status for this applicant
  kyc_complete = aadhar_complete and pan_complete
  kyb_complete = udyam_complete and business_name_filled and cpv_file_exists

  # Business KYB only remains applicable to a legacy LAP applicant.
  applicant_kyc_kyb_complete = if applicant_type == "Applicant" and requires_business_kyb do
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

  # Business KYB fields only remain applicable to a legacy LAP applicant.
  missing_fields = if applicant_type == "Applicant" and requires_business_kyb do
  missing_fields = if udyam_doc == nil do
    missing_fields ++ ["Udyam document not found"]
  else
    if not udyam_complete do
      missing_fields ++ ["Udyam document (type, UID, verification status, self attested)"]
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
  "property_info": {
    "udfd": {
      "Property Address": "<%= @cell.("cam:B59") %>",
      "Address of the property": "<%= @cell.("cam:B59") %>",
      "Property Size (sqft)": "<%= @cell.("cam:B50") %>",
      "Square Feet": "<%= @cell.("cam:B50") %>",
      "Market Value": "<%= @cell.("cam:B58") %>",
      "Distress Value of Construction": "<%= @cell.("cam:B67") %>"
    },
    "property_type": "<%= @cell.("cam:B63") %>",
    "occupancy_type": "<%= @cell.("cam:B65") %>",
    "structure_type": "<%= @cell.("cam:B66") %>",
    "property_age": "<%= @cell.("cam:B64") %>",
    "legal_status": "<%= @cell.("cam:J57") %>",
    "technical_status": "<%= @cell.("cam:J58") %>",
    "cost_of_land": "<%= @cell.("cam:B57") %>",
    "cost_of_construction": "<%= @cell.("cam:B56") %>",
    "distress_value": "<%= @cell.("cam:B62") %>"
  },
  "sole_proprietorships": [
    {
      "udfd": {
        "Occupation**": "<%= @cell.("cam:K11") %>",
        "Lifestyle Category": "<%= @cell.("cam:N43") %>",
        "Immovable Properties**": "<%= @cell.("cam:F41") %>",
        "Movable Assets**": "<%= @cell.("cam:J41") %>",
        "Electronics / Consumer Durables Assets**": "",
        "Liquid Assets**": "<%= @cell.("cam:N41") %>",
        "Locality Type": "<%= @cell.("cam:M23") %>",
        "Type of Structure": "<%= @cell.("cam:L23") %>",
        "Personal & Family Info": "<%= @cell.("cam:B42") %>"
      },
      "name": "<%= @cell.("cam:B11") %>",
      "email": "<%= @cell.("cam:N11") %>",
      "alternate_mobile_number": "",
      "applicant_type": "<%= if @cell.("cam:B11") == "", do: "", else: @cell.("cam:A11") %>",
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
        "address": "<%= @cell.("cam:B24") %>",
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
        "no_earning_members": "2",
        "no_members": "",
        "no_of_dependents": "",
        "period_of_stay": "<%= @cell.("cam:N23") %>",
        "rent_per_month": ""
      },
      "sole_proprietorship_dependent_info": [
        {
          "udfd": {},
          "name": "<%= @cell.("cam:B17") %>",
          "age_in_years": "<%= @cell.("cam:F17") %>",
          "gender": "<%= @cell.("cam:H17") %>",
          "relationship_with_borrower": "<%= @cell.("cam:I17") %>",
          "is_student": "<%= if @cell.("cam:B17") == "", do: "", else: (if @cell.("cam:K17") == "Student", do: "true", else: "false") %>"
        },
        {
          "udfd": {},
          "name": "<%= @cell.("cam:B18") %>",
          "age_in_years": "<%= @cell.("cam:F18") %>",
          "gender": "<%= @cell.("cam:H18") %>",
          "relationship_with_borrower": "<%= @cell.("cam:I18") %>",
          "is_student": "<%= if @cell.("cam:B18") == "", do: "", else: (if @cell.("cam:K18") == "Student", do: "true", else: "false") %>"
        },
        {
          "udfd": {},
          "name": "<%= @cell.("cam:B19") %>",
          "age_in_years": "<%= @cell.("cam:F19") %>",
          "gender": "<%= @cell.("cam:H19") %>",
          "relationship_with_borrower": "<%= @cell.("cam:I19") %>",
          "is_student": "<%= if @cell.("cam:B19") == "", do: "", else: (if @cell.("cam:K19") == "Student", do: "true", else: "false") %>"
        },
        {
          "udfd": {},
          "name": "<%= @cell.("cam:B20") %>",
          "age_in_years": "<%= @cell.("cam:F20") %>",
          "gender": "<%= @cell.("cam:H20") %>",
          "relationship_with_borrower": "<%= @cell.("cam:I20") %>",
          "is_student": "<%= if @cell.("cam:B20") == "", do: "", else: (if @cell.("cam:K20") == "Student", do: "true", else: "false") %>"
        }
      ],
      "sole_proprietorship_financial_info": {
        "udfd": {},
        "sole_proprietorship_itr_and_financials": [
          {
            "udfd": {},
            "finance_type": "<%= @cell.("Sheet2:F3") %>",
            "financial_year": "",
          "sole_proprietorship_assets": [
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:B38") == "" and @cell.("cam:D38") == "" and @cell.("cam:E38") == "" and @cell.("cam:F38") == "", do: "", else: @cell.("cam:A37") %>",
              "name": "<%= if @cell.("cam:B38") == "" and @cell.("cam:D38") == "" and @cell.("cam:E38") == "" and @cell.("cam:F38") == "", do: "", else: @cell.("cam:A38") %>",
              "value_1": "<%= @cell.("cam:B38") %>",
              "field_2": "<%= @cell.("cam:D38") %>",
              "vintage": "<%= @cell.("cam:E38") %>",
              "market_value": "<%= @cell.("cam:F38") %>"
            },
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:B39") == "" and @cell.("cam:D39") == "" and @cell.("cam:E39") == "" and @cell.("cam:F39") == "", do: "", else: @cell.("cam:A37") %>",
              "name": "<%= if @cell.("cam:B39") == "" and @cell.("cam:D39") == "" and @cell.("cam:E39") == "" and @cell.("cam:F39") == "", do: "", else: @cell.("cam:A39") %>",
              "value_1": "<%= @cell.("cam:B39") %>",
              "field_2": "<%= @cell.("cam:D39") %>",
              "vintage": "<%= @cell.("cam:E39") %>",
              "market_value": "<%= @cell.("cam:F39") %>"
            },
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:B40") == "" and @cell.("cam:D40") == "" and @cell.("cam:E40") == "" and @cell.("cam:F40") == "", do: "", else: @cell.("cam:A37") %>",
              "name": "<%= if @cell.("cam:B40") == "" and @cell.("cam:D40") == "" and @cell.("cam:E40") == "" and @cell.("cam:F40") == "", do: "", else: @cell.("cam:A40") %>",
              "value_1": "<%= @cell.("cam:B40") %>",
              "field_2": "<%= @cell.("cam:D40") %>",
              "vintage": "<%= @cell.("cam:E40") %>",
              "market_value": "<%= @cell.("cam:F40") %>"
            },
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:H38") == "" and @cell.("cam:I38") == "" and @cell.("cam:J38") == "", do: "", else: @cell.("cam:G37") %>",
              "name": "<%= if @cell.("cam:H38") == "" and @cell.("cam:I38") == "" and @cell.("cam:J38") == "", do: "", else: @cell.("cam:G38") %>",
              "value_1": "<%= @cell.("cam:H38") %>",
              "field_2": "",
              "vintage": "<%= @cell.("cam:I38") %>",
              "market_value": "<%= @cell.("cam:J38") %>"
            },
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:H39") == "" and @cell.("cam:I39") == "" and @cell.("cam:J39") == "", do: "", else: @cell.("cam:G37") %>",
              "name": "<%= if @cell.("cam:H39") == "" and @cell.("cam:I39") == "" and @cell.("cam:J39") == "", do: "", else: @cell.("cam:G39") %>",
              "value_1": "<%= @cell.("cam:H39") %>",
              "field_2": "",
              "vintage": "<%= @cell.("cam:I39") %>",
              "market_value": "<%= @cell.("cam:J39") %>"
            },
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:H40") == "" and @cell.("cam:I40") == "" and @cell.("cam:J40") == "", do: "", else: @cell.("cam:G37") %>",
              "name": "<%= if @cell.("cam:H40") == "" and @cell.("cam:I40") == "" and @cell.("cam:J40") == "", do: "", else: @cell.("cam:G40") %>",
              "value_1": "<%= @cell.("cam:H40") %>",
              "field_2": "",
              "vintage": "<%= @cell.("cam:I40") %>",
              "market_value": "<%= @cell.("cam:J40") %>"
            },
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:L38") == "", do: "", else: @cell.("cam:K37") %>",
              "name": "<%= if @cell.("cam:L38") == "", do: "", else: @cell.("cam:K38") %>",
              "value_1": "<%= @cell.("cam:L38") %>",
              "field_2": "",
              "vintage": "",
              "market_value": ""
            },
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:L39") == "", do: "", else: @cell.("cam:K37") %>",
              "name": "<%= if @cell.("cam:L39") == "", do: "", else: @cell.("cam:K39") %>",
              "value_1": "<%= @cell.("cam:L39") %>",
              "field_2": "",
              "vintage": "",
              "market_value": ""
            },
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:L40") == "", do: "", else: @cell.("cam:K37") %>",
              "name": "<%= if @cell.("cam:L40") == "", do: "", else: @cell.("cam:K40") %>",
              "value_1": "<%= @cell.("cam:L40") %>",
              "field_2": "",
              "vintage": "",
              "market_value": ""
            },
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:L41") == "", do: "", else: @cell.("cam:K37") %>",
              "name": "<%= if @cell.("cam:L41") == "", do: "", else: @cell.("cam:K41") %>",
              "value_1": "<%= @cell.("cam:L41") %>",
              "field_2": "",
              "vintage": "",
              "market_value": ""
            },
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:N38") == "", do: "", else: @cell.("cam:M37") %>",
              "name": "<%= if @cell.("cam:N38") == "", do: "", else: @cell.("cam:M38") %>",
              "value_1": "",
              "field_2": "",
              "vintage": "",
              "market_value": "<%= @cell.("cam:N38") %>"
            },
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:N39") == "", do: "", else: @cell.("cam:M37") %>",
              "name": "<%= if @cell.("cam:N39") == "", do: "", else: @cell.("cam:M39") %>",
              "value_1": "",
              "field_2": "",
              "vintage": "",
              "market_value": "<%= @cell.("cam:N39") %>"
            },
            {
              "udfd": {},
              "field_1": "<%= if @cell.("cam:N40") == "", do: "", else: @cell.("cam:M37") %>",
              "name": "<%= if @cell.("cam:N40") == "", do: "", else: @cell.("cam:M40") %>",
              "value_1": "",
              "field_2": "",
              "vintage": "",
              "market_value": "<%= @cell.("cam:N40") %>"
            }
          ],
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
                "inventory": "<%= @cell.("Sheet2:J5") %>",
                "total_current_assets": "",
                "trade_receivables": "<%= @cell.("Sheet2:J6") %>"
              },
              "sole_proprietorship_current_liabilities": {
                "udfd": {},
                "trade_payables": "<%= @cell.("Sheet2:J7") %>",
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
            "udfd": {
              "Bank Code": "<%= if @cell.("Sheet2:A56") == "", do: "", else: @cell.("cam:O100") %>"
            },
            "account_holder_name": "<%= @cell.("Sheet2:D56") %>",
            "account_number": "<%= @cell.("Sheet2:B56") %>",
            "account_type": "<%= @cell.("Sheet2:F56") %>",
            "bank_name": "<%= @cell.("Sheet2:A56") %>",
            "account_age": "<%= @cell.("Sheet2:G56") %>",
            "cc_od_limit": "",
            "repayment_account": "",
            "comments_on_banking": "<%= @cell.("Sheet2:B59") %>",
            "sole_proprietorship_banking_analysis": [
              {
                "udfd": {
                  "Average Bank Credit": "<%= @cell.("Sheet2:I56") %>"
                },
                "statement_from": "<%= @cell_date.("Sheet2:J56") %>",
                "statement_to": "<%= @cell_date.("Sheet2:K56") %>",
                "average_bank_balance": "<%= @cell.("Sheet2:H56") %>",
                "last_transaction_date": "<%= @cell_date.("Sheet2:L56") %>",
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
                  "business_credits": "<%= @cell.("Sheet2:I56") %>",
                  "cash_deposits": "",
                  "contra_credits": "",
                  "credit_from_investments": "",
                  "interest_earned": "",
                  "loan_disbursals": ""
                },
                "sole_proprietorship_hygiene_check": {
                  "udfd": {},
                  "no_of_days_limits_overdrawn": "",
                  "no_of_emi_bounces": "<%= @cell.("Sheet2:M56") %>",
                  "no_of_iw_cheque_returns": "<%= @cell.("Sheet2:N56") %>",
                  "no_of_minimum_balance_charges": "",
                  "no_of_ow_cheque_returns": ""
                }
              }
            ]
          },
          {
            "udfd": {},
            "account_holder_name": "<%= @cell.("Sheet2:D57") %>",
            "account_number": "<%= @cell.("Sheet2:B57") %>",
            "account_type": "<%= @cell.("Sheet2:F57") %>",
            "bank_name": "<%= @cell.("Sheet2:A57") %>",
            "account_age": "<%= @cell.("Sheet2:G57") %>",
            "cc_od_limit": "",
            "repayment_account": "",
            "comments_on_banking": "",
            "sole_proprietorship_banking_analysis": [
              {
                "udfd": {},
                "statement_from": "",
                "statement_to": "",
                "average_bank_balance": "<%= @cell.("Sheet2:H57") %>",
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
                  "business_credits": "<%= @cell.("Sheet2:I57") %>",
                  "cash_deposits": "",
                  "contra_credits": "",
                  "credit_from_investments": "",
                  "interest_earned": "",
                  "loan_disbursals": ""
                },
                "sole_proprietorship_hygiene_check": {
                  "udfd": {},
                  "no_of_days_limits_overdrawn": "",
                  "no_of_emi_bounces": "<%= @cell.("Sheet2:M57") %>",
                  "no_of_iw_cheque_returns": "<%= @cell.("Sheet2:N57") %>",
                  "no_of_minimum_balance_charges": "",
                  "no_of_ow_cheque_returns": ""
                }
              }
            ]
          }
        ],
        "sole_proprietorship_other_income_and_expenses": [
          {
            "udfd": {
              "Business Name": "<%= @cell.("Sheet2:F2") %>",
              "Month 1 Revenue": "<%= @cell.("Sheet2:E5") %>",
              "Month 2 Revenue": "<%= @cell.("Sheet2:E6") %>",
              "Month 3 Revenue": "<%= @cell.("Sheet2:E7") %>"
            },
            "average_gross_receipts_per_month": "<%= case @cell.("Sheet2:B32") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>",
            "gross_profit_margin": "",
            "income_document_type": "",
            "income_source": "",
            "net_monthly_income": "<%= case @cell.("Sheet2:G32") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>",
            "net_profit_margin": "<%= case @cell.("Sheet2:H32") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>",
            "description": "",
            "average_gross_profit_per_month": "<%= case @cell.("Sheet2:B32") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>",
            "sole_proprietorship_business_expenses": {
              "udfd": {},
              "expense_description_1": "<%= if @cell.("Sheet2:B116") == "", do: "", else: @cell.("Sheet2:A116") %>",
              "monthly_expense_amount_1": "<%= case @cell.("Sheet2:B116") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>",
              "expense_description_2": "<%= if @cell.("Sheet2:B117") == "", do: "", else: @cell.("Sheet2:A117") %>",
              "monthly_expense_amount_2": "<%= case @cell.("Sheet2:B117") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>",
              "expense_description_3": "<%= if @cell.("Sheet2:B118") == "", do: "", else: @cell.("Sheet2:A118") %>",
              "monthly_expense_amount_3": "<%= case @cell.("Sheet2:B118") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>",
              "expense_description_4": "<%= if @cell.("Sheet2:B119") == "", do: "", else: @cell.("Sheet2:A119") %>",
              "monthly_expense_amount_4": "<%= case @cell.("Sheet2:B119") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>",
              "total_business_expenses": "<%= case @cell.("Sheet2:B124") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>",
              "purchase_or_input_cost_per_month": "",
              "fixed_business_expense_per_month": "",
              "rental_cost_per_month": ""
            },
            "sole_proprietorship_personal_expenses": {
              "udfd": {
                "Life Insurance": "<%= @cell.("Sheet2:M40") %>",
                "Health Insurance": "<%= @cell.("Sheet2:M41") %>",
                "Vehicle Insurance": "<%= @cell.("Sheet2:M42") %>",
                "Chit fund": "<%= @cell.("Sheet2:M43") %>",
                "Electricity": "<%= @cell.("Sheet2:M47") %>",
                "Groceries": "<%= @cell.("Sheet2:M48") %>"
              },
              "house_rent_per_month": "",
              "children_education_per_month": "<%= case @cell.("Sheet2:M44") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>",
              "medical_cost_per_month": "<%= case @cell.("Sheet2:M45") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>",
              "other_personal_expense_per_month": "<%= case @cell.("Sheet2:M49") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>",
              "total_personal_expense": "<%= case @cell.("Sheet2:M50") do v when v in ["-", "—", "NA", "N/A", ""] -> "0"; v -> v end %>"
            }
          }
        ],
        "sole_proprietorship_salary": [
          {
            "udfd": {},
            "net_salary": "<%= @cell.("Sheet2:L26") %>",
            "credited_to_bank": "<%= if @cell.("Sheet2:N26") == "Yes", do: "true", else: "" %>",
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
          "document_type": "<%= if @cell.("cam:B11") == "", do: "", else: @cell.("cam:O10") %>",
          "document_uid": "<%= @cell.("cam:O11") %>",
          "issued_by": "",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        },
        {
          "udfd": {},
          "document_type": "<%= if @cell.("cam:B11") == "", do: "", else: @cell.("cam:P10") %>",
          "document_uid": "<%= @cell.("cam:P11") %>",
          "issued_by": "",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        }
      ],
      "sole_proprietorship_business_info": [
        {
          "udfd": {
            "Locality Type": "<%= @cell.("cam:M25") %>",
            "Type of Structure": "<%= @cell.("cam:L25") %>",
            "Business/Income Info**": "<%= @cell.("Sheet2:B29") %>",
            "Biz vintage proof**": "<%= @cell.("Sheet2:N2") %>",
            "Udhyam Number*": "<%= @cell.("Sheet2:J2") %>",
            "Incorporation Date*": "<%= @cell.("Sheet2:L2") %>",
            "Number of Customers": "<%= @cell.("Sheet2:M6") %>",
            "Number of Suppliers": "<%= @cell.("Sheet2:M7") %>"
          },
          "business_name": "<%= @cell.("Sheet2:F2") %>",
          "nature_of_business": "<%= @cell.("Sheet2:B3") %>",
          "number_of_employees": "<%= @cell.("Sheet2:M5") %>",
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
          "type_of_verification": "<%= if @cell.("Sheet2:A68") == "", do: "", else: @cell.("cam:O112") %>",
          "place_of_verification": "<%= @cell.("Sheet2:J68") %>",
          "name_of_person_contacted": "<%= @cell.("Sheet2:A68") %>",
          "contact_no": "<%= @cell.("Sheet2:C68") %>",
          "address_pincode": "<%= @cell.("Sheet2:F68") %>",
          "relationship_with_borrowers": "<%= @cell.("Sheet2:B68") %>",
          "verified_vintage": "<%= @cell.("Sheet2:E68") %>",
          "verification_status": "<%= @cell.("Sheet2:G68") %>",
          "tpc_reference": "",
          "verification_comments": "<%= @cell.("Sheet2:B71") %>",
          "visit_by": "<%= @cell.("Sheet2:K68") %>",
          "visit_on": "<%= @cell_date.("Sheet2:L68") %>",
          "visit_at": "",
          "verification_by": "",
          "verification_on": ""
        },
        {
          "udfd": {},
          "type_of_verification": "<%= if @cell.("Sheet2:A69") == "", do: "", else: @cell.("cam:O113") %>",
          "place_of_verification": "<%= @cell.("Sheet2:J69") %>",
          "name_of_person_contacted": "<%= @cell.("Sheet2:A69") %>",
          "contact_no": "<%= @cell.("Sheet2:C69") %>",
          "address_pincode": "<%= @cell.("Sheet2:F69") %>",
          "relationship_with_borrowers": "<%= @cell.("Sheet2:B69") %>",
          "verified_vintage": "<%= @cell.("Sheet2:E69") %>",
          "verification_status": "<%= @cell.("Sheet2:G69") %>",
          "tpc_reference": "",
          "verification_comments": "<%= @cell.("Sheet2:B72") %>",
          "visit_by": "<%= @cell.("Sheet2:K69") %>",
          "visit_on": "<%= @cell_date.("Sheet2:L69") %>",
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
              "Balance Tenure": "<%= @cell.("Sheet2:H40") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C40") %>",
              "loan_type": "<%= @cell.("Sheet2:B40") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A40") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G40") %>",
              "loan_status": "<%= @cell.("Sheet2:J40") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E40") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D40") %>",
              "overdue": "<%= @cell.("Sheet2:I40") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:A40") == "" and @cell.("Sheet2:B40") == "" and @cell.("Sheet2:C40") == "", do: "", else: (if @cell.("Sheet2:F40") == "Yes", do: "true", else: "false") %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H41") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C41") %>",
              "loan_type": "<%= @cell.("Sheet2:B41") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A41") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G41") %>",
              "loan_status": "<%= @cell.("Sheet2:J41") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E41") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D41") %>",
              "overdue": "<%= @cell.("Sheet2:I41") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:A41") == "" and @cell.("Sheet2:B41") == "" and @cell.("Sheet2:C41") == "", do: "", else: (if @cell.("Sheet2:F41") == "Yes", do: "true", else: "false") %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H42") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C42") %>",
              "loan_type": "<%= @cell.("Sheet2:B42") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A42") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G42") %>",
              "loan_status": "<%= @cell.("Sheet2:J42") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E42") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D42") %>",
              "overdue": "<%= @cell.("Sheet2:I42") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:A42") == "" and @cell.("Sheet2:B42") == "" and @cell.("Sheet2:C42") == "", do: "", else: (if @cell.("Sheet2:F42") == "Yes", do: "true", else: "false") %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H43") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C43") %>",
              "loan_type": "<%= @cell.("Sheet2:B43") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A43") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G43") %>",
              "loan_status": "<%= @cell.("Sheet2:J43") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E43") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D43") %>",
              "overdue": "<%= @cell.("Sheet2:I43") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:A43") == "" and @cell.("Sheet2:B43") == "" and @cell.("Sheet2:C43") == "", do: "", else: (if @cell.("Sheet2:F43") == "Yes", do: "true", else: "false") %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H44") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C44") %>",
              "loan_type": "<%= @cell.("Sheet2:B44") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A44") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G44") %>",
              "loan_status": "<%= @cell.("Sheet2:J44") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E44") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D44") %>",
              "overdue": "<%= @cell.("Sheet2:I44") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:A44") == "" and @cell.("Sheet2:B44") == "" and @cell.("Sheet2:C44") == "", do: "", else: (if @cell.("Sheet2:F44") == "Yes", do: "true", else: "false") %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H45") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C45") %>",
              "loan_type": "<%= @cell.("Sheet2:B45") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A45") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G45") %>",
              "loan_status": "<%= @cell.("Sheet2:J45") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E45") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D45") %>",
              "overdue": "<%= @cell.("Sheet2:I45") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:A45") == "" and @cell.("Sheet2:B45") == "" and @cell.("Sheet2:C45") == "", do: "", else: (if @cell.("Sheet2:F45") == "Yes", do: "true", else: "false") %>",
              "ownership_type": ""
            },
                        {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H46") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C46") %>",
              "loan_type": "<%= @cell.("Sheet2:B46") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A46") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G46") %>",
              "loan_status": "<%= @cell.("Sheet2:J46") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E46") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D46") %>",
              "overdue": "<%= @cell.("Sheet2:I46") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:A46") == "" and @cell.("Sheet2:B46") == "" and @cell.("Sheet2:C46") == "", do: "", else: (if @cell.("Sheet2:F46") == "Yes", do: "true", else: "false") %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H47") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C47") %>",
              "loan_type": "<%= @cell.("Sheet2:B47") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A47") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G47") %>",
              "loan_status": "<%= @cell.("Sheet2:J47") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E47") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D47") %>",
              "overdue": "<%= @cell.("Sheet2:I47") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:A47") == "" and @cell.("Sheet2:B47") == "" and @cell.("Sheet2:C47") == "", do: "", else: (if @cell.("Sheet2:F47") == "Yes", do: "true", else: "false") %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": "<%= @cell.("Sheet2:H48") %>"
              },
              "loan_amount": "<%= @cell.("Sheet2:C48") %>",
              "loan_type": "<%= @cell.("Sheet2:B48") %>",
              "asset_classification": "",
              "dpd_over_30_in_12m": "",
              "dpd_over_90_in_36m": "",
              "interest_rate": "",
              "last_report_date": "",
              "lender_name": "<%= @cell.("Sheet2:A48") %>",
              "loan_closed_date": "",
              "loan_start_date": "<%= @cell_date.("Sheet2:G48") %>",
              "loan_status": "<%= @cell.("Sheet2:J48") %>",
              "loan_subtype": "",
              "monthly_obligations": "<%= @cell.("Sheet2:E48") %>",
              "outstanding_amount": "<%= @cell.("Sheet2:D48") %>",
              "overdue": "<%= @cell.("Sheet2:I48") %>",
              "obligated_for_foir": "<%= if @cell.("Sheet2:A48") == "" and @cell.("Sheet2:B48") == "" and @cell.("Sheet2:C48") == "", do: "", else: (if @cell.("Sheet2:F48") == "Yes", do: "true", else: "false") %>",
              "ownership_type": ""
            },
            {
              "udfd": {
              "Balance Tenure": ""
              },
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
        "Occupation**": "<%= @cell.("cam:K12") %>",
        "Locality Type": "<%= @cell.("cam:M26") %>",
        "Type of Structure": "<%= @cell.("cam:L26") %>"
      },
      "name": "<%= @cell.("cam:B12") %>",
      "email": "<%= @cell.("cam:N12") %>",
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
        "accomodation_type": "<%= @cell.("cam:K26") %>",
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
          "document_type": "<%= if @cell.("cam:B12") == "", do: "", else: @cell.("cam:O10") %>",
          "document_uid": "<%= @cell.("cam:O12") %>",
          "issued_by": "",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        },
        {
          "udfd": {},
          "document_type": "<%= if @cell.("cam:B12") == "", do: "", else: @cell.("cam:P10") %>",
          "document_uid": "<%= @cell.("cam:P12") %>",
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
              "address": "<%= @cell.("cam:B28") %>",
              "landmark": "",
              "district": "<%= @cell.("cam:H28") %>",
              "city": "",
              "state": "",
              "pincode": "<%= @cell.("cam:I28") %>",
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
        "Locality Type": "<%= @cell.("cam:M29") %>",
        "Type of Structure": "<%= @cell.("cam:L29") %>"
      },
      "name": "<%= @cell.("cam:B13") %>",
      "email": "<%= @cell.("cam:N13") %>",
      "alternate_mobile_number": "",
      "applicant_type": "<%= if @cell.("cam:B13") == "", do: "", else: "Co-Applicant" %>",
      "current_address_is_permanent_address": "<%= if @cell.("cam:C30") == "Same as current address", do: "true", else: "" %>",
      "differently_abled": "",
      "dob": "<%= @cell_date.("cam:F13") %>",
      "educational_qualification": "",
      "gender": "<%= @cell.("cam:H13") %>",
      "marital_status": "<%= @cell.("cam:J13") %>",
      "mobile_number": "<%= @cell.("cam:L13") %>",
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
        "accomodation_type": "<%= @cell.("cam:K29") %>",
        "no_earning_members": "",
        "no_members": "",
        "no_of_dependents": "",
        "period_of_stay": "<%= @cell.("cam:N29") %>",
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
          "document_type": "<%= if @cell.("cam:B13") == "", do: "", else: @cell.("cam:O10") %>",
          "document_uid": "<%= @cell.("cam:O13") %>",
          "issued_by": "",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        },
        {
          "udfd": {},
          "document_type": "<%= if @cell.("cam:B13") == "", do: "", else: @cell.("cam:P10") %>",
          "document_uid": "<%= @cell.("cam:P13") %>",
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
        "Locality Type": "<%= @cell.("cam:M32") %>",
        "Type of Structure": "<%= @cell.("cam:L32") %>"
      },
      "name": "<%= @cell.("cam:B14") %>",
      "email": "<%= @cell.("cam:N14") %>",
      "alternate_mobile_number": "",
      "applicant_type": "<%= if @cell.("cam:B14") == "", do: "", else: "Co-Applicant" %>",
      "current_address_is_permanent_address": "<%= if @cell.("cam:C33") == "Same as current address", do: "true", else: "" %>",
      "differently_abled": "",
      "dob": "<%= @cell_date.("cam:F14") %>",
      "educational_qualification": "",
      "gender": "<%= @cell.("cam:H14") %>",
      "marital_status": "<%= @cell.("cam:J14") %>",
      "mobile_number": "<%= @cell.("cam:L14") %>",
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
        "accomodation_type": "<%= @cell.("cam:K32") %>",
        "no_earning_members": "",
        "no_members": "",
        "no_of_dependents": "",
        "period_of_stay": "<%= @cell.("cam:N32") %>",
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
          "document_type": "<%= if @cell.("cam:B14") == "", do: "", else: @cell.("cam:O10") %>",
          "document_uid": "<%= @cell.("cam:O14") %>",
          "issued_by": "",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        },
        {
          "udfd": {},
          "document_type": "<%= if @cell.("cam:B14") == "", do: "", else: @cell.("cam:P10") %>",
          "document_uid": "<%= @cell.("cam:P14") %>",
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
  check info, "CAM Extraction In Progress", :pending, required: true
end
