# Event-driven conditional tasks: one handling task per Micro Term Loan deviation row on disbursal_details.
#
# Register this script in Dash automation for BOTH events (same file path):
#   DISBURSAL_DETAILS_CREATED
#   DISBURSAL_DETAILS_UPDATED
#
# Preconditions (same UDF keys as mtl_deviation_raising_ast in udc.exs / bre_summary.exs):
#   - "Deviation Related to", "Deviation Description", and "Level" are all non-empty
#   - "Deviation Status" is not yet Approved/Denied (otherwise no new task)
#
# Maker routing (Level option strings start with L1 / L2 / L3):
#   L1… -> maker:role:l1_maker   (rbac/l1_maker.exs)
#   L2… -> maker:role:l2_maker   (rbac/l2_maker.exs)
#   L3… -> maker:role:l3_maker   (rbac/l3_maker.exs)
#
# Task is created in stage "Credit Approval" with stub mtl_deviation_handling_<disbursal_detail_id>.

alias Dash.Applications.{AssignmentManager, Task}
alias Dash.Repo

# Must match udc.exs (micro_term_loan_deviation_handling) for FormComponent / program UDF.
mtl_deviation_handling_layout_key = "micro_term_loan_deviation_handling"

# Keep "options" in sync with bre_summary.exs / udc.exs mtl_deviation_bre_action_options_core.
mtl_deviation_bre_action_options_core = [
  "FA — FOIR — Total income considered (monthly)",
  "FA — FOIR — Fixed EMI obligations (monthly)",
  "FA — FOIR — EMI for proposed loan (monthly)",
  "FA — FOIR — FOIR %",
  "FA — Leverage — Unsecured POS",
  "FA — Leverage — Applied loan amount",
  "FA — Leverage — Total unsecured exposure",
  "FA — Leverage — Gross assessed annual turnover",
  "FA — Leverage — Unsecured leverage %",
  "FA — Cash flow — Total income (FOIR basis)",
  "FA — Cash flow — Fixed EMI obligations",
  "FA — Cash flow — EMI for proposed loan",
  "FA — Cash flow — Personal expenses",
  "FA — Cash flow — Net cash flow",
  "CA — Bureau availability — Applicant",
  "CA — Bureau availability — Co-applicant",
  "CA — Credit score — Applicant",
  "CA — Credit score — Co-Applicant",
  "CA — Credit overdue — Aggregate (active loans)",
  "CA — Existing obligations captured — Active loans",
  "CA — Unsecured exposure — From active unsecured loans",
  "Gender & Co-Applicant",
  "Resi Ownership",
  "Identity & Address Proof",
  "Age Validation",
  "Loan Amount",
  "Tenure",
  "Interest Rate",
  "Loan Purpose",
  "Bank Account Verification",
  "Transaction Activity",
  "EMI/Chq Bounce Check 1",
  "EMI/Chq Bounce Check 2",
  "Average Banking Credits (ABC)",
  "Average Banking Balance (ABB)",
  "Loan Purpose Verification",
  "Income Documentation",
  "BKYC",
  "Business Premises",
  "Business Vintage",
  "Record deviations (Micro Term Loan)"
]

mtl_deviation_handling_udf_defs = [
  %{
    "name" => "Deviation Related to",
    "type" => "options",
    "prompt" =>
      "BRE/Action this handling task refers to (same first column as CAM: FA/CA, Demographics, Loan Requirement, Banking, or Business & References; must align with the raised deviation).",
    "options" => mtl_deviation_bre_action_options_core
  },
  %{"name" => "Deviation Description", "type" => "text"},
  %{
    "name" => "Level",
    "type" => "options",
    "prompt" => "Select level",
    "options" => [
      "L1 – Branch / Sales Manager",
      "L2 – Region / Credit Manager",
      "L3 – Central / Credit Head"
    ]
  },
  %{
    "name" => "Deviation Status",
    "type" => "options",
    "prompt" => "Select disposition",
    "options" => ["Pending", "Approved", "Denied"]
  },
  %{"name" => "Deviation Comments", "type" => "text"}
]

application = info.application
dd = info.item || %{}

application_id =
  info.application_id ||
    Map.get(application, :id) ||
    Map.get(application, "id")

