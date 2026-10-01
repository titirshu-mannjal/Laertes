# Register in automation (same script for both events):
#   DEVIATIONS_CREATED
#   DEVIATIONS_UPDATED
#
# When a `deviations` row has **level** set (L1–L3 per `pre_sanction_deviation_lr_udf_defs` in
# `udc.exs`) and **review_status** is not final, create one approval task routed by level prefix.
# Same routing idea as `deviation_handling_event.exs` (existing loans), for Muthoot pre-sanction
# deviations stored on `deviations` (one row per deviation).

alias Dash.Applications.{AssignmentManager, Task}
alias Dash.Repo

application = info.application
detail = info.item || %{}

application_id =
  info.application_id ||
    Map.get(application, :id) ||
    Map.get(application, "id")

deviation_id =
  Map.get(detail, :id) ||
    Map.get(detail, "id")

related_label =
  case Map.get(detail, :reason) || Map.get(detail, "reason") do
    nil -> ""
    v -> v |> to_string() |> String.trim()
  end

# Apply exact policy authority codes where the approved matrix is unambiguous.
# Other deviations retain the explicitly selected authority code for manual review.
derived_level =
  cond do
    String.contains?(String.downcase(related_label), "credit score") -> "L1A"
    String.contains?(String.downcase(related_label), "business vintage") -> "L1A"
    String.contains?(String.downcase(related_label), "business stability") -> "L1A"
    String.contains?(String.downcase(related_label), "minimum household income") -> "L2A"
    String.contains?(String.downcase(related_label), "property age") -> "L1A"
    true -> nil
  end

level_raw = derived_level || Map.get(detail, :level) || Map.get(detail, "level")

level =
  case level_raw do
    nil -> nil
    v when is_binary(v) -> String.trim(v)
    v -> v |> to_string() |> String.trim()
  end

maker_role_for_level =
  cond do
    is_nil(level) or level == "" ->
      nil

    String.starts_with?(level, "L1") ->
      "maker:role:l1_approver"

    String.starts_with?(level, "L2") ->
      "maker:role:l2_approver"

    String.starts_with?(level, "L3") ->
      "maker:role:l3_approver"

    String.starts_with?(level, "L4") ->
      "maker:role:l4_approver"

    true ->
      nil
  end

deviation_status = Map.get(detail, :review_status) || Map.get(detail, "review_status")
already_resolved = deviation_status in ["Approved", "Denied"]

deviation_scope_raw =
  Map.get(detail, :scope) ||
    Map.get(detail, "scope") ||
    Map.get(Map.get(detail, :udfd) || Map.get(detail, "udfd") || %{}, "scope")

deviation_scope =
  case deviation_scope_raw do
    nil -> nil
    v when is_binary(v) -> String.trim(v)
    v -> v |> to_string() |> String.trim()
  end

scope_supported_for_handler = deviation_scope in [nil, "", "pre_sanction", "post_sanction", "general"]

stage_name = "Deviation Management"

if is_nil(application_id) or is_nil(deviation_id) do
  :ok
