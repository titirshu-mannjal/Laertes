# Event contract for the maker's recommendation submission.
# The maker form persists the selected approval level on loan_requirement.udfd;
# this event creates the selected approval task and Overall Application Review.
# Event name: LOAN_REQUIREMENT_UPDATED
#
# The loan requirement FormComponent emits LOAN_REQUIREMENT_UPDATED after a
# successful save. Route only when the maker recommendation fields are present;
# ordinary loan-requirement edits must not create approval tasks.

loan_requirement_for_event =
  Map.get(info.application, :loan_requirement) || Map.get(info.application, "loan_requirement")

loan_requirement_for_event =
  if is_list(loan_requirement_for_event), do: List.first(loan_requirement_for_event), else: loan_requirement_for_event

event_udfd =
  Map.get(loan_requirement_for_event || %{}, :udfd) ||
    Map.get(loan_requirement_for_event || %{}, "udfd") || %{}

maker_recommendation =
  Map.get(event_udfd, "Maker Recommendation") || Map.get(event_udfd, :"Maker Recommendation")

reviewer_recommendation =
  Map.get(event_udfd, "L3 Recommendation") || Map.get(event_udfd, :"L3 Recommendation") ||
    Map.get(event_udfd, "L2 Recommendation") || Map.get(event_udfd, :"L2 Recommendation") ||
    Map.get(event_udfd, "L1 Recommendation") || Map.get(event_udfd, :"L1 Recommendation") ||
    Map.get(event_udfd, "Reviewer Recommendation") || Map.get(event_udfd, :"Reviewer Recommendation")

if maker_recommendation in [nil, "", "Pending"] do
  info
else

loan_requirement =
  Map.get(info.application, :loan_requirement) || Map.get(info.application, "loan_requirement")

loan_requirement = if is_list(loan_requirement), do: List.first(loan_requirement), else: loan_requirement
udfd = Map.get(loan_requirement || %{}, :udfd) || Map.get(loan_requirement || %{}, "udfd") || %{}

next_level = Map.get(udfd, "Next Approval Level") || "L1 - Manager"

reviewer_route =
  cond do
    String.contains?(to_string(reviewer_recommendation || ""), "L3") -> "L3 - Senior Approver"
    String.contains?(to_string(reviewer_recommendation || ""), "L2") -> "L2 - Credit Approver"
    true -> nil
  end

task_level = reviewer_route || next_level

# Start the durable credit-review routing workflow for this recommendation.
# The approval task is still created below so the reviewer has a task to work;
# the workflow owns the route and waits for the reviewer response.
orchestrator = Dash.Automation.Workflows.Orchestrator
application_id = Map.get(info.application, :id) || Map.get(info.application, "id")
run_stub = "credit-review-routing-" <> to_string(application_id)

workflow_inputs = %{
  "recommendation_level" => next_level,
  "recommendation" => Map.get(udfd, "Maker Recommendation") || "Pending",
  "has_deviations" => (Map.get(info.application, :deviations) || Map.get(info.application, "deviations") || []) != []
}

if reviewer_route == nil do
  case orchestrator.get_latest_run("credit_review_routing", application_id, run_stub, orchestrator: orchestrator) do
    {:ok, _run} -> :ok
    _ ->
      orchestrator.create_workflow_run(
        %{
          workflow_stub: "credit_review_routing",
          application_id: application_id,
          stub: run_stub,
          inputs: workflow_inputs,
          instance: orchestrator.local_instance_id()
        },
        orchestrator: orchestrator
      )
  end
end

{approval_stub, approval_role, approval_title} =
  cond do
    String.starts_with?(next_level, "L3") ->
      {"credit_review_approval_l3**", "maker:role:l3_approver", "L3 Approval"}

    String.starts_with?(next_level, "L2") ->
      {"credit_review_approval_l2**", "maker:role:l2_approver", "L2 Approval"}

    true ->
      {"credit_review_approval_l1**", "maker:role:l1_approver", "L1 Approval"}
  end

