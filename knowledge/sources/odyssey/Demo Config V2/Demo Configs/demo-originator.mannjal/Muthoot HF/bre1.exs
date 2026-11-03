
################################ BRE1 — PROPERTY & COLLATERAL ASSESSMENT #################################
# MHFCL Housing Finance (HL / LAP) — Property BRE
# Five logical output tables:
#   TABLE 1 — PRODUCT & LOAN STRUCTURING      : Product / Sub-Product / Loan Amount / Tenure / BT-LTV / Plot Timeline
#   TABLE 2 — PROPERTY ELIGIBILITY & HAZARDS  : Type / Land Use / Access / Flood / Dispute / Encroachment / Identiy Match
#   TABLE 3 — TECHNICAL APPRAISAL             : Legal / Technical Status / Structure / Age / Plan / Tech Deviation / Dual Visit
#   TABLE 4 — VALUATION & LTV                 : Primary & Dual Valuation / Conservative Principle / LTV Grid / LTV Compliance
#   TABLE 5 — DISBURSEMENT & CONSTRUCTION     : Stage-wise / End Use / Milestone / Tranche / Margin / Docs / Plot Timeline
#
# Policy references:
#   • Credit Policy (Feb 2026) — Section 4 (products), Section 7.3 (LTV), Section 8 (surrogates)
#   • Technical Policy (Aug 2024) — Section 4.1 (appraisal), 4.2 (valuation), 4.3 (deviation), 4.4 (disbursement)

################################################################################################

# ── BRE State Constants ──────────────────────────────────────────────────────────────────────
bre_status_missing   = ["badge-warning", "Incomplete"]
bre_status_pass      = ["badge-success", "Pass"]
bre_status_fail      = ["badge-error", "Fail"]
bre_status_deviation = ["badge-warning", "Deviation"]

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy ref. (HL/LAP)"]
summary_title_with_deviation = summary_title ++ ["Deviation Status", "Comments"]
application_attachment_export = :file_download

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


# ── Utility Helpers ──────────────────────────────────────────────────────────────────────────

return_amount = fn x ->
  case x do
    nil -> 0
    %{amount: val} when is_number(val) -> val / 100
    %{amount: val} when is_nil(val) -> 0
    _ -> 0
  end
end

to_number = fn val ->
  case val do
    nil -> 0
    v when is_float(v) -> v
    v when is_integer(v) -> v * 1.0
    v when is_binary(v) ->
      trimmed = String.trim(v)
      case Float.parse(trimmed) do
        {f, _} -> f
        :error ->
          case Integer.parse(trimmed) do
            {i, _} -> i * 1.0
            :error -> 0
          end
      end
    _ -> 0
  end
end

format_rupees = fn value ->
  # Indian number formatting: last 3 digits, then groups of 2 from right
  # e.g. 7500000 → ₹75,00,000 | 300000 → ₹3,00,000 | 10000000 → ₹1,00,00,000
  if is_number(value) and value > 0 do
    str = trunc(value) |> Integer.to_string()
    len = String.length(str)
    if len <= 3 do
      "₹" <> str
    else
      last3   = String.slice(str, len - 3, 3)
      rest    = String.slice(str, 0, len - 3)
      grouped =
        rest
        |> String.reverse()
        |> String.replace(~r/(\d{2})(?=\d)/, "\\1,")
        |> String.reverse()
      "₹" <> grouped <> "," <> last3
    end
  else
    "Not Specified"
  end
end

round_value = fn val, precision ->
  if is_number(val), do: Float.round(val * 1.0, precision), else: val
end

truthy? = fn v -> v in [true, "true", "True", "Yes", "yes", "YES", 1, "1"] end

falsy_or_nil? = fn v -> v in [false, "false", "False", "No", "no", "NO", 0, "0", nil, ""] end

# ── Data Extraction ───────────────────────────────────────────────────────────────────────────

loan_requirement =
  Map.get(info.application || %{}, :loan_requirement, %{}) ||
  Map.get(info.application || %{}, "loan_requirement", %{}) || %{}

sanction_details_raw =
  Map.get(info.application || %{}, :sanction_details, %{}) ||
  Map.get(info.application || %{}, "sanction_details", %{}) || %{}

sanction_details =
  case sanction_details_raw do
    list when is_list(list) -> List.first(list) || %{}
    %{} = rec -> rec
    _ -> %{}
  end

property_info_raw =
  Map.get(info.application || %{}, :property_info, []) ||
  Map.get(info.application || %{}, "property_info", []) || []

property_info =
  case property_info_raw do
    [first | _] -> first || %{}
    %{} = m -> m
    _ -> %{}
  end

property_udfd =
  Map.get(property_info, :udfd, %{}) ||
  Map.get(property_info, "udfd", %{}) || %{}

loan_requirement_udfd =
  Map.get(loan_requirement, :udfd, %{}) ||
  Map.get(loan_requirement, "udfd", %{}) || %{}

property_files =
  case property_info do
    %{} = pi ->
      attachments = Map.get(pi, :attachments) || Map.get(pi, "attachments") || %{}
      if is_map(attachments), do: attachments, else: %{}
    _ -> %{}
  end

loan_requirement_files =
  case loan_requirement do
    %{} = lr ->
      attachments = Map.get(lr, :attachments) || Map.get(lr, "attachments") || %{}
      if is_map(attachments), do: attachments, else: %{}
    _ -> %{}
  end

normalize_zip_file_map = fn m when is_map(m) ->
  Enum.reduce(m, %{}, fn {k, v}, acc ->
    s3_key =
      cond do
        is_binary(k) and k != "" -> k
        is_map(v) -> Map.get(v, "s3_path") || Map.get(v, :s3_path)
        true -> nil
      end

    s3_key =
      cond do
        is_binary(s3_key) and s3_key != "" -> s3_key
        is_binary(k) and k != "" -> k
        true -> nil
      end

    if is_nil(s3_key) do
      acc
    else
      v =
        case v do
          %{} = map ->
            Map.merge(map, %{
              "s3_path" => Map.get(map, "s3_path") || Map.get(map, :s3_path) || s3_key
            })

          _ ->
            %{"s3_path" => s3_key}
        end

      Map.put(acc, s3_key, v)
    end
  end)
end

property_files = normalize_zip_file_map.(property_files)
loan_requirement_files = normalize_zip_file_map.(loan_requirement_files)
disbursement_files = Map.merge(property_files, loan_requirement_files)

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