else
  if already_resolved or is_nil(maker_role_for_level) or not scope_supported_for_handler do
    :ok
  else
    deviation_id_str = to_string(deviation_id)

    level_tag =
      cond do
        String.starts_with?(level || "", "L1") -> "L1"
        String.starts_with?(level || "", "L2") -> "L2"
        String.starts_with?(level || "", "L3") -> "L3"
        String.starts_with?(level || "", "L4") -> "L4"
        true -> "level"
      end

    deviation_related_to_title =
      case related_label do
        nil -> "Unspecified Deviation"
        "" -> "Unspecified Deviation"
        v -> v
      end

    stub = "deviation_handling_deviation_#{deviation_id_str}_#{level_tag}"

    existing_task =
      Repo.get_by(
        Task,
        application_id: application_id,
        stage_name: stage_name,
        stub: stub
      )

    if is_nil(existing_task) do
      deviation_id_esc = Macro.escape(deviation_id_str)
      related_label_esc = Macro.escape(related_label)

      deviation_reason_options = [
  # ── DEMOGRAPHICS-OVERALL ────────────────────────────────────────────────
  "Identity & Address Proof",
  "Age Validation",
  "Co-Applicant Relationship",
  "Resi Ownership",
  "Minimum Household Income",
  # ── CREDIT BUREAU-OVERALL (per-applicant — match exact name in table) ───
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
  "DPD 90+ (Last 2 Years) - Co-Applicant",
  # ── BANKING-OVERALL ─────────────────────────────────────────────────────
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
  "Surrogate — Bank Account Count",
  # ── BUSINESS AND REFERENCES ─────────────────────────────────────────────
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
  "Verify Loan requirements",
  # ── LOAN REQUIREMENT ASSESSMENT ─────────────────────────────────────────
  "Product",
  "Sub Product",
  "Loan Amount",
  "Tenure",
  "Interest Rate",
  # ── PRODUCT & LOAN STRUCTURING (Property BRE) ───────────────────────────
  "Product Type",
  "Sub-Product",
  "Min Loan Amount",
  "Max Loan Amount",
  "Tenure Range",
  "Balance Transfer LTV",
  "Plot+Construction Timeline Rule",
  # ── PROPERTY ELIGIBILITY & HAZARD FLAGS ─────────────────────────────────
  "Property Type",
  "Residential Property Only",
  "Land Use Approval",
  "Negative Property Check",
  "Property Access",
  "Property Identification Match",
  # ── TECHNICAL APPRAISAL ─────────────────────────────────────────────────
  "Legal Clearance",
  "Technical Approval",
  "Structural Soundness",
  "Property Age",
  "Plan Compliance",
  "Technical Deviation Classification",
  "Dual Technical Visit",
  # ── VALUATION & LTV ─────────────────────────────────────────────────────
  "Valuation Basis",
  "Conservative Valuation Principle",
  "Second Valuation Trigger",
  "Second Valuation Completion",
  "Final Valuation Considered",
  "Marketability & Resale",
  "LAP — Minimum Property Value",
  "LTV — Policy Grid",
  "LTV Check",
  "LTV vs Agreement Value",
  # ── FOIR — result (calculation card params) ──────────────────────────────
  "INCOME ASSESSMENT (selected stream)",
  "TOTAL INCOME CONSIDERED FOR FOIR",
  "POLICY FOIR CEILING (monthly income band)",
  "FIXED OBLIGATIONS FOR FOIR",
  "EMI FOR PROPOSED LOAN",
  "SUM OF OBLIGATION AND EMI",
  "FOIR %",
  # ── Turnover Summary (calculation card param) ───────────────────────────
  "Gross Assessed Annual Turnover",
  # ── Cash Flows After Obligations (calculation card params) ──────────────
  "Total Income (Considered for FOIR)",
  "Fixed EMI Obligations",
  "EMI for Proposed Loan",
  "Personal Expenses",
  "Cash Flow",
  # ── DIR — Debt Income Ratio (calculation card params) ───────────────────
  "Approved EMI (Proposed Loan)",
  "Fixed EMI Obligations (Existing)",
  "Household / Personal Expenses",
  "Total Income (for DIR)",
  "DIR %",
  "Max DIR (Policy)",
  # ── Income Assessment — Applicant Consolidation (calculation card params)
  "Total Household Income (all applicants, pm)",
  "Income Considered for FOIR (selected stream)",
  "Income Considered for DIR",
  # ── LTV — Calculation Detail (calculation card params) ──────────────────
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

      deviation_type_options = [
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

      deviation_udf_defs = [
        %{
          "name" => "type",
          "type" => "options",
          "prompt" => "Select deviation type",
          "options" => deviation_type_options
        },
        %{
          "name" => "reason",
          "type" => "options",
          "prompt" =>
            "Select the BRE check this deviation relates to. For per-applicant rows (Credit Score, DPD, Credit Overdue, Negative/Caution Profile) the option text must match the exact applicant name shown in the BRE table — type it manually if the exact variant is not in this list.",
          "options" => deviation_reason_options
        },
        %{"name" => "recorded_value", "type" => "text"},
        %{"name" => "comments", "type" => "text"},
        %{
          "name" => "level",
          "type" => "options",
          "prompt" => "Select exact policy authority code",
          "options" => ["L1A", "L1C", "L2A", "L2B", "L2C", "L2D", "L3"]
        },
        %{"name" => "approver_name", "type" => "text"},
        %{
          "name" => "review_status",
          "type" => "options",
          "prompt" => "Select disposition",
          "options" => ["Pending", "Approved", "Denied"]
        },
        %{"name" => "reviewer_comments", "type" => "text"}
      ]

      deviation_handling_ast =
        quote do
          fn application, _user ->
            alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

            deviation_id_str = unquote(deviation_id_esc)
            related_txt = unquote(related_label_esc)

            deviation_udf_defs = unquote(Macro.escape(deviation_udf_defs))
            deviation_type_options = unquote(Macro.escape(deviation_type_options))

            deviation_approver_udv = fn changeset ->
              Enum.reduce(
                [:review_status, :reviewer_comments, :approver_name],
                changeset,
                fn field_name, acc ->
                  v = Ecto.Changeset.get_field(changeset, field_name)

                  if v in [nil, "", []] do
                    Ecto.Changeset.add_error(acc, field_name, "#{field_name} is required")
                  else
                    acc
                  end
                end
              )
            end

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

            app_id = Map.get(application, :id) || Map.get(application, "id")

            records =
              case Map.get(application, :deviations) || Map.get(application, "deviations") do
                nil -> []
                list when is_list(list) -> list
                m when is_map(m) -> [m]
                _ -> []
              end

            detail_record =
              Enum.find(records, fn rec ->
                to_string(Map.get(rec, :id) || Map.get(rec, "id")) == deviation_id_str
              end)

            rows =
              case detail_record do
                nil -> []
                r -> [r]
              end

            selected_type_for_form =
              case detail_record do
                nil -> nil
                rec -> Map.get(rec, :type) || Map.get(rec, "type")
              end

            type_options_for_form =
              case selected_type_for_form do
                nil -> deviation_type_options
                "" -> deviation_type_options
                t -> [t]
              end

            selected_reason_for_form =
              case detail_record do
                nil -> nil
                rec -> Map.get(rec, :reason) || Map.get(rec, "reason")
              end

            reason_options_for_form =
              case selected_reason_for_form do
                nil -> unquote(Macro.escape(deviation_reason_options))
                "" -> unquote(Macro.escape(deviation_reason_options))
                reason_value ->
                  normalized_reason = to_string(reason_value) |> String.trim()

                  if normalized_reason in unquote(Macro.escape(deviation_reason_options)) do
                    unquote(Macro.escape(deviation_reason_options))
                  else
                    [normalized_reason]
                  end
              end

            # Support both standard deviations and custom-entry deviations:
            # - standard: dropdown option lists
            # - custom: lock to the existing entered value to avoid option mismatch on edit
            deviation_udf_defs_for_form = [
              %{
                "name" => "type",
                "type" => "options",
                "prompt" => "Select deviation type",
                "options" => type_options_for_form
              },
              %{
                "name" => "reason",
                "type" => "options",
                "prompt" =>
                  "Select the BRE check this deviation relates to. For custom deviations, the previously captured value is preserved.",
                "options" => reason_options_for_form
              },
              %{"name" => "comments", "type" => "text"},
              %{
                "name" => "level",
                "type" => "options",
                "prompt" => "Select level",
                "options" => [
                  "L1A", "L1C", "L2A", "L2B", "L2C", "L2D", "L3"
                ]
              },
              %{
                "name" => "review_status",
                "type" => "options",
                "prompt" => "Select disposition",
                "options" => ["Pending", "Approved", "Denied"]
              },
              %{"name" => "reviewer_comments", "type" => "text"}
            ]

            pre_sanction_deviation_layout =
              [
                [
                  "type",
                  "Deviation Type",
                  ["options", type_options_for_form]
                ],
                [
                  "reason",
                  "Deviation Related to",
                  ["options", reason_options_for_form]
                ],
                ["comments", "Deviation[Description]", "text"],
                [
                  "level",
                  "Level",
                  [
                    "options",
                    [
                      "L1A", "L1C", "L2A", "L2B", "L2C", "L2D", "L3"
                    ]
                  ]
                ],
                ["review_status", "Deviation Status", ["options", ["Pending", "Approved", "Denied"]]],
                ["reviewer_comments", "Comments", "text"],
                ["attachments", "Attachments", "files"]
              ]

            label =
              if related_txt == "" do
                "Pre-sanction deviation"
              else
                "Pre-sanction deviation • " <> related_txt
              end

            content = [
              "multi",
              [
                [
                  "text",
                  "Capture mandatory disposition fields: Deviation Status and Comments.",
                  [class: "text-xs text-gray-500 pb-2"]
                ],
                [
                  "table_form",
                  %{
                    title: "Pre-Sanction Deviations (deviations)",
                    records: rows,
                    row_id: fn record ->
                      (Map.get(record, :id) || Map.get(record, "id") ||
                         to_string(System.unique_integer([:positive])))
                      |> to_string()
                    end,
                    columns: [
                      %{label: "Deviation Type", render: fn rec -> field_val.(rec, :type, "type") end},
                      %{label: "Deviation Related to", render: fn rec -> field_val.(rec, :reason, "reason") end},
                      %{label: "Deviation (Description)", render: fn rec -> field_val.(rec, :comments, "comments") end},
                      %{label: "Level", render: fn rec -> field_val.(rec, :level, "level") end},
                      %{label: "Deviation Status", render: fn rec -> field_val.(rec, :review_status, "review_status") end},
                      %{label: "Comments", render: fn rec -> field_val.(rec, :reviewer_comments, "reviewer_comments") end},
                      AttachmentHelpers.column("deviations")
                    ],
                    form: %{
                      action_form: [
                        target_module: DashWeb.DeviationsLive.FormComponent,
                        inner_id:
                          "deviations-pre-sanction-task-" <>
                            to_string(app_id || :new) <>
                            "-" <> Integer.to_string(System.unique_integer([:positive])),
                        layout_key: "deviations",
                        layout: pre_sanction_deviation_layout,
                        module_assigns: %{
                          application_id: app_id,
                          udv: deviation_approver_udv,
                          udf: deviation_udf_defs_for_form
                        }
                      ],
                      on_new: fn _ctx ->
                        %{
                          action: :new,
                          module_assigns: %{
                            application_id: app_id,
                            udv: deviation_approver_udv,
                            udf: deviation_udf_defs_for_form
                          }
                        }
                      end,
                      on_edit: fn rec, _ctx ->
                        %{
                          action: :edit,
                          module_assigns: %{
                            application_id: app_id,
                            deviations: rec,
                            deviation: rec,
                            udv: deviation_approver_udv,
                            udf: deviation_udf_defs_for_form
                          }
                        }
                      end
                    }
                  }
                ]
              ]
            ]

            [
              [
                "deviation-handling-deviation-" <> deviation_id_str,
                ["text", label],
                content
              ]
            ]
          end
        end

      deviation_handling_encoded =
        deviation_handling_ast |> Macro.to_string() |> Base.encode64()

      task_config = [
        9999,
        stub,
        "Deviation Handling • #{deviation_related_to_title} • #{level_tag}",
        "Review pre-sanction deviation on deviations (event task). Routed from Level.",
        "documentation",
        [maker_role_for_level],
        [["Deviation Handling", deviation_handling_encoded]],
        [],
        "1d",
        %{task_origin: :events, disable_user_actions: false}
      ]

      AssignmentManager.create_task_from_config(
        task_config,
        application,
        stage_name,
        force_task_origin: :events
      )
    else
      {:ok, existing_task}
    end
  end
end
