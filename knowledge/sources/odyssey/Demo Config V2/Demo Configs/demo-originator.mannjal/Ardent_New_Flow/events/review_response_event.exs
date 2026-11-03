# Event contract for a review response or newly raised query/deviation.
# Event name: LOAN_REQUIREMENT_UPDATED
# The reviewer form saves on the shared Loan Requirement record. The guard
# below ignores ordinary maker saves and responds only once reviewer fields exist.

# Reviewer escalation is recorded on the shared Loan Requirement UDF map.
# Resolve it before building the follow-up task so an L1 response can create
# the next approval task instead of being treated as a generic follow-up.
loan_requirement_for_route =
  Map.get(info.application, :loan_requirement) || Map.get(info.application, "loan_requirement")

loan_requirement_for_route =
  if is_list(loan_requirement_for_route), do: List.first(loan_requirement_for_route), else: loan_requirement_for_route

loan_udfd_for_route =
  Map.get(loan_requirement_for_route || %{}, :udfd) ||
    Map.get(loan_requirement_for_route || %{}, "udfd") ||
    %{}

route_value = fn key ->
  value = Map.get(loan_udfd_for_route, key)
  if value in [nil, ""], do: "", else: to_string(value)
end

review_outcome_for_route = route_value.("L1 Review Outcome")
reviewer_recommendation_for_route = route_value.("Reviewer Recommendation")
approval_decision_for_route = route_value.("Approval Decision")
approval_tier_for_route = route_value.("Approval Tier Required")

approval_route =
  cond do
    String.contains?(review_outcome_for_route, "L3") -> :l3
    String.contains?(review_outcome_for_route, "L2") -> :l2
    String.contains?(reviewer_recommendation_for_route, "L3") -> :l3
    String.contains?(reviewer_recommendation_for_route, "L2") -> :l2
    String.downcase(approval_decision_for_route) == "escalate" and String.contains?(approval_tier_for_route, "L3") -> :l3
    String.downcase(approval_decision_for_route) == "escalate" and String.contains?(approval_tier_for_route, "L2") -> :l2
    true -> nil
  end

review_response_submitted? =
  Enum.any?(
    [review_outcome_for_route, reviewer_recommendation_for_route, approval_decision_for_route, approval_tier_for_route],
    &(&1 not in [nil, ""])
  )