# Event-created approval tasks need their own action view because they are not
# backed by the static UDC stage list. Keep the handoff read-only and expose
# only the decision fields for the routed approval level.
approval_task_ast = quote do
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
      value when is_list(value) ->
        Enum.map_join(value, ", ", fn item ->
          if is_map(item), do: inspect(item), else: to_string(item)
        end)
      value when is_map(value) -> inspect(value)
      value -> to_string(value)
    end

    loan_record =
      application
      |> get2.(:loan_requirement, "loan_requirement")
      |> as_list.()
      |> List.first()

    loan_udfd = get2.(loan_record, :udfd, "udfd") || %{}

    check_rows =
      application
      |> get2.(:checks, "checks")
      |> as_list.()
      |> Enum.flat_map(fn check_record ->
        check_payload = get2.(check_record, :checks, "checks") || %{}

        check_payload
        |> get2.(:all, "all")
        |> as_list.()
        |> Enum.map(fn check ->
          [
            format_value.(get2.(check, :title, "title")),
            format_value.(get2.(check, :status, "status"))
          ]
        end)
      end)

    check_rows = if check_rows == [], do: [["No automated check result", "-"]], else: check_rows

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

    bre_rows = if bre_rows == [], do: [["No persisted BRE summary", "Run the Eligibility Check / BRE action before review."]], else: bre_rows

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

    deviation_rows =
      application
      |> get2.(:deviations, "deviations")
      |> as_list.()
      |> Enum.map(fn deviation ->
        [
          format_value.(get2.(deviation, :reason, "reason")),
          format_value.(get2.(deviation, :level, "level")),
          format_value.(get2.(deviation, :review_status, "review_status")),
          format_value.(get2.(deviation, :comments, "comments"))
        ]
      end)

    deviation_rows = if deviation_rows == [], do: [["No deviations", "-", "-", "-"]], else: deviation_rows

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
    product_record = get2.(application, :product, "product")
    product_id = get2.(product_record, :id, "id") || get2.(application, :product_id, "product_id")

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
          action_form: [
            target_module: DashWeb.DeviationsLive.FormComponent,
            inner_id: "approval-deviation-action-" <> to_string(app_id || :new),
            layout_key: "deviations",
            layout: deviation_layout,
            module_assigns: %{application_id: app_id, udv: deviation_udv, udf: deviation_udf_defs}
          ],
          on_new: fn _ctx ->
            %{action: :new, module_assigns: %{application_id: app_id, udv: deviation_udv, udf: deviation_udf_defs}}
          end,
          on_edit: fn rec, _ctx ->
            %{action: :edit, module_assigns: %{application_id: app_id, deviations: rec, deviation: rec, udv: deviation_udv, udf: deviation_udf_defs}}
          end
        }
      }
    ]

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

    triggered_deviation_rows =
      if triggered_deviation_rows == [], do: [["No triggered deviations", "-", "Pass", "-", "-"]], else: triggered_deviation_rows

    approval_level = unquote(task_level)
    approval_prefix = if String.starts_with?(approval_level, "L3"), do: "L3", else: if(String.starts_with?(approval_level, "L2"), do: "L2", else: "L1")
    prior_prefix = if approval_prefix == "L3", do: "L2", else: "L1"
    prior_recommendation = if prior_prefix == "L1", do: Map.get(loan_udfd, "Reviewer Recommendation"), else: Map.get(loan_udfd, prior_prefix <> " Recommendation")
    prior_comments = if prior_prefix == "L1", do: Map.get(loan_udfd, "Reviewer Recommendation Comments"), else: Map.get(loan_udfd, prior_prefix <> " Recommendation Comments")

    summary_rows = [
      [prior_prefix <> " recommendation", format_value.(prior_recommendation)],
      ["Routed to", approval_prefix <> " Approval"],
      [prior_prefix <> " comments", format_value.(prior_comments)],
      ["Eligibility/BRE", "See persisted BRE Insights summary below"]
    ]

    approval_udf_defs = [
      %{
        "name" => approval_prefix <> " Recommendation",
        "type" => "options",
        "prompt" => "Select the " <> approval_prefix <> " recommendation",
        "options" => if(approval_prefix == "L2", do: ["Proceed to Sanction", "Escalate to L3", "Return for Clarification", "Decline"], else: ["Proceed to Sanction", "Escalate to L2", "Escalate to L3", "Return for Clarification", "Decline"])
      },
      %{"name" => approval_prefix <> " Recommendation Date", "type" => "date"},
      %{"name" => approval_prefix <> " Recommendation Comments", "type" => "text"},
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
        "options" => ["L1", "L2", "L3", "Not Applicable"]
      },
      %{"name" => "Approval Decision Date", "type" => "date"},
      %{"name" => "Approver Name", "type" => "text"},
      %{"name" => "Approval Comments", "type" => "text"}
    ]

    approval_layout = [["udfd", "Reviewer Recommendation & Approval", "udf"]]

    form = [
      "table_form",
      %{
        title: approval_prefix <> " Recommendation & Approval",
        records: if(loan_record, do: [loan_record], else: []),
        row_id: fn rec -> (Map.get(rec, :id) || Map.get(rec, "id") || :new) |> to_string() end,
        columns: [
          %{label: approval_prefix <> " Recommendation", render: fn rec ->
            udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            Map.get(udfd, approval_prefix <> " Recommendation") || "Pending"
          end},
          %{label: "Approval Decision", render: fn rec ->
            udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            Map.get(udfd, "Approval Decision") || "Pending"
          end},
          %{label: "Approver", render: fn rec ->
            udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            Map.get(udfd, "Approver Name") || "-"
          end},
          %{label: "Decision Date", render: fn rec ->
            udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
            Map.get(udfd, "Approval Decision Date") || "-"
          end}
        ],
        form: %{
          action_form: [
            target_module: DashWeb.LoanRequirementLive.FormComponent,
            inner_id: "routed-approval-" <> to_string(Map.get(application, :id) || Map.get(application, "id") || :new),
            layout_key: "loan_requirement",
            module_assigns: %{application_id: Map.get(application, :id) || Map.get(application, "id"), udf: approval_udf_defs, user_layout: approval_layout}
          ],
          on_edit: fn rec, _ctx ->
            %{action: :edit, module_assigns: %{application_id: Map.get(application, :id) || Map.get(application, "id"), loan_requirement: rec, udf: approval_udf_defs, user_layout: approval_layout}}
          end
        }
      }
    ]

    [
      [
        "routed-approval",
        ["text", "Routed Approval Context"],
        [
          "tabs",
          [
            ["previous-stage", ["text", "Previous Stage Handoff"], ["table", [prior_prefix <> " to " <> approval_prefix <> " Handoff", [["Field", "Value"] | summary_rows]]]],
            ["review-decision", ["text", approval_prefix <> " Recommendation & Approval"], ["multi", [
              ["text", "Record your recommendation and approval decision before completing this task."],
              form
            ]]],
            ["bre-insights", ["text", "BRE Insights"], ["multi", bre_section_tables]],
            ["deviations", ["text", "Deviation Summary"], ["multi", [
              ["text", "Record your reviewer recommendation and approval decision above. Raise or edit a policy deviation here; BRE results remain read-only."],
              deviation_action_form,
              ["table", ["TRIGGERED DEVIATIONS", [["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"] | triggered_deviation_rows]]],
              ["table", ["Current Deviation Snapshot", [["Related to", "Level", "Status", "Comments"] | deviation_rows]]]
            ]]]
          ]
        ]
      ]
    ]
  end
