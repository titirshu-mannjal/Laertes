# Register in automation (same script for SP / PF / Company business-info events):
#   SOLE_PROPRIETORSHIP_BUSINESS_INFO_CREATED / _UPDATED
#   PARTNERSHIP_FIRM_BUSINESS_INFO_CREATED / _UPDATED
#   COMPANY_BUSINESS_INFO_CREATED / _UPDATED
#
# Deviation-handling pattern:
#   1) UDC stub `sister_concern_businfo**` captures BASIC details
#      (Business Name + Declare Sister Concern; Sister Concern ID auto-stamped).
#   2) This event then creates FormComponent capture tasks (like
#      deviations_handling_event creates Deviation Handling tasks):
#        sister_concern_{concern_id}_businfo   — business proof / registration
#        sister_concern_{concern_id}_banking   — 1y banking
#        sister_concern_{concern_id}_itr       — 1y ITR
#
# When Declare is cleared / status void, soft-close those three tasks.
#
# Capture data lives on *_business_info.udfd["sister_concerns"] (SP / PF / Company).
# Role: maker:role:ubl_maker (documentation capture, not approval routing).

alias Dash.Applications.{AssignmentManager, Task}
alias Dash.Repo

application = info.application
detail = info.item || %{}

application_id =
  info.application_id ||
    Map.get(application, :id) ||
    Map.get(application, "id")

bi_id =
  Map.get(detail, :id) ||
    Map.get(detail, "id")

udfd = Map.get(detail, :udfd) || Map.get(detail, "udfd") || %{}

truthy? = fn value -> value in [true, "true", "True", "Yes", "yes", 1, "1"] end

declared? = truthy?.(Map.get(udfd, "Declare Sister Concern"))

concern_id_raw = Map.get(udfd, "Sister Concern ID")

concern_id =
  case concern_id_raw do
    nil -> nil
    "" -> nil
    v -> v |> to_string() |> String.trim()
  end

business_name =
  case Map.get(detail, :business_name) || Map.get(detail, "business_name") do
    nil -> ""
    v -> v |> to_string() |> String.trim()
  end

registry =
  case Map.get(udfd, "sister_concerns") do
    list when is_list(list) -> list
    m when is_map(m) -> [m]
    _ -> []
  end

registry_row =
  if concern_id in [nil, ""] do
    nil
  else
    Enum.find(registry, fn row ->
      to_string(Map.get(row, "concern_id") || Map.get(row, :concern_id) || "") == concern_id
    end)
  end

row_status =
  case registry_row do
    nil -> if declared?, do: "active", else: "void"
    row -> to_string(Map.get(row, "status") || Map.get(row, :status) || "active")
  end

active? = declared? and concern_id not in [nil, ""] and row_status != "void"
void? = concern_id not in [nil, ""] and (not declared? or row_status == "void")

stage_name = "Application and Case Preparation"
maker_role = "maker:role:ubl_maker"

slice_specs = [
  {"businfo", "Sister Concern • Additional Business Info",
   "Capture sister-concern registration and business proof (mandatory when declared)."},
  {"banking", "Sister Concern • Banking (1y)",
   "Capture sister-concern 1-year banking statement, monthly inflow and obligations (FOIR-always)."},
  {"itr", "Sister Concern • ITR (1y)",
   "Capture sister-concern 1-year ITR, declared income and liabilities (FOIR-always)."}
]

soft_close_task = fn task ->
  try do
    task
    |> Ecto.Changeset.change(%{status: "Completed"})
    |> Repo.update()
  rescue
    _ ->
      try do
        task
        |> Ecto.Changeset.change(%{done: true})
        |> Repo.update()
      rescue
        _ -> {:ok, task}
      end
  end
end