if review_response_submitted? do
follow_up_task_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    get2 = fn
      map, atom_key, string_key when is_map(map) -> Map.get(map, atom_key) || Map.get(map, string_key)
      _value, _atom_key, _string_key -> nil
    end

    as_list = fn
      value when is_list(value) -> value
      value when is_map(value) -> [value]
      _ -> []
    end

    format_value = fn
      nil -> "-"
      value when is_binary(value) -> value
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_list(value) -> Enum.map_join(value, ", ", &to_string/1)
      value -> to_string(value)
    end

    loan_requirement =
      get2.(application, :loan_requirement, "loan_requirement")
      |> as_list.()
      |> List.first()

    loan_udfd = get2.(loan_requirement, :udfd, "udfd") || %{}

    summary_records = get2.(application, :summary, "summary") |> as_list.()

    summary_sections =
      summary_records
      |> Enum.filter(fn record ->
        get2.(record, :stage, "stage") in ["Application and Case Preparation", "Credit Review and Decision", "Sanction and Disbursal"]
      end)
      |> Enum.flat_map(fn record ->
        payload = get2.(record, :summary, "summary") || %{}
        get2.(payload, :all, "all") |> as_list.()
      end)

    status_text = fn row ->
      case Enum.at(row, 2) do
        [_, label] -> format_value.(label)
        value -> format_value.(value)
      end
    end

    bre_rows =
      summary_sections
      |> Enum.map(fn section ->
        title = format_value.(get2.(section, :title, "title"))
        data = get2.(section, :data, "data") |> as_list.()
        result_rows = Enum.drop(data, 1)
        counts = Enum.frequencies_by(result_rows, status_text)

        result =
          [{"Pass", Map.get(counts, "Pass", 0)}, {"PASS", Map.get(counts, "PASS", 0)}, {"Fail", Map.get(counts, "Fail", 0)}, {"Incomplete", Map.get(counts, "Incomplete", 0)}]
          |> Enum.reject(fn {_label, count} -> count == 0 end)
          |> Enum.map_join(", ", fn {label, count} -> "#{label}: #{count}" end)

        [title, "#{length(result_rows)} checks (#{if(result == "", do: "no status rows", else: result)})"]
      end)

    bre_rows = if bre_rows == [], do: [["No persisted BRE summary", "Run the relevant stage BRE action before responding."]], else: bre_rows

    check_rows =
      application
      |> get2.(:checks, "checks")
      |> as_list.()
      |> Enum.flat_map(fn check_record ->
        payload = get2.(check_record, :checks, "checks") || %{}

        payload
        |> get2.(:all, "all")
        |> as_list.()
        |> Enum.map(fn check ->
          [
            format_value.(get2.(check, :title, "title")),
            format_value.(get2.(check, :status, "status")),
            format_value.(get2.(check, :required, "required"))
          ]
        end)
      end)

    check_rows = if check_rows == [], do: [["No automated check result", "-", "-"]], else: check_rows

    deviation_rows =
      application
      |> get2.(:deviations, "deviations")
      |> as_list.()
      |> Enum.map(fn deviation ->
        [
          format_value.(get2.(deviation, :type, "type")),
          format_value.(get2.(deviation, :reason, "reason")),
          format_value.(get2.(deviation, :level, "level")),
          format_value.(get2.(deviation, :review_status, "review_status")),
          format_value.(get2.(deviation, :comments, "comments"))
        ]
      end)

    deviation_rows = if deviation_rows == [], do: [["No deviations", "-", "-", "-", "-"]], else: deviation_rows

    status_bucket = fn row ->
      status = row |> status_text.() |> String.downcase()

      cond do
        String.contains?(status, "incomplete") -> "Incomplete"
        String.contains?(status, "fail") -> "Failed"
        String.contains?(status, "pass") -> "Pass"
        true -> "Other"
      end
    end

    summary_result_rows =
      summary_sections
      |> Enum.flat_map(fn section ->
        section
        |> get2.(:data, "data")
        |> as_list.()
        |> Enum.drop(1)
      end)

    status_counts = Enum.frequencies_by(summary_result_rows, status_bucket)

    bre_metric_rows = [
      ["Metric", "Count"],
      ["Total BRE checks", length(summary_result_rows)],
      ["Passed", Map.get(status_counts, "Pass", 0)],
      ["Incomplete", Map.get(status_counts, "Incomplete", 0)],
      ["Failed", Map.get(status_counts, "Failed", 0)]
    ]

    bre_status_chart_rows =
      [
        ["Status", "Count"],
        ["Pass", Map.get(status_counts, "Pass", 0)],
        ["Incomplete", Map.get(status_counts, "Incomplete", 0)],
        ["Failed", Map.get(status_counts, "Failed", 0)]
      ]
      |> Enum.reject(fn [label, count] -> label != "Status" and count == 0 end)

    bre_section_chart_rows =
      summary_sections
      |> Enum.map(fn section ->
        title = format_value.(get2.(section, :title, "title"))
        data = get2.(section, :data, "data") |> as_list.()
        [title, max(length(data) - 1, 0)]
      end)

    bre_section_rows =
      summary_sections
      |> Enum.map(fn section ->
        section_title = format_value.(get2.(section, :title, "title"))
        data = get2.(section, :data, "data") |> as_list.()

        rows =
          data
          |> Enum.drop(1)
          |> Enum.filter(fn row -> status_bucket.(row) in ["Incomplete", "Failed"] end)
          |> Enum.map(fn row ->
            [
              format_value.(Enum.at(row, 0)),
              format_value.(Enum.at(row, 1)),
              status_bucket.(row),
              format_value.(Enum.at(row, 4))
            ]
          end)

        if rows == [], do: nil, else: {section_title, rows}
      end)
      |> Enum.reject(&is_nil/1)

    app_id = get2.(application, :id, "id")

    deviation_udf_defs = [
      %{"name" => "type", "type" => "options", "prompt" => "Select deviation type", "options" => ["ELIGIBILITY ASSESSMENT", "KYC & DOCS", "CREDIT & BANKING", "PROGRAM ASSESSMENT", "MANDATORY CHECKS"]},
      %{"name" => "reason", "type" => "options", "prompt" => "Select the BRE check this deviation relates to", "options" => ["Constitution Eligible", "Business Registration", "Business Vintage", "Business Stability", "Premises Ownership", "Catchment Distance", "Minimum Turnover", "Negative / Caution List", "CIBIL Score", "Commercial CMR", "FOIR Cap", "Other"]},
      %{"name" => "comments", "type" => "text"},
      %{"name" => "level", "type" => "options", "prompt" => "Select level", "options" => ["L1 – AGM", "L2 – Director", "L3 – MD"]}
    ]

    deviation_udv = fn changeset ->
      existing_udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}
      Ecto.Changeset.put_change(changeset, :udfd, Map.put(existing_udfd, "scope", "pre_sanction"))
    end

    deviation_layout = [
      ["type", "Deviation Type", ["options", ["ELIGIBILITY ASSESSMENT", "KYC & DOCS", "CREDIT & BANKING", "PROGRAM ASSESSMENT", "MANDATORY CHECKS"]]],
      ["reason", "Deviation Related to", ["options", ["Constitution Eligible", "Business Registration", "Business Vintage", "Business Stability", "Premises Ownership", "Catchment Distance", "Minimum Turnover", "Negative / Caution List", "CIBIL Score", "Commercial CMR", "FOIR Cap", "Other"]]],
      ["comments", "Deviation[Description]", "text"],
      ["level", "Level", ["options", ["L1 – AGM", "L2 – Director", "L3 – MD"]]],
      ["attachments", "Attachments", "files"]
    ]

    deviation_records = get2.(application, :deviations, "deviations") |> as_list.()

    deviation_action_form = [
      "table_form",
      %{
        title: "Deviation Action Form",
        records: deviation_records,
        row_id: fn rec -> (get2.(rec, :id, "id") || :new) |> to_string() end,
        columns: [
          %{label: "Type", render: fn rec -> format_value.(get2.(rec, :type, "type")) end},
          %{label: "Related to", render: fn rec -> format_value.(get2.(rec, :reason, "reason")) end},
          %{label: "Level", render: fn rec -> format_value.(get2.(rec, :level, "level")) end},
          %{label: "Status", render: fn rec -> format_value.(get2.(rec, :review_status, "review_status")) end}
        ],
        form: %{
          action_form: [target_module: DashWeb.DeviationsLive.FormComponent, inner_id: "review-deviation-action-" <> to_string(app_id || :new), layout_key: "deviations", layout: deviation_layout, module_assigns: %{application_id: app_id, udv: deviation_udv, udf: deviation_udf_defs}],
          on_new: fn _ctx -> %{action: :new, module_assigns: %{application_id: app_id, udv: deviation_udv, udf: deviation_udf_defs}} end,
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: app_id, deviations: rec, deviation: rec, udv: deviation_udv, udf: deviation_udf_defs}} end
        }
      }
    ]

    product_record = get2.(application, :product, "product")
    product_id = get2.(product_record, :id, "id") || get2.(application, :product_id, "product_id")

    insights_path = if product_id && app_id, do: "/products/#{product_id}/applications/#{app_id}?subject=summary", else: nil
    bre_status_link = fn status ->
      if insights_path, do: ["button_link", status, insights_path], else: ["text", status]
    end

    bre_section_tables =
      case bre_section_rows do
        [] -> [["table", ["Failed & Incomplete BRE Objects", [["BRE / Action", "Status", "Policy Reference"], ["No failed or incomplete BRE objects", "-", "-"]]]]]
        sections ->
          Enum.map(sections, fn {section_title, rows} ->
            ["table", [section_title, [["BRE / Action", "Status", "Policy Reference"] | Enum.map(rows, fn [action, _result, status, policy] -> [action, bre_status_link.(status), policy] end)]]]
          end)
      end

    deviation_signal_rows =
      bre_section_rows
      |> Enum.flat_map(fn {section_title, rows} -> Enum.map(rows, fn [action, _result, status, policy] -> [section_title, action, status, policy] end) end)
    deviation_signal_rows = if deviation_signal_rows == [], do: [["No BRE deviation signals", "-", "-", "-"]], else: deviation_signal_rows

    action_label = fn
      ["form", label | _] -> format_value.(label)
      ["button_link", label | _] -> format_value.(label)
      ["text", label | _] -> format_value.(label)
      value -> format_value.(value)
    end

    triggered_deviation_rows =
      summary_sections
      |> Enum.filter(fn section -> String.upcase(format_value.(get2.(section, :title, "title"))) == "TRIGGERED DEVIATIONS" end)
      |> Enum.flat_map(fn section -> get2.(section, :data, "data") |> as_list.() |> Enum.drop(1) end)
      |> Enum.map(fn row ->
        [
          format_value.(Enum.at(row, 0)),
          format_value.(Enum.at(row, 1)),
          status_text.(row),
          action_label.(Enum.at(row, 3)),
          format_value.(Enum.at(row, 4))
        ]
      end)

    triggered_deviation_rows = if triggered_deviation_rows == [], do: [["No triggered deviations", "-", "Pass", "-", "-"]], else: triggered_deviation_rows

    follow_up_udf_defs = [
      %{
        "name" => "Response Outcome",
        "type" => "options",
        "prompt" => "Select the response outcome",
        "options" => ["Resolved", "Return for Clarification", "Escalate", "Reject"]
      },
      %{"name" => "Response Date", "type" => "date"},
      %{"name" => "Response Comments", "type" => "text"}
    ]

    follow_up_layout = [["udfd", "Review Follow-up", "udf"]]

    form = [
      "table_form",
      %{
        title: "Review Follow-up",
        records: if(loan_requirement, do: [loan_requirement], else: []),
        row_id: fn rec -> (Map.get(rec, :id) || Map.get(rec, "id") || :new) |> to_string() end,
        columns: [
          %{label: "Response Outcome", render: fn rec ->
            udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            Map.get(udfd, "Response Outcome") || "Pending"
          end},
          %{label: "Response Date", render: fn rec ->
            udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            Map.get(udfd, "Response Date") || "-"
          end},
          %{label: "Response Comments", render: fn rec ->
            udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            Map.get(udfd, "Response Comments") || "-"
          end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.LoanRequirementLive.FormComponent,
            inner_id: "review-follow-up-" <> to_string(Map.get(application, :id) || Map.get(application, "id") || :new),
            layout_key: "loan_requirement",
            module_assigns: %{
              application_id: Map.get(application, :id) || Map.get(application, "id"),
              udf: follow_up_udf_defs,
              user_layout: follow_up_layout
            }
          ],
          on_edit: fn rec, _ctx ->
            %{
              action: :edit,
              module_assigns: %{
                application_id: Map.get(application, :id) || Map.get(application, "id"),
                loan_requirement: rec,
                udf: follow_up_udf_defs,
                user_layout: follow_up_layout
              }
            }
          end
        }
      }
    ]

    [
      [
        "review-follow-up-context",
        ["text", "Review Follow-up Context"],
        [
          "tabs",
          [
            ["previous-stage", ["text", "Previous Stage & Maker Submission"], ["table", ["Previous Recommendation", [["Field", "Value"], ["Maker Recommendation", format_value.(Map.get(loan_udfd, "Maker Recommendation"))], ["Maker Comments", format_value.(Map.get(loan_udfd, "Maker Recommendation Comments"))], ["Next Approval Level", format_value.(Map.get(loan_udfd, "Next Approval Level"))]]]]],
            ["bre-insights", ["text", "BRE Insights"], ["multi", bre_section_tables]],
            ["deviations", ["text", "Deviation Summary"], ["multi", [
              ["text", "BRE deviation signals are mirrored below. Use the separate action form to raise or edit a deviation."],
              deviation_action_form,
              ["table", ["TRIGGERED DEVIATIONS", [["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"] | triggered_deviation_rows]]],
              ["table", ["Current Deviation Snapshot", [["Type", "Related to", "Level", "Status", "Comments"] | deviation_rows]]]
            ]]]
          ]
        ]
      ]
    ]
  end