end

approval_task_encoded = approval_task_ast |> Macro.to_string() |> Base.encode64()

# Overall Application Review is event-created so Credit Review and Decision has
# no static task that can appear for the wrong approval tier. It provides a
# read-only review of the maker's captured data, grouped by the five Stage 1
# preparation areas.
overall_review_task_ast = quote do
  fn application, _user ->
    present_value? = fn value ->
      cond do
        is_nil(value) -> false
        is_binary(value) -> String.trim(value) not in ["", "-"]
        is_list(value) -> value != []
        is_map(value) -> map_size(value) > 0
        true -> true
      end
    end

    normalize_field_name = fn key ->
      key
      |> to_string()
      |> String.replace("_", " ")
      |> String.split()
      |> Enum.map_join(" ", &String.capitalize/1)
    end

    map_value = fn map ->
      map
      |> Enum.reject(fn {key, value} ->
        to_string(key) in ["__struct__", "id", "application_id", "inserted_at", "updated_at"] or
          not present_value?.(value)
      end)
      |> Enum.take(6)
      |> Enum.map_join(" · ", fn {key, value} ->
        rendered =
          cond do
            is_map(value) or is_list(value) -> "available"
            is_nil(value) -> "-"
            true -> to_string(value)
          end

        "#{normalize_field_name.(key)}: #{rendered}"
      end)
    end

    format_value = fn
      nil -> "-"
      value when is_binary(value) -> value
      value when is_boolean(value) -> to_string(value)
      value when is_number(value) -> to_string(value)
      value when is_list(value) ->
        Enum.map_join(value, ", ", fn item ->
          if is_map(item), do: map_value.(item), else: to_string(item)
        end)
      value when is_map(value) -> map_value.(value)
      value -> to_string(value)
    end

    as_list = fn
      value when is_list(value) -> value
      value when is_map(value) -> [value]
      _ -> []
    end

    get_entity = fn record, key -> Map.get(record, key) || Map.get(record, Atom.to_string(key)) end

    entity_records = fn key ->
      direct_records = get_entity.(application, key) |> as_list.()
      parent_records = [:sole_proprietorships, :partnership_firms, :companies]
      nested_records =
        parent_records
        |> Enum.flat_map(fn parent_key ->
          get_entity.(application, parent_key)
          |> as_list.()
          |> Enum.flat_map(fn parent -> get_entity.(parent, key) |> as_list.() end)
        end)
      direct_records ++ nested_records
    end

    record_rows = fn record ->
      udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
      scalar_rows =
        record
        |> Map.to_list()
        |> Enum.reject(fn {key, value} ->
          key_text = to_string(key)

          key_text in ["__struct__", "id", "application_id", "inserted_at", "updated_at", "udfd"] or
            String.ends_with?(key_text, "_id") or is_map(value) or is_list(value) or
            not present_value?.(value)
        end)
        |> Enum.map(fn {key, value} -> [normalize_field_name.(key), format_value.(value)] end)

      udf_rows =
        udfd
        |> Map.to_list()
        |> Enum.reject(fn {_key, value} -> not present_value?.(value) end)
        |> Enum.map(fn {key, value} -> [normalize_field_name.(key), format_value.(value)] end)

      scalar_rows ++ udf_rows
    end

    form_table = fn {label, key} ->
      records = entity_records.(key)
      rows = records |> Enum.flat_map(&record_rows.(&1))
      rows = if rows == [], do: [["No data captured", "-"]], else: rows
      ["table", [label, [["Field", "Value"] | rows]]]
    end

    tab = fn {tab_id, tab_label, forms} ->
      [tab_id, ["text", tab_label], ["multi", Enum.map(forms, form_table)]]
    end

    tabs = [
      tab.(
        {"crm-validation", "CRM Validation & Case Preparation", [
          {"Loan Requirement", :loan_requirement},
          {"Borrower Details", :sole_proprietorships},
          {"Ownership Information", :sole_proprietorship_ownership_info},
          {"KYC / KYB", :sole_proprietorship_kyc_info},
          {"Business Details", :sole_proprietorship_business_info},
          {"Business Address", :sole_proprietorship_office_address},
          {"Partnership Details", :partnership_firm_business_info},
          {"Company Details", :company_business_info}
        ]}
      ),
      tab.(
        {"bureau-credit", "Bureau Pull & Credit History", [
          {"Sole Proprietorship Credit Information", :sole_proprietorship_credit_info},
          {"Partnership Credit Information", :partnership_firm_credit_info},
          {"Company Credit Information", :company_credit_info},
          {"Existing Loans", :sole_proprietorship_existing_loans},
          {"Partnership / Company Credit", :partnership_firm_credit_info}
        ]}
      ),
      tab.(
        {"banking-analysis", "Banking Analysis", [
          {"Bank Accounts", :sole_proprietorship_bank_accounts},
          {"Banking Analysis", :sole_proprietorship_banking_analysis},
          {"Banking Analysis Breakdowns", :sole_proprietorship_banking_analysis_breakdowns},
          {"Partnership / Company Banking", :partnership_firm_banking_analysis},
          {"Company Bank Accounts", :company_bank_accounts}
        ]}
      ),
      tab.(
        {"financials-income", "Financials & Income", [
          {"ITR & Financials", :sole_proprietorship_itr_and_financials},
          {"Financial Information", :sole_proprietorship_financial_info},
          {"Profit & Loss", :sole_proprietorship_profit_and_loss_accounts},
          {"Balance Sheet", :sole_proprietorship_balance_sheet},
          {"Cash Flow", :sole_proprietorship_cash_flow_statement},
          {"Income Sources", :sole_proprietorship_income_sources},
          {"Assets", :sole_proprietorship_assets},
          {"Liabilities", :sole_proprietorship_liabilities},
          {"GST Returns", :sole_proprietorship_gst},
          {"Partnership / Company Financials", :partnership_firm_financial_info}
        ]}
      ),
      tab.(
        {"verification-pd", "Verification & PD", [
          {"Verification Details", :sole_proprietorship_verification_details},
          {"PD Details", :pd},
          {"Partnership Verification", :partnership_firm_verification_details},
          {"Company Verification", :company_verification_details}
        ]}
      )
    ]

    [["overall-application-review", ["text", "Overall Application Review"], ["tabs", tabs]]]
  end