create_slice_task = fn slice, title, description ->
  stub = "sister_concern_#{concern_id}_#{slice}"

  existing_task =
    Repo.get_by(
      Task,
      application_id: application_id,
      stage_name: stage_name,
      stub: stub
    )

  if not is_nil(existing_task) do
    {:ok, existing_task}
  else
    bi_id_esc = Macro.escape(to_string(bi_id))
    concern_id_esc = Macro.escape(concern_id)
    slice_esc = Macro.escape(slice)
    business_name_esc = Macro.escape(business_name)

    capture_ast =
      quote do
        fn application, _user ->
          alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

          bi_id_str = unquote(bi_id_esc)
          concern_id_str = unquote(concern_id_esc)
          slice_key = unquote(slice_esc)
          concern_label = unquote(business_name_esc)

          {bi_record, entity_id, entity_name, target_module, layout_key, id_key, name_key} =
            [
              {
                Map.get(application, :sole_proprietorships) || Map.get(application, "sole_proprietorships") || [],
                :sole_proprietorship_business_info,
                DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent,
                "sole_proprietorship_business_info",
                :sole_proprietorship_id,
                :sole_proprietorship_name
              },
              {
                Map.get(application, :partnership_firms) || Map.get(application, "partnership_firms") || [],
                :partnership_firm_business_info,
                DashWeb.PartnershipFirm.BusinessInfoLive.FormComponent,
                "partnership_firm_business_info",
                :partnership_firm_id,
                :partnership_firm_name
              },
              {
                Map.get(application, :companies) || Map.get(application, "companies") || [],
                :company_business_info,
                DashWeb.Company.BusinessInfoLive.FormComponent,
                "company_business_info",
                :company_id,
                :company_name
              }
            ]
            |> Enum.find_value({nil, nil, nil, nil, nil, nil, nil}, fn {entities, bi_assoc, mod, layout, id_k, name_k} ->
              bi_assoc_s = Atom.to_string(bi_assoc)

              Enum.find_value(entities, fn entity ->
                infos =
                  case Map.get(entity, bi_assoc) || Map.get(entity, bi_assoc_s) do
                    nil -> []
                    list when is_list(list) -> list
                    m when is_map(m) -> [m]
                    _ -> []
                  end

                Enum.find_value(infos, fn info ->
                  if to_string(Map.get(info, :id) || Map.get(info, "id")) == bi_id_str do
                    {
                      info,
                      Map.get(entity, :id) || Map.get(entity, "id"),
                      Map.get(entity, :name) || Map.get(entity, "name"),
                      mod,
                      layout,
                      id_k,
                      name_k
                    }
                  else
                    nil
                  end
                end)
              end)
            end)

          rows = if is_nil(bi_record), do: [], else: [bi_record]

          merge_slice_into_registry = fn udfd, slice_map ->
            registry =
              case Map.get(udfd, "sister_concerns") do
                list when is_list(list) -> list
                m when is_map(m) -> [m]
                _ -> []
              end

            updated =
              case Enum.find_index(registry, fn row ->
                     to_string(Map.get(row, "concern_id") || "") == concern_id_str
                   end) do
                nil ->
                  base = %{
                    "concern_id" => concern_id_str,
                    "status" => "active",
                    "business_name" => concern_label,
                    "businfo" => %{},
                    "banking" => %{},
                    "itr" => %{}
                  }

                  registry ++ [Map.put(base, slice_key, slice_map)]

                idx ->
                  List.update_at(registry, idx, fn row ->
                    prev = Map.get(row, slice_key) || %{}
                    Map.put(row, slice_key, Map.merge(prev, slice_map))
                  end)
              end

            Map.put(udfd, "sister_concerns", updated)
          end

          slice_udv = fn changeset ->
            udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

            {required_fields, slice_map} =
              case slice_key do
                "businfo" ->
                  {[
                     "SC Registration Details",
                     "SC Business Proof Status"
                   ],
                   %{
                     "registration_details" => Map.get(udfd, "SC Registration Details"),
                     "business_proof_status" => Map.get(udfd, "SC Business Proof Status"),
                     "complete" => Map.get(udfd, "SC Business Proof Status") == "Uploaded"
                   }}

                "banking" ->
                  {[
                     "SC Banking Statement Status",
                     "SC Monthly Inflow",
                     "SC Monthly Obligations"
                   ],
                   %{
                     "statement_status" => Map.get(udfd, "SC Banking Statement Status"),
                     "monthly_inflow" => Map.get(udfd, "SC Monthly Inflow"),
                     "monthly_obligations" => Map.get(udfd, "SC Monthly Obligations"),
                     "complete" =>
                       Map.get(udfd, "SC Banking Statement Status") == "Uploaded" and
                         Map.get(udfd, "SC Monthly Inflow") not in [nil, "", []]
                   }}

                "itr" ->
                  {[
                     "SC ITR Status",
                     "SC Declared Annual Income",
                     "SC Declared Monthly Liabilities"
                   ],
                   %{
                     "itr_status" => Map.get(udfd, "SC ITR Status"),
                     "declared_annual_income" => Map.get(udfd, "SC Declared Annual Income"),
                     "declared_monthly_liabilities" =>
                       Map.get(udfd, "SC Declared Monthly Liabilities"),
                     "complete" =>
                       Map.get(udfd, "SC ITR Status") == "Uploaded" and
                         Map.get(udfd, "SC Declared Annual Income") not in [nil, "", []]
                   }}

                _ ->
                  {[], %{}}
              end

            cs =
              Enum.reduce(required_fields, changeset, fn field_name, acc ->
                case Map.fetch(Ecto.Changeset.get_field(acc, :udfd) || %{}, field_name) do
                  {:ok, value} when value in [nil, "", []] ->
                    Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

                  :error ->
                    Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

                  _ ->
                    acc
                end
              end)

            if cs.errors == [] do
              new_udfd = merge_slice_into_registry.(udfd, slice_map)
              Ecto.Changeset.put_change(cs, :udfd, new_udfd)
            else
              cs
            end
          end

          {udf_defs, hint} =
            case slice_key do
              "businfo" ->
                {
                  [
                    %{"name" => "SC Registration Details", "type" => "text"},
                    %{
                      "name" => "SC Business Proof Status",
                      "type" => "options",
                      "options" => ["Uploaded", "Not uploaded"]
                    }
                  ],
                  "Upload business proof under Attachments and set Business Proof Status to Uploaded."
                }

              "banking" ->
                {
                  [
                    %{
                      "name" => "SC Banking Statement Status",
                      "type" => "options",
                      "options" => ["Uploaded", "Not uploaded"]
                    },
                    %{"name" => "SC Monthly Inflow", "type" => "number"},
                    %{"name" => "SC Monthly Obligations", "type" => "number"}
                  ],
                  "Upload 1-year banking statement under Attachments. Obligations feed FOIR even if this block is incomplete."
                }

              "itr" ->
                {
                  [
                    %{
                      "name" => "SC ITR Status",
                      "type" => "options",
                      "options" => ["Uploaded", "Not uploaded"]
                    },
                    %{"name" => "SC Declared Annual Income", "type" => "number"},
                    %{"name" => "SC Declared Monthly Liabilities", "type" => "number"}
                  ],
                  "Upload 1-year ITR under Attachments. Declared liabilities feed FOIR even if this block is incomplete."
                }

              _ ->
                {[], ""}
            end

          label =
            if concern_label == "" do
              "Sister concern capture • " <> slice_key
            else
              "Sister concern • " <> concern_label <> " • " <> slice_key
            end

          field_val = fn rec, key ->
            u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}

            case Map.get(u, key) do
              nil -> "-"
              "" -> "-"
              v -> to_string(v)
            end
          end

          attach_key = layout_key || "sole_proprietorship_business_info"
          form_module = target_module || DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent
          form_id_key = id_key || :sole_proprietorship_id
          form_name_key = name_key || :sole_proprietorship_name

          entity_assigns = fn extras ->
            %{
              application_id: Map.get(application, :id) || Map.get(application, "id"),
              udv: slice_udv,
              udf: udf_defs,
              user_layout: [
                ["udfd", "Sister Concern Capture", "udf"],
                ["attachments", "Attachments", "files"]
              ]
            }
            |> Map.put(form_id_key, entity_id)
            |> Map.put(form_name_key, entity_name)
            |> Map.merge(extras)
          end

          columns =
            case slice_key do
              "businfo" ->
                [
                  %{label: "Registration", render: fn rec -> field_val.(rec, "SC Registration Details") end},
                  %{label: "Business Proof", render: fn rec -> field_val.(rec, "SC Business Proof Status") end},
                  AttachmentHelpers.column(attach_key)
                ]

              "banking" ->
                [
                  %{label: "Statement", render: fn rec -> field_val.(rec, "SC Banking Statement Status") end},
                  %{label: "Monthly Inflow", render: fn rec -> field_val.(rec, "SC Monthly Inflow") end},
                  %{label: "Obligations", render: fn rec -> field_val.(rec, "SC Monthly Obligations") end},
                  AttachmentHelpers.column(attach_key)
                ]

              "itr" ->
                [
                  %{label: "ITR Status", render: fn rec -> field_val.(rec, "SC ITR Status") end},
                  %{label: "Annual Income", render: fn rec -> field_val.(rec, "SC Declared Annual Income") end},
                  %{label: "Monthly Liabilities", render: fn rec -> field_val.(rec, "SC Declared Monthly Liabilities") end},
                  AttachmentHelpers.column(attach_key)
                ]

              _ ->
                [AttachmentHelpers.column(attach_key)]
            end

          content = [
            "multi",
            [
              ["text", hint, [class: "text-xs text-gray-500 pb-2"]],
              [
                "table_form",
                %{
                  title: label,
                  records: rows,
                  row_id: fn record ->
                    (Map.get(record, :id) || Map.get(record, "id") ||
                       to_string(System.unique_integer([:positive])))
                    |> to_string()
                  end,
                  columns: columns,
                  form: %{
                    action_form: [
                      target_module: form_module,
                      inner_id:
                        "sister-concern-" <>
                          slice_key <>
                          "-" <>
                          concern_id_str <>
                          "-" <>
                          Integer.to_string(System.unique_integer([:positive])),
                      layout_key: attach_key,
                      module_assigns: entity_assigns.(%{})
                    ],
                    on_edit: fn rec, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: entity_assigns.(%{business_info: rec})
                      }
                    end
                  }
                }
              ]
            ]
          ]

          [
            [
              "sister-concern-" <> slice_key <> "-" <> concern_id_str,
              ["text", label],
              content
            ]
          ]
        end
      end

    encoded = capture_ast |> Macro.to_string() |> Base.encode64()

    task_config = [
      9999,
      stub <> "**",
      title <> if(business_name == "", do: "", else: " • " <> business_name),
      description,
      "documentation",
      [maker_role],
      [["Sister Concern Capture", encoded]],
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
  end
end

cond do
  is_nil(application_id) or is_nil(bi_id) or concern_id in [nil, ""] ->
    :ok

  void? ->
    Enum.each(slice_specs, fn {slice, _title, _desc} ->
      stub = "sister_concern_#{concern_id}_#{slice}"

      case Repo.get_by(Task, application_id: application_id, stage_name: stage_name, stub: stub) do
        nil -> :ok
        task -> soft_close_task.(task)
      end
    end)

    :ok

  active? ->
    Enum.each(slice_specs, fn {slice, title, description} ->
      create_slice_task.(slice, title, description)
    end)

    :ok

  true ->
    :ok
end

info