end

follow_up_task_encoded = follow_up_task_ast |> Macro.to_string() |> Base.encode64()

# Routed L2/L3 approval tasks use the same persisted approval fields as the
# static L1 cockpit, but are created only for the selected escalation path.
routed_approval_task_ast = quote do
  fn application, _user ->
    get2 = fn
      map, atom_key, string_key when is_map(map) -> Map.get(map, atom_key) || Map.get(map, string_key)
      _value, _atom_key, _string_key -> nil
    end

    as_list = fn
      value when is_list(value) -> value
      value when is_map(value) -> [value]
      _ -> []
    end

    format_value = fn
      nil -> "-"
      value when is_binary(value) -> value
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_list(value) -> Enum.map_join(value, ", ", fn item -> if is_map(item), do: "Available", else: to_string(item) end)
      value when is_map(value) -> "Available"
      value -> to_string(value)
    end

    loan_requirement =
      Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement")

    loan_requirement =
      if is_list(loan_requirement), do: List.first(loan_requirement), else: loan_requirement

    approval_udf_defs = [
      %{
        "name" => "Reviewer Recommendation",
        "type" => "options",
        "prompt" => "Select the reviewer recommendation",
        "options" => ["Proceed to Sanction", "Escalate to L2", "Escalate to L3", "Return for Clarification", "Decline"]
      },
      %{"name" => "Reviewer Recommendation Date", "type" => "date"},
      %{"name" => "Reviewer Recommendation Comments", "type" => "text"},
      %{
        "name" => "Approval Decision",
        "type" => "options",
        "prompt" => "Select the approval decision",
        "options" => ["Approve", "Approve with Conditions", "Return for Clarification", "Escalate", "Reject"]
      },
      %{
        "name" => "Approval Tier Required",
        "type" => "options",
        "prompt" => "Select the approval tier required",
        "options" => ["L2", "L3", "Not Applicable"]
      },
      %{"name" => "Approval Decision Date", "type" => "date"},
      %{"name" => "Approver Name", "type" => "text"},
      %{"name" => "Approval Comments", "type" => "text"}
    ]

    approval_layout = [["udfd", "Reviewer Recommendation & Approval", "udf"]]
    application_id = Map.get(application, :id) || Map.get(application, "id")

    product_record = Map.get(application, :product) || Map.get(application, "product") || %{}
    product_id = Map.get(product_record, :id) || Map.get(product_record, "id") || Map.get(application, :product_id) || Map.get(application, "product_id")

    deviation_rows =
      case Map.get(application, :deviations) || Map.get(application, "deviations") do
        records when is_list(records) -> records
        record when is_map(record) -> [record]
        _ -> []
      end
      |> Enum.map(fn deviation ->
        get = fn atom_key, string_key -> Map.get(deviation, atom_key) || Map.get(deviation, string_key) || "-" end
        [get.(:type, "type"), get.(:reason, "reason"), get.(:level, "level"), get.(:review_status, "review_status"), get.(:comments, "comments")]
      end)

    deviation_rows = if deviation_rows == [], do: [["No deviations", "-", "-", "-", "-"]], else: deviation_rows

    deviation_udf_defs = [
      %{"name" => "type", "type" => "options", "prompt" => "Select deviation type", "options" => ["ELIGIBILITY ASSESSMENT", "KYC & DOCS", "CREDIT & BANKING", "PROGRAM ASSESSMENT", "MANDATORY CHECKS"]},
      %{"name" => "reason", "type" => "options", "prompt" => "Select the BRE check this deviation relates to", "options" => ["Constitution Eligible", "Business Registration", "Business Vintage", "Business Stability", "Premises Ownership", "Catchment Distance", "Minimum Turnover", "Negative / Caution List", "CIBIL Score", "Commercial CMR", "FOIR Cap", "Other"]},
      %{"name" => "comments", "type" => "text"},
      %{"name" => "level", "type" => "options", "prompt" => "Select level", "options" => ["L1 – AGM", "L2 – Director", "L3 – MD"]}
    ]

    deviation_udv = fn changeset ->
      existing_udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}
      Ecto.Changeset.put_change(changeset, :udfd, Map.put(existing_udfd, "scope", "pre_sanction"))
    end

    deviation_layout = [
      ["type", "Deviation Type", ["options", ["ELIGIBILITY ASSESSMENT", "KYC & DOCS", "CREDIT & BANKING", "PROGRAM ASSESSMENT", "MANDATORY CHECKS"]]],
      ["reason", "Deviation Related to", ["options", ["Constitution Eligible", "Business Registration", "Business Vintage", "Business Stability", "Premises Ownership", "Catchment Distance", "Minimum Turnover", "Negative / Caution List", "CIBIL Score", "Commercial CMR", "FOIR Cap", "Other"]]],
      ["comments", "Deviation[Description]", "text"],
      ["level", "Level", ["options", ["L1 – AGM", "L2 – Director", "L3 – MD"]]],
      ["attachments", "Attachments", "files"]
    ]

    deviation_records = get2.(application, :deviations, "deviations") |> as_list.()

    deviation_action_form = [
      "table_form",
      %{
        title: "Deviation Action Form",
        records: deviation_records,
        row_id: fn rec -> (get2.(rec, :id, "id") || :new) |> to_string() end,
        columns: [
          %{label: "Type", render: fn rec -> format_value.(get2.(rec, :type, "type")) end},
          %{label: "Related to", render: fn rec -> format_value.(get2.(rec, :reason, "reason")) end},
          %{label: "Level", render: fn rec -> format_value.(get2.(rec, :level, "level")) end},
          %{label: "Status", render: fn rec -> format_value.(get2.(rec, :review_status, "review_status")) end}
        ],
        form: %{
          action_form: [target_module: DashWeb.DeviationsLive.FormComponent, inner_id: "routed-deviation-action-" <> to_string(application_id || :new), layout_key: "deviations", layout: deviation_layout, module_assigns: %{application_id: application_id, udv: deviation_udv, udf: deviation_udf_defs}],
          on_new: fn _ctx -> %{action: :new, module_assigns: %{application_id: application_id, udv: deviation_udv, udf: deviation_udf_defs}} end,
          on_edit: fn rec, _ctx -> %{action: :edit, module_assigns: %{application_id: application_id, deviations: rec, deviation: rec, udv: deviation_udv, udf: deviation_udf_defs}} end
        }
      }
    ]

    summary_sections =
      application
      |> get2.(:summary, "summary")
      |> as_list.()
      |> Enum.flat_map(fn record ->
        payload = get2.(record, :summary, "summary") || %{}
        get2.(payload, :all, "all") |> as_list.()
      end)

    action_label = fn
      ["form", label | _] -> format_value.(label)
      ["button_link", label | _] -> format_value.(label)
      ["text", label | _] -> format_value.(label)
      value -> format_value.(value)
    end

    status_label = fn row ->
      case Enum.at(row, 2) do
        [_, label] -> format_value.(label)
        value -> format_value.(value)
      end
    end

    triggered_deviation_rows =
      summary_sections
      |> Enum.filter(fn section -> String.upcase(format_value.(get2.(section, :title, "title"))) == "TRIGGERED DEVIATIONS" end)
      |> Enum.flat_map(fn section -> get2.(section, :data, "data") |> as_list.() |> Enum.drop(1) end)
      |> Enum.map(fn row -> [format_value.(Enum.at(row, 0)), format_value.(Enum.at(row, 1)), status_label.(row), action_label.(Enum.at(row, 3)), format_value.(Enum.at(row, 4))] end)

    triggered_deviation_rows = if triggered_deviation_rows == [], do: [["No triggered deviations", "-", "Pass", "-", "-"]], else: triggered_deviation_rows

    form = [
      "table_form",
      %{
        title: "Reviewer Recommendation & Approval",
        records: if(loan_requirement, do: [loan_requirement], else: []),
        row_id: fn rec -> (Map.get(rec, :id) || Map.get(rec, "id") || :new) |> to_string() end,
        columns: [
          %{label: "Reviewer Recommendation", render: fn rec ->
            udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            Map.get(udfd, "Reviewer Recommendation") || "Pending"
          end},
          %{label: "Approval Decision", render: fn rec ->
            udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            Map.get(udfd, "Approval Decision") || "Pending"
          end},
          %{label: "Approval Tier", render: fn rec ->
            udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            Map.get(udfd, "Approval Tier Required") || "-"
          end},
          %{label: "Approver", render: fn rec ->
            udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            Map.get(udfd, "Approver Name") || "-"
          end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.LoanRequirementLive.FormComponent,
            inner_id: "routed-escalation-approval-" <> to_string(application_id || :new),
            layout_key: "loan_requirement",
            module_assigns: %{
              application_id: application_id,
              udf: approval_udf_defs,
              user_layout: approval_layout
            }
          ],
          on_edit: fn rec, _ctx ->
            %{
              action: :edit,
              module_assigns: %{
                application_id: application_id,
                loan_requirement: rec,
                udf: approval_udf_defs,
                user_layout: approval_layout
              }
            }
          end
        }
      }
    ]

    [["routed-escalation-approval", ["text", "Reviewer Recommendation & Approval"], ["multi", [
      ["text", "Review the maker or preceding approver's work, record your recommendation, then complete the routed approval decision."],
      form,
      ["text", "Deviation Summary"],
      ["text", "BRE deviation signals are mirrored below. Use the separate action form to raise or edit a deviation."],
      deviation_action_form,
      ["table", ["TRIGGERED DEVIATIONS", [["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"] | triggered_deviation_rows]]],
      ["table", ["Current Deviation Snapshot", [["Type", "Related to", "Level", "Status", "Comments"] | deviation_rows]]]
    ]]]]
  end