end

overall_review_task_encoded = overall_review_task_ast |> Macro.to_string() |> Base.encode64()

if reviewer_route != nil do
  {escalation_stub, escalation_role, escalation_title} =
    if String.starts_with?(reviewer_route, "L3") do
      {"credit_review_approval_l3**", "maker:role:l3_approver", "L3 Approval"}
    else
      {"credit_review_approval_l2**", "maker:role:l2_approver", "L2 Approval"}
    end

  escalation_task_config = [
    3,
    escalation_stub,
    escalation_title,
    "Review the escalated approval recommendation and record the decision.",
    "approval",
    [escalation_role],
    [["Routed Approval", approval_task_encoded]],
    [],
    "1d",
    %{task_origin: :events, disable_user_actions: false}
  ]

  {:ok, _task} =
    Dash.Applications.AssignmentManager.ensure_event_task_from_config(
      escalation_task_config,
      info.application,
      "Credit Review and Decision"
    )
else
  task_config = [
    1,
    approval_stub,
    approval_title,
    "Review the maker recommendation, eligibility result, deviations, evidence, and open queries; record the approval decision.",
    "approval",
    [approval_role],
    [["Routed Approval", approval_task_encoded]],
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

  overall_review_task_config = [
    2,
    "overall_application_review**",
    "Overall Application Review",
    "Open the complete application evidence when deeper review is required after checking the recommendation.",
    "assessment",
    [approval_role],
    [["Overall Application Review", overall_review_task_encoded]],
    [],
    "1d",
    %{task_origin: :events, disable_user_actions: false}
  ]

  {:ok, _task} =
    Dash.Applications.AssignmentManager.ensure_event_task_from_config(
      overall_review_task_config,
      info.application,
      "Credit Review and Decision"
    )
end

  info
end