enrich_row = fn row, devs ->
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

  matched = Enum.find(devs || [], fn dev ->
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
    nil -> row ++ ["—", "—"]
    rec ->
      ds = Map.get(rec, :review_status) || Map.get(rec, "review_status")
      dc = Map.get(rec, :reviewer_comments) || Map.get(rec, "reviewer_comments")
      ds_out = case ds do nil -> "Pending"; "" -> "Pending"; x -> to_string(x) end
      dc_out = case dc do
        nil -> "—"; "" -> "—"
        x -> s = to_string(x); if String.length(s) > 80, do: String.slice(s, 0, 77) <> "...", else: s
      end
      row ++ [ds_out, dc_out]
  end
end

# Reusable CAM action row: open deviations pre-sanction deviation capture form.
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

# ── Post-Sanction Deviation Options (DISBURSEMENT & CONSTRUCTION CONTROL only) ───────────────
deviation_related_to_options_by_type_post_sanction = %{
  "DISBURSEMENT & CONSTRUCTION CONTROL" => [
    "Disbursement Type",
    "End Use Verification",
    "Construction Stage Link",
    "Construction Stage Verification",
    "Next Tranche Control",
    "Borrower Margin Verification",
    "Property Documentation Verification",
    "Plot Plus Construction Timeline"
  ]
}

deviation_type_options_post_sanction = ["DISBURSEMENT & CONSTRUCTION CONTROL"]

deviation_related_to_options_post_sanction =
  Map.get(
    deviation_related_to_options_by_type_post_sanction,
    "DISBURSEMENT & CONSTRUCTION CONTROL",
    []
  )

pre_sanction_deviation_lr_field_names_bre1 = [
  :type,
  :reason,
  :comments,
  :level
]

pre_sanction_deviation_lr_udf_defs_bre1 = [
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

post_sanction_deviation_lr_field_names_bre1 = [
  :type,
  :reason,
  :comments,
  :level
]

post_sanction_deviation_lr_udf_defs_bre1 = [
  %{
    "name" => "type",
    "type" => "options",
    "prompt" => "Select deviation type",
    "options" => deviation_type_options_post_sanction
  },
  %{
    "name" => "reason",
    "type" => "options",
    "prompt" =>
      "Select the disbursement / construction-control BRE check this deviation relates to.",
    "options" => deviation_related_to_options_post_sanction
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


pre_sanction_deviation_raising_ast_bre1 = quote do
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
          unquote(Macro.escape(pre_sanction_deviation_lr_field_names_bre1)),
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

    pre_sanction_deviation_udf_defs = unquote(Macro.escape(pre_sanction_deviation_lr_udf_defs_bre1))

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

post_sanction_deviation_raising_ast_bre1 = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    deviations_raw =
      Map.get(application, :deviations) ||
        Map.get(application, "deviations")

    deviation_related_to_options_by_type =
      unquote(Macro.escape(deviation_related_to_options_by_type_post_sanction))

    default_reason_options =
      unquote(Macro.escape(deviation_related_to_options_post_sanction))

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
          unquote(Macro.escape(post_sanction_deviation_lr_field_names_bre1)),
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
      scoped_udfd = Map.put(existing_udfd, "scope", "post_sanction")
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
        scope == "post_sanction"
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

    post_sanction_deviation_udf_defs = unquote(Macro.escape(post_sanction_deviation_lr_udf_defs_bre1))

    post_sanction_deviation_layout =
      [
        [
          "type",
          "Deviation Type",
          ["options", unquote(Macro.escape(deviation_type_options_post_sanction))]
        ],
        [
          "reason",
          "Deviation Related to",
          ["options", unquote(Macro.escape(deviation_related_to_options_post_sanction))]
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
          title: "Post-Sanction Deviations",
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
                "deviations-post-sanction-" <>
                  to_string(application.id || :new) <>
                  "-" <> Integer.to_string(System.unique_integer([:positive])),
              layout_key: "deviations",
              layout: post_sanction_deviation_layout,
              module_assigns: %{
                application_id: application.id,
                udv: deviation_udv,
                udf: post_sanction_deviation_udf_defs
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id,
                  udv: deviation_udv,
                  udf: post_sanction_deviation_udf_defs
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
                  udf: post_sanction_deviation_udf_defs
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
          "Use New to add one deviations row per post-sanction (disbursement / construction control) deviation. Type is fixed to DISBURSEMENT & CONSTRUCTION CONTROL; pick the relevant BRE row, capture description, and level.",
          [class: "text-xs text-gray-500 pb-2"]
        ],
        table_form
      ]

    [
      [
        "deviations-post-sanction",
        ["text", "Post-Sanction Deviations"],
        [
          "multi",
          content_items
        ]
      ]
    ]
  end
end

loan_requirements_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    loan_requirement =
      Map.get(application, :loan_requirement) ||
        Map.get(application, "loan_requirement")
    loan_requirement_udv = fn changeset ->
          Ecto.Changeset.validate_required(
            changeset,
            [:applied_loan_amount, :applied_loan_tenure, :applied_loan_interest, :affordable_emi, :end_use],
            message: "This field is required!"
          )
            |> then(fn cs ->
              udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
              udf_required_fields = ["Product*", "Loan Amount in Words*", "Processing Fee Percentage*"]

              Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
                case Map.fetch(udfd, field_name) do
                  {:ok, value} when value in [nil, "", []] ->
                    Ecto.Changeset.add_error(acc, :udfd, field_name <> " is required")

                  _ ->
                    acc
                end
              end)
            end)

      end
    records =
      case loan_requirement do
        nil -> []
        record -> [record]
      end

    # Helper function to calculate EMI
    calculate_emi = fn rec ->
      # Extract values for EMI calculation
      loan_amount = Map.get(rec, :applied_loan_amount) || Map.get(rec, "applied_loan_amount")
      interest_rate = Map.get(rec, :applied_loan_interest) || Map.get(rec, "applied_loan_interest")
      tenure = Map.get(rec, :applied_loan_tenure) || Map.get(rec, "applied_loan_tenure")

      # Convert loan_amount to numeric value (handle Money struct)
      principal = case loan_amount do
        %Money{} = money -> money.amount / 100.0  # Convert from paise to rupees
        %{amount: amount} ->
          case Map.get(loan_amount, :currency) do
            :INR -> amount / 100.0
            _ -> amount
          end
        %{"amount" => amount} -> amount / 100.0
        amount when is_number(amount) -> amount
        _ -> nil
      end

      # Convert interest rate to decimal (handle percentage)
      monthly_rate = case interest_rate do
        rate when is_number(rate) -> rate / 12.0 / 100.0  # Convert annual percentage to monthly decimal
        _ -> nil
      end

      # Get tenure as integer (months)
      months = case tenure do
        months_val when is_integer(months_val) -> months_val
        months_val when is_binary(months_val) ->
          case Integer.parse(months_val) do
            {int_val, _} -> int_val
            :error -> nil
          end
        _ -> nil
      end

      # Calculate EMI if all values are present
      case {principal, monthly_rate, months} do
        {p, r, n} when is_number(p) and is_number(r) and is_integer(n) and p > 0 and r > 0 and n > 0 ->
          # EMI formula: (P * r * (1 + r)^n) / ((1 + r)^n - 1)
          one_plus_r_power_n = :math.pow(1 + r, n)
          numerator = p * r * one_plus_r_power_n
          denominator = one_plus_r_power_n - 1
          if denominator > 0 do
            emi_amount = numerator / denominator
            # Convert to Money struct (in paise)
            %Money{amount: trunc(emi_amount * 100), currency: :INR}
          else
            nil
          end
        _ -> nil
      end
    end

    # Process records to populate calculated affordable_emi
    records_with_calculated_emi = Enum.map(records, fn rec ->
      calculated_emi = calculate_emi.(rec)
      case calculated_emi do
        %Money{} = emi ->
          # Populate affordable_emi with calculated value
          rec
          |> Map.put(:affordable_emi, emi)
          |> Map.put("Affordable emi", emi)
        _ -> rec
      end
    end)

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        other -> to_string(other)
      end
    end

    format_percent = fn value ->
      cond do
        is_float(value) -> :erlang.float_to_binary(value * 1.0, [decimals: 2]) <> "%"
        is_integer(value) -> to_string(value) <> "%"
        value in [nil, "", :undefined] -> "-"
        true -> to_string(value)
      end
    end

    format_integer = fn value ->
      case value do
        nil -> "-"
        value when is_integer(value) -> to_string(value)
        value when is_binary(value) -> value
        other -> to_string(other)
      end
    end

    table_form =
      [
        "table_form",
        %{
          title: "Loan Requirements",
          records: records_with_calculated_emi,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Applied Loan Amount",
              render: fn rec -> format_money.(Map.get(rec, :applied_loan_amount) || Map.get(rec, "applied_loan_amount")) end
            },
            %{
              label: "Tenure",
              render: fn rec -> format_integer.(Map.get(rec, :applied_loan_tenure) || Map.get(rec, "applied_loan_tenure")) end
            },
            %{
              label: "Interest Rate",
              render: fn rec -> format_percent.(Map.get(rec, :applied_loan_interest) || Map.get(rec, "applied_loan_interest")) end
            },
            %{
              label: "Affordable EMI",
              render: fn rec ->
                # Display the calculated affordable_emi value that was populated in the record
                format_money.(Map.get(rec, :affordable_emi) || Map.get(rec, "affordable_emi"))
              end
            },
            %{
              label: "End Use",
              render: fn rec -> Map.get(rec, :end_use) || Map.get(rec, "end_use") || "-" end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("loan_requirement")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.LoanRequirementLive.FormComponent,
              inner_id: "loan-requirement-" <> to_string(application.id || :new),
              layout_key: "loan_requirement",
              module_assigns: %{
                application_id: application.id,
                udv: loan_requirement_udv
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id,
                  udv: loan_requirement_udv
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  loan_requirement: rec,
                  udv: loan_requirement_udv
                }
              }
            end
          }
        }
      ]

    content_items =
      [
        ["text", "All fields marked in red with asterisk symbols are mandatory", [class: "text-base text-red-600 font-semibold pb-2"]],
        ["text", "Enter loan requirement details such as loan amount, tenure, interest rate, affordable EMI, and end use.", [class: "text-xs text-gray-500 pb-2"]],
        table_form,
      ]

    [
      [
        "loan_requirement",
        ["text", "Loan Requirement"],
        [
          "multi",
          content_items
        ]
      ]
    ]
  end
end

property_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    property_info =
      case Map.get(application, :property_info) || Map.get(application, "property_info") || [] do
        [first | _] -> first
        _ -> %{}
      end

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    format_bool = fn value ->
      case value do
        true -> "Yes"
        false -> "No"
        _ -> "-"
      end
    end

    # Main Property Info Table
    property_info_records =
      case property_info do
        nil -> []
        record -> [record]
      end

    # property_info_layout =
    #   DashWeb.PropertyInfoLive.Utils.default_layout()
    #   |> Enum.filter(fn [x | _] ->
    #     x in [
    #       "property_type",
    #       "occupancy_type",
    #       "visit_by",
    #       "visit_on",
    #       "property_age",
    #       "property_access",
    #       "structure_type",
    #       "cost_of_land",
    #       "cost_of_construction",
    #       "cost_of_interiors_and_improvements",
    #       "distress_value"
    #     ]
    #   end)
    #   |> Enum.map(fn
    #     ["property_type" = f, _, t] -> [f, "Property type*", t]
    #     ["occupancy_type" = f, _, t] -> [f, "Occupancy Type*", t]
    #     ["visit_by" = f, _, t] -> [f, "Valuation Done By*", t]
    #     ["visit_on" = f, _, t] -> [f, "Valuation Date*", t]
    #     ["property_age" = f, _, t] -> [f, "Property Age (years)*", t]
    #     ["property_access" = f, _, t] -> [f, "Access from Road*", t]
    #     ["structure_type" = f, _, t] -> [f, "Type of Construction*", t]
    #     ["cost_of_land" = f, _, t] -> [f, "Market Value of Land*", t]
    #     ["cost_of_construction" = f, _, t] -> [f, "Market Value of Construction*", t]
    #     ["cost_of_interiors_and_improvements" = f, _, t] -> [f, "Market Value of Additions*", t]
    #     ["distress_value" = f, _, t] -> [f, "Distress Value of Land*", t]
    #     x -> x
    #   end)
    #   |> LayoutUtils.attachments_at_bottom()
    property_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:property_type, :cost_of_land, :visit_on, :distress_value, :verification_status, :structure_type],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Description of the property*", "Property Size (sqft)*", "Address of the property*", "Square Feet*", "Boundaries*", "East Boundary*", "West Boundary*", "North Boundary*", "South Boundary*",
        "List of deposit of title deeds - Document 1*", "List of deposit of title deeds - Document 2*", "List of deposit of title deeds - Document 3*", "List of deposit of title deeds - Document 4*", "List of deposit of title deeds - Document 5*", "List of deposit of title deeds - Document 6*", "List of deposit of title deeds - Document 7*", "List of deposit of title deeds - Document 8*", "List of deposit of title deeds - Document 9*", "List of deposit of title deeds - Document 10*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, field_name <> " is required")
            _ -> acc
          end
        end)
      end)
    end
    property_info_table =
      [
        "table_form",
        %{
          title: "Property Information",
          records: property_info_records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Property Type",
              render: fn rec -> format_text.(Map.get(rec, :property_type) || Map.get(rec, "property_type")) end
            },
            %{
              label: "Occupancy Type",
              render: fn rec -> format_text.(Map.get(rec, :occupancy_type) || Map.get(rec, "occupancy_type")) end
            },
            %{
              label: "Valuation Done By",
              render: fn rec -> format_text.(Map.get(rec, :visit_by) || Map.get(rec, "visit_by")) end
            },
            %{
              label: "Valuation Date",
              render: fn rec ->
                date_value = Map.get(rec, :visit_on) || Map.get(rec, "visit_on")
                case date_value do
                  %Date{} = date -> Date.to_string(date)
                  date_string when is_binary(date_string) -> date_string
                  _ -> "-"
                end
              end
            },
            %{
              label: "Property Age (years)",
              render: fn rec ->
                age_value = Map.get(rec, :property_age) || Map.get(rec, "property_age")
                case age_value do
                  nil -> "-"
                  age -> to_string(age)
                end
              end
            },
            %{
              label: "Access from Road",
              render: fn rec -> format_bool.(Map.get(rec, :property_access) || Map.get(rec, "property_access")) end
            },
            %{
              label: "Type of Construction",
              render: fn rec -> format_text.(Map.get(rec, :structure_type) || Map.get(rec, "structure_type")) end
            },
            %{
              label: "Market Value of Land",
              render: fn rec -> format_money.(Map.get(rec, :cost_of_land) || Map.get(rec, "cost_of_land")) end
            },
            %{
              label: "Market Value of Construction",
              render: fn rec -> format_money.(Map.get(rec, :cost_of_construction) || Map.get(rec, "cost_of_construction")) end
            },
            %{
              label: "Market Value of Additions",
              render: fn rec -> format_money.(Map.get(rec, :cost_of_interiors_and_improvements) || Map.get(rec, "cost_of_interiors_and_improvements")) end
            },
            %{
              label: "Distress Value of Land",
              render: fn rec -> format_money.(Map.get(rec, :distress_value) || Map.get(rec, "distress_value")) end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("property_info")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.PropertyInfoLive.FormComponent,
              inner_id: "property-info-" <> to_string(application.id || :new),
              layout_key: "property_info",
              module_assigns: %{
                application_id: application.id || Map.get(application, "id"),
                udv: property_info_udv
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  udv: property_info_udv
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  property_info: rec,
                  udv: property_info_udv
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
          ["text", "All fields marked in red with asterisk symbols are mandatory", [class: "text-base text-red-600 font-semibold pb-2"]],
          ["text", "Upload legal and technical report and fill all property details on DASH, this will be reflecting in property section on dash.", [class: "text-xs text-gray-500 pb-2"]],
          property_info_table
        ]
      ]

    [
      [
        "property-info",
        ["text", "Property Information"],
        section
      ]
    ]
  end
end

encode_bre1_action = fn name, ast ->
  encoded = ast |> Macro.to_string() |> Base.encode64()

  unless is_binary(encoded) and encoded != "" do
    raise ArgumentError, "#{name} failed to encode — form action would be nil at runtime"
  end

  encoded
end

loan_requirements_encoded = encode_bre1_action.("loan_requirements", loan_requirements_ast)
property_info_encoded = encode_bre1_action.("property_info", property_info_ast)
pre_sanction_deviation_raising_encoded =
  encode_bre1_action.("pre_sanction_deviation_raising", pre_sanction_deviation_raising_ast_bre1)
post_sanction_deviation_raising_encoded =
  encode_bre1_action.("post_sanction_deviation_raising", post_sanction_deviation_raising_ast_bre1)

pre_sanction_deviation_bre_capture_rows = [
  [
    "Record pre-sanction deviations",
    "Open the Action",
    ["badge-info", "Action"],
    ["form", "Raise/Record Deviation", pre_sanction_deviation_raising_encoded],
    "Pre-Sanction Deviation (deviations)"
  ]
]

post_sanction_deviation_bre_capture_rows = [
  [
    "Record post-sanction deviations",
    "Open the Action",
    ["badge-info", "Action"],
    ["form", "Raise/Record Deviation", post_sanction_deviation_raising_encoded],
    "Post-Sanction Deviation (deviations)"
  ]
]

manage_loan_requirement_row = [
  "Manage Loan Requirement",
  "Add/Edit Loan Requirement",
  ["badge-info", "Action"],
  ["form", "Upload", loan_requirements_encoded],
  "Loan Requirement Section"
]

manage_property_row = [
  "Manage Property Details",
  "Add/Edit Property Information",
  ["badge-info", "Action"],
  ["form", "Upload", property_info_encoded],
  "Property Details Section"
]

# ── Product / Sub-Product ────────────────────────────────────────────────────────────────────

product_raw =
  Map.get(sanction_details, :loan_type, nil) ||
  Map.get(sanction_details, "loan_type", nil) ||
  Map.get(loan_requirement, :loan_type, nil) ||
  Map.get(loan_requirement, "loan_type", nil) ||
  Map.get(loan_requirement_udfd, "Product*", nil) ||
  Map.get(loan_requirement_udfd, "Product", nil)

product_key =
  case (product_raw || "") |> to_string() |> String.trim() |> String.upcase() do
    "HL"  -> "HL"
    "LAP" -> "LAP"
    _     -> nil
  end

sub_product_raw =
  Map.get(loan_requirement, :end_use, nil) ||
  Map.get(loan_requirement, "end_use", nil) ||
  Map.get(loan_requirement_udfd, "Sub Product*", nil) ||
  Map.get(loan_requirement_udfd, "Sub Product", nil) ||
  Map.get(loan_requirement, :sub_product, nil) ||
  Map.get(loan_requirement, "sub_product", nil)

sub_product_value =
  case sub_product_raw do
    nil -> nil
    v when is_binary(v) -> String.trim(v)
    v -> to_string(v) |> String.trim()
  end

hl_sub_products = [
  "Builder Purchase property[HL]",
  "Resale Purchase property[HL]",
  "Self-construction property[HL]",
  "Home Improvement Loan[HL]",
  "Home Extension Loan[HL]",
  "Purchase for Plot and Construction[HL]",
  "Home Loan Balance Transfer[HL]"
]

lap_sub_products = [
  "Property Loan[LAP]",
  "Balance Transfer[LAP]",
  " Balance Transfer and Top-Up[LAP]",
  "Balance Transfer and Top-Up[LAP]",
  "Existing Top Up for Internal Customer - HL[LAP]",
  "Existing Top Up for Internal Customer[LAP]",
  "Top Up for Home Loan Balance Transfer Customer[LAP]"
]

bt_sub_products = [
  "Home Loan Balance Transfer[HL]",
  "Balance Transfer[LAP]",
  " Balance Transfer and Top-Up[LAP]",
  "Balance Transfer and Top-Up[LAP]",
  "Top Up for Home Loan Balance Transfer Customer[LAP]"
]

top_up_sub_products = [
  " Balance Transfer and Top-Up[LAP]",
  "Balance Transfer and Top-Up[LAP]",
  "Existing Top Up for Internal Customer - HL[LAP]",
  "Existing Top Up for Internal Customer[LAP]",
  "Top Up for Home Loan Balance Transfer Customer[LAP]"
]

hl_construction_sub_products = [
  "Self-construction property[HL]",
  "Purchase for Plot and Construction[HL]"
]

hl_purchase_sub_products = [
  "Builder Purchase property[HL]",
  "Resale Purchase property[HL]"
]

is_bt_case?           = sub_product_value in bt_sub_products
is_top_up_case?       = sub_product_value in top_up_sub_products
is_construction_case? = sub_product_value in hl_construction_sub_products
is_plot_construction? = sub_product_value == "Purchase for Plot and Construction[HL]"
is_hl_purchase?       = sub_product_value in hl_purchase_sub_products

# sub-product validation result (used across multiple tables)
valid_sub_product? =
  case product_key do
    "HL"  -> sub_product_value in hl_sub_products
    "LAP" -> sub_product_value in lap_sub_products
    _     -> false
  end

# ── Property Fields ──────────────────────────────────────────────────────────────────────────

get_prop = fn atoms ->
  Enum.find_value(atoms, nil, fn f ->
    Map.get(property_info, f, nil) || Map.get(property_info, to_string(f), nil)
  end)
end

property_type          = get_prop.([:property_type, :type_of_property])
nature_of_property     = get_prop.([:nature_of_property])
property_age_raw       = get_prop.([:property_age])
legal_status           = get_prop.([:legal_status])
technical_status       = get_prop.([:technical_status])
occupancy_type         = get_prop.([:occupancy_type])
property_access        = get_prop.([:property_access])
construction_progress  = get_prop.([:construction_progress])

property_age_years = to_number.(property_age_raw)

# ── All UDF Fields ───────────────────────────────────────────────────────────────────────────

get_udf = fn key -> Map.get(property_udfd, key, nil) end

parse_date = fn value ->
  case value do
    %Date{} = date -> date
    %DateTime{} = datetime -> DateTime.to_date(datetime)
    %NaiveDateTime{} = datetime -> NaiveDateTime.to_date(datetime)
    value when is_binary(value) ->
      value
      |> String.trim()
      |> String.slice(0, 10)
      |> Date.from_iso8601()
      |> case do
        {:ok, date} -> date
        _ -> nil
      end
    _ -> nil
  end
end

days_since = fn value ->
  case parse_date.(value) do
    nil -> nil
    date -> Date.diff(Date.utc_today(), date)
  end
end

includes_value? = fn value, expected ->
  values = if is_list(value), do: value, else: [value]
  Enum.any?(values, fn item -> to_string(item || "") == expected end)
end

# Hazard / eligibility flags
is_flood_prone          = get_udf.("Is Flood Prone")
is_disputed             = get_udf.("Is Disputed Property")
is_encroached           = get_udf.("Is Encroached Property")
is_legally_restricted   = get_udf.("Is Legally Restricted Zone")
has_motorable_road      = get_udf.("Has Motorable Road Access")
land_use_type           = get_udf.("Land Use Type")
municipal_approval_available = get_udf.("Municipal Approval Available")
sanctioned_plan_available = get_udf.("Sanctioned Plan Available")

# Identity / matching
site_address_match      = get_udf.("Site Address Matches Legal Docs")
boundary_match_status   = get_udf.("Boundary Match Status")

# Technical appraisal
structural_soundness        = get_udf.("Structural Soundness Status")
approved_plan_status        = get_udf.("Approved Plan Compliance Status")
technical_deviation_severity = get_udf.("Technical Deviation Severity")

# Rule evidence fields, interpreted through the legal and technical policy.
title_search_period_raw       = get_udf.("Title Search Period (Years)")
title_search_period_years     = to_number.(title_search_period_raw)
title_chain_status            = get_udf.("Title Chain Status")
title_search_report_available = get_udf.("Title Search Report Available")
cersai_search_status          = get_udf.("CERSAI Search Status")
existing_charge_type          = get_udf.("Existing Charge Type")
existing_lender_noc_status    = get_udf.("Existing Lender NOC Status")
bt_charge_satisfaction_status = get_udf.("BT Charge Satisfaction Status")
litigation_status             = get_udf.("Litigation / Lis Pendens Status")
legal_owner_count_raw         = get_udf.("Legal Owner Count")
legal_owner_count             = to_number.(legal_owner_count_raw)
all_owners_in_structure       = get_udf.("All Legal Owners in Loan Structure")
residential_use_permitted     = get_udf.("Residential Use Permitted")
conversion_na_status          = get_udf.("Conversion / NA Certificate Status")
na_order_available            =
  case conversion_na_status do
    nil -> nil
    status -> status in ["Available", "Not Required"]
  end
original_title_deed_status    = get_udf.("Original Title Deed Status")
previous_title_deed_status    = get_udf.("Immediate Previous Owner Title Deed Status")

plan_requirement_outcome      = get_udf.("Plan Requirement Outcome")
old_property_evidence_status  = get_udf.("Old Property Alternative Evidence Status")
technical_deviation_types     = get_udf.("Technical Deviation Type")
front_setback_status          = get_udf.("Front Setback Compliance Status")
fsi_status                    = get_udf.("FSI Compliance Status")
additional_floor_present      = get_udf.("Additional Floor Present")
structural_certificate_status = get_udf.("Structural Stability Certificate Status")
deviation_preratification     = get_udf.("Deviation Pre-Ratification Status")
technical_deviation_approved  = deviation_preratification in ["Approved", "Not Required"]

boundary_evidence_verified    = get_udf.("Boundary Evidence Verified")
boundary_indemnity_status     = get_udf.("Boundary Indemnity Status")
identity_match_status         = get_udf.("Name / Identity Match Status")
access_width_raw              = get_udf.("Access Width (ft)")
access_width_ft               = to_number.(access_width_raw)
documented_area_raw           = get_udf.("Documented Area (sqft)")
documented_area_sqft          = to_number.(documented_area_raw)
measured_area_raw             = get_udf.("Measured Area (sqft)")
measured_area_sqft            = to_number.(measured_area_raw)
area_match_status             = get_udf.("Area Match Status")
plot_land_area_raw            = get_udf.("Plot / Land Area (sqft)")
plot_land_area_sqft           = to_number.(plot_land_area_raw)

valuation_1_type              = get_udf.("Valuation 1 Type")
valuation_2_type              = get_udf.("Valuation 2 Type")
valuation_date_1              = get_udf.("Valuation Date 1")
valuation_date_2              = get_udf.("Valuation Date 2")
second_technical_visit_done   = get_udf.("Second Technical Visit Completed")
npa_status                    = get_udf.("NPA Status")
revaluation_required          = get_udf.("Revaluation Required")
volatility_sampling_flag      = get_udf.("Volatility Sampling Flag")
reserve_price_basis           = get_udf.("Reserve Price Basis")
competent_authority_status    = get_udf.("Competent Authority Approval Status")

hazard_proximity_types        = get_udf.("Hazard Proximity Type")
hazard_setback_distance_raw   = get_udf.("Hazard Setback Distance (ft)")
hazard_setback_distance_ft    = to_number.(hazard_setback_distance_raw)
hazard_setback_status          = get_udf.("Hazard Setback Compliance Status")
crz_applicable                = get_udf.("CRZ Applicable")
distance_from_htl_raw         = get_udf.("Distance from HTL (m)")
distance_from_htl_m            = to_number.(distance_from_htl_raw)
crz_classification             = get_udf.("CRZ Classification")
crz_compliance_status          = get_udf.("CRZ Compliance Status")
negative_location_types        = get_udf.("Negative Location Type")
negative_location_approval     = get_udf.("Negative Location Approval Status")
habitation_percentage_raw      = get_udf.("Development / Habitation Percentage")
habitation_percentage          = to_number.(habitation_percentage_raw)
habitation_assessment_basis    = get_udf.("Development / Habitation Assessment Basis")
basic_utilities_available      = get_udf.("Basic Utilities Available")
occupancy_certificate         = get_udf.("Occupancy Certificate Available")
resale_restrictions_present   = get_udf.("Resale Restrictions Present")
seismic_or_landslide_risk     = get_udf.("Landslide or Earthquake Sensitive")
hazardous_industry_proximity  = get_udf.("Hazardous Industry or Waste Proximity")
crime_or_social_unrest        = get_udf.("High Crime or Social Unrest Area")
taxes_and_utilities_current   = get_udf.("Property Taxes and Utilities Current")
stamp_registration_clear      = get_udf.("Stamp Duty and Registration Charges Clear")
valuation_risk_cleared        = get_udf.("Valuation Risk Cleared")

valuation_age_days_1           = days_since.(valuation_date_1)
valuation_age_days_2           = days_since.(valuation_date_2)

# Marketability
marketability_rating    = get_udf.("Marketability Rating")

# Valuation
market_value_1              = to_number.(get_udf.("Market Value 1"))
realizable_value_1          = to_number.(get_udf.("Realizable Value 1"))
transaction_value           = to_number.(get_udf.("Transaction Value"))
second_valuation_required   = get_udf.("Second Valuation Required")
market_value_2              = to_number.(get_udf.("Market Value 2"))
final_valuation_considered  = to_number.(get_udf.("Final Valuation Considered"))

effective_realizable_value =
  cond do
    final_valuation_considered > 0 -> final_valuation_considered
    realizable_value_1 > 0         -> realizable_value_1
    true                            -> 0
  end

# For HL purchase cases, the LTV basis cannot exceed the lower of documented
# transaction value and first-valuer FMV. This is applied before the LTV grid.
effective_realizable_value =
if is_hl_purchase? and transaction_value > 0 and market_value_1 > 0 do
    Enum.min([effective_realizable_value, transaction_value, market_value_1])
  else
    effective_realizable_value
  end

# Disbursement / construction
disbursement_type               = get_udf.("Disbursement Type")
builder_demand_stage            = get_udf.("Builder Demand Stage")
construction_milestone_verified = get_udf.("Construction Milestone Verified")
verified_construction_progress  = get_udf.("Verified Construction Progress")
next_tranche_allowed            = get_udf.("Next Tranche Allowed")
borrower_margin_required_val    = to_number.(get_udf.("Borrower Margin Required"))
borrower_margin_received_val    = to_number.(get_udf.("Borrower Margin Received"))
borrower_margin_verified_flag   = get_udf.("Borrower Margin Verified")
end_use_verified_flag           = get_udf.("End Use Verified")
property_docs_complete          = get_udf.("Property Documents Complete")
legal_docs_verified             = get_udf.("Legal Docs Verified")
technical_docs_verified         = get_udf.("Technical Docs Verified")
pre_disbursement_docs_verified  = get_udf.("Pre-Disbursement Docs Verified")
plot_purchase_date              = get_udf.("Plot Purchase Date")
construction_start_date         = get_udf.("Construction Start Date")
construction_start_deadline     = get_udf.("Construction Start Deadline")

# Loan fields
applied_loan_amount =
  (Map.get(loan_requirement, :applied_loan_amount, nil) ||
   Map.get(loan_requirement, "applied_loan_amount", nil))
  |> return_amount.()

applied_loan_tenure =
  Map.get(loan_requirement, :applied_loan_tenure, 0) ||
  Map.get(loan_requirement, "applied_loan_tenure", 0) || 0

"BRE1 — data extraction complete"

################################################################################################
# TABLE 1 — PRODUCT & LOAN STRUCTURING
# Validates product, sub-product, loan amount bands, tenure, BT-specific LTV,
# and Plot+Construction timeline rules.
################################################################################################

sp_product_structuring = []

# ── 1.1 Product Type ──────────────────────────────────────────────────────────────────────────
sp_product_structuring =
  cond do
    is_nil(product_key) ->
      sp_product_structuring ++ [["Product Type",
        "Not Selected",
        bre_status_missing,
        "Select product (HL or LAP) in Loan Requirement before property assessment can proceed.",
        "Credit Policy Section 4 (Products)"]]

    product_key in ["HL", "LAP"] ->
      sp_product_structuring ++ [["Product Type",
        "#{product_key} — Valid",
        bre_status_pass,
        "None",
        "Credit Policy Section 4 (Products)"]]

    true ->
      sp_product_structuring ++ [["Product Type",
        "#{product_raw} — Not Permitted",
        bre_status_fail,
        "Only HL and LAP are permitted products under MHFCL policy.",
        "Credit Policy Section 4 (Products)"]]
  end

# ── 1.2 Sub-Product ───────────────────────────────────────────────────────────────────────────
sp_product_structuring =
  cond do
    is_nil(product_key) ->
      sp_product_structuring ++ [["Sub-Product",
        "Product not selected",
        bre_status_missing,
        "Select product first, then capture the applicable sub-product.",
        "Credit Policy Section 4 (Products)"]]

    is_nil(sub_product_value) ->
      sub_hint = if product_key == "HL",
        do: "Builder Purchase / Resale / Self-Construction / Improvement / Extension / Plot+Construction / HL BT",
        else: "Property Loan / BT / BT+Top-Up / Internal Top-Up / BT Top-Up Customer"
      sp_product_structuring ++ [["Sub-Product",
        "Not Selected (#{product_key})",
        bre_status_missing,
        "Select sub-product for #{product_key}. Options: #{sub_hint}",
        "Credit Policy Section 4 (Products)"]]

    valid_sub_product? ->
      sp_product_structuring ++ [["Sub-Product",
        sub_product_value,
        bre_status_pass,
        "None",
        "Credit Policy Section 4 (Products)"]]

    true ->
      all_valid = if product_key == "HL", do: hl_sub_products, else: lap_sub_products
      sp_product_structuring ++ [["Sub-Product",
        "#{sub_product_value} — Invalid for #{product_key}",
        bre_status_fail,
        "Sub-product not recognised for #{product_key}. Permitted: #{Enum.join(all_valid, " | ")}",
        "Credit Policy Section 4 (Products)"]]
  end

# ── 1.3 Minimum Loan Amount ───────────────────────────────────────────────────────────────────
{min_amt, max_amt} =
  case {product_key, sub_product_value} do
    {"HL", "Home Improvement Loan[HL]"}            -> {75_000,    7_500_000}
    {"HL", "Self-construction property[HL]"}        -> {200_000,   7_500_000}
    {"HL", "Home Extension Loan[HL]"}               -> {200_000,   7_500_000}
    {"HL", _}                                        -> {300_000,   7_500_000}
    {"LAP", _}                                       -> {300_000,   5_000_000}
    _                                                -> {nil, nil}
  end

sp_product_structuring =
  cond do
    applied_loan_amount <= 0 ->
      sp_product_structuring ++ [["Min Loan Amount",
        "Loan amount not captured",
        bre_status_missing,
        "Capture Applied Loan Amount in Loan Requirement.",
        "Credit Policy Section 4 (Loan Amount)"]]

    is_nil(min_amt) ->
      sp_product_structuring ++ [["Min Loan Amount",
        "Cannot determine — product/sub-product missing",
        bre_status_missing,
        "Select valid product and sub-product to derive minimum loan amount.",
        "Credit Policy Section 4 (Loan Amount)"]]

    applied_loan_amount < min_amt and is_top_up_case? ->
      sp_product_structuring ++ [["Min Loan Amount",
        "#{format_rupees.(applied_loan_amount)} — below #{format_rupees.(min_amt)} minimum (Top-up — Deviation allowed)",
        bre_status_deviation,
        "Below standard minimum for top-up cases. Route via deviation as permitted by policy. (Credit Policy Section 13)",
        "Credit Policy Section 4 / Section 13 (Deviation Matrix)"]]

    applied_loan_amount < min_amt ->
      sp_product_structuring ++ [["Min Loan Amount",
        "#{format_rupees.(applied_loan_amount)} — below #{format_rupees.(min_amt)} minimum",
        bre_status_fail,
        "Loan amount is below the policy minimum of #{format_rupees.(min_amt)} for this sub-product. Cannot proceed without restructuring.",
        "Credit Policy Section 4 (Loan Amount)"]]

    true ->
      sp_product_structuring ++ [["Min Loan Amount",
        "#{format_rupees.(applied_loan_amount)} meets minimum #{format_rupees.(min_amt)}",
        bre_status_pass,
        "None",
        "Credit Policy Section 4 (Loan Amount)"]]
  end

# ── 1.4 Maximum Loan Amount ───────────────────────────────────────────────────────────────────
sp_product_structuring =
  cond do
    applied_loan_amount <= 0 or is_nil(max_amt) ->
      sp_product_structuring

    applied_loan_amount > max_amt ->
      sp_product_structuring ++ [["Max Loan Amount",
        "#{format_rupees.(applied_loan_amount)} — exceeds #{format_rupees.(max_amt)} cap",
        bre_status_fail,
        "Loan amount exceeds policy maximum of #{format_rupees.(max_amt)} for #{product_key}. Reduce loan amount.",
        "Credit Policy Section 4 (Loan Amount)"]]

    true ->
      sp_product_structuring ++ [["Max Loan Amount",
        "#{format_rupees.(applied_loan_amount)} within #{format_rupees.(max_amt)} cap",
        bre_status_pass,
        "None",
        "Credit Policy Section 4 (Loan Amount)"]]
  end

# ── 1.5 Tenure Range ─────────────────────────────────────────────────────────────────────────
{min_tenure, max_tenure} =
  case product_key do
    "HL"  -> {36, 240}
    "LAP" -> {36, 180}
    _     -> {nil, nil}
  end

sp_product_structuring =
  cond do
    is_nil(applied_loan_tenure) or applied_loan_tenure == 0 ->
      sp_product_structuring ++ [["Tenure Range",
        "Not captured",
        bre_status_missing,
        "Capture tenure in months in Loan Requirement (HL: 36–240 months; LAP: 36–180 months).",
        "Credit Policy Section 4 (Tenure)"]]

    is_nil(min_tenure) ->
      sp_product_structuring ++ [["Tenure Range",
        "Cannot validate — product not selected",
        bre_status_missing,
        "Select product to validate tenure range.",
        "Credit Policy Section 4 (Tenure)"]]

    applied_loan_tenure >= min_tenure and applied_loan_tenure <= max_tenure ->
      tenure_years = Float.round(applied_loan_tenure / 12, 1)
      sp_product_structuring ++ [["Tenure Range",
        "#{applied_loan_tenure} months (#{tenure_years} years) — within #{min_tenure}–#{max_tenure} month policy range",
        bre_status_pass,
        "None",
        "Credit Policy Section 4 (Tenure)"]]

    true ->
      tenure_years = Float.round(applied_loan_tenure / 12, 1)
      sp_product_structuring ++ [["Tenure Range",
        "#{applied_loan_tenure} months (#{tenure_years} years) — outside #{min_tenure}–#{max_tenure} month policy range",
        bre_status_deviation,
        "Tenure must be between #{min_tenure} and #{max_tenure} months for #{product_key}. Restructure to comply or raise deviation.",
        "Credit Policy Section 4 (Tenure)"]]
  end

# ── 1.6 Balance Transfer LTV (BT sub-products only) ──────────────────────────────────────────
# For BT cases, LTV is capped conservatively — typically ≤ outstanding of existing loan
sp_product_structuring =
  if is_bt_case? do
    outstanding_bt = to_number.(Map.get(loan_requirement_udfd, "Existing Outstanding Amount", nil))
    cond do
      applied_loan_amount <= 0 ->
        sp_product_structuring ++ [["Balance Transfer LTV",
          "Loan amount not captured",
          bre_status_missing,
          "Capture loan amount to validate BT LTV.",
          "Credit Policy Section 4 (BT) / Section 7.3 (LTV)"]]

      effective_realizable_value <= 0 ->
        sp_product_structuring ++ [["Balance Transfer LTV",
          "Collateral value not captured — BT LTV cannot be assessed",
          bre_status_missing,
          "Capture property realizable value to assess BT LTV compliance.",
          "Credit Policy Section 7.3 (LTV)"]]

      true ->
        bt_ltv = (applied_loan_amount / effective_realizable_value) * 100
        bt_ltv_cap = if product_key == "HL", do: 80, else: 60
        if bt_ltv <= bt_ltv_cap do
          sp_product_structuring ++ [["Balance Transfer LTV",
            "BT LTV #{round_value.(bt_ltv, 2)}% within #{bt_ltv_cap}% allowed profile limit",
            bre_status_pass,
            "None",
            "Credit Policy Section 7.3 (LTV)"]]
        else
          sp_product_structuring ++ [["Balance Transfer LTV",
            "BT LTV #{round_value.(bt_ltv, 2)}% exceeds #{bt_ltv_cap}% allowed limit",
            bre_status_deviation,
            "BT loan amount exceeds allowable LTV on collateral. Reduce loan to ≤ #{format_rupees.(effective_realizable_value * bt_ltv_cap / 100)}. (Credit Policy Section 7.3)",
            "Credit Policy Section 7.3 (LTV)"]]
        end
    end
  else
    sp_product_structuring
  end

# ── 1.7 Plot+Construction Completion Timeline Rule ────────────────────────────────────────────
# Technical Policy: construction must begin within 3 years of plot purchase
sp_product_structuring =
  if is_plot_construction? do
    cond do
      is_nil(plot_purchase_date) and is_nil(construction_start_deadline) ->
        sp_product_structuring ++ [["Plot+Construction Timeline Rule",
          "Plot purchase date and construction start deadline not captured",
          bre_status_missing,
          "Capture Plot Purchase Date and Construction Start Deadline in Property UDF. Construction must begin within 3 years of plot purchase.",
          "Technical Policy Section 4.4 (Disbursement)"]]

      not is_nil(construction_start_deadline) ->
        sp_product_structuring ++ [["Plot+Construction Timeline Rule",
          "Construction start deadline: #{construction_start_deadline}",
          bre_status_pass,
          "Ensure construction begins within committed timeline. Tranche for construction portion released only after plot purchase and construction commencement verification.",
          "Technical Policy Section 4.4 (Disbursement)"]]

      true ->
        sp_product_structuring ++ [["Plot+Construction Timeline Rule",
          "Construction timeline not fully established",
          bre_status_deviation,
          "Capture Construction Start Deadline. Policy requires construction to begin within 3 years of plot purchase date.",
          "Technical Policy Section 4.4 (Disbursement)"]]
    end
  else
    sp_product_structuring
  end

"BRE1 — Table 1 (Product & Loan Structuring) done"

################################################################################################
# TABLE 2 — PROPERTY ELIGIBILITY & HAZARD FLAGS
# Checks property type acceptability, land use, hazard flags (flood/dispute/encroachment),
# restricted zones, and physical identification / address match.
################################################################################################

sp_property_eligibility = []

# ── 2.1 Property Type ─────────────────────────────────────────────────────────────────────────
acceptable_property_types = [
  "Residential Apartment", "Independent House / Bungalow", "Row House / Duplex",
  "Residential Plot", "Residential Plot with Construction",
  "Residential-cum-Commercial", "Builder Floor", "Commercial Property"
]

restricted_property_types = [
  "Agricultural Land", "Industrial Property", "Heritage Property",
  "Government Leasehold", "Tenanted Property"
]

sp_property_eligibility =
  cond do
    is_nil(property_type) or property_type in ["", nil] ->
      sp_property_eligibility ++ [["Property Type",
        "Not Captured",
        bre_status_missing,
        "Capture property type in Property Info (e.g. Residential Apartment / Independent House / Plot).",
        "Technical Policy Section 4.1 (Property Appraisal)"]]

    property_type in restricted_property_types ->
      sp_property_eligibility ++ [["Property Type",
        "#{property_type} — Restricted / Non-Permissible",
        bre_status_fail,
        "'#{property_type}' is in the restricted category and cannot be accepted as collateral under MHFCL policy. (Technical Policy Section 4.1)",
        "Technical Policy Section 4.1"]]

    property_type in acceptable_property_types ->
      sp_property_eligibility ++ [["Property Type",
        "#{property_type} — Acceptable",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.1 (Property Appraisal)"]]

    true ->
      sp_property_eligibility ++ [["Property Type",
        "#{property_type} — Requires Technical Review",
        bre_status_deviation,
        "Property type '#{property_type}' requires Technical Officer review for acceptability. Obtain TPC / technical approval. (Technical Policy Section 4.1)",
        "Technical Policy Section 4.1"]]
  end

# ── 2.2 Residential Property — LAP restriction ────────────────────────────────────────────────
lap_acceptable_types = [
  "Residential Apartment", "Independent House / Bungalow",
  "Row House / Duplex", "Residential-cum-Commercial", "Builder Floor"
]

sp_property_eligibility =
  if product_key == "LAP" and not is_nil(property_type) do
    if property_type in lap_acceptable_types do
      sp_property_eligibility ++ [["Residential Property Only",
        "#{property_type} — Eligible for LAP",
        bre_status_pass,
        "None",
        "Credit Policy Section 4 (LAP Product)"]]
    else
      sp_property_eligibility ++ [["Residential Property Only",
        "#{property_type} — Non-Residential: Check Required for LAP",
        bre_status_deviation,
        "LAP primarily accepts residential / residential-cum-commercial properties. '#{property_type}' requires credit head approval. (Credit Policy Section 4)",
        "Credit Policy Section 4 (LAP Product)"]]
    end
  else
    sp_property_eligibility
  end

# ── 2.3 Land Use Approval ─────────────────────────────────────────────────────────────────────
sp_property_eligibility =
  cond do
    is_nil(land_use_type) and is_nil(na_order_available) and is_nil(municipal_approval_available) ->
      sp_property_eligibility ++ [["Land Use Approval",
        "Land use approvals not captured",
        bre_status_missing,
        "Capture Land Use Type, NA Order availability and Municipal Approval status in Property UDF. Critical for plot and construction cases.",
        "Technical Policy Section 4.1 (Property Appraisal)"]]

    truthy?.(na_order_available) or truthy?.(municipal_approval_available) ->
      sp_property_eligibility ++ [["Land Use Approval",
        "Land use approval confirmed — NA Order / Municipal Approval available",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.1 (Property Appraisal)"]]

    land_use_type in ["Residential", "Residential-cum-Commercial"] ->
      sp_property_eligibility ++ [["Land Use Approval",
        "Land Use Type: #{land_use_type} — Residential permitted use",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.1 (Property Appraisal)"]]

    true ->
      sp_property_eligibility ++ [["Land Use Approval",
        "Land use approvals insufficient or not confirmed",
        bre_status_deviation,
        "Capture NA Order / Municipal Approval / Conversion Proof before proceeding. Non-residential land use requires additional documentation. (Technical Policy Section 4.1)",
        "Technical Policy Section 4.1"]]
  end

# ── 2.4 Negative Property Check (CP-039 consolidated risk families) ──────────────────────────
negative_location_list =
  case negative_location_types do
    list when is_list(list) -> list
    nil -> []
    value -> [value]
  end

negative_property_inputs = [
  is_flood_prone, is_disputed, is_encroached, is_legally_restricted,
  structural_soundness, basic_utilities_available, occupancy_certificate,
  resale_restrictions_present, seismic_or_landslide_risk, hazardous_industry_proximity,
  crime_or_social_unrest, taxes_and_utilities_current, stamp_registration_clear,
  valuation_risk_cleared, marketability_rating, crz_compliance_status,
  negative_location_types
]

all_flags_nil = Enum.all?(negative_property_inputs, &is_nil/1)

negative_property_reasons =
  [
    if(truthy?.(is_flood_prone), do: "flood-prone", else: nil),
    if(truthy?.(is_disputed), do: "litigation/disputed ownership", else: nil),
    if(truthy?.(is_encroached), do: "encroachment", else: nil),
    if(truthy?.(is_legally_restricted), do: "legal/regulatory restriction", else: nil),
    if(structural_soundness in ["Unsafe", "Major Defect"], do: "structurally unsafe", else: nil),
    if(basic_utilities_available in [false, "false", "No", 0], do: "basic infrastructure unavailable", else: nil),
    if(occupancy_certificate in [false, "false", "No", 0], do: "occupancy certificate unavailable", else: nil),
    if(truthy?.(resale_restrictions_present), do: "resale restriction", else: nil),
    if(truthy?.(seismic_or_landslide_risk), do: "landslide/earthquake-sensitive zone", else: nil),
    if(truthy?.(hazardous_industry_proximity), do: "hazardous industry/waste proximity", else: nil),
    if(truthy?.(crime_or_social_unrest), do: "high crime/social unrest", else: nil),
    if(taxes_and_utilities_current in [false, "false", "No", 0], do: "unpaid property tax/utility exposure", else: nil),
    if(stamp_registration_clear in [false, "false", "No", 0], do: "pending stamp duty/registration charges", else: nil),
    if(valuation_risk_cleared in [false, "false", "No", 0], do: "valuation/overvaluation risk unresolved", else: nil),
    if(marketability_rating == "Low", do: "low marketability/liquidity", else: nil),
    if(crz_compliance_status == "Breach", do: "CRZ/ecological compliance breach", else: nil)
  ] ++ Enum.reject(negative_location_list, &(&1 in [nil, "", "None"]))
  |> Enum.reject(&is_nil/1)

sp_property_eligibility =
  cond do
    all_flags_nil ->
      sp_property_eligibility ++ [["Negative Property Check",
        "Negative property risk flags not captured",
        bre_status_missing,
        "Capture the CP-039 legal, structural, infrastructure, marketability, environmental/social and financial/tax risk fields.",
        "CP-039 — Credit Policy Section 10 (Negative Properties)"]]

    negative_property_reasons != [] ->
      sp_property_eligibility ++ [["Negative Property Check",
        "Adverse risks detected: #{Enum.join(negative_property_reasons, ", ")}",
        bre_status_fail,
        "Resolve or formally clear every CP-039 negative-property risk before collateral acceptance.",
        "CP-039 — Credit Policy Section 10 (Negative Properties)"]]

    true ->
      sp_property_eligibility ++ [["Negative Property Check",
        "No adverse property risk flags",
        bre_status_pass,
        "None",
        "CP-039 — Credit Policy Section 10 (Negative Properties)"]]
  end

# ── 2.5 Property Access (Motorable Road) ─────────────────────────────────────────────────────
sp_property_eligibility =
  cond do
    is_nil(has_motorable_road) and is_nil(property_access) ->
      sp_property_eligibility ++ [["Property Access",
        "Not Captured",
        bre_status_missing,
        "Capture 'Has Motorable Road Access' in Property UDF and 'property_access' in Property Info.",
        "Technical Policy Section 4.1 (Property Appraisal)"]]

    truthy?.(has_motorable_road) or truthy?.(property_access) ->
      sp_property_eligibility ++ [["Property Access",
        "Motorable road access confirmed",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.1 (Property Appraisal)"]]

    true ->
      sp_property_eligibility ++ [["Property Access",
        "No motorable road access",
        bre_status_fail,
        "Motorable road access is mandatory for property acceptance. Property without road access is in the technical negative list. (Technical Policy Section 4.1)",
        "Technical Policy Section 4.1"]]
  end

# ── 2.6 Property Identification Match (address / boundary) ───────────────────────────────────
all_match_nil = Enum.all?([site_address_match, boundary_match_status], &is_nil/1)

sp_property_eligibility =
  cond do
    all_match_nil ->
      sp_property_eligibility ++ [["Property Identification Match",
        "Address / boundary matching details not captured",
        bre_status_missing,
        "Capture Site Address Matches Legal Docs and Boundary Match Status in Property UDF. Critical for title linkage.",
        "Technical Policy Section 4.1 (Property Appraisal)"]]

    truthy?.(site_address_match) and
    boundary_match_status in ["Match", "Full Match", "Confirmed", "Yes"] ->
      sp_property_eligibility ++ [["Property Identification Match",
        "Address, boundary and location confirmed — matches legal documents",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.1 (Property Appraisal)"]]

    true ->
      mismatch_details = [
        if(!truthy?.(site_address_match), do: "Site address mismatch", else: nil),
        if(boundary_match_status not in ["Match", "Full Match", "Confirmed", "Yes", nil],
           do: "Boundary: #{boundary_match_status}", else: nil),
      ] |> Enum.reject(&is_nil/1) |> Enum.join("; ")
      sp_property_eligibility ++ [["Property Identification Match",
        if(String.length(mismatch_details) > 0, do: mismatch_details, else: "Identity details incomplete"),
        bre_status_deviation,
        "Resolve address or boundary mismatch before technical clearance. Legal title must match physical identification. (Technical Policy Section 4.1)",
        "Technical Policy Section 4.1"]]
  end

# ── 2.7 Boundary consistency ─────────────────────────────────────────────────────────────────
sp_property_eligibility =
  cond do
    is_nil(boundary_match_status) and is_nil(boundary_evidence_verified) ->
      sp_property_eligibility ++ [["Boundary Consistency", "Boundary evidence not captured", bre_status_missing,
        "Compare layout / Naksha / sale deed boundaries and capture Boundary Match Status with supporting evidence.",
        "Rule: Cross-Document Matching — Boundary consistency"]]

    boundary_match_status in ["Mismatch", "mismatch"] and boundary_indemnity_status in ["Received", "Accepted"] ->
      sp_property_eligibility ++ [["Boundary Consistency", "Boundary mismatch covered by executed indemnity", bre_status_deviation,
        "Proceed only conditionally; retain the borrower/seller indemnity and obtain legal acceptance before sanction/disbursement.",
        "Rule: Boundary mismatch may proceed only with indemnity"]]

    boundary_match_status in ["Mismatch", "mismatch"] ->
      sp_property_eligibility ++ [["Boundary Consistency", "Boundary mismatch without accepted indemnity", bre_status_fail,
        "Hard stop until layout, Naksha and sale deed are reconciled or an executed borrower/seller indemnity is accepted by legal.",
        "Rule: Cross-Document Matching — Boundary consistency"]]

    boundary_match_status in ["Match", "Full Match", "Confirmed", "Yes"] and truthy?.(boundary_evidence_verified) ->
      sp_property_eligibility ++ [["Boundary Consistency", "Boundaries match and evidence is verified", bre_status_pass,
        "None", "Rule: Cross-Document Matching — Boundary consistency"]]

    true ->
      sp_property_eligibility ++ [["Boundary Consistency", "Boundary comparison incomplete", bre_status_missing,
        "Complete the boundary comparison and evidence verification before relying on the property identification result.",
        "Rule: Cross-Document Matching — Boundary consistency"]]
  end

# ── 2.8 Access-width adequacy ────────────────────────────────────────────────────────────────
sp_property_eligibility =
  cond do
    is_nil(access_width_raw) or access_width_ft <= 0 ->
      sp_property_eligibility ++ [["Access Width Adequacy", "Access width not captured", bre_status_missing,
        "Capture measured motorable access width in feet. The rule uses an 8 ft escalation threshold.",
        "Rule: Cross-Document Matching — Access-width adequacy"]]

    access_width_ft < 8 ->
      sp_property_eligibility ++ [["Access Width Adequacy", "Access width #{access_width_ft} ft — below 8 ft threshold", bre_status_deviation,
        "Escalate to technical/credit review and record the access-risk rationale before proceeding.",
        "Rule: Cross-Document Matching — Access-width adequacy"]]

    true ->
      sp_property_eligibility ++ [["Access Width Adequacy", "Access width #{access_width_ft} ft — adequate", bre_status_pass,
        "None", "Rule: Cross-Document Matching — Access-width adequacy"]]
  end

# ── 2.9 Name / identity consistency ──────────────────────────────────────────────────────────
sp_property_eligibility =
  cond do
    is_nil(identity_match_status) ->
      sp_property_eligibility ++ [["Name / Identity Consistency", "Identity match status not captured", bre_status_missing,
        "Compare applicant/owner names across KYC, title, sale deed and technical documents.",
        "Rule: Cross-Document Matching — Name/identity consistency"]]

    identity_match_status in ["Match"] ->
      sp_property_eligibility ++ [["Name / Identity Consistency", "Names match across records", bre_status_pass,
        "None", "Rule: Cross-Document Matching — Name/identity consistency"]]

    true ->
      sp_property_eligibility ++ [["Name / Identity Consistency", "Identity status: #{identity_match_status}", bre_status_deviation,
        "Escalate for human identity review; no automatic pass is permitted without a documented explanation.",
        "Rule: Cross-Document Matching — Name/identity consistency"]]
  end

# ── 2.10 Extent / area consistency (open policy tolerance) ─────────────────────────────────
sp_property_eligibility =
  cond do
    is_nil(documented_area_raw) or is_nil(measured_area_raw) or documented_area_sqft <= 0 or measured_area_sqft <= 0 ->
      sp_property_eligibility ++ [["Extent / Area Consistency", "Documented and measured area are not both captured", bre_status_missing,
        "Capture both areas. The source policies define no tolerance percentage, so this rule remains non-automatable until a tolerance is approved.",
        "Rule: Cross-Document Matching — Extent/area consistency (open tolerance gap)"]]

    is_nil(area_match_status) ->
      sp_property_eligibility ++ [["Extent / Area Consistency", "Area comparison status not captured", bre_status_missing,
        "Record the legal-versus-measured comparison; do not infer a pass because no tolerance percentage is defined.",
        "Rule: Cross-Document Matching — Extent/area consistency (open tolerance gap)"]]

    area_match_status == "Match" ->
      sp_property_eligibility ++ [["Extent / Area Consistency", "Areas marked as matching", bre_status_deviation,
        "Human review remains required because the policy set does not define an acceptable variance percentage.",
        "Rule: Cross-Document Matching — Extent/area consistency (open tolerance gap)"]]

    true ->
      sp_property_eligibility ++ [["Extent / Area Consistency", "Area status: #{area_match_status}", bre_status_deviation,
        "Resolve the variance or obtain an approved tolerance decision; this check cannot auto-pass on an undefined threshold.",
        "Rule: Cross-Document Matching — Extent/area consistency (open tolerance gap)"]]
  end

# ── 2.11 Hazard-proximity setback ────────────────────────────────────────────────────────────
sp_property_eligibility =
  cond do
    is_nil(hazard_proximity_types) and is_nil(hazard_setback_status) ->
      sp_property_eligibility ++ [["Hazard-Proximity Setback", "Hazard proximity assessment not captured", bre_status_missing,
        "Capture nearby waterbody/river/canal/railway/HT line, measured setback and compliance status.",
        "Rule: Physical Asset & Location Risk — Hazard-proximity setback"]]

    hazard_setback_status == "Breach" ->
      sp_property_eligibility ++ [["Hazard-Proximity Setback", "Setback breach identified", bre_status_deviation,
        "Escalate to technical/legal review with the measured distance and applicable local setback rule.",
        "Rule: Physical Asset & Location Risk — Hazard-proximity setback"]]

    hazard_setback_status in ["Compliant", "Not Applicable"] ->
      sp_property_eligibility ++ [["Hazard-Proximity Setback", "Hazard setback compliant / not applicable", bre_status_pass,
        "None", "Rule: Physical Asset & Location Risk — Hazard-proximity setback"]]

    true ->
      sp_property_eligibility ++ [["Hazard-Proximity Setback", "Hazard setback status not verified", bre_status_missing,
        "Complete the setback measurement and compliance review before technical clearance.",
        "Rule: Physical Asset & Location Risk — Hazard-proximity setback"]]
  end

# ── 2.12 CRZ proximity ──────────────────────────────────────────────────────────────────────
sp_property_eligibility =
  cond do
    is_nil(crz_applicable) ->
      sp_property_eligibility ++ [["CRZ Proximity", "CRZ applicability not captured", bre_status_missing,
        "Confirm whether the property is within the coastal regulation screening area and capture HTL distance/classification.",
        "Rule: Physical Asset & Location Risk — CRZ proximity"]]

    not truthy?.(crz_applicable) ->
      sp_property_eligibility ++ [["CRZ Proximity", "CRZ not applicable", bre_status_pass,
        "None", "Rule: Physical Asset & Location Risk — CRZ proximity"]]

    crz_compliance_status == "Compliant" and distance_from_htl_m > 500 ->
      sp_property_eligibility ++ [["CRZ Proximity", "CRZ review compliant at #{distance_from_htl_m} m from HTL", bre_status_pass,
        "None", "Rule: Physical Asset & Location Risk — CRZ proximity"]]

    true ->
      sp_property_eligibility ++ [["CRZ Proximity", "CRZ proximity / compliance requires escalation", bre_status_deviation,
        "Properties within the 400–500 m screening band or with unresolved CRZ classification require legal/technical escalation.",
        "Rule: Physical Asset & Location Risk — CRZ proximity"]]
  end

# ── 2.13 Negative-location classification ────────────────────────────────────────────────────
sp_property_eligibility =
  cond do
    is_nil(negative_location_types) ->
      sp_property_eligibility ++ [["Negative-Location Classification", "Negative-location assessment not captured", bre_status_missing,
        "Screen demolition list, road widening, religious-place adjacency, community-dominant and other negative locations.",
        "Rule: Physical Asset & Location Risk — Negative-location classification"]]

    includes_value?.(negative_location_types, "None") and negative_location_approval in [nil, "Not Required"] ->
      sp_property_eligibility ++ [["Negative-Location Classification", "No negative-location flag recorded", bre_status_pass,
        "None", "Rule: Physical Asset & Location Risk — Negative-location classification"]]

    negative_location_approval == "Approved" ->
      sp_property_eligibility ++ [["Negative-Location Classification", "Negative-location flag approved by authority", bre_status_deviation,
        "Retain the approval and monitor marketability; approval is an escalation outcome, not a clean automatic pass.",
        "Rule: Physical Asset & Location Risk — Negative-location classification"]]

    true ->
      sp_property_eligibility ++ [["Negative-Location Classification", "Negative-location risk identified: #{inspect(negative_location_types)}", bre_status_deviation,
        "Escalate for credit/legal review and capture the authority decision before proceeding.",
        "Rule: Physical Asset & Location Risk — Negative-location classification"]]
  end

# ── 2.14 Habitation-density threshold ────────────────────────────────────────────────────────
sp_property_eligibility =
  cond do
    is_nil(habitation_percentage_raw) or habitation_percentage <= 0 ->
      sp_property_eligibility ++ [["Habitation-Density Threshold", "Development / habitation percentage not captured", bre_status_missing,
        "Capture the assessment basis and the surrounding development percentage.",
        "Rule: Physical Asset & Location Risk — Habitation-density threshold"]]

    habitation_percentage < 30 ->
      sp_property_eligibility ++ [["Habitation-Density Threshold", "Development / habitation level #{habitation_percentage}% requires escalation", bre_status_deviation,
        "The rule flags the 15–30% band; conservatively escalate values below 30% until the approved policy threshold is confirmed.",
        "Rule: Physical Asset & Location Risk — Habitation-density threshold"]]

    true ->
      sp_property_eligibility ++ [["Habitation-Density Threshold", "Development / habitation level #{habitation_percentage}%", bre_status_pass,
        "None", "Rule: Physical Asset & Location Risk — Habitation-density threshold"]]
  end

"BRE1 — Table 2 (Property Eligibility & Hazards) done"

################################################################################################
# TABLE 3 — TECHNICAL APPRAISAL
# Legal clearance, technical status, structural soundness, property age,
# plan compliance, technical deviation classification, dual technical visit.
################################################################################################

sp_technical_appraisal = []

# ── 3.1 Legal Clearance ───────────────────────────────────────────────────────────────────────
sp_technical_appraisal =
  cond do
    is_nil(legal_status) or legal_status in ["", nil] ->
      sp_technical_appraisal ++ [["Legal Clearance",
        "Legal status not captured",
        bre_status_missing,
        "Legal title search report and legal officer opinion must be captured before sanction.",
        "Technical Policy Section 4.1 (Legal Appraisal)"]]

    String.downcase(to_string(legal_status)) in ["clear", "clear and marketable", "marketable", "approved"] ->
      sp_technical_appraisal ++ [["Legal Clearance",
        "#{legal_status} — Clear & Marketable Title",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.1 (Legal Appraisal)"]]

    String.downcase(to_string(legal_status)) in ["pending", "under review", "under legal scrutiny", "in progress"] ->
      sp_technical_appraisal ++ [["Legal Clearance",
        "#{legal_status} — Legal opinion pending",
        bre_status_missing,
        "Legal opinion is not yet finalised. Case cannot proceed to sanction until the legal officer certifies the title is clear.",
        "Technical Policy Section 4.1 (Legal Appraisal)"]]

    String.downcase(to_string(legal_status)) in ["conditional", "conditionally clear", "conditionally approved"] ->
      sp_technical_appraisal ++ [["Legal Clearance",
        "#{legal_status} — Conditional clearance",
        bre_status_deviation,
        "Legal officer has given conditional clearance. Conditions must be resolved before disbursement. Capture conditions as pre-disbursement conditions in deviation. (Technical Policy Section 4.3)",
        "Technical Policy Section 4.1 / 4.3"]]

    true ->
      sp_technical_appraisal ++ [["Legal Clearance",
        "#{legal_status} — Legal issues present",
        bre_status_fail,
        "Legal status indicates title is not clear or marketable. Cannot proceed. Refer to legal officer and credit head. (Technical Policy Section 4.1)",
        "Technical Policy Section 4.1"]]
  end

# ── 3.2 Technical Approval ────────────────────────────────────────────────────────────────────
sp_technical_appraisal =
  cond do
    is_nil(technical_status) or technical_status in ["", nil] ->
      sp_technical_appraisal ++ [["Technical Approval",
        "Technical status not captured",
        bre_status_missing,
        "Technical appraisal report must be completed by an empanelled valuer / technical officer before sanction.",
        "Technical Policy Section 4.1 (Technical Appraisal)"]]

    String.downcase(to_string(technical_status)) in ["acceptable", "technically acceptable", "satisfactory", "good", "approved"] ->
      sp_technical_appraisal ++ [["Technical Approval",
        "#{technical_status} — Technically Acceptable",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.1 (Technical Appraisal)"]]

    String.downcase(to_string(technical_status)) in ["conditional", "conditionally acceptable", "conditionally approved"] ->
      sp_technical_appraisal ++ [["Technical Approval",
        "#{technical_status} — Conditional acceptance",
        bre_status_deviation,
        "Technical officer has given conditional acceptance. Conditions (repair / structural certificate / plan correction) must be closed before disbursement. (Technical Policy Section 4.3)",
        "Technical Policy Section 4.1 / 4.3"]]

    true ->
      sp_technical_appraisal ++ [["Technical Approval",
        "#{technical_status} — Technical issues present",
        bre_status_fail,
        "Technical status indicates property is not acceptable. Cannot proceed without corrective action and re-inspection. (Technical Policy Section 4.1)",
        "Technical Policy Section 4.1"]]
  end

# ── 3.3 Structural Soundness ──────────────────────────────────────────────────────────────────
sp_technical_appraisal =
  cond do
    is_nil(structural_soundness) ->
      sp_technical_appraisal ++ [["Structural Soundness",
        "Structural safety not established",
        bre_status_missing,
        "Capture Structural Soundness Status in Property UDF (Good / Average / Weak). Required from the technical appraisal report.",
        "Technical Policy Section 4.1 (Technical Appraisal)"]]

    String.downcase(to_string(structural_soundness)) in ["good", "sound", "satisfactory", "excellent"] ->
      sp_technical_appraisal ++ [["Structural Soundness",
        "#{structural_soundness} — Structurally sound",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.1 (Technical Appraisal)"]]

    String.downcase(to_string(structural_soundness)) in ["average", "moderate", "fair"] ->
      sp_technical_appraisal ++ [["Structural Soundness",
        "#{structural_soundness} — Average structural condition",
        bre_status_deviation,
        "Average structural soundness — obtain structural stability certificate from an empanelled engineer before disbursement. Technical safety must be confirmed before approval. (Technical Policy Section 4.3)",
        "Technical Policy Section 4.1 / 4.3"]]

    true ->
      sp_technical_appraisal ++ [["Structural Soundness",
        "#{structural_soundness} — Weak / Poor structure",
        bre_status_fail,
        "Weak / poor structural condition fails technical acceptability. Structural certification and remediation required before the case can proceed. (Technical Policy Section 4.1)",
        "Technical Policy Section 4.1"]]
  end

# ── 3.4 Property Age & Residual Life ─────────────────────────────────────────────────────────
max_age_hl  = 50
max_age_lap = 35

sp_technical_appraisal =
  cond do
    property_age_years <= 0 and is_nil(property_age_raw) ->
      sp_technical_appraisal ++ [["Property Age",
        "Not Captured",
        bre_status_missing,
        "Capture property age (years) in Property Info. Required for technical appraisal and residual life assessment.",
        "Technical Policy Section 4.1 (Property Appraisal)"]]

    product_key == "HL" and property_age_years <= max_age_hl ->
      sp_technical_appraisal ++ [["Property Age",
        "#{trunc(property_age_years)} years — within HL norm (≤ #{max_age_hl} years)",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.1"]]

    product_key == "LAP" and property_age_years <= max_age_lap ->
      sp_technical_appraisal ++ [["Property Age",
        "#{trunc(property_age_years)} years — within LAP norm (≤ #{max_age_lap} years)",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.1"]]

    product_key == "HL" and property_age_years > max_age_hl ->
      sp_technical_appraisal ++ [["Property Age",
        "#{trunc(property_age_years)} years — exceeds HL threshold of #{max_age_hl} years",
        bre_status_deviation,
        "Property age exceeds standard HL threshold. Obtain structural stability certificate from empanelled engineer. L1A technical deviation approval required. (Technical Policy Section 4.3)",
        "Technical Policy Section 4.1 / 4.3"]]

    product_key == "LAP" and property_age_years > max_age_lap ->
      sp_technical_appraisal ++ [["Property Age",
        "#{trunc(property_age_years)} years — exceeds LAP threshold of #{max_age_lap} years",
        bre_status_deviation,
        "Property age exceeds standard LAP threshold. Obtain structural stability certificate. L1A technical deviation required. (Technical Policy Section 4.3)",
        "Technical Policy Section 4.1 / 4.3"]]

    true ->
      sp_technical_appraisal ++ [["Property Age",
        "#{trunc(property_age_years)} years — review required",
        bre_status_missing,
        "Verify property age against product norms. Correct in Property Info.",
        "Technical Policy Section 4.1"]]
  end

# ── 3.5 Plan Compliance ───────────────────────────────────────────────────────────────────────
sp_technical_appraisal =
  cond do
    is_nil(approved_plan_status) ->
      sp_technical_appraisal ++ [["Plan Compliance",
        "Approved plan compliance status not captured",
        bre_status_missing,
        "Capture Approved Plan Compliance Status in Property UDF (Compliant / Minor Deviation / Major Deviation / No Plan).",
        "Technical Policy Section 4.1 (Plan & Approvals)"]]

    String.downcase(to_string(approved_plan_status)) in ["compliant", "fully compliant", "yes", "confirmed"] ->
      sp_technical_appraisal ++ [["Plan Compliance",
        "#{approved_plan_status} — Plan Compliant",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.1 (Plan & Approvals)"]]

    String.downcase(to_string(approved_plan_status)) in ["minor deviation", "minor"] ->
      sp_technical_appraisal ++ [["Plan Compliance",
        "#{approved_plan_status} — Minor plan deviation",
        bre_status_deviation,
        "Minor deviation from approved plan. Obtain architect / engineer certificate confirming the deviation is non-structural and within local regulations. Resolve plan mismatch or take deviation. (Technical Policy Section 4.3)",
        "Technical Policy Section 4.1 / 4.3"]]

    true ->
      sp_technical_appraisal ++ [["Plan Compliance",
        "#{approved_plan_status} — Major deviation / No approved plan",
        bre_status_fail,
        "Major deviation from approved plan or no approved plan available. Property fails technical acceptability. Regularisation or credit head approval required. (Technical Policy Section 4.1 / 4.3)",
        "Technical Policy Section 4.1 / 4.3"]]
  end

# ── 3.6 Technical Deviation Classification ────────────────────────────────────────────────────
sp_technical_appraisal =
  cond do
    is_nil(technical_deviation_severity) ->
      sp_technical_appraisal ++ [["Technical Deviation Classification",
        "Technical deviation severity not captured",
        bre_status_missing,
        "Capture Technical Deviation Severity in Property UDF (None / Low / Medium / High). Required where conditional technical or legal clearance exists. Capture technical deviation approval before proceeding.",
        "Technical Policy Section 4.3 (Technical Deviation Matrix)"]]

    String.downcase(to_string(technical_deviation_severity)) in ["none", "nil", "na", "n/a", "not applicable"] ->
      sp_technical_appraisal ++ [["Technical Deviation Classification",
        "No technical deviation — clean case",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.3 (Technical Deviation Matrix)"]]

    String.downcase(to_string(technical_deviation_severity)) in ["low", "minor"] ->
      if truthy?.(technical_deviation_approved) do
        sp_technical_appraisal ++ [["Technical Deviation Classification",
          "#{technical_deviation_severity} — Deviation approved",
          bre_status_pass,
          "Low / minor technical deviation approved. Ensure conditions are tracked in pre-disbursement checklist.",
          "Technical Policy Section 4.3"]]
      else
        sp_technical_appraisal ++ [["Technical Deviation Classification",
          "#{technical_deviation_severity} — Deviation approval pending",
          bre_status_deviation,
          "Low technical deviation identified but approval not yet captured. Capture technical deviation approval before proceeding. (Technical Policy Section 4.3)",
          "Technical Policy Section 4.3"]]
      end

    true ->
      if truthy?.(technical_deviation_approved) do
        sp_technical_appraisal ++ [["Technical Deviation Classification",
          "#{technical_deviation_severity} — High severity deviation approved",
          bre_status_deviation,
          "High severity technical deviation approved but conditions must be monitored. Escalate to appropriate authority per deviation matrix. (Technical Policy Section 4.3)",
          "Technical Policy Section 4.3"]]
      else
        sp_technical_appraisal ++ [["Technical Deviation Classification",
          "#{technical_deviation_severity} — Deviation approval NOT captured",
          bre_status_fail,
          "High technical deviation severity with no approval. Cannot proceed without explicit technical head / credit head approval as per deviation matrix. (Technical Policy Section 4.3)",
          "Technical Policy Section 4.3"]]
      end
  end

# ── 3.7 Dual Technical Visit ──────────────────────────────────────────────────────────────────
# Technical Policy §4.2 A: loans above ₹20L require two technical visits.
dual_visit_threshold = 2_000_000   # ₹20 lakh

sp_technical_appraisal =
  cond do
    applied_loan_amount <= 0 ->
      sp_technical_appraisal

    applied_loan_amount <= dual_visit_threshold ->
      sp_technical_appraisal ++ [["Dual Technical Visit",
        "Loan ≤ ₹20L — second technical visit not required",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.2 A (Technical Visits)"]]

    applied_loan_amount > dual_visit_threshold and truthy?.(second_technical_visit_done) ->
      sp_technical_appraisal ++ [["Dual Technical Visit",
        "Loan > ₹20L — second technical visit completed",
        bre_status_pass,
        "Two technical visits are recorded. The separate second-valuation control remains unchanged.",
        "Technical Policy Section 4.2 A (Technical Visits)"]]

    applied_loan_amount > dual_visit_threshold ->
      sp_technical_appraisal ++ [["Dual Technical Visit",
        "Loan > ₹20L — second technical visit not confirmed",
        bre_status_missing,
        "Loans above ₹20 lakh require two technical visits. Complete the second visit and record it separately from the second-valuation control.",
        "Technical Policy Section 4.2 A (Technical Visits)"]]

    true ->
      sp_technical_appraisal
  end

# ── 3.8 Title-chain adequacy (13-year flow) ──────────────────────────────────────────────────
sp_technical_appraisal =
  cond do
    is_nil(title_search_period_raw) or is_nil(title_chain_status) or is_nil(title_search_report_available) ->
      sp_technical_appraisal ++ [["Title Chain Adequacy", "13-year title-chain evidence not fully captured", bre_status_missing,
        "Capture the search period, search-from date, chain status and title-search report availability before legal clearance.",
        "Rule: Title & Legal Integrity — Title chain adequacy"]]

    title_search_period_years < 13 or title_chain_status in ["Gap Identified", "Not Available"] ->
      sp_technical_appraisal ++ [["Title Chain Adequacy", "Title search covers #{title_search_period_years} years; chain status #{title_chain_status}", bre_status_fail,
        "Hard stop until a continuous 13-year title flow is evidenced and every gap is resolved.",
        "Rule: Title & Legal Integrity — Title chain adequacy"]]

    title_chain_status == "Complete" and title_search_period_years >= 13 and truthy?.(title_search_report_available) ->
      sp_technical_appraisal ++ [["Title Chain Adequacy", "Continuous #{title_search_period_years}-year title chain evidenced", bre_status_pass,
        "None", "Rule: Title & Legal Integrity — Title chain adequacy"]]

    true ->
      sp_technical_appraisal ++ [["Title Chain Adequacy", "Title-chain review pending", bre_status_missing,
        "Confirm the search period, continuous chain and report availability; do not treat an incomplete record as a pass.",
        "Rule: Title & Legal Integrity — Title chain adequacy"]]
  end

# ── 3.9 CERSAI charge resolution ─────────────────────────────────────────────────────────────
sp_technical_appraisal =
  cond do
    is_nil(cersai_search_status) or is_nil(existing_charge_type) ->
      sp_technical_appraisal ++ [["CERSAI Charge Resolution", "CERSAI / existing-charge evidence not captured", bre_status_missing,
        "Run the CERSAI search and capture whether the charge is none, non-BT or BT, with the applicable NOC/charge-satisfaction evidence.",
        "Rule: Title & Legal Integrity — CERSAI charge resolution"]]

    cersai_search_status == "Not Searched" ->
      sp_technical_appraisal ++ [["CERSAI Charge Resolution", "CERSAI search not completed", bre_status_missing,
        "Complete CERSAI search before legal clearance.", "Rule: Title & Legal Integrity — CERSAI charge resolution"]]

    cersai_search_status == "Clear" and existing_charge_type == "None" ->
      sp_technical_appraisal ++ [["CERSAI Charge Resolution", "CERSAI clear; no existing charge", bre_status_pass,
        "None", "Rule: Title & Legal Integrity — CERSAI charge resolution"]]

    cersai_search_status == "Charge Found" and existing_charge_type == "Non-BT" and existing_lender_noc_status == "Received" ->
      sp_technical_appraisal ++ [["CERSAI Charge Resolution", "Non-BT charge supported by lender NOC", bre_status_deviation,
        "Conditional pass only; retain and validate the existing lender NOC before sanction.",
        "Rule: Title & Legal Integrity — CERSAI charge resolution"]]

    cersai_search_status == "Charge Found" and existing_charge_type == "BT" and bt_charge_satisfaction_status in ["Pending Post-Disbursement", "Satisfied", "Evidence Received"] ->
      sp_technical_appraisal ++ [["CERSAI Charge Resolution", "BT charge has a recorded satisfaction covenant/status", bre_status_deviation,
        "Conditional pass only; track post-disbursement charge satisfaction as a mandatory covenant/PDD item.",
        "Rule: Title & Legal Integrity — CERSAI charge resolution"]]

    true ->
      sp_technical_appraisal ++ [["CERSAI Charge Resolution", "Charge found without valid resolution evidence", bre_status_fail,
        "Hard stop until a valid non-BT lender NOC is received or a BT post-disbursement charge-satisfaction covenant is recorded and accepted.",
        "Rule: Title & Legal Integrity — CERSAI charge resolution"]]
  end

# ── 3.10 Ownership-structure completeness ───────────────────────────────────────────────────
sp_technical_appraisal =
  cond do
    is_nil(legal_owner_count_raw) or is_nil(all_owners_in_structure) ->
      sp_technical_appraisal ++ [["Ownership-Structure Completeness", "Legal-owner structure not fully captured", bre_status_missing,
        "Capture every legal owner in borrower_property_shares and confirm each owner is an applicant/co-applicant in the loan structure.",
        "Rule: Title & Legal Integrity — Ownership-structure completeness"]]

    legal_owner_count <= 0 ->
      sp_technical_appraisal ++ [["Ownership-Structure Completeness", "Legal-owner count is invalid", bre_status_missing,
        "Capture the verified number of legal owners and link each owner to the loan structure.",
        "Rule: Title & Legal Integrity — Ownership-structure completeness"]]

    not truthy?.(all_owners_in_structure) ->
      sp_technical_appraisal ++ [["Ownership-Structure Completeness", "One or more legal owners are outside the loan structure", bre_status_fail,
        "Hard stop until every legal owner is included as applicant/co-applicant and signs the required security documents.",
        "Rule: Title & Legal Integrity — Ownership-structure completeness"]]

    true ->
      sp_technical_appraisal ++ [["Ownership-Structure Completeness", "All #{trunc(legal_owner_count)} legal owners included", bre_status_pass,
        "None", "Rule: Title & Legal Integrity — Ownership-structure completeness"]]
  end

# ── 3.11 Litigation / lis-pendens clearance ──────────────────────────────────────────────────
sp_technical_appraisal =
  cond do
    is_nil(litigation_status) ->
      sp_technical_appraisal ++ [["Litigation Clearance", "Litigation / lis-pendens status not captured", bre_status_missing,
        "Obtain title litigation and lis-pendens search result before legal clearance.",
        "Rule: Title & Legal Integrity — Litigation clearance"]]

    litigation_status in ["Pending", "Not Verified"] ->
      sp_technical_appraisal ++ [["Litigation Clearance", "Title litigation status: #{litigation_status}", if(litigation_status == "Pending", do: bre_status_fail, else: bre_status_missing),
        "Pending title litigation is a hard stop; an unverified result must be completed before proceeding.",
        "Rule: Title & Legal Integrity — Litigation clearance"]]

    litigation_status in ["None", "Cleared"] ->
      sp_technical_appraisal ++ [["Litigation Clearance", "No pending title litigation recorded", bre_status_pass,
        "None", "Rule: Title & Legal Integrity — Litigation clearance"]]

    true ->
      sp_technical_appraisal ++ [["Litigation Clearance", "Unrecognised litigation status", bre_status_missing,
        "Use a controlled litigation status and attach the legal search evidence.",
        "Rule: Title & Legal Integrity — Litigation clearance"]]
  end

# ── 3.12 Zoning conformity ───────────────────────────────────────────────────────────────────
sp_technical_appraisal =
  cond do
    is_nil(land_use_type) or is_nil(residential_use_permitted) ->
      sp_technical_appraisal ++ [["Zoning Conformity", "Land-use / residential-permission evidence incomplete", bre_status_missing,
        "Capture land-use type, residential-use permission and conversion/NA certificate status.",
        "Rule: Statutory & Regulatory Compliance — Zoning conformity"]]

    land_use_type == "Agricultural" and conversion_na_status == "Available" and truthy?.(residential_use_permitted) ->
      sp_technical_appraisal ++ [["Zoning Conformity", "Agricultural land converted and residential use permitted", bre_status_pass,
        "None", "Rule: Statutory & Regulatory Compliance — Zoning conformity"]]

    land_use_type == "Agricultural" ->
      sp_technical_appraisal ++ [["Zoning Conformity", "Agricultural land lacks confirmed conversion/residential permission", bre_status_fail,
        "Hard stop until valid conversion/NA evidence and permitted residential use are confirmed.",
        "Rule: Statutory & Regulatory Compliance — Zoning conformity"]]

    truthy?.(residential_use_permitted) ->
      sp_technical_appraisal ++ [["Zoning Conformity", "Residential use permitted for #{land_use_type}", bre_status_pass,
        "None", "Rule: Statutory & Regulatory Compliance — Zoning conformity"]]

    true ->
      sp_technical_appraisal ++ [["Zoning Conformity", "Residential-use permission not confirmed", bre_status_deviation,
        "Escalate for land-use and municipal approval review before relying on the property as collateral.",
        "Rule: Statutory & Regulatory Compliance — Zoning conformity"]]
  end

# ── 3.13 Sanctioned-plan requirement, age-conditioned ────────────────────────────────────────
sp_technical_appraisal =
  cond do
    is_nil(property_age_raw) ->
      sp_technical_appraisal ++ [["Sanctioned-Plan Requirement", "Property age is required to apply the plan rule", bre_status_missing,
        "Capture property age before deciding whether the sanctioned-plan requirement is mandatory or eligible for old-property relaxation.",
        "Rule: Statutory & Regulatory Compliance — Sanctioned-plan requirement"]]

    property_age_years < 10 and truthy?.(sanctioned_plan_available) and approved_plan_status in ["Compliant", "Fully Compliant", "Confirmed"] ->
      sp_technical_appraisal ++ [["Sanctioned-Plan Requirement", "Plan present and compliant for property under 10 years", bre_status_pass,
        "None", "Rule: Statutory & Regulatory Compliance — Sanctioned-plan requirement"]]

    property_age_years < 10 ->
      sp_technical_appraisal ++ [["Sanctioned-Plan Requirement", "Mandatory sanctioned plan not evidenced for #{trunc(property_age_years)}-year property", bre_status_fail,
        "Hard stop until the sanctioned plan and compliance assessment are captured. The age-conditioned relaxation does not apply below 10 years.",
        "Rule: Statutory & Regulatory Compliance — Sanctioned-plan requirement"]]

    property_age_years >= 10 and plan_requirement_outcome == "Old Property Relaxation" and old_property_evidence_status == "Complete" ->
      sp_technical_appraisal ++ [["Sanctioned-Plan Requirement", "Old-property relaxation supported by alternative evidence", bre_status_deviation,
        "RTM/competent-authority discretion remains required; retain the alternative evidence and approval rationale.",
        "Rule: Statutory & Regulatory Compliance — Sanctioned-plan requirement"]]

    property_age_years >= 10 and truthy?.(sanctioned_plan_available) and approved_plan_status in ["Compliant", "Fully Compliant", "Confirmed"] ->
      sp_technical_appraisal ++ [["Sanctioned-Plan Requirement", "Plan present and compliant", bre_status_pass,
        "None", "Rule: Statutory & Regulatory Compliance — Sanctioned-plan requirement"]]

    property_age_years >= 10 ->
      sp_technical_appraisal ++ [["Sanctioned-Plan Requirement", "Older property requires documented relaxation or alternative evidence", bre_status_deviation,
        "Obtain RTM/competent-authority decision and capture complete alternative evidence before proceeding.",
        "Rule: Statutory & Regulatory Compliance — Sanctioned-plan requirement"]]

    true -> sp_technical_appraisal
  end

# ── 3.14 Deviation, FSI and vertical-addition gates ─────────────────────────────────────────
sp_technical_appraisal =
  cond do
    front_setback_status == "Breach" or includes_value?.(technical_deviation_types, "Front Setback") ->
      sp_technical_appraisal ++ [["Front-Setback Deviation", "Front-setback violation identified", bre_status_fail,
        "Zero-relaxation hard stop. Correct the violation; do not route it as an ordinary technical deviation.",
        "Rule: Statutory & Regulatory Compliance — Deviation from sanctioned plan"]]

    fsi_status == "Breach" or includes_value?.(technical_deviation_types, "FSI") ->
      sp_technical_appraisal ++ [["FSI Compliance", "FSI breach identified", bre_status_fail,
        "Hard stop. FSI breaches are not eligible for relaxation under the configured rule.",
        "Rule: Statutory & Regulatory Compliance — FSI/vertical addition"]]

    truthy?.(additional_floor_present) or includes_value?.(technical_deviation_types, "Additional Floor") ->
      if structural_certificate_status == "Received" do
        sp_technical_appraisal ++ [["Additional Floor / Structural Certification", "Additional floor supported by structural stability certificate", bre_status_deviation,
          "Conditional pass only; retain the certificate and route through the required technical approval.",
          "Rule: Statutory & Regulatory Compliance — FSI/vertical addition"]]
      else
        sp_technical_appraisal ++ [["Additional Floor / Structural Certification", "Additional floor without acceptable structural certificate", bre_status_fail,
          "Hard stop until an acceptable structural stability certificate is received and reviewed.",
          "Rule: Statutory & Regulatory Compliance — FSI/vertical addition"]]
      end

    includes_value?.(technical_deviation_types, "Horizontal") or includes_value?.(technical_deviation_types, "Vertical") ->
      sp_technical_appraisal ++ [["Plan Deviation Escalation", "Horizontal/vertical deviation requires L2 review", bre_status_deviation,
        "Escalate through the deviation matrix; retain the technical report and approval decision.",
        "Rule: Statutory & Regulatory Compliance — Deviation from sanctioned plan"]]

    true -> sp_technical_appraisal
  end

# ── 3.15 Structural-age gating ───────────────────────────────────────────────────────────────
sp_technical_appraisal =
  cond do
    property_age_years <= 0 and is_nil(property_age_raw) ->
      sp_technical_appraisal ++ [["Structural-Age Gating", "Property age not captured", bre_status_missing,
        "Capture property age before applying the >30 / >=50 year structural-certification gates.",
        "Rule: Physical Asset & Location Risk — Structural-age gating"]]

    property_age_years >= 50 and structural_certificate_status == "Received" and deviation_preratification == "Approved" ->
      sp_technical_appraisal ++ [["Structural-Age Gating", "Age #{trunc(property_age_years)} years — overridden with certificate and approval", bre_status_deviation,
        "Retain both the structural certificate and override approval; this is not a routine pass.",
        "Rule: Physical Asset & Location Risk — Structural-age gating"]]

    property_age_years >= 50 ->
      sp_technical_appraisal ++ [["Structural-Age Gating", "Age #{trunc(property_age_years)} years — hard-stop band", bre_status_fail,
        "Hard stop unless an authorised override and acceptable structural certification are both recorded.",
        "Rule: Physical Asset & Location Risk — Structural-age gating"]]

    property_age_years > 30 and structural_certificate_status == "Received" ->
      sp_technical_appraisal ++ [["Structural-Age Gating", "Age #{trunc(property_age_years)} years — certification captured", bre_status_deviation,
        "Mandatory structural certification has been captured; retain it for technical approval.",
        "Rule: Physical Asset & Location Risk — Structural-age gating"]]

    property_age_years > 30 ->
      sp_technical_appraisal ++ [["Structural-Age Gating", "Age #{trunc(property_age_years)} years — certification missing", bre_status_deviation,
        "Obtain mandatory structural certification before proceeding.",
        "Rule: Physical Asset & Location Risk — Structural-age gating"]]

    true -> sp_technical_appraisal
  end

"BRE1 — Table 3 (Technical Appraisal) done"

################################################################################################
# TABLE 4 — VALUATION & LTV
# Primary valuation, conservative principle (lower-of), dual valuation trigger & completion,
# final realizable value, marketability, LAP minimum property value, LTV grid, LTV computation.
################################################################################################

sp_valuation_ltv = []

ltv_band_30L = 3_000_000    # ₹30,00,000
dual_val_threshold = 5_000_000  # ₹50,00,000
surrogate_program = Map.get(loan_requirement_udfd, "Program Type") || Map.get(loan_requirement_udfd, "Surrogate Program")
surrogate_total_exposure = to_number.(Map.get(loan_requirement_udfd, "Total Exposure Including Insurance"))

sp_valuation_ltv =
  if surrogate_program in ["Banking Surrogate", "Low LTV Surrogate", "banking_surrogate", "low_ltv_surrogate"] do
    ltv_cap = if surrogate_program in ["Banking Surrogate", "banking_surrogate"], do: 75, else: 50
    policy_id = if ltv_cap == 75, do: "CP-034", else: "CP-036"
    surrogate_ltv = if effective_realizable_value > 0 and surrogate_total_exposure > 0, do: surrogate_total_exposure / effective_realizable_value * 100, else: nil

    cond do
      product_key != "HL" ->
        sp_valuation_ltv ++ [["Surrogate — HL LTV", "Surrogate selected for non-HL product", bre_status_fail, "These W1 surrogate controls are configured only for HL.", "#{policy_id} — Credit Policy Section 8"]]
      is_nil(surrogate_ltv) ->
        sp_valuation_ltv ++ [["Surrogate — HL LTV", "Total exposure including insurance or valuation basis missing", bre_status_missing, "Capture total exposure including insurance and the final/realizable valuation to calculate surrogate LTV.", "#{policy_id} — Credit Policy Section 8"]]
      surrogate_ltv <= ltv_cap ->
        sp_valuation_ltv ++ [["Surrogate — HL LTV", "#{Float.round(surrogate_ltv, 2)}% — within #{ltv_cap}% cap", bre_status_pass, "None", "#{policy_id} — Credit Policy Section 8"]]
      true ->
        sp_valuation_ltv ++ [["Surrogate — HL LTV", "#{Float.round(surrogate_ltv, 2)}% — exceeds #{ltv_cap}% cap", bre_status_fail, "Reduce total HL exposure to the #{ltv_cap}% surrogate LTV ceiling, including insurance.", "#{policy_id} — Credit Policy Section 8"]]
    end
  else
    sp_valuation_ltv
  end

# ── 4.1 Valuation Basis — Primary Realizable Value ────────────────────────────────────────────
sp_valuation_ltv =
  cond do
    market_value_1 <= 0 and realizable_value_1 <= 0 ->
      sp_valuation_ltv ++ [["Valuation Basis",
        "Valuation basis missing",
        bre_status_missing,
        "Capture Market Value 1 and Realizable Value 1 from the first empanelled valuer's report in Property UDF. (Technical Policy Section 4.2)",
        "Technical Policy Section 4.2 (Valuation Policy)"]]

    realizable_value_1 > 0 ->
      sp_valuation_ltv ++ [["Valuation Basis",
        "Primary valuation captured — Market Value: #{format_rupees.(market_value_1)} | Realizable Value: #{format_rupees.(realizable_value_1)}",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.2 (Valuation Policy)"]]

    true ->
      sp_valuation_ltv ++ [["Valuation Basis",
        "Market Value captured but Realizable Value missing",
        bre_status_deviation,
        "Realizable Value is the basis for LTV computation, not Market Value. Capture Realizable Value 1 separately. (Technical Policy Section 4.2)",
        "Technical Policy Section 4.2 (Valuation Policy)"]]
  end

# ── 4.2 Conservative Valuation Principle ─────────────────────────────────────────────────────
# Policy: LTV applied on the lower of market value and transaction/agreement value for purchase cases
sp_valuation_ltv =
  if is_hl_purchase? and transaction_value > 0 do
    cond do
      market_value_1 <= 0 ->
        sp_valuation_ltv ++ [["Conservative Valuation Principle",
          "Transaction / market value basis not fully captured",
          bre_status_missing,
          "Restrict exposure to the lower of market value and transaction value. Capture Market Value 1 to apply conservative valuation principle. (Technical Policy Section 4.2)",
          "Technical Policy Section 4.2 (Valuation Policy)"]]

      realizable_value_1 <= transaction_value ->
        sp_valuation_ltv ++ [["Conservative Valuation Principle",
          "Realizable Value (#{format_rupees.(realizable_value_1)}) ≤ Transaction Value (#{format_rupees.(transaction_value)}) — Conservative basis applied",
          bre_status_pass,
          "LTV will be computed on Realizable Value, which is the lower of the two. Conservative valuation principle satisfied.",
          "Technical Policy Section 4.2 (Valuation Policy)"]]

      true ->
        sp_valuation_ltv ++ [["Conservative Valuation Principle",
          "Realizable Value (#{format_rupees.(realizable_value_1)}) > Transaction Value (#{format_rupees.(transaction_value)}) — Use lower of the two",
          bre_status_deviation,
          "Realizable Value exceeds Transaction / Agreement Value. LTV must be calculated on the lower of the two values. Update Final Valuation Considered to Transaction Value (#{format_rupees.(transaction_value)}). (Technical Policy Section 4.2)",
          "Technical Policy Section 4.2 (Valuation Policy)"]]
    end
  else
    sp_valuation_ltv
  end

# ── 4.3 Second Valuation Trigger ─────────────────────────────────────────────────────────────
sp_valuation_ltv =
  cond do
    applied_loan_amount <= 0 ->
      sp_valuation_ltv

    applied_loan_amount <= dual_val_threshold ->
      sp_valuation_ltv ++ [["Second Valuation Trigger",
        "Loan ≤ ₹50L — second valuation not required",
        bre_status_pass,
        "Single valuation is sufficient for loans up to ₹50 lakh. Informational trigger.",
        "Technical Policy Section 4.2 (Valuation Policy)"]]

    true ->
      sp_valuation_ltv ++ [["Second Valuation Trigger",
        "Loan > ₹50L — second valuation required",
        if(truthy?.(second_valuation_required), do: bre_status_pass, else: bre_status_missing),
        if(truthy?.(second_valuation_required),
          do: "Second valuation triggered. Ensure Market Value 2 is captured and Final Valuation Considered is updated to the lower value.",
          else: "Loans above ₹50 lakh require 2 independent valuations. Trigger second valuation from a separate empanelled valuer and update Second Valuation Required flag. Informational trigger."),
        "Technical Policy Section 4.2 (Valuation Policy)"]]
  end

# ── 4.4 Second Valuation Completion ──────────────────────────────────────────────────────────
sp_valuation_ltv =
  if applied_loan_amount > dual_val_threshold do
    cond do
      market_value_2 > 0 ->
        sp_valuation_ltv ++ [["Second Valuation Completion",
          "Second valuation captured — Market Value 2: #{format_rupees.(market_value_2)}",
          bre_status_pass,
          "Align final valuation to the lower of the two realizable values. Update Final Valuation Considered.",
          "Technical Policy Section 4.2 (Valuation Policy)"]]

      true ->
        sp_valuation_ltv ++ [["Second Valuation Completion",
          "Second valuation not yet captured",
          bre_status_missing,
          "Capture Market Value 2 from the second valuer's report. Final Valuation Considered must then be updated to the lower of the two realizable values. Capture second valuation and align final valuation.",
          "Technical Policy Section 4.2 (Valuation Policy)"]]
    end
  else
    sp_valuation_ltv
  end

# ── 4.5 Final Valuation — Lower-of Rule ──────────────────────────────────────────────────────
sp_valuation_ltv =
  cond do
    effective_realizable_value <= 0 ->
      sp_valuation_ltv ++ [["Final Valuation Considered",
        "Not captured",
        bre_status_missing,
        "Capture Final Valuation Considered in Property UDF. For dual valuation cases, this must be the lower of Realizable Value 1 and Realizable Value 2.",
        "Technical Policy Section 4.2 (Valuation Policy)"]]

    market_value_2 > 0 ->
      lower_rv = min(realizable_value_1, market_value_2)
      if abs(effective_realizable_value - lower_rv) < 100 do
        sp_valuation_ltv ++ [["Final Valuation Considered",
          "#{format_rupees.(effective_realizable_value)} — lower-of rule correctly applied",
          bre_status_pass,
          "None",
          "Technical Policy Section 4.2 (Valuation Policy)"]]
      else
        sp_valuation_ltv ++ [["Final Valuation Considered",
          "#{format_rupees.(effective_realizable_value)} — does not reflect lower-of two valuations (expected ≈ #{format_rupees.(lower_rv)})",
          bre_status_deviation,
          "For dual valuation, Final Valuation Considered must be the lower of the two realizable values (≈ #{format_rupees.(lower_rv)}). Review and correct before LTV computation. (Technical Policy Section 4.2)",
          "Technical Policy Section 4.2 (Valuation Policy)"]]
      end

    true ->
      sp_valuation_ltv ++ [["Final Valuation Considered",
        "#{format_rupees.(effective_realizable_value)} — single valuation basis",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.2 (Valuation Policy)"]]
  end

# ── 4.6 Marketability ─────────────────────────────────────────────────────────────────────────
sp_valuation_ltv =
  cond do
    is_nil(marketability_rating) ->
      sp_valuation_ltv ++ [["Marketability",
        "Marketability rating not captured",
        bre_status_missing,
        "Capture Marketability Rating in Property UDF. Review locality liquidity and collateral risk.",
        "Technical Policy Section 4.2 (Valuation Policy)"]]

    String.downcase(to_string(marketability_rating || "")) in ["high", "good", "excellent"] ->
      sp_valuation_ltv ++ [["Marketability",
        "High marketability — #{marketability_rating}",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.2 (Valuation Policy)"]]

    String.downcase(to_string(marketability_rating || "")) in ["medium", "moderate", "average"] ->
      sp_valuation_ltv ++ [["Marketability",
        "Medium marketability — #{marketability_rating}",
        bre_status_deviation,
        "Medium marketability — apply conservative LTV. Monitor property value over loan tenure. Review locality liquidity and resale demand. (Technical Policy Section 4.2)",
        "Technical Policy Section 4.2 (Valuation Policy)"]]

    true ->
      sp_valuation_ltv ++ [["Marketability",
        "Low marketability — #{marketability_rating}",
        bre_status_deviation,
        "Low marketability — cap LTV at Low LTV surrogate ceiling (≤ 50% for HL, ≤ 45% for LAP). Credit head approval required. (Credit Policy Section 8 / Technical Policy Section 4.2)",
        "Credit Policy Section 8 / Technical Policy Section 4.2"]]
  end

# ── 4.7 LAP Minimum Property Value ───────────────────────────────────────────────────────────
lap_min_property_value = 700_000   # ₹7,00,000

sp_valuation_ltv =
  if product_key == "LAP" do
    cond do
      effective_realizable_value <= 0 ->
        sp_valuation_ltv ++ [["LAP — Minimum Property Value",
          "Realizable value not captured",
          bre_status_missing,
          "Capture property valuation to confirm it meets the LAP minimum collateral value of ₹7,00,000.",
          "Credit Policy Section 4 (LAP — Minimum Collateral Value)"]]

      effective_realizable_value >= lap_min_property_value ->
        sp_valuation_ltv ++ [["LAP — Minimum Property Value",
          "#{format_rupees.(effective_realizable_value)} — meets ₹7L minimum collateral requirement",
          bre_status_pass,
          "None",
          "Credit Policy Section 4 (LAP — Minimum Collateral Value)"]]

      true ->
        sp_valuation_ltv ++ [["LAP — Minimum Property Value",
          "#{format_rupees.(effective_realizable_value)} — below ₹7L minimum collateral requirement",
          bre_status_fail,
          "LAP requires a minimum realizable collateral value of ₹7,00,000. This property (#{format_rupees.(effective_realizable_value)}) does not qualify. (Credit Policy Section 4)",
          "Credit Policy Section 4 (LAP — Minimum Collateral Value)"]]
    end
  else
    sp_valuation_ltv
  end

# ── 4.8 LTV Grid (policy ceiling for this case) ──────────────────────────────────────────────
{max_ltv_pct, ltv_policy_note} =
  case {product_key, applied_loan_amount} do
    {"HL", amt} when amt <= ltv_band_30L -> {90, "HL ≤ ₹30L → max LTV 90%"}
    {"HL", _}                             -> {80, "HL ₹30L–₹75L → max LTV 80%"}
    {"LAP", amt} when amt <= ltv_band_30L -> {65, "LAP ≤ ₹30L → max LTV 65%"}
    {"LAP", _}                            -> {60, "LAP > ₹30L → max LTV 60%"}
    _                                     -> {nil, "LTV grid not determinable — product missing"}
  end

sp_valuation_ltv =
  cond do
    is_nil(max_ltv_pct) ->
      sp_valuation_ltv ++ [["LTV — Policy Grid",
        "LTV ceiling not determinable",
        bre_status_missing,
        "Select product and capture loan amount to determine the applicable LTV ceiling.",
        "Credit Policy Section 7.3 (LTV)"]]

    true ->
      sp_valuation_ltv ++ [["LTV — Policy Grid",
        "Max LTV: #{max_ltv_pct}% | #{ltv_policy_note} of Realizable Value",
        bre_status_pass,
        "None",
        "Credit Policy Section 7.3 (LTV)"]]
  end

# ── 4.9 LTV Check — Computation & Compliance ────────────────────────────────────────────────
actual_ltv =
  if effective_realizable_value > 0 and applied_loan_amount > 0 do
    (applied_loan_amount / effective_realizable_value) * 100
  else
    nil
  end

sp_valuation_ltv =
  cond do
    is_nil(actual_ltv) or effective_realizable_value <= 0 ->
      sp_valuation_ltv ++ [["LTV Check",
        "LTV #{if is_nil(actual_ltv), do: "0.0", else: round_value.(actual_ltv, 1)}% — #{if effective_realizable_value <= 0, do: "valuation missing", else: "loan amount missing"}",
        bre_status_deviation,
        "Capture both applied loan amount and final realizable value to compute LTV. Reduce loan amount or revise collateral basis.",
        "Credit Policy Section 7.3 (LTV)"]]

    is_nil(max_ltv_pct) ->
      sp_valuation_ltv ++ [["LTV Check",
        "LTV = #{round_value.(actual_ltv, 2)}% — policy ceiling not determined",
        bre_status_missing,
        "Select product and loan amount to get applicable LTV ceiling.",
        "Credit Policy Section 7.3 (LTV)"]]

    actual_ltv <= max_ltv_pct ->
      sp_valuation_ltv ++ [["LTV Check",
        "LTV #{round_value.(actual_ltv, 2)}% ≤ #{max_ltv_pct}% ceiling — Compliant",
        bre_status_pass,
        "Loan: #{format_rupees.(applied_loan_amount)} | Realizable Value: #{format_rupees.(effective_realizable_value)}",
        "Credit Policy Section 7.3 (LTV)"]]

    actual_ltv <= max_ltv_pct + 5 ->
      sp_valuation_ltv ++ [["LTV Check",
        "LTV #{round_value.(actual_ltv, 2)}% — exceeds #{max_ltv_pct}% ceiling by ≤ 5%",
        bre_status_deviation,
        "LTV exceeds policy ceiling. Reduce loan to ≤ #{format_rupees.(effective_realizable_value * max_ltv_pct / 100)} OR obtain deviation approval. Reduce loan amount or revise collateral basis. (Credit Policy Section 7.3)",
        "Credit Policy Section 7.3 (LTV)"]]

    true ->
      sp_valuation_ltv ++ [["LTV Check",
        "LTV #{round_value.(actual_ltv, 2)}% — significantly exceeds #{max_ltv_pct}% ceiling",
        bre_status_fail,
        "LTV of #{round_value.(actual_ltv, 2)}% significantly exceeds the policy maximum of #{max_ltv_pct}%. Reduce loan to ≤ #{format_rupees.(effective_realizable_value * max_ltv_pct / 100)} or re-value collateral. (Credit Policy Section 7.3)",
        "Credit Policy Section 7.3 (LTV)"]]
  end

# ── 4.10 LTV vs Agreement Value (HL purchase sub-products only) ────────────────────────────────
sp_valuation_ltv =
  if is_hl_purchase? and transaction_value > 0 and not is_nil(max_ltv_pct) do
    ltv_on_agreement = (applied_loan_amount / transaction_value) * 100
    if ltv_on_agreement <= max_ltv_pct do
      sp_valuation_ltv ++ [["LTV vs Agreement Value",
        "LTV on Agreement Value #{round_value.(ltv_on_agreement, 2)}% — Compliant",
        bre_status_pass,
        "Loan: #{format_rupees.(applied_loan_amount)} | Agreement Value: #{format_rupees.(transaction_value)}",
        "Credit Policy Section 7.3 (LTV)"]]
    else
      sp_valuation_ltv ++ [["LTV vs Agreement Value",
        "LTV on Agreement Value #{round_value.(ltv_on_agreement, 2)}% — exceeds #{max_ltv_pct}% ceiling",
        bre_status_deviation,
        "For HL purchase cases, LTV must comply on both realizable value AND agreement value. Adjust loan amount to ≤ #{format_rupees.(transaction_value * max_ltv_pct / 100)}. (Credit Policy Section 7.3)",
        "Credit Policy Section 7.3 (LTV)"]]
    end
  else
    sp_valuation_ltv
  end

# ── LTV Calculation Detail — Summary Card ─────────────────────────────────────────────────────
# Emitted as a :list card so analysts can audit the full LTV computation in one place.
# Shows: primary & secondary realizable values, final (lower-of) value, transaction value
# (HL purchase only), sanctioned amount, policy grid, computed LTV, max eligible loan.

ltv_card_status =
  cond do
    is_nil(actual_ltv) or effective_realizable_value <= 0 -> bre_status_missing
    is_nil(max_ltv_pct)                                   -> bre_status_missing
    actual_ltv <= max_ltv_pct                             -> bre_status_pass
    actual_ltv <= max_ltv_pct + 5                         -> bre_status_deviation
    true                                                  -> bre_status_fail
  end

ltv_card_base = [
  %{key: "Product / Sub-Product",
    value: "#{product_key || "Not Set"} — #{sub_product_value || "Not Set"}"},
  %{key: "Realizable Value 1 (Primary Valuer)",
    value: if(realizable_value_1 > 0, do: format_rupees.(realizable_value_1), else: "Not captured")}
]

ltv_card_base =
  if market_value_2 > 0 do
    ltv_card_base ++
      [%{key: "Realizable Value 2 (Second Valuer)",
         value: format_rupees.(market_value_2)}]
  else
    ltv_card_base
  end

ltv_card_base =
  ltv_card_base ++
  [%{key: "Final Valuation Considered (Lower-of Rule)",
     value: if(effective_realizable_value > 0,
       do: format_rupees.(effective_realizable_value),
       else: "Not captured")}]

ltv_card_base =
  if is_hl_purchase? and transaction_value > 0 do
    ltv_card_base ++
      [%{key: "Transaction / Agreement Value (HL Purchase)",
         value: format_rupees.(transaction_value)}]
  else
    ltv_card_base
  end

ltv_card_base =
  ltv_card_base ++
  [
    %{key: "Sanctioned / Applied Loan Amount",
      value: if(applied_loan_amount > 0,
        do: format_rupees.(applied_loan_amount),
        else: "Not captured")},
    %{key: "Applicable LTV Grid (Policy)",
      value: if(is_nil(max_ltv_pct), do: "—", else: "#{max_ltv_pct}% — #{ltv_policy_note}")},
    %{key: "Computed LTV %",
      value: if(is_number(actual_ltv), do: "#{round_value.(actual_ltv, 2)}%", else: "—")},
    %{key: "Permissible LTV % (Policy Cap)",
      value: if(is_nil(max_ltv_pct), do: "—", else: "#{max_ltv_pct}%")},
    %{key: "Max Eligible Loan at Policy LTV",
      value: if(effective_realizable_value > 0 and not is_nil(max_ltv_pct),
        do: format_rupees.(Float.round(effective_realizable_value * max_ltv_pct / 100, 0)),
        else: "—")},
    %{key: "Status", value: ltv_card_status}
  ]

info = summary(info, "LTV — Calculation Detail (Credit Policy Section 7.3)", :list, ltv_card_base)

# ── 4.11 Loan-size-conditioned valuation rigor ───────────────────────────────────────────────
sp_valuation_ltv =
  cond do
    applied_loan_amount <= 0 ->
      sp_valuation_ltv ++ [["Loan-Size Valuation Rigor", "Loan amount not captured", bre_status_missing,
        "Capture the applied/sanctioned loan amount before deciding single versus dual valuation.",
        "Rule: Valuation — Loan-size-conditioned valuation rigor"]]

    applied_loan_amount < 5_000_000 and not truthy?.(second_valuation_required) ->
      sp_valuation_ltv ++ [["Loan-Size Valuation Rigor", "Below ₹50L — single valuation permitted", bre_status_pass,
        "None", "Rule: Valuation — Loan-size-conditioned valuation rigor"]]

    applied_loan_amount < 5_000_000 ->
      sp_valuation_ltv ++ [["Loan-Size Valuation Rigor", "Below ₹50L — second valuation captured unnecessarily", bre_status_deviation,
        "Confirm the additional valuation is documented and does not replace the single-valuation policy basis.",
        "Rule: Valuation — Loan-size-conditioned valuation rigor"]]

    applied_loan_amount < 7_500_000 and truthy?.(second_valuation_required) and market_value_2 > 0 and effective_realizable_value > 0 ->
      sp_valuation_ltv ++ [["Loan-Size Valuation Rigor", "₹50L–<₹75L — dual valuation captured; lower value used", bre_status_pass,
        "None", "Rule: Valuation — Loan-size-conditioned valuation rigor"]]

    applied_loan_amount >= 7_500_000 and truthy?.(second_valuation_required) and valuation_1_type == "Independent" and valuation_2_type == "Independent" and market_value_2 > 0 ->
      sp_valuation_ltv ++ [["Loan-Size Valuation Rigor", "₹75L+ — dual independent valuations captured", bre_status_pass,
        "None", "Rule: Valuation — Loan-size-conditioned valuation rigor"]]

    true ->
      sp_valuation_ltv ++ [["Loan-Size Valuation Rigor", "Required dual valuation / independence evidence incomplete", bre_status_missing,
        "For ₹50L and above, capture both valuations; for ₹75L and above, both valuers must be independent and the lower value must be used.",
        "Rule: Valuation — Loan-size-conditioned valuation rigor"]]
  end

# ── 4.12 LTV value ceiling ──────────────────────────────────────────────────────────────────
ltv_ceiling_value =
  cond do
    market_value_1 > 0 and transaction_value > 0 -> min(market_value_1, transaction_value)
    true -> 0
  end

sp_valuation_ltv =
  if is_hl_purchase? do
    cond do
      ltv_ceiling_value <= 0 ->
        sp_valuation_ltv ++ [["LTV Value Ceiling", "Documented transaction value / FMV basis incomplete", bre_status_missing,
          "Capture both documented transaction value and first-valuer FMV; LTV value is capped at the lower of the two.",
          "Rule: Valuation — LTV value ceiling"]]

      effective_realizable_value > ltv_ceiling_value ->
        sp_valuation_ltv ++ [["LTV Value Ceiling", "Final valuation exceeds lower transaction-value / FMV ceiling", bre_status_fail,
          "Hard stop until the LTV basis is reduced to the lower of documented transaction value and FMV.",
          "Rule: Valuation — LTV value ceiling"]]

      true ->
        sp_valuation_ltv ++ [["LTV Value Ceiling", "LTV basis is within lower transaction-value / FMV ceiling", bre_status_pass,
          "None", "Rule: Valuation — LTV value ceiling"]]
    end
  else
    sp_valuation_ltv
  end

# ── 4.13 Asset-size floor and ceiling ────────────────────────────────────────────────────────
size_floor_trigger =
  (property_type in ["Residential Plot", "Residential Plot with Construction"] and plot_land_area_sqft > 0 and plot_land_area_sqft < 350) or
    (property_type in ["Residential Apartment"] and to_number.(get_udf.("Property Size (sqft)*")) > 0 and to_number.(get_udf.("Property Size (sqft)*")) < 200) or
    (return_amount.(get_prop.([:cost_of_land])) > 0 and return_amount.(get_prop.([:cost_of_land])) < 300_000)

size_ceiling_trigger = plot_land_area_sqft > 5_000

sp_valuation_ltv =
  cond do
    size_floor_trigger ->
      sp_valuation_ltv ++ [["Asset-Size Floor", "Property falls below the configured size/value floor", bre_status_deviation,
        "Escalate for technical/credit review: plot/house <350 sqft, apartment <200 sqft, or land value below ₹3 lakh.",
        "Rule: Valuation — Asset-size floor"]]

    is_nil(plot_land_area_raw) and property_type in ["Residential Plot", "Residential Plot with Construction"] ->
      sp_valuation_ltv ++ [["Asset-Size Floor / Ceiling", "Plot/land area not captured", bre_status_missing,
        "Capture plot/land area to apply the 350 sqft floor and 5,000 sqft ceiling.",
        "Rule: Valuation — Asset-size floor and ceiling"]]

    size_ceiling_trigger ->
      sp_valuation_ltv ++ [["Asset-Size Ceiling", "Land area #{plot_land_area_sqft} sqft exceeds 5,000 sqft", bre_status_deviation,
        "Escalate for land-use, marketability and product-fit review.",
        "Rule: Valuation — Asset-size ceiling"]]

    true ->
      sp_valuation_ltv ++ [["Asset-Size Floor / Ceiling", "Asset size/value within configured screening limits", bre_status_pass,
        "None", "Rule: Valuation — Asset-size floor and ceiling"]]
  end

# ── 4.14 Valuation staleness and revaluation governance ─────────────────────────────────────
stale_primary_valuation = valuation_age_days_1 != nil and valuation_age_days_1 > 180
annual_npa_revaluation_due = npa_status == "Yes" and (valuation_age_days_1 == nil or valuation_age_days_1 > 365)
volatility_sampling_due = applied_loan_amount > 1_200_000

sp_valuation_ltv =
  cond do
    is_nil(valuation_date_1) ->
      sp_valuation_ltv ++ [["Valuation Staleness", "Primary valuation date not captured", bre_status_missing,
        "Capture the valuer visit date to apply the six-month SARFAESI, annual-NPA and volatility-sampling rules.",
        "Rule: Valuation — Valuation staleness"]]

    stale_primary_valuation and not truthy?.(revaluation_required) ->
      sp_valuation_ltv ++ [["Valuation Staleness", "Primary valuation is older than six months", bre_status_deviation,
        "Mandatory revaluation is due before relying on the value.",
        "Rule: Valuation — Valuation staleness"]]

    annual_npa_revaluation_due and not truthy?.(revaluation_required) ->
      sp_valuation_ltv ++ [["Valuation Staleness", "NPA annual revaluation is due", bre_status_deviation,
        "Complete the mandatory annual NPA revaluation before relying on the value.",
        "Rule: Valuation — Valuation staleness"]]

    volatility_sampling_due and is_nil(volatility_sampling_flag) ->
      sp_valuation_ltv ++ [["Valuation Staleness", "Volatility-market sampling decision not captured for POS above ₹12L", bre_status_missing,
        "Capture whether the case was selected for volatility-market sampling and retain the sampling evidence.",
        "Rule: Valuation — Valuation staleness"]]

    true ->
      sp_valuation_ltv ++ [["Valuation Staleness", "Valuation-age controls satisfied", bre_status_pass,
        "None", "Rule: Valuation — Valuation staleness"]]
  end

# ── 4.15 Distress-value invocation ───────────────────────────────────────────────────────────
sp_valuation_ltv =
  cond do
    is_nil(reserve_price_basis) ->
      sp_valuation_ltv ++ [["Distress-Value Invocation", "Reserve-price basis not captured", bre_status_missing,
        "Default the reserve-price basis to Realizable Value unless a Competent Authority approves a Distress Value downgrade.",
        "Rule: Valuation — Distress-value invocation"]]

    reserve_price_basis == "Realizable Value" ->
      sp_valuation_ltv ++ [["Distress-Value Invocation", "Reserve price uses Realizable Value", bre_status_pass,
        "None", "Rule: Valuation — Distress-value invocation"]]

    reserve_price_basis == "Distress Value" and competent_authority_status == "Approved" ->
      sp_valuation_ltv ++ [["Distress-Value Invocation", "Distress Value approved by Competent Authority", bre_status_deviation,
        "Retain the authority approval and the market rationale; the downgrade is judgment-bound.",
        "Rule: Valuation — Distress-value invocation"]]

    true ->
      sp_valuation_ltv ++ [["Distress-Value Invocation", "Distress Value selected without approved authority decision", bre_status_fail,
        "Hard stop until Competent Authority approval and the documented market rationale are captured.",
        "Rule: Valuation — Distress-value invocation"]]
  end

"BRE1 — Table 4 (Valuation & LTV) done"

################################################################################################
# TABLE 5 — DISBURSEMENT & CONSTRUCTION CONTROL
# Stage-wise disbursement readiness, end-use verification, construction stage linkage,
# milestone verification, next tranche control, borrower margin, documentation controls,
# and plot+construction timeline.
################################################################################################

sp_disbursement = []

# ── 5.1 Disbursement Type ─────────────────────────────────────────────────────────────────────
sp_disbursement =
  cond do
    is_nil(disbursement_type) or disbursement_type in ["", nil] ->
      sp_disbursement ++ [["Disbursement Type",
        "Not captured",
        bre_status_missing,
        "Capture Disbursement Type in Property UDF (Full / Stage-wise / Construction-linked / Tranche-based). Mandatory for all construction sub-products.",
        "Technical Policy Section 4.4 (Disbursement)"]]

    String.downcase(to_string(disbursement_type)) in ["full", "lump sum", "single"] ->
      sp_disbursement ++ [["Disbursement Type",
        "#{disbursement_type} — Full / Lump Sum disbursement",
        bre_status_pass,
        "Applicable for purchase / BT cases. Ensure pre-disbursement conditions are satisfied before release.",
        "Technical Policy Section 4.4 (Disbursement)"]]

    String.downcase(to_string(disbursement_type)) in ["stage-wise", "stage_wise", "construction-linked", "tranche-based", "tranche"] ->
      sp_disbursement ++ [["Disbursement Type",
        "#{disbursement_type} — Stage-wise / Construction-linked",
        bre_status_pass,
        "Construction-linked disbursement confirmed. Each tranche requires verified construction milestone. Ensure Builder Demand Stage and milestone verification are captured.",
        "Technical Policy Section 4.4 (Disbursement)"]]

    true ->
      sp_disbursement ++ [["Disbursement Type",
        "#{disbursement_type} — Review required",
        bre_status_deviation,
        "Disbursement type is non-standard. Confirm with credit/technical team before proceeding.",
        "Technical Policy Section 4.4 (Disbursement)"]]
  end

# ── 5.2 End Use Verification ──────────────────────────────────────────────────────────────────
# Checks that declared end-use aligns with the sanctioned housing / loan purpose
sp_disbursement =
  cond do
    is_nil(end_use_verified_flag) ->
      sp_disbursement ++ [["End Use Verification",
        "End-use verification status not captured",
        bre_status_missing,
        "Capture End Use Verified flag in Property UDF. Validate that funds are utilised strictly for the sanctioned purpose (housing / declared LAP end-use).",
        "Credit Policy Section 4 (Loan Purpose)"]]

    truthy?.(end_use_verified_flag) ->
      sp_disbursement ++ [["End Use Verification",
        "End-use verified — aligned with sanctioned purpose",
        bre_status_pass,
        "None",
        "Credit Policy Section 4 (Loan Purpose)"]]

    product_key == "HL" ->
      sp_disbursement ++ [["End Use Verification",
        "End-use does not align with sanctioned housing purpose",
        bre_status_deviation,
        "Validate utilisation strictly for sanctioned housing purpose. For HL, funds must be used only for the declared sub-product purpose (purchase / construction / improvement). Capture end-use verification confirmation.",
        "Credit Policy Section 4 (Loan Purpose)"]]

    true ->
      sp_disbursement ++ [["End Use Verification",
        "End-use verification pending for LAP",
        bre_status_deviation,
        "Validate that LAP funds are utilised for the declared purpose (business expansion / debt closure / education / medical etc.). No speculative or illegal end-use permitted.",
        "Credit Policy Section 4 (Loan Purpose)"]]
  end

# ── 5.3 Construction Stage Link ───────────────────────────────────────────────────────────────
# Disbursement tranche must be linked to a verified construction stage
sp_disbursement =
  if is_construction_case? or String.downcase(to_string(disbursement_type || "")) in ["stage-wise", "stage_wise", "construction-linked", "tranche-based", "tranche"] do
    cond do
      is_nil(builder_demand_stage) or builder_demand_stage in ["", nil] ->
        sp_disbursement ++ [["Construction Stage Link",
          "Construction stage linkage missing",
          bre_status_deviation,
          "Capture Builder Demand Stage in Property UDF and map disbursement tranche to the verified construction stage. Each tranche must be linked to a confirmed physical progress milestone. Map disbursal tranche to verified construction stage.",
          "Technical Policy Section 4.4 (Disbursement)"]]

      true ->
        sp_disbursement ++ [["Construction Stage Link",
          "Linked to stage: #{builder_demand_stage}",
          bre_status_pass,
          "None",
          "Technical Policy Section 4.4 (Disbursement)"]]
    end
  else
    sp_disbursement
  end

# ── 5.4 Construction Stage Verification ──────────────────────────────────────────────────────
sp_disbursement =
  if is_construction_case? or is_plot_construction? do
    cond do
      is_nil(verified_construction_progress) or is_nil(construction_progress) ->
        sp_disbursement ++ [["Construction Stage Verification",
          "Verified construction progress not captured",
          bre_status_missing,
          "Capture Verified Construction Progress in Property UDF and Construction Progress in Property Info. Technical officer must physically verify construction stage before tranche release. Re-verify physical construction stage.",
          "Technical Policy Section 4.4 (Disbursement)"]]

      truthy?.(construction_milestone_verified) ->
        sp_disbursement ++ [["Construction Stage Verification",
          "Construction progress verified — #{verified_construction_progress || construction_progress}",
          bre_status_pass,
          "None",
          "Technical Policy Section 4.4 (Disbursement)"]]

      true ->
        sp_disbursement ++ [["Construction Stage Verification",
          "Construction progress captured but milestone not yet verified",
          bre_status_deviation,
          "Physical construction stage has not been verified by the technical officer. Site visit required before tranche release. (Technical Policy Section 4.4)",
          "Technical Policy Section 4.4 (Disbursement)"]]
    end
  else
    sp_disbursement
  end

# ── 5.5 Next Tranche Control ──────────────────────────────────────────────────────────────────
is_stage_wise = String.downcase(to_string(disbursement_type || "")) in ["stage-wise", "stage_wise", "construction-linked", "tranche-based", "tranche"]

sp_disbursement =
  if is_construction_case? or is_stage_wise do
    cond do
      is_nil(next_tranche_allowed) ->
        sp_disbursement ++ [["Next Tranche Control",
          "Next tranche trigger not yet relevant or not captured",
          bre_status_missing,
          "Allow next tranche only after verified construction progress. Capture Next Tranche Allowed flag in Property UDF after milestone verification.",
          "Technical Policy Section 4.4 (Disbursement)"]]

      truthy?.(next_tranche_allowed) ->
        sp_disbursement ++ [["Next Tranche Control",
          "Next tranche approved for release",
          bre_status_pass,
          "None",
          "Technical Policy Section 4.4 (Disbursement)"]]

      true ->
        sp_disbursement ++ [["Next Tranche Control",
          "Next tranche blocked",
          bre_status_fail,
          "Next tranche is currently blocked. Resolve pending milestone or pre-disbursement condition before releasing funds. (Technical Policy Section 4.4)",
          "Technical Policy Section 4.4 (Disbursement)"]]
    end
  else
    sp_disbursement
  end

# ── 5.6 Borrower Margin / Own Contribution ────────────────────────────────────────────────────
sp_disbursement =
  cond do
    borrower_margin_required_val <= 0 ->
      sp_disbursement ++ [["Borrower Margin Verification",
        "Borrower margin / own contribution details not captured",
        bre_status_missing,
        "Capture Borrower Margin Required in Property UDF. Own contribution must be verified before first disbursement. Verify borrower contribution before disbursement.",
        "Technical Policy §4.1.11 (Own Contribution)"]]

    truthy?.(borrower_margin_verified_flag) ->
      sp_disbursement ++ [["Borrower Margin Verification",
        "Own contribution verified — Required: #{format_rupees.(borrower_margin_required_val)} | Received: #{format_rupees.(borrower_margin_received_val)}",
        bre_status_pass,
        "None",
        "Technical Policy §4.1.11 (Own Contribution)"]]

    borrower_margin_received_val >= borrower_margin_required_val ->
      sp_disbursement ++ [["Borrower Margin Verification",
        "Margin received (#{format_rupees.(borrower_margin_received_val)}) but verification flag not set",
        bre_status_deviation,
        "Borrower margin appears received but the Borrower Margin Verified flag is not set. Verify bank receipts / payment proofs and update the flag. (Technical Policy §4.1.11)",
        "Technical Policy §4.1.11 (Own Contribution)"]]

    true ->
      sp_disbursement ++ [["Borrower Margin Verification",
        "Margin shortfall — Required: #{format_rupees.(borrower_margin_required_val)} | Received: #{format_rupees.(borrower_margin_received_val)}",
        bre_status_fail,
        "Borrower has not contributed the required own margin. First tranche cannot be released until full margin is paid and verified. (Technical Policy §4.1.11)",
        "Technical Policy §4.1.11 (Own Contribution)"]]
  end

# ── 5.7 Property Documentation Verification ──────────────────────────────────────────────────
docs_complete = truthy?.(property_docs_complete)
legal_verified = truthy?.(legal_docs_verified)
tech_verified = truthy?.(technical_docs_verified)
pre_disb_verified = truthy?.(pre_disbursement_docs_verified)

all_docs_flags_nil = Enum.all?([property_docs_complete, legal_docs_verified, technical_docs_verified, pre_disbursement_docs_verified], &is_nil/1)

sp_disbursement =
  cond do
    all_docs_flags_nil ->
      sp_disbursement ++ [["Property Documentation Verification",
        "Extended property documentation controls not captured",
        bre_status_missing,
        "Capture Property Documents Complete, Legal Docs Verified, Technical Docs Verified, and Pre-Disbursement Docs Verified flags in Property UDF. Complete legal, technical, and pre-disbursement document verification.",
        "Technical Policy Section 4.4 (Disbursement)"]]

    docs_complete and legal_verified and tech_verified and pre_disb_verified ->
      sp_disbursement ++ [["Property Documentation Verification",
        "All document controls verified — Property, Legal, Technical, Pre-Disbursement",
        bre_status_pass,
        "None",
        "Technical Policy Section 4.4 (Disbursement)"]]

    true ->
      missing_docs = [
        if(!docs_complete, do: "Property Documents", else: nil),
        if(!legal_verified, do: "Legal Docs", else: nil),
        if(!tech_verified, do: "Technical Docs", else: nil),
        if(!pre_disb_verified, do: "Pre-Disbursement Docs", else: nil)
      ] |> Enum.reject(&is_nil/1) |> Enum.join(", ")
      sp_disbursement ++ [["Property Documentation Verification",
        "Pending: #{missing_docs}",
        bre_status_deviation,
        "Complete all pending document verifications before disbursement: #{missing_docs}. (Technical Policy Section 4.4)",
        "Technical Policy Section 4.4 (Disbursement)"]]
  end

# ── 5.8 Plot+Construction Timeline (construction start deadline) ──────────────────────────────
sp_disbursement =
  if is_plot_construction? do
    cond do
      is_nil(plot_purchase_date) and is_nil(construction_start_deadline) ->
        sp_disbursement ++ [["Plot Plus Construction Timeline",
          "Plot plus construction timeline not applicable or not captured",
          bre_status_missing,
          "Capture Plot Purchase Date and Construction Start Deadline in Property UDF. Construction must commence within 3 years of plot purchase. Start construction within the committed policy timeline.",
          "Technical Policy Section 4.4 (Disbursement)"]]

      not is_nil(construction_start_date) or not is_nil(construction_start_deadline) ->
        deadline_str = construction_start_deadline || "not specified"
        start_str = construction_start_date || "not started"
        sp_disbursement ++ [["Plot Plus Construction Timeline",
          "Plot purchase: #{plot_purchase_date || "N/A"} | Construction start: #{start_str} | Deadline: #{deadline_str}",
          if(not is_nil(construction_start_date), do: bre_status_pass, else: bre_status_deviation),
          if(not is_nil(construction_start_date),
            do: "Construction has commenced. Verify stage progress per disbursement schedule.",
            else: "Construction has not yet commenced. Must start before deadline #{deadline_str}. Release plot purchase tranche only; hold construction tranche until construction start is confirmed. Start construction within committed policy timeline."),
          "Technical Policy Section 4.4 (Disbursement)"]]

      true ->
        sp_disbursement ++ [["Plot Plus Construction Timeline",
          "Timeline details partially captured",
          bre_status_deviation,
          "Capture Construction Start Date and Construction Start Deadline to manage plot+construction disbursement. (Technical Policy Section 4.4)",
          "Technical Policy Section 4.4 (Disbursement)"]]
    end
  else
    sp_disbursement
  end

"BRE1 — Table 5 (Disbursement & Construction Control) done"

################################################################################################
# OUTPUT — 5 TABLES + OVERALL CHECK
################################################################################################

# Consolidated overall flag (fail if any table has non-pass row)
all_property_rows = sp_product_structuring ++ sp_property_eligibility ++ sp_technical_appraisal ++ sp_valuation_ltv ++ sp_disbursement

info =
  if Enum.any?(all_property_rows, fn row ->
       summary_row_status.(row) in [bre_status_deviation, bre_status_fail, bre_status_missing]
     end) or length(all_property_rows) == 0,
     do: reference_check.(info, "PROPERTY ASSESSMENT - OVERALL", :failed, all_property_rows),
     else: reference_check.(info, "PROPERTY ASSESSMENT - OVERALL", :passed, all_property_rows)

# TABLE 1 — Product & Loan Structuring
sp_product_structuring_with_action =
  (sp_product_structuring || []) ++
    [manage_loan_requirement_row] ++
    pre_sanction_deviation_bre_capture_rows

info =
  summary(info, ["PRODUCT & LOAN STRUCTURING", "", [application_attachment_export, "Download", [loan_requirement_files]]], :table, [
    summary_title_with_deviation
    | Enum.map(sp_product_structuring_with_action, &enrich_row.(&1, pre_sanction_deviation_rows))
  ])

"BRE1 — Table 1 output done"

# TABLE 2 — Property Eligibility & Hazard Flags
sp_property_eligibility_with_action =
  (sp_property_eligibility || []) ++
    [manage_property_row] ++
    pre_sanction_deviation_bre_capture_rows

info =
  summary(info, ["PROPERTY ELIGIBILITY & HAZARD FLAGS", "", [application_attachment_export, "Download", [property_files]]], :table, [
    summary_title_with_deviation
    | Enum.map(sp_property_eligibility_with_action, &enrich_row.(&1, pre_sanction_deviation_rows))
  ])

"BRE1 — Table 2 output done"

# TABLE 3 — Technical Appraisal
sp_technical_appraisal_with_action =
  (sp_technical_appraisal || []) ++
    [manage_property_row] ++
    pre_sanction_deviation_bre_capture_rows

info =
  summary(info, ["TECHNICAL APPRAISAL", "", [application_attachment_export, "Download", [property_files]]], :table, [
    summary_title_with_deviation
    | Enum.map(sp_technical_appraisal_with_action, &enrich_row.(&1, pre_sanction_deviation_rows))
  ])

"BRE1 — Table 3 output done"

# TABLE 4 — Valuation & LTV
sp_valuation_ltv_with_action =
  (sp_valuation_ltv || []) ++
    [manage_property_row] ++
    pre_sanction_deviation_bre_capture_rows

info =
  summary(info, ["VALUATION & LTV", "", [application_attachment_export, "Download", [property_files]]], :table, [
    summary_title_with_deviation
    | Enum.map(sp_valuation_ltv_with_action, &enrich_row.(&1, pre_sanction_deviation_rows))
  ])

"BRE1 — Table 4 output done"

# TABLE 5 — Disbursement & Construction Control
sp_disbursement_with_action =
  (sp_disbursement || []) ++
    post_sanction_deviation_bre_capture_rows

info =
  summary(info, ["DISBURSEMENT & CONSTRUCTION CONTROL", "", [application_attachment_export, "Download", [disbursement_files]]], :table, [
    summary_title_with_deviation
    | Enum.map(sp_disbursement_with_action, &enrich_row.(&1, pre_sanction_deviation_rows))
  ])

"BRE1 — PROPERTY ASSESSMENT complete"

info