dd_id =
  Map.get(dd, :id) ||
    Map.get(dd, "id")

udfd =
  Map.get(dd, :udfd) ||
    Map.get(dd, "udfd") ||
    %{}

non_empty? = fn v ->
  case v do
    nil -> false
    "" -> false
    v when is_binary(v) -> String.trim(v) != ""
    v when is_list(v) -> v != []
    _ -> true
  end
end

mtl_row_complete? =
  non_empty?.(Map.get(udfd, "Deviation Related to")) and
    non_empty?.(Map.get(udfd, "Deviation Description")) and
    non_empty?.(Map.get(udfd, "Level"))

unless mtl_row_complete? do
  :ok
else
  level_raw = Map.get(udfd, "Level")

  level =
    case level_raw do
      nil -> ""
      v when is_binary(v) -> String.trim(v)
      v -> v |> to_string() |> String.trim()
    end

  maker_role_for_level =
    cond do
      level != "" and String.starts_with?(level, "L1") -> "maker:role:l1_maker"
      level != "" and String.starts_with?(level, "L2") -> "maker:role:l2_maker"
      level != "" and String.starts_with?(level, "L3") -> "maker:role:l3_maker"
      true -> nil
    end

  deviation_status = Map.get(udfd, "Deviation Status")
  already_resolved = deviation_status in ["Approved", "Denied"]

  stage_name = "Credit Approval"

  if is_nil(application_id) or is_nil(dd_id) or is_nil(maker_role_for_level) or already_resolved do
    :ok
  else
    application_for_lookup =
      case application do
        %Dash.Applications.Application{} = a ->
          dds =
            case Map.get(a, :disbursal_details) || Map.get(a, "disbursal_details") do
              %Ecto.Association.NotLoaded{} -> []
              nil -> []
              list when is_list(list) -> list
              one when is_map(one) -> [one]
              _ -> []
            end

          if dds == [] and not is_nil(application_id) do
            try do
              case Repo.get(Dash.Applications.Application, application_id) do
                nil -> a
                app ->
                  dds2 =
                    case Map.get(app, :disbursal_details) || Map.get(app, "disbursal_details") do
                      nil -> []
                      list when is_list(list) -> list
                      one when is_map(one) -> [one]
                      _ -> []
                    end

                  case app do
                    %Dash.Applications.Application{} = a2 -> %{a2 | disbursal_details: dds2}
                    other -> other
                  end
              end
            rescue
              _ -> a
            end
          else
            a
          end

        other ->
          other
      end

    dd_id_str = to_string(dd_id)
    stub = "mtl_deviation_handling_#{dd_id_str}"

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
      related_preview =
        case Map.get(udfd, "Deviation Related to") do
          nil -> ""
          v -> v |> to_string() |> String.trim() |> then(fn s -> if String.length(s) > 48, do: String.slice(s, 0, 45) <> "...", else: s end)
        end

      label = if related_preview == "", do: "Disbursal deviation", else: related_preview

      dd_id_esc = Macro.escape(dd_id_str)

      deviation_handling_ast =
        quote do
          fn application, _user ->
            alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
            alias DashWeb.Utils.Layout, as: LayoutUtils

            dd_id_str = unquote(dd_id_esc)

            mtl_handling_udv = fn changeset ->
              udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

              Enum.reduce(
                ["Deviation Status", "Deviation Comments"],
                changeset,
                fn field_name, acc ->
                  case Map.fetch(udfd, field_name) do
                    {:ok, value} when value in [nil, "", []] ->
                      Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

                    :error ->
                      Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

                    _ ->
                      acc
                  end
                end
              )
            end

            mtl_handling_udf_defs = unquote(Macro.escape(mtl_deviation_handling_udf_defs))

            mtl_handling_udf_map =
              Enum.map(mtl_handling_udf_defs, fn %{"name" => name} = defn ->
                type =
                  case Map.get(defn, "type") do
                    "options" -> ["options", Map.get(defn, "options", [])]
                    "boolean" -> "boolean"
                    "date" -> "date"
                    nil -> "text"
                    other -> other
                  end

                [name, name, type]
              end)

            mtl_handling_layout =
              DashWeb.DisbursalDetailsLive.Utils.default_layout()
              |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)
              |> Enum.map(fn
                ["udfd" = f, _l, ["map", _t]] ->
                  [f, "Deviation handling (Micro Term Loan)", ["map", mtl_handling_udf_map]]
                other ->
                  other
              end)
              |> then(fn layout ->
                if Enum.any?(layout, fn [f | _] -> f == "udfd" end) do
                  layout
                else
                  [["udfd", "Deviation handling (Micro Term Loan)", ["map", mtl_handling_udf_map]] | layout]
                end
              end)
              |> LayoutUtils.attachments_at_bottom()

            disbursal_details_raw =
              Map.get(application, :disbursal_details) ||
                Map.get(application, "disbursal_details")

            records =
              case disbursal_details_raw do
                nil -> []
                list when is_list(list) ->
                  Enum.filter(list, fn rec ->
                    to_string(Map.get(rec, :id) || Map.get(rec, "id")) == dd_id_str
                  end)

                one when is_map(one) ->
                  if to_string(Map.get(one, :id) || Map.get(one, "id")) == dd_id_str, do: [one], else: []

                _ ->
                  []
              end

            format_text = fn value ->
              case value do
                nil -> "-"
                "" -> "-"
                other when is_binary(other) -> String.trim(other)
                other -> to_string(other)
              end
            end

            udfd_val = fn rec, key ->
              u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
              format_text.(Map.get(u, key))
            end

            content = [
              "multi",
              [
                [
                  "text",
                  "Review the raised deviation (BRE/Action alignment via Deviation Related to). Set Deviation Status and Deviation Comments.",
                  [class: "text-xs text-gray-500 pb-2"]
                ],
                [
                  "table_form",
                  %{
                    title: "Micro Term Loan — Deviation handling",
                    records: records,
                    row_id: fn record ->
                      (Map.get(record, :id) || Map.get(record, "id") ||
                         to_string(System.unique_integer([:positive])))
                      |> to_string()
                    end,
                    columns: [
                      %{label: "Deviation Related to", render: fn r -> udfd_val.(r, "Deviation Related to") end},
                      %{label: "Deviation Description", render: fn r -> udfd_val.(r, "Deviation Description") end},
                      %{label: "Level", render: fn r -> udfd_val.(r, "Level") end},
                      %{label: "Deviation Status", render: fn r -> udfd_val.(r, "Deviation Status") end},
                      %{label: "Deviation Comments", render: fn r -> udfd_val.(r, "Deviation Comments") end},
                      AttachmentHelpers.column("disbursal_details")
                    ],
                    form: %{
                      action_form: [
                        target_module: DashWeb.DisbursalDetailsLive.FormComponent,
                        inner_id: "disbursal-details-mtl-handle-" <> dd_id_str,
                        layout_key: unquote(Macro.escape(mtl_deviation_handling_layout_key)),
                        layout: mtl_handling_layout,
                        module_assigns: %{
                          application_id: application.id,
                          udv: mtl_handling_udv,
                          udf: mtl_handling_udf_defs,
                          layout: mtl_handling_layout
                        }
                      ],
                      on_new: fn _ctx ->
                        %{
                          action: :new,
                          module_assigns: %{
                            application_id: application.id,
                            udv: mtl_handling_udv,
                            udf: mtl_handling_udf_defs,
                            layout: mtl_handling_layout
                          }
                        }
                      end,
                      on_edit: fn record, _ctx ->
                        %{
                          action: :edit,
                          module_assigns: %{
                            application_id: application.id,
                            disbursal_details: record,
                            udv: mtl_handling_udv,
                            udf: mtl_handling_udf_defs,
                            layout: mtl_handling_layout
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
                "disbursal-details-mtl-handling-" <> dd_id_str,
                ["text", "Micro Term Loan — Deviation handling"],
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
        "Deviation handling • #{label}",
        "Micro Term Loan deviation (disbursal_details). Complete Deviation Status and Deviation Comments. Routed by Level (#{level}).",
        "documentation",
        [maker_role_for_level],
        [["Deviation handling", deviation_handling_encoded]],
        [],
        "1d",
        %{task_origin: :events, disable_user_actions: false}
      ]

      _ = AssignmentManager.create_task_from_config(
        task_config,
        application_for_lookup,
        stage_name,
        force_task_origin: :events
      )
    end
  end
end

info
