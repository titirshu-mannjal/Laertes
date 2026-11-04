# Register in automation (same script for both events):
#   DEVIATIONS_CREATED
#   DEVIATIONS_UPDATED
#
# When a `deviations` row has **level** set (L1–L3) and **review_status** is not final,
# create one approval task routed by level. Scopes supported: pre_sanction (BRE raise),
# general (UDC deviation_entry), and blank/nil.
#
# Role routing (ACPL UBL):
#   L1 → maker:role:ubl_checker
#   L2 → maker:role:ubl_checker
#   L3 → maker:role:ubl_checker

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

level_raw = Map.get(detail, :level) || Map.get(detail, "level")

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

scope_supported_for_handler = deviation_scope in [nil, "", "pre_sanction", "general"]

stage_name = "Credit Review and Decision"

related_label =
  case Map.get(detail, :reason) || Map.get(detail, "reason") do
    nil -> ""
    v -> v |> to_string() |> String.trim()
  end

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

      # Keep in sync with ardent_ubl/bre.exs deviation_*_options_ubl
      deviation_reason_options = [
        "Constitution Eligible",
        "Business Registration",
        "Business Vintage",
        "Business Stability",
        "Premises Ownership",
        "Catchment Distance",
        "Minimum Turnover",
        "Negative / Caution List",
        "CIBIL Score",
        "Commercial CMR",
        "FOIR Cap",
        "Other"
      ]

      deviation_type_options = [
        "ELIGIBILITY ASSESSMENT",
        "KYC & DOCS",
        "CREDIT & BANKING",
        "PROGRAM ASSESSMENT",
        "MANDATORY CHECKS"
      ]

      level_options = [
        "L1 – AGM",
        "L2 – Director",
        "L3 – MD"
      ]

      deviation_handling_ast =
        quote do
          fn application, _user ->
            alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

            deviation_id_str = unquote(deviation_id_esc)
            related_txt = unquote(related_label_esc)

            deviation_type_options = unquote(Macro.escape(deviation_type_options))
            deviation_reason_options = unquote(Macro.escape(deviation_reason_options))
            level_options = unquote(Macro.escape(level_options))

            deviation_approver_udv = fn changeset ->
              Enum.reduce(
                [:review_status, :reviewer_comments],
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
                nil ->
                  deviation_reason_options

                "" ->
                  deviation_reason_options

                reason_value ->
                  normalized_reason = to_string(reason_value) |> String.trim()

                  if normalized_reason in deviation_reason_options do
                    deviation_reason_options
                  else
                    [normalized_reason]
                  end
              end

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
                "options" => level_options
              },
              %{
                "name" => "review_status",
                "type" => "options",
                "prompt" => "Select disposition",
                "options" => ["Pending", "Approved", "Denied"]
              },
              %{"name" => "reviewer_comments", "type" => "text"}
            ]

            deviation_layout =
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
                  ["options", level_options]
                ],
                ["review_status", "Deviation Status", ["options", ["Pending", "Approved", "Denied"]]],
                ["reviewer_comments", "Comments", "text"],
                ["attachments", "Attachments", "files"]
              ]

            label =
              if related_txt == "" do
                "Deviation approval"
              else
                "Deviation approval • " <> related_txt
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
                    title: "Deviation Handling (deviations)",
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
                          "deviations-handling-task-" <>
                            to_string(app_id || :new) <>
                            "-" <> Integer.to_string(System.unique_integer([:positive])),
                        layout_key: "deviations",
                        layout: deviation_layout,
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
        stub <> "**",
        "Deviation Handling • #{deviation_related_to_title} • #{level_tag}",
        "Review deviation on deviations (event task). Routed from Level.",
        "documentation",
        [maker_role_for_level],
        [["Deviation Handling", deviation_handling_encoded]],
        [],
        "1d",
        %{task_origin: :events, disable_user_actions: false}
      ]

      _ = AssignmentManager.create_task_from_config(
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

info
