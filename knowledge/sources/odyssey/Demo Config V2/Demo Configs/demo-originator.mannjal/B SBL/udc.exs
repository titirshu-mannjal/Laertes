# Simple two-column Create Sole Proprietorship action
create_sole_prop_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = Map.get(application, :sole_proprietorships, []) || []

    # Build 3B.2 CAM validation summary.
    # The workflow persists structured issues in:
    # application.udfd["__cam_validation_summary_v1"]
    validation_application =
      try do
        app_id = Map.get(application, :id) || Map.get(application, "id")
        if app_id, do: Dash.Applications.get_application!(app_id), else: application
      rescue
        _ -> application
      end

    application_udfd =
      Map.get(validation_application, :udfd) ||
        Map.get(validation_application, "udfd") ||
        %{}

    raw_cam_validation =
      Map.get(application_udfd, "__cam_validation_summary_v1")

    cam_validation_summary =
      cond do
        is_map(raw_cam_validation) ->
          raw_cam_validation

        is_binary(raw_cam_validation) and String.trim(raw_cam_validation) != "" ->
          case Jason.decode(raw_cam_validation) do
            {:ok, decoded} when is_map(decoded) -> decoded
            _ -> %{}
          end

        true ->
          %{}
      end

    cam_validation_issues =
      case Map.get(cam_validation_summary, "issues") do
        issues when is_list(issues) -> Enum.filter(issues, &is_map/1)
        _ -> []
      end

    normalize_cam_name = fn value ->
      value = to_string(value || "") |> String.trim()

      if value == "" do
        nil
      else
        value
        |> String.replace(~r/^(MR|MRS|MS|MISS|SHRI|SMT)\.?\s+/i, "")
        |> String.replace(~r/\s+/, " ")
        |> String.trim()
        |> String.upcase()
      end
    end

    display_cam_value = fn
      nil -> "—"
      "" -> "—"
      value when is_binary(value) -> String.trim(value)
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_integer(value) or is_float(value) -> to_string(value)
      value -> inspect(value)
    end

    borrower_validation_rows =
      sole_props
      |> Enum.flat_map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id")
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Borrower"
        normalized_sp_name = normalize_cam_name.(sp_name)

        cam_validation_issues
        |> Enum.filter(fn issue ->
          issue_entity_id = Map.get(issue, "entity_id")
          issue_entity_name = Map.get(issue, "entity_name")
          issue_section = Map.get(issue, "section") || "borrower_info"

          Map.get(issue, "entity_type") == "sole_proprietorship" and
            Map.get(issue, "scope") != "application" and
            issue_section == "borrower_info" and
            (
              (not is_nil(sp_id) and not is_nil(issue_entity_id) and
                 to_string(sp_id) == to_string(issue_entity_id)) or
                (is_nil(issue_entity_id) and normalized_sp_name != nil and
                   normalize_cam_name.(issue_entity_name) == normalized_sp_name)
            )
        end)
        |> Enum.map(fn issue ->
          [
            ["text", sp_name],
            ["text", Map.get(issue, "field_label") || Map.get(issue, "field") || "CAM field"],
            ["text", display_cam_value.(Map.get(issue, "source_value"))],
            ["text", "Review Required", [class: "text-xs font-semibold text-amber-700"]],
            [
              "text",
              Map.get(issue, "message") ||
                "Review the extracted value against the original CAM and update the field if required."
            ]
          ]
        end)
      end)

    borrower_validation_summary =
      if borrower_validation_rows == [] do
        []
      else
        [
          [
            "text",
            "CAM Validation",
            [class: "text-sm font-semibold text-amber-700 pb-2"]
          ],
          [
            "table",
            [
              "Review Required",
              [
                [
                  ["text", "Borrower"],
                  ["text", "Field"],
                  ["text", "CAM Value"],
                  ["text", "Status"],
                  ["text", "Checker Action"]
                ]
                | borrower_validation_rows
              ]
            ],
            [class: "rounded-lg border border-amber-200 bg-amber-50 w-full"]
          ]
        ]
      end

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
                  {name_val, type} -> "#{name_val} (#{type})"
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
            ["text", "Review existing sole proprietorships and add or edit records.", [class: "text-xs text-gray-500 pb-2"]]
          ] ++ borrower_validation_summary ++ [table_form]
        ]
      ]
    ]
  end
end

sole_prop_dependent_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = (Map.get(application, :sole_proprietorships, []) || [])
      |> Enum.filter(& &1.applicant_type == "Applicant")

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = sp.id || :new
        tab_id = to_string(sp_id)

        dependent_info_entries =
          Map.get(sp, :sole_proprietorship_dependent_info, []) || []

        table_form =
          [
            "table_form",
            %{
              title: "Dependent Information",
              records: dependent_info_entries,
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
                %{label: "Name", render: fn record ->
                    Map.get(record, :name) ||
                      Map.get(record, "name") ||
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
                        # Check age_in_years first (as shown in form), then age
                        Map.get(record, :age_in_years) ||
                          Map.get(record, "age_in_years") ||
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
                %{label: "Gender", render: fn record ->
                    Map.get(record, :gender) ||
                      Map.get(record, "gender") ||
                      "-"
                  end},
                %{label: "Relationship", render: fn record ->
                    Map.get(record, :relationship_with_borrower) ||
                      Map.get(record, "relationship_with_borrower") ||
                      Map.get(record, :relationship) ||
                      Map.get(record, "relationship") ||
                      Map.get(record, :relationship_with_applicant) ||
                      Map.get(record, "relationship_with_applicant") ||
                      "-"
                end},
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_dependent_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.DependentInfoLive.FormComponent,
                  inner_id: "dependent-info-" <> tab_id,
                  layout_key: "sole_proprietorship_dependent_info",
                  module_assigns: %{
                    sole_proprietorship_id: sp.id,
                    sole_proprietorship_name: sp.name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: sp.id,
                      sole_proprietorship_name: sp.name
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: sp.id,
                      sole_proprietorship_name: sp.name,
                      dependent_info: record
                    }
                  }
                end
              }
            }
          ]

        content =
          [
            "multi",
            [
              ["text", "Capture and maintain dependent family member information.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]

        [
          "dependent-info-" <> tab_id,
          ["text", sp.name || "Sole Proprietor"],
          content
        ]
      end)
      |> case do
        [] ->
          [[
            "no-dependent-info",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before capturing dependent information."]
          ]]

        data ->
          data
      end

    [["sole-prop-dependent-info", ["text", "Dependent Information"], ["tabs", tabs]]]
  end
end

create_sole_prop_encoded = create_sole_prop_ast |> Macro.to_string() |> Base.encode64()

sole_prop_dependent_info_encoded = sole_prop_dependent_info_ast |> Macro.to_string() |> Base.encode64()

loan_requirements_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    # Build 3C.0 section-level CAM validation. Read the latest application so
    # the AST sees validation metadata written by the CAM workflow.
    validation_application =
      try do
        app_id = Map.get(application, :id) || Map.get(application, "id")
        if app_id, do: Dash.Applications.get_application!(app_id), else: application
      rescue
        _ -> application
      end

    validation_udfd =
      Map.get(validation_application, :udfd) ||
        Map.get(validation_application, "udfd") ||
        %{}

    raw_cam_validation = Map.get(validation_udfd, "__cam_validation_summary_v1")

    cam_validation_summary =
      cond do
        is_map(raw_cam_validation) -> raw_cam_validation
        is_binary(raw_cam_validation) and String.trim(raw_cam_validation) != "" ->
          case Jason.decode(raw_cam_validation) do
            {:ok, decoded} when is_map(decoded) -> decoded
            _ -> %{}
          end
        true -> %{}
      end

    cam_validation_issues =
      case Map.get(cam_validation_summary, "issues") do
        issues when is_list(issues) -> Enum.filter(issues, &is_map/1)
        _ -> []
      end

    display_cam_value = fn
      nil -> "—"
      "" -> "—"
      value when is_binary(value) -> String.trim(value)
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_integer(value) or is_float(value) -> to_string(value)
      value -> inspect(value)
    end

    loan_requirement_validation_rows =
      cam_validation_issues
      |> Enum.filter(fn issue ->
        Map.get(issue, "scope") != "application" and
          Map.get(issue, "section") == "loan_requirement"
      end)
      |> Enum.map(fn issue ->
        [
          ["text", Map.get(issue, "field_label") || Map.get(issue, "field") || "CAM field"],
          ["text", display_cam_value.(Map.get(issue, "source_value"))],
          ["text", "Review Required", [class: "text-xs font-semibold text-amber-700"]],
          ["text", Map.get(issue, "message") || "Review the extracted value against the original CAM and update the field if required."]
        ]
      end)

    loan_requirement_validation_summary =
      if loan_requirement_validation_rows == [] do
        []
      else
        [
          ["text", "CAM Validation", [class: "text-sm font-semibold text-amber-700 pb-2"]],
          [
            "table",
            [
              "Review Required",
              [
                [
                  ["text", "Field"],
                  ["text", "CAM Value"],
                  ["text", "Status"],
                  ["text", "Checker Action"]
                ]
                | loan_requirement_validation_rows
              ]
            ],
            [class: "rounded-lg border border-amber-200 bg-amber-50 w-full"]
          ]
        ]
      end
    loan_requirement =
      Map.get(application, :loan_requirement) ||
        Map.get(application, "loan_requirement")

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
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  loan_requirement: rec
                }
              }
            end
          }
        }
      ]

    content_items =
      [
        ["text", "Enter loan requirement details such as loan amount, tenure, interest rate, affordable EMI, and end use.", [class: "text-xs text-gray-500 pb-2"]]
      ] ++
        loan_requirement_validation_summary ++
        [
          table_form,
          ["text", "Lender Credit team to tick the 'Loan Details, Tenure & ROI Verified' checkbox after verifying loan details.", [class: "text-m text-black-500 pb-2"]]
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

loan_requirements_encoded = loan_requirements_ast |> Macro.to_string() |> Base.encode64()

application_overview_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    # Build 3B.2 application-level CAM validation. Read the latest application
    # so a task action opened after CAM population sees the newly persisted UDF.
    validation_application =
      try do
        app_id = Map.get(application, :id) || Map.get(application, "id")
        if app_id, do: Dash.Applications.get_application!(app_id), else: application
      rescue
        _ -> application
      end

    validation_udfd =
      Map.get(validation_application, :udfd) ||
        Map.get(validation_application, "udfd") ||
        %{}

    raw_cam_validation = Map.get(validation_udfd, "__cam_validation_summary_v1")

    cam_validation_summary =
      cond do
        is_map(raw_cam_validation) ->
          raw_cam_validation

        is_binary(raw_cam_validation) and String.trim(raw_cam_validation) != "" ->
          case Jason.decode(raw_cam_validation) do
            {:ok, decoded} when is_map(decoded) -> decoded
            _ -> %{}
          end

        true ->
          %{}
      end

    application_validation_issues =
      case Map.get(cam_validation_summary, "issues") do
        issues when is_list(issues) ->
          issues
          |> Enum.filter(fn issue ->
            is_map(issue) and
              (Map.get(issue, "scope") == "application" or
                 Map.get(issue, "entity_type") == "application")
          end)

        _ ->
          []
      end

    display_cam_validation_value = fn
      nil -> "—"
      "" -> "—"
      value when is_binary(value) -> String.trim(value)
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_integer(value) or is_float(value) -> to_string(value)
      value -> inspect(value)
    end

    application_validation_summary =
      if application_validation_issues == [] do
        []
      else
        rows =
          Enum.map(application_validation_issues, fn issue ->
            [
              ["text", Map.get(issue, "field_label") || Map.get(issue, "code") || "CAM validation"],
              ["text", display_cam_validation_value.(Map.get(issue, "source_value"))],
              ["text", "Review Required", [class: "text-xs font-semibold text-amber-700"]],
              [
                "text",
                Map.get(issue, "message") ||
                  "Review the extracted value against the original CAM before approval."
              ]
            ]
          end)

        [
          ["text", "CAM Validation", [class: "text-sm font-semibold text-amber-700 pb-2"]],
          [
            "table",
            [
              "Application Review Required",
              [
                [
                  ["text", "Review Item"],
                  ["text", "CAM Value / Context"],
                  ["text", "Status"],
                  ["text", "Checker Action"]
                ]
                | rows
              ]
            ],
            [class: "rounded-lg border border-amber-200 bg-amber-50 w-full"]
          ]
        ]
      end

    # Get application record - treat application as a single record
    records = [application]

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_status = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        "Live" -> ["badge-success", "Live"]
        "OnHold" -> ["badge-warning", "OnHold"]
        "Reject" -> ["badge-error", "Reject"]
        "Drop" -> ["badge-error", "Drop"]
        other -> to_string(other)
      end
    end

    format_priority = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        "High" -> ["badge-error", "High"]
        "Medium" -> ["badge-warning", "Medium"]
        "Low" -> ["badge-info", "Low"]
        other -> to_string(other)
      end
    end

    format_attachments = fn value ->
      case value do
        nil -> "-"
        %{} = att when map_size(att) == 0 -> "-"
        %{} = att when map_size(att) > 0 -> "#{map_size(att)} file(s)"
        list when is_list(list) and length(list) == 0 -> "-"
        list when is_list(list) and length(list) > 0 -> "#{length(list)} file(s)"
        _ -> "-"
      end
    end

    format_current_stage = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    table_form =
      [
        "table_form",
        %{
          title: "Application Overview",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Lender Unique ID",
              render: fn rec -> format_text.(Map.get(rec, :lender_unique_id) || Map.get(rec, "lender_unique_id")) end
            },
            %{
              label: "Primary borrower",
              render: fn rec -> format_text.(Map.get(rec, :primary_borrower) || Map.get(rec, "primary_borrower")) end
            },
            %{
              label: "Borrower Phone",
              render: fn rec -> format_text.(Map.get(rec, :primary_borrower_phone_number) || Map.get(rec, "primary_borrower_phone_number")) end
            },
            %{
              label: "Branch name",
              render: fn rec -> format_text.(Map.get(rec, :branch_name) || Map.get(rec, "branch_name")) end
            },
            %{
              label: "Status",
              render: fn rec -> format_status.(Map.get(rec, :status) || Map.get(rec, "status")) end
            },
            %{
              label: "Priority",
              render: fn rec -> format_priority.(Map.get(rec, :priority) || Map.get(rec, "priority")) end
            },
            %{
              label: "Current Stage",
              render: fn rec -> format_current_stage.(Map.get(rec, :current_stage) || Map.get(rec, "current_stage")) end
            },
            %{
              label: "Attachments",
              render: fn rec -> format_attachments.(Map.get(rec, :attachments) || Map.get(rec, "attachments")) end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("application")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.ProductApplicationLive.FormComponent,
              inner_id: "application-overview-" <> to_string(application.id || :new),
              layout_key: "application",
              module_assigns: %{
                application_id: application.id,
                product: Map.get(application, :product) || Map.get(application, "product")
              }
            ],
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  application: rec,
                  product: Map.get(application, :product) || Map.get(application, "product")
                }
              }
            end
          }
        }
      ]

    content_items =
      [
        ["text", "Review and manage application overview details including borrower information, status, priority, and current stage.", [class: "text-xs text-gray-500 pb-2"]]
      ] ++ application_validation_summary ++ [table_form]

    [
      [
        "application_overview",
        ["text", "Overview"],
        [
          "multi",
          content_items
        ]
      ]
    ]
  end
end

application_overview_encoded = application_overview_ast |> Macro.to_string() |> Base.encode64()

complete_sp_kyc_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils


    # Build 3C.1 section-level CAM validation. The workflow persists one generic
    # issue contract in application UDFD; each AST renders only its own section.
    validation_application =
      try do
        app_id = Map.get(application, :id) || Map.get(application, "id")
        if app_id, do: Dash.Applications.get_application!(app_id), else: application
      rescue
        _ -> application
      end

    validation_udfd =
      Map.get(validation_application, :udfd) ||
        Map.get(validation_application, "udfd") ||
        %{}

    raw_cam_validation = Map.get(validation_udfd, "__cam_validation_summary_v1")

    cam_validation_summary =
      cond do
        is_map(raw_cam_validation) -> raw_cam_validation
        is_binary(raw_cam_validation) and String.trim(raw_cam_validation) != "" ->
          case Jason.decode(raw_cam_validation) do
            {:ok, decoded} when is_map(decoded) -> decoded
            _ -> %{}
          end
        true -> %{}
      end

    cam_validation_issues =
      case Map.get(cam_validation_summary, "issues") do
        issues when is_list(issues) -> Enum.filter(issues, &is_map/1)
        _ -> []
      end

    display_cam_value = fn
      nil -> "—"
      "" -> "—"
      value when is_binary(value) -> String.trim(value)
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_integer(value) or is_float(value) -> to_string(value)
      value -> inspect(value)
    end

    normalize_cam_name = fn value ->
      value = to_string(value || "") |> String.trim()
      if value == "" do
        nil
      else
        value
        |> String.replace(~r/^(MR|MRS|MS|MISS|SHRI|SMT)\.?\s+/i, "")
        |> String.replace(~r/\s+/, " ")
        |> String.trim()
        |> String.upcase()
      end
    end

    build_cam_validation = fn sp, sp_id, section_name ->
      rows =
        cam_validation_issues
        |> Enum.filter(fn issue ->
          issue_id = Map.get(issue, "entity_id")
          issue_name = Map.get(issue, "entity_name")
          same_entity =
            (not is_nil(issue_id) and to_string(issue_id) == to_string(sp_id)) or
              (is_nil(issue_id) and normalize_cam_name.(issue_name) == normalize_cam_name.(Map.get(sp, :name) || Map.get(sp, "name")))

          Map.get(issue, "entity_type") == "sole_proprietorship" and
            Map.get(issue, "scope") != "application" and
            Map.get(issue, "section") == section_name and
            same_entity
        end)
        |> Enum.map(fn issue ->
          [
            ["text", Map.get(issue, "field_label") || Map.get(issue, "field") || "CAM field"],
            ["text", display_cam_value.(Map.get(issue, "source_value"))],
            ["text", "Review Required", [class: "text-xs font-semibold text-amber-700"]],
            ["text", Map.get(issue, "message") || "Review the extracted value against the original CAM and update the field if required."]
          ]
        end)

      if rows == [] do
        []
      else
        [
          ["text", "CAM Validation", [class: "text-sm font-semibold text-amber-700 pb-2"]],
          [
            "table",
            [
              "Review Required",
              [
                [
                  ["text", "Field"],
                  ["text", "CAM Value"],
                  ["text", "Status"],
                  ["text", "Checker Action"]
                ]
                | rows
              ]
            ],
            [class: "rounded-lg border border-amber-200 bg-amber-50 w-full"]
          ]
        ]
      end
    end

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = sp.id || :new
        tab_id = to_string(sp_id)

        kyc_entries = Map.get(sp, :sole_proprietorship_kyc_info, []) || []

        # Get applicant_type to conditionally show BKYC and Ownership Proof
        applicant_type = Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")
        is_applicant = applicant_type == "Applicant"

        # Check for PAN first
        # From master_schema.json: exact value is "PAN"
        pan_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(["PAN"], to_string(type))
          end)

        # If no PAN, check for Form 60 (declaration that they don't have PAN)
        # From master_schema.json: "Form60" (primary), "Form 60" (alias)
        form_60_aliases = ["Form60", "Form 60"]
        form_60_record =
          if pan_record do
            nil
          else
            Enum.find(kyc_entries, fn entry ->
              type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
              type && Enum.member?(form_60_aliases, to_string(type))
            end)
          end

        # If Form 60 exists, check for actual KYC documents (Voter ID, Driving License, etc.)
        # Note: Aadhaar is NOT included here as it's checked separately as a required document
        # From master_schema.json: exact values are "Voter ID", "Driving License", "Ration Card"
        kyc_document_aliases = [
          "Voter ID",
          "Driving License",
          "Ration Card"
        ]

        kyc_document_record =
          if pan_record || is_nil(form_60_record) do
            nil
          else
            # First, find all valid KYC documents (excluding Aadhaar)
            valid_kyc_docs =
              Enum.filter(kyc_entries, fn entry ->
                type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
                if type do
                  type_str = to_string(type)
                  # Explicitly exclude Aadhaar - it's checked separately as a required document
                  is_not_aadhaar = type_str != "Aadhar"
                  # Check if it matches any allowed KYC document (exact match)
                  is_valid_kyc = Enum.member?(kyc_document_aliases, type_str)
                  # Must be in allowed KYC document list AND not be Aadhaar
                  is_not_aadhaar && is_valid_kyc
                else
                  false
                end
              end)

            # Prioritize documents with attachments
            with_attachments =
              Enum.find(valid_kyc_docs, fn entry ->
                attachments = Map.get(entry, :attachments) || Map.get(entry, "attachments")
                cond do
                  is_map(attachments) -> map_size(attachments) > 0
                  is_list(attachments) -> length(attachments) > 0
                  attachments in [nil, "", %{}] -> false
                  true -> true
                end
              end)

            # If found one with attachments, use it; otherwise use first valid one
            with_attachments || List.first(valid_kyc_docs)
          end

        # PAN is satisfied if:
        # 1. PAN exists, OR
        # 2. Form 60 exists AND a KYC document exists WITH attachments
        kyc_doc_has_attachments =
          if kyc_document_record do
            attachments = Map.get(kyc_document_record, :attachments) || Map.get(kyc_document_record, "attachments")
            cond do
              is_map(attachments) -> map_size(attachments) > 0
              is_list(attachments) -> length(attachments) > 0
              attachments in [nil, "", %{}] -> false
              true -> true
            end
          else
            false
          end

        pan_satisfied = !is_nil(pan_record) || (!is_nil(form_60_record) && !is_nil(kyc_document_record) && kyc_doc_has_attachments)

        # For display and attachment checking:
        # - Use PAN if exists
        # - If Form 60 path, prioritize KYC document's attachments (more important than Form 60 itself)
        pan_display_record =
          cond do
            !is_nil(pan_record) -> pan_record
            !is_nil(kyc_document_record) -> kyc_document_record  # Prioritize KYC doc attachments
            !is_nil(form_60_record) -> form_60_record
            true -> nil
          end

        # Build display label
        # Use exact values from master_schema.json for display
        pan_display_label =
          cond do
            pan_record -> "PAN"
            form_60_record && kyc_document_record ->
              kyc_type = Map.get(kyc_document_record, :document_type) || Map.get(kyc_document_record, "document_type")
              kyc_label = to_string(kyc_type)  # Use exact value from schema
              "PAN (Form 60 + #{kyc_label})"
            form_60_record && is_nil(kyc_document_record) ->
              "PAN (Form 60 - Missing KYC)"
            true -> "PAN"
          end

        # Check for BKYC - Udhyam is mandatory
        # From master_schema.json: exact value is "Udhyam"
        udhyam_aliases = ["Udyam", "Udhyam"]
        udhyam_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(udhyam_aliases, to_string(type))
          end)

        # Check for BKYC - CPV is mandatory (along with Udhyam)
        # Note: CPV is not in master_schema.json, keeping minimal alias for backward compatibility
        cpv_aliases = ["CPV", "Customer Proof Verification"]
        cpv_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(cpv_aliases, to_string(type))
          end)

        # Check for Ownership Proof documents
        # From master_schema.json: exact values are "Electricity Bill", "Telephone Bill", "Water Bill",
        # "Broadband Bill", "Gas Bill", "Certificate from governing body"
        ownership_proof_aliases = [
          "Ownership Proof",
          "Electricity Bill",
          "Telephone Bill",
          "Water Bill",
          "Broadband Bill",
          "Gas Bill",
          "Certificate from governing body"
        ]

        ownership_proof_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(ownership_proof_aliases, to_string(type))
          end)

        # Check for Photo documents
        # From master_schema.json: exact value is "Photo"
        photo_aliases = ["Photo"]

        photo_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(photo_aliases, to_string(type))
          end)

        # Standard document checks (Aadhaar, BKYC/Udhyam, Ownership Proof, etc.)
        # BKYC and Ownership Proof only for Applicants, not Co-Applicants
        # From master_schema.json: "PAN" (exact), "Aadhar" (exact), "Photo" (exact)
        base_documents = [
          {pan_display_label, ["PAN"], pan_satisfied, pan_display_record},
          {"Aadhaar", ["Aadhar"], nil, nil},
          {"Photo", ["Photo"], nil, photo_record}
        ]

        # BKYC requires both Udhyam AND CPV
        bkyc_satisfied = !is_nil(udhyam_record) && !is_nil(cpv_record)

        # Check attachments for both BKYC documents
        udhyam_attachments = case udhyam_record do
          nil -> nil
          rec -> Map.get(rec, :attachments) || Map.get(rec, "attachments")
        end

        cpv_attachments = case cpv_record do
          nil -> nil
          rec -> Map.get(rec, :attachments) || Map.get(rec, "attachments")
        end

        udhyam_attachments_present = cond do
          is_map(udhyam_attachments) -> map_size(udhyam_attachments) > 0
          is_list(udhyam_attachments) -> length(udhyam_attachments) > 0
          udhyam_attachments in [nil, "", %{}] -> false
          true -> true
        end

        cpv_attachments_present = cond do
          is_map(cpv_attachments) -> map_size(cpv_attachments) > 0
          is_list(cpv_attachments) -> length(cpv_attachments) > 0
          cpv_attachments in [nil, "", %{}] -> false
          true -> true
        end

        bkyc_attachments_present = udhyam_attachments_present && cpv_attachments_present

        applicant_only_documents =
          if is_applicant do
            [
              {"BKYC (Udyam + CPV)", udhyam_aliases ++ cpv_aliases, bkyc_satisfied, {udhyam_record, cpv_record}},
              {"Ownership Proof", ownership_proof_aliases, nil, ownership_proof_record}
            ]
          else
            []
          end

        document_statuses =
          (base_documents ++ applicant_only_documents)
          |> Enum.map(fn {doc_label, aliases, satisfied_status, override_record} ->
            # Handle BKYC special case where override_record is a tuple {udhyam_record, cpv_record}
            {record, attachments_present_from_override} =
              case override_record do
                {udhyam_rec, cpv_rec} when is_tuple(override_record) ->
                  # This is BKYC - both records must exist
                  {override_record, bkyc_attachments_present}
                nil ->
                  # Use exact matching from master_schema.json
                  found_record = Enum.find(kyc_entries, fn entry ->
                    type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
                    type && Enum.member?(aliases, to_string(type))
                  end)
                  {found_record, nil}
                rec when not is_nil(rec) ->
                  {rec, nil}
                _ ->
                  {nil, nil}
              end

            # Use satisfied_status if provided, otherwise check record
            is_present =
              if satisfied_status != nil do
                satisfied_status
              else
                case record do
                  {udhyam_rec, cpv_rec} when is_tuple(record) ->
                    # BKYC: both must be present
                    !is_nil(udhyam_rec) && !is_nil(cpv_rec)
                  _ ->
                    !is_nil(record)
                end
              end

            attachments =
              if attachments_present_from_override != nil do
                # Use pre-computed attachment status for BKYC
                attachments_present_from_override
              else
                case record do
                  {udhyam_rec, cpv_rec} when is_tuple(record) ->
                    # BKYC: check attachments for both
                    udhyam_att = case udhyam_rec do
                      nil -> nil
                      r -> Map.get(r, :attachments) || Map.get(r, "attachments")
                    end
                    cpv_att = case cpv_rec do
                      nil -> nil
                      r -> Map.get(r, :attachments) || Map.get(r, "attachments")
                    end
                    udhyam_has_att = cond do
                      is_map(udhyam_att) -> map_size(udhyam_att) > 0
                      is_list(udhyam_att) -> length(udhyam_att) > 0
                      udhyam_att in [nil, "", %{}] -> false
                      true -> true
                    end
                    cpv_has_att = cond do
                      is_map(cpv_att) -> map_size(cpv_att) > 0
                      is_list(cpv_att) -> length(cpv_att) > 0
                      cpv_att in [nil, "", %{}] -> false
                      true -> true
                    end
                    udhyam_has_att && cpv_has_att
                  nil -> false
                  rec ->
                    att = Map.get(rec, :attachments) || Map.get(rec, "attachments")
                    cond do
                      is_map(att) -> map_size(att) > 0
                      is_list(att) -> length(att) > 0
                      att in [nil, "", %{}] -> false
                      true -> true
                    end
                end
              end

            attachments_present = if is_boolean(attachments), do: attachments, else: false

            # Extract Self Attested from UDF
            self_attested_value = case record do
              {udhyam_rec, cpv_rec} when is_tuple(record) ->
                # BKYC: check both records, prefer udhyam if available
                udhyam_udfd = case udhyam_rec do
                  nil -> %{}
                  r -> Map.get(r, :udfd) || Map.get(r, "udfd") || %{}
                end
                cpv_udfd = case cpv_rec do
                  nil -> %{}
                  r -> Map.get(r, :udfd) || Map.get(r, "udfd") || %{}
                end
                # Get from udhyam first, then cpv, then default to "-"
                Map.get(udhyam_udfd, "Self Attested") ||
                Map.get(cpv_udfd, "Self Attested") ||
                "-"
              nil -> "-"
              rec ->
                udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                Map.get(udfd, "Self Attested") || "-"
            end

            present_icon = if is_present, do: "✅", else: "❌"
            attachments_icon = if attachments_present, do: "✅", else: "❌"
            self_attested_display = if self_attested_value in ["Yes", "No"], do: self_attested_value, else: "-"

            {doc_label, present_icon, attachments_icon, self_attested_display}
          end)

        validation_table_rows =
          Enum.map(document_statuses, fn {doc_type, present_icon, attachments_icon, self_attested} ->
            [
              ["text", doc_type],
              ["text", present_icon],
              ["text", attachments_icon],
              ["text", self_attested]
            ]
          end)

        validation_table =
          [
            "table",
            [
              "Document Validation Checklist",
              [
                [
                  ["text", "Document/Proof"],
                  ["text", "Available"],
                  ["text", "Attachments"],
                  ["text", "Self Attested"]
                ] | validation_table_rows
              ]
            ],
            [class: "rounded-lg border border-gray-200 bg-white w-full max-w-sm"]
          ]

        # Check if Aadhaar exists
        # From master_schema.json: exact value is "Aadhar"
        aadhaar_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(["Aadhar"], to_string(type))
          end)

        # Check if there's a valid KYC document but Form 60 is missing (for warning message)
        valid_kyc_without_form60 =
          if is_nil(form_60_record) && is_nil(pan_record) && !is_nil(aadhaar_record) do
            # Check if any valid KYC document exists (using exact values from master_schema.json)
            Enum.find(kyc_entries, fn entry ->
              type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
              if type do
                type_str = to_string(type)
                # Explicitly exclude Aadhaar - it's checked separately
                is_not_aadhaar = type_str != "Aadhar"
                # Check if it matches any allowed KYC document (exact match)
                is_valid_kyc = Enum.member?(kyc_document_aliases, type_str)
                is_not_aadhaar && is_valid_kyc
              else
                false
              end
            end)
          else
            nil
          end

        quick_check_items =
          Enum.map(document_statuses, fn {doc_type, present_icon, attachments_icon, _self_attested_display} ->
            status_text =
              case present_icon do
                "✅" -> "Document captured"
                _ -> "Document pending"
              end

            attachment_text =
              case attachments_icon do
                "✅" -> "Attachments uploaded"
                _ -> "Attachments pending"
              end

            [
              ["text", doc_type],
              ["text", "#{present_icon} #{status_text} • #{attachments_icon} #{attachment_text}"]
            ]
          end)

        # Add informational message about core KYC documents
        # BKYC message only for Applicants
        info_message =
          if is_applicant do
            [
              [
                ["text", "ℹ️ Aadhaar & PAN are mandatory KYC documents & Udyam + CPV are mandatory BKYC documents", [class: "text-xs text-blue-600 font-medium mb-2"]],
                ["text", ""]
              ]
            ]
          else
            [
              [
                ["text", "ℹ️ Aadhaar & PAN are mandatory KYC documents", [class: "text-xs text-blue-600 font-medium mb-2"]],
                ["text", ""]
              ]
            ]
          end

        # Add warning if Form 60 is needed
        warning_message =
          if valid_kyc_without_form60 do
            kyc_type = Map.get(valid_kyc_without_form60, :document_type) || Map.get(valid_kyc_without_form60, "document_type")
            kyc_type_str = String.downcase(to_string(kyc_type))
            kyc_label =
              cond do
                String.contains?(kyc_type_str, "voter") -> "Voter ID"
                String.contains?(kyc_type_str, "driving") || String.contains?(kyc_type_str, "dl") -> "Driving License"
                String.contains?(kyc_type_str, "ration") -> "Ration Card"
                true -> String.replace(to_string(kyc_type), "_", " ") |> String.split() |> Enum.map(&String.capitalize/1) |> Enum.join(" ")
              end
            [
              [
                ["text", "⚠️ Form 60 is needed along with #{kyc_label} to consider it as alternative for PAN", [class: "text-xs text-orange-600 font-medium mb-2"]],
                ["text", ""]
              ]
            ]
          else
            []
          end

        # Combine items with info and warning messages
        all_quick_check_items = info_message ++ warning_message ++ quick_check_items

        quick_check_list =
          [
            "list",
            ["Quick Checklist", all_quick_check_items],
            [class: "rounded-lg border border-gray-200 bg-white"]
          ]

        validation_layout =
          [
            "layout",
            [nil,
             [
               ["column", "Document Validation", [validation_table]],
               ["column", "Quick Checklist", [quick_check_list]]
             ]
            ],
            [class: "grid gap-4 md:grid-cols-2"]
          ]

        table_form =
          [
            "table_form",
            %{
              title: "KYC Records",
              records: kyc_entries,
              row_id: &(&1.id),
              columns: [
                %{label: "Document", render: fn record -> record.document_type || "-" end},
                %{label: "Status", render: fn record -> record.verification_status || "-" end},
                %{label: "Document UID", render: fn record -> record.document_uid || "-" end},
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_kyc_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.KycInfoLive.FormComponent,
                  inner_id: "kyc-" <> tab_id,
                  layout_key: "sole_proprietorship_kyc_info",
                  module_assigns: %{
                    sole_proprietorship_id: sp.id,
                    sole_proprietorship_name: sp.name,
                  }
                ],
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: sp.id,
                      sole_proprietorship_name: sp.name,
                      kyc_info: record
                    }
                  }
                end
              }
            }
          ]

        [
          tab_id,
          ["text", "#{sp.name || "Sole Proprietor"} (#{sp.applicant_type || ""})"],
          [
            "multi",
            ([
              ["text", "Review KYC & BKYC proofs and ensure attachments are captured before proceeding.", [class: "text-xs text-gray-500 pb-2"]]
            ] ++ build_cam_validation.(sp, sp_id, "kyc_info") ++ [
              validation_layout,
              table_form
            ])
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-prop",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before completing KYC details."]
          ]]

        data ->
          data
      end

    [["kyc-tabs", ["text", "KYC Details"], ["tabs", tabs]]]
  end
end

complete_sp_kyc_encoded = complete_sp_kyc_ast |> Macro.to_string() |> Base.encode64()

sole_prop_bank_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils


    # Build 3C.1 section-level CAM validation. The workflow persists one generic
    # issue contract in application UDFD; each AST renders only its own section.
    validation_application =
      try do
        app_id = Map.get(application, :id) || Map.get(application, "id")
        if app_id, do: Dash.Applications.get_application!(app_id), else: application
      rescue
        _ -> application
      end

    validation_udfd =
      Map.get(validation_application, :udfd) ||
        Map.get(validation_application, "udfd") ||
        %{}

    raw_cam_validation = Map.get(validation_udfd, "__cam_validation_summary_v1")

    cam_validation_summary =
      cond do
        is_map(raw_cam_validation) -> raw_cam_validation
        is_binary(raw_cam_validation) and String.trim(raw_cam_validation) != "" ->
          case Jason.decode(raw_cam_validation) do
            {:ok, decoded} when is_map(decoded) -> decoded
            _ -> %{}
          end
        true -> %{}
      end

    cam_validation_issues =
      case Map.get(cam_validation_summary, "issues") do
        issues when is_list(issues) -> Enum.filter(issues, &is_map/1)
        _ -> []
      end

    display_cam_value = fn
      nil -> "—"
      "" -> "—"
      value when is_binary(value) -> String.trim(value)
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_integer(value) or is_float(value) -> to_string(value)
      value -> inspect(value)
    end

    normalize_cam_name = fn value ->
      value = to_string(value || "") |> String.trim()
      if value == "" do
        nil
      else
        value
        |> String.replace(~r/^(MR|MRS|MS|MISS|SHRI|SMT)\.?\s+/i, "")
        |> String.replace(~r/\s+/, " ")
        |> String.trim()
        |> String.upcase()
      end
    end

    build_cam_validation = fn sp, sp_id, section_name ->
      rows =
        cam_validation_issues
        |> Enum.filter(fn issue ->
          issue_id = Map.get(issue, "entity_id")
          issue_name = Map.get(issue, "entity_name")
          same_entity =
            (not is_nil(issue_id) and to_string(issue_id) == to_string(sp_id)) or
              (is_nil(issue_id) and normalize_cam_name.(issue_name) == normalize_cam_name.(Map.get(sp, :name) || Map.get(sp, "name")))

          Map.get(issue, "entity_type") == "sole_proprietorship" and
            Map.get(issue, "scope") != "application" and
            Map.get(issue, "section") == section_name and
            same_entity
        end)
        |> Enum.map(fn issue ->
          [
            ["text", Map.get(issue, "field_label") || Map.get(issue, "field") || "CAM field"],
            ["text", display_cam_value.(Map.get(issue, "source_value"))],
            ["text", "Review Required", [class: "text-xs font-semibold text-amber-700"]],
            ["text", Map.get(issue, "message") || "Review the extracted value against the original CAM and update the field if required."]
          ]
        end)

      if rows == [] do
        []
      else
        [
          ["text", "CAM Validation", [class: "text-sm font-semibold text-amber-700 pb-2"]],
          [
            "table",
            [
              "Review Required",
              [
                [
                  ["text", "Field"],
                  ["text", "CAM Value"],
                  ["text", "Status"],
                  ["text", "Checker Action"]
                ]
                | rows
              ]
            ],
            [class: "rounded-lg border border-amber-200 bg-amber-50 w-full"]
          ]
        ]
      end
    end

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
            ([
              ["text", "Review and manage bank account details for this sole proprietorship.", [class: "text-xs text-gray-500 pb-2"]]
            ] ++ build_cam_validation.(sp, sp_id, "bank_accounts") ++ [
              table_form
            ])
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

sole_prop_bank_info_encoded = sole_prop_bank_info_ast |> Macro.to_string() |> Base.encode64()

sole_prop_banking_analysis_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        financial_infos =
          case Map.get(sp, :sole_proprietorship_financial_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        financial_infos
        |> Enum.flat_map(fn info ->
          bank_accounts =
            case Map.get(info, :sole_proprietorship_bank_accounts) do
              list when is_list(list) -> list
              %{} = account -> [account]
              _ -> []
            end

          bank_accounts
          |> Enum.map(fn account ->
            account_id = account.id || :new
            label = [sp.name || "Sole Proprietor", account.bank_name || "Bank"] |> Enum.reject(&is_nil/1) |> Enum.join(" - ")
            analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []

            table_form =
              [
                "table_form",
                %{
                  title: "Banking Analysis",
                  records: analyses,
                  row_id: &(&1.id),
                  columns: [
                    %{label: "Statement From", render: fn record ->
                        case record.statement_from do
                          nil -> "-"
                          date -> Date.to_string(date)
                        end
                      end},
                    %{label: "Statement To", render: fn record ->
                        case record.statement_to do
                          nil -> "-"
                          date -> Date.to_string(date)
                        end
                      end},
                    %{label: "Last Txn", render: fn record ->
                        case record.last_transaction_date do
                          nil -> "-"
                          date -> Date.to_string(date)
                        end
                      end},
                    %{label: "Avg Balance", render: fn record ->
                        case record.average_bank_balance do
                          %Money{} = money -> Money.to_string(money)
                          %{amount: amount} -> to_string(amount)
                          nil -> "-"
                          other -> to_string(other)
                        end
                      end},
                    Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_banking_analysis")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.SoleProprietorship.SoleProprietorshipBankingAnalysisLive.FormComponent,
                      inner_id: "bank-analysis-" <> to_string(account_id),
                      layout_key: "sole_proprietorship_banking_analysis",
                      module_assigns: %{
                        sole_proprietorship_id: sp.id,
                        sole_proprietorship_name: sp.name,
                        sole_proprietorship_financial_info_id: info.id,
                        sole_proprietorship_bank_account_id: account.id,
                        sole_proprietorship_bank_name: account.bank_name
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          sole_proprietorship_id: sp.id,
                          sole_proprietorship_name: sp.name,
                          sole_proprietorship_financial_info_id: info.id,
                          sole_proprietorship_bank_account_id: account.id,
                          sole_proprietorship_bank_name: account.bank_name
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          sole_proprietorship_id: sp.id,
                          sole_proprietorship_name: sp.name,
                          sole_proprietorship_financial_info_id: info.id,
                          sole_proprietorship_bank_account_id: account.id,
                          sole_proprietorship_bank_name: account.bank_name,
                          sole_proprietorship_banking_analysis: record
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
                  ["text", "Evaluate statement periods and utilisation metrics captured for this bank account.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]

            [
              "bank-analysis-" <> to_string(account_id),
              ["text", label],
              section
            ]
          end)
        end)
      end)
      |> case do
        [] ->
          [[
            "no-bank-analysis",
            ["text", "No Bank Accounts"],
            ["text", "Add banking information before recording analysis details."]
          ]]

        data ->
          data
      end

    [["sole-prop-banking-analysis", ["text", "Banking Analysis"], ["tabs", tabs]]]
  end
end

sole_prop_banking_analysis_encoded = sole_prop_banking_analysis_ast |> Macro.to_string() |> Base.encode64()

sole_prop_banking_analysis_breakdowns_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    alias DashWeb.Utils.Layout, as: LayoutUtils
    # Industry Margin Lookup Table
    industry_margin_table = %{
      "Agri cultivation" => %{"U" => 75, "R" => 75},
      "Dairy / Milk production" => %{"U" => 65, "R" => 65},
      "Allied agri activities" => %{"U" => 55, "R" => 55},
      "Retail Trade" => %{"U" => 25, "R" => 25},
      "Wholesale Trade" => %{"U" => 15, "R" => 15},
      "Manufacturing" => %{"U" => 30, "R" => 30},
      "Services / Job works" => %{"U" => 45, "R" => 45},
      "Salary / Rental / Pension / Interest" => %{"U" => 100, "R" => 100}
    }

    # Assessment & FOIR calculations (simplified)
    current_assessment = :business_credits
    loan_requirement = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") || %{}
    udfd = Map.get(loan_requirement, :udfd) || Map.get(loan_requirement, "udfd") || %{}
    product = Map.get(udfd, "Product") || "UBL1"

    sole_props =
      application
      |> then(fn app ->
        Map.get(app, :sole_proprietorships) ||
          Map.get(app, "sole_proprietorships") ||
          []
      end)
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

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

    get_business_info = fn sp, idx ->
      business_infos =
        Map.get(sp, :sole_proprietorship_business_info) ||
          Map.get(sp, "sole_proprietorship_business_info") ||
          []
        |> case do
          list when is_list(list) -> list
          %{} = info -> [info]
          _ -> []
        end

      case business_infos do
        [] -> %{}
        infos ->
          wrapped_idx = rem(idx, length(infos))
          Enum.at(infos, wrapped_idx) || %{}
      end
    end

    get_industry_margin = fn sp, idx ->
      business_info = get_business_info.(sp, idx)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      business_info_udf = Map.get(business_info, :udfd) || Map.get(business_info, "udfd") || %{}
      locality_str = Map.get(business_info_udf, "Locality Type") || ""
      business_name_normalized = (nob || "") |> String.trim()

      margin_map =
        case Map.get(industry_margin_table, business_name_normalized) do
          nil ->
            found_key =
              Enum.find(Map.keys(industry_margin_table), fn key ->
                String.downcase(String.trim(key)) == String.downcase(business_name_normalized)
              end)

            if found_key, do: Map.get(industry_margin_table, found_key), else: %{"U" => 20, "R" => 25}

          found ->
            found
        end

      # Check for semi-urban first (before urban, since "semi-urban" contains "urban")
      is_semi_urban = String.contains?(String.downcase(locality_str || ""), "semi-urban")
      is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
      is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

      cond do
        is_rural or is_semi_urban -> Map.get(margin_map, "R", 25)
        is_urban -> Map.get(margin_map, "U", 20)
        true -> Map.get(margin_map, "U", 20)
      end
    end

    extract_operating_expenses_rupees = fn other_income_records ->
      other_income_records
      |> Enum.reduce(0, fn record, acc ->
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

    # Compute global avg_business_credits_rupees for factoring calculation
    compute_avg_business_credits_rupees = fn ->
      sole_props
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
        {total, count} -> total / count / 100  # Convert paise to rupees
      end
    end

    avg_business_credits_rupees = compute_avg_business_credits_rupees.()

    get_business_info = fn sp, idx ->
      business_infos =
        Map.get(sp, :sole_proprietorship_business_info) ||
          Map.get(sp, "sole_proprietorship_business_info") ||
          []
        |> case do
          list when is_list(list) -> list
          %{} = info -> [info]
          _ -> []
        end

      Enum.at(business_infos, idx) || List.first(business_infos) || %{}
    end

    get_industry_margin = fn sp, idx ->
      business_info = get_business_info.(sp, idx)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      business_info_udf = Map.get(business_info, :udfd) || Map.get(business_info, "udfd") || %{}
      locality_str = Map.get(business_info_udf, "Locality Type") || ""
      business_name_normalized = (nob || "") |> String.trim()

      margin_map =
        case Map.get(industry_margin_table, business_name_normalized) do
          nil ->
            found_key =
              Enum.find(Map.keys(industry_margin_table), fn key ->
                String.downcase(String.trim(key)) == String.downcase(business_name_normalized)
              end)

            if found_key, do: Map.get(industry_margin_table, found_key), else: %{"U" => 20, "R" => 25}

          found ->
            found
        end

      # Check for semi-urban first (before urban, since "semi-urban" contains "urban")
      is_semi_urban = String.contains?(String.downcase(locality_str || ""), "semi-urban")
      is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
      is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

      cond do
        is_rural or is_semi_urban -> Map.get(margin_map, "R", 25)
        is_urban -> Map.get(margin_map, "U", 20)
        true -> Map.get(margin_map, "U", 20)
      end
    end

    compute_business_income_for_foir_paise = fn ->
      sole_props
      |> Enum.reduce(0, fn sp, acc ->
        financial_infos =
          case Map.get(sp, :sole_proprietorship_financial_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        # Flatten analyses across all bank accounts to maintain a consistent index -> business_info mapping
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

          industry_margin = get_industry_margin.(sp, analysis_idx)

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
      sole_props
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
        |> Enum.with_index()
        |> Enum.reduce(acc, fn {record, record_idx}, acc2 ->
          udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

          month1 = Map.get(udfd_record, "Month 1 Revenue") || Map.get(record, :month_1_revenue) || Map.get(record, "month_1_revenue")
          month2 = Map.get(udfd_record, "Month 2 Revenue") || Map.get(udfd_record, "Month 2 Revenue*") || Map.get(record, :month_2_revenue) || Map.get(record, "month_2_revenue")
          month3 = Map.get(udfd_record, "Month 3 Revenue") || Map.get(udfd_record, "Month 3 Revenue*") || Map.get(record, :month_3_revenue) || Map.get(record, "month_3_revenue")

          amount1 = parse_udf_number.(month1)
          amount2 = parse_udf_number.(month2)
          amount3 = parse_udf_number.(month3)

          # Always divide by 3, regardless of zero values
          average_net_monthly_revenue_rupees = div(amount1 + amount2 + amount3, 3)

          total_operating_expenses_rupees =
            extract_operating_expenses_rupees.([record])

          base_revenue_rupees = average_net_monthly_revenue_rupees

          # Apply factoring: 1.0 if avg_business_credits/base_revenue > 0.75, else 0.75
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

          industry_margin = get_industry_margin.(sp, record_idx)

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
      sole_props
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

            per_month_sale_value =
              Map.get(record, :value_1) ||
                Map.get(record, "value_1") || 0

            sale_price_value =
              Map.get(record, :field_2) ||
                Map.get(record, "field_2") || 0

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

            # Apply factoring: 1.0 if avg_business_credits/revenue > 0.75, else 0.75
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

            industry_margin = get_industry_margin.(sp, itr_idx)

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
      sole_props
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
      sole_props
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
            obligated_for_foir =
              Map.get(loan, :obligated_for_foir) || Map.get(loan, "obligated_for_foir") || false

            if obligated_for_foir do
              acc3
            else
              monthly_obligations =
                Map.get(loan, :monthly_obligations) || Map.get(loan, "monthly_obligations")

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

    applied_loan_amount =
      Map.get(loan_requirement, :applied_loan_amount) || Map.get(loan_requirement, "applied_loan_amount")

    applied_loan_interest =
      Map.get(loan_requirement, :applied_loan_interest) || Map.get(loan_requirement, "applied_loan_interest")

    applied_loan_tenure =
      Map.get(loan_requirement, :applied_loan_tenure) || Map.get(loan_requirement, "applied_loan_tenure")

    prospective_emi_paise =
      case {applied_loan_amount, applied_loan_interest, applied_loan_tenure} do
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

    pd_allowed_for_ubl2 =
      product == "UBL2" and is_number(foir_business) and is_number(foir_kachha) and foir_business > 50 and foir_kachha > 50

    assessment_options =
      case product do
        "UBL2" ->
          [{:business_credits, foir_business}, {:kachha_bills, foir_kachha}] ++
            (if pd_allowed_for_ubl2, do: [{:pd_income, foir_pd}], else: [])

        _ ->
          [{:business_credits, foir_business}, {:kachha_bills, foir_kachha}, {:pd_income, foir_pd}]
      end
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
        value when is_number(value) ->
          :erlang.float_to_binary(value * 1.0, decimals: 2) <> "%"
        _ ->
          "Enter Data"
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
        ["text", "Kachha Bills FOIR"],
        ["text", format_foir.(foir_kachha) <> selected_indicator.(:kachha_bills)]
      ],
      [
        ["text", "PD Income Assessment FOIR"],
        ["text", format_foir.(foir_pd) <> selected_indicator.(:pd_income)]
      ]
    ]

    comparison_table = [
      "list",
      ["Assessment Selection - FOIR", comparison_table_rows],
      [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
    ]

    total_income_considered_paise = salary_income_paise + selected_income_paise

    # Calculate Personal Expenses
    total_personal_expenses_paise = sole_props
      |> Enum.reduce(0, fn sp, total ->
        financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
          list when is_list(list) -> List.first(list) || %{}
          %{} = info -> info
          _ -> %{}
        end

        other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
          Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
          []

        sp_personal_expenses = Enum.reduce(other_income_entries, 0, fn entry, sum ->
          personal_expenses = Map.get(entry, :sole_proprietorship_personal_expenses) ||
            Map.get(entry, "sole_proprietorship_personal_expenses") ||
            %{}

          personal_expenses_list = case personal_expenses do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

          Enum.reduce(personal_expenses_list, sum, fn pe_record, acc ->
            personal_expenses_udf = Map.get(pe_record, :udfd) ||
              Map.get(pe_record, "udfd") ||
              %{}

            # Extract specific core expense fields
            house_rent = Map.get(pe_record, :house_rent_per_month) || Map.get(pe_record, "house_rent_per_month")
            children_education = Map.get(pe_record, :children_education_per_month) || Map.get(pe_record, "children_education_per_month")
            medical_cost = Map.get(pe_record, :medical_cost_per_month) || Map.get(pe_record, "medical_cost_per_month")
            other_personal_expense = Map.get(pe_record, :other_personal_expense_per_month) || Map.get(pe_record, "other_personal_expense_per_month")

            core_expenses_paise = [house_rent, children_education, medical_cost, other_personal_expense]
              |> Enum.reduce(0, fn value, field_acc ->
                if value != nil do
                  amount_rupees = parse_money_rupees.(value)
                  field_acc + trunc(amount_rupees * 100)
                else
                  field_acc
                end
              end)

            # Extract specific UDF fields from personal expenses
            udf_field_names = ["Life Insurance", "Health Insurance", "Vehicle Insurance", "Chit fund", "Electricity", "Groceries"]
            udf_expenses_paise = udf_field_names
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

    # Calculate Free Cash Flows
    free_cash_flows_paise = total_income_considered_paise - existing_emi_paise - prospective_emi_paise - total_personal_expenses_paise

    # Calculate Unsecured POS
    unsecured_loan_types = [
      "Personal Loan",
      "Business Loan",
      "Credit Card",
      "BNPL",
      "Cash Credit",
      "Overdraft",
      "XYZ Loan",
      "JLG / MFI loan",
      "Consumer Durable loan",
      "Other Unsecured Term loan",
      "Other unsecured loan"
    ]

    unsecured_pos_paise = sole_props
      |> Enum.reduce(0, fn sp, total ->
        credit_infos = Map.get(sp, :sole_proprietorship_credit_info) ||
          Map.get(sp, "sole_proprietorship_credit_info") ||
          []
          |> case do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        sp_unsecured = Enum.reduce(credit_infos, 0, fn ci, sum ->
          existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) ||
            Map.get(ci || %{}, "sole_proprietorship_existing_loans", []) ||
            []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          loans_unsecured = Enum.reduce(existing_loans, 0, fn loan, unsecured_sum ->
            loan_type = Map.get(loan || %{}, :loan_type, "") ||
              Map.get(loan || %{}, "loan_type", "") ||
              ""

            outstanding_amount_value = Map.get(loan || %{}, :outstanding_amount, %{amount: 0}) ||
              Map.get(loan || %{}, "outstanding_amount", %{amount: 0}) ||
              %{amount: 0}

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

    # Calculate Gross Assessed Annual Turnover
    # Determine which source type was used (same logic as assessment selection)
    # Check if PD Income is allowed (UBL2 gate: both Business Credits and Kachha Bills FOIR > 50%)
    pd_allowed_for_turnover =
      case product do
        "UBL2" -> is_number(foir_business) and is_number(foir_kachha) and foir_business > 50 and foir_kachha > 50
        _ -> true
      end

    # Build assessment options for turnover calculation (same logic as FOIR selection)
    turnover_assessment_options =
      [{:banking_credit, business_income_for_foir_paise}, {:other_income, kachha_income_for_foir_paise}] ++
      (if pd_allowed_for_turnover, do: [{:pd_income, pd_income_for_foir_paise}], else: [])
      |> Enum.filter(fn {_k, v} -> is_number(v) and v > 0 end)

    # Select the assessment with maximum income_for_foir for turnover calculation
    {overall_source_type_for_turnover, _} = case turnover_assessment_options do
      [] -> {:banking_credit, business_income_for_foir_paise}  # Default fallback
      options -> Enum.max_by(options, fn {_k, v} -> v end)
    end

    # Calculate monthly base revenue based on source type (recalculate base revenue, not income_for_foir)
    monthly_base_revenue_rupees = case overall_source_type_for_turnover do
      :other_income ->
        # Sum of average net monthly revenues from all other_income records
        sole_props
        |> Enum.reduce(0, fn sp, acc ->
          financial_info = Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

          other_income_records = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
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
            month1 = Map.get(udfd_record, "Month 1 Revenue") || Map.get(record, :month_1_revenue) || Map.get(record, "month_1_revenue")
            month2 = Map.get(udfd_record, "Month 2 Revenue") || Map.get(udfd_record, "Month 2 Revenue*") || Map.get(record, :month_2_revenue) || Map.get(record, "month_2_revenue")
            month3 = Map.get(udfd_record, "Month 3 Revenue") || Map.get(udfd_record, "Month 3 Revenue*") || Map.get(record, :month_3_revenue) || Map.get(record, "month_3_revenue")
            amount1 = parse_udf_number.(month1)
            amount2 = parse_udf_number.(month2)
            amount3 = parse_udf_number.(month3)
            avg_revenue_rupees = div(amount1 + amount2 + amount3, 3)
            acc2 + avg_revenue_rupees
          end)
        end)

      :banking_credit ->
        # Sum of average business credits from all banking breakdown records
        sole_props
        |> Enum.reduce(0, fn sp, acc ->
          financial_info = Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

          bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts) ||
            Map.get(financial_info, "sole_proprietorship_bank_accounts") ||
            []

          bank_accounts
          |> Enum.reduce(acc, fn account, acc2 ->
            analyses = Map.get(account, :sole_proprietorship_banking_analysis) ||
              Map.get(account, "sole_proprietorship_banking_analysis") ||
              []

            analyses
            |> Enum.reduce(acc2, fn analysis, acc3 ->
              breakdowns = Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                []
                |> case do
                  nil -> []
                  list when is_list(list) -> list
                  %{} = record -> [record]
                  _ -> []
                end

              {total_credits, count} = breakdowns
              |> Enum.reduce({0, 0}, fn record, {total_acc, count_acc} ->
                credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                  Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                  %{}

                business_credits_amount = case Map.get(credit, :business_credits) ||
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

              avg_credits_rupees = case count do
                0 -> 0
                c -> (total_credits / 100) / c
              end

              acc3 + avg_credits_rupees
            end)
          end)
        end)

      :pd_income ->
        # Sum of total net revenues from all ITR income sources
        sole_props
        |> Enum.reduce(0, fn sp, acc ->
          financial_info = Map.get(sp, :sole_proprietorship_financial_info) ||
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

            total_revenue_rupees = income_sources
            |> Enum.reduce(0, fn record, revenue_acc ->
              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
              per_month_sale = Map.get(record, :value_1) ||
                Map.get(record, "value_1") || 0
              sale_price = Map.get(record, :field_2) ||
                Map.get(record, "field_2") || 0

              per_month_rupees = parse_udf_number.(per_month_sale)
              sale_price_rupees = parse_udf_number.(sale_price)
              operating_expense_value = Map.get(udfd, "Operating Expense") ||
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

    # Calculate total salary income (annual)
    total_salary_annual_rupees = sole_props
      |> Enum.reduce(0, fn sp, total ->
        financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
          list when is_list(list) -> List.first(list) || %{}
          %{} = info -> info
          _ -> %{}
        end

        salary_entries = Map.get(financial_info, :sole_proprietorship_salary) ||
          Map.get(financial_info, "sole_proprietorship_salary") ||
          []

        sp_salary = Enum.reduce(salary_entries, 0, fn salary_record, sum ->
          net_salary_value = Map.get(salary_record, :net_salary) ||
            Map.get(salary_record, "net_salary")
          net_salary_rupees = parse_money_rupees.(net_salary_value)
          sum + net_salary_rupees
        end)

        total + sp_salary
      end)

    # Gross Assessed Annual Turnover = (monthly base revenue * 12) + (total salary * 12)
    gross_assessed_annual_turnover_rupees = (monthly_base_revenue_rupees * 12) + (total_salary_annual_rupees * 12)

    # Calculate Unsecured Leverage
    applied_loan_amount_rupees = parse_money_rupees.(applied_loan_amount)
    total_unsecured_exposure_rupees = (unsecured_pos_paise / 100) + applied_loan_amount_rupees

    unsecured_leverage_percentage = if gross_assessed_annual_turnover_rupees > 0 do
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
      if selected_assessment == current_assessment and is_number(selected_foir) do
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
          ]
          # [
          #   ["text", "Unsecured POS"],
          #   ["text", format_money_from_paise.(unsecured_pos_paise)]
          # ],
          # [
          #   ["text", "Unsecured Leverage"],
          #   ["text", format_percentage.(unsecured_leverage_percentage)]
          # ]
        ]
      else
        []
      end

    show_foir_table_global = length(foir_table_rows_global) > 0

    tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        financial_infos =
          case Map.get(sp, :sole_proprietorship_financial_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        financial_infos
        |> Enum.flat_map(fn info ->
          bank_accounts =
            case Map.get(info, :sole_proprietorship_bank_accounts) do
              list when is_list(list) -> list
              %{} = account -> [account]
              _ -> []
            end

          # Collect all analyses from all accounts with account reference for global indexing
          all_analyses_with_accounts = bank_accounts
            |> Enum.flat_map(fn account ->
              analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []
              Enum.map(analyses, fn analysis -> {analysis, account} end)
            end)

          all_analyses_with_accounts
          |> Enum.with_index()
          |> Enum.map(fn {{analysis, account}, analysis_idx} ->
              analysis_id = analysis.id || :new

              statement_from = case Map.get(analysis, :statement_from) || Map.get(analysis, "statement_from") do
                nil -> nil
                %Date{} = date -> Date.to_string(date)
                date_str when is_binary(date_str) -> date_str
                _ -> nil
              end

              statement_to = case Map.get(analysis, :statement_to) || Map.get(analysis, "statement_to") do
                nil -> nil
                %Date{} = date -> Date.to_string(date)
                date_str when is_binary(date_str) -> date_str
                _ -> nil
              end

              period_label = [statement_from, statement_to]
                |> Enum.reject(&is_nil/1)
                |> case do
                  [] -> "Analysis"
                  dates -> Enum.join(dates, " to ")
                end

              label = [sp.name || "Sole Proprietor", account.bank_name || "Bank", period_label]
                |> Enum.reject(&is_nil/1)
                |> Enum.join(" - ")

              breakdowns = Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                []

              breakdown_records =
                case breakdowns do
                  nil -> []
                  list when is_list(list) -> list
                  %{} = record -> [record]
                  _ -> []
                end

              format_money = fn value ->
                case value do
                  %Money{} = money -> Money.to_string(money)
                  %{amount: amount} -> to_string(amount)
                  nil -> "-"
                  "" -> "-"
                  other -> to_string(other)
                end
              end

              format_float = fn value ->
                cond do
                  value in [nil, ""] -> "-"
                  is_number(value) -> :erlang.float_to_binary(value * 1.0, decimals: 2)
                  true -> to_string(value)
                end
              end

              format_date = fn value ->
                case value do
                  nil -> "-"
                  %Date{} = date -> Date.to_string(date)
                  date_str when is_binary(date_str) -> date_str
                  _ -> "-"
                end
              end

              format_integer = fn value ->
                case value do
                  nil -> "-"
                  "" -> "-"
                  value when is_integer(value) -> to_string(value)
                  value when is_binary(value) -> value
                  _ -> "-"
                end
              end

              # Calculate total operating expenses from other_income_and_expenses
              # Sum of "Monthly expense amount 1", "Monthly expense amount 2", and "Monthly expense amount 3" from all records
              other_income_records =
                Map.get(info, :sole_proprietorship_other_income_and_expenses) ||
                  Map.get(info, "sole_proprietorship_other_income_and_expenses") ||
                  []
                |> case do
                  list when is_list(list) -> list
                  %{} = record -> [record]
                  _ -> []
                end

              # Helper function to extract expense amount from a record
              extract_expense_amount = fn record, field_name ->
                number = case field_name do
                  "Monthly expense amount 1" -> "1"
                  "Monthly expense amount 2" -> "2"
                  "Monthly expense amount 3" -> "3"
                  _ ->
                    case Regex.run(~r/(\d+)$/, field_name) do
                      [_, num] -> num
                      _ -> nil
                    end
                end

                snake_case = field_name
                  |> String.downcase()
                  |> String.replace(" ", "_")

                value = Map.get(record, String.to_atom(snake_case)) ||
                  Map.get(record, snake_case) ||
                  (if number do
                    Map.get(record, String.to_atom("monthly_expense_amount_#{number}")) ||
                    Map.get(record, "monthly_expense_amount_#{number}") ||
                    Map.get(record, String.to_atom("monthly_expense_amount#{number}")) ||
                    Map.get(record, "monthly_expense_amount#{number}")
                  else
                    nil
                  end) ||
                  (fn ->
                    business_expenses = Map.get(record, :sole_proprietorship_business_expenses) ||
                      Map.get(record, "sole_proprietorship_business_expenses")

                    case business_expenses do
                      %{} = be when map_size(be) > 0 ->
                        Map.get(be, String.to_atom(snake_case)) ||
                        Map.get(be, snake_case) ||
                        (if number do
                          Map.get(be, String.to_atom("monthly_expense_amount_#{number}")) ||
                          Map.get(be, "monthly_expense_amount_#{number}") ||
                          Map.get(be, String.to_atom("monthly_expense_amount#{number}")) ||
                          Map.get(be, "monthly_expense_amount#{number}")
                        else
                          nil
                        end)
                      _ -> nil
                    end
                  end).()

                case value do
                  %Money{} = money -> div(money.amount, 100)
                  %{amount: amount} = map ->
                    case Map.get(map, :currency) do
                      :INR -> div(amount, 100)
                      _ -> amount
                    end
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

              # Sum all monthly expense amounts (1, 2, 3) from all records
              total_operating_expenses_rupees =
                other_income_records
                |> Enum.reduce(0, fn record, acc ->
                  expense1 = extract_expense_amount.(record, "Monthly expense amount 1")
                  expense2 = extract_expense_amount.(record, "Monthly expense amount 2")
                  expense3 = extract_expense_amount.(record, "Monthly expense amount 3")

                  record_total = expense1 + expense2 + expense3
                  acc + record_total
                end)

              total_operating_expenses_money =
                case total_operating_expenses_rupees do
                  0 -> nil
                  total_rupees -> %Money{amount: total_rupees * 100, currency: :INR}
                end

              # Calculate average business credits from all breakdown records
              {total_business_credits, record_count} =
                breakdown_records
                |> Enum.reduce({0, 0}, fn record, {acc_total, acc_count} ->
                  credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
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
                    nil -> {acc_total, acc_count}
                    amount -> {acc_total + amount, acc_count + 1}
                  end
                end)

              average_business_credits_money =
                case record_count do
                  0 -> nil
                  count ->
                    average_amount = div(total_business_credits, count)
                    %Money{amount: average_amount, currency: :INR}
                end

              # Calculate Net Monthly Income (before factoring)
              # For first banking analysis (analysis_idx == 0): Average Business Credits - Operating Expenses
              # For subsequent analyses: Average Business Credits (no deduction)
              net_monthly_income_money =
                if analysis_idx == 0 do
                  # First analysis: deduct operating expenses
                case {average_business_credits_money, total_operating_expenses_money} do
                  {nil, _} -> nil
                  {_, nil} -> average_business_credits_money
                  {%Money{amount: avg_amount}, %Money{amount: exp_amount}} ->
                    net_amount = avg_amount - exp_amount
                    %Money{amount: net_amount, currency: :INR}
                  end
                else
                  # Subsequent analyses: no deduction, use average business credits directly
                  average_business_credits_money
                end

              # Calculate Income Considered for FOIR
              # Use analysis index to get corresponding business_info (matching BRE logic)
              business_info_index = analysis_idx
              business_info = Enum.at(Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || [], business_info_index) || List.first(Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []) || %{}
              # Extract UDF same way as BRE
              business_info_udf = Map.get(business_info, :udfd, %{}) || Map.get(business_info, "udfd") || %{}
              # Get nature_of_business - only from direct field (not in UDF per schema)
              nature_of_business = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
              # Get locality - only "Locality Type" from UDF (no asterisks per UDC definition)
              locality_str = Map.get(business_info_udf, "Locality Type", "") || ""

              # Factoring Ratio for Business Credits: Always 1
              factoring_ratio = 1

              # Base Revenue = Average Business Credits (convert to rupees)
              base_revenue_rupees = case average_business_credits_money do
                %Money{amount: amount} -> amount / 100
                _ -> 0
              end

              # Net Income After Factoring
              net_income_after_factoring_rupees = case net_monthly_income_money do
                %Money{amount: amount} -> (amount / 100) * factoring_ratio
                _ -> nil
              end

              # Net Margin
              net_margin = case {net_income_after_factoring_rupees, base_revenue_rupees} do
                {nil, _} -> nil
                {_, 0} -> nil
                {net_inc, base_rev} when net_inc != nil and base_rev > 0 ->
                  (net_inc / base_rev) * 100
                _ -> nil
              end

              # Industry Margin
              industry_margin = case nature_of_business do
                nil -> nil
                nob ->
                  # Normalize business name: trim whitespace
                  business_name_normalized = (nob || "") |> String.trim()

                  # Try exact match first, then case-insensitive lookup
                  margin_map = case Map.get(industry_margin_table, business_name_normalized) do
                    nil ->
                      # Try case-insensitive lookup
                      found_key = Enum.find(Map.keys(industry_margin_table), fn key ->
                        String.downcase(String.trim(key)) == String.downcase(business_name_normalized)
                      end)
                      if found_key, do: Map.get(industry_margin_table, found_key), else: %{"U" => 20, "R" => 25}
                    found -> found
                  end

                  # Check for semi-urban first (before urban, since "semi-urban" contains "urban")
                  is_semi_urban = String.contains?(String.downcase(locality_str || ""), "semi-urban")
                  is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
                  is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

                  # Match BRE logic: check rural/semi-urban first, then urban, default to urban
                  cond do
                    is_rural or is_semi_urban -> Map.get(margin_map, "R", 25)
                    is_urban -> Map.get(margin_map, "U", 20)
                    true -> Map.get(margin_map, "U", 20)  # Default to urban if neither found
                  end
              end

              # Effective Margin
              effective_margin = case {net_margin, industry_margin} do
                {nil, _} -> nil
                {_, nil} -> nil
                {net_m, ind_m} when net_m != nil and ind_m != nil ->
                  min(net_m, ind_m)
                _ -> nil
              end

              # Income Considered for FOIR (apply industry/locality margin)
              income_considered_money =
                case {effective_margin, base_revenue_rupees} do
                  {eff, base} when is_number(eff) and base > 0 ->
                    %Money{amount: trunc(base * (eff / 100) * 100), currency: :INR}
                  _ ->
                    nil
                end

              income_considered_for_foir_money = income_considered_money

              breakdown_table =
                [
                  "table_form",
                  %{
                    title: "Banking Analysis Breakdowns",
                    records: breakdown_records,
                    row_id: fn record ->
                      case Map.get(record, :id) do
                        nil ->
                          case Map.get(record, "id") do
                            nil -> to_string(System.unique_integer([:positive]))
                            id -> to_string(id)
                          end
                        id -> to_string(id)
                      end
                    end,
                    columns: [
                      %{
                        label: "Month",
                        render: fn record ->
                          month = Map.get(record, :month) || Map.get(record, "month")
                          case month do
                            nil ->
                              # Check UDF field - try both "Month" and "Month"
                              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
                              Map.get(udfd, "Month") || Map.get(udfd, "Month") || "-"
                            "" -> "-"
                            value -> to_string(value)
                          end
                        end
                      },
                      %{
                        label: "Total Credits",
                        render: fn record ->
                          credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                            Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                            %{}

                          # First check if total_credits is already stored
                          total_credits_value = Map.get(credit, :total_credits) || Map.get(credit, "total_credits")

                          case total_credits_value do
                            %Money{} = money -> format_money.(money)
                            %{amount: amount, currency: currency} ->
                              currency_atom = case currency do
                                atom when is_atom(atom) -> atom
                                "INR" -> :INR
                                "USD" -> :USD
                                str when is_binary(str) ->
                                  try do
                                    String.to_existing_atom(str)
                                  rescue
                                    ArgumentError -> :INR
                                  end
                                _ -> :INR
                              end
                              format_money.(%Money{amount: amount, currency: currency_atom})
                            amount when is_integer(amount) and amount > 0 -> format_money.(%Money{amount: amount, currency: :INR})
                            _ ->
                              # Calculate total credits from business_credits + non_business_credits
                              # Both should be in paise for Money structs
                              business_credits_amount =
                                case Map.get(credit, :business_credits) || Map.get(credit, "business_credits") do
                                  %Money{} = money -> money.amount  # Already in paise
                                  %{amount: amount} -> amount  # Already in paise
                                  amount when is_integer(amount) -> amount  # Assume paise if integer
                                  _ -> 0
                                end

                              non_business_credits_amount =
                                case Map.get(credit, :non_business_credits) || Map.get(credit, "non_business_credits") do
                                  %Money{} = money -> money.amount  # Already in paise
                                  %{amount: amount} -> amount  # Already in paise
                                  amount when is_integer(amount) ->
                                    # Check if business_credits is Money (in paise) - if so, non_business_credits integer is likely in rupees
                                    business_is_money = case Map.get(credit, :business_credits) || Map.get(credit, "business_credits") do
                                      %Money{} -> true
                                      %{amount: _} -> true
                                      _ -> false
                                    end
                                    # If business_credits is Money, assume non_business_credits integer is in rupees, convert to paise
                                    if business_is_money do
                                      amount * 100  # Convert rupees to paise
                                    else
                                      amount  # Both are integers, assume same unit (paise)
                                    end
                                  _ -> 0
                                end

                              total_credits_paise = business_credits_amount + non_business_credits_amount
                              case total_credits_paise do
                                0 -> "-"
                                _ -> format_money.(%Money{amount: total_credits_paise, currency: :INR})
                              end
                          end
                        end
                      },
                      %{
                        label: "Non Business Credits",
                        render: fn record ->
                          credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                            Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                            %{}
                          format_integer.(Map.get(credit, :non_business_credits) || Map.get(credit, "non_business_credits"))
                        end
                      },
                      %{
                        label: "Business Credits",
                        render: fn record ->
                          credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                            Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                            %{}
                          format_money.(Map.get(credit, :business_credits) || Map.get(credit, "business_credits"))
                        end
                      },
                      Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_banking_analysis_breakdown")
                    ],
                    form: %{
                      action_form: [
                        target_module: DashWeb.SoleProprietorship.SoleProprietorshipBankingAnalysisBreakdownLive.FormComponent,
                        inner_id: "banking-breakdown-" <> to_string(analysis_id),
                        layout_key: "sole_proprietorship_banking_analysis_breakdown",
                        module_assigns: %{
                          sole_proprietorship_id: sp.id,
                          sole_proprietorship_name: sp.name,
                          sole_proprietorship_financial_info_id: info.id,
                          sole_proprietorship_bank_account_id: account.id,
                          sole_proprietorship_bank_name: account.bank_name,
                          sole_proprietorship_banking_analysis_id: analysis.id
                        }
                      ],
                      on_new: fn _ctx ->
                        %{
                          action: :new,
                          module_assigns: %{
                            sole_proprietorship_id: sp.id,
                            sole_proprietorship_name: sp.name,
                            sole_proprietorship_financial_info_id: info.id,
                            sole_proprietorship_bank_account_id: account.id,
                            sole_proprietorship_bank_name: account.bank_name,
                            sole_proprietorship_banking_analysis_id: analysis.id
                          }
                        }
                      end,
                      on_edit: fn record, _ctx ->
                        %{
                          action: :edit,
                          module_assigns: %{
                            sole_proprietorship_id: sp.id,
                            sole_proprietorship_name: sp.name,
                            sole_proprietorship_financial_info_id: info.id,
                            sole_proprietorship_bank_account_id: account.id,
                            sole_proprietorship_bank_name: account.bank_name,
                            sole_proprietorship_banking_analysis_id: analysis.id,
                            sole_proprietorship_banking_analysis_breakdown: record
                          }
                        }
                      end
                    }
                  }
                ]

              summary_rows = [
                [
                  ["text", "Average Business Credits"],
                  ["text", case average_business_credits_money do
                    %Money{} = money -> format_money.(money)
                    nil -> "-"
                    _ -> "-"
                  end]
                ],
                [
                  ["text", "Operating Expenses"],
                  ["text", case total_operating_expenses_money do
                    %Money{} = money -> format_money.(money)
                    nil -> "-"
                    _ -> "-"
                  end]
                ],
                [
                  ["text", "Net Monthly Income (before factoring)"],
                  ["text", case net_monthly_income_money do
                    %Money{} = money -> format_money.(money)
                    nil -> "-"
                    _ -> "-"
                  end]
                ],
                [
                  ["text", "Income Considered for FOIR"],
                  ["text", format_money.(income_considered_money)]
                ]
              ]

              summary_list =
                [
                  "list",
                  ["Income Summary", summary_rows],
                  [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                ]

              # Use pre-calculated FOIR values (calculated once at application level for consistency)
              foir_table = cond do
                show_foir_table_global ->
                  [
                    "list",
                    ["FOIR Calculation", foir_table_rows_global],
                    [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                  ]
                selected_assessment == :none ->
                  ["text", "FOIR not available – no valid assessment option", [class: "text-sm text-amber-600 bg-amber-50 p-3 rounded-lg mb-4"]]
                true ->
                  nil
              end

              section =
                [
                  "multi",
                  [
                    ["text", "Review business credits, non-business credits, total credits, and operating expenses for this banking analysis breakdown.", [class: "text-xs text-gray-500 pb-2"]],
                    ["text", "Add new record for every Month", [class: "text-s text-black-500 pb-2"]],
                    comparison_table,
                    summary_list
                  ] ++ (if foir_table, do: [foir_table], else: []) ++ [
                    breakdown_table
                  ]
                ]

              [
                "banking-breakdown-" <> to_string(analysis_id),
                ["text", label],
                section
              ]
            end)
        end)
      end)
      |> case do
        [] ->
          [[
            "no-banking-breakdowns",
            ["text", "No Banking Analysis Breakdowns"],
            ["text", "Add banking analysis before recording breakdown details."]
          ]]

        data ->
          data
      end

    [["sole-prop-banking-breakdowns", ["text", "Banking Analysis Breakdowns"], ["tabs", tabs]]]
  end
end

sole_prop_banking_analysis_breakdowns_encoded = sole_prop_banking_analysis_breakdowns_ast |> Macro.to_string() |> Base.encode64()

sole_prop_credit_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils


    # Build 3C.1 section-level CAM validation. The workflow persists one generic
    # issue contract in application UDFD; each AST renders only its own section.
    validation_application =
      try do
        app_id = Map.get(application, :id) || Map.get(application, "id")
        if app_id, do: Dash.Applications.get_application!(app_id), else: application
      rescue
        _ -> application
      end

    validation_udfd =
      Map.get(validation_application, :udfd) ||
        Map.get(validation_application, "udfd") ||
        %{}

    raw_cam_validation = Map.get(validation_udfd, "__cam_validation_summary_v1")

    cam_validation_summary =
      cond do
        is_map(raw_cam_validation) -> raw_cam_validation
        is_binary(raw_cam_validation) and String.trim(raw_cam_validation) != "" ->
          case Jason.decode(raw_cam_validation) do
            {:ok, decoded} when is_map(decoded) -> decoded
            _ -> %{}
          end
        true -> %{}
      end

    cam_validation_issues =
      case Map.get(cam_validation_summary, "issues") do
        issues when is_list(issues) -> Enum.filter(issues, &is_map/1)
        _ -> []
      end

    display_cam_value = fn
      nil -> "—"
      "" -> "—"
      value when is_binary(value) -> String.trim(value)
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_integer(value) or is_float(value) -> to_string(value)
      value -> inspect(value)
    end

    normalize_cam_name = fn value ->
      value = to_string(value || "") |> String.trim()
      if value == "" do
        nil
      else
        value
        |> String.replace(~r/^(MR|MRS|MS|MISS|SHRI|SMT)\.?\s+/i, "")
        |> String.replace(~r/\s+/, " ")
        |> String.trim()
        |> String.upcase()
      end
    end

    build_cam_validation = fn sp, sp_id, section_name ->
      rows =
        cam_validation_issues
        |> Enum.filter(fn issue ->
          issue_id = Map.get(issue, "entity_id")
          issue_name = Map.get(issue, "entity_name")
          same_entity =
            (not is_nil(issue_id) and to_string(issue_id) == to_string(sp_id)) or
              (is_nil(issue_id) and normalize_cam_name.(issue_name) == normalize_cam_name.(Map.get(sp, :name) || Map.get(sp, "name")))

          Map.get(issue, "entity_type") == "sole_proprietorship" and
            Map.get(issue, "scope") != "application" and
            Map.get(issue, "section") == section_name and
            same_entity
        end)
        |> Enum.map(fn issue ->
          [
            ["text", Map.get(issue, "field_label") || Map.get(issue, "field") || "CAM field"],
            ["text", display_cam_value.(Map.get(issue, "source_value"))],
            ["text", "Review Required", [class: "text-xs font-semibold text-amber-700"]],
            ["text", Map.get(issue, "message") || "Review the extracted value against the original CAM and update the field if required."]
          ]
        end)

      if rows == [] do
        []
      else
        [
          ["text", "CAM Validation", [class: "text-sm font-semibold text-amber-700 pb-2"]],
          [
            "table",
            [
              "Review Required",
              [
                [
                  ["text", "Field"],
                  ["text", "CAM Value"],
                  ["text", "Status"],
                  ["text", "Checker Action"]
                ]
                | rows
              ]
            ],
            [class: "rounded-lg border border-amber-200 bg-amber-50 w-full"]
          ]
        ]
      end
    end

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
            ([
              ["text", "Capture bureau pulls, scores, and consent history for this proprietor.", [class: "text-xs text-gray-500 pb-2"]]
            ] ++ build_cam_validation.(sp, sp_id, "credit_info") ++ [
              table_form
            ])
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

sole_prop_credit_info_encoded = sole_prop_credit_info_ast |> Macro.to_string() |> Base.encode64()

sole_prop_business_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    # Build 3C.0 section-level CAM validation. Read the latest application so
    # the AST sees validation metadata written by the CAM workflow.
    validation_application =
      try do
        app_id = Map.get(application, :id) || Map.get(application, "id")
        if app_id, do: Dash.Applications.get_application!(app_id), else: application
      rescue
        _ -> application
      end

    validation_udfd =
      Map.get(validation_application, :udfd) ||
        Map.get(validation_application, "udfd") ||
        %{}

    raw_cam_validation = Map.get(validation_udfd, "__cam_validation_summary_v1")

    cam_validation_summary =
      cond do
        is_map(raw_cam_validation) -> raw_cam_validation
        is_binary(raw_cam_validation) and String.trim(raw_cam_validation) != "" ->
          case Jason.decode(raw_cam_validation) do
            {:ok, decoded} when is_map(decoded) -> decoded
            _ -> %{}
          end
        true -> %{}
      end

    cam_validation_issues =
      case Map.get(cam_validation_summary, "issues") do
        issues when is_list(issues) -> Enum.filter(issues, &is_map/1)
        _ -> []
      end

    display_cam_value = fn
      nil -> "—"
      "" -> "—"
      value when is_binary(value) -> String.trim(value)
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_integer(value) or is_float(value) -> to_string(value)
      value -> inspect(value)
    end
    sole_props = (Map.get(application, :sole_proprietorships, []) || [])
    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = sp.id || :new
        tab_id = to_string(sp_id)

        business_info =
          Map.get(sp, :sole_proprietorship_business_info, [])

        form_records =
          case business_info do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end


        normalize_cam_name = fn value ->
          value = to_string(value || "") |> String.trim()
          if value == "" do
            nil
          else
            value
            |> String.replace(~r/^(MR|MRS|MS|MISS|SHRI|SMT)\.?\s+/i, "")
            |> String.replace(~r/\s+/, " ")
            |> String.trim()
            |> String.upcase()
          end
        end

        business_validation_rows =
          cam_validation_issues
          |> Enum.filter(fn issue ->
            issue_id = Map.get(issue, "entity_id")
            issue_name = Map.get(issue, "entity_name")
            same_entity =
              (not is_nil(issue_id) and to_string(issue_id) == to_string(sp_id)) or
                (is_nil(issue_id) and normalize_cam_name.(issue_name) == normalize_cam_name.(sp.name))

            Map.get(issue, "entity_type") == "sole_proprietorship" and
              Map.get(issue, "scope") != "application" and
              Map.get(issue, "section") == "business_info" and
              same_entity
          end)
          |> Enum.map(fn issue ->
            [
              ["text", Map.get(issue, "field_label") || Map.get(issue, "field") || "CAM field"],
              ["text", display_cam_value.(Map.get(issue, "source_value"))],
              ["text", "Review Required", [class: "text-xs font-semibold text-amber-700"]],
              ["text", Map.get(issue, "message") || "Review the extracted value against the original CAM and update the field if required."]
            ]
          end)

        business_validation_summary =
          if business_validation_rows == [] do
            []
          else
            [
              ["text", "CAM Validation", [class: "text-sm font-semibold text-amber-700 pb-2"]],
              [
                "table",
                [
                  "Review Required",
                  [
                    [
                      ["text", "Field"],
                      ["text", "CAM Value"],
                      ["text", "Status"],
                      ["text", "Checker Action"]
                    ]
                    | business_validation_rows
                  ]
                ],
                [class: "rounded-lg border border-amber-200 bg-amber-50 w-full"]
              ]
            ]
          end

        table_form =
          [
            "table_form",
            %{
              title: "Business Information",
              records: form_records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{
                  label: "Business Name",
                  render: fn record ->
                    Map.get(record, :business_name) ||
                      Map.get(record, "business_name") ||
                      "-"
                  end
                },
                %{
                  label: "Business Type",
                  render: fn record ->
                    Map.get(record, :nature_of_business) ||
                      Map.get(record, "nature_of_business") ||
                      "-"
                  end
                },
                %{
                  label: "Incorporation Date[as per Udhyam]",
                  render: fn record ->
                    Map.get(record, :date_of_incorporation) ||
                      Map.get(record, "date_of_incorporation") ||
                      "-"
                  end
                },
                %{
                  label: "Years In Business",
                  render: fn record ->
                    value =
                      Map.get(record, :years_in_business) ||
                        Map.get(record, "years_in_business")

                    if value in [nil, ""] do
                      "-"
                    else
                      to_string(value)
                    end
                  end
                },
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_business_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent,
                  inner_id: "business-info-" <> tab_id,
                  layout_key: "sole_proprietorship_business_info",
                  module_assigns: %{
                    sole_proprietorship_id: sp.id,
                    sole_proprietorship_name: sp.name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: sp.id,
                      sole_proprietorship_name: sp.name
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: sp.id,
                      sole_proprietorship_name: sp.name,
                      business_info: record
                    }
                  }
                end
              }
            }
          ]

        content =
          [
            "multi",
            [
              ["text", "Capture and maintain the core business profile.", [class: "text-xs text-gray-500 pb-2"]]
            ] ++ business_validation_summary ++ [table_form]
          ]

        [
          "business-info-" <> tab_id,
          ["text", sp.name || "Sole Proprietor"],
          content
        ]
      end)
      |> case do
        [] ->
          [[
            "no-business-info",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before capturing business information."]
          ]]

        data ->
          data
      end

    [["sole-prop-business-info", ["text", "Business Information"], ["tabs", tabs]]]
  end
end

sole_prop_business_info_encoded = sole_prop_business_info_ast |> Macro.to_string() |> Base.encode64()

sole_prop_office_address_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = (Map.get(application, :sole_proprietorships, []) || [])
      |> Enum.filter(& &1.applicant_type == "Applicant")

    tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        business_infos =
          case Map.get(sp, :sole_proprietorship_business_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        business_infos
        |> Enum.map(fn business_info ->
          business_info_id = Map.get(business_info, :id) || Map.get(business_info, "id") || :new

          office_addresses =
            case Map.get(business_info, :sole_proprietorship_office_address) do
              list when is_list(list) -> list
              %{} = address -> [address]
              _ -> []
            end

          business_name = Map.get(business_info, :business_name) || Map.get(business_info, "business_name") || "Business"

          # Capture variables for closures
          captured_business_name = business_name
          captured_business_info_id = business_info_id
          captured_sp_id = Map.get(sp, :id) || Map.get(sp, "id")
          captured_sp_name = Map.get(sp, :name) || Map.get(sp, "name")

          label =
            [sp.name || "Sole Proprietor", business_name]
            |> Enum.reject(&is_nil/1)
            |> Enum.join(" - ")

          format_text = fn value ->
            case value do
              nil -> "-"
              "" -> "-"
              other when is_binary(other) -> String.trim(other)
              other -> to_string(other)
            end
          end

          format_integer = fn value ->
            case value do
              nil -> "-"
              "" -> "-"
              value when is_integer(value) -> to_string(value)
              value when is_binary(value) -> value
              _ -> "-"
            end
          end

          table_form =
            [
              "table_form",
              %{
                title: "Office Addresses",
                records: office_addresses,
                row_id: fn record ->
                  case Map.get(record, :id) do
                    nil ->
                      case Map.get(record, "id") do
                        nil -> to_string(System.unique_integer([:positive]))
                        id -> to_string(id)
                      end
                    id -> to_string(id)
                  end
                end,
                columns: [
                  %{
                    label: "Address",
                    render: fn record ->
                      format_text.(Map.get(record, :address) || Map.get(record, "address"))
                    end
                  },
                  %{
                    label: "City",
                    render: fn record ->
                      format_text.(Map.get(record, :city) || Map.get(record, "city"))
                    end
                  },
                  %{
                    label: "State",
                    render: fn record ->
                      format_text.(Map.get(record, :state) || Map.get(record, "state"))
                    end
                  },
                  %{
                    label: "Pincode",
                    render: fn record ->
                      format_integer.(Map.get(record, :pincode) || Map.get(record, "pincode"))
                    end
                  },
                  %{
                    label: "District",
                    render: fn record ->
                      format_text.(Map.get(record, :district) || Map.get(record, "district"))
                    end
                  },
                  Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_office_address")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.SoleProprietorship.SoleProprietorshipOfficeAddressLive.FormComponent,
                    inner_id: "office-address-" <> to_string(captured_business_info_id),
                    layout_key: "sole_proprietorship_office_address",
                    module_assigns: %{
                      sole_proprietorship_id: captured_sp_id,
                      sole_proprietorship_name: captured_sp_name,
                      sole_proprietorship_business_info_id: captured_business_info_id,
                      sole_proprietorship_business_info_name: captured_business_name
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        sole_proprietorship_id: captured_sp_id,
                        sole_proprietorship_name: captured_sp_name,
                        sole_proprietorship_business_info_id: captured_business_info_id,
                        sole_proprietorship_business_info_name: captured_business_name
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                        sole_proprietorship_id: captured_sp_id,
                        sole_proprietorship_name: captured_sp_name,
                        sole_proprietorship_business_info_id: captured_business_info_id,
                        sole_proprietorship_business_info_name: captured_business_name,
                        sole_proprietorship_office_address: record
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
                ["text", "Record and manage office addresses for this business location.", [class: "text-xs text-gray-500 pb-2"]],
                table_form
              ]
            ]

          [
            "office-address-" <> to_string(captured_business_info_id),
            ["text", label],
            section
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-office-address",
            ["text", "No Business Information"],
            ["text", "Add business information before recording office addresses."]
          ]]

        data ->
          data
      end

    [["sole-prop-office-address", ["text", "Office Addresses"], ["tabs", tabs]]]
  end
end

sole_prop_office_address_encoded = sole_prop_office_address_ast |> Macro.to_string() |> Base.encode64()

sole_prop_existing_loans_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils


    # Build 3C.1 section-level CAM validation. The workflow persists one generic
    # issue contract in application UDFD; each AST renders only its own section.
    validation_application =
      try do
        app_id = Map.get(application, :id) || Map.get(application, "id")
        if app_id, do: Dash.Applications.get_application!(app_id), else: application
      rescue
        _ -> application
      end

    validation_udfd =
      Map.get(validation_application, :udfd) ||
        Map.get(validation_application, "udfd") ||
        %{}

    raw_cam_validation = Map.get(validation_udfd, "__cam_validation_summary_v1")

    cam_validation_summary =
      cond do
        is_map(raw_cam_validation) -> raw_cam_validation
        is_binary(raw_cam_validation) and String.trim(raw_cam_validation) != "" ->
          case Jason.decode(raw_cam_validation) do
            {:ok, decoded} when is_map(decoded) -> decoded
            _ -> %{}
          end
        true -> %{}
      end

    cam_validation_issues =
      case Map.get(cam_validation_summary, "issues") do
        issues when is_list(issues) -> Enum.filter(issues, &is_map/1)
        _ -> []
      end

    display_cam_value = fn
      nil -> "—"
      "" -> "—"
      value when is_binary(value) -> String.trim(value)
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_integer(value) or is_float(value) -> to_string(value)
      value -> inspect(value)
    end

    normalize_cam_name = fn value ->
      value = to_string(value || "") |> String.trim()
      if value == "" do
        nil
      else
        value
        |> String.replace(~r/^(MR|MRS|MS|MISS|SHRI|SMT)\.?\s+/i, "")
        |> String.replace(~r/\s+/, " ")
        |> String.trim()
        |> String.upcase()
      end
    end

    build_cam_validation = fn sp, sp_id, section_name ->
      rows =
        cam_validation_issues
        |> Enum.filter(fn issue ->
          issue_id = Map.get(issue, "entity_id")
          issue_name = Map.get(issue, "entity_name")
          same_entity =
            (not is_nil(issue_id) and to_string(issue_id) == to_string(sp_id)) or
              (is_nil(issue_id) and normalize_cam_name.(issue_name) == normalize_cam_name.(Map.get(sp, :name) || Map.get(sp, "name")))

          Map.get(issue, "entity_type") == "sole_proprietorship" and
            Map.get(issue, "scope") != "application" and
            Map.get(issue, "section") == section_name and
            same_entity
        end)
        |> Enum.map(fn issue ->
          [
            ["text", Map.get(issue, "field_label") || Map.get(issue, "field") || "CAM field"],
            ["text", display_cam_value.(Map.get(issue, "source_value"))],
            ["text", "Review Required", [class: "text-xs font-semibold text-amber-700"]],
            ["text", Map.get(issue, "message") || "Review the extracted value against the original CAM and update the field if required."]
          ]
        end)

      if rows == [] do
        []
      else
        [
          ["text", "CAM Validation", [class: "text-sm font-semibold text-amber-700 pb-2"]],
          [
            "table",
            [
              "Review Required",
              [
                [
                  ["text", "Field"],
                  ["text", "CAM Value"],
                  ["text", "Status"],
                  ["text", "Checker Action"]
                ]
                | rows
              ]
            ],
            [class: "rounded-lg border border-amber-200 bg-amber-50 w-full"]
          ]
        ]
      end
    end

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new

        credit_infos =
          case Map.get(sp, :sole_proprietorship_credit_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        credit_infos
        |> Enum.map(fn info ->
          credit_info_id = info.id

          loans =
            case Map.get(info, :sole_proprietorship_existing_loans) do
              list when is_list(list) -> list
              %{} = loan -> [loan]
              _ -> []
            end

          label =
            [sp.name || "Sole Proprietor", info.credit_bureau || "Bureau"]
            |> Enum.reject(&is_nil/1)
            |> Enum.join(" - ")

          existing_loans_validation = build_cam_validation.(sp, sp_id, "existing_loans")

          content =
            [
              "multi",
              ([
                ["text", "Document active obligations and their repayment details.", [class: "text-xs text-gray-500 pb-2"]]
              ] ++ existing_loans_validation ++ [
                [
                  "table_form",
                  %{
                    title: "Existing Loans",
                    records: loans,
                    row_id: &(&1.id || Map.get(&1, "id") || to_string(System.unique_integer([:positive]))),
                    columns: [
                      %{label: "Lender", render: fn record -> Map.get(record, :lender_name) || Map.get(record, "lender_name") || "-" end},
                      %{label: "Loan Amount", render: fn record ->
                          case Map.get(record, :loan_amount) || Map.get(record, "loan_amount") do
                            %Money{} = money -> Money.to_string(money)
                            %{amount: amount} -> to_string(amount)
                            nil -> "-"
                            other -> to_string(other)
                          end
                        end},
                      %{label: "Outstanding", render: fn record ->
                          case Map.get(record, :outstanding_amount) || Map.get(record, "outstanding_amount") do
                            %Money{} = money -> Money.to_string(money)
                            %{amount: amount} -> to_string(amount)
                            nil -> "-"
                            other -> to_string(other)
                          end
                        end},
                      %{label: "Status", render: fn record -> Map.get(record, :loan_status) || Map.get(record, "loan_status") || "-" end},
                      %{label: "Monthly EMI", render: fn record ->
                          case Map.get(record, :monthly_obligations) || Map.get(record, "monthly_obligations") do
                            %Money{} = money -> Money.to_string(money)
                            %{amount: amount} -> to_string(amount)
                            nil -> "-"
                            other -> to_string(other)
                          end
                        end},
                      Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_existing_loans")
                    ],
                    form: %{
                      action_form: [
                        target_module: DashWeb.SoleProprietorship.ExistingLoansLive.FormComponent,
                        inner_id: "existing-loans-" <> to_string(credit_info_id || :new),
                        layout_key: "sole_proprietorship_existing_loans",
                        module_assigns: %{
                          sole_proprietorship_id: sp.id,
                          sole_proprietorship_name: sp.name,
                          sole_proprietorship_credit_info_id: credit_info_id,
                          sole_proprietorship_credit_bureau: info.credit_bureau
                        }
                      ],
                      on_new: fn _ctx ->
                        %{
                          action: :new,
                          module_assigns: %{
                            sole_proprietorship_id: sp.id,
                            sole_proprietorship_name: sp.name,
                            sole_proprietorship_credit_info_id: credit_info_id,
                            sole_proprietorship_credit_bureau: info.credit_bureau
                          }
                        }
                      end,
                      on_edit: fn record, _ctx ->
                        %{
                          action: :edit,
                          module_assigns: %{
                            existing_loans: record
                          }
                        }
                      end
                    }
                  }
                ]
              ])
            ]

          [
            "existing-loans-" <> to_string(credit_info_id || :new),
            ["text", label],
            content
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-existing-loans",
            ["text", "No Credit Information"],
            ["text", "Add credit information before recording existing loans."]
          ]]

        data ->
          data
      end

    [["sole-prop-existing-loans", ["text", "Existing Loans"], ["tabs", tabs]]]
  end
end

sole_prop_existing_loans_encoded = sole_prop_existing_loans_ast |> Macro.to_string() |> Base.encode64()

sole_prop_verification_details_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = sp.id || :new
        tab_id = to_string(sp_id)

        verification_details =
          case Map.get(sp, :sole_proprietorship_verification_details, []) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Verification Details",
              records: verification_details,
              row_id: &(&1.id || Map.get(&1, "id") || to_string(System.unique_integer([:positive]))),
              columns: [
                %{label: "Visit By", render: fn record -> Map.get(record, :visit_by) || Map.get(record, "verification_by") || "-" end},
                %{label: "Verifcation Status", render: fn record -> Map.get(record, :verification_status) || Map.get(record, "verification_status") || "-" end},
                %{label: "Visit On", render: fn record ->
                    case Map.get(record, :visit_on) || Map.get(record, "verification_on") do
                      nil -> "-"
                      date -> Date.to_string(date)
                    end
                  end},
                %{label: "Remarks", render: fn record -> Map.get(record, :verification_comments) || Map.get(record, "verification_comments") || "-" end},
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_verification_details")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.VerificationDetailsLive.FormComponent,
                  inner_id: "verification-details-" <> tab_id,
                  layout_key: "sole_proprietorship_verification_details",
                  module_assigns: %{
                    sole_proprietorship_id: sp.id,
                    sole_proprietorship_name: sp.name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: sp.id,
                      sole_proprietorship_name: sp.name
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: sp.id,
                      sole_proprietorship_name: sp.name,
                      verification_details: record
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
              ["text", "Track verification progress, dates, and remarks.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]

        [
          "verification-details-" <> tab_id,
          ["text", sp.name || "Sole Proprietor"],
          section
        ]
      end)
      |> case do
        [] ->
          [[
            "no-verification-details",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding verification details."]
          ]]

        data ->
          data
      end

    [["sole-prop-verification-details", ["text", "Verification Details"], ["tabs", tabs]]]
  end
end

sole_prop_verification_details_encoded = sole_prop_verification_details_ast |> Macro.to_string() |> Base.encode64()



sole_prop_itr_financials_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = sp.id || :new
        tab_id = to_string(sp_id)

        financial_info = Map.get(sp, :sole_proprietorship_financial_info, %{})
        financial_info_id = financial_info |> Map.get(:id) || Map.get(financial_info, "id")

        itr_records = Map.get(financial_info, :sole_proprietorship_itr_and_financials, [])

        # Generate year options: current year - 3 to current year + 3 in format "YYYY-YYYY"
        current_year = Date.utc_today().year
        year_options =
          (current_year - 1)..(current_year + 3)
          |> Enum.map(fn year ->
            "#{year}-#{year + 1}"
          end)

          sole_proprietorship_itr_and_financials_layout = DashWeb.SoleProprietorship.SoleProprietorshipITRAndFinancialsLive.Utils.default_layout()
          |> Enum.map(fn
            ["finance_type" = f, _, _] -> [f, "Finance Type", ["options", ["PD Based assessment as per Table below", "Average of L3M kachha bills", "Average L3M Business Credit in Bank"]]]
            ["financial_year" = f, _, _] -> [f, "Financial Year", ["options", year_options]]
            x -> x
          end)
          |> Enum.filter(fn [x | _] ->
            x in ["finance_type", "financial_year"]
          end)
          |> LayoutUtils.attachments_at_bottom()

        table_form =
          [
            "table_form",
            %{
              title: "ITR & Financials",
              records: itr_records,
              row_id: &(&1.id || Map.get(&1, "id") || to_string(System.unique_integer([:positive]))),
              columns: [
                %{label: "Financial Year", render: fn record ->
                    Map.get(record, :financial_year) ||
                      Map.get(record, "financial_year") ||
                      "-"
                  end},
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.SoleProprietorshipITRAndFinancialsLive.FormComponent,
                  inner_id: "itr-financials-" <> tab_id,
                  layout_key: "sole_proprietorship_itr_and_financials",
                  layout: sole_proprietorship_itr_and_financials_layout,
                  module_assigns: %{
                    sole_proprietorship_id: sp.id,
                    sole_proprietorship_name: sp.name,
                    sole_proprietorship_financial_info_id: financial_info_id
                  }
                ],
                on_new: fn _context ->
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
                      sole_proprietorship_financial_info_id: record.sole_proprietorship_financial_info_id,
                      sole_proprietorship_itr_and_financials: record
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
              ["text", "Summarise income tax returns and key financial figures.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]

        [
          "itr-financials-" <> tab_id,
          ["text", sp.name || "Sole Proprietor"],
          section
        ]
      end)
      |> case do
        [] ->
          [[
            "no-itr-financials",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding ITR and financials."]
          ]]

        data ->
          data
      end

    [["sole-prop-itr-financials", ["text", "ITR & Financials"], ["tabs", tabs]]]
  end
end

sole_prop_itr_financials_encoded = sole_prop_itr_financials_ast |> Macro.to_string() |> Base.encode64()

sole_prop_profit_loss_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props =
      application
      |> then(fn app ->
        Map.get(app, :sole_proprietorships) ||
          Map.get(app, "sole_proprietorships") ||
          []
      end)
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        itr_entries =
          financial_info
          |> Map.get(:sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        Enum.map(itr_entries, fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

          label =
            [
              Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor",
              Map.get(itr, :financial_year) ||
                Map.get(itr, "financial_year") ||
                Map.get(itr, :assessment_year) ||
                Map.get(itr, "assessment_year")
            ]
            |> Enum.reject(&(&1 in [nil, ""]))
            |> Enum.join(" - ")

          account_data =
            itr
            |> Map.get(:sole_proprietorship_profit_and_loss_account) ||
              Map.get(itr, "sole_proprietorship_profit_and_loss_account")

          accounts =
            case account_data do
              nil -> []
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          format_money = fn value ->
            case value do
              %Money{} = money -> Money.to_string(money)
              %{amount: amount} -> to_string(amount)
              nil -> "-"
              "" -> "-"
              other -> to_string(other)
            end
          end

          format_margin = fn value ->
            cond do
              value in [nil, ""] -> "-"
              is_binary(value) -> String.trim(value)
              is_number(value) -> :erlang.float_to_binary(value, decimals: 2)
              true -> to_string(value)
            end
          end

          content =
            [
              "multi",
              [
                [
                  "text",
                  "Review revenue, profit, and margin values for this filing year.",
                  [class: "text-xs text-gray-500 pb-2"]
                ],
                [
                  "table_form",
                  %{
                    title: "Profit & Loss",
                    records: accounts,
                    row_id: &(&1 && (&1.id || Map.get(&1, "id")) || to_string(System.unique_integer([:positive]))),
                    columns: [
                      %{
                        label: "Total Revenue",
                        render: fn record ->
                          format_money.(Map.get(record, :total_revenue) || Map.get(record, "total_revenue"))
                        end
                      },
                      %{
                        label: "Gross Profit",
                        render: fn record ->
                          format_money.(Map.get(record, :gross_profit) || Map.get(record, "gross_profit"))
                        end
                      },
                      %{
                        label: "Profit Before Tax",
                        render: fn record ->
                          format_money.(Map.get(record, :profit_before_tax) || Map.get(record, "profit_before_tax"))
                        end
                      },
                      %{
                        label: "Profit After Tax",
                        render: fn record ->
                          format_money.(Map.get(record, :profit_after_tax) || Map.get(record, "profit_after_tax"))
                        end
                      },
                      %{
                        label: "Net Margin %",
                        render: fn record ->
                          format_margin.(Map.get(record, :net_margin) || Map.get(record, "net_margin"))
                        end
                      },
                      Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_profit_and_loss_account")
                    ],
                    form: %{
                      action_form: [
                        target_module: DashWeb.SoleProprietorship.SoleProprietorshipProfitAndLossAccountLive.FormComponent,
                        inner_id: "profit-loss-" <> to_string(itr_id),
                        layout_key: "sole_proprietorship_profit_and_loss_accounts",
                        module_assigns: %{
                          sole_proprietorship_id: sp.id,
                          sole_proprietorship_name: sp.name,
                          sole_proprietorship_financial_info_id: financial_info.id,
                          sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id")
                        }
                      ],
                      on_new: fn _ctx ->
                        %{
                          action: :new,
                          module_assigns: %{
                            sole_proprietorship_id: sp.id,
                            sole_proprietorship_name: sp.name,
                            sole_proprietorship_financial_info_id: financial_info.id,
                            sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id")
                          }
                        }
                      end,
                      on_edit: fn record, _ctx ->
                        %{
                          action: :edit,
                          module_assigns: %{
                            sole_proprietorship_id: sp.id,
                            sole_proprietorship_name: sp.name,
                            sole_proprietorship_financial_info_id: financial_info.id,
                            sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                            sole_proprietorship_profit_and_loss_account: record
                          }
                        }
                      end
                    }
                  }
                ]
              ]
            ]

          [
            "profit-loss-" <> to_string(itr_id),
            ["text", if(label == "", do: "Profit & Loss", else: label)],
            content
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-profit-loss",
            ["text", "No Profit & Loss Accounts"],
            ["text", "Add ITR and financial information before recording profit and loss accounts."]
          ]]

        data ->
          data
      end

    # Section hidden - returning empty list
    []
    # [["sole-prop-profit-loss", ["text", "Profit & Loss"], ["tabs", tabs]]]
  end
end

sole_prop_profit_loss_encoded = sole_prop_profit_loss_ast |> Macro.to_string() |> Base.encode64()

sole_prop_balance_sheet_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props =
      application
      |> then(fn app ->
        Map.get(app, :sole_proprietorships) ||
          Map.get(app, "sole_proprietorships") ||
          []
      end)
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_entries =
          financial_info
          |> Map.get(:sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        Enum.map(itr_entries, fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

          financial_year = Map.get(itr, :financial_year) ||
            Map.get(itr, "financial_year") ||
            Map.get(itr, :assessment_year) ||
            Map.get(itr, "assessment_year")

          label =
            [
              Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor",
              financial_year,
              "Balance Sheet"
            ]
            |> Enum.reject(&(&1 in [nil, ""]))
            |> Enum.join(" - ")

          balance_sheet =
            Map.get(itr, :sole_proprietorship_balance_sheet) ||
              Map.get(itr, "sole_proprietorship_balance_sheet")

          records =
            case balance_sheet do
              nil -> []
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          format_money = fn value ->
            case value do
              %Money{} = money -> Money.to_string(money)
              %{amount: amount} -> to_string(amount)
              nil -> "-"
              "" -> "-"
              other -> to_string(other)
            end
          end

          format_text = fn value ->
            case value do
              nil -> "-"
              "" -> "-"
              other when is_binary(other) -> String.trim(other)
              other -> to_string(other)
            end
          end

          content =
            [
              "multi",
              [
                [
                  "text",
                  "Summarise assets, liabilities, and comments for the selected period.",
                  [class: "text-xs text-gray-500 pb-2"]
                ],
                [
                  "table_form",
                  %{
                    title: "Balance Sheet",
                    records: records,
                    row_id: fn record ->
                      case Map.get(record, :id) do
                        nil ->
                          case Map.get(record, "id") do
                            nil -> to_string(System.unique_integer([:positive]))
                            id -> to_string(id)
                          end
                        id -> to_string(id)
                      end
                    end,
                    columns: [
                      %{
                        label: "Total Assets",
                        render: fn record ->
                          format_money.(Map.get(record, :total_assets) || Map.get(record, "total_assets"))
                        end
                      },
                      %{
                        label: "Total Liabilities",
                        render: fn record ->
                          format_money.(Map.get(record, :total_liabilities) || Map.get(record, "total_liabilities"))
                        end
                      },
                      %{
                        label: "Comments",
                        render: fn record ->
                          format_text.(Map.get(record, :comments_on_balance_sheet) || Map.get(record, "comments_on_balance_sheet"))
                        end
                      },
                      Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_balance_sheet")
                    ],
                    form: %{
                      action_form: [
                        target_module: DashWeb.SoleProprietorship.SoleProprietorshipBalanceSheetLive.FormComponent,
                        inner_id: "balance-sheet-" <> to_string(itr_id),
                        layout_key: "sole_proprietorship_balance_sheet",
                        module_assigns: %{
                          sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                          sole_proprietorship_financial_info_id: financial_info_id,
                          sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                          sole_proprietorship_itr_and_financial_year: financial_year
                        }
                      ],
                      on_new: fn _ctx ->
                        %{
                          action: :new,
                          module_assigns: %{
                            sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                            sole_proprietorship_financial_info_id: financial_info_id,
                            sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                            sole_proprietorship_itr_and_financial_year: financial_year
                          }
                        }
                      end,
                      on_edit: fn record, _ctx ->
                        %{
                          action: :edit,
                          module_assigns: %{
                            sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                            sole_proprietorship_financial_info_id: financial_info_id,
                            sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                            sole_proprietorship_itr_and_financial_year: financial_year,
                            sole_proprietorship_balance_sheet: record
                          }
                        }
                      end
                    }
                  }
                ]
              ]
            ]

          [
            "balance-sheet-" <> to_string(itr_id),
            ["text", if(label == "", do: "Balance Sheet", else: label)],
            content
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-balance-sheet",
            ["text", "No Balance Sheet data"],
            ["text", "Add ITR and financial information before recording balance sheet details."]
          ]]

        data ->
          data
      end

    # Section hidden - returning empty list
    []
    # [["sole-prop-balance-sheet", ["text", "Balance Sheet"], ["tabs", tabs]]]
  end
end

sole_prop_balance_sheet_encoded = sole_prop_balance_sheet_ast |> Macro.to_string() |> Base.encode64()

sole_prop_cash_flow_statement_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props =
      application
      |> then(fn app ->
        Map.get(app, :sole_proprietorships) ||
          Map.get(app, "sole_proprietorships") ||
          []
      end)
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_entries =
              financial_info
          |> Map.get(:sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
                []
              |> case do
                list when is_list(list) -> list
                %{} = record -> [record]
                _ -> []
              end

        Enum.map(itr_entries, fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

          financial_year = Map.get(itr, :financial_year) ||
            Map.get(itr, "financial_year") ||
            Map.get(itr, :assessment_year) ||
            Map.get(itr, "assessment_year")

          label =
            [
              Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor",
              financial_year,
              "Cash Flow Statement"
            ]
            |> Enum.reject(&(&1 in [nil, ""]))
            |> Enum.join(" - ")

          cash_flow_statement =
            Map.get(itr, :sole_proprietorship_cash_flow_statement) ||
              Map.get(itr, "sole_proprietorship_cash_flow_statement")

            records =
            case cash_flow_statement do
            nil -> []
                list when is_list(list) -> list
                %{} = record -> [record]
                _ -> []
              end

            format_money = fn value ->
              case value do
                %Money{} = money -> Money.to_string(money)
                %{amount: amount} -> to_string(amount)
                nil -> "-"
                "" -> "-"
                other -> to_string(other)
              end
            end

          content =
              [
                "multi",
                [
                  [
                    "text",
                  "Review cash flow from operations, investing, and financing activities for the selected period.",
                    [class: "text-xs text-gray-500 pb-2"]
                  ],
                  [
                    "table_form",
                    %{
                    title: "Cash Flow Statement",
                      records: records,
                    row_id: fn record ->
                      case Map.get(record, :id) do
                        nil ->
                          case Map.get(record, "id") do
                            nil -> to_string(System.unique_integer([:positive]))
                            id -> to_string(id)
                          end
                        id -> to_string(id)
                      end
                    end,
                    columns: [
                      %{
                        label: "Operating Cash Flow",
                          render: fn record ->
                          format_money.(Map.get(record, :operating_cash_flow) || Map.get(record, "operating_cash_flow") || Map.get(record, :cash_flow_from_operations) || Map.get(record, "cash_flow_from_operations"))
                          end
                        },
                        %{
                        label: "Cash Flow from Investing",
                          render: fn record ->
                          format_money.(Map.get(record, :cash_flow_from_investing) || Map.get(record, "cash_flow_from_investing"))
                          end
                        },
                        %{
                        label: "Cash Flow from Financing",
                          render: fn record ->
                          format_money.(Map.get(record, :cash_flow_from_financing) || Map.get(record, "cash_flow_from_financing"))
                          end
                        },
                        %{
                        label: "Net Change in Cash",
                          render: fn record ->
                          format_money.(Map.get(record, :net_change_in_cash) || Map.get(record, "net_change_in_cash"))
                          end
                        },
                        %{
                        label: "Free Cash Flow",
                          render: fn record ->
                          format_money.(Map.get(record, :free_cash_flow) || Map.get(record, "free_cash_flow"))
                          end
                        },
                        Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_cash_flow_statement")
                      ],
                      form: %{
                        action_form: [
                        target_module: DashWeb.SoleProprietorship.SoleProprietorshipCashFlowStatementLive.FormComponent,
                        inner_id: "cash-flow-statement-" <> to_string(itr_id),
                        layout_key: "sole_proprietorship_cash_flow_statement",
                          module_assigns: %{
                            sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                          sole_proprietorship_financial_info_id: financial_info_id,
                          sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                          sole_proprietorship_itr_and_financial_year: financial_year
                          }
                        ],
                        on_new: fn _ctx ->
                          %{
                            action: :new,
                            module_assigns: %{
                              sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                            sole_proprietorship_financial_info_id: financial_info_id,
                            sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                            sole_proprietorship_itr_and_financial_year: financial_year
                            }
                          }
                        end,
                        on_edit: fn record, _ctx ->
                          %{
                            action: :edit,
                            module_assigns: %{
                              sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                              sole_proprietorship_financial_info_id: financial_info_id,
                            sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                            sole_proprietorship_itr_and_financial_year: financial_year,
                            sole_proprietorship_cash_flow_statement: record
                            }
                          }
                        end
                      }
                    }
                  ]
                ]
              ]

          [
            "cash-flow-statement-" <> to_string(itr_id),
            ["text", if(label == "", do: "Cash Flow Statement", else: label)],
            content
            ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-cash-flow-statement",
            ["text", "No Cash Flow Statement data"],
            ["text", "Add ITR and financial information before recording cash flow statement details."]
          ]]

        data ->
          data
      end

    # Section hidden - returning empty list
    []
    # [["sole-prop-cash-flow-statement", ["text", "Cash Flow Statement"], ["tabs", tabs]]]
  end
end

sole_prop_cash_flow_statement_encoded = sole_prop_cash_flow_statement_ast |> Macro.to_string() |> Base.encode64()

sole_prop_assets_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props =
      application
      |> then(fn app ->
        Map.get(app, :sole_proprietorships) ||
          Map.get(app, "sole_proprietorships") ||
          []
      end)
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_entries =
          financial_info
          |> Map.get(:sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        Enum.map(itr_entries, fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

          financial_year = Map.get(itr, :financial_year) ||
            Map.get(itr, "financial_year") ||
            Map.get(itr, :assessment_year) ||
            Map.get(itr, "assessment_year")

          label =
            [
              Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor",
              financial_year,
              "Assets"
            ]
            |> Enum.reject(&(&1 in [nil, ""]))
            |> Enum.join(" - ")

          assets =
            Map.get(itr, :sole_proprietorship_assets) ||
              Map.get(itr, "sole_proprietorship_assets") ||
              []

          records =
            case assets do
            nil -> []
                list when is_list(list) -> list
                %{} = record -> [record]
                _ -> []
          end

        format_money = fn value ->
          case value do
            %Money{} = money -> Money.to_string(money)
            %{amount: amount} -> to_string(amount)
            nil -> "-"
            "" -> "-"
            other -> to_string(other)
          end
        end

              format_text = fn value ->
          case value do
            nil -> "-"
                  "" -> "-"
                  other when is_binary(other) -> String.trim(other)
            other -> to_string(other)
          end
        end

          content =
              [
                "multi",
                [
                  [
                    "text",
                  "Record assets including name, vintage, market value, and additional details for the selected period.",
                      [class: "text-xs text-gray-500 pb-2"]
                    ],
              [
                "table_form",
                %{
                    title: "Assets",
                    records: records,
                        row_id: fn record ->
                      case Map.get(record, :id) do
                        nil ->
                          case Map.get(record, "id") do
                            nil -> to_string(System.unique_integer([:positive]))
                            id -> to_string(id)
                          end
                        id -> to_string(id)
                      end
                        end,
                  columns: [
                    %{
                            label: "Name",
                      render: fn record ->
                              format_text.(Map.get(record, :name) || Map.get(record, "name"))
                      end
                    },
                    %{
                        label: "Vintage",
                      render: fn record ->
                          purchase_year = Map.get(record, :vintage) || Map.get(record, "vintage")

                          case purchase_year do
                            nil -> "-"
                            "" -> "-"
                            year_str when is_binary(year_str) ->
                              case Integer.parse(String.trim(year_str)) do
                                {year, _} when is_integer(year) and year > 1900 and year <= 2100 ->
                                  current_year = Date.utc_today().year
                                  vintage = current_year - year
                                  if vintage >= 0, do: to_string(vintage) <> " years", else: "-"
                                _ -> "-"
                              end
                            year when is_integer(year) and year > 1900 and year <= 2100 ->
                              current_year = Date.utc_today().year
                              vintage = current_year - year
                              if vintage >= 0, do: to_string(vintage) <> " years", else: "-"
                            _ -> "-"
                          end
                      end
                    },
                    %{
                        label: "Market Value",
                      render: fn record ->
                          format_money.(Map.get(record, :market_value) || Map.get(record, "market_value"))
                      end
                    },
                    %{
                        label: "Asset Type",
                      render: fn record ->
                          format_text.(Map.get(record, :field_1) || Map.get(record, "field_1"))
                      end
                    },
                    %{
                        label: "Description",
                      render: fn record ->
                          format_text.(Map.get(record, :value_1) || Map.get(record, "value_1"))
                      end
                    },
                    Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_assets")
                  ],
                  form: %{
                    action_form: [
                        target_module: DashWeb.SoleProprietorship.SoleProprietorshipAssetsLive.FormComponent,
                        inner_id: "assets-" <> to_string(itr_id),
                        layout_key: "sole_proprietorship_assets",
                      module_assigns: %{
                              sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                              sole_proprietorship_financial_info_id: financial_info_id,
                              sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                              sole_proprietorship_itr_and_financial_year: financial_year
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                                sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                                sole_proprietorship_financial_info_id: financial_info_id,
                                sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                                sole_proprietorship_itr_and_financial_year: financial_year
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                                sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                          sole_proprietorship_financial_info_id: financial_info_id,
                                sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                                sole_proprietorship_itr_and_financial_year: financial_year,
                            sole_proprietorship_assets: record
                        }
                      }
                    end
                  }
                }
              ]
                  ]
                ]

          [
            "assets-" <> to_string(itr_id),
            ["text", if(label == "", do: "Assets", else: label)],
            content
              ]
            end)
      end)
      |> case do
        [] ->
          [[
            "no-assets",
            ["text", "No Assets data"],
            ["text", "Add ITR and financial information before recording assets details."]
          ]]

        data ->
          data
      end

    [["sole-prop-assets", ["text", "Assets"], ["tabs", tabs]]]
  end
end

sole_prop_assets_encoded = sole_prop_assets_ast |> Macro.to_string() |> Base.encode64()

sole_prop_liabilities_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props =
      application
      |> then(fn app ->
        Map.get(app, :sole_proprietorships) ||
          Map.get(app, "sole_proprietorships") ||
          []
      end)
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_entries =
          financial_info
          |> Map.get(:sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

            Enum.map(itr_entries, fn itr ->
              itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

          financial_year = Map.get(itr, :financial_year) ||
                  Map.get(itr, "financial_year") ||
            Map.get(itr, :assessment_year) ||
            Map.get(itr, "assessment_year")

          label =
            [
              Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor",
              financial_year,
              "Liabilities"
            ]
            |> Enum.reject(&(&1 in [nil, ""]))
            |> Enum.join(" - ")

          liabilities =
            Map.get(itr, :sole_proprietorship_liabilities) ||
              Map.get(itr, "sole_proprietorship_liabilities") ||
              []

              records =
            case liabilities do
                  nil -> []
                  list when is_list(list) -> list
                  %{} = record -> [record]
                  _ -> []
              end

              format_text = fn value ->
                case value do
                  nil -> "-"
                  "" -> "-"
                  other when is_binary(other) -> String.trim(other)
                  other -> to_string(other)
                end
              end

          content =
                [
                  "multi",
                  [
                    [
                      "text",
                  "Record liabilities including name and additional details for the selected period.",
                      [class: "text-xs text-gray-500 pb-2"]
                    ],
                    [
                      "table_form",
                      %{
                    title: "Liabilities",
                        records: records,
                        row_id: fn record ->
                      case Map.get(record, :id) do
                        nil ->
                          case Map.get(record, "id") do
                            nil -> to_string(System.unique_integer([:positive]))
                            id -> to_string(id)
                          end
                        id -> to_string(id)
                      end
                        end,
                        columns: [
                          %{
                            label: "Name",
                            render: fn record ->
                              format_text.(Map.get(record, :name) || Map.get(record, "name"))
                            end
                          },
                          %{
                              label: "Type",
                              render: fn record ->
                                format_text.(Map.get(record, :type) || Map.get(record, "type"))
                                  end
                                },
                                %{
                              label: "Value",
                                  render: fn record ->
                                format_text.(Map.get(record, :value) || Map.get(record, "value"))
                                  end
                                },
                        Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_prop_liabilities_ast")
                        ],
                        form: %{
                          action_form: [
                        target_module: DashWeb.SoleProprietorship.SoleProprietorshipLiabilitiesLive.FormComponent,
                        inner_id: "liabilities-" <> to_string(itr_id),
                        layout_key: "sole_proprietorship_liabilities",
                            module_assigns: %{
                              sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                              sole_proprietorship_financial_info_id: financial_info_id,
                              sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                              sole_proprietorship_itr_and_financial_year: financial_year
                            }
                          ],
                          on_new: fn _ctx ->
                            %{
                              action: :new,
                              module_assigns: %{
                                sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                                sole_proprietorship_financial_info_id: financial_info_id,
                                sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                                sole_proprietorship_itr_and_financial_year: financial_year
                              }
                            }
                          end,
                          on_edit: fn record, _ctx ->
                            %{
                              action: :edit,
                              module_assigns: %{
                                sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                                sole_proprietorship_financial_info_id: financial_info_id,
                                sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                                sole_proprietorship_itr_and_financial_year: financial_year,
                            sole_proprietorship_liabilities: record
                              }
                            }
                          end
                        }
                      }
                    ]
                  ]
                ]

          [
            "liabilities-" <> to_string(itr_id),
            ["text", if(label == "", do: "Liabilities", else: label)],
            content
              ]
            end)
        end)
      |> case do
        [] ->
          [[
            "no-liabilities",
            ["text", "No Liabilities data"],
            ["text", "Add ITR and financial information before recording liabilities details."]
          ]]

        data ->
          data
      end

    [["sole-prop-liabilities", ["text", "Liabilities"], ["tabs", tabs]]]
  end
end

sole_prop_liabilities_encoded = sole_prop_liabilities_ast |> Macro.to_string() |> Base.encode64()

sole_prop_other_income_and_expenses_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    # Industry Margin Lookup Table
    industry_margin_table = %{
      "Agri cultivation" => %{"U" => 75, "R" => 75},
      "Dairy / Milk production" => %{"U" => 65, "R" => 65},
      "Allied agri activities" => %{"U" => 55, "R" => 55},
      "Retail Trade" => %{"U" => 25, "R" => 25},
      "Wholesale Trade" => %{"U" => 15, "R" => 15},
      "Manufacturing" => %{"U" => 30, "R" => 30},
      "Services / Job works" => %{"U" => 45, "R" => 45},
      "Salary / Rental / Pension / Interest" => %{"U" => 100, "R" => 100}
    }

    # Assessment & FOIR calculations (simplified)
    current_assessment = :kachha_bills
    loan_requirement = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") || %{}
    udfd = Map.get(loan_requirement, :udfd) || Map.get(loan_requirement, "udfd") || %{}
    product = Map.get(udfd, "Product") || "UBL1"

    sole_props =
      application
      |> then(fn app ->
        Map.get(app, :sole_proprietorships) ||
          Map.get(app, "sole_proprietorships") ||
          []
      end)
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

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

    get_business_info = fn sp, idx ->
      business_infos =
        Map.get(sp, :sole_proprietorship_business_info) ||
          Map.get(sp, "sole_proprietorship_business_info") ||
          []
        |> case do
          list when is_list(list) -> list
          %{} = info -> [info]
          _ -> []
        end

      Enum.at(business_infos, idx) || List.first(business_infos) || %{}
    end

    get_industry_margin = fn sp, idx ->
      business_info = get_business_info.(sp, idx)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      business_info_udf = Map.get(business_info, :udfd) || Map.get(business_info, "udfd") || %{}
      locality_str = Map.get(business_info_udf, "Locality Type") || ""
      business_name_normalized = (nob || "") |> String.trim()

      margin_map =
        case Map.get(industry_margin_table, business_name_normalized) do
          nil ->
            found_key =
              Enum.find(Map.keys(industry_margin_table), fn key ->
                String.downcase(String.trim(key)) == String.downcase(business_name_normalized)
              end)

            if found_key, do: Map.get(industry_margin_table, found_key), else: %{"U" => 20, "R" => 25}

          found ->
            found
        end

      # Check for semi-urban first (before urban, since "semi-urban" contains "urban")
      is_semi_urban = String.contains?(String.downcase(locality_str || ""), "semi-urban")
      is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
      is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

      cond do
        is_rural or is_semi_urban -> Map.get(margin_map, "R", 25)
        is_urban -> Map.get(margin_map, "U", 20)
        true -> Map.get(margin_map, "U", 20)
      end
    end

    extract_operating_expenses_rupees = fn other_income_records ->
      other_income_records
      |> Enum.reduce(0, fn record, acc ->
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

    # Compute global avg_business_credits_rupees for factoring calculation
    compute_avg_business_credits_rupees = fn ->
      sole_props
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
        {total, count} -> total / count / 100  # Convert paise to rupees
      end
    end

    avg_business_credits_rupees = compute_avg_business_credits_rupees.()

    compute_business_income_for_foir_paise = fn ->
      sole_props
      |> Enum.reduce(0, fn sp, acc ->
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

          industry_margin = get_industry_margin.(sp, analysis_idx)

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
      sole_props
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
        |> Enum.with_index()
        |> Enum.reduce(acc, fn {record, record_idx}, acc2 ->
          udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

          month1 = Map.get(udfd_record, "Month 1 Revenue") || Map.get(record, :month_1_revenue) || Map.get(record, "month_1_revenue")
          month2 = Map.get(udfd_record, "Month 2 Revenue") || Map.get(udfd_record, "Month 2 Revenue*") || Map.get(record, :month_2_revenue) || Map.get(record, "month_2_revenue")
          month3 = Map.get(udfd_record, "Month 3 Revenue") || Map.get(udfd_record, "Month 3 Revenue*") || Map.get(record, :month_3_revenue) || Map.get(record, "month_3_revenue")

          amount1 = parse_udf_number.(month1)
          amount2 = parse_udf_number.(month2)
          amount3 = parse_udf_number.(month3)

          # Always divide by 3, regardless of zero values
          average_net_monthly_revenue_rupees = div(amount1 + amount2 + amount3, 3)

          total_operating_expenses_rupees =
            extract_operating_expenses_rupees.([record])

          base_revenue_rupees = average_net_monthly_revenue_rupees

          # Apply factoring: 1.0 if avg_business_credits/base_revenue > 0.75, else 0.75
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

          industry_margin = get_industry_margin.(sp, record_idx)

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
      sole_props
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

            per_month_sale_value =
              Map.get(record, :value_1) ||
                Map.get(record, "value_1") || 0

            sale_price_value =
              Map.get(record, :field_2) ||
                Map.get(record, "field_2") || 0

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

            # Apply factoring: 1.0 if avg_business_credits/revenue > 0.75, else 0.75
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

            industry_margin = get_industry_margin.(sp, itr_idx)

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
      sole_props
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
      sole_props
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
            obligated_for_foir =
              Map.get(loan, :obligated_for_foir) || Map.get(loan, "obligated_for_foir") || false

            if obligated_for_foir do
              acc3
            else
              monthly_obligations =
                Map.get(loan, :monthly_obligations) || Map.get(loan, "monthly_obligations")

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

    applied_loan_amount =
      Map.get(loan_requirement, :applied_loan_amount) || Map.get(loan_requirement, "applied_loan_amount")

    applied_loan_interest =
      Map.get(loan_requirement, :applied_loan_interest) || Map.get(loan_requirement, "applied_loan_interest")

    applied_loan_tenure =
      Map.get(loan_requirement, :applied_loan_tenure) || Map.get(loan_requirement, "applied_loan_tenure")

    prospective_emi_paise =
      case {applied_loan_amount, applied_loan_interest, applied_loan_tenure} do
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

    pd_allowed_for_ubl2 =
      product == "UBL2" and is_number(foir_business) and is_number(foir_kachha) and foir_business > 50 and foir_kachha > 50

    assessment_options =
      case product do
        "UBL2" ->
          [{:business_credits, foir_business}, {:kachha_bills, foir_kachha}] ++
            (if pd_allowed_for_ubl2, do: [{:pd_income, foir_pd}], else: [])

        _ ->
          [{:business_credits, foir_business}, {:kachha_bills, foir_kachha}, {:pd_income, foir_pd}]
      end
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
        value when is_number(value) ->
          :erlang.float_to_binary(value * 1.0, decimals: 2) <> "%"
        _ ->
          "Enter Data"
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
        ["text", "Kachha Bills FOIR"],
        ["text", format_foir.(foir_kachha) <> selected_indicator.(:kachha_bills)]
      ],
      [
        ["text", "PD Income Assessment FOIR"],
        ["text", format_foir.(foir_pd) <> selected_indicator.(:pd_income)]
      ]
    ]

    comparison_table = [
      "list",
      ["Assessment Selection - FOIR", comparison_table_rows],
      [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
    ]

    total_income_considered_paise = salary_income_paise + selected_income_paise

    # Calculate Personal Expenses
    total_personal_expenses_paise = sole_props
      |> Enum.reduce(0, fn sp, total ->
        financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
          list when is_list(list) -> List.first(list) || %{}
          %{} = info -> info
          _ -> %{}
        end

        other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
          Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
          []

        sp_personal_expenses = Enum.reduce(other_income_entries, 0, fn entry, sum ->
          personal_expenses = Map.get(entry, :sole_proprietorship_personal_expenses) ||
            Map.get(entry, "sole_proprietorship_personal_expenses") ||
            %{}

          personal_expenses_list = case personal_expenses do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

          Enum.reduce(personal_expenses_list, sum, fn pe_record, acc ->
            personal_expenses_udf = Map.get(pe_record, :udfd) ||
              Map.get(pe_record, "udfd") ||
              %{}

            # Extract specific core expense fields
            house_rent = Map.get(pe_record, :house_rent_per_month) || Map.get(pe_record, "house_rent_per_month")
            children_education = Map.get(pe_record, :children_education_per_month) || Map.get(pe_record, "children_education_per_month")
            medical_cost = Map.get(pe_record, :medical_cost_per_month) || Map.get(pe_record, "medical_cost_per_month")
            other_personal_expense = Map.get(pe_record, :other_personal_expense_per_month) || Map.get(pe_record, "other_personal_expense_per_month")

            core_expenses_paise = [house_rent, children_education, medical_cost, other_personal_expense]
              |> Enum.reduce(0, fn value, field_acc ->
                if value != nil do
                  amount_rupees = parse_money_rupees.(value)
                  field_acc + trunc(amount_rupees * 100)
                else
                  field_acc
                end
              end)

            # Extract specific UDF fields from personal expenses
            udf_field_names = ["Life Insurance", "Health Insurance", "Vehicle Insurance", "Chit fund", "Electricity", "Groceries"]
            udf_expenses_paise = udf_field_names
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

    # Calculate Free Cash Flows
    free_cash_flows_paise = total_income_considered_paise - existing_emi_paise - prospective_emi_paise - total_personal_expenses_paise

    # Calculate Unsecured POS
    unsecured_loan_types = [
      "Personal Loan",
      "Business Loan",
      "Credit Card",
      "BNPL",
      "Cash Credit",
      "Overdraft",
      "XYZ Loan",
      "JLG / MFI loan",
      "Consumer Durable loan",
      "Other Unsecured Term loan",
      "Other unsecured loan"
    ]

    unsecured_pos_paise = sole_props
      |> Enum.reduce(0, fn sp, total ->
        credit_infos = Map.get(sp, :sole_proprietorship_credit_info) ||
          Map.get(sp, "sole_proprietorship_credit_info") ||
          []
          |> case do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        sp_unsecured = Enum.reduce(credit_infos, 0, fn ci, sum ->
          existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) ||
            Map.get(ci || %{}, "sole_proprietorship_existing_loans", []) ||
            []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          loans_unsecured = Enum.reduce(existing_loans, 0, fn loan, unsecured_sum ->
            loan_type = Map.get(loan || %{}, :loan_type, "") ||
              Map.get(loan || %{}, "loan_type", "") ||
              ""

            outstanding_amount_value = Map.get(loan || %{}, :outstanding_amount, %{amount: 0}) ||
              Map.get(loan || %{}, "outstanding_amount", %{amount: 0}) ||
              %{amount: 0}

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

    # Calculate Gross Assessed Annual Turnover
    # Determine which source type was used (same logic as assessment selection)
    # Check if PD Income is allowed (UBL2 gate: both Business Credits and Kachha Bills FOIR > 50%)
    pd_allowed_for_turnover =
      case product do
        "UBL2" -> is_number(foir_business) and is_number(foir_kachha) and foir_business > 50 and foir_kachha > 50
        _ -> true
      end

    # Build assessment options for turnover calculation (same logic as FOIR selection)
    turnover_assessment_options =
      [{:banking_credit, business_income_for_foir_paise}, {:other_income, kachha_income_for_foir_paise}] ++
      (if pd_allowed_for_turnover, do: [{:pd_income, pd_income_for_foir_paise}], else: [])
      |> Enum.filter(fn {_k, v} -> is_number(v) and v > 0 end)

    # Select the assessment with maximum income_for_foir for turnover calculation
    {overall_source_type_for_turnover, _} = case turnover_assessment_options do
      [] -> {:banking_credit, business_income_for_foir_paise}  # Default fallback
      options -> Enum.max_by(options, fn {_k, v} -> v end)
    end

    # Calculate monthly base revenue based on source type (recalculate base revenue, not income_for_foir)
    monthly_base_revenue_rupees = case overall_source_type_for_turnover do
      :other_income ->
        # Sum of average net monthly revenues from all other_income records
        sole_props
        |> Enum.reduce(0, fn sp, acc ->
          financial_info = Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

          other_income_records = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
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
            month1 = Map.get(udfd_record, "Month 1 Revenue") || Map.get(record, :month_1_revenue) || Map.get(record, "month_1_revenue")
            month2 = Map.get(udfd_record, "Month 2 Revenue") || Map.get(udfd_record, "Month 2 Revenue*") || Map.get(record, :month_2_revenue) || Map.get(record, "month_2_revenue")
            month3 = Map.get(udfd_record, "Month 3 Revenue") || Map.get(udfd_record, "Month 3 Revenue*") || Map.get(record, :month_3_revenue) || Map.get(record, "month_3_revenue")
            amount1 = parse_udf_number.(month1)
            amount2 = parse_udf_number.(month2)
            amount3 = parse_udf_number.(month3)
            avg_revenue_rupees = div(amount1 + amount2 + amount3, 3)
            acc2 + avg_revenue_rupees
          end)
        end)

      :banking_credit ->
        # Sum of average business credits from all banking breakdown records
        sole_props
        |> Enum.reduce(0, fn sp, acc ->
          financial_info = Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

          bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts) ||
            Map.get(financial_info, "sole_proprietorship_bank_accounts") ||
            []

          bank_accounts
          |> Enum.reduce(acc, fn account, acc2 ->
            analyses = Map.get(account, :sole_proprietorship_banking_analysis) ||
              Map.get(account, "sole_proprietorship_banking_analysis") ||
              []

            analyses
            |> Enum.reduce(acc2, fn analysis, acc3 ->
              breakdowns = Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                []
                |> case do
                  nil -> []
                  list when is_list(list) -> list
                  %{} = record -> [record]
                  _ -> []
                end

              {total_credits, count} = breakdowns
              |> Enum.reduce({0, 0}, fn record, {total_acc, count_acc} ->
                credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                  Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                  %{}

                business_credits_amount = case Map.get(credit, :business_credits) ||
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

              avg_credits_rupees = case count do
                0 -> 0
                c -> (total_credits / 100) / c
              end

              acc3 + avg_credits_rupees
            end)
          end)
        end)

      :pd_income ->
        # Sum of total net revenues from all ITR income sources
        sole_props
        |> Enum.reduce(0, fn sp, acc ->
          financial_info = Map.get(sp, :sole_proprietorship_financial_info) ||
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

            total_revenue_rupees = income_sources
            |> Enum.reduce(0, fn record, revenue_acc ->
              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
              per_month_sale = Map.get(record, :value_1) ||
                Map.get(record, "value_1") || 0
              sale_price = Map.get(record, :field_2) ||
                Map.get(record, "field_2") || 0

              per_month_rupees = parse_udf_number.(per_month_sale)
              sale_price_rupees = parse_udf_number.(sale_price)
              operating_expense_value = Map.get(udfd, "Operating Expense") ||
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

    # Calculate total salary income (annual)
    total_salary_annual_rupees = sole_props
      |> Enum.reduce(0, fn sp, total ->
        financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
          list when is_list(list) -> List.first(list) || %{}
          %{} = info -> info
          _ -> %{}
        end

        salary_entries = Map.get(financial_info, :sole_proprietorship_salary) ||
          Map.get(financial_info, "sole_proprietorship_salary") ||
          []

        sp_salary = Enum.reduce(salary_entries, 0, fn salary_record, sum ->
          net_salary_value = Map.get(salary_record, :net_salary) ||
            Map.get(salary_record, "net_salary")
          net_salary_rupees = parse_money_rupees.(net_salary_value)
          sum + net_salary_rupees
        end)

        total + sp_salary
      end)

    # Gross Assessed Annual Turnover = (monthly base revenue * 12) + (total salary * 12)
    gross_assessed_annual_turnover_rupees = (monthly_base_revenue_rupees * 12) + (total_salary_annual_rupees * 12)

    # Calculate Unsecured Leverage
    applied_loan_amount_rupees = parse_money_rupees.(applied_loan_amount)
    total_unsecured_exposure_rupees = (unsecured_pos_paise / 100) + applied_loan_amount_rupees

    unsecured_leverage_percentage = if gross_assessed_annual_turnover_rupees > 0 do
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
      if selected_assessment == current_assessment and is_number(selected_foir) do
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
          ]
          # [
          #   ["text", "Unsecured POS"],
          #   ["text", format_money_from_paise.(unsecured_pos_paise)]
          # ],
          # [
          #   ["text", "Unsecured Leverage"],
          #   ["text", format_percentage.(unsecured_leverage_percentage)]
          # ]
        ]
      else
        []
      end

    show_foir_table_global = length(foir_table_rows_global) > 0

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        tab_label =
          Map.get(sp, :name) ||
            Map.get(sp, "name") ||
            "Sole Proprietor"

        tab_id =
          Map.get(sp, :id) ||
            Map.get(sp, "id") ||
            to_string(System.unique_integer([:positive]))

        cond do
          is_nil(financial_info_id) ->
            [
              "other-income-" <> to_string(tab_id),
                ["text", tab_label],
                [
                  "multi",
                  [
                    [
                      "text",
                    "Set up financial information before adding other income or expense records.",
                      [class: "text-xs text-gray-500"]
                  ]
                ]
              ]
            ]

          true ->
              # Fetch all other_income_and_expenses records across all businesses for calculations
              all_other_income_records =
                financial_info
                |> Map.get(:sole_proprietorship_other_income_and_expenses) ||
                  Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
                  []
              |> case do
                  list when is_list(list) -> list
                  %{} = record -> [record]
                  _ -> []
                end

              format_money = fn value ->
                case value do
                  %Money{} = money -> Money.to_string(money)
                  %{amount: amount} -> to_string(amount)
                  nil -> "-"
                  "" -> "-"
                  other -> to_string(other)
                end
              end

            format_percent = fn value ->
              cond do
                value in [nil, ""] -> "-"
                is_number(value) -> :erlang.float_to_binary(value * 1.0, decimals: 2)
                true -> to_string(value)
                end
              end

              format_text = fn value ->
                case value do
                  nil -> "-"
                  "" -> "-"
                  other when is_binary(other) -> String.trim(other)
                  other -> to_string(other)
                end
              end

              # Helper function to calculate summary for a single record
              calculate_record_summary = fn record, record_idx ->
                # Get business name for the summary title
                udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
                business_name = Map.get(udfd, "Business Name") ||
                  Map.get(udfd, "Business Name") ||
                  Map.get(record, :business_name) ||
                  Map.get(record, "business_name") ||
                  "Business"

                # Get Month 1, Month 2, and Month 3 Revenue (UDF fields)
                month1_revenue = Map.get(udfd, "Month 1 Revenue") ||
                  Map.get(udfd, "Month 1 Revenue") ||
                  Map.get(udfd, "month_1_revenue") ||
                  Map.get(udfd, "month1_revenue") ||
                  Map.get(record, :month_1_revenue) ||
                  Map.get(record, "month_1_revenue") ||
                  Map.get(record, :month1_revenue) ||
                  Map.get(record, "month1_revenue")

                month2_revenue = Map.get(udfd, "Month 2 Revenue*") ||
                  Map.get(udfd, "Month 2 Revenue") ||
                  Map.get(udfd, "month_2_revenue") ||
                  Map.get(udfd, "month2_revenue") ||
                  Map.get(record, :month_2_revenue) ||
                  Map.get(record, "month_2_revenue") ||
                  Map.get(record, :month2_revenue) ||
                  Map.get(record, "month2_revenue")

                month3_revenue = Map.get(udfd, "Month 3 Revenue*") ||
                  Map.get(udfd, "Month 3 Revenue") ||
                  Map.get(udfd, "month_3_revenue") ||
                  Map.get(udfd, "month3_revenue") ||
                  Map.get(record, :month_3_revenue) ||
                  Map.get(record, "month_3_revenue") ||
                  Map.get(record, :month3_revenue) ||
                  Map.get(record, "month3_revenue")

                # Helper function to extract amount from various formats (keeps in rupees)
                extract_amount = fn value ->
                  case value do
                    %Money{} = money ->
                      # Convert from paise to rupees
                      div(money.amount, 100)
                    %{amount: amount} = map ->
                      case Map.get(map, :currency) do
                        :INR -> div(amount, 100)  # Convert paise to rupees
                        _ -> amount  # Assume rupees
                      end
                    amount when is_integer(amount) -> amount  # Keep as rupees
                    amount when is_float(amount) -> trunc(amount)  # Keep as rupees
                    amount when is_binary(amount) ->
                      # Parse string values - keep as rupees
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

                # Extract amounts (all in rupees)
                amount1 = extract_amount.(month1_revenue)
                amount2 = extract_amount.(month2_revenue)
                amount3 = extract_amount.(month3_revenue)

                # Calculate Average Net Monthly Revenue = average of Month 1, 2, 3 Revenue (always divide by 3)
                total = amount1 + amount2 + amount3
                average_amount_rupees = div(total, 3)

                average_net_monthly_revenue_money = case average_amount_rupees do
                  0 -> nil
                  _ ->
                    # Convert rupees to paise for Money struct
                    %Money{amount: average_amount_rupees * 100, currency: :INR}
                end

                # Calculate Operating Expenses = sum of Monthly expense amount 1, 2, 3 (UDC fields, in rupees)
                extract_expense_amount = fn field_name ->
                  number = case field_name do
                    "Monthly expense amount 1" -> "1"
                    "Monthly expense amount 2" -> "2"
                    "Monthly expense amount 3" -> "3"
                    _ ->
                      case Regex.run(~r/(\d+)$/, field_name) do
                        [_, num] -> num
                        _ -> nil
                      end
                  end

                  snake_case = field_name
                    |> String.downcase()
                    |> String.replace(" ", "_")

                  value = Map.get(record, String.to_atom(snake_case)) ||
                    Map.get(record, snake_case) ||
                    (if number do
                      Map.get(record, String.to_atom("monthly_expense_amount_#{number}")) ||
                      Map.get(record, "monthly_expense_amount_#{number}") ||
                      Map.get(record, String.to_atom("monthly_expense_amount#{number}")) ||
                      Map.get(record, "monthly_expense_amount#{number}")
                    else
                      nil
                    end) ||
                    (fn ->
                      business_expenses = Map.get(record, :sole_proprietorship_business_expenses) ||
                        Map.get(record, "sole_proprietorship_business_expenses")

                      case business_expenses do
                        %{} = be when map_size(be) > 0 ->
                          Map.get(be, String.to_atom(snake_case)) ||
                          Map.get(be, snake_case) ||
                          (if number do
                            Map.get(be, String.to_atom("monthly_expense_amount_#{number}")) ||
                            Map.get(be, "monthly_expense_amount_#{number}") ||
                            Map.get(be, String.to_atom("monthly_expense_amount#{number}")) ||
                            Map.get(be, "monthly_expense_amount#{number}")
                          else
                            nil
                          end)
                        _ -> nil
                      end
                    end).()

                  case value do
                    %Money{} = money -> div(money.amount, 100)
                    %{amount: amount} = map ->
                      case Map.get(map, :currency) do
                        :INR -> div(amount, 100)
                        _ -> amount
                      end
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

                expense1 = extract_expense_amount.("Monthly expense amount 1")
                expense2 = extract_expense_amount.("Monthly expense amount 2")
                expense3 = extract_expense_amount.("Monthly expense amount 3")

                # Sum expenses (in rupees), convert to paise for Money struct
                total_expenses_rupees = expense1 + expense2 + expense3
                operating_expenses_money = case total_expenses_rupees do
                  0 -> nil
                  _ -> %Money{amount: total_expenses_rupees * 100, currency: :INR}
                end

                # Calculate Net Monthly Income (before factoring) = Average Net Monthly Revenue - Operating Expenses
                # Work in rupees, then convert to paise for Money struct
                net_monthly_income_before_factoring_money =
                  case {average_net_monthly_revenue_money, operating_expenses_money} do
                    {nil, _} -> nil
                    {_, nil} -> average_net_monthly_revenue_money
                    {%Money{amount: avg_amount_paise}, %Money{amount: exp_amount_paise}} ->
                      # Convert to rupees for calculation
                      avg_amount_rupees = div(avg_amount_paise, 100)
                      exp_amount_rupees = div(exp_amount_paise, 100)
                      net_amount_rupees = avg_amount_rupees - exp_amount_rupees
                      # Convert back to paise for Money struct
                      %Money{amount: net_amount_rupees * 100, currency: :INR}
                  end

                # Calculate Income Considered for FOIR
                # Recalculate Average Business Credits for this sole_proprietorship
                # Use record index to get corresponding business_info (matching BRE logic)
                business_info_index = record_idx
                business_info = Enum.at(Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || [], business_info_index) || List.first(Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []) || %{}
                # Extract UDF same way as BRE
                business_info_udf = Map.get(business_info, :udfd, %{}) || Map.get(business_info, "udfd") || %{}
                # Get nature_of_business - only from direct field (not in UDF per schema)
                nature_of_business = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
                # Get locality - only "Locality Type" from UDF (no asterisks per UDC definition)
                locality_str = Map.get(business_info_udf, "Locality Type", "") || ""

                # Get ALL breakdown_records from all banking_analysis entries for this sole_proprietorship
                all_breakdown_records =
                  case Map.get(sp, :sole_proprietorship_financial_info) do
                    list when is_list(list) -> list
                    %{} = info -> [info]
                    _ -> []
                  end
                  |> Enum.flat_map(fn info ->
                    case Map.get(info, :sole_proprietorship_bank_accounts) do
                      list when is_list(list) -> list
                      %{} = account -> [account]
                      _ -> []
                    end
                    |> Enum.flat_map(fn account ->
                      analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []
                      analyses
                      |> Enum.flat_map(fn analysis ->
                        breakdowns = Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                          Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                          []
                        case breakdowns do
                          nil -> []
                          list when is_list(list) -> list
                          %{} = record -> [record]
                          _ -> []
                        end
                      end)
                    end)
                  end)

                # Calculate average business credits from all breakdown records
                {total_business_credits_paise, breakdown_count} = all_breakdown_records
                  |> Enum.reduce({0, 0}, fn breakdown_record, {acc_total, acc_count} ->
                    credit = Map.get(breakdown_record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                      Map.get(breakdown_record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                      %{}

                    business_credits_amount = case Map.get(credit, :business_credits) || Map.get(credit, "business_credits") do
                      %Money{} = money -> money.amount
                      %{amount: amount} -> amount
                      amount when is_integer(amount) -> amount
                      _ -> nil
                    end

                    case business_credits_amount do
                      nil -> {acc_total, acc_count}
                      amount -> {acc_total + amount, acc_count + 1}
                    end
                  end)

                average_business_credits_money_for_foir = case breakdown_count do
                  0 -> nil
                  count ->
                    average_amount_paise = div(total_business_credits_paise, count)
                    %Money{amount: average_amount_paise, currency: :INR}
                end

                # Base Revenue = Average Net Monthly Revenue (convert to rupees)
                base_revenue_rupees = case average_net_monthly_revenue_money do
                  %Money{amount: amount} -> amount / 100
                  _ -> 0
                end

                # Factoring Ratio Calculation
                factoring_ratio = case average_business_credits_money_for_foir do
                  nil -> "Enter Data"
                  %Money{amount: avg_bc_paise} ->
                    average_business_credits_rupees = avg_bc_paise / 100
                    cond do
                      average_business_credits_rupees == 0 -> "Enter Data"
                      base_revenue_rupees == 0 -> "-"
                      (average_business_credits_rupees / base_revenue_rupees) > 0.75 -> 1
                      true -> 0.75
                    end
                  _ -> "Enter Data"
                end

                # Net Income After Factoring
                net_income_after_factoring_rupees = case {net_monthly_income_before_factoring_money, factoring_ratio} do
                  {nil, _} -> nil
                  {_, "-"} -> nil
                  {_, "Enter Data"} -> nil
                  {%Money{amount: net_amount_paise}, ratio} when is_number(ratio) ->
                    (net_amount_paise / 100) * ratio
                  _ -> nil
                end

                # Net Margin
                net_margin = case {net_income_after_factoring_rupees, base_revenue_rupees} do
                  {nil, _} -> nil
                  {_, 0} -> nil
                  {net_inc, base_rev} when net_inc != nil and base_rev > 0 ->
                    (net_inc / base_rev) * 100
                  _ -> nil
                end

                # Industry Margin
                industry_margin = case nature_of_business do
                  nil -> nil
                  nob ->
                    # Normalize business name: trim whitespace
                    business_name_normalized = (nob || "") |> String.trim()

                    # Try exact match first, then case-insensitive lookup
                    margin_map = case Map.get(industry_margin_table, business_name_normalized) do
                      nil ->
                        # Try case-insensitive lookup
                        found_key = Enum.find(Map.keys(industry_margin_table), fn key ->
                          String.downcase(String.trim(key)) == String.downcase(business_name_normalized)
                        end)
                        if found_key, do: Map.get(industry_margin_table, found_key), else: %{"U" => 20, "R" => 25}
                      found -> found
                    end

                    # Check for semi-urban first (before urban, since "semi-urban" contains "urban")
                    is_semi_urban = String.contains?(String.downcase(locality_str || ""), "semi-urban")
                    is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
                    is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

                    # Match BRE logic: check rural/semi-urban first, then urban, default to urban
                    cond do
                      is_rural or is_semi_urban -> Map.get(margin_map, "R", 25)
                      is_urban -> Map.get(margin_map, "U", 20)
                      true -> Map.get(margin_map, "U", 20)  # Default to urban if neither found
                    end
                end

                # Effective Margin
                effective_margin = case {net_margin, industry_margin} do
                  {nil, _} -> nil
                  {_, nil} -> nil
                  {net_m, ind_m} when net_m != nil and ind_m != nil ->
                    min(net_m, ind_m)
                  _ -> nil
                end

                # Income Considered for FOIR (apply industry/locality margin)
                income_considered_for_foir_money =
                  case {effective_margin, base_revenue_rupees} do
                    {eff, base} when is_number(eff) and base > 0 ->
                      %Money{amount: trunc(base * (eff / 100) * 100), currency: :INR}
                    _ ->
                      nil
                  end

                {business_name, average_net_monthly_revenue_money, operating_expenses_money, net_monthly_income_before_factoring_money, income_considered_for_foir_money}
              end

              # Calculate Personal Liabilities Validation values
              # Get all sole proprietorships to count applicants and co-applicants
              all_sole_props = Map.get(application, :sole_proprietorships, []) || []

              # Count applicants and co-applicants
              applicant_count = Enum.count(all_sole_props, fn sp ->
                applicant_type = Map.get(sp, :applicant_type, "") || Map.get(sp, "applicant_type", "")
                applicant_type == "Applicant"
              end)

              co_applicant_count = Enum.count(all_sole_props, fn sp ->
                applicant_type = Map.get(sp, :applicant_type, "") || Map.get(sp, "applicant_type", "")
                applicant_type == "Co-Applicant"
              end)

              # Get dependents from ALL sole proprietorships (all applicants and co-applicants)
              dependent_info_entries = all_sole_props
                |> Enum.flat_map(fn sp_entry ->
                  deps = Map.get(sp_entry, :sole_proprietorship_dependent_info, []) ||
                    Map.get(sp_entry, "sole_proprietorship_dependent_info", []) ||
                    []
                  case deps do
                    list when is_list(list) -> list
                    %{} = record -> [record]
                    _ -> []
                  end
                end)

              # Children Education: Count is_student = true, multiply by 500
              children_education_count = Enum.count(dependent_info_entries, fn dep ->
                is_student = Map.get(dep, :is_student, false) || Map.get(dep, "is_student", false)
                is_student == true
              end)
              children_education_amount = children_education_count * 500

              # Medical: Count dependents over 60 years old, multiply by 500
              medical_count = Enum.count(dependent_info_entries, fn dep ->
                age_in_years = Map.get(dep, :age_in_years) || Map.get(dep, "age_in_years")
                case age_in_years do
                  age when is_integer(age) -> age > 60
                  age when is_binary(age) ->
                    case Integer.parse(String.trim(age)) do
                      {int_age, _} -> int_age > 60
                      _ -> false
                    end
                  _ -> false
                end
              end)
              medical_amount = medical_count * 500

              # Essentials: Count total (applicants + co-applicants + dependents), multiply by lifestyle category multiplier
              total_people_count = applicant_count + co_applicant_count + length(dependent_info_entries)

              # Get lifestyle category from sp UDF
              sp_udf = Map.get(sp, :udfd) || Map.get(sp, "udfd") || %{}
              lifestyle_category = Map.get(sp_udf, "Lifestyle Category", "") || ""

              essentials_multiplier = case String.downcase(String.trim(lifestyle_category)) do
                "essential" -> 700
                "comfort" -> 1000
                "luxury" -> 1500
                _ -> 700  # Default to Essential if not specified
              end
              essentials_amount = total_people_count * essentials_multiplier

              # Create Personal Liabilities Validation table
              personal_liabilities_table = [
                [
                  "text",
                  "Minimum Required Expenses",
                  [class: "text-xs text-gray-500 pb-2"]
                ],
                [
                  "list",
                  ["Personal Expenses Validation", [
                    [
                      ["text", "Children Education"],
                      ["text", format_money.(%Money{amount: children_education_amount * 100, currency: :INR})]
                    ],
                    [
                      ["text", "Medical"],
                      ["text", format_money.(%Money{amount: medical_amount * 100, currency: :INR})]
                    ],
                    [
                      ["text", "Essentials"],
                      ["text", format_money.(%Money{amount: essentials_amount * 100, currency: :INR})]
                    ]
                  ]],
                  [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                ]
              ]

              # Generate summary sections for each record
              summary_sections = all_other_income_records
                |> Enum.with_index()
                |> Enum.map(fn {record, record_idx} ->
                  {business_name, avg_revenue, operating_expenses, net_income, income_considered_for_foir} = calculate_record_summary.(record, record_idx)

                  [
                    "list",
                    ["Income Summary - #{format_text.(business_name)}", [
                      [
                        ["text", "Average Net Monthly Revenue"],
                        ["text", case avg_revenue do
                          %Money{} = money -> format_money.(money)
                          nil -> "-"
                          _ -> "-"
                        end]
                      ],
                      [
                        ["text", "Operating Expenses"],
                        ["text", case operating_expenses do
                          %Money{} = money -> format_money.(money)
                          nil -> "-"
                          _ -> "-"
                        end]
                      ],
                      [
                        ["text", "Net Monthly Income (before factoring)"],
                        ["text", case net_income do
                          %Money{} = money -> format_money.(money)
                          nil -> "-"
                          _ -> "-"
                        end]
                      ],
                      [
                        ["text", "Income Considered for FOIR"],
                        ["text", case income_considered_for_foir do
                          %Money{} = money -> format_money.(money)
                          nil -> "-"
                          _ -> "-"
                        end]
                      ]
                    ]],
                    [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                  ]
                end)

              foir_table = cond do
                show_foir_table_global ->
                  [
                    "list",
                    ["FOIR Calculation", foir_table_rows_global],
                    [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                  ]
                selected_assessment == :none ->
                  ["text", "FOIR not available – no valid assessment option", [class: "text-sm text-amber-600 bg-amber-50 p-3 rounded-lg mb-4"]]
                true ->
                  nil
              end
            assoc_udf_schemas = %{
              "sole_proprietorship_business_expenses" => Map.get(application.product.application_requirements.udf || %{}, "sole_proprietorship_business_expenses", []),
              "sole_proprietorship_personal_expenses" => Map.get(application.product.application_requirements.udf || %{}, "sole_proprietorship_personal_expenses", [])
            }
            [
              "other-income-" <> to_string(tab_id),
              ["text", tab_label],
                [
                  "multi",
                  [
                    [
                      "text",
                    "Capture supplemental income streams and expense margins for this proprietor.",
                      [class: "text-xs text-gray-500 pb-2"]
                    ],
                    comparison_table
                  ] ++ personal_liabilities_table ++ summary_sections ++ (if foir_table, do: [foir_table], else: []) ++ [
                    [
                      "table_form",
                      %{
                      title: "Other Income & Expenses",
                        records: all_other_income_records,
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
                          %{
                            label: "Business Name",
                            render: fn record ->
                              # Get business name from UDF field
                              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
                              business_name = Map.get(udfd, "Business Name*") ||
                                Map.get(udfd, "Business Name") ||
                                Map.get(record, :business_name) ||
                                Map.get(record, "business_name") ||
                                "-"
                              format_text.(business_name)
                            end
                          },
                          %{
                            label: "Document Type",
                            render: fn record ->
                              format_text.(Map.get(record, :income_document_type) ||
                                Map.get(record, "income_document_type"))
                            end
                          },
                          %{
                            label: "Net Monthly Revenue",
                            render: fn record ->
                              # Get Month 1, Month 2, and Month 3 Revenue
                              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

                              # Try multiple field name variations
                              month1_revenue = Map.get(udfd, "Month 1 Revenue*") ||
                                Map.get(udfd, "Month 1 Revenue") ||
                                Map.get(udfd, "month_1_revenue") ||
                                Map.get(udfd, "month1_revenue") ||
                                Map.get(record, :month_1_revenue) ||
                                Map.get(record, "month_1_revenue") ||
                                Map.get(record, :month1_revenue) ||
                                Map.get(record, "month1_revenue")

                              month2_revenue = Map.get(udfd, "Month 2 Revenue*") ||
                                Map.get(udfd, "Month 2 Revenue") ||
                                Map.get(udfd, "month_2_revenue") ||
                                Map.get(udfd, "month2_revenue") ||
                                Map.get(record, :month_2_revenue) ||
                                Map.get(record, "month_2_revenue") ||
                                Map.get(record, :month2_revenue) ||
                                Map.get(record, "month2_revenue")

                              month3_revenue = Map.get(udfd, "Month 3 Revenue*") ||
                                Map.get(udfd, "Month 3 Revenue") ||
                                Map.get(udfd, "month_3_revenue") ||
                                Map.get(udfd, "month3_revenue") ||
                                Map.get(record, :month_3_revenue) ||
                                Map.get(record, "month_3_revenue") ||
                                Map.get(record, :month3_revenue) ||
                                Map.get(record, "month3_revenue")

                              # Helper function to extract amount from various formats (keeps in rupees)
                              extract_amount = fn value ->
                                case value do
                                  %Money{} = money ->
                                    # Convert from paise to rupees
                                    div(money.amount, 100)
                                  %{amount: amount} = map ->
                                    case Map.get(map, :currency) do
                                      :INR -> div(amount, 100)  # Convert paise to rupees
                                      _ -> amount  # Assume rupees
                                    end
                                  amount when is_integer(amount) -> amount  # Keep as rupees
                                  amount when is_float(amount) -> trunc(amount)  # Keep as rupees
                                  amount when is_binary(amount) ->
                                    # Parse string values - keep as rupees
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

                              # Extract amounts (all in rupees)
                              amount1 = extract_amount.(month1_revenue)
                              amount2 = extract_amount.(month2_revenue)
                              amount3 = extract_amount.(month3_revenue)

                              # Sum the three months (all in rupees)
                              total_amount_rupees = amount1 + amount2 + amount3

                              case total_amount_rupees do
                                0 -> "-"
                                _ ->
                                  # Convert rupees to paise for Money struct
                                  format_money.(%Money{amount: total_amount_rupees * 100, currency: :INR})
                              end
                            end
                          },
                          Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_other_income_and_expenses")
                        ],
                        form: %{
                          action_form: [
                          target_module: DashWeb.SoleProprietorship.SoleProprietorshipOtherIncomeAndExpensesLive.FormComponent,
                          inner_id: "other-income-form-" <> to_string(tab_id),
                          layout_key: "sole_proprietorship_other_income_and_expenses",
                            module_assigns: %{
                            sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: tab_label,
                            sole_proprietorship_financial_info_id: financial_info_id,
                            assoc_udf_schemas: assoc_udf_schemas
                            }
                          ],
                          on_new: fn _ctx ->
                            %{
                              action: :new,
                              module_assigns: %{
                              sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                              sole_proprietorship_name: tab_label,
                              sole_proprietorship_financial_info_id: financial_info_id,
                              assoc_udf_schemas: assoc_udf_schemas
                              }
                            }
                          end,
                          on_edit: fn record, _ctx ->
                            %{
                              action: :edit,
                              module_assigns: %{
                              sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                              sole_proprietorship_name: tab_label,
                              sole_proprietorship_financial_info_id: financial_info_id,
                              sole_proprietorship_other_income_and_expenses: record,
                              assoc_udf_schemas: assoc_udf_schemas
                              }
                            }
                          end
                        }
                      }
                    ]
                  ]
                ]
              ]
          end
        end)
      |> case do
        [] ->
          [[
            "no-other-income",
            ["text", "No Other Income & Expenses"],
            ["text", "Add sole proprietorship financial info before recording other income or expense details."]
          ]]

        data ->
          data
      end

    [["sole-prop-other-income", ["text", "Other Income & Expenses"], ["tabs", tabs]]]
  end
end

sole_prop_other_income_and_expenses_encoded = sole_prop_other_income_and_expenses_ast |> Macro.to_string() |> Base.encode64()

sole_prop_income_sources_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    # Industry Margin Lookup Table
    industry_margin_table = %{
      "Agri cultivation" => %{"U" => 75, "R" => 75},
      "Dairy / Milk production" => %{"U" => 65, "R" => 65},
      "Allied agri activities" => %{"U" => 55, "R" => 55},
      "Retail Trade" => %{"U" => 25, "R" => 25},
      "Wholesale Trade" => %{"U" => 15, "R" => 15},
      "Manufacturing" => %{"U" => 30, "R" => 30},
      "Services / Job works" => %{"U" => 45, "R" => 45},
      "Salary / Rental / Pension / Interest" => %{"U" => 100, "R" => 100}
    }

    # Assessment & FOIR calculations (simplified)
    current_assessment = :pd_income
    loan_requirement = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") || %{}
    udfd = Map.get(loan_requirement, :udfd) || Map.get(loan_requirement, "udfd") || %{}
    product = Map.get(udfd, "Product") || "UBL1"

    sole_props =
      application
      |> then(fn app ->
        Map.get(app, :sole_proprietorships) ||
          Map.get(app, "sole_proprietorships") ||
          []
      end)
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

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

    get_business_info = fn sp, idx ->
      business_infos =
        Map.get(sp, :sole_proprietorship_business_info) ||
          Map.get(sp, "sole_proprietorship_business_info") ||
          []
        |> case do
          list when is_list(list) -> list
          %{} = info -> [info]
          _ -> []
        end

      Enum.at(business_infos, idx) || List.first(business_infos) || %{}
    end

    get_industry_margin = fn sp, idx ->
      business_info = get_business_info.(sp, idx)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      business_info_udf = Map.get(business_info, :udfd) || Map.get(business_info, "udfd") || %{}
      locality_str = Map.get(business_info_udf, "Locality Type") || ""
      business_name_normalized = (nob || "") |> String.trim()

      margin_map =
        case Map.get(industry_margin_table, business_name_normalized) do
          nil ->
            found_key =
              Enum.find(Map.keys(industry_margin_table), fn key ->
                String.downcase(String.trim(key)) == String.downcase(business_name_normalized)
              end)

            if found_key, do: Map.get(industry_margin_table, found_key), else: %{"U" => 20, "R" => 25}

          found ->
            found
        end

      # Check for semi-urban first (before urban, since "semi-urban" contains "urban")
      is_semi_urban = String.contains?(String.downcase(locality_str || ""), "semi-urban")
      is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
      is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

      cond do
        is_rural or is_semi_urban -> Map.get(margin_map, "R", 25)
        is_urban -> Map.get(margin_map, "U", 20)
        true -> Map.get(margin_map, "U", 20)
      end
    end

    extract_operating_expenses_rupees = fn other_income_records ->
      other_income_records
      |> Enum.reduce(0, fn record, acc ->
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

    # Compute global avg_business_credits_rupees for factoring calculation
    compute_avg_business_credits_rupees = fn ->
      sole_props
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
        {total, count} -> total / count / 100  # Convert paise to rupees
      end
    end

    avg_business_credits_rupees = compute_avg_business_credits_rupees.()

    compute_business_income_for_foir_paise = fn ->
      sole_props
      |> Enum.reduce(0, fn sp, acc ->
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

          industry_margin = get_industry_margin.(sp, analysis_idx)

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
      sole_props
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
        |> Enum.with_index()
        |> Enum.reduce(acc, fn {record, record_idx}, acc2 ->
          udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

          month1 = Map.get(udfd_record, "Month 1 Revenue") || Map.get(record, :month_1_revenue) || Map.get(record, "month_1_revenue")
          month2 = Map.get(udfd_record, "Month 2 Revenue") || Map.get(udfd_record, "Month 2 Revenue*") || Map.get(record, :month_2_revenue) || Map.get(record, "month_2_revenue")
          month3 = Map.get(udfd_record, "Month 3 Revenue") || Map.get(udfd_record, "Month 3 Revenue*") || Map.get(record, :month_3_revenue) || Map.get(record, "month_3_revenue")

          amount1 = parse_udf_number.(month1)
          amount2 = parse_udf_number.(month2)
          amount3 = parse_udf_number.(month3)

          # Always divide by 3, regardless of zero values
          base_revenue_rupees = div(amount1 + amount2 + amount3, 3)

          total_operating_expenses_rupees = extract_operating_expenses_rupees.([record])
          net_income_rupees = max(base_revenue_rupees - total_operating_expenses_rupees, 0)

          net_margin =
            if base_revenue_rupees > 0 do
              (net_income_rupees / base_revenue_rupees) * 100
            else
              nil
            end

          industry_margin = get_industry_margin.(sp, record_idx)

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
      sole_props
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

            per_month_sale_value =
              Map.get(record, :value_1) ||
                Map.get(record, "value_1") || 0

            sale_price_value =
              Map.get(record, :field_2) ||
                Map.get(record, "field_2") || 0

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

            # Apply factoring: 1.0 if avg_business_credits/revenue > 0.75, else 0.75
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

            industry_margin = get_industry_margin.(sp, itr_idx)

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
      sole_props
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
      sole_props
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
            obligated_for_foir =
              Map.get(loan, :obligated_for_foir) || Map.get(loan, "obligated_for_foir") || false

            if obligated_for_foir do
              acc3
            else
              monthly_obligations =
                Map.get(loan, :monthly_obligations) || Map.get(loan, "monthly_obligations")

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

    applied_loan_amount =
      Map.get(loan_requirement, :applied_loan_amount) || Map.get(loan_requirement, "applied_loan_amount")

    applied_loan_interest =
      Map.get(loan_requirement, :applied_loan_interest) || Map.get(loan_requirement, "applied_loan_interest")

    applied_loan_tenure =
      Map.get(loan_requirement, :applied_loan_tenure) || Map.get(loan_requirement, "applied_loan_tenure")

    prospective_emi_paise =
      case {applied_loan_amount, applied_loan_interest, applied_loan_tenure} do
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

    pd_allowed_for_ubl2 =
      product == "UBL2" and is_number(foir_business) and is_number(foir_kachha) and foir_business > 50 and foir_kachha > 50

    assessment_options =
      case product do
        "UBL2" ->
          [{:business_credits, foir_business}, {:kachha_bills, foir_kachha}] ++
            (if pd_allowed_for_ubl2, do: [{:pd_income, foir_pd}], else: [])

        _ ->
          [{:business_credits, foir_business}, {:kachha_bills, foir_kachha}, {:pd_income, foir_pd}]
      end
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
        value when is_number(value) ->
          :erlang.float_to_binary(value * 1.0, decimals: 2) <> "%"
        _ ->
          "Enter Data"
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
        ["text", "Kachha Bills FOIR"],
        ["text", format_foir.(foir_kachha) <> selected_indicator.(:kachha_bills)]
      ],
      [
        ["text", "PD Income Assessment FOIR"],
        ["text", format_foir.(foir_pd) <> selected_indicator.(:pd_income)]
      ]
    ]

    # Helper function to calculate income_considered_for_foir_money for a single ITR entry
    calculate_itr_income_considered_for_foir = fn sp, itr, itr_idx ->
          income_sources =
            case Map.get(itr, :sole_proprietorship_income_sources) || Map.get(itr, "sole_proprietorship_income_sources") do
              nil -> []
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

              # Calculate total Net Income from all income source records
              total_net_income_money =
        income_sources
                |> Enum.reduce(0, fn record, acc ->
                  udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

          per_month_sale_value =
            Map.get(record, :value_1) ||
              Map.get(record, "value_1") || 0

          sale_price_value =
            Map.get(record, :field_2) ||
              Map.get(record, "field_2") || 0

          per_month_sale_amount =
            case per_month_sale_value do
                    %Money{} = money -> money.amount
                    %{amount: amount} -> amount
                    amount when is_integer(amount) -> amount
                    amount when is_binary(amount) ->
                      case Integer.parse(amount) do
                        {int, _} -> int
                        :error -> nil
                      end
                    _ -> nil
                  end

          sale_amount =
            case sale_price_value do
                    %Money{} = money -> money.amount
                    %{amount: amount} -> amount
                    amount when is_integer(amount) -> amount * 100
                    amount when is_binary(amount) ->
                      case Integer.parse(amount) do
                        {int, _} -> int * 100
                        :error -> nil
                      end
                    _ -> nil
                  end

                  case {per_month_sale_amount, sale_amount} do
                    {nil, _} -> acc
                    {_, nil} -> acc
                    {per_month, sale} when is_integer(per_month) and is_integer(sale) ->
                      net_income_amount = per_month * sale
                      acc + net_income_amount
                    _ -> acc
                  end
                end)
                |> case do
                  0 -> nil
                  total_amount -> %Money{amount: total_amount, currency: :INR}
                end

              # Calculate total Operating Expenses from all income source records
              total_operating_expenses_money =
        income_sources
                |> Enum.reduce(0, fn record, acc ->
                  expense_amount =
                    case Map.get(record, :operating_expenses) ||
                           Map.get(record, "operating_expenses") do
              %Money{} = money -> money.amount
              %{amount: amount} -> amount
              amount when is_integer(amount) -> amount
                      amount when is_binary(amount) ->
                        case Integer.parse(amount) do
                  {int, _} -> int
                          :error -> 0
                        end
                      _ -> 0
                    end

                  acc + expense_amount
                end)
                |> case do
                  0 -> nil
                  total_amount -> %Money{amount: total_amount, currency: :INR}
                end

      # Calculate Net Monthly Income (before factoring)
              net_monthly_income_before_factoring_money =
                case {total_net_income_money, total_operating_expenses_money} do
                  {nil, _} -> nil
                  {_, nil} -> total_net_income_money
                  {%Money{amount: net_amount}, %Money{amount: exp_amount}} ->
                    net_monthly_amount = net_amount - exp_amount
                    %Money{amount: net_monthly_amount, currency: :INR}
                end

      # Map ITR index to corresponding business_info (first ITR -> first business_info, etc.)
              business_infos =
                Map.get(sp, :sole_proprietorship_business_info) ||
                  Map.get(sp, "sole_proprietorship_business_info") ||
                  []
                |> case do
                  list when is_list(list) -> list
                  %{} = info -> [info]
                  _ -> []
                end

              business_info =
                case business_infos do
                  [] -> %{}
                  infos ->
            business_info_index = itr_idx
            Enum.at(infos, business_info_index) || List.first(infos) || %{}
        end

      business_info_udf =
        Map.get(business_info, :udfd, %{}) ||
          Map.get(business_info, "udfd") ||
          %{}

      nature_of_business =
        Map.get(business_info, :nature_of_business) ||
          Map.get(business_info, "nature_of_business")

              locality_str = Map.get(business_info_udf, "Locality Type", "") || ""

      # Get ALL breakdown_records from all banking_analysis entries
              all_breakdown_records =
                case Map.get(sp, :sole_proprietorship_financial_info) do
                  list when is_list(list) -> list
                  %{} = info -> [info]
                  _ -> []
                end
                |> Enum.flat_map(fn info ->
                  case Map.get(info, :sole_proprietorship_bank_accounts) do
                    list when is_list(list) -> list
                    %{} = account -> [account]
                    _ -> []
                  end
                  |> Enum.flat_map(fn account ->
                    analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []
                    analyses
                    |> Enum.flat_map(fn analysis ->
              breakdowns =
                Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                        Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                        []

                      case breakdowns do
                        nil -> []
                        list when is_list(list) -> list
                        %{} = record -> [record]
                        _ -> []
                      end
                    end)
                  end)
                end)

              # Calculate average business credits from all breakdown records
      {total_business_credits_paise, breakdown_count} =
        all_breakdown_records
                |> Enum.reduce({0, 0}, fn breakdown_record, {acc_total, acc_count} ->
          credit =
            Map.get(
              breakdown_record,
              :sole_proprietorship_banking_analysis_breakdown_credit
            ) ||
              Map.get(
                breakdown_record,
                "sole_proprietorship_banking_analysis_breakdown_credit"
              ) ||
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
                    nil -> {acc_total, acc_count}
                    amount -> {acc_total + amount, acc_count + 1}
                  end
                end)

      average_business_credits_money_for_foir =
        case breakdown_count do
                0 -> nil
                count ->
                  average_amount_paise = div(total_business_credits_paise, count)
                  %Money{amount: average_amount_paise, currency: :INR}
              end

              # Base Revenue = Total Net Revenue (convert to rupees)
      base_revenue_rupees =
        case total_net_income_money do
                %Money{amount: amount} -> amount / 100
                _ -> 0
              end

              # Factoring Ratio Calculation
      factoring_ratio =
        case average_business_credits_money_for_foir do
                nil -> "Enter Data"
                %Money{amount: avg_bc_paise} ->
                  average_business_credits_rupees = avg_bc_paise / 100

                  cond do
                    average_business_credits_rupees == 0 -> "Enter Data"
                    base_revenue_rupees == 0 -> "-"
                    (average_business_credits_rupees / base_revenue_rupees) > 0.75 -> 1
                    true -> 0.75
                  end

          _ ->
            "Enter Data"
              end

              # Net Income After Factoring
      net_income_after_factoring_rupees =
        case {net_monthly_income_before_factoring_money, factoring_ratio} do
                {nil, _} -> nil
                {_, "-"} -> nil
                {_, "Enter Data"} -> nil
                {%Money{amount: net_amount_paise}, ratio} when is_number(ratio) ->
                  (net_amount_paise / 100) * ratio

          _ ->
            nil
              end

              # Net Margin
      net_margin =
        case {net_income_after_factoring_rupees, base_revenue_rupees} do
                {nil, _} -> nil
                {_, 0} -> nil
                {net_inc, base_rev} when net_inc != nil and base_rev > 0 ->
                  (net_inc / base_rev) * 100

          _ ->
            nil
        end

      # Industry Margin (using correct business_info mapping via itr_idx)
      industry_margin =
        case nature_of_business do
          nil ->
            nil

                nob ->
                  business_name_normalized = (nob || "") |> String.trim()

            margin_map =
              case Map.get(industry_margin_table, business_name_normalized) do
                    nil ->
                  found_key =
                    Enum.find(Map.keys(industry_margin_table), fn key ->
                      String.downcase(String.trim(key)) ==
                        String.downcase(business_name_normalized)
                    end)

                  if found_key,
                    do: Map.get(industry_margin_table, found_key),
                    else: %{"U" => 20, "R" => 25}

                found ->
                  found
                  end

                  # Check for semi-urban first (before urban, since "semi-urban" contains "urban")
                  is_semi_urban = String.contains?(String.downcase(locality_str || ""), "semi-urban")
                  is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
                  is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

                  cond do
                    is_rural or is_semi_urban -> Map.get(margin_map, "R", 25)
                    is_urban -> Map.get(margin_map, "U", 20)
                    true -> Map.get(margin_map, "U", 20)
                  end
              end

              # Effective Margin
      effective_margin =
        case {net_margin, industry_margin} do
                {nil, _} -> nil
                {_, nil} -> nil
                {net_m, ind_m} when net_m != nil and ind_m != nil ->
                  min(net_m, ind_m)

          _ ->
            nil
              end

              # Income Considered for FOIR (apply industry/locality margin)
      income_considered_for_foir_money =
                case {effective_margin, base_revenue_rupees} do
                  {eff, base} when is_number(eff) and base > 0 ->
                    %Money{amount: trunc(base * (eff / 100) * 100), currency: :INR}

                  _ ->
                    nil
                end

      # Return all values needed for display
      %{
        total_net_income_money: total_net_income_money,
        total_operating_expenses_money: total_operating_expenses_money,
        net_monthly_income_before_factoring_money: net_monthly_income_before_factoring_money,
        income_considered_for_foir_money: income_considered_for_foir_money
      }
    end

    comparison_table = [
      "list",
      ["Assessment Selection - FOIR", comparison_table_rows],
      [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
    ]

    # Calculate total PD income from all ITR entries using correct industry margin logic
    # Sum up all income_considered_for_foir_money values from each ITR entry's Income Summary table
    total_pd_income_considered_paise =
      sole_props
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
        |> Enum.with_index()
        |> Enum.reduce(acc, fn {itr, itr_idx}, acc2 ->
          result = calculate_itr_income_considered_for_foir.(sp, itr, itr_idx)

          # Add to accumulator (convert Money to paise)
          case result.income_considered_for_foir_money do
            %Money{amount: amount} -> acc2 + amount
            _ -> acc2
          end
        end)
      end)

    total_income_considered_paise = salary_income_paise + selected_income_paise

    # Calculate Personal Expenses
    total_personal_expenses_paise = sole_props
      |> Enum.reduce(0, fn sp, total ->
        financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
          list when is_list(list) -> List.first(list) || %{}
          %{} = info -> info
          _ -> %{}
        end

        other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
          Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
          []

        sp_personal_expenses = Enum.reduce(other_income_entries, 0, fn entry, sum ->
          personal_expenses = Map.get(entry, :sole_proprietorship_personal_expenses) ||
            Map.get(entry, "sole_proprietorship_personal_expenses") ||
            %{}

          personal_expenses_list = case personal_expenses do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

          Enum.reduce(personal_expenses_list, sum, fn pe_record, acc ->
            personal_expenses_udf = Map.get(pe_record, :udfd) ||
              Map.get(pe_record, "udfd") ||
              %{}

            # Extract specific core expense fields
            house_rent = Map.get(pe_record, :house_rent_per_month) || Map.get(pe_record, "house_rent_per_month")
            children_education = Map.get(pe_record, :children_education_per_month) || Map.get(pe_record, "children_education_per_month")
            medical_cost = Map.get(pe_record, :medical_cost_per_month) || Map.get(pe_record, "medical_cost_per_month")
            other_personal_expense = Map.get(pe_record, :other_personal_expense_per_month) || Map.get(pe_record, "other_personal_expense_per_month")

            core_expenses_paise = [house_rent, children_education, medical_cost, other_personal_expense]
              |> Enum.reduce(0, fn value, field_acc ->
                if value != nil do
                  amount_rupees = parse_money_rupees.(value)
                  field_acc + trunc(amount_rupees * 100)
                else
                  field_acc
                end
              end)

            # Extract specific UDF fields from personal expenses
            udf_field_names = ["Life Insurance", "Health Insurance", "Vehicle Insurance", "Chit fund", "Electricity", "Groceries"]
            udf_expenses_paise = udf_field_names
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

    # Calculate Free Cash Flows
    free_cash_flows_paise = total_income_considered_paise - existing_emi_paise - prospective_emi_paise - total_personal_expenses_paise

    # Calculate Unsecured POS
    unsecured_loan_types = [
      "Personal Loan",
      "Business Loan",
      "Credit Card",
      "BNPL",
      "Cash Credit",
      "Overdraft",
      "XYZ Loan",
      "JLG / MFI loan",
      "Consumer Durable loan",
      "Other Unsecured Term loan",
      "Other unsecured loan"
    ]

    unsecured_pos_paise = sole_props
      |> Enum.reduce(0, fn sp, total ->
        credit_infos = Map.get(sp, :sole_proprietorship_credit_info) ||
          Map.get(sp, "sole_proprietorship_credit_info") ||
          []
          |> case do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        sp_unsecured = Enum.reduce(credit_infos, 0, fn ci, sum ->
          existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) ||
            Map.get(ci || %{}, "sole_proprietorship_existing_loans", []) ||
            []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          loans_unsecured = Enum.reduce(existing_loans, 0, fn loan, unsecured_sum ->
            loan_type = Map.get(loan || %{}, :loan_type, "") ||
              Map.get(loan || %{}, "loan_type", "") ||
              ""

            outstanding_amount_value = Map.get(loan || %{}, :outstanding_amount, %{amount: 0}) ||
              Map.get(loan || %{}, "outstanding_amount", %{amount: 0}) ||
              %{amount: 0}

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

    # Calculate Gross Assessed Annual Turnover
    # Determine which source type was used (same logic as assessment selection)
    # Check if PD Income is allowed (UBL2 gate: both Business Credits and Kachha Bills FOIR > 50%)
    pd_allowed_for_turnover =
      case product do
        "UBL2" -> is_number(foir_business) and is_number(foir_kachha) and foir_business > 50 and foir_kachha > 50
        _ -> true
      end

    # Build assessment options for turnover calculation (same logic as FOIR selection)
    turnover_assessment_options =
      [{:banking_credit, business_income_for_foir_paise}, {:other_income, kachha_income_for_foir_paise}] ++
      (if pd_allowed_for_turnover, do: [{:pd_income, pd_income_for_foir_paise}], else: [])
      |> Enum.filter(fn {_k, v} -> is_number(v) and v > 0 end)

    # Select the assessment with maximum income_for_foir for turnover calculation
    {overall_source_type_for_turnover, _} = case turnover_assessment_options do
      [] -> {:banking_credit, business_income_for_foir_paise}  # Default fallback
      options -> Enum.max_by(options, fn {_k, v} -> v end)
    end

    # Calculate monthly base revenue based on source type (recalculate base revenue, not income_for_foir)
    monthly_base_revenue_rupees = case overall_source_type_for_turnover do
      :other_income ->
        # Sum of average net monthly revenues from all other_income records
        sole_props
        |> Enum.reduce(0, fn sp, acc ->
          financial_info = Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

          other_income_records = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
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
            month1 = Map.get(udfd_record, "Month 1 Revenue") || Map.get(record, :month_1_revenue) || Map.get(record, "month_1_revenue")
            month2 = Map.get(udfd_record, "Month 2 Revenue") || Map.get(udfd_record, "Month 2 Revenue*") || Map.get(record, :month_2_revenue) || Map.get(record, "month_2_revenue")
            month3 = Map.get(udfd_record, "Month 3 Revenue") || Map.get(udfd_record, "Month 3 Revenue*") || Map.get(record, :month_3_revenue) || Map.get(record, "month_3_revenue")
            amount1 = parse_udf_number.(month1)
            amount2 = parse_udf_number.(month2)
            amount3 = parse_udf_number.(month3)
            avg_revenue_rupees = div(amount1 + amount2 + amount3, 3)
            acc2 + avg_revenue_rupees
          end)
        end)

      :banking_credit ->
        # Sum of average business credits from all banking breakdown records
        sole_props
        |> Enum.reduce(0, fn sp, acc ->
          financial_info = Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

          bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts) ||
            Map.get(financial_info, "sole_proprietorship_bank_accounts") ||
            []

          bank_accounts
          |> Enum.reduce(acc, fn account, acc2 ->
            analyses = Map.get(account, :sole_proprietorship_banking_analysis) ||
              Map.get(account, "sole_proprietorship_banking_analysis") ||
              []

            analyses
            |> Enum.reduce(acc2, fn analysis, acc3 ->
              breakdowns = Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                []
                |> case do
                  nil -> []
                  list when is_list(list) -> list
                  %{} = record -> [record]
                  _ -> []
                end

              {total_credits, count} = breakdowns
              |> Enum.reduce({0, 0}, fn record, {total_acc, count_acc} ->
                credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                  Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
                  %{}

                business_credits_amount = case Map.get(credit, :business_credits) ||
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

              avg_credits_rupees = case count do
                0 -> 0
                c -> (total_credits / 100) / c
              end

              acc3 + avg_credits_rupees
            end)
          end)
        end)

      :pd_income ->
        # Sum of total net revenues from all ITR income sources
        sole_props
        |> Enum.reduce(0, fn sp, acc ->
          financial_info = Map.get(sp, :sole_proprietorship_financial_info) ||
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

            total_revenue_rupees = income_sources
            |> Enum.reduce(0, fn record, revenue_acc ->
              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
              per_month_sale = Map.get(record, :value_1) ||
                Map.get(record, "value_1") || 0
              sale_price = Map.get(record, :field_2) ||
                Map.get(record, "field_2") || 0

              per_month_rupees = parse_udf_number.(per_month_sale)
              sale_price_rupees = parse_udf_number.(sale_price)
              operating_expense_value = Map.get(udfd, "Operating Expense") ||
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

    # Calculate total salary income (annual)
    total_salary_annual_rupees = sole_props
      |> Enum.reduce(0, fn sp, total ->
        financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
          list when is_list(list) -> List.first(list) || %{}
          %{} = info -> info
          _ -> %{}
        end

        salary_entries = Map.get(financial_info, :sole_proprietorship_salary) ||
          Map.get(financial_info, "sole_proprietorship_salary") ||
          []

        sp_salary = Enum.reduce(salary_entries, 0, fn salary_record, sum ->
          net_salary_value = Map.get(salary_record, :net_salary) ||
            Map.get(salary_record, "net_salary")
          net_salary_rupees = parse_money_rupees.(net_salary_value)
          sum + net_salary_rupees
        end)

        total + sp_salary
      end)

    # Gross Assessed Annual Turnover = (monthly base revenue * 12) + (total salary * 12)
    gross_assessed_annual_turnover_rupees = (monthly_base_revenue_rupees * 12) + (total_salary_annual_rupees * 12)

    # Calculate Unsecured Leverage
    applied_loan_amount_rupees = parse_money_rupees.(applied_loan_amount)
    total_unsecured_exposure_rupees = (unsecured_pos_paise / 100) + applied_loan_amount_rupees

    unsecured_leverage_percentage = if gross_assessed_annual_turnover_rupees > 0 do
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
      if selected_assessment == current_assessment and is_number(selected_foir) do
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
          ]
          # [
          #   ["text", "Unsecured POS"],
          #   ["text", format_money_from_paise.(unsecured_pos_paise)]
          # ],
          # [
          #   ["text", "Unsecured Leverage"],
          #   ["text", format_percentage.(unsecured_leverage_percentage)]
          # ]
        ]
      else
        []
      end

    show_foir_table_global = length(foir_table_rows_global) > 0

    tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_entries =
          case Map.get(financial_info, :sole_proprietorship_itr_and_financials) || Map.get(financial_info, "sole_proprietorship_itr_and_financials") do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        Enum.with_index(itr_entries)
        |> Enum.map(fn {itr, itr_idx} ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

          financial_year = Map.get(itr, :financial_year) ||
            Map.get(itr, "financial_year") ||
            Map.get(itr, :assessment_year) ||
            Map.get(itr, "assessment_year")

          label =
            [
              Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor",
              financial_year,
              "Income Sources"
            ]
            |> Enum.reject(&(&1 in [nil, ""]))
            |> Enum.join(" - ")

          income_sources =
            Map.get(itr, :sole_proprietorship_income_sources) ||
              Map.get(itr, "sole_proprietorship_income_sources") ||
              []

          records =
            case income_sources do
              nil -> []
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

              format_money = fn value ->
                case value do
                  %Money{} = money -> Money.to_string(money)
                  %{amount: amount} -> to_string(amount)
                  nil -> "-"
                  "" -> "-"
                  other -> to_string(other)
                end
              end

              format_text = fn value ->
                case value do
                  nil -> "-"
                  "" -> "-"
                  other when is_binary(other) -> String.trim(other)
                  other -> to_string(other)
                end
              end

              # Calculate total Net Income from all income source records
              total_net_income_money =
                records
                |> Enum.reduce(0, fn record, acc ->
                  udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

                  per_month_sale_value = Map.get(record, :value_1) ||
                                        Map.get(record, "value_1") || 0

                  sale_price_value = Map.get(record, :field_2) ||
                                    Map.get(record, "field_2") || 0

                  per_month_sale_amount = case per_month_sale_value do
                    %Money{} = money -> money.amount
                    %{amount: amount} -> amount
                    amount when is_integer(amount) -> amount
                    amount when is_binary(amount) ->
                      case Integer.parse(amount) do
                        {int, _} -> int
                        :error -> nil
                      end
                    _ -> nil
                  end

                  sale_amount = case sale_price_value do
                    %Money{} = money -> money.amount
                    %{amount: amount} -> amount
                    amount when is_integer(amount) -> amount * 100
                    amount when is_binary(amount) ->
                      case Integer.parse(amount) do
                        {int, _} -> int * 100
                        :error -> nil
                      end
                    _ -> nil
                  end

                  case {per_month_sale_amount, sale_amount} do
                    {nil, _} -> acc
                    {_, nil} -> acc
                    {per_month, sale} when is_integer(per_month) and is_integer(sale) ->
                      net_income_amount = per_month * sale
                      acc + net_income_amount
                    _ -> acc
                  end
                end)
                |> case do
                  0 -> nil
                  total_amount -> %Money{amount: total_amount, currency: :INR}
                end

              # Calculate total Operating Expenses from all income source records
              total_operating_expenses_money =
                records
                |> Enum.reduce(0, fn record, acc ->
                  expense_amount =
                    case Map.get(record, :operating_expenses) ||
                           Map.get(record, "operating_expenses") do
                      %Money{} = money -> money.amount  # Already in paise
                      %{amount: amount} -> amount  # Already in paise
                      amount when is_integer(amount) -> amount  # Assume already in paise if integer
                      amount when is_binary(amount) ->
                        case Integer.parse(amount) do
                          {int, _} -> int  # Assume already in paise if string
                          :error -> 0
                        end
                      _ -> 0
                    end

                  acc + expense_amount
                end)
                |> case do
                  0 -> nil
                  total_amount -> %Money{amount: total_amount, currency: :INR}
                end

              # Calculate Income Considered for FOIR using helper function
              # This calculates all values needed for display using correct industry margin logic
              calculation_result = calculate_itr_income_considered_for_foir.(sp, itr, itr_idx)

              total_net_income_money = calculation_result.total_net_income_money
              total_operating_expenses_money = calculation_result.total_operating_expenses_money
              net_monthly_income_before_factoring_money = calculation_result.net_monthly_income_before_factoring_money
              income_considered_for_foir_money = calculation_result.income_considered_for_foir_money

              foir_table = cond do
                show_foir_table_global ->
                  [
                    "list",
                    ["FOIR Calculation", foir_table_rows_global],
                    [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                  ]
                selected_assessment == :none ->
                  ["text", "FOIR not available – no valid assessment option", [class: "text-sm text-amber-600 bg-amber-50 p-3 rounded-lg mb-4"]]
                true ->
                  nil
              end

          content =
                [
                  "multi",
                  [
                    [
                      "text",
                  "Record income sources including name, turnover, operating expenses, and net income for the selected period.",
                      [class: "text-xs text-gray-500 pb-2"]
                    ],
                    comparison_table,
                    # Summary section
                    [
                      "list",
                      ["Income Summary", [
                        [
                          ["text", "Total Net Revenue"],
                          ["text", case total_net_income_money do
                            %Money{} = money -> format_money.(money)
                            nil -> "-"
                            _ -> "-"
                          end]
                        ],
                        [
                          ["text", "Operating Expenses"],
                          ["text", case total_operating_expenses_money do
                            %Money{} = money -> format_money.(money)
                            nil -> "-"
                            _ -> "-"
                          end]
                        ],
                        [
                          ["text", "Net Monthly Income (before factoring)"],
                          ["text", case net_monthly_income_before_factoring_money do
                            %Money{} = money -> format_money.(money)
                            nil -> "-"
                            _ -> "-"
                          end]
                        ],
                        [
                          ["text", "Income Considered for FOIR"],
                          ["text", case income_considered_for_foir_money do
                            %Money{} = money -> format_money.(money)
                            nil -> "-"
                            _ -> "-"
                          end]
                        ]
                      ]],
                      [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                    ]
                  ] ++ (if foir_table, do: [foir_table], else: []) ++ [
                    [
                      "table_form",
                      %{
                    title: "Income Sources",
                    records: records,
                        row_id: fn record ->
                      case Map.get(record, :id) do
                        nil ->
                          case Map.get(record, "id") do
                            nil -> to_string(System.unique_integer([:positive]))
                            id -> to_string(id)
                          end
                        id -> to_string(id)
                      end
                        end,
                        columns: [
                          %{
                        label: "Product/Service",
                            render: fn record ->
                              format_text.(Map.get(record, :name) || Map.get(record, "name"))
                            end
                          },
                          %{
                            label: "Per month Sale[Units/Quantity]",
                            render: fn record ->
                              value = Map.get(record, :value_1) ||
                                      Map.get(record, "value_1") || 0
                              format_money.(value)
                            end
                          },
                          %{
                            label: "Sale Price[Price per unit]",
                            render: fn record ->
                              value = Map.get(record, :field_2) ||
                                      Map.get(record, "field_2") || 0
                              format_money.(value)
                            end
                          },
                          %{
                            label: "Net Revenue",
                            render: fn record ->
                              # Get UDF fields from udfd map
                              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

                              # Try to get from UDF first, then fallback to direct record fields
                              per_month_sale_value = Map.get(record, :value_1) ||
                                                    Map.get(record, "value_1") || 0

                              sale_price_value = Map.get(record, :field_2) ||
                                                 Map.get(record, "field_2") || 0

                              # Extract amounts - handle Money structs, integers, or strings
                              # Per month Sale is a quantity (no conversion needed)
                              # Sale Price is a money value (convert rupees to paise if needed)
                              per_month_sale_amount = case per_month_sale_value do
                                %Money{} = money -> money.amount
                                %{amount: amount} -> amount
                                amount when is_integer(amount) -> amount  # Quantity, no conversion
                                amount when is_binary(amount) ->
                                  case Integer.parse(amount) do
                                    {int, _} -> int  # Quantity, no conversion
                                    :error -> nil
                                  end
                                _ -> nil
                              end

                              sale_amount = case sale_price_value do
                                %Money{} = money -> money.amount  # Already in paise
                                %{amount: amount} -> amount  # Already in paise
                                amount when is_integer(amount) -> amount * 100  # Convert rupees to paise
                                amount when is_binary(amount) ->
                                  case Integer.parse(amount) do
                                    {int, _} -> int * 100  # Convert rupees to paise
                                    :error -> nil
                                  end
                                _ -> nil
                              end

                              # Calculate Net Income = Per month Sale (quantity) * Sale Price (in paise)
                              case {per_month_sale_amount, sale_amount} do
                                {nil, _} -> "-"
                                {_, nil} -> "-"
                                {per_month, sale} when is_integer(per_month) and is_integer(sale) ->
                                  net_income_amount = per_month * sale
                                  net_income_money = %Money{amount: net_income_amount, currency: :INR}
                                  format_money.(net_income_money)
                                _ -> "-"
                              end
                            end
                          },
                          %{
                            label: "Purchase Price[Price per unit]",
                            render: fn record ->
                              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
                              value = Map.get(udfd, "Purchase Price*") ||
                                      Map.get(udfd, "Purchase Price[Price per unit]") ||
                                      Map.get(record, :value_2) ||
                                      Map.get(record, "Purchase Price[Price per unit]")
                              format_money.(value)
                            end
                          },
                          %{
                            label: "Gross Profit",
                            render: fn record ->
                              # Get UDF fields from udfd map
                              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

                              # Try to get from UDF first, then fallback to direct record fields
                              per_month_sale_value = Map.get(record, :value_1) ||
                                                    Map.get(record, "value_1") || 0

                              sale_price_value = Map.get(record, :field_2) ||
                                                 Map.get(record, "field_2") || 0

                              purchase_price_value = Map.get(udfd, "Purchase Price") ||
                                                     Map.get(udfd, "Purchase Price[Price per unit]") ||
                                                     Map.get(record, :value_2) ||
                                                     Map.get(record, "Purchase Price[Price per unit]")

                              # Extract amounts - handle Money structs, integers, or strings
                              # Per month Sale is a quantity (no conversion needed)
                              # Sale Price and Purchase Price are money values (convert rupees to paise if needed)
                              per_month_sale_amount = case per_month_sale_value do
                                %Money{} = money -> money.amount
                                %{amount: amount} -> amount
                                amount when is_integer(amount) -> amount  # Quantity, no conversion
                                amount when is_binary(amount) ->
                                  case Integer.parse(amount) do
                                    {int, _} -> int  # Quantity, no conversion
                                    :error -> nil
                                  end
                                _ -> nil
                              end

                              sale_amount = case sale_price_value do
                                %Money{} = money -> money.amount  # Already in paise
                                %{amount: amount} -> amount  # Already in paise
                                amount when is_integer(amount) -> amount * 100  # Convert rupees to paise
                                amount when is_binary(amount) ->
                                  case Integer.parse(amount) do
                                    {int, _} -> int * 100  # Convert rupees to paise
                                    :error -> nil
                                  end
                                _ -> nil
                              end

                              purchase_amount = case purchase_price_value do
                                %Money{} = money -> money.amount  # Already in paise
                                %{amount: amount} -> amount  # Already in paise
                                amount when is_integer(amount) -> amount * 100  # Convert rupees to paise
                                amount when is_binary(amount) ->
                                  case Integer.parse(amount) do
                                    {int, _} -> int * 100  # Convert rupees to paise
                                    :error -> nil
                                  end
                                _ -> nil
                              end

            # Calculate Gross Profit = (Sale Price - Purchase Price) * Per month Sale (quantity)
                              # gross_profit = (sale_price - purchase_price) * per_month_sale
                              case {per_month_sale_amount, sale_amount, purchase_amount} do
                                {nil, _, _} -> "-"
                                {_, nil, _} -> "-"
                                {_, _, nil} -> "-"
                                {per_month, sale, purchase} when is_integer(per_month) and is_integer(sale) and is_integer(purchase) ->
                                  gross_profit_amount = (sale - purchase) * per_month  # (price_in_paise - price_in_paise) * quantity = total_in_paise
                                  gross_profit_money = %Money{amount: max(0, gross_profit_amount), currency: :INR}
                                  format_money.(gross_profit_money)
                                _ -> "-"
                              end
                            end
                          },
                          Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_income_sources")
                        ],
                        form: %{
                          action_form: [
                        target_module: DashWeb.SoleProprietorship.SoleProprietorshipIncomeSourcesLive.FormComponent,
                        inner_id: "income-sources-" <> to_string(itr_id),
                        layout_key: "sole_proprietorship_income_sources",
                            module_assigns: %{
                              sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                              sole_proprietorship_financial_info_id: financial_info_id,
                              sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                              sole_proprietorship_itr_and_financial_year: financial_year
                            }
                          ],
                          on_new: fn _ctx ->
                            %{
                              action: :new,
                              module_assigns: %{
                                sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                                sole_proprietorship_financial_info_id: financial_info_id,
                                sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                                sole_proprietorship_itr_and_financial_year: financial_year
                              }
                            }
                          end,
                          on_edit: fn record, _ctx ->
                            %{
                              action: :edit,
                              module_assigns: %{
                                sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                            sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                                sole_proprietorship_financial_info_id: financial_info_id,
                                sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                                sole_proprietorship_itr_and_financial_year: financial_year,
                            sole_proprietorship_income_sources: record
                              }
                            }
                          end
                        }
                      }
                    ]
                  ]
                ]

          [
            "income-sources-" <> to_string(itr_id),
            ["text", if(label == "", do: "Income Sources", else: label)],
            content
              ]
            end)
        end)
      |> case do
        [] ->
          [[
            "no-income-sources",
            ["text", "No Income Sources data"],
            ["text", "Add ITR and financial information before recording income sources details."]
          ]]

        data ->
          data
      end

    [["sole-prop-income-sources", ["text", "Income Sources"], ["tabs", tabs]]]
  end
end

sole_prop_income_sources_encoded = sole_prop_income_sources_ast |> Macro.to_string() |> Base.encode64()

sole_proprietorship_salary_ast = quote do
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

        salary_records =
          case financial_info do
            nil -> []
            info ->
              case Map.get(info, :sole_proprietorship_salary) do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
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

        format_date = fn value ->
          case value do
            %Date{} = date -> Date.to_string(date)
            %NaiveDateTime{} = nd -> Date.to_string(NaiveDateTime.to_date(nd))
            value when is_binary(value) -> value
            _ -> "-"
          end
        end

        format_bool = fn value ->
          case value do
            true -> "Yes"
            false -> "No"
            nil -> "-"
            other -> to_string(other)
          end
          end

        cond do
          is_nil(financial_info_id) ->
            [
              "salary-" <> to_string(tab_id),
              ["text", sp.name || "Sole Proprietor"],
                [
                  "multi",
                  [
                    [
                      "text",
                    "Set up financial information before adding salary records.",
                      [class: "text-xs text-gray-500"]
                  ]
                ]
              ]
            ]

          true ->
            table_form =
                    [
                      "table_form",
                      %{
                  title: "Salary Information",
                  records: salary_records,
                  row_id: &(&1 && (&1.id || Map.get(&1, "id")) || to_string(System.unique_integer([:positive]))),
                        columns: [

                          %{
                      label: "Net Salary",
                            render: fn record ->
                        format_money.(Map.get(record, :net_salary) || Map.get(record, "net_salary"))
                            end
                          },
                          %{
                      label: "Income Document",
                            render: fn record ->
                        Map.get(record, :income_document) || Map.get(record, "income_document") || "-"
                            end
                          },
                          %{
                      label: "Credited to Bank",
                            render: fn record ->
                        format_bool.(Map.get(record, :credited_to_bank) || Map.get(record, "credited_to_bank"))
                            end
                          },
                          %{
                      label: "Salary Credit Date",
                            render: fn record ->
                        format_date.(Map.get(record, :salary_credit_date) || Map.get(record, "salary_credit_date"))
                            end
                          },
                          %{
                      label: "Attachments",
                            render: fn record ->
                        attachments = Map.get(record, :attachments) || Map.get(record, "attachments")
                        cond do
                          is_map(attachments) -> if(map_size(attachments) > 0, do: "✓", else: "✗")
                          is_list(attachments) -> if(length(attachments) > 0, do: "✓", else: "✗")
                          attachments in [nil, "", %{}] -> "✗"
                          true -> "✓"
                        end
                            end
                        },
                        Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_salary")
                        ],
                        form: %{
                          action_form: [
                      target_module: DashWeb.SoleProprietorship.SoleProprietorshipSalaryLive.FormComponent,
                      inner_id: "salary-" <> tab_id,
                      layout_key: "sole_proprietorship_salary",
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
                          sole_proprietorship_salary: record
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
                  ["text", "Capture salary details including gross, variable, and net salary along with supporting documents.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]

            [
              "salary-" <> tab_id,
              ["text", sp.name || "Sole Proprietor"],
              section
            ]
          end
        end)
      |> case do
        [] ->
          [[
            "no-salary",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding salary information."]
          ]]

        data ->
          data
      end

    [["sole-prop-salary", ["text", "Salary Information"], ["tabs", tabs]]]
  end
end

sole_proprietorship_salary_encoded = sole_proprietorship_salary_ast |> Macro.to_string() |> Base.encode64()


loan_application_fee_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    loan_application_fees =
      application
      |> then(fn app ->
        Map.get(app, :loan_application_fee) ||
          Map.get(app, "loan_application_fee") ||
          []
      end)
      |> case do
        list when is_list(list) -> list
        nil -> []
        %{} = record -> [record]
        _ -> []
      end

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_float = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        float when is_float(float) -> :erlang.float_to_binary(float, decimals: 2)
        integer when is_integer(integer) -> to_string(integer)
        other -> to_string(other)
      end
    end

    table_form =
      [
        "table_form",
        %{
          title: "Loan Application Fees",
          records: loan_application_fees,
          row_id: fn record ->
            case Map.get(record, :id) do
              nil ->
                case Map.get(record, "id") do
                  nil -> to_string(System.unique_integer([:positive]))
                  id -> to_string(id)
                end
              id -> to_string(id)
            end
          end,
          columns: [
            %{
              label: "Fee Type",
              render: fn record ->
                format_text.(Map.get(record, :fee_type) || Map.get(record, "fee_type"))
              end
            },
            %{
              label: "Fee Amount",
              render: fn record ->
                format_money.(Map.get(record, :fee_amount) || Map.get(record, "fee_amount"))
              end
            },
            %{
              label: "Fee Waiver",
              render: fn record ->
                format_money.(Map.get(record, :fee_waiver) || Map.get(record, "fee_waiver"))
              end
            },
            %{
              label: "Net Fees",
              render: fn record ->
                format_money.(Map.get(record, :net_fees) || Map.get(record, "net_fees"))
              end
            },
            %{
              label: "Fee %",
              render: fn record ->
                format_float.(Map.get(record, :fee_loan_percentage) || Map.get(record, "fee_loan_percentage"))
              end
            },
            %{
              label: "Payment Method",
              render: fn record ->
                format_text.(Map.get(record, :payment_method) || Map.get(record, "payment_method"))
              end
            },
            %{
              label: "Transaction Ref No",
              render: fn record ->
                format_text.(Map.get(record, :transaction_ref_no) || Map.get(record, "transaction_ref_no"))
              end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("loan_application_fee")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.LoanApplicationFeeLive.FormComponent,
              inner_id: "loan-application-fee-" <> to_string(application.id || :new),
              layout_key: "loan_application_fee",
              module_assigns: %{
                application_id: application.id || Map.get(application, "id")
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id")
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  loan_application_fee: record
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
          ["text", "Record and manage loan application fees including fee type, amount, waivers, and payment details.", [class: "text-xs text-gray-500 pb-2"]],
          table_form
        ]
      ]

    [
      [
        "loan-application-fee",
        ["text", "Loan Application Fees"],
        section
      ]
    ]
  end
end

loan_application_fee_encoded = loan_application_fee_ast |> Macro.to_string() |> Base.encode64()


document_checklist_summary_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sole_props = Map.get(application, :sole_proprietorships) || Map.get(application, "sole_proprietorships") || []
    property_info =
      case Map.get(application, :property_info) || Map.get(application, "property_info") || [] do
        [first | _] -> first
        _ -> %{}
      end

    has_doc? = fn entries, type ->
      Enum.any?(entries, fn rec ->
        t = Map.get(rec, :document_type) || Map.get(rec, "document_type")
        a = Map.get(rec, :attachments) || Map.get(rec, "attachments") || %{}
        to_string(t) == type and map_size(a) > 0
      end)
    end

    any_kyc? = fn type ->
      Enum.any?(sole_props, fn sp ->
        entries = Map.get(sp, :sole_proprietorship_kyc_info) || Map.get(sp, "sole_proprietorship_kyc_info") || []
        has_doc?.(entries, type)
      end)
    end

    app_attachments = Map.get(property_info, :attachments) || Map.get(property_info, "attachments") || %{}
    status_mark = fn present? -> if present?, do: "✅", else: "❌" end

    rows = [
      ["PAN", any_kyc?.("PAN")],
      ["Aadhar", any_kyc?.("Aadhar")],
      ["Udyam", any_kyc?.("Udyam")],
      ["GST Certificate", any_kyc?.("GST Certificate")],
      ["Alternate Business Proof", any_kyc?.("Alternate Business Proof")],
      ["CPV", any_kyc?.("CPV")],
      ["Ownership Proof", any_kyc?.("Ownership Proof") or (map_size(Map.get(app_attachments, "Ownership Proof", %{})) > 0)],
      ["Property Docs", map_size(Map.get(app_attachments, "Property Docs", %{})) > 0],
      ["Residence Photos", map_size(Map.get(app_attachments, "Residence Photos", %{})) > 0],
      ["Business Photos", map_size(Map.get(app_attachments, "Business Photos", %{})) > 0]
    ]

    table_rows =
      Enum.map(rows, fn [label, present?] ->
        [
          ["text", label],
          ["text", status_mark.(present?)]
        ]
      end)

    [
      [
        "document-checklist-summary",
        ["text", "Document Checklist Summary"],
        [
          "multi",
          [
            [
              "table",
              [
                "Summary",
                [[["text", "Document"], ["text", "Status"]] | table_rows]
              ],
              [class: "rounded-lg border border-gray-200 bg-white w-full max-w-md"]
            ]
          ]
        ]
      ]
    ]
  end
end

document_checklist_summary_encoded = document_checklist_summary_ast |> Macro.to_string() |> Base.encode64()

property_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    # Build 3C.0 section-level CAM validation. Read the latest application so
    # the AST sees validation metadata written by the CAM workflow.
    validation_application =
      try do
        app_id = Map.get(application, :id) || Map.get(application, "id")
        if app_id, do: Dash.Applications.get_application!(app_id), else: application
      rescue
        _ -> application
      end

    validation_udfd =
      Map.get(validation_application, :udfd) ||
        Map.get(validation_application, "udfd") ||
        %{}

    raw_cam_validation = Map.get(validation_udfd, "__cam_validation_summary_v1")

    cam_validation_summary =
      cond do
        is_map(raw_cam_validation) -> raw_cam_validation
        is_binary(raw_cam_validation) and String.trim(raw_cam_validation) != "" ->
          case Jason.decode(raw_cam_validation) do
            {:ok, decoded} when is_map(decoded) -> decoded
            _ -> %{}
          end
        true -> %{}
      end

    cam_validation_issues =
      case Map.get(cam_validation_summary, "issues") do
        issues when is_list(issues) -> Enum.filter(issues, &is_map/1)
        _ -> []
      end

    display_cam_value = fn
      nil -> "—"
      "" -> "—"
      value when is_binary(value) -> String.trim(value)
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_integer(value) or is_float(value) -> to_string(value)
      value -> inspect(value)
    end

    property_validation_rows =
      cam_validation_issues
      |> Enum.filter(fn issue ->
        Map.get(issue, "scope") != "application" and
          Map.get(issue, "section") == "property_info"
      end)
      |> Enum.map(fn issue ->
        [
          ["text", Map.get(issue, "field_label") || Map.get(issue, "field") || "CAM field"],
          ["text", display_cam_value.(Map.get(issue, "source_value"))],
          ["text", "Review Required", [class: "text-xs font-semibold text-amber-700"]],
          ["text", Map.get(issue, "message") || "Review the extracted value against the original CAM and update the field if required."]
        ]
      end)

    property_validation_summary =
      if property_validation_rows == [] do
        []
      else
        [
          ["text", "CAM Validation", [class: "text-sm font-semibold text-amber-700 pb-2"]],
          [
            "table",
            [
              "Review Required",
              [
                [
                  ["text", "Field"],
                  ["text", "CAM Value"],
                  ["text", "Status"],
                  ["text", "Checker Action"]
                ]
                | property_validation_rows
              ]
            ],
            [class: "rounded-lg border border-amber-200 bg-amber-50 w-full"]
          ]
        ]
      end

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
              label: "Construction Progress",
              render: fn rec -> format_text.(Map.get(rec, :construction_progress) || Map.get(rec, "construction_progress")) end
            },
            %{
              label: "Agreement Value",
              render: fn rec -> format_money.(Map.get(rec, :agreement_value) || Map.get(rec, "agreement_value")) end
            },
            %{
              label: "Final Collateral Value",
              render: fn rec -> format_money.(Map.get(rec, :final_collateral_value) || Map.get(rec, "final_collateral_value")) end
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
                application_id: application.id || Map.get(application, "id")
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id")
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  property_info: rec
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
          ["text", "Upload legal and technical report and fill all property details on DASH, this will be reflecting in property section on dash.", [class: "text-xs text-gray-500 pb-2"]]
        ] ++ property_validation_summary ++ [property_info_table]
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

property_info_encoded = property_info_ast |> Macro.to_string() |> Base.encode64()

borrower_property_share_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    property_info =
      case Map.get(application, :property_info) || Map.get(application, "property_info") || [] do
        [first | _] -> first
        _ -> %{}
      end

    shares =
      Map.get(property_info, :borrower_property_shares) ||
        Map.get(property_info, "borrower_property_shares") ||
        []

    property_info_id = Map.get(property_info, :id) || Map.get(property_info, "id")

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_percent = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        percent when is_float(percent) -> :erlang.float_to_binary(percent, [decimals: 2]) <> "%"
        percent when is_integer(percent) -> to_string(percent) <> "%"
        other -> to_string(other)
      end
    end

    layout = DashWeb.BorrowerPropertyShareLive.Utils.default_layout()

    borrower_property_share_table =
      [
        "table_form",
        %{
          title: "Borrower Property Share",
          records: shares,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Borrower Name",
              render: fn rec -> format_text.(Map.get(rec, :name) || Map.get(rec, "name")) end
            },
            %{
              label: "Property Share (%)",
              render: fn rec -> format_percent.(Map.get(rec, :ownership_share) || Map.get(rec, "ownership_share")) end
            },
            %{
              label: "Property Description",
              render: fn rec ->
                udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                description = Map.get(udfd, "Property Description") || Map.get(udfd, :property_description)
                format_text.(description)
              end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("borrower_property_shares")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.BorrowerPropertyShareLive.FormComponent,
              inner_id: "borrower-property-share-" <> to_string(application.id || :new) <> "-" <> to_string(property_info_id || :new),
              layout_key: "borrower_property_shares",
              layout: layout,
              module_assigns: %{
                application_id: application.id || Map.get(application, "id"),
                property_info_id: property_info_id
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  property_info_id: property_info_id
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  property_info_id: property_info_id,
                  borrower_property_share: rec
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
          ["text", "Enter borrower property share details for each borrower associated with the property.", [class: "text-xs text-gray-500 pb-2"]],
          borrower_property_share_table
        ]
      ]

    [["borrower-property-share", ["text", "Borrower Property share"], section]]
  end
end

borrower_property_share_encoded =
  borrower_property_share_ast |> Macro.to_string() |> Base.encode64()

sanction_details_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    # Build 3C.0 section-level CAM validation. Read the latest application so
    # the AST sees validation metadata written by the CAM workflow.
    validation_application =
      try do
        app_id = Map.get(application, :id) || Map.get(application, "id")
        if app_id, do: Dash.Applications.get_application!(app_id), else: application
      rescue
        _ -> application
      end

    validation_udfd =
      Map.get(validation_application, :udfd) ||
        Map.get(validation_application, "udfd") ||
        %{}

    raw_cam_validation = Map.get(validation_udfd, "__cam_validation_summary_v1")

    cam_validation_summary =
      cond do
        is_map(raw_cam_validation) -> raw_cam_validation
        is_binary(raw_cam_validation) and String.trim(raw_cam_validation) != "" ->
          case Jason.decode(raw_cam_validation) do
            {:ok, decoded} when is_map(decoded) -> decoded
            _ -> %{}
          end
        true -> %{}
      end

    cam_validation_issues =
      case Map.get(cam_validation_summary, "issues") do
        issues when is_list(issues) -> Enum.filter(issues, &is_map/1)
        _ -> []
      end

    display_cam_value = fn
      nil -> "—"
      "" -> "—"
      value when is_binary(value) -> String.trim(value)
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_integer(value) or is_float(value) -> to_string(value)
      value -> inspect(value)
    end

    sanction_validation_rows =
      cam_validation_issues
      |> Enum.filter(fn issue ->
        Map.get(issue, "scope") != "application" and
          Map.get(issue, "section") == "sanction_details"
      end)
      |> Enum.map(fn issue ->
        [
          ["text", Map.get(issue, "field_label") || Map.get(issue, "field") || "CAM field"],
          ["text", display_cam_value.(Map.get(issue, "source_value"))],
          ["text", "Review Required", [class: "text-xs font-semibold text-amber-700"]],
          ["text", Map.get(issue, "message") || "Review the extracted value against the original CAM and update the field if required."]
        ]
      end)

    sanction_validation_summary =
      if sanction_validation_rows == [] do
        []
      else
        [
          ["text", "CAM Validation", [class: "text-sm font-semibold text-amber-700 pb-2"]],
          [
            "table",
            [
              "Review Required",
              [
                [
                  ["text", "Field"],
                  ["text", "CAM Value"],
                  ["text", "Status"],
                  ["text", "Checker Action"]
                ]
                | sanction_validation_rows
              ]
            ],
            [class: "rounded-lg border border-amber-200 bg-amber-50 w-full"]
          ]
        ]
      end

    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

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

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_percent = fn value ->
      cond do
        is_float(value) -> :erlang.float_to_binary(value, [decimals: 2]) <> "%"
        is_integer(value) -> to_string(value) <> "%"
        value in [nil, "", :undefined] -> "-"
        true -> to_string(value)
      end
    end

    format_bool = fn value ->
      case value do
        true -> "Yes"
        false -> "No"
        nil -> "-"
        other -> to_string(other)
      end
    end

    # Main Sanction Details Table
    sanction_details_records =
      case sanction_details do
        nil -> []
        record -> [record]
      end

    sanction_details_layout =
      DashWeb.SanctionDetailsLive.Utils.default_layout()
      |> Enum.filter(fn [x | _] ->
        x not in [
          "Loan Details, Tenure & ROI Verified[Lender CAD team to tick this checkbox after verifying loan details.]"
        ]
      end)
      |> LayoutUtils.attachments_at_bottom()
    sanction_details_table =
      [
        "table_form",
        %{
          title: "Sanction Details",
          records: sanction_details_records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Loan Amount",
              render: fn rec -> format_money.(Map.get(rec, :loan_amount) || Map.get(rec, "loan_amount")) end
            },
            %{
              label: "Loan Type",
              render: fn rec -> format_text.(Map.get(rec, :loan_type) || Map.get(rec, "loan_type")) end
            },
            %{
              label: "Secured",
              render: fn rec -> format_bool.(Map.get(rec, :secured) || Map.get(rec, "secured")) end
            },
            %{
              label: "Tenure",
              render: fn rec ->
                tenure_value = Map.get(rec, :tenure) || Map.get(rec, "tenure")
                tenure_type = Map.get(rec, :tenure_type) || Map.get(rec, "tenure_type")

                case tenure_value do
                  nil -> "-"
                  t ->
                    [to_string(t), tenure_type] |> Enum.reject(&is_nil/1) |> Enum.join(" ") |> String.trim()
                end
              end
            },
            %{
              label: "ROI",
              render: fn rec -> format_percent.(Map.get(rec, :rate_of_interest) || Map.get(rec, "rate_of_interest")) end
            },
            %{
              label: "APR",
              render: fn rec -> format_percent.(Map.get(rec, :annualized_percentage_rate) || Map.get(rec, "annualized_percentage_rate")) end
            },
            %{
              label: "Installment",
              render: fn rec -> format_money.(Map.get(rec, :installment) || Map.get(rec, "installment")) end
            },
            %{
              label: "Approved By",
              render: fn rec -> format_text.(Map.get(rec, :approved_by) || Map.get(rec, "approved_by")) end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sanction_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SanctionDetailsLive.FormComponent,
              inner_id: "sanction-details-" <> to_string(application.id || :new),
              layout_key: "sanction_details",
              layout: sanction_details_layout,
              module_assigns: %{
                application_id: application.id || Map.get(application, "id")
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id")
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  sanction_details: rec
                }
              }
            end
          }
        }
      ]

    # Sanction Checklist (NDC-style) using attachments + sanction UDF statuses
    sa_udf =
      case sanction_details do
        nil -> %{}
        rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
      end

    attachments = Map.get(sanction_details || %{}, :attachments) || Map.get(sanction_details || %{}, "attachments") || %{}
    # Flatten attachment names to compare against expected document keywords (case-insensitive)
    attachment_names =
      case attachments do
        at when is_map(at) ->
          Enum.reduce(at, [], fn {_k, v}, acc ->
            cond do
              is_map(v) and Map.has_key?(v, "client_name") ->
                [String.downcase(Map.get(v, "client_name") || "") | acc]
              is_map(v) and Map.has_key?(v, :client_name) ->
                [String.downcase(Map.get(v, :client_name) || "") | acc]
              is_map(v) and Map.has_key?(v, "application_attachment") ->
                nested = get_in(v, ["application_attachment", "attachment"]) || %{}
                nested_names =
                  nested
                  |> Map.values()
                  |> Enum.map(fn att -> String.downcase(Map.get(att, "client_name") || Map.get(att, :client_name) || "") end)
                nested_names ++ acc
              is_map(v) and Map.has_key?(v, :attachment) ->
                nested = Map.get(v, :attachment) || %{}
                nested_names =
                  nested
                  |> Map.values()
                  |> Enum.map(fn att -> String.downcase(Map.get(att, "client_name") || Map.get(att, :client_name) || "") end)
                nested_names ++ acc
              true ->
                acc
            end
          end)
        _ -> []
      end

    has_attachment_for = fn keywords ->
      kw = Enum.map(keywords, &String.downcase/1)
      Enum.any?(attachment_names, fn name ->
        Enum.any?(kw, fn k -> String.contains?(name, k) end)
      end)
    end

    expect_eq = fn key, expected ->
      (sa_udf |> Map.get(key)) == expected
    end

    checklist_defs = [
      {"KFS (Key Fact Statement)", "KFS Status", "KFS generated and verified with repayment schedule appended.", ["kfs"]},
      {"Sanction Letter", "Sanction Letter Status", "Loan sanction terms finalized and approved.", ["sanction"]},
      {"Demand Promissory Note", "DPN Status", "Demand Promissory Note signed and verified.", ["dpn", "promissory"]},
      {"D.P. Note Delivery cum Waiver Letter", "DPN Waiver Letter Status", "Waiver letter verified and signed by the borrower.", ["waiver", "dpn"]},
      {"Stamp Papers for TLA", "TLA Stamp Paper Status", "Stamp papers for TLA verified and reconciled.", ["tla", "stamp"]},
      {"Term Loan Agreement (TLA)", "TLA Status", "Term Loan Agreement signed and verified.", ["tla", "term", "loan", "agreement"]},
      {"Stamp Papers for PG", "PG Stamp Paper Status", "Stamp papers for PG verified and reconciled.", ["pg", "stamp"]},
      {"Deed of Guarantee (PG)", "PG Deed Status", "Deed of Guarantee signed and verified.", ["deed", "guarantee", "pg"]},
      {"General Declaration & Undertaking", "Declaration Status", "Declaration and undertaking signed and verified.", ["declaration"]},
      {"NACH Mandate Letter", "NACH Mandate Status", "NACH mandate completed and utility code registered.", ["nach"]},
      {"Welcome Letter", "Welcome Letter Status", "Welcome letter prepared and shared with borrower.", ["welcome"]},
      {"Fair Practices Code", "Fair Practices Code Status", "Borrower acknowledgment of fair practices verified.", ["fair", "practices", "fpc"]},
      {"Indemnity Letter for Communication", "Indemnity Letter Status", "Indemnity letter for communication signed and verified.", ["indemnity"]},
      {"Self-Declaration Form", "Self-Declaration Status", "Borrower self-declaration form signed and verified.", ["self", "declaration"]},
      {"Report Authorization Form", "Report Authorization Status", "Report authorization signed and verified.", ["report", "authorization"]},
      {"Disbursement Request Letter", "Disbursement Request Status", "Disbursement request received and verified.", ["disbursement", "request"]},
      {"Letter from the Borrower", "Borrower Letter Status", "Borrower's acknowledgment letter verified.", ["borrower", "letter"]},
      {"Self Declared Net Worth Certificate", "Net Worth Certificate Status", "Net worth certificate verified and uploaded.", ["net", "worth"]},
      {"Insurance Policy Document", "Insurance Policy Status", "Insurance policy details shared.", ["insurance", "policy"]},
      {"Customer Consent Documentation", "Consent Documentation Status", "Customer consent document verified and uploaded.", ["consent", "documentation"]},
      {"Disbursement Note", "Disbursement Note Status", "Disbursement note verified and ready for release.", ["disbursement", "note"]}
    ]

    # NDC-style 8-column checklist table
    sanction_details_id =
      case sanction_details do
        nil -> nil
        %{} = rec -> Map.get(rec, :id) || Map.get(rec, "id")
      end

    files_cell =
      if attachments not in [nil, %{}] do
        "Refer Sanction Letter Attachment"
      else
        "NA"
      end

    badge = fn ok? -> if ok?, do: ["badge-info", "Available"], else: ["badge-error", "Not Available"] end

    sa_list = []

    # KFS
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("KFS Status", "KFS generated and verified with repayment schedule appended.") do
        sa_list ++ [["Loan Agreements", "KFS (Key Fact Statement)", "All Borrowers", badge.(true), "Non-Critical", "KFS Verified", files_cell, "KFS generated and verified with repayment schedule appended."]]
      else
        sa_list ++ [["Loan Agreements", "KFS (Key Fact Statement)", "All Borrowers", badge.(false), "Non-Critical", "Not Verified", "NA", "KFS not uploaded, preparation required."]]
      end

    # Sanction Letter
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Sanction Letter Status", "Loan sanction terms finalized and approved.") do
        sa_list ++ [["Loan Agreements", "Sanction Letter", "All Borrowers/Guarantor", badge.(true), "Critical", "Verified", files_cell, "Loan sanction terms finalized and approved."]]
      else
        sa_list ++ [["Loan Agreements", "Sanction Letter", "All Borrowers/Guarantor", badge.(false), "Non Critical", "E-signature required", "NA", "Sanction letter not available."]]
      end

    # DPN
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("DPN Status", "Demand Promissory Note signed and verified.") do
        sa_list ++ [["Loan Agreements", "Demand Promissory Note", "Borrower", badge.(true), "Critical", "DPN Verified", "Refer Agreement", "Demand Promissory Note signed and verified."]]
      else
        sa_list ++ [["Loan Agreements", "Demand Promissory Note", "Borrower", badge.(false), "Critical", "Not Verified", "NA", "Demand Promissory Note not uploaded, execution required."]]
      end

    # DPN Waiver Letter
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("DPN Waiver Letter Status", "Waiver letter verified and signed by the borrower.") do
        sa_list ++ [["Loan Agreements", "D.P. Note Delivery cum Waiver Letter", "Borrower", badge.(true), "Critical", "DP Note Verified", "Refer Agreement", "Waiver letter verified and signed by the borrower."]]
      else
        sa_list ++ [["Loan Agreements", "D.P. Note Delivery cum Waiver Letter", "Borrower", badge.(false), "Critical", "Not Verified", "NA", "Waiver letter not uploaded, signing required."]]
      end

    # Stamp papers TLA
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("TLA Stamp Paper Status", "Stamp papers for TLA verified and reconciled.") do
        sa_list ++ [["Loan Agreements", "Stamp Papers for TLA", "All Borrowers", badge.(true), "Non-Critical", "TLA Verified", files_cell, "Stamp papers for TLA verified and reconciled."]]
      else
        sa_list ++ [["Loan Agreements", "Stamp Papers for TLA", "All Borrowers", badge.(false), "Non-Critical", "Not Verified", "NA", "Stamp papers for TLA not shared, allocation required."]]
      end

    # TLA
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("TLA Status", "Term Loan Agreement signed and verified.") do
        sa_list ++ [["Loan Agreements", "Term Loan Agreement (TLA)", "Borrower", badge.(true), "Critical", "TLA Verified", "Refer Agreement", "Term Loan Agreement signed and verified."]]
      else
        sa_list ++ [["Loan Agreements", "Term Loan Agreement (TLA)", "Borrower", badge.(false), "Critical", "E-signature and stamp papers pending", "NA", "TLA not available, signing and upload required."]]
      end

    # PG Stamp Paper
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("PG Stamp Paper Status", "Stamp papers for PG verified and reconciled.") do
        sa_list ++ [["Loan Agreements", "Stamp Papers for PG", "Guarantor", badge.(true), "Critical", "PG Verified", "Refer Agreement", "Stamp papers for PG verified and reconciled."]]
      else
        sa_list ++ [["Loan Agreements", "Stamp Papers for PG", "Guarantor", badge.(false), "Critical", "Pending allocation and printing", "NA", "Stamp papers for PG not shared, allocation required."]]
      end

    # PG Deed
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("PG Deed Status", "Deed of Guarantee signed and verified.") do
        sa_list ++ [["Loan Agreements", "Deed of Guarantee (PG)", "Guarantor", badge.(true), "Critical", "PG Verified", "Refer Agreement", "Deed of Guarantee signed and verified."]]
      else
        sa_list ++ [["Loan Agreements", "Deed of Guarantee (PG)", "Guarantor", badge.(false), "Critical", "Pending allocation and printing", "NA", "Deed of Guarantee not available, signing required."]]
      end

    # Declaration
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Declaration Status", "Declaration and undertaking signed and verified.") do
        sa_list ++ [["Loan Agreements", "General Declaration & Undertaking", "Borrower", badge.(true), "Critical", "Declaration Verified", "Refer Agreement", "Declaration and undertaking signed and verified."]]
      else
        sa_list ++ [["Loan Agreements", "General Declaration & Undertaking", "Borrower", badge.(false), "Critical", "Pending E-signature", "NA", "Deed of Guarantee not available, signing required."]]
      end

    # NACH
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("NACH Mandate Status", "NACH mandate completed and utility code registered.") do
        sa_list ++ [["Post Sanction Documents", "NACH Mandate Letter", "Borrower", badge.(true), "Critical", "NACH Verified", "Refer Agreement", "NACH mandate completed and utility code registered."]]
      else
        sa_list ++ [["Post Sanction Documents", "NACH Mandate Letter", "Borrower", badge.(false), "Critical", "Utility code registration pending", "NA", "NACH mandate not available, registration required."]]
      end

    # Welcome Letter
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Welcome Letter Status", "Welcome letter prepared and shared with borrower.") do
        sa_list ++ [["Post Sanction Documents", "Welcome Letter", "Borrower", badge.(true), "Critical", "Welcome Letter Verified", "Refer Agreement", "Welcome letter prepared and shared with borrower."]]
      else
        sa_list ++ [["Post Sanction Documents", "Welcome Letter", "Borrower", badge.(false), "Critical", "Pending generation", "NA", "Welcome letter not available, generation required."]]
      end

    # Fair Practices Code
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Fair Practices Code Status", "Borrower acknowledgment of fair practices verified.") do
        sa_list ++ [["Post Sanction Documents", "Fair Practices Code", "Borrower", badge.(true), "Critical", "Fair Practices Code Verified", "Refer Agreement", "Borrower acknowledgment of fair practices verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Fair Practices Code", "Borrower", badge.(false), "Critical", "E-signature required", "NA", "Fair Practices Code acknowledgment missing, upload required."]]
      end

    # Indemnity Letter
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Indemnity Letter Status", "Indemnity letter for communication signed and verified.") do
        sa_list ++ [["Post Sanction Documents", "Indemnity Letter for Communication", "Borrower", badge.(true), "Critical", "Indemnity Letter for Communication Verified", "Refer Agreement", "Indemnity letter for communication signed and verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Indemnity Letter for Communication", "Borrower", badge.(false), "Critical", "Pending acknowledgment", "NA", "Indemnity letter not uploaded, signing required."]]
      end

    # Self-Declaration
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Self-Declaration Status", "Borrower self-declaration form signed and verified.") do
        sa_list ++ [["Post Sanction Documents", "Self-Declaration Form", "Borrower", badge.(true), "Critical", "Self Declaration Verified", "Refer Agreement", "Borrower self-declaration form signed and verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Self-Declaration Form", "Borrower", badge.(false), "Critical", "Pending E-signature", "NA", "Self-declaration form not available, upload required."]]
      end

    # Report Authorization
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Report Authorization Status", "Report authorization signed and verified.") do
        sa_list ++ [["Post Sanction Documents", "Report Authorization Form", "Borrower", badge.(true), "Critical", "Report Authorization Form Verified", "Refer Agreement", "Report authorization signed and verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Report Authorization Form", "Borrower", badge.(false), "Critical", "Pending E-signature", "NA", "Report authorization not available, upload required."]]
      end

    # Disbursement Request
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Disbursement Request Status", "Disbursement request received and verified.") do
        sa_list ++ [["Post Sanction Documents", "Disbursement Request Letter", "Borrower", badge.(true), "Critical", "Disbursement Request Letter Verified", "Refer Agreement", "Disbursement request received and verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Disbursement Request Letter", "Borrower", badge.(false), "Critical", "Pending updated repayment details", "NA", "Disbursement request not submitted, upload required."]]
      end

    # Letter from the Borrower
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Borrower Letter Status", "Borrower's acknowledgment letter verified.") do
        sa_list ++ [["Post Sanction Documents", "Letter from the Borrower", "Borrower", badge.(true), "Critical", "Letter from the Borrower Verified", "Refer Agreement", "Borrower's acknowledgment letter verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Letter from the Borrower", "Borrower", badge.(false), "Critical", "Acknowledgment of terms required", "NA", "Acknowledgment letter not available, upload required."]]
      end

    # Proprietorship Declaration
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Proprietorship Declaration Status", "Proprietorship declaration signed and verified.") do
        sa_list ++ [["Post Sanction Documents", "Self-Declaration for Proprietorship", "Borrower", badge.(true), "Critical", "Self-Declaration for Proprietorship Verified", "Refer Agreement", "Proprietorship declaration signed and verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Self-Declaration for Proprietorship", "Borrower", ["text", ""], "Critical", "Pending acknowledgment", "NA", "Proprietorship declaration not available, upload required."]]
      end

    # Net Worth Certificate
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Net Worth Certificate Status", "Net worth certificate verified and uploaded.") do
        sa_list ++ [["Post Sanction Documents", "Self Declared Net Worth Certificate", "All Borrowers/Guarantor", badge.(true), "Non Critical", "Verified", files_cell, "Verified"]]
      else
        sa_list ++ [["Post Sanction Documents", "Self Declared Net Worth Certificate", "All Borrowers/Guarantor", ["text", ""], "Non Critical", "Not Verified", "NA", "Not Verified"]]
      end

    # Insurance Policy
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Insurance Policy Status", "Insurance policy details shared.") do
        sa_list ++ [["Post Sanction Documents", "Insurance Policy Document", "Borrower", badge.(true), "Critical", "Insurance Policy Document Verified", "Refer Agreement", "Insurance policy details shared."]]
      else
        sa_list ++ [["Post Sanction Documents", "Insurance Policy Document", "Borrower", ["text", ""], "Critical", "Issuance or acknowledgment pending", "NA", "Insurance policy details not yet shared."]]
      end

    # Customer Consent
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Consent Documentation Status", "Customer consent document verified and uploaded.") do
        sa_list ++ [["Post Sanction Documents", "Customer Consent Documentation", "Borrower", badge.(true), "Critical", "Customer Consent Documentation Verified", "Refer Agreement", "Customer consent document verified and uploaded."]]
      else
        sa_list ++ [["Post Sanction Documents", "Customer Consent Documentation", "Borrower", ["text", ""], "Critical", "Customer consent document not received", "NA", "Customer consent document not available, upload required."]]
      end

    # Disbursement Note
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Disbursement Note Status", "Disbursement note verified and ready for release.") do
        sa_list ++ [["Post Sanction Documents", "Disbursement Note", "All Borrowers/Guarantors", badge.(true), "Critical", "Disbursement Note Verified", "Refer Agreement", "Disbursement note verified and ready for release."]]
      else
        sa_list ++ [["Post Sanction Documents", "Disbursement Note", "All Borrowers/Guarantors", badge.(false), "Critical", "Disbursement note not available", "NA", "Disbursement note not available, final check required."]]
      end

    checklist_title = ["Document Type", "Available/Not Available(NA)"]

    header_row = Enum.map(checklist_title, fn h -> ["text", h] end)
    rows =
      Enum.map(sa_list, fn [_g, d, _a, b | _rest] ->
        [
          ["text", d],
          b
        ]
      end)

    sanction_ndc_table =
      [
        "table",
        ["Sanction Details", [header_row | rows]],
        [class: "rounded-lg border border-gray-200 bg-white"]
      ]

    section =
      [
        "multi",
        [
          ["text", "Review and manage sanction details including loan terms, interest rates, and approval information.", [class: "text-xs text-gray-500 pb-2"]]
        ] ++ sanction_validation_summary ++ [sanction_details_table, sanction_ndc_table]
      ]

    [
      [
        "sanction-details",
        ["text", "Sanction Details"],
        section
      ]
    ]
  end
end

sanction_details_encoded = sanction_details_ast |> Macro.to_string() |> Base.encode64()

cad_sanction_details_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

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

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_percent = fn value ->
      cond do
        is_float(value) -> :erlang.float_to_binary(value, [decimals: 2]) <> "%"
        is_integer(value) -> to_string(value) <> "%"
        value in [nil, "", :undefined] -> "-"
        true -> to_string(value)
      end
    end

    format_bool = fn value ->
      case value do
        true -> "Yes"
        false -> "No"
        nil -> "-"
        other -> to_string(other)
      end
    end

    # Main Sanction Details Table
    sanction_details_records =
      case sanction_details do
        nil -> []
        record -> [record]
      end

    sanction_details_table =
      [
        "table_form",
        %{
          title: "Sanction Details",
          records: sanction_details_records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Loan Amount",
              render: fn rec -> format_money.(Map.get(rec, :loan_amount) || Map.get(rec, "loan_amount")) end
            },
            %{
              label: "Loan Type",
              render: fn rec -> format_text.(Map.get(rec, :loan_type) || Map.get(rec, "loan_type")) end
            },
            %{
              label: "Secured",
              render: fn rec -> format_bool.(Map.get(rec, :secured) || Map.get(rec, "secured")) end
            },
            %{
              label: "Tenure",
              render: fn rec ->
                tenure_value = Map.get(rec, :tenure) || Map.get(rec, "tenure")
                tenure_type = Map.get(rec, :tenure_type) || Map.get(rec, "tenure_type")

                case tenure_value do
                  nil -> "-"
                  t ->
                    [to_string(t), tenure_type] |> Enum.reject(&is_nil/1) |> Enum.join(" ") |> String.trim()
                end
              end
            },
            %{
              label: "ROI",
              render: fn rec -> format_percent.(Map.get(rec, :rate_of_interest) || Map.get(rec, "rate_of_interest")) end
            },
            %{
              label: "APR",
              render: fn rec -> format_percent.(Map.get(rec, :annualized_percentage_rate) || Map.get(rec, "annualized_percentage_rate")) end
            },
            %{
              label: "Installment",
              render: fn rec -> format_money.(Map.get(rec, :installment) || Map.get(rec, "installment")) end
            },
            %{
              label: "Approved By",
              render: fn rec -> format_text.(Map.get(rec, :approved_by) || Map.get(rec, "approved_by")) end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sanction_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SanctionDetailsLive.FormComponent,
              inner_id: "sanction-details-" <> to_string(application.id || :new),
              layout_key: "sanction_details",
              module_assigns: %{
                application_id: application.id || Map.get(application, "id")
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id")
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  sanction_details: rec
                }
              }
            end
          }
        }
      ]

    # Sanction Checklist (NDC-style) using attachments + sanction UDF statuses
    sa_udf =
      case sanction_details do
        nil -> %{}
        rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
      end

    attachments = Map.get(sanction_details || %{}, :attachments) || Map.get(sanction_details || %{}, "attachments") || %{}
    # Flatten attachment names to compare against expected document keywords (case-insensitive)
    attachment_names =
      case attachments do
        at when is_map(at) ->
          Enum.reduce(at, [], fn {_k, v}, acc ->
            cond do
              is_map(v) and Map.has_key?(v, "client_name") ->
                [String.downcase(Map.get(v, "client_name") || "") | acc]
              is_map(v) and Map.has_key?(v, :client_name) ->
                [String.downcase(Map.get(v, :client_name) || "") | acc]
              is_map(v) and Map.has_key?(v, "application_attachment") ->
                nested = get_in(v, ["application_attachment", "attachment"]) || %{}
                nested_names =
                  nested
                  |> Map.values()
                  |> Enum.map(fn att -> String.downcase(Map.get(att, "client_name") || Map.get(att, :client_name) || "") end)
                nested_names ++ acc
              is_map(v) and Map.has_key?(v, :attachment) ->
                nested = Map.get(v, :attachment) || %{}
                nested_names =
                  nested
                  |> Map.values()
                  |> Enum.map(fn att -> String.downcase(Map.get(att, "client_name") || Map.get(att, :client_name) || "") end)
                nested_names ++ acc
              true ->
                acc
            end
          end)
        _ -> []
      end

    has_attachment_for = fn keywords ->
      kw = Enum.map(keywords, &String.downcase/1)
      Enum.any?(attachment_names, fn name ->
        Enum.any?(kw, fn k -> String.contains?(name, k) end)
      end)
    end

    expect_eq = fn key, expected ->
      (sa_udf |> Map.get(key)) == expected
    end

    checklist_defs = [
      {"KFS (Key Fact Statement)", "KFS Status", "KFS generated and verified with repayment schedule appended.", ["kfs"]},
      {"Sanction Letter", "Sanction Letter Status", "Loan sanction terms finalized and approved.", ["sanction"]},
      {"Demand Promissory Note", "DPN Status", "Demand Promissory Note signed and verified.", ["dpn", "promissory"]},
      {"D.P. Note Delivery cum Waiver Letter", "DPN Waiver Letter Status", "Waiver letter verified and signed by the borrower.", ["waiver", "dpn"]},
      {"Stamp Papers for TLA", "TLA Stamp Paper Status", "Stamp papers for TLA verified and reconciled.", ["tla", "stamp"]},
      {"Term Loan Agreement (TLA)", "TLA Status", "Term Loan Agreement signed and verified.", ["tla", "term", "loan", "agreement"]},
      {"Stamp Papers for PG", "PG Stamp Paper Status", "Stamp papers for PG verified and reconciled.", ["pg", "stamp"]},
      {"Deed of Guarantee (PG)", "PG Deed Status", "Deed of Guarantee signed and verified.", ["deed", "guarantee", "pg"]},
      {"General Declaration & Undertaking", "Declaration Status", "Declaration and undertaking signed and verified.", ["declaration"]},
      {"NACH Mandate Letter", "NACH Mandate Status", "NACH mandate completed and utility code registered.", ["nach"]},
      {"Welcome Letter", "Welcome Letter Status", "Welcome letter prepared and shared with borrower.", ["welcome"]},
      {"Fair Practices Code", "Fair Practices Code Status", "Borrower acknowledgment of fair practices verified.", ["fair", "practices", "fpc"]},
      {"Indemnity Letter for Communication", "Indemnity Letter Status", "Indemnity letter for communication signed and verified.", ["indemnity"]},
      {"Self-Declaration Form", "Self-Declaration Status", "Borrower self-declaration form signed and verified.", ["self", "declaration"]},
      {"Report Authorization Form", "Report Authorization Status", "Report authorization signed and verified.", ["report", "authorization"]},
      {"Disbursement Request Letter", "Disbursement Request Status", "Disbursement request received and verified.", ["disbursement", "request"]},
      {"Letter from the Borrower", "Borrower Letter Status", "Borrower's acknowledgment letter verified.", ["borrower", "letter"]},
      {"Self Declared Net Worth Certificate", "Net Worth Certificate Status", "Net worth certificate verified and uploaded.", ["net", "worth"]},
      {"Insurance Policy Document", "Insurance Policy Status", "Insurance policy details shared.", ["insurance", "policy"]},
      {"Customer Consent Documentation", "Consent Documentation Status", "Customer consent document verified and uploaded.", ["consent", "documentation"]},
      {"Disbursement Note", "Disbursement Note Status", "Disbursement note verified and ready for release.", ["disbursement", "note"]}
    ]

    # NDC-style 8-column checklist table
    sanction_details_id =
      case sanction_details do
        nil -> nil
        %{} = rec -> Map.get(rec, :id) || Map.get(rec, "id")
      end

    files_cell =
      if attachments not in [nil, %{}] do
        "Refer Sanction Letter Attachment"
      else
        "NA"
      end

    badge = fn ok? -> if ok?, do: ["badge-info", "Available"], else: ["badge-error", "Not Available"] end

    sa_list = []

    # KFS
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("KFS Status", "KFS generated and verified with repayment schedule appended.") do
        sa_list ++ [["Loan Agreements", "KFS (Key Fact Statement)", "All Borrowers", badge.(true), "Non-Critical", "KFS Verified", files_cell, "KFS generated and verified with repayment schedule appended."]]
      else
        sa_list ++ [["Loan Agreements", "KFS (Key Fact Statement)", "All Borrowers", badge.(false), "Non-Critical", "Not Verified", "NA", "KFS not uploaded, preparation required."]]
      end

    # Sanction Letter
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Sanction Letter Status", "Loan sanction terms finalized and approved.") do
        sa_list ++ [["Loan Agreements", "Sanction Letter", "All Borrowers/Guarantor", badge.(true), "Critical", "Verified", files_cell, "Loan sanction terms finalized and approved."]]
      else
        sa_list ++ [["Loan Agreements", "Sanction Letter", "All Borrowers/Guarantor", badge.(false), "Non Critical", "E-signature required", "NA", "Sanction letter not available."]]
      end

    # DPN
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("DPN Status", "Demand Promissory Note signed and verified.") do
        sa_list ++ [["Loan Agreements", "Demand Promissory Note", "Borrower", badge.(true), "Critical", "DPN Verified", "Refer Agreement", "Demand Promissory Note signed and verified."]]
      else
        sa_list ++ [["Loan Agreements", "Demand Promissory Note", "Borrower", badge.(false), "Critical", "Not Verified", "NA", "Demand Promissory Note not uploaded, execution required."]]
      end

    # DPN Waiver Letter
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("DPN Waiver Letter Status", "Waiver letter verified and signed by the borrower.") do
        sa_list ++ [["Loan Agreements", "D.P. Note Delivery cum Waiver Letter", "Borrower", badge.(true), "Critical", "DP Note Verified", "Refer Agreement", "Waiver letter verified and signed by the borrower."]]
      else
        sa_list ++ [["Loan Agreements", "D.P. Note Delivery cum Waiver Letter", "Borrower", badge.(false), "Critical", "Not Verified", "NA", "Waiver letter not uploaded, signing required."]]
      end

    # Stamp papers TLA
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("TLA Stamp Paper Status", "Stamp papers for TLA verified and reconciled.") do
        sa_list ++ [["Loan Agreements", "Stamp Papers for TLA", "All Borrowers", badge.(true), "Non-Critical", "TLA Verified", files_cell, "Stamp papers for TLA verified and reconciled."]]
      else
        sa_list ++ [["Loan Agreements", "Stamp Papers for TLA", "All Borrowers", badge.(false), "Non-Critical", "Not Verified", "NA", "Stamp papers for TLA not shared, allocation required."]]
      end

    # TLA
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("TLA Status", "Term Loan Agreement signed and verified.") do
        sa_list ++ [["Loan Agreements", "Term Loan Agreement (TLA)", "Borrower", badge.(true), "Critical", "TLA Verified", "Refer Agreement", "Term Loan Agreement signed and verified."]]
      else
        sa_list ++ [["Loan Agreements", "Term Loan Agreement (TLA)", "Borrower", badge.(false), "Critical", "E-signature and stamp papers pending", "NA", "TLA not available, signing and upload required."]]
      end

    # PG Stamp Paper
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("PG Stamp Paper Status", "Stamp papers for PG verified and reconciled.") do
        sa_list ++ [["Loan Agreements", "Stamp Papers for PG", "Guarantor", badge.(true), "Critical", "PG Verified", "Refer Agreement", "Stamp papers for PG verified and reconciled."]]
      else
        sa_list ++ [["Loan Agreements", "Stamp Papers for PG", "Guarantor", badge.(false), "Critical", "Pending allocation and printing", "NA", "Stamp papers for PG not shared, allocation required."]]
      end

    # PG Deed
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("PG Deed Status", "Deed of Guarantee signed and verified.") do
        sa_list ++ [["Loan Agreements", "Deed of Guarantee (PG)", "Guarantor", badge.(true), "Critical", "PG Verified", "Refer Agreement", "Deed of Guarantee signed and verified."]]
      else
        sa_list ++ [["Loan Agreements", "Deed of Guarantee (PG)", "Guarantor", badge.(false), "Critical", "Pending allocation and printing", "NA", "Deed of Guarantee not available, signing required."]]
      end

    # Declaration
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Declaration Status", "Declaration and undertaking signed and verified.") do
        sa_list ++ [["Loan Agreements", "General Declaration & Undertaking", "Borrower", badge.(true), "Critical", "Declaration Verified", "Refer Agreement", "Declaration and undertaking signed and verified."]]
      else
        sa_list ++ [["Loan Agreements", "General Declaration & Undertaking", "Borrower", badge.(false), "Critical", "Pending E-signature", "NA", "Deed of Guarantee not available, signing required."]]
      end

    # NACH
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("NACH Mandate Status", "NACH mandate completed and utility code registered.") do
        sa_list ++ [["Post Sanction Documents", "NACH Mandate Letter", "Borrower", badge.(true), "Critical", "NACH Verified", "Refer Agreement", "NACH mandate completed and utility code registered."]]
      else
        sa_list ++ [["Post Sanction Documents", "NACH Mandate Letter", "Borrower", badge.(false), "Critical", "Utility code registration pending", "NA", "NACH mandate not available, registration required."]]
      end

    # Welcome Letter
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Welcome Letter Status", "Welcome letter prepared and shared with borrower.") do
        sa_list ++ [["Post Sanction Documents", "Welcome Letter", "Borrower", badge.(true), "Critical", "Welcome Letter Verified", "Refer Agreement", "Welcome letter prepared and shared with borrower."]]
      else
        sa_list ++ [["Post Sanction Documents", "Welcome Letter", "Borrower", badge.(false), "Critical", "Pending generation", "NA", "Welcome letter not available, generation required."]]
      end

    # Fair Practices Code
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Fair Practices Code Status", "Borrower acknowledgment of fair practices verified.") do
        sa_list ++ [["Post Sanction Documents", "Fair Practices Code", "Borrower", badge.(true), "Critical", "Fair Practices Code Verified", "Refer Agreement", "Borrower acknowledgment of fair practices verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Fair Practices Code", "Borrower", badge.(false), "Critical", "E-signature required", "NA", "Fair Practices Code acknowledgment missing, upload required."]]
      end

    # Indemnity Letter
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Indemnity Letter Status", "Indemnity letter for communication signed and verified.") do
        sa_list ++ [["Post Sanction Documents", "Indemnity Letter for Communication", "Borrower", badge.(true), "Critical", "Indemnity Letter for Communication Verified", "Refer Agreement", "Indemnity letter for communication signed and verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Indemnity Letter for Communication", "Borrower", badge.(false), "Critical", "Pending acknowledgment", "NA", "Indemnity letter not uploaded, signing required."]]
      end

    # Self-Declaration
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Self-Declaration Status", "Borrower self-declaration form signed and verified.") do
        sa_list ++ [["Post Sanction Documents", "Self-Declaration Form", "Borrower", badge.(true), "Critical", "Self Declaration Verified", "Refer Agreement", "Borrower self-declaration form signed and verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Self-Declaration Form", "Borrower", badge.(false), "Critical", "Pending E-signature", "NA", "Self-declaration form not available, upload required."]]
      end

    # Report Authorization
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Report Authorization Status", "Report authorization signed and verified.") do
        sa_list ++ [["Post Sanction Documents", "Report Authorization Form", "Borrower", badge.(true), "Critical", "Report Authorization Form Verified", "Refer Agreement", "Report authorization signed and verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Report Authorization Form", "Borrower", badge.(false), "Critical", "Pending E-signature", "NA", "Report authorization not available, upload required."]]
      end

    # Disbursement Request
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Disbursement Request Status", "Disbursement request received and verified.") do
        sa_list ++ [["Post Sanction Documents", "Disbursement Request Letter", "Borrower", badge.(true), "Critical", "Disbursement Request Letter Verified", "Refer Agreement", "Disbursement request received and verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Disbursement Request Letter", "Borrower", badge.(false), "Critical", "Pending updated repayment details", "NA", "Disbursement request not submitted, upload required."]]
      end

    # Letter from the Borrower
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Borrower Letter Status", "Borrower's acknowledgment letter verified.") do
        sa_list ++ [["Post Sanction Documents", "Letter from the Borrower", "Borrower", badge.(true), "Critical", "Letter from the Borrower Verified", "Refer Agreement", "Borrower's acknowledgment letter verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Letter from the Borrower", "Borrower", badge.(false), "Critical", "Acknowledgment of terms required", "NA", "Acknowledgment letter not available, upload required."]]
      end

    # Proprietorship Declaration
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Proprietorship Declaration Status", "Proprietorship declaration signed and verified.") do
        sa_list ++ [["Post Sanction Documents", "Self-Declaration for Proprietorship", "Borrower", badge.(true), "Critical", "Self-Declaration for Proprietorship Verified", "Refer Agreement", "Proprietorship declaration signed and verified."]]
      else
        sa_list ++ [["Post Sanction Documents", "Self-Declaration for Proprietorship", "Borrower", ["text", ""], "Critical", "Pending acknowledgment", "NA", "Proprietorship declaration not available, upload required."]]
      end

    # Net Worth Certificate
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Net Worth Certificate Status", "Net worth certificate verified and uploaded.") do
        sa_list ++ [["Post Sanction Documents", "Self Declared Net Worth Certificate", "All Borrowers/Guarantor", badge.(true), "Non Critical", "Verified", files_cell, "Verified"]]
      else
        sa_list ++ [["Post Sanction Documents", "Self Declared Net Worth Certificate", "All Borrowers/Guarantor", ["text", ""], "Non Critical", "Not Verified", "NA", "Not Verified"]]
      end

    # Insurance Policy
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Insurance Policy Status", "Insurance policy details shared.") do
        sa_list ++ [["Post Sanction Documents", "Insurance Policy Document", "Borrower", badge.(true), "Critical", "Insurance Policy Document Verified", "Refer Agreement", "Insurance policy details shared."]]
      else
        sa_list ++ [["Post Sanction Documents", "Insurance Policy Document", "Borrower", ["text", ""], "Critical", "Issuance or acknowledgment pending", "NA", "Insurance policy details not yet shared."]]
      end

    # Customer Consent
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Consent Documentation Status", "Customer consent document verified and uploaded.") do
        sa_list ++ [["Post Sanction Documents", "Customer Consent Documentation", "Borrower", badge.(true), "Critical", "Customer Consent Documentation Verified", "Refer Agreement", "Customer consent document verified and uploaded."]]
      else
        sa_list ++ [["Post Sanction Documents", "Customer Consent Documentation", "Borrower", ["text", ""], "Critical", "Customer consent document not received", "NA", "Customer consent document not available, upload required."]]
      end

    # Disbursement Note
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Disbursement Note Status", "Disbursement note verified and ready for release.") do
        sa_list ++ [["Post Sanction Documents", "Disbursement Note", "All Borrowers/Guarantors", badge.(true), "Critical", "Disbursement Note Verified", "Refer Agreement", "Disbursement note verified and ready for release."]]
      else
        sa_list ++ [["Post Sanction Documents", "Disbursement Note", "All Borrowers/Guarantors", badge.(false), "Critical", "Disbursement note not available", "NA", "Disbursement note not available, final check required."]]
      end

    checklist_title = ["Document Group", "Document Type", "Applicant Type", "Available/Not Available(NA)", "Criticality"]

    header_row = Enum.map(checklist_title, fn h -> ["text", h] end)
    rows =
      Enum.map(sa_list, fn [g, d, a, b, c | _rest] ->
        [
          ["text", g],
          ["text", d],
          ["text", a],
          b,
          ["text", c]
        ]
      end)

    sanction_ndc_table =
      [
        "table",
        ["Sanction Details", [header_row | rows]],
        [class: "rounded-lg border border-gray-200 bg-white"]
      ]

    section =
      [
        "multi",
        [
          ["text", "Review and manage sanction details including loan terms, interest rates, and approval information.", [class: "text-xs text-gray-500 pb-2"]],
          sanction_details_table,
          sanction_ndc_table
        ]
      ]

    [
      [
        "sanction-details",
        ["text", "Sanction Details"],
        section
      ]
    ]
  end
end

cad_sanction_details_encoded = cad_sanction_details_ast |> Macro.to_string() |> Base.encode64()

sanction_letter_fees_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

    sanction_details_id =
      case sanction_details do
        nil -> nil
        %{id: id} -> id
        %{"id" => id} -> id
        _ -> nil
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

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_float = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        float when is_float(float) -> :erlang.float_to_binary(float, decimals: 2)
        integer when is_integer(integer) -> to_string(integer)
        other -> to_string(other)
      end
    end

    # Sanction Letter Fees Table
    sanction_letter_fees =
      case sanction_details do
        nil -> []
        %{sanction_letter_fees: fees} when is_list(fees) -> fees
        %{"sanction_letter_fees" => fees} when is_list(fees) -> fees
        %{sanction_letter_fees: %{} = fee} -> [fee]
        %{"sanction_letter_fees" => %{} = fee} -> [fee]
        _ -> []
      end

    sanction_letter_fees_table =
      [
        "table_form",
        %{
          title: "Sanction Letter Fees",
          records: sanction_letter_fees,
          row_id: fn record ->
            case Map.get(record, :id) do
              nil ->
                case Map.get(record, "id") do
                  nil -> to_string(System.unique_integer([:positive]))
                  id -> to_string(id)
                end
              id -> to_string(id)
            end
          end,
          columns: [
            %{
              label: "Fee Type",
              render: fn record ->
                format_text.(Map.get(record, :fee_type) || Map.get(record, "fee_type"))
              end
            },
            %{
              label: "Fee Amount",
              render: fn record ->
                format_money.(Map.get(record, :fee_amount) || Map.get(record, "fee_amount"))
              end
            },
            %{
              label: "Fee Waiver",
              render: fn record ->
                format_money.(Map.get(record, :fee_waiver) || Map.get(record, "fee_waiver"))
              end
            },
            %{
              label: "Net Fees",
              render: fn record ->
                format_money.(Map.get(record, :net_fees) || Map.get(record, "net_fees"))
              end
            },
            %{
              label: "Fee %",
              render: fn record ->
                format_float.(Map.get(record, :fee_loan_percentage) || Map.get(record, "fee_loan_percentage"))
              end
            },
            %{
              label: "Payment Method",
              render: fn record ->
                format_text.(Map.get(record, :payment_method) || Map.get(record, "payment_method"))
              end
            },
            %{
              label: "Stage of Payment",
              render: fn record ->
                format_text.(Map.get(record, :stage_of_payment) || Map.get(record, "stage_of_payment"))
              end
            },
            %{
              label: "Transaction Ref No",
              render: fn record ->
                format_text.(Map.get(record, :transaction_ref_no) || Map.get(record, "transaction_ref_no"))
              end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sanction_letter_fee")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SanctionLetterFeeLive.FormComponent,
              inner_id: "sanction-letter-fees-" <> to_string(sanction_details_id || :new),
              layout_key: "sanction_letter_fees",
              module_assigns: %{
                application_id: application.id || Map.get(application, "id"),
                sanction_details_id: sanction_details_id
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  sanction_details_id: sanction_details_id
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  sanction_details_id: sanction_details_id,
                  sanction_letter_fee: record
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
          ["text", "Record fees associated with the sanction letter including CERSAI, bounce charges, and other fees.", [class: "text-xs text-gray-500 pb-2"]],
          sanction_letter_fees_table
        ]
      ]

    [
      [
        "sanction-letter-fees",
        ["text", "Sanction Letter Fees"],
        section
      ]
    ]
  end
end

sanction_letter_fees_encoded = sanction_letter_fees_ast |> Macro.to_string() |> Base.encode64()

insurance_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

    sanction_details_id =
      case sanction_details do
        nil -> nil
        %{id: id} -> id
        %{"id" => id} -> id
        _ -> nil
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

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_bool = fn value ->
      case value do
        true -> "Yes"
        false -> "No"
        nil -> "-"
        other -> to_string(other)
      end
    end

    # Insurance Table
    insurance_records =
      case sanction_details do
        nil -> []
        %{insurance: ins} when is_list(ins) -> ins
        %{"insurance" => ins} when is_list(ins) -> ins
        %{insurance: %{} = ins} -> [ins]
        %{"insurance" => %{} = ins} -> [ins]
        _ -> []
      end

    insurance_table =
      [
        "table_form",
        %{
          title: "Insurance",
          records: insurance_records,
          row_id: fn record ->
            case Map.get(record, :id) do
              nil ->
                case Map.get(record, "id") do
                  nil -> to_string(System.unique_integer([:positive]))
                  id -> to_string(id)
                end
              id -> to_string(id)
            end
          end,
          columns: [
            %{
              label: "Type of Insurance",
              render: fn record ->
                format_text.(Map.get(record, :type_of_insurance) || Map.get(record, "type_of_insurance"))
              end
            },
            %{
              label: "Policy Name",
              render: fn record ->
                format_text.(Map.get(record, :policy_name) || Map.get(record, "policy_name"))
              end
            },
            %{
              label: "Sum Insured",
              render: fn record ->
                format_money.(Map.get(record, :sum_insured) || Map.get(record, "sum_insured"))
              end
            },
            %{
              label: "Name of Insurer",
              render: fn record ->
                format_text.(Map.get(record, :name_of_insurer) || Map.get(record, "name_of_insurer"))
              end
            },
            %{
              label: "Name of Insured",
              render: fn record ->
                format_text.(Map.get(record, :name_of_insured) || Map.get(record, "name_of_insured"))
              end
            },
            %{
              label: "Premium Amount Including GST",
              render: fn record ->
                format_money.(Map.get(record, :premium_amount_including_gst) || Map.get(record, "premium_amount_including_gst"))
              end
            },
            %{
              label: "Coverage Period",
              render: fn record ->
                coverage = Map.get(record, :coverage_period) || Map.get(record, "coverage_period")
                case coverage do
                  nil -> "-"
                  val -> "#{val} months"
                end
              end
            },
            %{
              label: "Insured For",
              render: fn record ->
                format_text.(Map.get(record, :insured_for) || Map.get(record, "insured_for"))
              end
            },
            %{
              label: "Deduction Applicable",
              render: fn record ->
                format_bool.(Map.get(record, :deduction_applicable) || Map.get(record, "deduction_applicable"))
              end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("insurance")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.InsuranceLive.FormComponent,
              inner_id: "insurance-" <> to_string(sanction_details_id || :new),
              layout_key: "insurance",
              module_assigns: %{
                application_id: application.id || Map.get(application, "id"),
                sanction_details_id: sanction_details_id
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  sanction_details_id: sanction_details_id
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  sanction_details_id: sanction_details_id,
                  insurance: record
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
          ["text", "Record insurance policies associated with the loan including life, health, property, and other insurance types.", [class: "text-xs text-gray-500 pb-2"]],
          insurance_table
        ]
      ]

    [
      [
        "insurance",
        ["text", "Insurance"],
        section
      ]
    ]
  end
end

insurance_encoded = insurance_ast |> Macro.to_string() |> Base.encode64()

disbursal_details_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    disbursal_details =
      Map.get(application, :disbursal_details) ||
        Map.get(application, "disbursal_details")

    records =
      case disbursal_details do
        nil -> []
        list when is_list(list) -> list
        record -> [record]
      end

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        other -> to_string(other)
      end
    end

    format_date = fn value ->
      case value do
        %Date{} = date -> Date.to_string(date)
        %NaiveDateTime{} = nd -> Date.to_string(NaiveDateTime.to_date(nd))
        value when is_binary(value) -> value
        _ -> "-"
      end
    end

    table_form =
      [
        "table_form",
        %{
          title: "Disbursal Details",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Loan Category",
              render: fn rec -> Map.get(rec, :loan_category) || Map.get(rec, "loan_category") || "-" end
            },
            %{
              label: "Tranche",
              render: fn rec -> Map.get(rec, :disbursal_tranche_number) || Map.get(rec, "disbursal_tranche_number") || "-" end
            },
            %{
              label: "Disbursal Date",
              render: fn rec -> format_date.(Map.get(rec, :disbursal_date) || Map.get(rec, "disbursal_date")) end
            },
            %{
              label: "Amount",
              render: fn rec -> format_money.(Map.get(rec, :disbursal_amount) || Map.get(rec, "disbursal_amount")) end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("disbursal_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DisbursalDetailsLive.FormComponent,
              inner_id: "disbursal-details-" <> to_string(application.id || :new),
              layout_key: "disbursal_details",
              module_assigns: %{
                application_id: application.id
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  disbursal_details: rec
                }
              }
            end
          }
        }
      ]

    content_items =
      [
        ["text", "Review disbursal instructions and update tranche level details.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]

    [
      [
        "disbursal-details",
        ["text", "Disbursal Details"],
        [
          "multi",
          content_items
        ]
      ]
    ]
  end
end

disbursal_details_encoded = disbursal_details_ast |> Macro.to_string() |> Base.encode64()


disbursal_esign_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    disbursal_details =
      Map.get(application, :disbursal_details) ||
        Map.get(application, "disbursal_details")

    records =
      case disbursal_details do
        nil -> []
        list when is_list(list) -> list
        record -> [record]
      end

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        other -> to_string(other)
      end
    end

    disbursal_details_layout =
      DashWeb.DisbursalDetailsLive.Utils.default_layout()
      |> Enum.map(fn
        ["deductions" = f, _, t] -> [f, "Deductions[Fill before triggering KFS Esign]**", t]
        other -> other
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
          "loan_category", "multiple_disbursals", "disbursal_tranche_number", "disbursal_date",
          "disbursal_amount", "effective_loan_date", "pre_emi_interest", "pre_emi_interest_period",
          "attachments", "udfd", "disbursal_bank_account"
        ]
      end)
      |> LayoutUtils.attachments_at_bottom()

    table_form =
      [
        "table_form",
        %{
          title: "Deductions",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Deductions",
              render: fn rec -> format_money.(Map.get(rec, :deductions) || Map.get(rec, "deductions")) end
            },
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DisbursalDetailsLive.FormComponent,
              inner_id: "disbursal-details-" <> to_string(application.id || :new),
              layout_key: "disbursal_details_layout",
              layout: disbursal_details_layout,
              module_assigns: %{
                application_id: application.id || Map.get(application, "id")
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id")
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  disbursal_details: rec
                }
              }
            end
          }
        }
      ]

    content_items =
      [
        ["text", "Fill in the deductions amount before triggering KFS Esign.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]

    [
      [
        "deductions",
        ["text", "Deductions"],
        [
          "multi",
          content_items
        ]
      ]
    ]
  end
end

disbursal_esign_encoded = disbursal_esign_ast |> Macro.to_string() |> Base.encode64()

property_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    # Build 3C.0 section-level CAM validation. Read the latest application so
    # the AST sees validation metadata written by the CAM workflow.
    validation_application =
      try do
        app_id = Map.get(application, :id) || Map.get(application, "id")
        if app_id, do: Dash.Applications.get_application!(app_id), else: application
      rescue
        _ -> application
      end

    validation_udfd =
      Map.get(validation_application, :udfd) ||
        Map.get(validation_application, "udfd") ||
        %{}

    raw_cam_validation = Map.get(validation_udfd, "__cam_validation_summary_v1")

    cam_validation_summary =
      cond do
        is_map(raw_cam_validation) -> raw_cam_validation
        is_binary(raw_cam_validation) and String.trim(raw_cam_validation) != "" ->
          case Jason.decode(raw_cam_validation) do
            {:ok, decoded} when is_map(decoded) -> decoded
            _ -> %{}
          end
        true -> %{}
      end

    cam_validation_issues =
      case Map.get(cam_validation_summary, "issues") do
        issues when is_list(issues) -> Enum.filter(issues, &is_map/1)
        _ -> []
      end

    display_cam_value = fn
      nil -> "—"
      "" -> "—"
      value when is_binary(value) -> String.trim(value)
      value when is_boolean(value) -> if(value, do: "Yes", else: "No")
      value when is_integer(value) or is_float(value) -> to_string(value)
      value -> inspect(value)
    end

    property_validation_rows =
      cam_validation_issues
      |> Enum.filter(fn issue ->
        Map.get(issue, "scope") != "application" and
          Map.get(issue, "section") == "property_info"
      end)
      |> Enum.map(fn issue ->
        [
          ["text", Map.get(issue, "field_label") || Map.get(issue, "field") || "CAM field"],
          ["text", display_cam_value.(Map.get(issue, "source_value"))],
          ["text", "Review Required", [class: "text-xs font-semibold text-amber-700"]],
          ["text", Map.get(issue, "message") || "Review the extracted value against the original CAM and update the field if required."]
        ]
      end)

    property_validation_summary =
      if property_validation_rows == [] do
        []
      else
        [
          ["text", "CAM Validation", [class: "text-sm font-semibold text-amber-700 pb-2"]],
          [
            "table",
            [
              "Review Required",
              [
                [
                  ["text", "Field"],
                  ["text", "CAM Value"],
                  ["text", "Status"],
                  ["text", "Checker Action"]
                ]
                | property_validation_rows
              ]
            ],
            [class: "rounded-lg border border-amber-200 bg-amber-50 w-full"]
          ]
        ]
      end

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
              label: "Construction Progress",
              render: fn rec -> format_text.(Map.get(rec, :construction_progress) || Map.get(rec, "construction_progress")) end
            },
            %{
              label: "Agreement Value",
              render: fn rec -> format_money.(Map.get(rec, :agreement_value) || Map.get(rec, "agreement_value")) end
            },
            %{
              label: "Final Collateral Value",
              render: fn rec -> format_money.(Map.get(rec, :final_collateral_value) || Map.get(rec, "final_collateral_value")) end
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
                application_id: application.id || Map.get(application, "id")
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id")
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  property_info: rec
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
          ["text", "Upload legal and technical report and fill all property details on DASH, this will be reflecting in property section on dash.", [class: "text-xs text-gray-500 pb-2"]]
        ] ++ property_validation_summary ++ [property_info_table]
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

property_info_encoded = property_info_ast |> Macro.to_string() |> Base.encode64()

borrower_property_share_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    property_info =
      case Map.get(application, :property_info) || Map.get(application, "property_info") || [] do
        [first | _] -> first
        _ -> %{}
      end

    shares =
      Map.get(property_info, :borrower_property_shares) ||
        Map.get(property_info, "borrower_property_shares") ||
        []

    property_info_id = Map.get(property_info, :id) || Map.get(property_info, "id")

    format_text = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_percent = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        percent when is_float(percent) -> :erlang.float_to_binary(percent, [decimals: 2]) <> "%"
        percent when is_integer(percent) -> to_string(percent) <> "%"
        other -> to_string(other)
      end
    end

    layout = DashWeb.BorrowerPropertyShareLive.Utils.default_layout()

    borrower_property_share_table =
      [
        "table_form",
        %{
          title: "Borrower Property Share",
          records: shares,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Borrower Name",
              render: fn rec -> format_text.(Map.get(rec, :name) || Map.get(rec, "name")) end
            },
            %{
              label: "Property Share (%)",
              render: fn rec -> format_percent.(Map.get(rec, :ownership_share) || Map.get(rec, "ownership_share")) end
            },
            %{
              label: "Property Description",
              render: fn rec ->
                udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                description = Map.get(udfd, "Property Description") || Map.get(udfd, :property_description)
                format_text.(description)
              end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("borrower_property_shares")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.BorrowerPropertyShareLive.FormComponent,
              inner_id: "borrower-property-share-" <> to_string(application.id || :new) <> "-" <> to_string(property_info_id || :new),
              layout_key: "borrower_property_shares",
              layout: layout,
              module_assigns: %{
                application_id: application.id || Map.get(application, "id"),
                property_info_id: property_info_id
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  property_info_id: property_info_id
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  property_info_id: property_info_id,
                  borrower_property_share: rec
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
          ["text", "Enter borrower property share details for each borrower associated with the property.", [class: "text-xs text-gray-500 pb-2"]],
          borrower_property_share_table
        ]
      ]

    [["borrower-property-share", ["text", "Borrower Property share"], section]]
  end
end

borrower_property_share_encoded =
  borrower_property_share_ast |> Macro.to_string() |> Base.encode64()


###########################################################
## Integrations
# Independent action AST created at script level (not nested)
esign_actions_ast = quote do
  fn application, user ->

    alias Dash.Integrations
    alias Dash.Repo

    # Template configuration
    template_name = "Application Form.docx"
    workflow_name = "#{application.id}-#{template_name}"

    # Fetch workflow status for inline summary display
    {esign_status, workflow_details} =
      case Integrations.get_workflow_details_by_type_and_stub("esign", workflow_name) do
        %{details: details} -> {Map.get(details, "status", "NOT_STARTED"), details}
        _ -> {"NOT_STARTED", %{}}
      end

    contract_name = Map.get(workflow_details, "Document Type", "Application Form")

    status_badge =
      case esign_status do
        "NOT_STARTED" -> ["badge-info", "Not Started"]
        "IN_PROGRESS" -> ["badge-warning", "In Progress"]
        "COMPLETED" -> ["badge-success", "Completed"]
        "FAILED" -> ["badge-error", "Failed"]
        "CANCELLED" -> ["badge-warning", "Cancelled"]
        _ -> ["badge-info", "Unknown"]
      end

    action_text =
      case esign_status do
        "NOT_STARTED" -> "Initiate E-Sign"
        "IN_PROGRESS" -> "View Status"
        "COMPLETED" -> "Download Documents"
        "FAILED" -> "Retry E-Sign"
        "CANCELLED" -> "Restart E-Sign"
        _ -> "Manage Signing"
      end

    # Lender signers configuration
    lender_signers = [
      %{
        "signerName" => "xxxxx",
        "signerEmail" => "xxxxx@xxxxx.com",
        "signerMobile" => "XXXXXXXXXX",
        "signatureType" => "AADHAARESIGN-OTP",
        "cancelBySigner" => false,
        "signerType" => "ABC",
        "uidLastFourDigits" => "1783",
        "signatures" => [
          %{
            "pageNo" => [7],
            "signaturePosition" => ["customize"],
            "xCoordinate" => [
              64
          ],
          "yCoordinate" => [
              60
          ]
          }
        ]
      },
      %{
        "signerName" => "xxxxx",
        "signerEmail" => "xxxxnfo@XYZ.in",
        "signerMobile" => "XXXXXXXXX",
        "signatureType" => "AADHAARESIGN-OTP",
        "cancelBySigner" => false,
        "signerType" => "XYZ",
        "uidLastFourDigits" => "XXXX",
        "signatures" => [
          %{
            "pageNo" => [7],
            "signaturePosition" => ["customize"],
            "xCoordinate" => [
              92
          ],
          "yCoordinate" => [
              370
          ]
          }
        ]
      }
    ]

    # Sort sole_proprietorships by applicant_type priority with index
    sorted_applicants = (application.sole_proprietorships || [])
    |> Enum.with_index()
    |> Enum.sort_by(fn {sp, _index} ->
      applicant_type = Map.get(sp, :applicant_type, "")
      case applicant_type do
        "Applicant" -> 0
        "Co-Applicant" -> 1
        _ -> 2  # Any other types go last
      end
    end)
    |> Enum.map(fn {sp, _index} -> sp end)


    # Helper function to safely extract and validate Aadhar UID
    get_aadhar_uid = fn sp ->
      case sp
           |> Map.get(:sole_proprietorship_kyc_info, [])
           |> Enum.find(fn ki -> Map.get(ki, :document_type) == "Aadhar" end) do
        nil ->
          {:error, "Aadhar document not found for #{Map.get(sp, :name, "applicant")}"}
        aadhar_doc ->
          case Map.get(aadhar_doc, :document_uid) do
            nil ->
              {:error, "Aadhar UID not found for #{Map.get(sp, :name, "applicant")}"}
            uid when is_binary(uid) and byte_size(uid) >= 4 ->
              # Extract last 4 digits from the UID
              {:ok, String.slice(uid, -4, 4)}
            uid ->
              {:error, "Invalid Aadhar UID format for #{Map.get(sp, :name, "applicant")}: #{inspect(uid)}"}
          end
      end
    end

    # Helper function to create signer object with validation
    create_signer = fn sp, signer_type, x_coordinate, y_coordinate ->
      case get_aadhar_uid.(sp) do
        {:ok, last_four_digits} ->
          {:ok, %{
            "signerName" => sp |> Map.get(:name),
            "signerEmail" => sp |> Map.get(:email),
            "signerMobile" => sp |> Map.get(:mobile_number),
            "signatureType" => "AADHAARESIGN-OTP",
            "cancelBySigner" => true,
            "signerType" => signer_type,
            "uidLastFourDigits" => last_four_digits,
            "signatures" => [
              %{
                "pageNo" => ["all"],
                "signaturePosition" => ["customize"],
                "xCoordinate" => [x_coordinate],
                "yCoordinate" => [y_coordinate]
              }
            ]
          }}
        {:error, error_msg} ->
          {:error, error_msg}
      end
    end

    # Collect validation errors and valid signers
    validation_errors = []
    valid_signers = []

    # Check for photo.pdf in application attachments
    photo_validation_errors = case application do
      %{attachments: attachments} when is_map(attachments) ->
        photo_found = Enum.find_value(attachments, fn {_key, attachment} ->
          case attachment do
            %{"application_attachment" => %{attachment: nested_attachments}} when is_map(nested_attachments) ->
              Enum.find_value(nested_attachments, fn {_key, att_data} ->
                case att_data do
                  %{"client_name" => "photo.pdf"} -> true
                  _ -> nil
                end
              end)
            %{"client_name" => "photo.pdf"} -> true
            %{attachment: nested_attachments} when is_map(nested_attachments) ->
              Enum.find_value(nested_attachments, fn {_key, att_data} ->
                case att_data do
                  %{"client_name" => "photo.pdf"} -> true
                  _ -> nil
                end
              end)
            _ -> nil
          end
        end)

        if photo_found == nil do
          ["Photo document (photo.pdf) is required in Application section"]
        else
          []
        end
      _ -> ["Photo document (photo.pdf) is required in Application section"]
    end

    validation_errors = validation_errors ++ photo_validation_errors

    # Create individual signer variables based on sorted_applicants with error handling
    {applicant_signer, validation_errors} = case Enum.at(sorted_applicants, 0) do
      nil -> {nil, validation_errors}
      sp ->
        if Map.get(sp, :applicant_type) == "Applicant" do
          case create_signer.(sp, "applicant", 236, 60) do
            {:ok, signer} -> {signer, validation_errors}
            {:error, error_msg} -> {nil, [error_msg | validation_errors]}
          end
        else
          {nil, validation_errors}
        end
    end

    {co_applicant_1_signer, validation_errors} = case Enum.at(sorted_applicants, 1) do
      nil -> {nil, validation_errors}
      sp ->
        if Map.get(sp, :applicant_type) == "Co-Applicant" do
          case create_signer.(sp, "co_applicant", 431, 80) do
            {:ok, signer} -> {signer, validation_errors}
            {:error, error_msg} -> {nil, [error_msg | validation_errors]}
          end
        else
          {nil, validation_errors}
        end
    end

    {co_applicant_2_signer, validation_errors} = case Enum.at(sorted_applicants, 2) do
      nil -> {nil, validation_errors}
      sp ->
        if Map.get(sp, :applicant_type) == "Co-Applicant" do
          case create_signer.(sp, "co_applicant", 435, 29) do
            {:ok, signer} -> {signer, validation_errors}
            {:error, error_msg} -> {nil, [error_msg | validation_errors]}
          end
        else
          {nil, validation_errors}
        end
    end

    # If there are validation errors, return an error action instead
    if length(validation_errors) > 0 do
      error_message = "E-Sign Setup Issues: " <> Enum.join(validation_errors, "; ")
      [
        [
          "esign_error",
          "E-Sign Configuration Error",
          ["text", error_message]
        ]
      ]
    else
      # Proceed with normal signer setup
      signers = [applicant_signer, co_applicant_1_signer, co_applicant_2_signer]
      |> Enum.filter(&(!is_nil(&1)))
      |> Kernel.++(lender_signers)

      # Configuration for splitting signed documents
      #signedDocumentSplitConfig = %{
      #  "sanction_letter" => [1,2],
      #  "terms_conditions" => [2,3],
      #}

      # Build contract details
      base_contract_details = %{
        "signerDetails" => signers,
        "contractName" => "Application Form",
        "contractExecuterName" => "Mannjal",
        "successRedirectUrl" => "https://ABC.mannjal.com/success",
        "failureRedirectUrl" => "https://ABC.mannjal.com/failure",
        "contractTtl" => 525600
      }

      contract_details = base_contract_details


      # Helper function to extract photo.pdf from application attachments
      extract_photo_data = fn attachment ->
        case attachment do
          %{"application_attachment" => %{attachment: nested_attachments}} when is_map(nested_attachments) ->
            Enum.find_value(nested_attachments, fn {_key, att_data} ->
              case att_data do
                %{"client_name" => "photo.pdf"} = data -> data
                _ -> nil
              end
            end)

          %{"client_name" => "photo.pdf"} = att ->
            att

          %{attachment: nested_attachments} when is_map(nested_attachments) ->
            Enum.find_value(nested_attachments, fn {_key, att_data} ->
              case att_data do
                %{"client_name" => "photo.pdf"} = data -> data
                _ -> nil
              end
            end)

          _ -> nil
        end
      end

      # Helper function to infer document type from attachment
      infer_document_type_from_attachment = fn attachment ->
        case attachment do
          %{"client_name" => client_name} ->
            case Dash.Workflows.Esign.DocumentTypeConfig.type_from_extension(client_name) do
              {:ok, doc_type} -> doc_type
              {:error, _} -> nil  # Let validation handle unsupported types
            end
          _ -> nil  # Let validation handle missing client_name
        end
      end

      # SAFE TEMPLATE EXTRACTION (WORKING VERSION)
      template_attachment = try do
        (application.product.export_application_templates || [])
        |> Enum.find_value(fn {key, attachment} ->
          case attachment do
            %{"client_name" => ^template_name} = data -> {key, data}
            _ -> nil
          end
        end)
        |> case do
          {key, data} -> %{key => data}
          nil -> %{}
        end
      rescue
        _ -> %{}
      end



      document_details = %{
        "type" => "template",
        "attachment" => template_attachment
      }

      # Photo configuration - look for photo.pdf in application attachments
      photo_attachment =
        case application do
          %{attachments: attachments} when is_map(attachments) ->
            Enum.find_value(attachments, fn {_key, attachment} ->
              case extract_photo_data.(attachment) do
                nil -> nil
                att_data -> {"photo_document", att_data}
              end
            end)
          _ -> nil
        end

      photo_details = case photo_attachment do
        {"photo_document", attachment} ->
          %{
            "estamp_type" => "back_attached",
            "type" => infer_document_type_from_attachment.(attachment),
            "attachment" => %{"estamp_document" => attachment}
          }
        _ -> nil
      end

      status_rows = [
        [
          ["text", "Document Type"],
          ["text", contract_name]
        ],
        [
          ["text", "Status"],
          status_badge
        ],
        [
          ["text", "Recommended Action"],
          ["text", action_text]
        ]
      ]

      summary_list =
        [
          "list",
          ["E-SIGN Status", status_rows],
          [class: "rounded-lg border border-gray-200 bg-white text-sm"]
        ]

      workflow_components =
        [
          ["text", "Manage signing progress using the workflow panel.", [class: "text-xs text-gray-500 pb-2"]],
          [
            "live_component",
            %{
              module: DashWeb.Workflows.Esign.ShowComponent,
              id: "esign-workflow-#{application.id}-app-form-#{Ecto.UUID.generate()}",
              contract_details: contract_details,
              document_details: document_details,
              stamp_details: photo_details,
              workflow_name: workflow_name
            }
          ]
        ]

      layout_content =
        [
          "layout",
          [
            nil,
            [
              ["column", "Status Overview", [summary_list]],
              ["column", "Workflow", workflow_components]
            ]
          ],
          [class: "grid gap-4 md:grid-cols-2"]
        ]

      [
        [
          "esign_workflow",
          ["text", "Manage E-Sign"],
          layout_content
        ]
      ]
    end
  end
end
esign_actions_encoded = esign_actions_ast |> Macro.to_string() |> Base.encode64()

# KFS and Sanction Letter E-Sign AST
kfs_esign_actions_ast = quote do
  fn application, user ->

    alias Dash.Integrations
    alias Dash.Repo

    # Extract tenure from sanction details
    tenure = case application.sanction_details do
      %{tenure: t} when is_integer(t) -> t
      %{tenure: t} when is_binary(t) ->
        case Integer.parse(t) do
          {parsed, _} -> parsed
          :error -> nil
        end
      _ -> nil
    end

    tenure_type = case application.sanction_details do
      %{tenure_type: tt} when is_binary(tt) -> tt
      _ -> "Months"  # Default to Months if not specified
    end

    # Validate tenure is present and is either 36 or 60 months
    if tenure == nil do
      [
        [
          "esign_error",
          "E-Sign Configuration Error",
          ["text", "Tenure is required in Sanction Details section to initiate contract"]
        ]
      ]
    else
      if tenure not in [36, 60] do
        [
          [
            "esign_error",
            "E-Sign Configuration Error",
            ["text", "Tenure must be either 36 months or 60 months. Current tenure: #{tenure} #{tenure_type}"]
          ]
        ]
      else
        # Get page configuration based on tenure (36 or 60 months)
        page_config = case tenure do
          36 ->
            %{
              lender_jagan_pages: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 32, 40, 41],
              lender_aditya_pages_1: [33],
              lender_aditya_pages_2: [35],
              applicant_pages: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 34, 35, 36, 37, 38, 39, 40, 41],
              co_applicant_pages: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 34, 35, 36, 40, 41],
              kfs_pages: [1, 2, 3, 4, 5],
              sanction_letter_pages: [6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41]
            }
          60 ->
            %{
              lender_jagan_pages:  [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 33, 41, 42],
              lender_aditya_pages_1: [34],
              lender_aditya_pages_2: [36],
              applicant_pages: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 35, 36, 37, 41, 42],
              co_applicant_pages:  [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 35, 36, 37, 41, 42],
              kfs_pages: [1, 2, 3, 4, 5, 6],
              sanction_letter_pages: [7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42]
            }
          _ -> nil
        end

        # Template configuration for merged document
        template_name = "Loan Docs.docx"
        # Include tenure in workflow name to create separate contracts
        tenure_suffix = "#{tenure}_#{String.downcase(tenure_type)}"
        workflow_name = "#{application.id}-#{template_name}-tenure-#{tenure_suffix}"

        # Fetch workflow status for inline summary display
        {esign_status, workflow_details} =
          case Integrations.get_workflow_details_by_type_and_stub("esign", workflow_name) do
            %{details: details} -> {Map.get(details, "status", "NOT_STARTED"), details}
            _ -> {"NOT_STARTED", %{}}
          end

        contract_name = Map.get(workflow_details, "Document Type", "KFS and Sanction Letter (#{tenure} #{tenure_type})")

        status_badge =
          case esign_status do
            "NOT_STARTED" -> ["badge-info", "Not Started"]
            "IN_PROGRESS" -> ["badge-warning", "In Progress"]
            "COMPLETED" -> ["badge-success", "Completed"]
            "FAILED" -> ["badge-error", "Failed"]
            "CANCELLED" -> ["badge-warning", "Cancelled"]
            _ -> ["badge-info", "Unknown"]
          end

        action_text =
          case esign_status do
            "NOT_STARTED" -> "Initiate E-Sign"
            "IN_PROGRESS" -> "View Status"
            "COMPLETED" -> "Download Documents"
            "FAILED" -> "Retry E-Sign"
            "CANCELLED" -> "Restart E-Sign"
            _ -> "Manage Signing"
          end

        # Sort sole_proprietorships by applicant_type priority with index
        sorted_applicants = (application.sole_proprietorships || [])
        |> Enum.with_index()
        |> Enum.sort_by(fn {sp, _index} ->
          applicant_type = Map.get(sp, :applicant_type, "")
          case applicant_type do
            "Applicant" -> 0
            "Co-Applicant" -> 1
            _ -> 2  # Any other types go last
          end
        end)
        |> Enum.map(fn {sp, _index} -> sp end)

        # Lender signers configuration with tenure-specific page numbers
        lender_signers = [
          %{
            "signerName" => "XXXX",
            "signerEmail" => "xxxxx.g@ABC.com",
            "signerMobile" => "XXXXXXXXXX",
            "signatureType" => "AADHAARESIGN-OTP",
            "cancelBySigner" => false,
            "signerType" => "ABC",
            "uidLastFourDigits" => "XXXX",
            "signatures" => [
              %{
                "pageNo" => page_config.lender_jagan_pages,
                "signaturePosition" => ["customize"],
                "xCoordinate" => [64],
                "yCoordinate" => [60]
              }
            ]
          },
          %{
            "signerName" => "xxxxx",
            "signerEmail" => "xxxxx@ABC.com",
            "signerMobile" => "XXXXXXXXXX",
            "signatureType" => "AADHAARESIGN-OTP",
            "cancelBySigner" => false,
            "signerType" => "ABC",
            "uidLastFourDigits" => "XXXX",
            "signatures" => [
              %{
                "pageNo" => page_config.lender_aditya_pages_1,
                "signaturePosition" => ["customize"],
                "xCoordinate" => [69],
                "yCoordinate" => [200]
              },
              %{
                "pageNo" => page_config.lender_aditya_pages_2,
                "signaturePosition" => ["customize"],
                "xCoordinate" => [339],
                "yCoordinate" => [375]
              }
            ]
          }
        ]

    # Helper function to safely extract and validate Aadhar UID
    get_aadhar_uid = fn sp ->
      case sp
           |> Map.get(:sole_proprietorship_kyc_info, [])
           |> Enum.find(fn ki -> Map.get(ki, :document_type) == "Aadhar" end) do
        nil ->
          {:error, "Aadhar document not found for #{Map.get(sp, :name, "applicant")}"}
        aadhar_doc ->
          case Map.get(aadhar_doc, :document_uid) do
            nil ->
              {:error, "Aadhar UID not found for #{Map.get(sp, :name, "applicant")}"}
            uid when is_binary(uid) and byte_size(uid) >= 4 ->
              # Extract last 4 digits from the UID
              {:ok, String.slice(uid, -4, 4)}
            uid ->
              {:error, "Invalid Aadhar UID format for #{Map.get(sp, :name, "applicant")}: #{inspect(uid)}"}
          end
      end
    end

    # Helper function to create signer object with validation
    create_signer = fn sp, signer_type, x_coordinate, y_coordinate, page_numbers ->
      case get_aadhar_uid.(sp) do
        {:ok, last_four_digits} ->
          {:ok, %{
            "signerName" => sp |> Map.get(:name),
            "signerEmail" => sp |> Map.get(:email),
            "signerMobile" => sp |> Map.get(:mobile_number),
            "signatureType" => "AADHAARESIGN-OTP",
            "cancelBySigner" => true,
            "signerType" => signer_type,
            "uidLastFourDigits" => last_four_digits,
            "signatures" => [
              %{
                "pageNo" => page_numbers,
                "signaturePosition" => ["customize"],
                "xCoordinate" => [x_coordinate],
                "yCoordinate" => [y_coordinate]
              }
            ]
          }}
        {:error, error_msg} ->
          {:error, error_msg}
      end
    end

    # Collect validation errors
    validation_errors = []

    # Check for estamp.pdf in sanction_details
    estamp_validation_errors = case application.sanction_details do
      %{attachments: attachments} when is_map(attachments) ->
        estamp_found = Enum.find_value(attachments, fn {_key, attachment} ->
          case attachment do
            %{"application_attachment" => %{attachment: nested_attachments}} when is_map(nested_attachments) ->
              Enum.find_value(nested_attachments, fn {_key, att_data} ->
                case att_data do
                  %{"client_name" => "estamp.pdf"} -> true
                  _ -> nil
                end
              end)
            %{"client_name" => "estamp.pdf"} -> true
            %{attachment: nested_attachments} when is_map(nested_attachments) ->
              Enum.find_value(nested_attachments, fn {_key, att_data} ->
                case att_data do
                  %{"client_name" => "estamp.pdf"} -> true
                  _ -> nil
                end
              end)
            _ -> nil
          end
        end)

        if estamp_found == nil do
          ["E-Stamp document (estamp.pdf) is required in Sanction Details section"]
        else
          []
        end
      _ -> ["E-Stamp document (estamp.pdf) is required in Sanction Details section"]
    end

    validation_errors = validation_errors ++ estamp_validation_errors

        # Create individual signer variables based on sorted_applicants with error handling
        # Use tenure-specific page numbers
        {applicant_signer, validation_errors} = case Enum.at(sorted_applicants, 0) do
          nil -> {nil, validation_errors}
          sp ->
            if Map.get(sp, :applicant_type) == "Applicant" do
              case create_signer.(sp, "applicant", 236, 60, page_config.applicant_pages) do
                {:ok, signer} -> {signer, validation_errors}
                {:error, error_msg} -> {nil, [error_msg | validation_errors]}
              end
            else
              {nil, validation_errors}
            end
        end

        {co_applicant_1_signer, validation_errors} = case Enum.at(sorted_applicants, 1) do
          nil -> {nil, validation_errors}
          sp ->
            if Map.get(sp, :applicant_type) == "Co-Applicant" do
              case create_signer.(sp, "co_applicant", 431, 80, page_config.co_applicant_pages) do
                {:ok, signer} -> {signer, validation_errors}
                {:error, error_msg} -> {nil, [error_msg | validation_errors]}
              end
            else
              {nil, validation_errors}
            end
        end

        {co_applicant_2_signer, validation_errors} = case Enum.at(sorted_applicants, 2) do
          nil -> {nil, validation_errors}
          sp ->
            if Map.get(sp, :applicant_type) == "Co-Applicant" do
              case create_signer.(sp, "co_applicant", 435, 29, page_config.co_applicant_pages) do
                {:ok, signer} -> {signer, validation_errors}
                {:error, error_msg} -> {nil, [error_msg | validation_errors]}
              end
            else
              {nil, validation_errors}
            end
        end

        # If there are validation errors, return an error action instead
        if length(validation_errors) > 0 do
          error_message = "E-Sign Setup Issues: " <> Enum.join(validation_errors, "; ")
          [
            [
              "esign_error",
              "E-Sign Configuration Error",
              ["text", error_message]
            ]
          ]
        else
          # Proceed with normal signer setup
          # Combine all signers, filtering out nil values
          signers = [applicant_signer, co_applicant_1_signer, co_applicant_2_signer]
          |> Enum.filter(&(!is_nil(&1)))
          |> Kernel.++(lender_signers)

          # Configuration for splitting signed documents with tenure-specific page ranges
          signedDocumentSplitConfig = %{
            "KFS" => page_config.kfs_pages,
            "Sanction Letter" => page_config.sanction_letter_pages,
          }

          # Build contract details with tenure information
          contract_name_with_tenure = "KFS and Sanction Letter (#{tenure} #{tenure_type})"
          base_contract_details = %{
            "signerDetails" => signers,
            "contractName" => contract_name_with_tenure,
            "contractExecuterName" => "ABC",
            "successRedirectUrl" => "https://ABC.mannjal.com/esign/success",
            "failureRedirectUrl" => "https://ABC.mannjal.com/esign/failure",
            "contractTtl" => 525600,
          }

          contract_details = if signedDocumentSplitConfig do
            Map.put(base_contract_details, "signedDocumentSplitConfig", signedDocumentSplitConfig)
          else
            base_contract_details
          end

          # Helper function to extract estamp.pdf from sanction_details attachments
          extract_estamp_data = fn attachment ->
            case attachment do
              %{"application_attachment" => %{attachment: nested_attachments}} when is_map(nested_attachments) ->
                Enum.find_value(nested_attachments, fn {_key, att_data} ->
                  case att_data do
                    %{"client_name" => "estamp.pdf"} = data -> data
                    _ -> nil
                  end
                end)

              %{"client_name" => "estamp.pdf"} = att ->
                att

              %{attachment: nested_attachments} when is_map(nested_attachments) ->
                Enum.find_value(nested_attachments, fn {_key, att_data} ->
                  case att_data do
                    %{"client_name" => "estamp.pdf"} = data -> data
                    _ -> nil
                  end
                end)

              _ -> nil
            end
          end

          # Helper function to infer document type from attachment
          infer_document_type_from_attachment = fn attachment ->
            case attachment do
              %{"client_name" => client_name} ->
                case Dash.Workflows.Esign.DocumentTypeConfig.type_from_extension(client_name) do
                  {:ok, doc_type} -> doc_type
                  {:error, _} -> nil  # Let validation handle unsupported types
                end
              _ -> nil  # Let validation handle missing client_name
            end
          end

          # SAFE TEMPLATE EXTRACTION for merged document
          template_attachment = try do
            (application.product.export_application_templates || [])
            |> Enum.map(fn {key, attachment} ->
              extracted = case attachment do
                %{"application_attachment" => %{attachment: nested_attachments}} when is_map(nested_attachments) ->
                  nested_attachments
                  |> Map.values()
                  |> List.first()

                %{attachment: nested_attachments} when is_map(nested_attachments) ->
                  nested_attachments
                  |> Map.values()
                  |> List.first()

                att when is_map(att) -> att

                _ -> nil
              end

              case extracted do
                %{"client_name" => ^template_name} = data -> {key, data}
                _ -> nil
              end
            end)
            |> Enum.reject(&is_nil/1)
            |> Map.new()
          rescue
            _ -> %{}
          end

          document_details = %{
            "type" => "template",
            "attachment" => template_attachment,
            "modifiers" => ["insert-kfs-table"]
          }

          # E-stamp configuration - look for estamp.pdf in sanction_details attachments
          estamp_attachment =
            case application.sanction_details do
              %{attachments: attachments} when is_map(attachments) ->
                Enum.find_value(attachments, fn {_key, attachment} ->
                  case extract_estamp_data.(attachment) do
                    nil -> nil
                    att_data -> {"estamp_document", att_data}
                  end
                end)
              _ -> nil
            end

        estamp_details = case estamp_attachment do
          {"estamp_document", attachment} ->
            %{
              "estamp_type" => "back_attached",
              "type" => "pdf",
              "attachment" => %{"estamp_document" => attachment}
            }
          _ -> nil
        end

        status_rows = [
          [
            ["text", "Document Type"],
            ["text", contract_name]
          ],
          [
            ["text", "Status"],
            status_badge
          ],
          [
            ["text", "Recommended Action"],
            ["text", action_text]
          ]
        ]

        summary_list =
          [
            "list",
            ["E-SIGN Status - #{tenure} #{tenure_type}", status_rows],
            [class: "rounded-lg border border-gray-200 bg-white text-sm"]
          ]

        workflow_components =
          [
            ["text", "Manage signing progress using the workflow panel.", [class: "text-xs text-gray-500 pb-2"]],
            [
              "live_component",
              %{
                module: DashWeb.Workflows.Esign.ShowComponent,
                id: "esign-workflow-#{application.id}-tenure-#{tenure_suffix}-#{Ecto.UUID.generate()}",
                contract_details: contract_details,
                document_details: document_details,
                stamp_details: estamp_details,
                workflow_name: workflow_name
              }
            ]
          ]

        layout_content =
          [
            "layout",
            [
              nil,
              [
                ["column", "Status Overview", [summary_list]],
                ["column", "Workflow", workflow_components]
              ]
            ],
            [class: "grid gap-4 md:grid-cols-2"]
          ]

        [
          [
            "esign_workflow",
            ["text", "Manage E-Sign - #{tenure} #{tenure_type}"],
            layout_content
          ]
        ]
        end
      end
    end
  end
end

kfs_esign_actions_encoded = kfs_esign_actions_ast |> Macro.to_string() |> Base.encode64()

scoreme_bsa_analysis_ast = quote do
    fn application, _user ->
      alias Dash.Integrations
      alias Timex
      alias DashWeb.Workflows.BureauCrif.SummaryHelper


      to_list = fn
        list when is_list(list) -> list
        %{} = map -> [map]
        _ -> []
      end

      last_four = fn value ->
        cond do
          is_binary(value) and value != "" -> String.slice(value, -4, 4)
          is_integer(value) -> value |> to_string() |> String.slice(-4, 4)
          true -> nil
        end
      end

      build_bank_label = fn bank_name, account_number ->
        suffix = last_four.(account_number)

        cond do
          bank_name in [nil, ""] and is_nil(suffix) -> "Bank Account"
          bank_name in [nil, ""] -> "Account • ■■#{suffix}"
          is_nil(suffix) -> bank_name
          true -> "#{bank_name} • ■■#{suffix}"
        end
      end

      format_date = fn value ->
        cond do
          match?(%DateTime{}, value) -> Timex.format!(value, "{Mshort} {D}, {YYYY}")
          match?(%NaiveDateTime{}, value) -> Timex.format!(value, "{Mshort} {D}, {YYYY}")
          match?(%Date{}, value) -> Date.to_string(value)
          is_nil(value) -> "—"
          true -> to_string(value)
        end
      end

      stringify = fn value ->
        cond do
          is_binary(value) -> value
          is_nil(value) -> "nil"
          true -> to_string(value)
        end
      end

      build_combos = fn collection, opts ->
        collection
        |> Enum.flat_map(fn entity ->
          entity_id =
            Map.get(entity, :id) ||
              Map.get(entity, "id")

          entity_name =
            Map.get(entity, :name) ||
              Map.get(entity, "name") ||
              opts[:fallback_name]

          applicant_type =
            Map.get(entity, :applicant_type) ||
              Map.get(entity, "applicant_type")

          financial_infos =
            Map.get(entity, opts[:financial_info_key]) ||
              Map.get(entity, to_string(opts[:financial_info_key])) || []

          financial_infos
          |> to_list.()
          |> Enum.flat_map(fn info ->
            bank_accounts =
              Map.get(info, opts[:bank_accounts_key]) ||
                Map.get(info, to_string(opts[:bank_accounts_key])) || []

            bank_accounts
            |> to_list.()
            |> Enum.flat_map(fn account ->
              account_id =
                Map.get(account, :id) ||
                  Map.get(account, "id")

              analyses =
                Map.get(account, opts[:analysis_key]) ||
                  Map.get(account, to_string(opts[:analysis_key])) || []

              analyses
              |> to_list.()
              |> Enum.flat_map(fn analysis ->
                analysis_id =
                  Map.get(analysis, :id) ||
                    Map.get(analysis, "id")

                inserted_at =
                  Map.get(analysis, :inserted_at) ||
                    Map.get(analysis, "inserted_at")

                bank_name =
                  Map.get(account, :bank_name) ||
                    Map.get(account, "bank_name")

                account_number =
                  Map.get(account, :account_number) ||
                    Map.get(account, "account_number")

                if entity_id && account_id && analysis_id do
                  [%{
                    entity_type: opts[:entity_type],
                    entity_id: entity_id,
                    entity_name: entity_name,
                    applicant_type: applicant_type,
                    bank_account_id: account_id,
                    bank_account_label: build_bank_label.(bank_name, account_number),
                    banking_analysis_id: analysis_id,
                    analysis_inserted_at: inserted_at
                  }]
                else
                  []
                end
              end)
            end)
          end)
        end)
      end

      sole_prop_combos =
        build_combos.(Map.get(application, :sole_proprietorships) || [], %{
          entity_type: "sole_proprietorship",
          financial_info_key: :sole_proprietorship_financial_info,
          bank_accounts_key: :sole_proprietorship_bank_accounts,
          analysis_key: :sole_proprietorship_banking_analysis,
          fallback_name: "Sole Proprietor"
        })

      company_combos =
        build_combos.(Map.get(application, :companies) || [], %{
          entity_type: "company",
          financial_info_key: :company_financial_info,
          bank_accounts_key: :company_bank_accounts,
          analysis_key: :company_banking_analysis,
          fallback_name: "Company"
        })

      partnership_combos =
        build_combos.(Map.get(application, :partnership_firms) || [], %{
          entity_type: "partnership_firm",
          financial_info_key: :partnership_firm_financial_info,
          bank_accounts_key: :partnership_firm_bank_accounts,
          analysis_key: :partnership_firm_banking_analysis,
          fallback_name: "Partnership Firm"
        })

      combos = sole_prop_combos ++ company_combos ++ partnership_combos

      tabs =
        combos
        |> Enum.map(fn combo ->
          workflow_name =
            "bsa-#{combo.entity_id}-#{combo.bank_account_id}-#{combo.banking_analysis_id}"

          status =
            case Integrations.get_workflow_details_by_type_and_stub("scoreme_bsa", workflow_name) do
              %{details: %{"status" => workflow_status}} -> workflow_status
              %{details: details} -> Map.get(details, "status", "NOT_STARTED")
              _ -> "NOT_STARTED"
            end

          status_badge =
            case status do
              "NOT_STARTED" -> ["badge", "info", "Not Started"]
              "IN_PROGRESS" -> ["badge", "warning", "In Progress"]
              "VERIFY_REPORT" -> ["badge", "warning", "Verify Report"]
              "COMPLETED" -> ["badge", "success", "Completed"]
              "FAILED" -> ["badge", "error", "Failed"]
              _ -> ["badge", "info", "Unknown"]
            end

          action_text =
            case status do
              "NOT_STARTED" -> "Start Analysis"
              "IN_PROGRESS" -> "View Progress"
              "VERIFY_REPORT" -> "Verify Report"
              "COMPLETED" -> "View Report"
              "FAILED" -> "Retry Analysis"
              _ -> "Manage BSA"
            end

          status_rows = [
            [
              ["text", "Status"],
              status_badge
            ],
            [
              ["text", "Recommended Action"],
              ["text", action_text]
            ],
            [
              ["text", "Analysis Created"],
              ["text", format_date.(combo.analysis_inserted_at)]
            ]
          ]

          status_block =
            [
              "list",
              ["Status Overview", status_rows]
            ]

          workflow_assigns = %{
            module: DashWeb.Workflows.ScoreMeBSA.ShowComponent,
            id:
              "scoreme-bsa-#{combo.entity_type}-#{combo.entity_id}-#{combo.bank_account_id}-#{combo.banking_analysis_id}-#{Ecto.UUID.generate()}",
            workflow_name: workflow_name,
            sole_proprietorship_id: nil,
            company_id: nil,
            partnership_firm_id: nil,
            bank_account_id: combo.bank_account_id,
            banking_analysis_id: combo.banking_analysis_id,
            scoreme_creds: nil
          }

          workflow_assigns =
            case combo.entity_type do
              "sole_proprietorship" -> Map.put(workflow_assigns, :sole_proprietorship_id, combo.entity_id)
              "company" -> Map.put(workflow_assigns, :company_id, combo.entity_id)
              "partnership_firm" -> Map.put(workflow_assigns, :partnership_firm_id, combo.entity_id)
              _ -> workflow_assigns
            end

          workflow_component = [
            "live_component",
            workflow_assigns
          ]

          tab_label_parts =
            [combo.entity_name, combo.bank_account_label, combo.applicant_type]
            |> Enum.reject(&(&1 in [nil, ""]))

          tab_label =
            tab_label_parts
            |> Enum.join(" • ")
            |> case do
              "" -> "Bank Statement Analysis"
              other -> other
            end

          tab_id =
            [
              "bsa",
              combo.entity_type,
              stringify.(combo.entity_id),
              stringify.(combo.bank_account_id),
              stringify.(combo.banking_analysis_id)
            ]
            |> Enum.join("-")

          [
            tab_id,
            ["text", tab_label],
            [
              "multi",
              [
                status_block,
                workflow_component
              ]
            ]
          ]
        end)
        |> case do
          [] ->
            [[
              "no-bsa-analysis",
              ["text", "No BSA Records"],
              ["text", "Add a banking analysis entry to initiate ScoreMe BSA workflows."]
            ]]

          result ->
            result
        end

      [["scoreme-bsa-analysis", ["text", "BSA Analysis"], ["tabs", tabs]]]
    end
  end

scoreme_bsa_analysis_encoded = scoreme_bsa_analysis_ast |> Macro.to_string() |> Base.encode64()

crif_bureau_action_ast = quote do
  fn application, _user ->
    alias Dash.Integrations
    alias Timex
    alias DashWeb.Workflows.BureauCrif.SummaryHelper

    format_date = fn value ->
      cond do
        value in [nil, ""] -> "—"
        match?(%DateTime{}, value) -> Timex.format!(value, "{Mshort} {D}, {YYYY}")
        match?(%NaiveDateTime{}, value) -> Timex.format!(value, "{Mshort} {D}, {YYYY}")
        is_binary(value) ->
          case DateTime.from_iso8601(value) do
            {:ok, dt, _} -> Timex.format!(dt, "{Mshort} {D}, {YYYY}")
            _ -> value
          end
        true -> to_string(value)
      end
    end

    find_credit_score = fn credit_infos, credit_info_id ->
      credit_infos
      |> List.wrap()
      |> Enum.find_value(fn credit_info ->
        id =
          Map.get(credit_info, :id) ||
            Map.get(credit_info, "id")

        if id == credit_info_id do
          Map.get(credit_info, :credit_score) ||
            Map.get(credit_info, "credit_score")
        end
      end)
    end

    combos =
      (Map.get(application, :sole_proprietorships) || [])
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id")
        workflow_name = "ABC-crif-#{sp_id}"
        workflow_details = Integrations.get_workflow_details_by_type_and_stub("bureau_crif", workflow_name)

        status =
          case workflow_details do
            %{details: %{"status" => workflow_status}} -> workflow_status
            _ -> "NOT_STARTED"
          end

        credit_info_id = case workflow_details do
          %{__struct__: _, details: details} when is_map(details) ->
            Map.get(details, "credit_info_id")
          %{details: details} when is_map(details) ->
            Map.get(details, "credit_info_id")
          _ ->
            nil
        end
        credit_infos = Map.get(sp, :sole_proprietorship_credit_info) || Map.get(sp, "sole_proprietorship_credit_info") || []
        credit_score = find_credit_score.(credit_infos, credit_info_id)

        completed_at =
          case workflow_details do
            %{details: %{"completed_at" => completed}} -> completed
            _ -> nil
          end

        %{
          entity_type: "sole_proprietorship",
          entity_id: sp_id,
          entity_name:
            Map.get(sp, :name) ||
              Map.get(sp, "name") ||
              "Sole Proprietor",
          applicant_type: Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type"),
          workflow_name: workflow_name,
          status: status,
          credit_score: credit_score,
          completed_at: completed_at
        }
      end)
      |> Enum.filter(& &1.entity_id)

    tabs =
      combos
      |> Enum.map(fn combo ->
        status_badge =
          case combo.status do
            "NOT_STARTED" -> ["badge", "info", "Not Started"]
            "COMPLETED" -> ["badge", "success", "Completed"]
            other -> ["badge", "warning", to_string(other)]
          end

        action_text =
          case combo.status do
            "NOT_STARTED" -> "Start Bureau Pull"
            "COMPLETED" -> "View Report"
            _ -> "Manage Report"
          end

        credit_score_text =
          case combo.credit_score do
            nil -> "—"
            score -> to_string(score)
          end

        status_rows = [
          [["text", "Status"], status_badge],
          [["text", "Recommended Action"], ["text", action_text]],
          [["text", "Credit Score"], ["text", credit_score_text]],
          [["text", "Report Date"], ["text", format_date.(combo.completed_at)]]
        ]

        status_block =
          [
            "list",
            ["Status Overview", status_rows]
          ]

        workflow_assigns = %{
          module: DashWeb.Workflows.BureauCrif.ShowComponent,
          id: "crif-workflow-#{combo.entity_type}-#{combo.entity_id}-#{Ecto.UUID.generate()}",
          workflow_name: combo.workflow_name,
          sole_proprietorship_id: nil,
          company_id: nil,
          partnership_firm_id: nil
        }

        workflow_assigns =
          case combo.entity_type do
            "sole_proprietorship" -> Map.put(workflow_assigns, :sole_proprietorship_id, combo.entity_id)
            "company" -> Map.put(workflow_assigns, :company_id, combo.entity_id)
            "partnership_firm" -> Map.put(workflow_assigns, :partnership_firm_id, combo.entity_id)
            _ -> workflow_assigns
          end

        workflow_component = [
          "live_component",
          workflow_assigns
        ]

        tab_label =
          [combo.entity_name, combo.applicant_type]
          |> Enum.reject(&(&1 in [nil, ""]))
          |> Enum.join(" • ")
          |> case do
            "" -> "Borrower"
            other -> other
          end

        tab_id =
          [
            "crif",
            combo.entity_type,
            combo.entity_id
          ]
          |> Enum.map(&to_string/1)
          |> Enum.join("-")

        [
          tab_id,
          ["text", tab_label],
          [
            "multi",
            [
              status_block,
              workflow_component
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-crif-entities",
            ["text", "No Borrowers"],
            ["text", "Add borrowers to initiate CRIF bureau pulls."]
          ]]

        result ->
          result
      end

    [["crif-bureau", ["text", "Bureau Pull"], ["tabs", tabs]]]
  end
end

crif_bureau_action_encoded = crif_bureau_action_ast |> Macro.to_string() |> Base.encode64()

application_stage_export_ast = quote do
  fn application, user ->
    [
      [
        "export_application",
        ["text", "Export Application (CAM Creation Stage)"],
        [
          "multi",
          [
            [
              "text",
              "Export all application documents and data captured till CAM Creation stage: Borrower Details, KYC/KYB, Business Info, Credit, Banking, Verification, Financials, Income Assessment, Property Info.",
              [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
            ],
            [
              "live_component",
              %{
                module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                id: "application-doc-export-#{application.id}-#{Ecto.UUID.generate()}",
                export_documents_config:
                  [
                    "download_link",
                    [
                      [
                        "zip",
                        {:jq, "\"\\(.application.primary_borrower)_\\(.application.id).zip\""},
                        [
                          [
                            "folder",
                            "Exported Templates",
                            [
                              [
                                "for_each",
                                [
                                  {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Application Form.docx\")]"},
                                  "template"
                                ],
                                [
                                  [
                                    "pipe",
                                    [
                                      ["export_template", {:jq, ".template"}],
                                      ["convert_to_pdf", {:jq, ".output"}],
                                      ["rename", {:jq, ".output"}, "Application Form.pdf"]
                                    ]
                                  ]
                                ]
                              ],
                            ]
                          ],
                          [
                            "for_each",
                            [
                              {:jq, "[.application.attachments // {} | to_entries[] | .value]"},
                              "attachment"
                            ],
                            [["download_attachment", {:jq, ".attachment"}]]
                          ],
                          [
                            "folder",
                            "Loan Requirement",
                            [
                              [
                                "for_each",
                                [
                                  {:jq, "[.application.loan_requirement.attachments // {} | to_entries[] | .value]"},
                                  "attachment"
                                ],
                                [["download_attachment", {:jq, ".attachment"}]]
                              ]
                            ]
                          ],
                          [
                            "folder",
                            "Queries",
                            [
                              [
                                "for_each",
                                [
                                  {:jq, "[.application.queries // [] | to_entries[] | {idx: .key, value: .value}]"},
                                  "query"
                                ],
                                [
                                  [
                                    "folder",
                                    {:jq, "(.query.value.title // (\"Query_\" + ((.query.value.id // .query.idx)|tostring)))"},
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.query.value.attachments // {} | to_entries[] | .value]"},
                                          "attachment"
                                        ],
                                        [["download_attachment", {:jq, ".attachment"}]]
                                      ],
                                      [
                                        "folder",
                                        "Comments",
                                        [
                                          [
                                            "for_each",
                                            [
                                              {:jq, "[.query.value.query_comments // [] | to_entries[] | {idx: .key, value: .value}]"},
                                              "comment"
                                            ],
                                            [
                                              [
                                                "folder",
                                                {:jq, "(\"Comment_\" + ((.comment.value.id // .comment.idx)|tostring))"},
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.comment.value.attachments // {} | to_entries[] | .value]"},
                                                      "attachment"
                                                    ],
                                                    [["download_attachment", {:jq, ".attachment"}]]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            "folder",
                            "Workflow Details",
                            [
                              [
                                "for_each",
                                [
                                  {:jq, "[.application.workflow_details // [] | to_entries[] | {idx: .key, value: .value}]"},
                                  "workflow"
                                ],
                                [
                                  [
                                    "folder",
                                    {:jq, "((.workflow.value.type // \"Workflow\") + \"_\" + ((.workflow.value.stub // (.workflow.value.id // .workflow.idx))|tostring))"},
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.workflow.value.attachments // {} | to_entries[] | .value]"},
                                          "attachment"
                                        ],
                                        [["download_attachment", {:jq, ".attachment"}]]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            "folder",
                            "Messages",
                            [
                              [
                                "for_each",
                                [
                                  {:jq, "[.application.messages // [] | to_entries[] | {idx: .key, value: .value}]"},
                                  "message"
                                ],
                                [
                                  [
                                    "folder",
                                    {:jq, "(\"Message_\" + (.message.value.fragment // ((.message.value.id // .message.idx)|tostring)))"},
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.message.value.attachments // {} | to_entries[] | .value]"},
                                          "attachment"
                                        ],
                                        [["download_attachment", {:jq, ".attachment"}]]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            "for_each",
                            [
                              {:jq, "[.application.companies // [] | to_entries[] | {idx: .key, value: .value}]"},
                              "company"
                            ],
                            [
                              [
                                "folder",
                                {:jq, "((.company.value.name // (\"Company_\" + ((.company.value.id // .company.idx)|tostring))) + \"_\" + (.company.value.applicant_type // \"company\"))"},
                                [
                                  [
                                    "folder",
                                    "Company KYC Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.company.value.company_kyc_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "company_kyc"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"CompanyKYC_\" + (.company_kyc.value.document_type // ((.company_kyc.value.id // .company_kyc.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.company_kyc.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "Company Business Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.company.value.company_business_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "business_info"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"BusinessInfo_\" + (.business_info.value.business_name // ((.business_info.value.id // .business_info.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.business_info.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ],
                                              [
                                                "folder",
                                                "Office Address",
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.business_info.value.company_office_address // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                      "office_address"
                                                    ],
                                                    [
                                                      [
                                                        "folder",
                                                        {:jq, "(\"OfficeAddress_\" + (.office_address.value.address_type // (.office_address.value.city // ((.office_address.value.id // .office_address.idx)|tostring))))"},
                                                        [
                                                          [
                                                            "for_each",
                                                            [
                                                              {:jq, "[.office_address.value.attachments // {} | to_entries[] | .value]"},
                                                              "attachment"
                                                            ],
                                                            [["download_attachment", {:jq, ".attachment"}]]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "Company Credit Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.company.value.company_credit_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "company_credit"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"CompanyCredit_\" + (.company_credit.value.credit_bureau // ((.company_credit.value.id // .company_credit.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.company_credit.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ],
                                              [
                                                "folder",
                                                "Existing Loans",
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.company_credit.value.company_existing_loans // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                      "existing_loan"
                                                    ],
                                                    [
                                                      [
                                                        "folder",
                                                        {:jq, "(\"ExistingLoan_\" + (.existing_loan.value.lender_name // ((.existing_loan.value.id // .existing_loan.idx)|tostring)))"},
                                                        [
                                                          [
                                                            "for_each",
                                                            [
                                                              {:jq, "[.existing_loan.value.attachments // {} | to_entries[] | .value]"},
                                                              "attachment"
                                                            ],
                                                            [["download_attachment", {:jq, ".attachment"}]]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            "for_each",
                            [
                              {:jq, "[.application.sole_proprietorships // [] | to_entries[] | {idx: .key, value: .value}]"},
                              "sole_prop"
                            ],
                            [
                              [
                                "folder",
                                {:jq, "((.sole_prop.value.name // (\"SoleProp_\" + ((.sole_prop.value.id // .sole_prop.idx)|tostring))) + \"_\" + (.sole_prop.value.applicant_type // \"sole_proprietorship\"))"},
                                [
                                  [
                                    "for_each",
                                    [
                                      {:jq, "[.sole_prop.value.attachments // {} | to_entries[] | .value]"},
                                      "attachment"
                                    ],
                                    [["download_attachment", {:jq, ".attachment"}]]
                                  ],
                                  [
                                    "folder",
                                    "Dependent Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.sole_prop.value.sole_proprietorship_dependent_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "dependent"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"Dependent_\" + (.dependent.value.name // ((.dependent.value.id // .dependent.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.dependent.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "KYC Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.sole_prop.value.sole_proprietorship_kyc_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "kyc"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"KYC_\" + (.kyc.value.document_type // ((.kyc.value.id // .kyc.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.kyc.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "Business Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.sole_prop.value.sole_proprietorship_business_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "business_info"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"BusinessInfo_\" + (.business_info.value.business_name // ((.business_info.value.id // .business_info.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.business_info.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ],
                                              [
                                                "folder",
                                                "Office Address",
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.business_info.value.sole_proprietorship_office_address // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                      "office_address"
                                                    ],
                                                    [
                                                      [
                                                        "folder",
                                                        {:jq, "(\"OfficeAddress_\" + (.office_address.value.address_type // (.office_address.value.city // ((.office_address.value.id // .office_address.idx)|tostring))))"},
                                                        [
                                                          [
                                                            "for_each",
                                                            [
                                                              {:jq, "[.office_address.value.attachments // {} | to_entries[] | .value]"},
                                                              "attachment"
                                                            ],
                                                            [["download_attachment", {:jq, ".attachment"}]]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "Credit Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.sole_prop.value.sole_proprietorship_credit_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "credit"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"Credit_\" + (.credit.value.credit_bureau // ((.credit.value.id // .credit.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.credit.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ],
                                              [
                                                "folder",
                                                "Existing Loans",
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.credit.value.sole_proprietorship_existing_loans // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                      "existing_loan"
                                                    ],
                                                    [
                                                      [
                                                        "folder",
                                                        {:jq, "(\"ExistingLoan_\" + (.existing_loan.value.lender_name // ((.existing_loan.value.id // .existing_loan.idx)|tostring)))"},
                                                        [
                                                          [
                                                            "for_each",
                                                            [
                                                              {:jq, "[.existing_loan.value.attachments // {} | to_entries[] | .value]"},
                                                              "attachment"
                                                            ],
                                                            [["download_attachment", {:jq, ".attachment"}]]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "Verification Details",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.sole_prop.value.sole_proprietorship_verification_details // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "verification"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"Verification_\" + (.verification.value.type_of_verification // ((.verification.value.id // .verification.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.verification.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "Financial Info",
                                    [
                                      [
                                        "folder",
                                        "Salary",
                                        [
                                          [
                                            "for_each",
                                            [
                                              {:jq, "[.sole_prop.value.sole_proprietorship_financial_info.sole_proprietorship_salary // [] | to_entries[] | {idx: .key, value: .value}]"},
                                              "salary"
                                            ],
                                            [
                                              [
                                                "folder",
                                                {:jq, "(\"Salary_\" + (.salary.value.income_document // ((.salary.value.id // .salary.idx)|tostring)))"},
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.salary.value.attachments // {} | to_entries[] | .value]"},
                                                      "attachment"
                                                    ],
                                                    [["download_attachment", {:jq, ".attachment"}]]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ],
                                      [
                                        "folder",
                                        "ITR and Financials",
                                        [
                                          [
                                            "for_each",
                                            [
                                              {:jq, "[.sole_prop.value.sole_proprietorship_financial_info.sole_proprietorship_itr_and_financials // [] | to_entries[] | {idx: .key, value: .value}]"},
                                              "itr"
                                            ],
                                            [
                                              [
                                                "folder",
                                                {:jq, "(\"ITRAndFinancials_\" + (.itr.value.financial_year // (.itr.value.finance_type // ((.itr.value.id // .itr.idx)|tostring))))"},
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.itr.value.attachments // {} | to_entries[] | .value]"},
                                                      "attachment"
                                                    ],
                                                    [["download_attachment", {:jq, ".attachment"}]]
                                                  ],
                                                  [
                                                    "folder",
                                                    "Assets",
                                                    [
                                                      [
                                                        "for_each",
                                                        [
                                                          {:jq, "[.itr.value.sole_proprietorship_assets // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                          "asset"
                                                        ],
                                                        [
                                                          [
                                                            "folder",
                                                            {:jq, "(\"Asset_\" + (.asset.value.name // ((.asset.value.id // .asset.idx)|tostring)))"},
                                                            [
                                                              [
                                                                "for_each",
                                                                [
                                                                  {:jq, "[.asset.value.attachments // {} | to_entries[] | .value]"},
                                                                  "attachment"
                                                                ],
                                                                [["download_attachment", {:jq, ".attachment"}]]
                                                              ]
                                                            ]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ],
                                                  [
                                                    "folder",
                                                    "Liabilities",
                                                    [
                                                      [
                                                        "for_each",
                                                        [
                                                          {:jq, "[.itr.value.sole_proprietorship_liabilities // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                          "liability"
                                                        ],
                                                        [
                                                          [
                                                            "folder",
                                                            {:jq, "(\"Liability_\" + (.liability.value.name // ((.liability.value.id // .liability.idx)|tostring)))"},
                                                            [
                                                              [
                                                                "for_each",
                                                                [
                                                                  {:jq, "[.liability.value.attachments // {} | to_entries[] | .value]"},
                                                                  "attachment"
                                                                ],
                                                                [["download_attachment", {:jq, ".attachment"}]]
                                                              ]
                                                            ]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ],
                                                  [
                                                    "folder",
                                                    "Income Sources",
                                                    [
                                                      [
                                                        "for_each",
                                                        [
                                                          {:jq, "[.itr.value.sole_proprietorship_income_sources // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                          "income_source"
                                                        ],
                                                        [
                                                          [
                                                            "folder",
                                                            {:jq, "(\"IncomeSource_\" + (.income_source.value.name // ((.income_source.value.id // .income_source.idx)|tostring)))"},
                                                            [
                                                              [
                                                                "for_each",
                                                                [
                                                                  {:jq, "[.income_source.value.attachments // {} | to_entries[] | .value]"},
                                                                  "attachment"
                                                                ],
                                                                [["download_attachment", {:jq, ".attachment"}]]
                                                              ]
                                                            ]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ],
                                      [
                                        "folder",
                                        "Bank Accounts",
                                        [
                                          [
                                            "for_each",
                                            [
                                              {:jq, "[.sole_prop.value.sole_proprietorship_financial_info.sole_proprietorship_bank_accounts // [] | to_entries[] | {idx: .key, value: .value}]"},
                                              "bank_account"
                                            ],
                                            [
                                              [
                                                "folder",
                                                {:jq, "(\"BankAccount_\" + (.bank_account.value.bank_name // ((.bank_account.value.id // .bank_account.idx)|tostring)))"},
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.bank_account.value.attachments // {} | to_entries[] | .value]"},
                                                      "attachment"
                                                    ],
                                                    [["download_attachment", {:jq, ".attachment"}]]
                                                  ],
                                                  [
                                                    "folder",
                                                    "Banking Analysis",
                                                    [
                                                      [
                                                        "for_each",
                                                        [
                                                          {:jq, "[.bank_account.value.sole_proprietorship_banking_analysis // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                          "analysis"
                                                        ],
                                                        [
                                                          [
                                                            "folder",
                                                            {:jq, "(\"Analysis_\" + ((.analysis.value.id // .analysis.idx)|tostring))"},
                                                            [
                                                              [
                                                                "for_each",
                                                                [
                                                                  {:jq, "[.analysis.value.attachments // {} | to_entries[] | .value]"},
                                                                  "attachment"
                                                                ],
                                                                [["download_attachment", {:jq, ".attachment"}]]
                                                              ]
                                                            ]
                                                          ],
                                                          [
                                                            "folder",
                                                            "Breakdowns",
                                                            [
                                                              [
                                                                "for_each",
                                                                [
                                                                  {:jq, "[.analysis.value.sole_proprietorship_banking_analysis_breakdowns // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                                  "breakdown"
                                                                ],
                                                                [
                                                                  [
                                                                    "folder",
                                                                    {:jq, "(\"Breakdown_\" + ((.breakdown.value.statement_from // (.breakdown.value.id // .breakdown.idx))|tostring))"},
                                                                    [
                                                                      [
                                                                        "for_each",
                                                                        [
                                                                          {:jq, "[.breakdown.value.attachments // {} | to_entries[] | .value]"},
                                                                          "attachment"
                                                                        ],
                                                                        [["download_attachment", {:jq, ".attachment"}]]
                                                                      ]
                                                                    ]
                                                                  ]
                                                                ]
                                                              ]
                                                            ]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ],
                                      [
                                        "folder",
                                        "Other Income and Expenses",
                                        [
                                          [
                                            "for_each",
                                            [
                                              {:jq, "[.sole_prop.value.sole_proprietorship_financial_info.sole_proprietorship_other_income_and_expenses // [] | to_entries[] | {idx: .key, value: .value}]"},
                                              "other_income"
                                            ],
                                            [
                                              [
                                                "folder",
                                                {:jq, "(\"OtherIncome_\" + (.other_income.value.income_source // ((.other_income.value.id // .other_income.idx)|tostring)))"},
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.other_income.value.attachments // {} | to_entries[] | .value]"},
                                                      "attachment"
                                                    ],
                                                    [["download_attachment", {:jq, ".attachment"}]]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            "for_each",
                            [
                              {:jq, "[.application.partnership_firms // [] | to_entries[] | {idx: .key, value: .value}]"},
                              "partnership_firm"
                            ],
                            [
                              [
                                "folder",
                                {:jq, "((.partnership_firm.value.name // (\"PartnershipFirm_\" + ((.partnership_firm.value.id // .partnership_firm.idx)|tostring))) + \"_\" + (.partnership_firm.value.applicant_type // \"partnership_firm\"))"},
                                [
                                  [
                                    "folder",
                                    "Partnership Firm KYC Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.partnership_firm.value.partnership_firm_kyc_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "pf_kyc"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"PFKYC_\" + (.pf_kyc.value.document_type // ((.pf_kyc.value.id // .pf_kyc.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.pf_kyc.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "Partnership Firm Business Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.partnership_firm.value.partnership_firm_business_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "pf_business_info"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"PFBusinessInfo_\" + (.pf_business_info.value.business_name // ((.pf_business_info.value.id // .pf_business_info.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.pf_business_info.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ],
                                              [
                                                "folder",
                                                "Office Address",
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.pf_business_info.value.partnership_firm_business_info_office_address // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                      "pf_office_address"
                                                    ],
                                                    [
                                                      [
                                                        "folder",
                                                        {:jq, "(\"PFOfficeAddress_\" + (.pf_office_address.value.address_type // (.pf_office_address.value.city // ((.pf_office_address.value.id // .pf_office_address.idx)|tostring))))"},
                                                        [
                                                          [
                                                            "for_each",
                                                            [
                                                              {:jq, "[.pf_office_address.value.attachments // {} | to_entries[] | .value]"},
                                                              "attachment"
                                                            ],
                                                            [["download_attachment", {:jq, ".attachment"}]]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    "folder",
                                    "Partnership Firm Credit Info",
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.partnership_firm.value.partnership_firm_credit_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                          "pf_credit"
                                        ],
                                        [
                                          [
                                            "folder",
                                            {:jq, "(\"PFCredit_\" + (.pf_credit.value.credit_bureau // ((.pf_credit.value.id // .pf_credit.idx)|tostring)))"},
                                            [
                                              [
                                                "for_each",
                                                [
                                                  {:jq, "[.pf_credit.value.attachments // {} | to_entries[] | .value]"},
                                                  "attachment"
                                                ],
                                                [["download_attachment", {:jq, ".attachment"}]]
                                              ],
                                              [
                                                "folder",
                                                "Existing Loans",
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.pf_credit.value.partnership_firm_existing_loans // [] | to_entries[] | {idx: .key, value: .value}]"},
                                                      "pf_existing_loan"
                                                    ],
                                                    [
                                                      [
                                                        "folder",
                                                        {:jq, "(\"PFExistingLoan_\" + (.pf_existing_loan.value.lender_name // ((.pf_existing_loan.value.id // .pf_existing_loan.idx)|tostring)))"},
                                                        [
                                                          [
                                                            "for_each",
                                                            [
                                                              {:jq, "[.pf_existing_loan.value.attachments // {} | to_entries[] | .value]"},
                                                              "attachment"
                                                            ],
                                                            [["download_attachment", {:jq, ".attachment"}]]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            "folder",
                            "Property Info",
                            [
                              [
                                "for_each",
                                [
                                  {:jq, "[.application.property_info // [] | to_entries[] | {idx: .key, value: .value}]"},
                                  "property"
                                ],
                                [
                                  [
                                    "folder",
                                    {:jq, "(\"Property_\" + (.property.value.property_type // ((.property.value.id // .property.idx)|tostring)))"},
                                    [
                                      [
                                        "for_each",
                                        [
                                          {:jq, "[.property.value.attachments // {} | to_entries[] | .value]"},
                                          "attachment"
                                        ],
                                        [["download_attachment", {:jq, ".attachment"}]]
                                      ],
                                      [
                                        "folder",
                                        "Borrower Property Shares",
                                        [
                                          [
                                            "for_each",
                                            [
                                              {:jq, "[.property.value.borrower_property_shares // [] | to_entries[] | {idx: .key, value: .value}]"},
                                              "share"
                                            ],
                                            [
                                              [
                                                "folder",
                                                {:jq, "(\"Share_\" + (.share.value.name // ((.share.value.id // .share.idx)|tostring)))"},
                                                [
                                                  [
                                                    "for_each",
                                                    [
                                                      {:jq, "[.share.value.attachments // {} | to_entries[] | .value]"},
                                                      "attachment"
                                                    ],
                                                    [["download_attachment", {:jq, ".attachment"}]]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ]
                        ],
                        []
                      ]
                    ],
                    [ttl_minutes: 15]
                  ]
              }
            ]
          ]
        ]
      ]
    ]
  end
end
application_stage_export_encoded = application_stage_export_ast |> Macro.to_string() |> Base.encode64()

full_application_export_ast = quote do
  fn application, user ->
    export_template_folder = [
      "folder",
      "Export Templates",
      [
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Application Form.docx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["convert_to_pdf", {:jq, ".output"}],
                ["rename", {:jq, ".output"}, "Application Form.pdf"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Loan Docs.docx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["convert_to_pdf", {:jq, ".output"}],
                ["rename", {:jq, ".output"}, "Loan Docs.pdf"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"MODT.docx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["convert_to_pdf", {:jq, ".output"}],
                ["rename", {:jq, ".output"}, " MODT.pdf"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Query.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Query.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "((.application.companies // .companies // []) | if type == \"array\" then . else (to_entries | map(.value)) end | length) as $n | (if .application then .application else . end) as $app | if $n > 0 then [$app.product.export_application_templates // {} | to_entries[] | .value | select((.client_name == \"Companies_export_template.xlsx\") or (.client_name == \"Company_export_template.xlsx\"))] else [] end"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Companies_export_template.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "((.application.sole_proprietorships // .sole_proprietorships // []) | if type == \"array\" then . else (to_entries | map(.value)) end | length) as $n | (if .application then .application else . end) as $app | if $n > 0 then [$app.product.export_application_templates // {} | to_entries[] | .value | select((.client_name == \"SoleProp__Export_Template.xlsx\") or (.client_name == \"SoleProp_Export_Template.xlsx\"))] else [] end"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "SoleProp_Export_Template.xlsx"]
              ]
            ]
          ]
        ],
        [
          "for_each",
          [
            {:jq, "((.application.partnership_firms // .partnership_firms // []) | if type == \"array\" then . else (to_entries | map(.value)) end | length) as $n | (if .application then .application else . end) as $app | if $n > 0 then [$app.product.export_application_templates // {} | to_entries[] | .value | select((.client_name == \"Partnership_Export_Template.xlsx\") or (.client_name == \"Partnership_export_template.xlsx\"))] else [] end"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Partnership_Export_Template.xlsx"]
              ]
            ]
          ]
        ]
      ]
    ]
    default_zip_name = {:jq, "\"\\(.application.primary_borrower)_\\(.application.id).zip\""}
    base_cfg = Dash.Automation.Helpers.DocumentExportHelper.export_documents_config(application, user, [])
    # Prepend Export Templates to zip items; work with any structure that has ["zip", name, items]
    prepend_export_templates = fn
      ["zip", zip_name, zip_items] when is_list(zip_items) ->
        existing = Enum.reject(zip_items, fn
          ["folder", "Export Templates" | _] -> true
          ["folder", "Exported Templates" | _] -> true
          _ -> false
        end)
        ["zip", zip_name, [export_template_folder | existing]]
      other ->
        other
    end
    walk_prepend = fn
      walk, ["zip", zip_name, zip_items] when is_list(zip_items) ->
        prepend_export_templates.(["zip", zip_name, zip_items])
      walk, [h | t] ->
        [walk.(walk, h) | Enum.map(t, &walk.(walk, &1))]
      _, term ->
        term
    end
    export_documents_config =
      cond do
        is_nil(base_cfg) ->
          ["download_link", [["zip", default_zip_name, [export_template_folder]]]]
        is_list(base_cfg) ->
          updated = walk_prepend.(walk_prepend, base_cfg)
          # If walk didn't find a zip, try get_in fallback
          zip_items = get_in(updated, [Access.at(1), Access.at(0), Access.at(2)])
          if is_list(zip_items) and length(zip_items) > 0 and hd(zip_items) == export_template_folder do
            updated
          else
            zip_items_fallback = get_in(base_cfg, [Access.at(1), Access.at(0), Access.at(2)])
            if is_list(zip_items_fallback) do
              existing = Enum.reject(zip_items_fallback, fn
                ["folder", "Export Templates" | _] -> true
                ["folder", "Exported Templates" | _] -> true
                _ -> false
              end)
              put_in(base_cfg, [Access.at(1), Access.at(0), Access.at(2)], [export_template_folder | existing])
            else
              ["download_link", [["zip", default_zip_name, [export_template_folder]]]]
            end
          end
        true ->
          ["download_link", [["zip", default_zip_name, [export_template_folder]]]]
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
              "Complete application export with all documents (Application Exports, attachments, Loan Requirement, Loan Application Fees, Vehicle Info, Workflow Details, Messages, Queries, Property Info, Sanction Details, Disbursal Details, Companies, Partnership Firms, Sole Proprietorships).",
              [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
            ],
            [
              "live_component",
              %{
                module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                id: "full-export-#{application.id}-#{Ecto.UUID.generate()}",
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

# CAM PDF Extraction (Build 1) — embed the uploaded `cam-pdf-extraction-v2demo` DAG
# workflow in the CAM Extraction task.
#
# Prerequisite: product workflow row with stub "cam-pdf-extraction-v2demo" (upload
# Sarvam Workflow/cam_pdf_extraction_workflow.exs with that stub).
#
# Pattern mirrors Downloads UDC KYC verification / WORKFLOW_CONFIGS §9:
# resolve-or-create ONE run per application. Operator uploads 1–2 CAM PDF
# parts on the application (FOS attachment UI), then this task passes their
# exact attachment keys as cam_attachment_ids for a single multi-file Sarvam job.
#
# Inputs:
#   %{"application_id" => application.id,
#     "cam_attachment_ids" => [exact keys…]}  # length 1 or 2
#
# PDF selection rules:
#   1. Prefer PDFs whose client_name ends with a page range (e.g. …-1-10.pdf);
#      if 1–2 match, pass them sorted by page_from.
#   2. Else if exactly one PDF exists on the application, pass that key.
#   3. Else show operator guidance (do not create empty / multi-tab runs).
#
# NOTE: only plain functions inside (no Ecto.Query macros) — body is decoded
# and eval'd at render time where macro imports are not in scope.
cam_extraction_ast =
  quote do
    fn application, user ->
      orchestrator = Dash.Automation.Workflows.Orchestrator
      opts = [orchestrator: orchestrator]
      workflow_stub = "cam-pdf-extraction-v2demo"

      app =
        try do
          Dash.Applications.get_application!(application.id)
        rescue
          _ -> application
        end

      attachments =
        Map.get(app, :attachments) || Map.get(app, "attachments") || %{}

      file_field = fn info, key ->
        info = info || %{}

        atom_key =
          try do
            String.to_existing_atom(to_string(key))
          rescue
            _ -> nil
          end

        Map.get(info, key) ||
          Map.get(info, to_string(key)) ||
          (atom_key && Map.get(info, atom_key))
      end

      is_pdf? = fn info ->
        ct = String.downcase(to_string(file_field.(info, "content_type") || ""))
        name = String.downcase(to_string(file_field.(info, "client_name") || ""))
        String.contains?(ct, "pdf") or String.ends_with?(name, ".pdf")
      end

      parse_page_range = fn filename ->
        name = to_string(filename || "")

        case Regex.run(~r/(?:pages[-_])?(\d+)[-_](\d+)\.pdf\z/i, name) do
          [_, from_s, to_s] ->
            {from, _} = Integer.parse(from_s)
            {to, _} = Integer.parse(to_s)
            {:ok, from, to}

          _ ->
            :error
        end
      end

      # Exact attachment keys that point at PDFs (display uses client_name only).
      pdf_entries =
        attachments
        |> Enum.reduce([], fn {key, info}, acc ->
          if is_map(info) and is_pdf?.(info) do
            att_key = to_string(key)
            filename = to_string(file_field.(info, "client_name") || att_key)
            [{att_key, filename} | acc]
          else
            acc
          end
        end)
        |> Enum.reverse()

      ranged_entries =
        pdf_entries
        |> Enum.reduce([], fn {att_key, filename}, acc ->
          case parse_page_range.(filename) do
            {:ok, from, to} ->
              [{att_key, filename, from, to} | acc]

            :error ->
              acc
          end
        end)
        |> Enum.reverse()

      cam_ids_result =
        cond do
          length(ranged_entries) in 1..2 ->
            ordered =
              ranged_entries
              |> Enum.sort_by(fn {_k, _f, from, _to} -> from end)
              |> Enum.map(fn {k, _f, _from, _to} -> k end)

            {:ok, ordered}

          length(pdf_entries) == 1 ->
            [{att_key, _filename}] = pdf_entries
            {:ok, [att_key]}

          pdf_entries == [] ->
            {:error, :none}

          true ->
            {:error, :ambiguous}
        end

      body =
        case cam_ids_result do
          {:error, :none} ->
            [
              "text",
              "No PDF found under Application attachments. Upload the CAM as one or two PDF parts on the application in FOS (name splits like CAM-1-10.pdf and CAM-11-16.pdf), then reopen this task."
            ]

          {:error, :ambiguous} ->
            [
              "text",
              "Multiple PDFs on the application but not a clear CAM set. Keep only the CAM part(s) on the application, or name 1–2 PDF parts with page ranges (e.g. CAM-1-10.pdf and CAM-11-16.pdf), then reopen this task."
            ]

          {:ok, cam_attachment_ids} ->
            app_id = to_string(app.id)
            run_stub = "cam-pdf-" <> app_id

            resolved =
              case orchestrator.get_latest_run(workflow_stub, app.id, run_stub, opts) do
                {:ok, run} ->
                  {:ok, run}

                _ ->
                  orchestrator.create_workflow_run(
                    %{
                      workflow_stub: workflow_stub,
                      application_id: app.id,
                      stub: run_stub,
                      inputs: %{
                        "application_id" => app.id,
                        "cam_attachment_ids" => cam_attachment_ids
                      },
                      instance: orchestrator.local_instance_id()
                    },
                    opts
                  )
              end

            case resolved do
              {:ok, run} ->
                {:ok, ui_module} = orchestrator.ui_component(run.id, opts)

                [
                  "live_component",
                  %{
                    module: ui_module,
                    id: "cam-pdf-" <> app_id <> "-" <> to_string(run.id),
                    workflow_run_id: run.id,
                    orchestrator: orchestrator,
                    application: app,
                    current_user: user,
                    workflow_name: "CAM PDF Extraction"
                  }
                ]

              {:error, reason} ->
                [
                  "text",
                  "CAM PDF Extraction workflow unavailable (stub \"" <>
                    workflow_stub <> "\"): " <> inspect(reason) <>
                    ". Upload cam_pdf_extraction_workflow.exs with stub cam-pdf-extraction-v2demo."
                ]
            end
        end

      [["cam-pdf-extraction-v2demo", ["text", "CAM PDF Extraction"], body]]
    end
  end

cam_extraction_encoded = cam_extraction_ast |> Macro.to_string() |> Base.encode64()

# E2m CAM extraction runs beside the existing Digitise + Chat workflow. It
# accepts one unsplit CAM PDF; the workflow counts and splits it internally.
# Prerequisite: upload Sarvam Workflow/cam_pdf_extraction_e2m_workflow.exs with
# workflow stub "cam-pdf-extraction-e2m".
cam_extraction_e2m_ast =
  quote do
    fn application, user ->
      orchestrator = Dash.Automation.Workflows.Orchestrator
      opts = [orchestrator: orchestrator]
      workflow_stub = "cam-pdf-extraction-e2m"

      app =
        try do
          Dash.Applications.get_application!(application.id)
        rescue
          _ -> application
        end

      attachments = Map.get(app, :attachments) || Map.get(app, "attachments") || %{}

      file_field = fn info, key ->
        atom_key =
          try do
            String.to_existing_atom(to_string(key))
          rescue
            _ -> nil
          end

        Map.get(info || %{}, key) ||
          Map.get(info || %{}, to_string(key)) ||
          (atom_key && Map.get(info || %{}, atom_key))
      end

      pdf_entries =
        Enum.reduce(attachments, [], fn {key, info}, acc ->
          content_type =
            String.downcase(to_string(file_field.(info, "content_type") || ""))

          filename = to_string(file_field.(info, "client_name") || key)
          filename_downcase = String.downcase(filename)

          if is_map(info) and
               (String.contains?(content_type, "pdf") or
                  String.ends_with?(filename_downcase, ".pdf")) do
            [%{"attachment_id" => to_string(key), "filename" => filename} | acc]
          else
            acc
          end
        end)
        |> Enum.reverse()

      cam_named =
        Enum.filter(pdf_entries, fn entry ->
          filename = String.downcase(Map.get(entry, "filename") || "")
          String.contains?(filename, "cam") and
            not String.starts_with?(filename, "cam_e2m_")
        end)

      selected =
        cond do
          length(cam_named) == 1 -> {:ok, List.first(cam_named)}
          length(pdf_entries) == 1 -> {:ok, List.first(pdf_entries)}
          pdf_entries == [] -> {:error, :none}
          true -> {:error, :ambiguous}
        end

      body =
        case selected do
          {:error, :none} ->
            [
              "text",
              "No CAM PDF was found in Application attachments. Upload one complete, unsplit CAM PDF and reopen this task."
            ]

          {:error, :ambiguous} ->
            [
              "text",
              "More than one possible CAM PDF was found. Keep one complete CAM PDF or ensure exactly one PDF filename contains CAM, then reopen this task. E2m performs its own 10-page splitting."
            ]

          {:ok, selected_pdf} ->
            app_id = to_string(app.id)
            run_stub = "cam-pdf-e2m-" <> app_id

            resolved =
              case orchestrator.get_latest_run(workflow_stub, app.id, run_stub, opts) do
                {:ok, run} ->
                  {:ok, run}

                _ ->
                  orchestrator.create_workflow_run(
                    %{
                      workflow_stub: workflow_stub,
                      application_id: app.id,
                      stub: run_stub,
                      inputs: %{
                        "application_id" => app.id,
                        "cam_attachment_ids" => [Map.get(selected_pdf, "attachment_id")]
                      },
                      instance: orchestrator.local_instance_id()
                    },
                    opts
                  )
              end

            case resolved do
              {:ok, run} ->
                {:ok, ui_module} = orchestrator.ui_component(run.id, opts)

                [
                  "live_component",
                  %{
                    module: ui_module,
                    id: "cam-pdf-e2m-" <> app_id <> "-" <> to_string(run.id),
                    workflow_run_id: run.id,
                    orchestrator: orchestrator,
                    application: app,
                    current_user: user,
                    workflow_name: "CAM PDF Extraction — E2m"
                  }
                ]

              {:error, reason} ->
                [
                  "text",
                  "E2m CAM workflow unavailable (stub \"" <>
                    workflow_stub <> "\"): " <> inspect(reason) <>
                    ". Upload cam_pdf_extraction_e2m_workflow.exs with stub cam-pdf-extraction-e2m."
                ]
            end
        end

      [["cam-pdf-extraction-e2m", ["text", "CAM PDF Extraction — E2m"], body]]
    end
  end

cam_extraction_e2m_encoded =
  cam_extraction_e2m_ast |> Macro.to_string() |> Base.encode64()

stages = [
  ["Application Creation", []],

  ["CAM Creation", [
#    [0, "cam_extraction**", "CAM Extraction", "Extract the CAM details from the application.", "data_capture", ["maker:role:maker_role"], [["CAM Extraction (E2m)", cam_extraction_e2m_encoded], ["Application Overview", application_overview_encoded]], [], "1d"],
    [1, "create_sp**", "Enter Borrower Details & Loan Requirement", "Capture all applicant and co-applicant details, including address and family information & Enter loan requirement details such as loan amount, tenure, interest rate, etc.", "data_capture", ["maker:role:maker_role"], [["Borrower Details", create_sole_prop_encoded], ["Family members Info", sole_prop_dependent_info_encoded], ["Loan Requirement", loan_requirements_encoded]], [], "1d"],
    [2, "complete_sp_kyc**", "KYC/KYB Details", "Upload KYC, business KYC (BKYC), ownership proof(ebill, gas bill etc), and affidavits of Applicant and Co - applicants.", "data_capture", ["maker:role:maker_role"], [["KYC/KYB", complete_sp_kyc_encoded]], [], "1d"],
    [3, "manage_sp_business_info**", "Enter Business Information", "Update business details such as incorporation date, industry, business type and provided documents.", "data_capture", ["maker:role:maker_role"], [["Business Details", sole_prop_business_info_encoded], ["Business Address", sole_prop_office_address_encoded]], [], "1d"],
    [4, "collect_sp_credit_and_loans**", "Credit information including existing loans", "Verify credit bureau information, scores, and consents for each applicant. Validate all active obligation details as reflected in the bureau report to compute total liabilities for each applicant.", "assessment", ["maker:role:maker_role"], [["Credit Information", sole_prop_credit_info_encoded], ["Existing Loans", sole_prop_existing_loans_encoded]], [], "1d"],
    [5, "collect_and_analyze_sp_banking**", "Banking Statement Analysis", "Capture bank account details for applicant and co-applicant. Capture details from bank statement analysis, including statement date, ABB, EMI debits and cheque bounce details if any.", "assessment", ["maker:role:maker_role"], [["Banking Details", sole_prop_bank_info_encoded], ["Banking Analysis", sole_prop_banking_analysis_encoded], ["Initiate BSA", scoreme_bsa_analysis_encoded]], [], "1d"],
    [6, "manage_sp_verification**", "Field Verification Details", "Validate verification information from PD report.", "validation", ["maker:role:maker_role"], [["Verification Details", sole_prop_verification_details_encoded]], [], "1d"],
    [7, "manage_sp_financials**", "Capture Financial Documents", "In ITR & financial please enter finance type also if documents are available, enter financial data. Capture key details such as turnover, net profit, and margins. Record assets, liabilities, and net worth", "assessment", ["maker:role:maker_role"], [["Assessment Type and Year", sole_prop_itr_financials_encoded], ["Salary", sole_proprietorship_salary_encoded], ["Assets", sole_prop_assets_encoded], ["Liabilities", sole_prop_liabilities_encoded]], [], "1d"],
    [8, "validate_income_assessment**", "Income Assessment Validation", "Enter details in section accoridng to the required income assessment, i.e mention business credits as per banking analysis, kaccha bills amount as per purchase/sales bills and PD details as per PD report.", "validation", ["maker:role:maker_role"], [["Business Credits ", sole_prop_banking_analysis_breakdowns_encoded], ["3 Months Avg Bills", sole_prop_other_income_and_expenses_encoded], ["PD Income Assesment", sole_prop_income_sources_encoded]], [], "1d"],
    [9, "upload_lt_report**", "Upload L&T report", "In this task, originator to upload legal and technical and fill all property details on DASH, this will be refelecting in property section on dash ", "data_capture", ["maker:role:maker_role"], [["Property Info", property_info_encoded], ["Borrower Property share", borrower_property_share_encoded]], [], "1d"],
    [10, "deviation_and_sanction_conditions", "Enter Deviation and Sanction Conditions Request", "In case of any Deviations and Sanction conditions, Please raise a query with the details", "documentation", ["maker:role:maker_role"], [], [], "1d"],
    [11, "application_form_esign**", "Application Form E-Sign", "After all mandatory details and documents are uploaded, e-signature for application form will be initiated. Ensure photo of applicant & co-applicant are uploaded with name photo.pdf in overview section ", "documentation", ["maker:role:maker_role"], [["Application Form Esign", esign_actions_encoded],["Application Export", application_stage_export_encoded]], ["create_sp", "complete_sp_kyc", "manage_sp_business_info", "collect_sp_credit_and_loans", "collect_and_analyze_sp_banking", "manage_sp_verification"], "1d"]
  ]],

  ["Lender Credit Review and Approval", [
    [0, "credit_review**", "Credit Review", "Review all application details and raise queries for any discrepancies or clarifications.", "verification", ["maker:role:maker_role"], [["Borrower Details", create_sole_prop_encoded], ["Family members Info", sole_prop_dependent_info_encoded], ["Loan Requirement", loan_requirements_encoded], ["KYC/KYB", complete_sp_kyc_encoded], ["Business Details", sole_prop_business_info_encoded], ["Business Address", sole_prop_office_address_encoded], ["Credit Information", sole_prop_credit_info_encoded], ["Existing Loans", sole_prop_existing_loans_encoded], ["Banking Details", sole_prop_bank_info_encoded], ["Banking Analysis", sole_prop_banking_analysis_encoded], ["Verification Details", sole_prop_verification_details_encoded], ["Assessment Type and Year", sole_prop_itr_financials_encoded], ["Salary", sole_proprietorship_salary_encoded], ["Assets", sole_prop_assets_encoded], ["Liabilities", sole_prop_liabilities_encoded], ["Business Credits ", sole_prop_banking_analysis_breakdowns_encoded], ["3 Months Avg Bills", sole_prop_other_income_and_expenses_encoded], ["PD Income Assesment", sole_prop_income_sources_encoded]], [], "1d"],
    [1, "deviation_review**", "Deviation Review and Approval", "Validate and approve the credit deviations / sanction conditions mentioned in the query.", "documentation", ["maker:role:maker_role"], [], ["credit_review"], "1d"]
  ]],

  ["Property Docs Review", [
    [0, "property_inspect", "Property Inspection", "Conduct detailed property inspection including physical verification of property boundaries, construction quality assessment, and documentation of property condition", "verification", ["maker:role:maker_role"], [["Property Info", property_info_encoded]], [], "1d"],
    [1, "legal_verify", "Legal Verification", "Verify property title, ownership documents, encumbrance certificate, and legal clearances", "verification", ["maker:role:maker_role"], [["Property Info", property_info_encoded]], [], "1d"],
    [2, "valuation_report", "Valuation Report", "Prepare detailed property valuation report with market value assessment", "assessment", ["maker:role:maker_role"], [["Property Info", property_info_encoded], ["Borrower Property share", borrower_property_share_encoded]], [], "1d"],
    [3, "collateral_approve", "Collateral Approval", "Approve property as collateral based on legal and technical evaluation results", "validation", ["maker:role:maker_role"], [["Property Info", property_info_encoded], ["Borrower Property share", borrower_property_share_encoded]], [], "1d"]
  ]],

  ["Document Generation", [
    [0, "capture_sanction_and_disbursal**", "Capture Sanction Details", "Capture the sanction details for the loan. Add all the sanction documents after e-signing is done.", "documentation", ["maker:role:maker_role"], [["Sanction Details", sanction_details_encoded], ["Loan Application Fees", loan_application_fee_encoded], ["Total Deductions", disbursal_esign_encoded]], [], "1d"],
    # [2, "verify_kyc**", "Verify KYC Documents", "Ensure all KYC documents are self-attested and other docs to be validated post-sanction before disbursal processing.", "assessment", ["maker:role:maker_role"], [["KYC/KYB", complete_sp_kyc_encoded]], ["capture_sanction_and_disbursal"], "2d"],
    [1, "enach", "E-NACH Setup", "Export the E-Nach excel Template and raise the mandate request through query workflow.", "documentation", ["maker:role:maker_role"], [], [], "1d"],
    [2, "esign**", "E-Sign", "Trigger the e-signature request to applicants through the query workflow for digital execution of loan documents.", "documentation", ["maker:role:maker_role"], [["KFS Esign", kfs_esign_actions_encoded]], [], "2d"],
    [3, "disbursement_documents**", "Disbursement Documents and Data Migration", "1) Confirm that all KYC documents are self-attested. 2) Export the Data Template. 3) Verify the documents against the checklist and upload them as a single ZIP file for review by the ABC CAD team.", "documentation", ["maker:role:maker_role"], [["Sanction Document Checklist Summary", sanction_details_encoded]], ["esign"], "1d"]
  ]],

  ["MODT Process", [
    [0, "legal_report", "Legal Report Submission", "Prepare & Submit legal report for the property", "documentation", ["maker:role:maker_role"], [], []],
    [1, "technical_report", "Technical Report Submission", "Prepare & Submit technical report for the property", "documentation", ["maker:role:maker_role"], [], []],
    [2, "modt_prepare", "Prepare MODT Documents", "Prepare all MODT related documents including mortgage deed and property documentation", "documentation", ["maker:role:maker_role"], [], []],
    [3, "modt_validate", "Validate MODT", "Validate MODT documents for legal compliance and accuracy", "validation", ["maker:role:maker_role"], [], []],
  ]],

  ["Disbursement", [
    [0, "capture_disbursal_details**", "Disbursement", "Capture and Verify the disbursal details such as amount, date, mode, and account information.", "assessment", ["maker:role:maker_role"], [["Disbursal Details", disbursal_details_encoded]], [], "1d"],
    [1, "post_disbursal_documents**", "Post Disbursal Documents", "Dispatch physical copies of all post-disbursal documents to the lender for record-keeping and compliance.", "validation", ["maker:role:maker_role"], [["Disbursal Details", disbursal_details_encoded],["Application Export", full_application_export_encoded]], ["capture_disbursal_details"], "1d"]
  ]]
]
# Set uds to empty map for compatibility
uds = %{}
udf = %{}
#UDF creations


sole_proprietorship_other_income_and_expenses = %{
  "sole_proprietorship_other_income_and_expenses" => [
    %{"name" => "Annual Turnover", "type" => "text"},
    %{"name" => "Month 1 Revenue", "type" => "text"},
    %{"name" => "Month 2 Revenue", "type" => "text"},
    %{"name" => "Month 3 Revenue", "type" => "text"},
    %{"name" => "Business Name", "type" => "text"},
    # Note: "Annual Turnover*" overlaps with "Annual Turnover" (different asterisk marking) - not added
  ]
}


sole_proprietorship_personal_expenses_udf = %{
  "sole_proprietorship_personal_expenses" => [
    %{"name" => "Life Insurance", "type" => "text"},
    %{"name" => "Health Insurance", "type" => "text"},
    %{"name" => "Vehicle Insurance", "type" => "text"},
    %{"name" => "Chit fund", "type" => "text"},
    %{"name" => "Electricity", "type" => "text"},
    %{"name" => "Groceries", "type" => "text"},
  ]
}

sole_proprietorship_salary_udf = %{
  "sole_proprietorship_salary" => [
    %{"name" => "Employer Name", "type" => "text"},
    %{"name" => "Job Title", "type" => "text"},
  ]
}

sole_proprietorship_verification_details_udf = %{
  "sole_proprietorship_verification_details" => [
    # %{"name" => "Native", "type" => "text"},
    %{"name" => "Stability (Months)", "type" => "text"},
  ]
}

sole_proprietorship_kyc_info_udf = %{
  "sole_proprietorship_kyc_info" => [
    %{"name" => "Self Attested", "type" => "options", "prompt" => "Select Status", "options" => ["Yes", "No"]},
  ]
}
sole_proprietorship = %{
  "sole_proprietorships" => [
    %{"name" => "Personal & Family Info", "type" => "text"},
    %{"name" => "Property Owner", "type" => "boolean"},
    %{"name" => "Occupation**", "type" => "options", "prompt" => "Select the Occupation", "options" => ["Self Employed", "Salaried", "Daily wager", "Retired", "House wife", "Agriculturist", "Student"]},
    %{"name" => "Locality Type", "type" => "options", "prompt" => "Select the Locality Type", "options" => ["Urban - residential - Posh/Upper class", "Urban - residential - Middle class", "Urban - residential - Chawl/Lower class", "Semi-Urban - residential - Posh/Upper class", "Semi-Urban - residential - Middle class", "Semi-Urban - residential - Chawl/Lower class", "Rural- residential - Posh/Upper class", "Rural- residential - Middle class", "Rural- residential - Chawl/Lower class"]},
    %{"name" => "Type of Structure", "type" => "options", "prompt" => "Select the Structure Type", "options" => ["Bungalow / Willa",	"Flat / Apratment", "Row house", "Indipendent house - RCC walls and ceilings", "Indipendent house - RCC walls, Tin shed ceilings",	"Indipendent house - RCC walls, Roof tile ceilings",	"Indipendent house - tin shed walls & ceilings",	"Indipendent house - Wodden structure",	"Indipendent house - Kachha structure"]},
    %{"name" => "Lifestyle Category", "type" => "options", "prompt" => "Select the Lifestyle Category", "options" => ["Essential", "Comfort", "Luxury"]},
    %{"name" => "Habits of earning members impacting health & finances", "type" => "options", "prompt" => "Select the Tye of Habits", "options" => ["Smoking", "Alcohol", "Tobacco", "Gambling"], "many" => "true"},
    %{"name" => "Applicant Info Verified", "type" => "boolean"},
    %{"name" => "Nominee**", "type" => "boolean"},
    ]
  }

 sole_proprietorship_credit_info = %{
  "sole_proprietorship_credit_info" => [
    # %{"name" => "Credit Bureau Report Status", "type" => "boolean"},
    %{"name" => "Consent to share credit information", "type" => "boolean"},
 #   %{"name" => "Credit Bureau Report", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Credit Report not uploaded"] },
    # %{"name" => "Final CAM Status", "type" => "boolean"},
    # %{"name" => "CAM upload status", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "CAM Not uploaded"] },
    %{"name" => "Credit Info and Existing Loans Verified", "type" => "boolean"},
    # Note: "Credit History Remarks*" exists but with different asterisk marking (overlap flagged)

  ]
  }

 sole_proprietorship_existing_loans = %{
  "sole_proprietorship_existing_loans" => [
    %{"name" => "Balance Tenure", "type" => "text"},
  ]
  }



sole_proprietorship_business_info = %{
  "sole_proprietorship_business_info" => [
    %{"name" => "Locality Type", "type" => "options", "prompt" => "Select the Locality Type", "options" => ["Urban - commercial"," Urban - industrial", "Semi-Urban - commercial", "Semi-Urban - industrial", "Rural - commercial", "Rural - industrial", "Rural - non-residencial/farm"]},
    %{"name" => "Type of Structure", "type" => "options", "prompt" => "Select the Structure Type", "options" => ["Office in complex / Apartment", "Shop in complex / Apartment", "Industrial shed", "Fully built Ware-house", "Shop - RCC walls and ceilings", "Shop - RCC walls, Tin shed ceilings", "Shop - RCC walls, Roof tile ceilings", "Shop - tin shed walls & ceilings", "Shop - Wodden structure", "Shop - Kachha structure", "Temporary set up", "Road side vendor", "No set up"]},
    %{"name" => "Business Remarks*", "type" => "text"},
    # %{"name" => "Biz vintage proof", "type" => "options", "prompt" => "Select the Proof", "options" => ["Udhyam (not recent)",	"Udhyog Aadhar",	"GST registration certificate",	"VAT or Service Tax registration certificate",	"ITR mentioning business name",	"Bank a/c statement with business transactions",	"Shops and establishment certificate",	"FASSAI",	"State or Central govt issued license / certificate",	"Business proof from Association",	"Registered lease deed",	"Property tax receipts",	"Telephone bill",	"Other Utility bills ",	"RC copy of any commercial vehicle",	"Agriculture Land Proof",	"Milk passbook",	"Ownership proof of any farm equipment(s)",	"Notarized lease deed/leave and license along with utility bill in the name of landlord",	"Any other business proof as per the local legislation",	"Neighbour confirmation of 5 years + vintage", "Not available"] },
    # %{"name" => "Udhyam/MSME Certificate", "type" => "boolean"},
    # %{"name" => "Udhyam Number", "type" => "text"},
    # %{"name" => "Udhyam/MSME Status", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Not uploaded"] },
    # %{"name" => "CPV Report Status", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Not uploaded"] },
    # %{"name" => "Alternate Business Proof", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Not uploaded"] },
    %{"name" => "Number of Customers", "type" => "text"},
    %{"name" => "Number of Suppliers", "type" => "text"},
    ]
  }

 sole_proprietorship_banking_analysis = %{
  "sole_proprietorship_banking_analysis" => [
    %{"name" => "Bank Statement Provided", "type" => "boolean"},
    # %{"name" => "Bank Statement Status", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Not uploaded"] },
    %{"name" => "Average Bank Credit", "type" => "text"},
   ]
  }

 sole_proprietorship_banking_analysis_breakdowns = %{
  "sole_proprietorship_banking_analysis_breakdown" => [
    %{"name" => "Month", "type" => "options", "prompt" => "Select Month", "options" => ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]},
  ]
 }

 sole_proprietorship_bank_accounts = %{
  "sole_proprietorship_bank_accounts" => [
    %{"name" => "Bank Code", "type" => "text"},
    %{"name" => "PDC Status", "type" => "boolean"},
    # %{"name" => "PDCs collected status", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Not uploaded"] },
    %{"name" => "NACH Status", "type" => "boolean" },
    %{"name" => "NACH UMRN", "type" => "text"},
    %{"name" => "Cheque Nos", "type" => "text"},
    ]
  }
 loan_requirement = %{
  "loan_requirement" => [
    %{"name" => "Loan Details, Tenure & ROI Verified[Lender Credit team to tick this checkbox after verifying loan details.]", "type" => "boolean"},
    %{"name" => "Loan Amount in Words*", "type" => "text"},
    %{"name" => "Processing Fee Percentage*", "type" => "options", "prompt" => "Select the PF%", "options" => ["2.0", "2.25", "2.5", "2.75", "3.0", "3.25", "3.5", "3.75", "4.0", "4.25", "4.5", "4.75", "5.0"] },
    %{"name" => "Loan Application Form", "type" => "boolean"},
   ]
  }

udf = %{}

applications_udf = %{
  "application" => [
    %{ "name" => "Status Remarks", "type" => "text"},
    %{ "name" => "Requested Loan Amount", "type" => "text"},
   ]
}

sanction_details_udf = %{
  "sanction_details" => [
     %{"name" => "Sanction Reference No*", "type" => "text"},
     %{"name" => "LSA Ref No*", "type" => "text"},
     %{"name" => "Sanction Date*", "type" => "date"},
     %{"name" => "RM Code & Mail ID", "type" => "options", "prompt" => "Select the RM", "options" => ["BOS MSME02 / BOSMSME02 / bosCMP@xxxxx.com"]},
     %{"name" => "Cluster Head Code & Mail ID", "type" => "options", "prompt" => "Select the Cluster Head", "options" => ["xxxxx / SAM1823 / xxxxxxxx@ABC.com"]},
     %{"name" => "Zonal Head Code & Mail ID", "type" => "options", "prompt" => "Select the Zonal Head", "options" => ["xxxxx / SAM0780 / xxxxxxxx@ABC.com"]},
     %{"name" => "Business Head Code & Mail ID", "type" => "options", "prompt" => "Select the Business Head", "options" => ["xxxxx / SAM0765 / xxxxxxxx@ABC.com"]},
     %{"name" => "Credit Manager Code & Mail ID", "type" => "options", "prompt" => "Select the Credit Manager", "options" => ["xxxxx / SAM1823 / xxxxxxxx@ABC.com"]},
     %{"name" => "Stamp Paper Ref. No*", "type" => "text"},
     %{"name" => "PG stamp Ref. No*", "type" => "text"},
     %{"name" => "Agreement Executed Date*", "type" => "text"},
     %{"name" => "Total Interest Amount*", "type" => "text"},
     %{"name" => "Total Amount to be paid by Borrower*", "type" => "text"},
     %{"name" => "KFS Status", "type" => "options", "prompt" => "Select the Product", "options" => ["KFS generated and verified with repayment schedule appended.", "KFS not uploaded, preparation required."] },
     %{"name" => "Sanction Letter Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Loan sanction terms finalized and approved.", "Sanction letter not available."] },
     %{"name" => "DPN Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Demand Promissory Note signed and verified.", "Demand Promissory Note not uploaded, execution required."] },
     %{"name" => "DPN Waiver Letter Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Waiver letter verified and signed by the borrower.", "Waiver letter not uploaded, signing required."] },
     %{"name" => "TLA Stamp Paper Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Stamp papers for TLA verified and reconciled.", "Stamp papers for TLA not shared, allocation required."] },
     %{"name" => "TLA Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Term Loan Agreement signed and verified.", "TLA not available, signing and upload required."] },
     %{"name" => "PG Stamp Paper Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Stamp papers for PG verified and reconciled.", " Stamp papers for PG not shared, allocation required."] },
     %{"name" => "PG Deed Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Deed of Guarantee signed and verified.", "Deed of Guarantee not available, signing required."] },
     %{"name" => "Declaration Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Declaration and undertaking signed and verified.", "Declaration and undertaking not available, upload required."] },
     %{"name" => "NACH Mandate Status", "type" => "options", "prompt" => "Select the Product", "options" => ["NACH mandate completed and utility code registered.", "NACH mandate not available, registration required."] },
     %{"name" => "Welcome Letter Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Welcome letter prepared and shared with borrower.", "Welcome letter not available, generation required."] },
     %{"name" => "Fair Practices Code Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Borrower acknowledgment of fair practices verified.", "Fair Practices Code acknowledgment missing, upload required."] },
     %{"name" => "Indemnity Letter Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Indemnity letter for communication signed and verified.", "Indemnity letter not uploaded, signing required."] },
     %{"name" => "Self-Declaration Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Borrower self-declaration form signed and verified.", "Self-declaration form not available, upload required."] },
     %{"name" => "Report Authorization Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Report authorization signed and verified.", "Report authorization not available, upload required."] },
     %{"name" => "Disbursement Request Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Disbursement request received and verified.", "Disbursement request not submitted, upload required."] },
     %{"name" => "Borrower Letter Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Borrower's acknowledgment letter verified.", "Acknowledgment letter not available, upload required."] },
     %{"name" => "Proprietorship Declaration Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Proprietorship declaration signed and verified.", "Proprietorship declaration not available, upload required."] },
     %{"name" => "Net Worth Certificate Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Net worth certificate verified and uploaded.", "Net worth certificate not available, upload required."] },
     %{"name" => "Insurance Policy Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Insurance policy details shared.", "Insurance policy details not yet shared."] },
     %{"name" => "Consent Documentation Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Customer consent document verified and uploaded.", "Customer consent document not available, upload required."] },
     %{"name" => "Disbursement Note Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Disbursement note verified and ready for release.", "Disbursement note not available, final check required."] },
     %{"name" => "Loan Details, Tenure & ROI Verified[Lender CAD team to tick this checkbox after verifying loan details.]", "type" => "boolean"},
     ]
  }

 loan_application_fee_udf = %{
   "loan_application_fee" => [
     %{ "name" => "Fee Amount in Words", "type" => "text"},
     ]
  }

property_info_udf = %{
  "property_info" => [
    %{"name" => "Property Address", "type" => "text"},
    %{"name" => "Lat-Long", "type" => "text"},
    %{"name" => "Property Size (sqft)", "type" => "number"},
    %{"name" => "Const. V/s Plan", "type" => "boolean"},
    %{"name" => "Address same as doc", "type" => "boolean"},
    %{"name" => "East", "type" => "text"},
    %{"name" => "West", "type" => "text"},
    %{"name" => "North", "type" => "text"},
    %{"name" => "South", "type" => "text"},
    %{"name" => "Distress Value of Construction", "type" => "number"},
    %{"name" => "Distress value of Additions", "type" => "number"},
    %{ "name" => "Legal Comments", "type" => "text"},
    %{ "name" => "Technical Comments", "type" => "text"},
    %{ "name" => "Address of the property", "type" => "text"},
    %{ "name" => "Square Feet", "type" => "text"},
    %{ "name" => "Valuation Report Captured", "type" => "boolean"},
    %{ "name" => "Guideline Value", "type" => "text"},
    %{ "name" => "Guideline Value Assessed on", "type" => "date"},
    %{ "name" => "Market Value", "type" => "text"},
    %{ "name" => "Market Value Assessed on", "type" => "date"},
    %{ "name" => "Forced Source Value", "type" => "text"},
    %{ "name" => "Forced Source Value Assessed on", "type" => "date"},
    %{ "name" => "Collateral FSV", "type" => "text"},
    %{ "name" => "Description of the property", "type" => "text"},
    %{ "name" => "Boundaries", "type" => "text"},
    %{ "name" => "East Boundary", "type" => "text"},
    %{ "name" => "West Boundary", "type" => "text"},
    %{ "name" => "North Boundary", "type" => "text"},
    %{ "name" => "South Boundary", "type" => "text"},
    %{ "name" => "List of deposit of title deeds - Document 1**", "type" => "text"},
    %{ "name" => "List of deposit of title deeds - Document 2**", "type" => "text"},
    %{ "name" => "List of deposit of title deeds - Document 3**", "type" => "text"},
    %{ "name" => "List of deposit of title deeds - Document 4**", "type" => "text"},
    %{ "name" => "List of deposit of title deeds - Document 5**", "type" => "text"},
    %{ "name" => "List of deposit of title deeds - Document 6**", "type" => "text"},
    %{ "name" => "List of deposit of title deeds - Document 7**", "type" => "text"},
    %{ "name" => "List of deposit of title deeds - Document 8**", "type" => "text"},
    %{ "name" => "List of deposit of title deeds - Document 9**", "type" => "text"},
    %{ "name" => "List of deposit of title deeds - Document 10**", "type" => "text"},
    # Note: "Property Address" overlaps with "Address of the property" (similar but different names - both kept), "East"/"West"/"North"/"South" overlap with "East Boundary"/"West Boundary"/"North Boundary"/"South Boundary" (different names - both kept)
  ]
}

borrower_property_share_udf = %{
  "borrower_property_shares" => [
    %{"name" => "Borrower Name", "type" => "text"},
    %{"name" => "Property Share (%)", "type" => "text"},
    %{"name" => "Property Description", "type" => "text"}
  ]
}

disbursal_details_udf = %{
  "disbursal_details" => [
    %{"name" => "PDD AWB No", "type" => "text"},
    # Personal KYC Documents
    %{"name" => "Applicant Aadhaar (self-attested)", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},
    %{"name" => "Applicant PAN (self-attested)", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},
    %{"name" => "Co-Applicant Aadhaar (self-attested)", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},
    %{"name" => "Co-Applicant PAN (self-attested)", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},

    # Business KYC Documents
    %{"name" => "CPV Report - Business Premises & Residence (duly filled)", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},
    %{"name" => "Udyam Aadhaar (self-attested by applicant)", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},
    %{"name" => "Any other business KYC, if taken (e.g., FSSAI, Shop Registration, etc.)", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},

    # Other Additional Documents
    %{"name" => "Signature Mismatch - Applicant", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},
    %{"name" => "Signature Mismatch - Co-Applicant", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},
    %{"name" => "Vernacular Declaration - Applicant", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},
    %{"name" => "Vernacular Declaration - Co-Applicant", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},

    # Physical NACH & Banking
    %{"name" => "3 PDCs (signed and with remark as specified by ABC)", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},
    %{"name" => "Physical NACH form (signed by the applicant)", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},
    %{"name" => "BSV stamped & sealed by the Bank", "type" => "options", "prompt" => "Select Status", "options" => ["Pending", "Dispatched", "Received", "Not Applicable"]},
    %{"name" => "PDD Comments", "type" => "text"},
  ]
}


udf = Map.merge(udf, sole_proprietorship)
udf = Map.merge(udf, sole_proprietorship_credit_info)
udf = Map.merge(udf, applications_udf)
udf = Map.merge(udf, loan_requirement)
udf = Map.merge(udf, sole_proprietorship_business_info)
udf = Map.merge(udf, sole_proprietorship_bank_accounts)
udf = Map.merge(udf, sole_proprietorship_banking_analysis)
udf = Map.merge(udf, sole_proprietorship_banking_analysis_breakdowns)
udf = Map.merge(udf, sole_proprietorship_other_income_and_expenses)
udf = Map.merge(udf, sanction_details_udf)
udf = Map.merge(udf, loan_application_fee_udf)
udf = Map.merge(udf, sole_proprietorship_existing_loans)
udf = Map.merge(udf, disbursal_details_udf)
udf = Map.merge(udf, sole_proprietorship_personal_expenses_udf)
udf = Map.merge(udf, sole_proprietorship_salary_udf)
udf = Map.merge(udf, sole_proprietorship_verification_details_udf)
udf = Map.merge(udf, sole_proprietorship_kyc_info_udf)
udf = Map.merge(udf, property_info_udf)
udf = Map.merge(udf, borrower_property_share_udf)


#Star marking for mandatory fields
sole_proprietorship_udl =  DashWeb.SoleProprietorship.SoleProprietorshipLive.Utils.default_layout()
    |> Enum.map( fn
    ["name", _, t] -> ["name", "Name", t]
    ["applicant_type" = a, _, t] -> [a, "Applicant Type", t]
    ["dob" = a, _, t] -> [a, "DOB", t]
    ["gender" = a, _, _t] -> [a, "Gender", ["options", ["Male", "Female", "Transgender", "Others", "Undisclosed"]]]
    ["mobile_number" = a, _, t] -> [a, "Mobile Number", t]
    ["alternate_mobile_number" = a, _, t] -> [a, "Alternate Mobile Number", t]
    ["marital_status" = a, _, _t] -> [a, "Marital Status", ["options", ["Married", "Unmarried", "Separated", "Widowed", "Divorced"]]]
    ["email" = a, _, t] -> [a, "Email", t]
    ["nationality" = a, _, _t] -> [a, "Nationality", ["options", ["Indian", "Others"]]]
    ["educational_qualification" = a, _, _t] -> [a, "Educational Qualification", ["options", ["Commerce", "Science", "Arts", "MBA", "MCA", "Illiterate", "5th", "8th", "10th", "12th", "BCom", "BSc", "BA", "BBA", "BCA", "BTech", "MTech", "CA", "ICWA", "MA", "MSc", "LLB", "MCom"]]]
    ["differently_abled" = a, _, t] -> [a, "Differently Abled", t]
    ["profile_segment" = a, _, _t] -> [a, "Profile Segment", ["options", ["Employed Formal", "Employed Informal", "Self Employed", "Not Working"]]]
    ["relationship_with_applicant" = a, _, _t] -> [a, "Relationship with Applicant", ["options", ["Self", "Spouse", "Wife", "Father", "Mother", "Father-in-law", "Mother-in-law", "Son", "Daughter", "Daughter-in-law", "Brother", "Brother-in-law", "Sister", "Sister-in-law", "Uncle", "Aunt", "GrandFather", "GrandMother", "Grand Mother", "Grand Father", "Niece"
    ]]]
    ["sole_proprietorship_family_info" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["period_of_stay" = f, _, t] -> [f, "Period of Stay (months)", t]
         ["no_earning_members" = f, _, t] -> [f, "No of Earning Members", t]
         ["accomodation_type" = f, _, t] -> [f, "Accomodation Type/Owned By", ["options", ["Self", "Spouse", "Father", "Mother", "Father-in-law", "Mother-in-law", "Son", "Daughter", "Daughter-in-law", "Brother", "Brother-in-law", "Sister", "Sister-in-law", "Uncle", "Aunt", "Cousin", "Son-in-law", "Friend", "Neighbour", "Landlord"
         ]]]
         x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
          "no_of_dependents",
          "no_of_members",
          "rent_per_month"]
      end)
     ]
    ]
    ["current_address" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["address" = f, _, t] -> [f, "Address", t]
         ["pincode" = f, _, t] -> [f, "Pincode", t]
         ["city" = f, _, t] -> [f, "City", t]
         ["district" = f, _, t] -> [f, "District", t]
         ["state" = f, _, t] -> [f, "State", t]
         x -> x
      end)
    |> Enum.filter(fn [x | _] ->
        x not in [
          "landmark",
          "lat_long"
        ]
      end)
    ]
    ]
    ["permanent_address" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["address" = f, _, t] -> [f, "Address", t]
         ["pincode" = f, _, t] -> [f, "Pincode", t]
         ["city" = f, _, t] -> [f, "City", t]
         ["district" = f, _, t] -> [f, "District", t]
         ["state" = f, _, t] -> [f, "State", t]
         x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
          "landmark",
          "lat_long"
        ]
      end)
    ]
    ]
    x -> x
    end)
  |> Enum.filter(fn [x | _] ->
      x not in [
      "registration_date", "father_name", "mother_name", "spouse_name"]
  end)

sole_proprietorship_assets_udl = DashWeb.SoleProprietorship.SoleProprietorshipAssetsLive.Utils.default_layout()
  |> Enum.map(fn
    ["field_1" = f, _, t] -> [f, "Asset Type", ["options", ["Immovable Properties", "Movables", "Consumer Durable", "Liquid Assets", "Investment in business"]]]
    ["value_1" = f, _, t] -> [f, "Description", t]
    ["field_2" = f, _, t] -> [f, "Area (Immovable Properties)", t]
    ["vintage" = f, _, t] -> [f, "Purchase Year", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in ["field_3", "field_4", "field_5", "value_2", "value_3", "value_4", "value_5"]
  end)

sole_proprietorship_income_sources_udl = DashWeb.SoleProprietorship.SoleProprietorshipIncomeSourcesLive.Utils.default_layout()
  |> Enum.map(fn
    ["field_1" = f, _, t] -> [f, "Type", ["options", ["PD Assessment", "Rental Income", "Business Income"]]]
    ["value_1" = f, _, t] -> [f, "Per month Sale[Units/Quantity]", t]
    ["field_2" = f, _, t] -> [f, "Sale Price[Price per unit]", t]
    ["value_2" = f, _, t] -> [f, "Purchase Price[Price per unit]", t]
    ["name" = f, _, t] -> [f, "Product/Service", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in ["field_3", "field_4", "field_5", "value_3", "value_4", "value_5", "description", "turnover", "income_document", "vintage", "net_income", "periodicity"]
  end)


sole_proprietorship_banking_analysis_breakdown_udl = DashWeb.SoleProprietorship.SoleProprietorshipBankingAnalysisBreakdownLive.Utils.default_layout()
  |> Enum.map(fn
    ["sole_proprietorship_banking_analysis_breakdown_credit" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.filter(fn [x | _] ->
         x not in ["cash_deposits", "contra_credits", "credit_from_investments", "debit_reversals", "interest_earned", "loan_disbursals"]
       end) ]
     ]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in ["average_bank_balance", "cc_od_utilization", "sole_proprietorship_banking_analysis_breakdown_debit", "Total Credits", "sole_proprietorship_banking_analysis_breakdown_hygiene_check", "last_transaction_date", "statement_from", "statement_to"]
  end)

sole_proprietorship_business_info_udl =  DashWeb.SoleProprietorship.BusinessInfoLive.Utils.default_layout()
  |> Enum.map( fn
    ["business_name" = a, _, t] -> [a, "Business Name", t]
    ["office_type" = f, _, t] -> [f, "Office Type", ["options", ["Rented", "Owned", "Leased"]]]
    ["nature_of_business" = a, _, t] -> [a, "Nature of Business", ["options", ["Agri cultivation", "Dairy / Milk production", "Allied agri activities", "Retail Trade", "Wholesale Trade", "Manufacturing", "Services / Job works", "Salary / Rental / Pension / Interest"]]]
    ["years_in_business" = a, _, t] -> [a, "Years In Business", t]
    ["number_of_employees" = a, _, t] -> [a, "Number of Employees", t]
    ["date_of_incorporation" = a, _, t] -> [a, "Incorporation Date[as per Udhyam]", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
x not in ["subprofile"]
  end)

sole_proprietorship_kyc_info_udl =  DashWeb.SoleProprietorship.KycInfoLive.Utils.default_layout()
  |> Enum.map( fn
    ["document_type" = a, _, _t] -> [a, "Document Type", ["options", ["PAN", "Udhyam", "Partnership Deed", "Registration Certificate", "Shop & Establishment", "GST", "Professional Tax", "FSSAI", "License from Govt. authority", "Aadhar", "Passport", "Driving License", "Voter ID", "Ration Card", "Electricity Bill", "Telephone Bill", "Water Bill", "Broadband Bill", "Gas Bill", "Bank Passbook", "Photo", "Form60", "Dual Name Affidavit", "Dual DOB Affidavit", "Dual Address Affidavit", "Dual Signature Affidavit", "CPV", "Form 60", "Certificate from governing body", "Rental agreement / Lease deed", "Other bills and affidavits"]]]
    ["document_uid" = a, _, t] -> [a, "Document UID", t]
    ["verification_status" = a, _, t] -> [a, "Verification Status", t]
    x -> x
  end)
   |> Enum.filter(fn [x | _] ->
      x not in [
      "issued_by", "issuing_date", "last_renewal_date", "valid_till"
      ]
  end)

sole_proprietorship_employment_info_udl =  DashWeb.SoleProprietorship.EmploymentInfoLive.Utils.default_layout()
  |> Enum.map( fn
    ["employment_type" = a, _, t] -> [a, "Employment Type", t]
    ["employer_name" = a, _, t] -> [a, "Employer Name", t]
    ["employment_category" = a, _, t] -> [a, "Employment Category", t]
    ["subprofile" = a, _, t] -> [a, "Sub Profile", t]
    ["joining_date" = a, _, t] -> [a, "Joining Date", t]
    ["current_experience" = a, _, t] -> [a, "Current Experience", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
      x not in [
      "employee_id", "official_email", "retirement_age", "designation"
      ]
  end)


sole_proprietorship_credit_info_udl =  DashWeb.SoleProprietorship.CreditInfoLive.Utils.default_layout()
  |> Enum.map( fn
    ["credit_bureau" = a, _, t] -> [a, "Credit Bureau", t]
    ["credit_score" = a, _, t] -> [a, "Credit Score", t]
    ["scored_score_date" = a, _, t] -> [a, "Scored Score Date", t]

    x -> x
  end)

 sole_proprietorship_existing_loans_udl = DashWeb.SoleProprietorship.ExistingLoansLive.Utils.default_layout()
    |> Enum.map(fn
         ["obligated_for_foir" = f, _, t] -> [f, "Not Obligated for FOIR", t]
         ["loan_type" = f, _, t] -> [f, "Loan Type", ["options", ["Personal Loan",	"Business Loan",	"Credit Card",	"BNPL",	"Cash Credit",	"Overdraft",	"XYZ Loan",	"JLG / MFI loan",	"Consumer Durable loan",	"Other Unsecured Term loan",	"Other unsecured loan",	"Home Loan",	"LAP",	"Commercial Vehicle loan",	"Two wheeler loan",	"Auto Loan",	"Gold Loan",	"Agri loan",	"LAS",	"LAD",	"Other Secured Term loan",	"Other Secured loan"]]]
         ["loan_amount" = f, _, t] -> [f, "Loan Amount", t]
         ["monthly_obligations" = f, _, t] -> [f, "EMI/Monthly Obligations", t]
         ["dpd_over_60_in_12m" = f, _, t] -> [f, "DPD Over 60 in 12m", t]
         ["dpd_over_90_in_12m" = f, _, t] -> [f, "DPD Over 90 in 12m", t]
         ["outstanding_amount" = f, _, t] -> [f, "Outstanding Amount", t]
         ["lender_name" = f, _, t] -> [f, "Lender Name", t]
         ["overdue" = f, _, t] -> [f, "Overdue", t]
         x -> x
      end)
     |> Enum.filter(fn [x | _] ->
      x not in [
      "asset_classification", "dpd_over_30_in_12m", "interest_rate", "ownership_type", "dpd_over_90_in_36m", "loan_subtype"
      ]
  end)

  sole_proprietorship_verification_details_udl =  DashWeb.SoleProprietorship.VerificationDetailsLive.Utils.default_layout()
    |> Enum.map( fn
      ["name_of_person_contacted" = a, _, t] -> [a, "Name of Person Contacted", t]
      ["relationship_with_borrowers" = a, _, t] -> [a, "Relationship with Borrower", t]
      ["contact_no" = a, _, t] -> [a, "Contact Number", t]
      ["verified_vintage" = a, _, t] -> [a, "Known Since/Verified Vintage", t]
      ["address_pincode" = a, _, t] -> [a, "Address", t]
      ["type_of_verification" = a, _, t] -> [a, "Type Of Verification", t]
      ["place_of_verification" = a, _, t] -> [a, "Place Of Verification", t]
      ["verification_by" = a, _, t] -> [a, "Verification By", t]
      ["verification_status" = a, _, t] -> [a, "Verifcation Status", t]
      ["visit_on" = a, _, t] -> [a, "Visited On", t]
      ["visit_by" = a, _, t] -> [a, "Visited By", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
      x not in [
      "tpc_reference", "verification_by", "verification_on", "visit_at"
     ]
  end)


sole_proprietorship_itr_and_financials_udl = DashWeb.SoleProprietorship.SoleProprietorshipITRAndFinancialsLive.Utils.default_layout()
|> Enum.map(fn
  ["finance_type" = f, _, t] -> [f, "Finance Type", ["options", ["PD Based assessment as per Table below", "Average of L3M kachha bills", "Average L3M Business Credit in Bank"]]]
  ["financial_year" = f, _, t] -> [f, "Financial year", t]
  ["sole_proprietorship_itr" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["gross_total_income" = f, _, t] -> [f, "Gross Total Income", t]
         ["total_tax_liability" = f, _, t] -> [f, "Total Tax Liability", t]
         ["capital_gains" = f, _, t] -> [f, "Capital Gains", t]
         x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
          "salary", "income_from_other_sources", "house_property", "comments_on_itr_and_audit_report", "profit_or_gain_from_business_or_profession"
        ]
      end)
      ]
    ]
   x -> x
  end)

sole_proprietorship_profit_and_loss_accounts_udl = DashWeb.SoleProprietorship.SoleProprietorshipProfitAndLossAccountLive.Utils.default_layout()
  |> Enum.map(fn
         ["total_revenue" = f, _, t] -> [f, "Total Revenue", t]
         ["cash_profit" = f, _, t] -> [f, "Cash Profit", t]
         ["profit_after_tax" = f, _, t] -> [f, "Profit After Tax", t]
       ["sole_proprietorship_debits" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["ebidta" = f, _, t] -> [f, "EBIDTA", t]
         x -> x
      end) ]
    ]
         x -> x
      end)

sole_proprietorship_other_income_and_expenses_udl = DashWeb.SoleProprietorship.SoleProprietorshipOtherIncomeAndExpensesLive.Utils.default_layout()
  |> Enum.map(fn
         ["income_source" = f, _, t] -> [f, "Income Source", t]
         ["income_document_type" = f, _, t] -> [f, "Income Document Type", t]
       ["sole_proprietorship_business_expenses" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
          "expense_description_4", "monthly_expense_amount_4", "purchase_or_input_cost_per_month", "rental_cost_per_month", "fixed_business_expense_per_month", "total_business_expenses"
        ]
      end)
     ]
    ]
       ["sole_proprietorship_personal_expenses" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["total_personal_expense" = f, _, t] -> [f, "Total Personal Expenses", t]
         x -> x
      end) ]
    ]
         x -> x
      end)
  |> Enum.filter(fn [x | _] ->
      x not in [
      "net_monthly_income", "average_gross_receipts_per_month", "gross_profit_margin", "net_profit_margin", "average_gross_profit_per_month", "description", "credit_to_bank"
      ]
  end)

sole_proprietorship_balance_sheet_udl = DashWeb.SoleProprietorship.SoleProprietorshipBalanceSheetLive.Utils.default_layout()
  |> Enum.map(fn
         ["total_assets" = f, _, t] -> [f, "Total Assets", t]
         ["total_liabilities" = f, _, t] -> [f, "Total Liabilities", t]
         x -> x
      end)

sole_proprietorship_cash_flow_statement_udl = DashWeb.SoleProprietorship.SoleProprietorshipCashFlowStatementLive.Utils.default_layout()
  |> Enum.map(fn
         ["operating_cash_flow" = f, _, t] -> [f, "Operating Cash Flow", t]
         ["cash_flow_from_operations" = f, _, t] -> [f, "Cash Flow from Operations", t]
         ["cash_flow_from_investing" = f, _, t] -> [f, "Cash Flow from Investing", t]
         ["cash_flow_from_financing" = f, _, t] -> [f, "Cash Flow from Financing", t]
         ["net_change_in_cash" = f, _, t] -> [f, "Net Change in Cash", t]
         ["free_cash_flow" = f, _, t] -> [f, "Free Cash Flow", t]
         ["net_income" = f, _, t] -> [f, "Net Income", t]
         ["capital_expenditure" = f, _, t] -> [f, "Capital Expenditure", t]
         x -> x
      end)

sole_proprietorship_liabilities_udl = DashWeb.SoleProprietorship.SoleProprietorshipLiabilitiesLive.Utils.default_layout()
  |> Enum.map(fn
         ["name" = f, _, t] -> [f, "Name", t]
         ["field_1" = f, _, t] -> [f, "Field 1", t]
         ["value_1" = f, _, t] -> [f, "Value 1", t]
         ["field_2" = f, _, t] -> [f, "Field 2", t]
         ["value_2" = f, _, t] -> [f, "Value 2", t]
         x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
        "field_1", "field_2", "field_3", "field_4", "value_1", "value_2", "value_3", "value_4", "field_5", "value_5"
        ]
      end)

sole_proprietorship_bank_accounts_udl = DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.Utils.default_layout()
|> Enum.map(fn
    ["account_number" = f, _, t] -> [f, "Account Number", t]
    ["account_type" = f, _, t] -> [f, "Account Type", t]
    ["account_holder_name" = f, _, t] -> [f, "Account Holder Name", t]
    ["bank_name" = f, _, t] -> [f, "Bank Name", t]
    ["account_age" = f, _, t] -> [f, "Vintage/Account Age (Months)", t]
    ["repayment_account" = f, _, t] -> [f, "Repayment Account", t]
    x -> x
    end)
    |> Enum.filter(fn [x | _] ->
      x not in [
      "cc_od_limit", "account_balance"
      ]
    end)

sole_proprietorship_office_address_udl = DashWeb.SoleProprietorship.SoleProprietorshipOfficeAddressLive.Utils.default_layout()
  |> Enum.map(fn
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in ["address_type", "lat_long"]
  end)

sole_proprietorship_banking_analysis_udl = DashWeb.SoleProprietorship.SoleProprietorshipBankingAnalysisLive.Utils.default_layout()
  |> Enum.map(fn
    ["statement_from" = f, _, t] -> [f, "Statement From", t]
    ["statement_to" = f, _, t] -> [f, "Statement To", t]
    ["average_bank_balance" = f, _, t] -> [f, "Average Bank Balance", t]
    ["last_transaction_date" = f, _, t] -> [f, "Last Transaction Date", t]
    ["sole_proprietorship_banking_debit" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
      ["loan_repayments_or_emis" = f, _, t] -> [f, "EMI Debits", t]
      ["total_debits" = f, _, t] -> [f, "Total Debits", t]
      x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
          "no_of_debit_transactions", "cash_withdrawals", "contra_debits", "debit_for_investments", "interest_paid", "net_outflow", "no_of_unique_emis"
        ]
      end)
     ]
    ]
    ["sole_proprietorship_hygiene_check" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["no_of_emi_bounces" = f, _, t] -> [f, "No of EMI Bounces", t]
         ["no_of_iw_cheque_returns" = f, _, t] -> [f, "No of IW Cheque Returns", t]
         x -> x
      end)
    |> Enum.filter(fn [x | _] ->
        x not in [
        ]
      end)
    ]
    ]
    x -> x
    end)
    |> Enum.filter(fn [x | _] ->
      x not in [
        "cc_od_utilization", "sole_proprietorship_banking_credit"
      ]
    end)


sole_proprietorship_gst_returns_udl = DashWeb.SoleProprietorship.SoleProprietorshipGSTReturnLive.Utils.default_layout()
|> Enum.map(fn
    ["gstin" = f, _, t] -> [f, "GSTIN", t]
    ["gst_return_type" = f, _, t] -> [f, "GST Return Type", t]
    ["scheme" = f, _, t] -> [f, "Scheme", t]
  ["sole_proprietorship_gst_analysis" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["average_sales" = f, _, t] -> [f, "Average Sales", t]
         ["turnover" = f, _, t] -> [f, "Turnover", t]
         ["net_gst_liability" = f, _, t] -> [f, "Net GST Liability", t]
         x -> x
      end) ]
    ]
    x -> x
    end)

sole_proprietorship_salary_udl = DashWeb.SoleProprietorship.SoleProprietorshipSalaryLive.Utils.default_layout()
|> Enum.map(fn
    ["net_salary" = f, _, t] -> [f, "Net Salary", t]
    ["credited_to_bank" = f, _, t] -> [f, "Credit to Bank", t]
    x -> x
    end)
  |> Enum.filter(fn [x | _] ->
    x not in ["gross_fixed_salary", "variable_salary"]
  end)

partnership_firm_kyc_info_udl = DashWeb.PartnershipFirm.KycInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["document_type" = f, _, t] -> [f, "Document Type", t]
    ["verification_status" = f, _, t] -> [f, "Verification Status", t]
    x -> x
  end)

partnership_firm_business_info_udl = DashWeb.PartnershipFirm.BusinessInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["business_name" = f, _, t] -> [f, "Business Name", t]
    ["office_type" = f, _, t] -> [f, "Office Type", ["options", ["Urban - commercial", "Urban - industrial", "Semi-Urban - commercial", "Semi-Urban - industrial", "Rural- commercial", "Rural- industrial", "Rural - non-residencial/farm"]]]
    ["years_in_business" = f, _, t] -> [f, "Years In Business", t]
    x -> x
  end)

partnership_firm_banking_analysis_udl = DashWeb.PartnershipFirm.PartnershipFirmBankingAnalysisLive.Utils.default_layout()
  |> Enum.map(fn
    ["statement_from" = f, _, t] -> [f, "Statement From", t]
    ["statement_to" = f, _, t] -> [f, "Statement To", t]
    ["partnership_firm_banking_debits" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["total_debits" = f, _, t] -> [f, "Total Debits", t]
         x -> x
      end) ]
    ]
    x -> x
  end)

companies_udl = DashWeb.Company.CompanyLive.Utils.default_layout()
  |> Enum.map(fn
    ["name" = f, _, t]  -> [f,"Name", t]
    ["applicant_type" = f, _, t]  -> [f,"Applicant Type", t]
    ["registration_date" = f, _, t]  -> [f,"Date of Incorporation", t]
    ["mobile_number" = f, _, t]  -> [f,"Mobile Number", t]
    x -> x
  end)

ownership_info_udl = DashWeb.Company.OwnershipInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["name" = f, _, t]  -> [f,"Name", t]
    ["owner_type" = f, _, t]  -> [f,"Owner Type", t]
    ["share_in_profit" = f, _, t]  -> [f,"Share in Profit", t]
   ["address" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["address" = f, _, t] -> [f, "Address", t]
         ["pincode" = f, _, t] -> [f, "Pincode", t]
         ["city" = f, _, t] -> [f, "City", t]
         x -> x
      end) ]
    ]
    x -> x
  end)


    loan_requirement_udl = DashWeb.LoanRequirementLive.Utils.default_layout()
     |> Enum.map(fn
      ["applied_loan_amount" = f, _, t] -> [f, "Applied Loan Amount**", t]
      ["applied_loan_tenure" = f, _, t] -> [f, "Applied Loan Tenure**", ["options", ["12", "15", "18", "21", "24", "30", "36","48","60"]]]
      ["applied_loan_interest" = f, _, t] -> [f, "Applied Loan Interest**", t]
      ["affordable_emi" = f, _, t] -> [f, "Affordable EMI**", t]
      ["end_use" = f, _, t] -> [f, "End Use**", ["options", ["Inventory purchase", "Working capital for business", "Small capex for business expansion", "Loan consolidation for all micro finance loans for single obligation"]]]
         x -> x
      end)

sanction_details_udl = DashWeb.SanctionDetailsLive.Utils.default_layout()
|> Enum.filter(fn [x | _] ->
      x not in [
      "secured", "prime_leading_rate", "interest_spread", "invoice_id", "grace_period",
        "penal_interest_percentage", "penal_interest_money", "penal_interest_during_grace_period_percentage", "penal_interest_during_grace_period_money", "morotorium_applicable",
        "morotorium_type", "morotorium_period_days", "morotorium_interest_rate", "rcu_or_fcu_status", "repayment_instrument", "installment", "last_installment", "approved_by", "approval_level"
      ]
    end)

loan_application_fee_udl =  DashWeb.LoanApplicationFeeLive.Utils.default_layout()
  |> Enum.map( fn
    ["fee_type", l, _] -> ["fee_type", l, ["options", ["Processing", "Monitoring", "Documentation & Client Visit Charges", "Insurance", "Stamping Admin Charges", "Stamp Duty"]]]
    x -> x
  end)

application_udl = DashWeb.ProductApplicationLive.Utils.default_layout()
|> Enum.map( fn
  ["status", l, _] -> ["status", l, ["options", [
    "Pending App Review", "CAM Review Pending", "Underwriting Decision Pending", "Deviation Review Pending", "Awaiting Sanction", "E-sign Pending - Customer", "E-sign Pending - ABC", "Doc Generation In Progress", "LSA Pending", "Awaiting Disbursement", "Disbursed", "Rejected by Mannjal", "Rejected by ABC Credit CM", "Rejected by ABC Credit Head", "Rejected by ABC CAD", "Rejected by XYZ", "Customer Not Interested", "Drop"
  ]]]
    x -> x
  end)

query_udl =
  DashWeb.QueryLive.Utils.default_layout() ++
    [["notification_group", "Notification Group", ["options", ["MNJL WG", "XYZ WG", "ABC RM WG", "ABC Credit WG", "ABC CAD WG", "ABC IT"]]]]

disbursal_details_udl = DashWeb.DisbursalDetailsLive.Utils.default_layout()
  |> Enum.map(fn
    ["deductions" = f, _, t] -> [f, "Deductions[Fill before triggering KFS Esign]", t]
    x -> x
  end)

property_info_udl = DashWeb.PropertyInfoLive.Utils.default_layout()
  |> Enum.filter(fn [x | _] ->
    x in [
      "property_type",
      "occupancy_type",
      "visit_by",
      "visit_on",
      "property_age",
      "property_access",
      "structure_type",
      "cost_of_land",
      "cost_of_construction",
      "cost_of_interiors_and_improvements",
      "distress_value",
      "legal_status",
      "technical_status",
      "verification_status",
      "udfd"
    ]
  end)
  |> Enum.map(fn
    ["property_type" = f, _, t] -> [f, "Property type", t]
    ["occupancy_type" = f, _, t] -> [f, "Occupancy Type", t]
    ["visit_by" = f, _, t] -> [f, "Valuation Done By", t]
    ["visit_on" = f, _, t] -> [f, "Valuation Date", t]
    ["property_age" = f, _, t] -> [f, "Property Age (years)", t]
    ["property_access" = f, _, t] -> [f, "Access from Road", t]
    ["structure_type" = f, _, t] -> [f, "Type of Construction", ["options", ["RCC Walls and Ceilings", "RCC Walls and Non RCC Ceilings", "Tin Shed Walls and Ceilings", "Tin Roof and RCC Walls", "Mud House"]]]
    ["cost_of_land" = f, _, t] -> [f, "Market Value of Land", t]
    ["cost_of_construction" = f, _, t] -> [f, "Market Value of Construction", t]
    ["cost_of_interiors_and_improvements" = f, _, t] -> [f, "Market Value of Additions", t]
    ["distress_value" = f, _, t] -> [f, "Distress Value of Land", t]
    x -> x
  end)

udl = %{
  "sole_proprietorship_business_info" => sole_proprietorship_business_info_udl,
  "sole_proprietorship_credit_info" => sole_proprietorship_credit_info_udl,
  "sole_proprietorships" => sole_proprietorship_udl,
  "sole_proprietorship_banking_analysis" => sole_proprietorship_banking_analysis_udl,
  "sole_proprietorship_existing_loans" => sole_proprietorship_existing_loans_udl,
  "sole_proprietorship_kyc_info" => sole_proprietorship_kyc_info_udl,
  "sole_proprietorship_verification_details" => sole_proprietorship_verification_details_udl,
  "sole_proprietorship_itr_and_financials" => sole_proprietorship_itr_and_financials_udl,
  "sole_proprietorship_bank_accounts" => sole_proprietorship_bank_accounts_udl,
  "sole_proprietorship_office_address" => sole_proprietorship_office_address_udl,
  "partnership_firm_banking_analysis" => partnership_firm_banking_analysis_udl,
  "partnership_firm_business_info" => partnership_firm_business_info_udl,
  "partnership_firm_kyc_info" => partnership_firm_kyc_info_udl,
  "sole_proprietorship_employment_info" => sole_proprietorship_employment_info_udl,
  "sole_proprietorship_gst_returns" => sole_proprietorship_gst_returns_udl,
  "sole_proprietorship_salary" => sole_proprietorship_salary_udl,
  "sole_proprietorship_profit_and_loss_accounts" => sole_proprietorship_profit_and_loss_accounts_udl,
  "sole_proprietorship_balance_sheet" => sole_proprietorship_balance_sheet_udl,
  "sole_proprietorship_cash_flow_statement" => sole_proprietorship_cash_flow_statement_udl,
  "loan_requirement" => loan_requirement_udl,
  "sole_proprietorship_other_income_and_expenses" => sole_proprietorship_other_income_and_expenses_udl,
  "companies" => companies_udl,
  "ownership_info" => ownership_info_udl,
  "sanction_details" => sanction_details_udl,
  "loan_application_fee" => loan_application_fee_udl,
  "application" => application_udl,
  "sole_proprietorship_assets" => sole_proprietorship_assets_udl,
  "sole_proprietorship_liabilities" => sole_proprietorship_liabilities_udl,
  "sole_proprietorship_income_sources" => sole_proprietorship_income_sources_udl,
  "sole_proprietorship_banking_analysis_breakdown" => sole_proprietorship_banking_analysis_breakdown_udl,
  "disbursal_details" => disbursal_details_udl,
  "property_info" => property_info_udl,
  "query" => query_udl

}
