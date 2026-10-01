# Register this same automation source for both events:
#   DEVIATIONS_CREATED
#   DEVIATIONS_UPDATED
#
# A Gold Loan deviation with an L1/L2/L3 selection creates one approval task.
# Originator and lender may raise deviations from their respective actions.
# Every generated approval task appears in Eligibility & Disbursement and is
# assigned to lender, irrespective of L1/L2/L3.

alias Dash.Applications.AssignmentManager

application = Map.get(info, :application) || %{}
detail = Map.get(info, :item) || %{}

application_id =
  Map.get(info, :application_id) ||
    Map.get(application, :id) ||
    Map.get(application, "id")

deviation_id = Map.get(detail, :id) || Map.get(detail, "id")

level =
  case Map.get(detail, :level) || Map.get(detail, "level") do
    nil -> nil
    value when is_binary(value) -> String.trim(value)
    value -> value |> to_string() |> String.trim()
  end

level_tag =
  cond do
    String.starts_with?(level || "", "L1") -> "L1"
    String.starts_with?(level || "", "L2") -> "L2"
    String.starts_with?(level || "", "L3") -> "L3"
    true -> nil
  end

review_status = Map.get(detail, :review_status) || Map.get(detail, "review_status")
already_resolved = review_status in ["Approved", "Denied"]

detail_udfd = Map.get(detail, :udfd) || Map.get(detail, "udfd") || %{}
scope = Map.get(detail_udfd, "scope") || Map.get(detail_udfd, :scope)

route =
  case scope do
    "gold_loan_originator" ->
      {"Eligibility & Disbursement", "lender", "gold_loan_originator_deviation_approval"}

    value when value in ["gold_loan_lender", "gold_loan"] ->
      {"Eligibility & Disbursement", "lender", "gold_loan_lender_deviation_approval"}

    _ ->
      nil
  end

if is_nil(application_id) or is_nil(deviation_id) or is_nil(level_tag) or
     already_resolved or is_nil(route) do
  :ok
else
  deviation_id_str = to_string(deviation_id)
  {stage_name, assignee_role, stub_prefix} = route
  stub = "#{stub_prefix}_#{deviation_id_str}"

  deviation_id_escaped = Macro.escape(deviation_id_str)

    deviation_approval_ast =
      quote do
        fn application, _user ->
          alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

          application_id = Map.get(application, :id) || Map.get(application, "id")
          deviation_id_str = unquote(deviation_id_escaped)

          level_options = [
            "L1 - Credit Manager",
            "L2 - Senior Credit Manager",
            "L3 - Credit Committee"
          ]

          records =
            case Map.get(application, :deviations) || Map.get(application, "deviations") do
              list when is_list(list) -> list
              record when is_map(record) -> [record]
              _ -> []
            end

          selected_record =
            Enum.find(records, fn record ->
              to_string(Map.get(record, :id) || Map.get(record, "id")) == deviation_id_str
            end)

          rows = if is_nil(selected_record), do: [], else: [selected_record]

          deviation_udf_defs = [
            %{"name" => "type", "type" => "text"},
            %{"name" => "reason", "type" => "text"},
            %{"name" => "comments", "type" => "text"},
            %{
              "name" => "level",
              "type" => "options",
              "prompt" => "Select approval level",
              "options" => level_options
            },
            %{
              "name" => "review_status",
              "type" => "options",
              "prompt" => "Select deviation decision",
              "options" => ["Pending", "Approved", "Denied"]
            },
            %{"name" => "reviewer_comments", "type" => "text"}
          ]

          deviation_layout = [
            ["type", "Deviation Type", "text"],
            ["reason", "Deviation Related To", "text"],
            ["comments", "Deviation Description", "text"],
            ["level", "Approval Level", ["options", level_options]],
            ["review_status", "Deviation Decision", ["options", ["Pending", "Approved", "Denied"]]],
            ["reviewer_comments", "Approver Comments", "text"],
            ["attachments", "Supporting Documents", "files"]
          ]

          approval_udv = fn changeset ->
            Enum.reduce([:review_status, :reviewer_comments], changeset, fn field, acc ->
              if Ecto.Changeset.get_field(acc, field) in [nil, "", []],
                do: Ecto.Changeset.add_error(acc, field, "#{field} is required"),
                else: acc
            end)
          end

          field_value = fn record, key ->
            Map.get(record, key) || Map.get(record, Atom.to_string(key)) || "—"
          end

          table_form = [
            "table_form",
            %{
              title: "Deviation Approval",
              records: rows,
              row_id: fn record ->
                (Map.get(record, :id) || Map.get(record, "id") || :erlang.phash2(record))
                |> to_string()
              end,
              columns: [
                %{label: "Deviation Type", render: fn record -> field_value.(record, :type) end},
                %{label: "Related To", render: fn record -> field_value.(record, :reason) end},
                %{label: "Description", render: fn record -> field_value.(record, :comments) end},
                %{label: "Approval Level", render: fn record -> field_value.(record, :level) end},
                %{label: "Decision", render: fn record -> field_value.(record, :review_status) end},
                AttachmentHelpers.column("deviations")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.DeviationsLive.FormComponent,
                  inner_id:
                    "gl-deviation-approval-" <>
                      to_string(application_id || :new) <> "-" <> deviation_id_str,
                  layout_key: "deviations",
                  layout: deviation_layout,
                  module_assigns: %{
                    application_id: application_id,
                    udf: deviation_udf_defs,
                    udv: approval_udv
                  }
                ],
                on_new: fn _context ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: application_id,
                      udf: deviation_udf_defs,
                      udv: approval_udv
                    }
                  }
                end,
                on_edit: fn record, _context ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: application_id,
                      deviations: record,
                      deviation: record,
                      udf: deviation_udf_defs,
                      udv: approval_udv
                    }
                  }
                end
              }
            }
          ]

          [
            [
              "gl-deviation-approval-" <> deviation_id_str,
              ["text", "Deviation Approval"],
              [
                "multi",
                [
                  [
                    "text",
                    "Review the selected approval level, supporting documents and deviation details before recording the decision.",
                    [class: "text-sm text-gray-600 pb-3"]
                  ],
                  table_form
                ]
              ]
            ]
          ]
        end
      end

    deviation_approval_encoded =
      deviation_approval_ast |> Macro.to_string() |> Base.encode64()

    reason = Map.get(detail, :reason) || Map.get(detail, "reason") || "Deviation"

    task_config = [
      9999,
      stub <> "**",
      "Deviation Approval • #{level_tag} • #{reason}",
      "Review and decide the Gold Loan deviation. All demo approval levels route to #{assignee_role}.",
      "approval",
      ["maker:role:#{assignee_role}"],
      [["Deviation Approval", deviation_approval_encoded]],
      [],
      "1d",
      %{task_origin: :events, disable_user_actions: false}
    ]

    _ = AssignmentManager.ensure_event_task_from_config(task_config, application, stage_name)
end

info