end

routed_approval_task_encoded = routed_approval_task_ast |> Macro.to_string() |> Base.encode64()

if approval_route in [:l2, :l3] do
  {approval_stub, approval_role, approval_title} =
    case approval_route do
      :l3 -> {"credit_review_approval_l3", "maker:role:l3_approver", "L3 Approval"}
      :l2 -> {"credit_review_approval_l2", "maker:role:l2_approver", "L2 Approval"}
    end

  task_config = [
    1,
    approval_stub <> "**",
    approval_title,
    "Review the escalated approval recommendation and record the decision.",
    "approval",
    [approval_role],
    [["Routed Escalation Approval", routed_approval_task_encoded]],
    [],
    "1d",
    %{task_origin: :events, disable_user_actions: false}
  ]

  {:ok, _task} =
    Dash.Applications.AssignmentManager.ensure_event_task_from_config(
      task_config,
      info.application,
      "Credit Review and Decision"
    )
else
  task_config = [
    1,
    "review_follow_up**",
    "Review Follow-up",
    "Resolve a returned case, query response, or additional deviation raised during review.",
    "approval",
    ["maker:role:ubl_maker", "checker:role:ubl_checker"],
    [["Review Follow-up Context", follow_up_task_encoded]],
    [],
    "1d",
    %{task_origin: :events, disable_user_actions: false}
  ]

  {:ok, _task} =
    Dash.Applications.AssignmentManager.ensure_event_task_from_config(
      task_config,
      info.application,
      "Credit Review and Decision"
    )
end

  info
else
  info
end
