alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
alias DashWeb.Utils.Layout, as: LayoutUtils

# Unified Create Entities Action
create_entities_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props =
      Map.get(application, :sole_proprietorships, []) || []

    sole_prop_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:name, :dob, :mobile_number, :email, :gender, :current_address_is_permanent_address, :applicant_type],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Occupation*", "Lifestyle Category*", "Locality Type*", "Type of Structure*", "Habits of earning members impacting health & finances*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
      |> then(fn cs ->
        current_address = Ecto.Changeset.get_field(cs, :current_address) || %{}
        current_address_fields = [:address, :city, :state, :district, :pincode]
        Enum.reduce(current_address_fields, cs, fn field_name, acc ->
          case Map.fetch(current_address, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :current_address, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    company_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:name, :registration_date, :applicant_type, :mobile_number, :email],
        message: "This field is required!"
      )
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []
    companies_layout =
      DashWeb.Company.CompanyLive.Utils.default_layout()
      |> Enum.map(fn
        ["name" = field, _, type] -> [field, "Company Name", type]
        ["email" = field, _, type] -> [field, "Business/Company Email", type]
        other -> other
      end)
      |> Enum.filter(fn
        [field | _] -> field not in ["alternate_mobile_number"]
        _ -> true
      end)
      |> LayoutUtils.attachments_at_bottom()

    company_table_form =
      [
        "table_form",
        %{
          title: "Companies",
          records: companies,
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
            %{label: "Company Name", render: fn record ->
                Map.get(record, :name) ||
                  Map.get(record, "name") ||
                  "—"
              end},
            %{label: "Date of Incorporation", render: fn record ->
                case Map.get(record, :registration_date) || Map.get(record, "registration_date") do
                  %Date{} = date -> Date.to_iso8601(date)
                  %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                  nil -> "—"
                  other -> to_string(other)
                end
              end},
            AttachmentHelpers.column("companies")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.Company.CompanyLive.FormComponent,
              inner_id: "company-" <> to_string(app_id || :new),
              layout_key: "companies",
              module_assigns: %{
                application_id: app_id,
                udv: company_udv
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: app_id,
                  udv: company_udv
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  company: record,
                  udv: company_udv
                }
              }
            end
          }
        }
      ]
    sole_prop_table_form =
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
             %{label: "Relationship with Company", render: fn record ->
                Map.get(record, :relationship_with_applicant) ||
                  Map.get(record, "relationship_with_applicant") ||
                  "-"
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
            AttachmentHelpers.column("sole_proprietorships")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SoleProprietorship.SoleProprietorshipLive.FormComponent,
              inner_id: "sole-proprietorship-" <> to_string(app_id || :new),
              layout_key: "sole_proprietorships",
              module_assigns: %{
                application_id: app_id,
                udv: sole_prop_udv
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: app_id,
                  udv: sole_prop_udv
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  sole_proprietorship: record,
                  udv: sole_prop_udv
                }
              }
            end
          }
        }
      ]

    partnership_firm_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:name, :registration_date, :applicant_type, :mobile_number, :email],
        message: "This field is required!"
      )
    end

    partnership_firm_table_form =
      [
        "table_form",
        %{
          title: "Partnership Firms",
          records: partnership_firms,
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
                  "—"
              end},
            %{label: "Applicant Type", render: fn record ->
                Map.get(record, :applicant_type) ||
                  Map.get(record, "applicant_type") ||
                  "—"
              end},
            %{label: "Date of Registration", render: fn record ->
                case Map.get(record, :registration_date) || Map.get(record, "registration_date") do
                  %Date{} = date -> Date.to_iso8601(date)
                  %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                  nil -> "—"
                  other -> to_string(other)
                end
              end},
            %{label: "Mobile", render: fn record ->
                Map.get(record, :mobile_number) ||
                  Map.get(record, "mobile_number") ||
                  "—"
              end},
            %{label: "Email", render: fn record ->
                Map.get(record, :email) ||
                  Map.get(record, "email") ||
                  "—"
              end},
            AttachmentHelpers.column("partnership_firms")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.PartnershipFirm.PartnershipFirmLive.FormComponent,
              inner_id: "partnership-firm-" <> to_string(app_id || :new),
              layout_key: "partnership_firms",
              module_assigns: %{
                application_id: app_id,
                udv: partnership_firm_udv
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: app_id,
                  udv: partnership_firm_udv
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: app_id,
                  partnership_firm: record,
                  udv: partnership_firm_udv
                }
              }
            end
          }
        }
      ]

    tabs = [
      [
        "companies-tab",
        ["text", "Companies"],
        [
          "multi",
          [
            ["text", "Review existing companies and add or edit records.", [class: "text-xs text-gray-500 pb-2"]],
            company_table_form
          ]
        ]
      ],
      [
        "sole-props-tab",
        ["text", "Sole Proprietorships"],
        [
          "multi",
          [
            ["text", "Review existing sole proprietorships and add or edit records.", [class: "text-xs text-gray-500 pb-2"]],
            sole_prop_table_form
          ]
        ]
      ],
      [
        "partnership-firms-tab",
        ["text", "Partnership Firms"],
        [
          "multi",
          [
            ["text", "Review existing partnership firms and add or edit records.", [class: "text-xs text-gray-500 pb-2"]],
            partnership_firm_table_form
          ]
        ]
      ]
    ]

    [
      [
        "create_entities",
        ["text", "Create Entities"],
        ["tabs", tabs]
      ]
    ]
  end
end

# Unified Ownership/Dependent Info Action
unified_ownership_info_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props = (Map.get(application, :sole_proprietorships, []) || [])
      |> Enum.filter(fn sp ->
        applicant_type = Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")
        applicant_type == "Applicant"
      end)

    sole_prop_dependent_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:age_in_years, :is_earning, :is_student, :occupation, :relationship_with_borrower, :name, :gender, :martial_status],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Occupation*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    # Company ownership tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)

        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        ownership_info =
          Map.get(company, :ownership_info) ||
            Map.get(company, "ownership_info") ||
            []

        ownership_records =
          cond do
            is_list(ownership_info) -> ownership_info
            is_map(ownership_info) -> [ownership_info]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Ownership Info",
              records: ownership_records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  Map.get(record, :uuid) ||
                  Map.get(record, "uuid") ||
                  Map.get(record, :temp_id) ||
                  Map.get(record, "temp_id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Name", render: fn record ->
                    Map.get(record, :name) ||
                      Map.get(record, "name") ||
                      "—"
                  end},
                %{label: "Owner Type", render: fn record ->
                    Map.get(record, :owner_type) ||
                      Map.get(record, "owner_type") ||
                      "—"
                  end},
                %{label: "Share In Profit", render: fn record ->
                    value =
                      Map.get(record, :share_in_profit) ||
                        Map.get(record, "share_in_profit")

                    cond do
                      value in [nil, ""] -> "—"
                      true -> to_string(value)
                    end
                  end},
                AttachmentHelpers.column("ownership_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.OwnershipInfoLive.FormComponent,
                  inner_id: "company-ownership-info-" <> tab_id,
                  layout_key: "ownership_info",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      ownership_info: record
                    }
                  }
                end
              }
            }
          ]

        [
          "ownership-info-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "Review owners, roles, and share in profit for this company.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies-ownership",
            ["text", "No Companies"],
            ["text", "Create a company before adding ownership information."]
          ]]

        data ->
          data
      end

    # Sole prop dependent info tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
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
                AttachmentHelpers.column("sole_proprietorship_dependent_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.DependentInfoLive.FormComponent,
                  inner_id: "dependent-info-" <> tab_id,
                  layout_key: "sole_proprietorship_dependent_info",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                    udv: sole_prop_dependent_info_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      udv: sole_prop_dependent_info_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      dependent_info: record,
                      udv: sole_prop_dependent_info_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "dependent-info-" <> tab_id,
          ["text", Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"],
          [
            "multi",
            [
              ["text", "Capture and maintain dependent family member information.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-dependent",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before capturing dependent information."]
          ]]

        data ->
          data
      end

    # Partnership firm ownership info tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id")
        tab_id = to_string(pf_id || :new)

        pf_name =
          Map.get(pf, :name) ||
            Map.get(pf, "name") ||
            "Partnership Firm"

        ownership_info =
          Map.get(pf, :partnership_firm_ownership_info) ||
            Map.get(pf, "partnership_firm_ownership_info") ||
            []

        ownership_records =
          cond do
            is_list(ownership_info) -> ownership_info
            is_map(ownership_info) -> [ownership_info]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Ownership Info",
              records: ownership_records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  Map.get(record, :uuid) ||
                  Map.get(record, "uuid") ||
                  Map.get(record, :temp_id) ||
                  Map.get(record, "temp_id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Name", render: fn record ->
                    Map.get(record, :name) ||
                      Map.get(record, "name") ||
                      "—"
                  end},
                %{label: "Owner Type", render: fn record ->
                    Map.get(record, :owner_type) ||
                      Map.get(record, "owner_type") ||
                      "—"
                  end},
                %{label: "Share In Profit", render: fn record ->
                    value =
                      Map.get(record, :share_in_profit) ||
                        Map.get(record, "share_in_profit")

                    cond do
                      value in [nil, ""] -> "—"
                      true -> to_string(value)
                    end
                  end},
                AttachmentHelpers.column("partnership_firm_ownership_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.OwnershipInfoLive.FormComponent,
                  inner_id: "partnership-firm-ownership-info-" <> tab_id,
                  layout_key: "partnership_firm_ownership_info",
                  module_assigns: %{
                    application_id: app_id,
                    partnership_firm_id: pf_id,
                    partnership_firm_name: pf_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      ownership_info: record
                    }
                  }
                end
              }
            }
          ]

        [
          "partnership-firm-ownership-info-" <> tab_id,
          ["text", pf_name],
          [
            "multi",
            [
              ["text", "Review owners, roles, and share in profit for this partnership firm.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-ownership",
            ["text", "No Partnership Firms"],
            ["text", "Create a partnership firm before adding ownership information."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-ownership-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-dependent-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-ownership-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-ownership-info", ["text", "Ownership / Dependent Information"], ["tabs", tab_groups]]]
  end
end

create_entities_action_encoded = create_entities_action_ast |> Macro.to_string() |> Base.encode64()

unified_ownership_info_action_encoded = unified_ownership_info_action_ast |> Macro.to_string() |> Base.encode64()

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
        [:applied_loan_amount, :applied_loan_tenure],
        message: "This field is required!"
      )
        |> then(fn cs ->
          udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
          udf_required_fields = []

          Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
            case Map.fetch(udfd, field_name) do
              {:ok, value} when value in [nil, "", []] ->
                Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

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
          |> Map.put("affordable_emi", emi)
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
        ["text", "Enter loan requirement details such as loan amount, tenure, interest rate, affordable EMI, and end use.", [class: "text-xs text-gray-500 pb-2"]],
        table_form,
        ["text", "Lender Credit team to tick the 'Loan Details, Tenure & ROI Verified' checkbox after verifying loan details.", [class: "text-m text-black-500 pb-2"]],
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
  alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
alias DashWeb.Utils.Layout, as: LayoutUtils
  fn application, _user ->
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
              label: "Anchor/Buyer ID",
              render: fn rec -> format_text.(Map.get(rec, :lender_unique_id) || Map.get(rec, "lender_unique_id")) end
            },
            %{
              label: "Anchor/Buyer Name",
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
        ["text", "Review and manage application overview details including borrower information, status, priority, and current stage.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]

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

# Unified KYC Info Action
unified_kyc_info_action_ast = quote do
  alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
  alias DashWeb.Utils.Layout, as: LayoutUtils
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_kyc_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:document_type, :document_uid, :verification_status],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Self Attested*", "Document Uploaded*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    company_kyc_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:document_type, :document_uid, :issued_by, :verification_status],
        message: "This field is required!"
      )
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    partnership_firm_kyc_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:document_type, :document_uid, :issued_by, :verification_status],
        message: "This field is required!"
      )
    end

    # Company KYC tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)

        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        kyc_info =
          Map.get(company, :company_kyc_info) ||
            Map.get(company, "company_kyc_info") ||
            []

        kyc_records =
          cond do
            is_list(kyc_info) -> kyc_info
            is_map(kyc_info) -> [kyc_info]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "KYC Information",
              records: kyc_records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  Map.get(record, :uuid) ||
                  Map.get(record, "uuid") ||
                  Map.get(record, :temp_id) ||
                  Map.get(record, "temp_id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Document Type", render: fn record ->
                    Map.get(record, :document_type) ||
                      Map.get(record, "document_type") ||
                      "—"
                  end},
                %{label: "Document UID", render: fn record ->
                    Map.get(record, :document_uid_v1) ||
                      Map.get(record, "document_uid_v1") ||
                      Map.get(record, :document_uid) ||
                      Map.get(record, "document_uid") ||
                      "—"
                  end},
                %{label: "Verification Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      "—"
                  end},
                AttachmentHelpers.column("company_kyc_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.KycInfoLive.FormComponent,
                  inner_id: "company-kyc-info-" <> tab_id,
                  layout_key: "company_kyc_info",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name,
                    udv: company_kyc_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      udv: company_kyc_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      kyc_info: record,
                      udv: company_kyc_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "company-kyc-info-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "Track KYB/KYC documents, statuses, and renewals.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies-kyc",
            ["text", "No Companies"],
            ["text", "Create a company before adding KYC information."]
          ]]

        data ->
          data
      end

    # Sole prop KYC tabs (with full validation logic)
    sole_prop_tabs =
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
                    udv: sole_prop_kyc_udv
                  }
                ],
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: sp.id,
                      sole_proprietorship_name: sp.name,
                      kyc_info: record,
                      udv: sole_prop_kyc_udv
                    }
                  }
                end
              }
            }
          ]

        [
          tab_id,
          ["text", (sp.name <> " (" <> sp.applicant_type <> ")") || "Sole Proprietor"],
          [
            "multi",
            [
              ["text", "Review KYC & BKYC proofs and ensure attachments are captured before proceeding.", [class: "text-xs text-gray-500 pb-2"]],
              validation_layout,
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-kyc",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding KYC information."]
          ]]

        data ->
          data
      end

    # Partnership firm KYC tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id") || :new
        tab_id = to_string(pf_id)

        kyc_entries = Map.get(pf, :partnership_firm_kyc_info, []) || []

        table_form =
          [
            "table_form",
            %{
              title: "KYC Information",
              records: kyc_entries,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  Map.get(record, :uuid) ||
                  Map.get(record, "uuid") ||
                  Map.get(record, :temp_id) ||
                  Map.get(record, "temp_id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Document Type", render: fn record ->
                    Map.get(record, :document_type) ||
                      Map.get(record, "document_type") ||
                      "—"
                  end},
                %{label: "Document UID", render: fn record ->
                    Map.get(record, :document_uid) ||
                      Map.get(record, "document_uid") ||
                      "—"
                  end},
                %{label: "Verification Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      "—"
                  end},
                AttachmentHelpers.column("partnership_firm_kyc_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.KycInfoLive.FormComponent,
                  inner_id: "partnership-firm-kyc-info-" <> tab_id,
                  layout_key: "partnership_firm_kyc_info",
                  module_assigns: %{
                    application_id: app_id,
                    partnership_firm_id: pf_id,
                    partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                    udv: partnership_firm_kyc_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                      udv: partnership_firm_kyc_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                      kyc_info: record,
                      udv: partnership_firm_kyc_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "partnership-firm-kyc-info-" <> tab_id,
          ["text", Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"],
          [
            "multi",
            [
              ["text", "Track KYC documents, statuses, and renewals.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-kyc",
            ["text", "No Partnership Firms"],
            ["text", "Create a partnership firm before adding KYC information."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-kyc-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-kyc-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-kyc-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-kyc-info", ["text", "KYC Information"], ["tabs", tab_groups]]]
  end
end

unified_kyc_info_action_encoded = unified_kyc_info_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Bank Account Action
unified_bank_account_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_bank_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:bank_name, :account_holder_name, :account_number, :account_type, :branch_name, :ifsc_code, :account_age, :repayment_account, :comments_on_banking, :repayment_account],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Repayment Account"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    company_bank_account_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:bank_name, :account_number, :account_holder_name, :account_type],
        message: "This field is required!"
      )
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    partnership_firm_bank_account_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:bank_name, :account_number, :account_holder_name, :account_type],
        message: "This field is required!"
      )
    end

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "—"
        "" -> "—"
        other -> to_string(other)
      end
    end

    # Company Bank Account Tabs
    company_tabs =
      companies
      |> Enum.flat_map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        financial_info =
          Map.get(company, :company_financial_info) ||
            Map.get(company, "company_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        bank_accounts =
          financial_info
          |> Map.get(:company_bank_accounts) ||
            Map.get(financial_info, "company_bank_accounts") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        cond do
          financial_info_id in [nil, ""] -> []
          true ->
            table_form =
              [
                "table_form",
                %{
                  title: "Bank Accounts",
                  records: bank_accounts,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Bank Name", render: fn record ->
                        Map.get(record, :bank_name) ||
                          Map.get(record, "bank_name") ||
                          "—"
                      end},
                    %{label: "Account Number", render: fn record ->
                        Map.get(record, :account_number) ||
                          Map.get(record, "account_number") ||
                          "—"
                      end},
                    %{label: "Account Type", render: fn record ->
                        Map.get(record, :account_type) ||
                          Map.get(record, "account_type") ||
                          "—"
                      end},
                    %{label: "Repayment Account", render: fn record ->
                        value = Map.get(record, :repayment_account) || Map.get(record, "repayment_account")
                        cond do
                          value in [true, "true", "True"] -> "Yes"
                          value in [false, "false", "False"] -> "No"
                          true -> "—"
                        end
                      end},
                    AttachmentHelpers.column("company_bank_accounts")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.Company.CompanyBankAccountLive.FormComponent,
                      inner_id: "company-bank-account-" <> to_string(company_id || :new),
                      layout_key: "company_bank_accounts",
                      module_assigns: %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        company_financial_info_id: financial_info_id,
                        udv: company_bank_account_udv
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          udv: company_bank_account_udv
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_bank_account: record,
                          udv: company_bank_account_udv
                        }
                      }
                    end
                  }
                }
              ]

            [[
              "company-bank-account-" <> to_string(company_id || :new),
              ["text", company_name],
              [
                "multi",
                [
                  ["text", "Manage bank accounts for this company.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]
            ]]
        end
      end)
      |> case do
        [] ->
          [[
            "no-companies-bank-account",
            ["text", "No Financial Information"],
            ["text", "Create company financial information before adding bank accounts."]
          ]]

        data ->
          data
      end

    # Sole Proprietorship Bank Account Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)

        financial_info =
          case Map.get(sp, :sole_proprietorship_financial_info) do
            list when is_list(list) -> List.first(list)
            %{} = info -> info
            _ -> nil
          end

        financial_info_id = financial_info && (Map.get(financial_info, :id) || Map.get(financial_info, "id"))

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
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Bank", render: fn record ->
                    Map.get(record, :bank_name) ||
                      Map.get(record, "bank_name") ||
                      "-"
                  end},
                %{label: "Account Number", render: fn record ->
                    Map.get(record, :account_number) ||
                      Map.get(record, "account_number") ||
                      "-"
                  end},
                %{label: "Type", render: fn record ->
                    Map.get(record, :account_type) ||
                      Map.get(record, "account_type") ||
                      "-"
                  end},
                %{label: "Repayment?", render: fn record ->
                    value = Map.get(record, :repayment_account) || Map.get(record, "repayment_account")
                    cond do
                      value in [true, "true", "True"] -> "Yes"
                      value in [false, "false", "False"] -> "No"
                      true -> "—"
                    end
                  end},
                AttachmentHelpers.column("sole_proprietorship_bank_accounts")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.FormComponent,
                  inner_id: "bank-account-" <> tab_id,
                  layout_key: "sole_proprietorship_bank_accounts",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                    sole_proprietorship_financial_info_id: financial_info_id,
                    udv: sole_prop_bank_info_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      sole_proprietorship_financial_info_id: financial_info_id,
                      udv: sole_prop_bank_info_udv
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
                      sole_proprietorship_bank_account: record,
                      udv: sole_prop_bank_info_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "bank-accounts-" <> tab_id,
          ["text", Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"],
          [
            "multi",
            [
              ["text", "Review and manage bank account details for this sole proprietorship.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-bank-account",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding banking information."]
          ]]

        data ->
          data
      end

    # Partnership Firm Bank Account Tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id")
        pf_name =
          Map.get(pf, :name) ||
            Map.get(pf, "name") ||
            "Partnership Firm"

        financial_info =
          Map.get(pf, :partnership_firm_financial_info) ||
            Map.get(pf, "partnership_firm_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        bank_accounts =
          financial_info
          |> Map.get(:partnership_firm_bank_accounts) ||
            Map.get(financial_info, "partnership_firm_bank_accounts") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        cond do
          financial_info_id in [nil, ""] -> []
          true ->
            table_form =
              [
                "table_form",
                %{
                  title: "Bank Accounts",
                  records: bank_accounts,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Bank Name", render: fn record ->
                        Map.get(record, :bank_name) ||
                          Map.get(record, "bank_name") ||
                          "—"
                      end},
                    %{label: "Account Number", render: fn record ->
                        Map.get(record, :account_number) ||
                          Map.get(record, "account_number") ||
                          "—"
                      end},
                    %{label: "Account Type", render: fn record ->
                        Map.get(record, :account_type) ||
                          Map.get(record, "account_type") ||
                          "—"
                      end},
                    %{label: "Repayment Account", render: fn record ->
                        value = Map.get(record, :repayment_account) || Map.get(record, "repayment_account")
                        cond do
                          value in [true, "true", "True"] -> "Yes"
                          value in [false, "false", "False"] -> "No"
                          true -> "—"
                        end
                      end},
                    AttachmentHelpers.column("partnership_firm_bank_accounts")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.PartnershipFirm.PartnershipFirmBankAccountLive.FormComponent,
                      inner_id: "partnership-firm-bank-account-" <> to_string(pf_id || :new),
                      layout_key: "partnership_firm_bank_accounts",
                      module_assigns: %{
                        application_id: app_id,
                        partnership_firm_id: pf_id,
                        partnership_firm_name: pf_name,
                        partnership_firm_financial_info_id: financial_info_id,
                        udv: partnership_firm_bank_account_udv
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          partnership_firm_id: pf_id,
                          partnership_firm_name: pf_name,
                          partnership_firm_financial_info_id: financial_info_id,
                          udv: partnership_firm_bank_account_udv
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          application_id: app_id,
                          partnership_firm_id: pf_id,
                          partnership_firm_name: pf_name,
                          partnership_firm_financial_info_id: financial_info_id,
                          partnership_firm_bank_account: record,
                          udv: partnership_firm_bank_account_udv
                        }
                      }
                    end
                  }
                }
              ]

            [[
              "partnership-firm-bank-account-" <> to_string(pf_id || :new),
              ["text", pf_name],
              [
                "multi",
                [
                  ["text", "Manage bank accounts for this partnership firm.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]
            ]]
        end
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-bank-account",
            ["text", "No Financial Information"],
            ["text", "Create partnership firm financial information before adding bank accounts."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-bank-account-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-bank-account-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-bank-account-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-bank-account", ["text", "Bank Accounts"], ["tabs", tab_groups]]]
  end
end

unified_bank_account_action_encoded = unified_bank_account_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Banking Analysis Action
unified_banking_analysis_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_banking_analysis_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:statement_from, :statement_to, :last_transaction_date, :average_bank_balance],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = [""]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
      |> then(fn cs ->
        sole_proprietorship_hygiene_check = Ecto.Changeset.get_field(cs, :sole_proprietorship_hygiene_check) || %{}
        hygiene_checks_fields = [:no_of_emi_bounces, :no_of_iw_cheque_returns]
        Enum.reduce(hygiene_checks_fields, cs, fn field_name, acc ->
          case Map.fetch(sole_proprietorship_hygiene_check, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :sole_proprietorship_hygiene_check, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    partnership_firm_banking_analysis_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:statement_from, :statement_to, :average_bank_balance],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["ABB Multiplier*", "ABB * Multiplier (Amt)*", "Verification Status*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    company_banking_analysis_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:statement_from, :statement_to, :average_bank_balance],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["ABB Multiplier*", "ABB * Multiplier (Amt)*", "Verification Status*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "—"
        "" -> "—"
        other -> to_string(other)
      end
    end

    format_date = fn value ->
      case value do
        %Date{} = date -> Date.to_iso8601(date)
        %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
        nil -> "—"
        "" -> "—"
        other -> to_string(other)
      end
    end

    # Company Banking Analysis Tabs
    company_tabs =
      companies
      |> Enum.flat_map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        financial_info =
          Map.get(company, :company_financial_info) ||
            Map.get(company, "company_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        bank_accounts =
          financial_info
          |> Map.get(:company_bank_accounts) ||
            Map.get(financial_info, "company_bank_accounts") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        Enum.flat_map(bank_accounts, fn bank_account ->
          bank_account_id = Map.get(bank_account, :id) || Map.get(bank_account, "id")
          account_number = Map.get(bank_account, :account_number) || Map.get(bank_account, "account_number") || "Account"
          bank_name = Map.get(bank_account, :bank_name) || Map.get(bank_account, "bank_name") || "Bank"

          banking_analyses =
            bank_account
            |> Map.get(:company_banking_analysis) ||
              Map.get(bank_account, "company_banking_analysis") ||
              []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          analysis_id = banking_analyses |> Enum.find_value(fn r -> Map.get(r, :id) || Map.get(r, "id") end)

          cond do
            financial_info_id in [nil, ""] -> []
            bank_account_id in [nil, ""] -> []
            true ->
              table_form =
                [
                  "table_form",
                  %{
                    title: "Banking Analysis",
                    records: banking_analyses,
                    row_id: fn record ->
                      Map.get(record, :id) ||
                        Map.get(record, "id") ||
                        to_string(System.unique_integer([:positive]))
                    end,
                    columns: [
                      %{label: "Statement Period", render: fn record ->
                          from = format_date.(Map.get(record, :statement_from) || Map.get(record, "statement_from"))
                          to = format_date.(Map.get(record, :statement_to) || Map.get(record, "statement_to"))
                          cond do
                            from == "—" and to == "—" -> "—"
                            true -> Enum.join(Enum.reject([from, to], &(&1 == "—")), " → ")
                          end
                        end},
                      %{label: "Average Balance", render: fn record ->
                          format_money.(Map.get(record, :average_bank_balance) || Map.get(record, "average_bank_balance"))
                        end},
                      %{label: "Last Transaction", render: fn record ->
                          format_date.(Map.get(record, :last_transaction_date) || Map.get(record, "last_transaction_date"))
                        end},
                      AttachmentHelpers.column("company_banking_analysis")
                    ],
                    form: %{
                      action_form: [
                        target_module: DashWeb.Company.CompanyBankingAnalysisLive.FormComponent,
                        inner_id: "company-banking-analysis-" <> to_string(bank_account_id || :new) <> (if analysis_id, do: "-" <> to_string(analysis_id), else: "-new"),
                        layout_key: "company_banking_analysis",
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_bank_account_id: bank_account_id,
                        company_bank_name: bank_name,
                        udv: company_banking_analysis_udv
                        }
                      ],
                      on_new: fn _ctx ->
                        %{
                          action: :new,
                          module_assigns: %{
                            application_id: app_id,
                            company_id: company_id,
                            company_name: company_name,
                            company_financial_info_id: financial_info_id,
                            company_bank_account_id: bank_account_id,
                          company_bank_name: bank_name,
                          udv: company_banking_analysis_udv
                          }
                        }
                      end,
                      on_edit: fn record, _ctx ->
                        %{
                          action: :edit,
                          module_assigns: %{
                            application_id: app_id,
                            company_id: company_id,
                            company_name: company_name,
                            company_financial_info_id: financial_info_id,
                            company_bank_account_id: bank_account_id,
                            company_bank_name: bank_name,
                          company_banking_analysis: record,
                          udv: company_banking_analysis_udv
                          }
                        }
                      end
                    }
                  }
                ]

              [[
                "company-banking-analysis-" <> to_string(bank_account_id || :new) <> (if analysis_id, do: "-" <> to_string(analysis_id), else: "-new"),
                ["text", Enum.join([company_name, bank_name], " • ")],
                [
                  "multi",
                  [
                    ["text", "Analyze banking activity including average balances, CC/OD utilization, and statement periods.", [class: "text-xs text-gray-500 pb-2"]],
                    table_form
                  ]
                ]
              ]]
          end
        end)
      end)
      |> case do
        [] ->
          [[
            "no-companies-banking-analysis",
            ["text", "No Bank Accounts"],
            ["text", "Add company bank accounts before performing banking analysis."]
          ]]

        data ->
          data
      end

    # Sole Proprietorship Banking Analysis Tabs
    sole_prop_tabs =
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
            account_id = Map.get(account, :id) || Map.get(account, "id") || :new
            label = [Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor", Map.get(account, :bank_name) || Map.get(account, "bank_name") || "Bank"] |> Enum.reject(&is_nil/1) |> Enum.join(" • ")
            analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []

            analysis_id = analyses |> Enum.find_value(fn r -> Map.get(r, :id) || Map.get(r, "id") end)

            table_form =
              [
                "table_form",
                %{
                  title: "Banking Analysis",
                  records: analyses,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Statement From", render: fn record ->
                        case Map.get(record, :statement_from) || Map.get(record, "statement_from") do
                          nil -> "-"
                          %Date{} = date -> Date.to_string(date)
                          date_str when is_binary(date_str) -> date_str
                          other -> to_string(other)
                        end
                      end},
                    %{label: "Statement To", render: fn record ->
                        case Map.get(record, :statement_to) || Map.get(record, "statement_to") do
                          nil -> "-"
                          %Date{} = date -> Date.to_string(date)
                          date_str when is_binary(date_str) -> date_str
                          other -> to_string(other)
                        end
                      end},
                    %{label: "Last Txn", render: fn record ->
                        case Map.get(record, :last_transaction_date) || Map.get(record, "last_transaction_date") do
                          nil -> "-"
                          %Date{} = date -> Date.to_string(date)
                          date_str when is_binary(date_str) -> date_str
                          other -> to_string(other)
                        end
                      end},
                    %{label: "Avg Balance", render: fn record ->
                        case Map.get(record, :average_bank_balance) || Map.get(record, "average_bank_balance") do
                          %Money{} = money -> Money.to_string(money)
                          %{amount: amount} -> to_string(amount)
                          nil -> "-"
                          other -> to_string(other)
                        end
                      end},
                    AttachmentHelpers.column("sole_proprietorship_banking_analysis")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.SoleProprietorship.SoleProprietorshipBankingAnalysisLive.FormComponent,
                      inner_id: "bank-analysis-" <> to_string(account_id || :new) <> (if analysis_id, do: "-" <> to_string(analysis_id), else: "-new"),
                      layout_key: "sole_proprietorship_banking_analysis",
                      module_assigns: %{
                        sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                        sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                        sole_proprietorship_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                        sole_proprietorship_bank_account_id: Map.get(account, :id) || Map.get(account, "id"),
                      sole_proprietorship_bank_name: Map.get(account, :bank_name) || Map.get(account, "bank_name"),
                      udv: sole_prop_banking_analysis_udv
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                          sole_proprietorship_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                          sole_proprietorship_bank_account_id: Map.get(account, :id) || Map.get(account, "id"),
                        sole_proprietorship_bank_name: Map.get(account, :bank_name) || Map.get(account, "bank_name"),
                        udv: sole_prop_banking_analysis_udv
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                          sole_proprietorship_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                          sole_proprietorship_bank_account_id: Map.get(account, :id) || Map.get(account, "id"),
                          sole_proprietorship_bank_name: Map.get(account, :bank_name) || Map.get(account, "bank_name"),
                        sole_proprietorship_banking_analysis: record,
                        udv: sole_prop_banking_analysis_udv
                        }
                      }
                    end
                  }
                }
              ]

            [
              "bank-analysis-" <> to_string(account_id || :new) <> (if analysis_id, do: "-" <> to_string(analysis_id), else: "-new"),
              ["text", label],
              [
                "multi",
                [
                  ["text", "Evaluate statement periods and utilisation metrics captured for this bank account.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]
            ]
          end)
        end)
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-banking-analysis",
            ["text", "No Bank Accounts"],
            ["text", "Add sole proprietorship banking information before recording analysis details."]
          ]]

        data ->
          data
      end

    # Partnership firm banking analysis tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        financial_infos =
          case Map.get(pf, :partnership_firm_financial_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        financial_infos
        |> Enum.flat_map(fn info ->
          bank_accounts =
            case Map.get(info, :partnership_firm_bank_accounts) do
              list when is_list(list) -> list
              %{} = account -> [account]
              _ -> []
            end

          bank_accounts
          |> Enum.map(fn account ->
            account_id = Map.get(account, :id) || Map.get(account, "id")
            bank_name = Map.get(account, :bank_name) || Map.get(account, "bank_name") || "Bank"
            pf_name = Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"
            label = "#{pf_name} - #{bank_name}"

            analysis =
              Map.get(account, :partnership_firm_banking_analysis) ||
                Map.get(account, "partnership_firm_banking_analysis")

            analysis_record =
              case analysis do
                list when is_list(list) -> List.first(list) || %{}
                %{} = record -> record
                _ -> %{}
              end

            form_action = if analysis_record in [nil, %{}], do: :new, else: :edit
            analysis_id = if form_action == :edit do
              case analysis_record do
                %{} = a -> Map.get(a, :id) || Map.get(a, "id")
                _ -> nil
              end
            else
              nil
            end

            financial_info_id = Map.get(info, :id) || Map.get(info, "id")

            analysis_form =
              [
                "action_form",
                [
                  target_module: DashWeb.PartnershipFirm.PartnershipFirmBankingAnalysisLive.FormComponent,
                  inner_id: "partnership-firm-banking-analysis-" <> to_string(account_id || :new) <> (if form_action == :new, do: "-new", else: "-" <> to_string(analysis_id)),
                  layout_key: "partnership_firm_banking_analysis",
                  action: form_action,
                  module_assigns:
                    if form_action == :edit do
                      %{
                        application_id: app_id,
                        partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                        partnership_firm_name: pf_name,
                        partnership_firm_financial_info_id: financial_info_id,
                        partnership_firm_bank_account_id: account_id,
                        partnership_firm_bank_name: bank_name,
                        partnership_firm_banking_analysis: analysis_record,
                        assoc_udf_schemas: %{},
                        udv: partnership_firm_banking_analysis_udv
                      }
                    else
                      %{
                        application_id: app_id,
                        partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                        partnership_firm_name: pf_name,
                        partnership_firm_financial_info_id: financial_info_id,
                        partnership_firm_bank_account_id: account_id,
                        partnership_firm_bank_name: bank_name,
                        assoc_udf_schemas: %{},
                        udv: partnership_firm_banking_analysis_udv
                      }
                    end
                ]
              ]

            [
              "partnership-firm-bank-analysis-" <> to_string(account_id || :new) <> (if form_action == :new, do: "-new", else: "-" <> to_string(analysis_id)),
              ["text", label],
              [
                "multi",
                [
                  ["text", "Evaluate statement periods and utilisation metrics captured for this bank account.", [class: "text-xs text-gray-500 pb-2"]],
                  analysis_form
                ]
              ]
            ]
          end)
        end)
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-banking-analysis",
            ["text", "No Bank Accounts"],
            ["text", "Add partnership firm banking information before recording analysis details."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-banking-analysis-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-banking-analysis-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-banking-analysis-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-banking-analysis", ["text", "Banking Analysis"], ["tabs", tab_groups]]]
  end
end

unified_banking_analysis_action_encoded = unified_banking_analysis_action_ast |> Macro.to_string() |> Base.encode64()

unified_banking_breakdowns_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_banking_analysis_breakdowns_udv = fn changeset ->
      changeset
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Month*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
      |> then(fn cs ->
        sole_proprietorship_banking_analysis_breakdown_credit = Ecto.Changeset.get_field(cs, :sole_proprietorship_banking_analysis_breakdown_credit) || %{}
        credit_fields = [:business_credits]
        Enum.reduce(credit_fields, cs, fn field_name, acc ->
          case Map.fetch(sole_proprietorship_banking_analysis_breakdown_credit, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :sole_proprietorship_banking_analysis_breakdown_credit, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    company_banking_analysis_breakdowns_udv = fn changeset ->
      changeset
      |> then(fn cs ->
        breakdown_credit =
          Ecto.Changeset.get_field(cs, :company_banking_analysis_breakdown_credit) || %{}

        credit_fields = [:total_credits]
        Enum.reduce(credit_fields, cs, fn field_name, acc ->
          case Map.fetch(breakdown_credit, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :company_banking_analysis_breakdown_credit, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    partnership_firm_banking_analysis_breakdowns_udv = fn changeset ->
      changeset
      |> then(fn cs ->
        breakdown_credit =
          Ecto.Changeset.get_field(cs, :partnership_firm_banking_analysis_breakdown_credit) || %{}

        credit_fields = [:total_credits]
        Enum.reduce(credit_fields, cs, fn field_name, acc ->
          case Map.fetch(breakdown_credit, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :partnership_firm_banking_analysis_breakdown_credit, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    # Company Banking Breakdowns Tabs
    company_tabs =
      companies
      |> Enum.flat_map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        financial_info =
          Map.get(company, :company_financial_info) ||
            Map.get(company, "company_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        bank_accounts =
          financial_info
          |> Map.get(:company_bank_accounts) ||
            Map.get(financial_info, "company_bank_accounts") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = account -> [account]
            _ -> []
          end

        bank_accounts
        |> Enum.flat_map(fn account ->
          account_id = Map.get(account, :id) || Map.get(account, "id")
          bank_name = Map.get(account, :bank_name) || Map.get(account, "bank_name") || "Bank"

          analyses =
            account
            |> Map.get(:company_banking_analysis) ||
              Map.get(account, "company_banking_analysis") ||
              []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          Enum.map(analyses, fn analysis ->
            analysis_id = Map.get(analysis, :id) || Map.get(analysis, "id") || :new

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

            label = [company_name, bank_name, period_label]
              |> Enum.reject(&is_nil/1)
              |> Enum.join(" • ")

            breakdowns = Map.get(analysis, :company_banking_analysis_breakdowns) ||
              Map.get(analysis, "company_banking_analysis_breakdowns") ||
              []

            breakdown_records =
              case breakdowns do
                nil -> []
                list when is_list(list) -> list
                %{} = record -> [record]
                _ -> []
              end

            breakdown_id = breakdown_records |> Enum.find_value(fn r -> Map.get(r, :id) || Map.get(r, "id") end)

            table_form =
              [
                "table_form",
                %{
                  title: "Banking Analysis Breakdowns",
                  records: breakdown_records,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Month", render: fn record ->
                        Map.get(record, :month) || Map.get(record, "month") || "-"
                      end},
                    %{label: "Business Credits", render: fn record ->
                        credit = Map.get(record, :company_banking_analysis_breakdown_credit) ||
                          Map.get(record, "company_banking_analysis_breakdown_credit") ||
                          %{}
                        format_money.(Map.get(credit, :business_credits) || Map.get(credit, "business_credits"))
                      end},
                    %{label: "Non-Business Credits", render: fn record ->
                        credit = Map.get(record, :company_banking_analysis_breakdown_credit) ||
                          Map.get(record, "company_banking_analysis_breakdown_credit") ||
                          %{}
                        format_money.(Map.get(credit, :non_business_credits) || Map.get(credit, "non_business_credits"))
                      end},
                    %{label: "Total Credits", render: fn record ->
                        credit = Map.get(record, :company_banking_analysis_breakdown_credit) ||
                          Map.get(record, "company_banking_analysis_breakdown_credit") ||
                          %{}
                        format_money.(Map.get(credit, :total_credits) || Map.get(credit, "total_credits"))
                      end},
                    %{label: "Operating Expenses", render: fn record ->
                        debit = Map.get(record, :company_banking_analysis_breakdown_debit) ||
                          Map.get(record, "company_banking_analysis_breakdown_debit") ||
                          %{}
                        format_money.(Map.get(debit, :operating_expenses) || Map.get(debit, "operating_expenses"))
                      end},
                    AttachmentHelpers.column("company_banking_analysis_breakdown")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.Company.CompanyBankingAnalysisBreakdownLive.FormComponent,
                      inner_id: "company-banking-breakdown-" <> to_string(account_id || :new) <> "-" <> to_string(analysis_id || :new) <> (if breakdown_id, do: "-" <> to_string(breakdown_id), else: "-new"),
                      layout_key: "company_banking_analysis_breakdown",
                      module_assigns: %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        company_financial_info_id: financial_info_id,
                        company_bank_account_id: account_id,
                        company_banking_analysis_id: analysis_id,
                        udv: company_banking_analysis_breakdowns_udv
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_bank_account_id: account_id,
                          company_banking_analysis_id: analysis_id,
                          udv: company_banking_analysis_breakdowns_udv
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_bank_account_id: account_id,
                          company_banking_analysis_id: analysis_id,
                          company_banking_analysis_breakdown: record,
                          udv: company_banking_analysis_breakdowns_udv
                        }
                      }
                    end
                  }
                }
              ]

            [
              "company-banking-breakdown-" <> to_string(account_id || :new) <> "-" <> to_string(analysis_id || :new) <> (if breakdown_id, do: "-" <> to_string(breakdown_id), else: "-new"),
              ["text", label],
              [
                "multi",
                [
                  ["text", "Review business credits, non-business credits, total credits, and operating expenses for this banking analysis breakdown.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]
            ]
          end)
        end)
      end)
      |> case do
        [] ->
          [[
            "no-companies-banking-breakdowns",
            ["text", "No Banking Analysis"],
            ["text", "Add company banking analysis before recording breakdown details."]
          ]]

        data ->
          data
      end

    # Sole Proprietorship Banking Breakdowns Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        %{
      "Unclassified manufacturing" => %{"U" => 20, "R" => 25},
      "Unclassified Wholesale trade" => %{"U" => 10, "R" => 15},
      "Unclassified Retail trade" => %{"U" => 20, "R" => 25},
      "Unclassified B2B Services" => %{"U" => 15, "R" => 20},
      "Unclassified B2C Services" => %{"U" => 25, "R" => 30},
      "Unclassified Transportation and logistics [ small veh owners]" => %{"U" => 25, "R" => 30},
      "Agriculture unclassified" => %{"U" => 25, "R" => 30},
      "Agriculture organic farming" => %{"U" => 25, "R" => 30},
      "Agriculture horticulture and floriculture" => %{"U" => 30, "R" => 35},
      "Agriculture Green house farming" => %{"U" => 40, "R" => 45},
      "Dairy farming unclassified" => %{"U" => 20, "R" => 25},
      "Dairy farming milk production" => %{"U" => 20, "R" => 25},
      "Dairy farming dairy products" => %{"U" => 25, "R" => 30},
      "Dairy farming cattle rearing" => %{"U" => 15, "R" => 20},
      "Poultry farming unclassified" => %{"U" => 10, "R" => 15},
      "Poultry farming egg production" => %{"U" => 10, "R" => 15},
      "Poultry farming boiler chicken farming" => %{"U" => 10, "R" => 20},
      "Poultry farming hatcheries" => %{"U" => 15, "R" => 20},
      "Fisheries and Aqua culture unclassified" => %{"U" => 20, "R" => 25},
      "Fisheries and Aqua culture fish farming" => %{"U" => 20, "R" => 25},
      "Fisheries and Aqua culture shrimp farming" => %{"U" => 25, "R" => 30},
      "Animal husbandry unclassified" => %{"U" => 15, "R" => 20},
      "Animal husbandry goat" => %{"U" => 15, "R" => 20},
      "Animal husbandry sheep" => %{"U" => 15, "R" => 20},
      "Animal husbandry pig" => %{"U" => 20, "R" => 25},
      "Bee keeping unclassified" => %{"U" => 25, "R" => 30},
      "Bee keeping apiary management" => %{"U" => 20, "R" => 25},
      "Bee keeping honey processing" => %{"U" => 30, "R" => 35},
      "Bee keeping bee wax products" => %{"U" => 25, "R" => 30},
      "Food processing unclassified" => %{"U" => 25, "R" => 30},
      "Food processing bakery products" => %{"U" => 30, "R" => 35},
      "Food processing pickle and sauce" => %{"U" => 25, "R" => 30},
      "Food processing spice grinding" => %{"U" => 35, "R" => 40},
      "Food processing flour mill" => %{"U" => 20, "R" => 25},
      "Food processing wafers, namkins" => %{"U" => 30, "R" => 35},
      "retail and trade unclassified" => %{"U" => 20, "R" => 25},
      "retail and trade stationery shops" => %{"U" => 15, "R" => 20},
      "retail and trade medical stores" => %{"U" => 20, "R" => 25},
      "retail and trade grocerry store" => %{"U" => 20, "R" => 25},
      "retail and trade agri supply stores" => %{"U" => 20, "R" => 25},
      "retail and trade mobile and accessories shops" => %{"U" => 20, "R" => 25},
      "retail and trade automobile sub-dealers" => %{"U" => 15, "R" => 20},
      "retail and trade Fruits and vegetables" => %{"U" => 35, "R" => 40},
      "wholesale trade unclassified" => %{"U" => 10, "R" => 15},
      "wholesale trade agri inputs and equipments" => %{"U" => 10, "R" => 15},
      "wholesale trade agri output" => %{"U" => 20, "R" => 25},
      "Handloon and Textile unclassified" => %{"U" => 25, "R" => 30},
      "Handloon and Textile weaving" => %{"U" => 30, "R" => 35},
      "Handloon and Textile kniting" => %{"U" => 25, "R" => 30},
      "Handloon and Textile dyeing and printing" => %{"U" => 30, "R" => 35},
      "Tailoring and garment making unclassified" => %{"U" => 25, "R" => 30},
      "Tailoring and garment making custom tailoring" => %{"U" => 20, "R" => 25},
      "Tailoring and garment making ready made garment production" => %{"U" => 25, "R" => 30},
      "Tailoring and garment making embroidery services" => %{"U" => 30, "R" => 35},
      "Water management and Irrigation unclassified" => %{"U" => 20, "R" => 25},
      "Water management and Irrigation tube well drilling" => %{"U" => 20, "R" => 25},
      "Water management and Irrigation drip irrigation" => %{"U" => 20, "R" => 25},
      "Water management and Irrigation water harvesting solutions" => %{"U" => 20, "R" => 25},
      "construction and building materials unclassified" => %{"U" => 15, "R" => 20},
      "construction and building materials brick making" => %{"U" => 20, "R" => 25},
      "construction and building materials sand and gravel supply" => %{"U" => 15, "R" => 20},
      "construction and building materials small-scale construction services" => %{"U" => 15, "R" => 20},
      "construction and building materials interior decoration" => %{"U" => 25, "R" => 30},
      "construction and building materials real estate brokerage" => %{"U" => 15, "R" => 20},
      "cottage industries unclassified" => %{"U" => 20, "R" => 25},
      "cottage industries soap" => %{"U" => 25, "R" => 30},
      "cottage industries candle" => %{"U" => 30, "R" => 35},
      "cottage industries packaging material" => %{"U" => 20, "R" => 25},
      "cottage industries basket weaving" => %{"U" => 30, "R" => 35},
      "cottage industries mat making" => %{"U" => 25, "R" => 30},
      "cottage industries toy making" => %{"U" => 25, "R" => 30},
      "renewable energy unclassified" => %{"U" => 20, "R" => 25},
      "renewable energy biogas production" => %{"U" => 25, "R" => 30},
      "renewable energy solar energy" => %{"U" => 20, "R" => 25},
      "renewable energy wind energy" => %{"U" => 20, "R" => 25},
      "Mechanized services unclassified" => %{"U" => 20, "R" => 25},
      "Mechanized services vehicle repair workshops" => %{"U" => 20, "R" => 25},
      "Mechanized services auto parts stores" => %{"U" => 15, "R" => 20},
      "Mechanized services car washing services" => %{"U" => 20, "R" => 25},
      "Mechanized services tractor and farm equipment rental" => %{"U" => 20, "R" => 25},
      "Mechanized services small machinery repair" => %{"U" => 20, "R" => 25},
      "Mechanized services welding and fabrication" => %{"U" => 25, "R" => 30},
      "Handicrafts unclassified" => %{"U" => 30, "R" => 35},
      "Handicrafts Pottery and ceramics" => %{"U" => 35, "R" => 40},
      "Handicrafts bamboo and cane products" => %{"U" => 30, "R" => 35},
      "Handicrafts wood, metal, glass carving" => %{"U" => 25, "R" => 30},
      "Herbal and medicinal plants unclassified" => %{"U" => 30, "R" => 35},
      "Herbal and medicinal plants cultivation of herbs" => %{"U" => 25, "R" => 30},
      "Herbal and medicinal plants manufacturing of herbs" => %{"U" => 30, "R" => 35},
      "Herbal and medicinal plants essential oil extraction" => %{"U" => 30, "R" => 35},
      "Educational services unclassified" => %{"U" => 25, "R" => 30},
      "Educational services Coaching Centers" => %{"U" => 30, "R" => 35},
      "Educational services skill development training" => %{"U" => 25, "R" => 30},
      "Educational services literacy programs" => %{"U" => 20, "R" => 25},
      "Educational services computer training" => %{"U" => 25, "R" => 30},
      "tourism unclassified" => %{"U" => 15, "R" => 20},
      "tourism homestays" => %{"U" => 20, "R" => 25},
      "tourism guide tours" => %{"U" => 15, "R" => 20},
      "tourism travel agencies" => %{"U" => 10, "R" => 15},
      "tourism local eateries" => %{"U" => 25, "R" => 30}
        }
      end)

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

    sole_prop_other_income_and_expenses_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:income_document_type],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Month 1 Revenue*", "Month 2 Revenue*", "Month 3 Revenue*"]

        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

            _ ->
              acc
          end
        end)
      end)
      |> then(fn cs ->
        sole_proprietorship_personal_expenses =
          Ecto.Changeset.get_field(cs, :sole_proprietorship_personal_expenses) || %{}

        personal_expenses_fields = [
          :house_rent_per_month,
          :children_education_per_month,
          :medical_cost_per_month,
          :other_personal_expense_per_month
        ]

        Enum.reduce(personal_expenses_fields, cs, fn field_name, acc ->
          case Map.fetch(sole_proprietorship_personal_expenses, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(
                acc,
                :sole_proprietorship_personal_expenses,
                "#{field_name} is required"
              )
              |> then(fn next_cs ->
                udfd = Ecto.Changeset.get_field(next_cs, :udfd) || %{}
                udf_required_fields = [
                  "Chit fund*",
                  "Electricity*",
                  "Groceries*",
                  "Health Insurance*",
                  "Life Insurance*"
                ]

                Enum.reduce(udf_required_fields, next_cs, fn field, udf_acc ->
                  case Map.fetch(udfd, field) do
                    {:ok, value} when value in [nil, "", []] ->
                      Ecto.Changeset.add_error(udf_acc, :udfd, "#{field} is required")

                    _ ->
                      udf_acc
                  end
                end)
              end)

            _ ->
              acc
          end
        end)
      end)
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

      is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
      is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

      cond do
        is_rural -> Map.get(margin_map, "R", 25)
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

      is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
      is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

      cond do
        is_rural -> Map.get(margin_map, "R", 25)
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
                Map.get(credit, :business_credits) ||
                  Map.get(credit, "business_credits")

              amount_paise = parse_money_paise.(business_credits_amount)

              case amount_paise do
                0 -> {sum, count}
                value -> {sum + value, count + 1}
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
          Map.get(financial_info, :sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_entries
        |> Enum.reduce(acc, fn itr, acc2 ->
          income_sources =
            Map.get(itr, :sole_proprietorship_income_sources) ||
              Map.get(itr, "sole_proprietorship_income_sources") ||
              []
            |> case do
              nil -> []
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          income_sources
          |> Enum.with_index()
          |> Enum.reduce(acc2, fn {record, record_idx}, acc3 ->
            udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

            per_month_sale_value =
              Map.get(udfd_record, "Per month Sale[Units/Quantity]") ||
                Map.get(udfd_record, "Per month Sale") ||
                Map.get(record, :value_1) ||
                Map.get(record, "Per month Sale")

            sale_price_value =
              Map.get(udfd_record, "Sale Price[Price per unit]") ||
                Map.get(udfd_record, "Sale Price") ||
                Map.get(record, :field_2) ||
                Map.get(record, "Sale Price")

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
            net_income_rupees = max(revenue_rupees - expense_rupees, 0)

            net_margin =
              if revenue_rupees > 0 do
                (net_income_rupees / revenue_rupees) * 100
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
      if is_number(foir_value) do
        :erlang.float_to_binary(foir_value * 1.0, decimals: 2) <> "%"
      else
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
      "EPL Loan",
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
    is_ubl2 = product == "UBL2"
    {overall_source_type_for_turnover, _} = cond do
      is_ubl2 ->
        if business_income_for_foir_paise >= kachha_income_for_foir_paise do
          {:banking_credit, business_income_for_foir_paise}
        else
          {:other_income, kachha_income_for_foir_paise}
        end
      true ->
        max_income_turnover = max(business_income_for_foir_paise, max(kachha_income_for_foir_paise, pd_income_for_foir_paise))
        cond do
          max_income_turnover == pd_income_for_foir_paise -> {:pd_income, pd_income_for_foir_paise}
          max_income_turnover == kachha_income_for_foir_paise -> {:other_income, kachha_income_for_foir_paise}
          true -> {:banking_credit, business_income_for_foir_paise}
        end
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

          itr_entries = Map.get(financial_info, :sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          itr_entries
          |> Enum.reduce(acc, fn itr, acc2 ->
            income_sources = Map.get(itr, :sole_proprietorship_income_sources) ||
              Map.get(itr, "sole_proprietorship_income_sources") ||
              []
              |> case do
                nil -> []
                list when is_list(list) -> list
                %{} = record -> [record]
                _ -> []
              end

            total_revenue_rupees = income_sources
            |> Enum.reduce(0, fn record, revenue_acc ->
              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
              per_month_sale = Map.get(udfd, "Per month Sale[Units/Quantity]") ||
                Map.get(udfd, "Per month Sale") ||
                Map.get(record, :value_1) ||
                Map.get(record, "Per month Sale")
              sale_price = Map.get(udfd, "Sale Price[Price per unit]") ||
                Map.get(udfd, "Sale Price") ||
                Map.get(record, :field_2) ||
                Map.get(record, "Sale Price")

              per_month_rupees = parse_udf_number.(per_month_sale)
              sale_price_rupees = parse_udf_number.(sale_price)
              revenue_acc + (per_month_rupees * sale_price_rupees)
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

                  is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
                  is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

                  # Match BRE logic: check rural first, then urban, default to urban
                  cond do
                    is_rural -> Map.get(margin_map, "R", 25)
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
                          sole_proprietorship_banking_analysis_id: analysis.id,
                          udv: sole_prop_banking_analysis_breakdowns_udv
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
                            sole_proprietorship_banking_analysis_id: analysis.id,
                            udv: sole_prop_banking_analysis_breakdowns_udv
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
                            sole_proprietorship_banking_analysis_breakdown: record,
                            udv: sole_prop_banking_analysis_breakdowns_udv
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
              foir_table = if show_foir_table_global do
                [
                  "list",
                  ["FOIR Calculation", foir_table_rows_global],
                  [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                ]
              else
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
            "no-sole-props-banking-breakdowns",
            ["text", "No Banking Analysis"],
            ["text", "Add sole proprietorship banking analysis before recording breakdown details."]
          ]]

        data ->
          data
      end

    # Partnership firm banking breakdowns tabs (nested under banking_analysis)
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        financial_infos =
          case Map.get(pf, :partnership_firm_financial_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        financial_infos
        |> Enum.flat_map(fn info ->
          bank_accounts =
            case Map.get(info, :partnership_firm_bank_accounts) do
              list when is_list(list) -> list
              %{} = account -> [account]
              _ -> []
            end

          bank_accounts
          |> Enum.flat_map(fn account ->
            analysis =
              Map.get(account, :partnership_firm_banking_analysis) ||
                Map.get(account, "partnership_firm_banking_analysis")

            analysis_record =
              case analysis do
                list when is_list(list) -> List.first(list) || %{}
                %{} = record -> record
                _ -> %{}
              end

            analysis_id = Map.get(analysis_record, :id) || Map.get(analysis_record, "id")

            breakdowns =
              case Map.get(analysis_record, :partnership_firm_banking_analysis_breakdowns) do
                list when is_list(list) -> list
                %{} = breakdown -> [breakdown]
                _ -> []
              end

            account_id = Map.get(account, :id) || Map.get(account, "id")
            bank_name = Map.get(account, :bank_name) || Map.get(account, "bank_name") || "Bank"
            pf_name = Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"
            label = "#{pf_name} - #{bank_name}"

            breakdowns
            |> Enum.map(fn breakdown ->
              breakdown_id = Map.get(breakdown, :id) || Map.get(breakdown, "id")

              table_form =
                [
                  "table_form",
                  %{
                    title: "Banking Breakdown",
                    records: [breakdown],
                    row_id: fn record ->
                      Map.get(record, :id) ||
                        Map.get(record, "id") ||
                        to_string(System.unique_integer([:positive]))
                    end,
                    columns: [
                      %{label: "Month", render: fn record ->
                          Map.get(record, :month) ||
                            Map.get(record, "month") ||
                            "—"
                        end},
                      %{label: "Business Credits", render: fn record ->
                          format_money.(Map.get(record, :business_credits) || Map.get(record, "business_credits"))
                        end},
                      %{label: "Non-Business Credits", render: fn record ->
                          format_money.(Map.get(record, :non_business_credits) || Map.get(record, "non_business_credits"))
                        end}
                    ],
                    form: %{
                      action_form: [
                        target_module: DashWeb.PartnershipFirm.PartnershipFirmBankingAnalysisBreakdownLive.FormComponent,
                        inner_id: "partnership-firm-banking-breakdown-" <> to_string(account_id || :new) <> "-" <> to_string(analysis_id || :new) <> (if breakdown_id, do: "-" <> to_string(breakdown_id), else: "-new"),
                        layout_key: "partnership_firm_banking_analysis_breakdowns",
                        module_assigns: %{
                          application_id: app_id,
                          partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                          partnership_firm_name: pf_name,
                          partnership_firm_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                          partnership_firm_bank_account_id: account_id,
                          partnership_firm_banking_analysis_id: analysis_id,
                          partnership_firm_bank_name: bank_name,
                          assoc_udf_schemas: %{},
                          udv: partnership_firm_banking_analysis_breakdowns_udv
                        }
                      ],
                      on_new: fn _ctx ->
                        %{
                          action: :new,
                          module_assigns: %{
                            application_id: app_id,
                            partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                            partnership_firm_name: pf_name,
                            partnership_firm_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                            partnership_firm_bank_account_id: account_id,
                            partnership_firm_banking_analysis_id: analysis_id,
                            partnership_firm_bank_name: bank_name,
                            assoc_udf_schemas: %{},
                            udv: partnership_firm_banking_analysis_breakdowns_udv
                          }
                        }
                      end,
                      on_edit: fn record, _ctx ->
                        %{
                          action: :edit,
                          module_assigns: %{
                            application_id: app_id,
                            partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                            partnership_firm_name: pf_name,
                            partnership_firm_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                            partnership_firm_bank_account_id: account_id,
                            partnership_firm_banking_analysis_id: analysis_id,
                            partnership_firm_bank_name: bank_name,
                            partnership_firm_banking_analysis_breakdown: record,
                            assoc_udf_schemas: %{},
                            udv: partnership_firm_banking_analysis_breakdowns_udv
                          }
                        }
                      end
                    }
                  }
                ]

              [
                "partnership-firm-banking-breakdown-" <> to_string(account_id || :new) <> "-" <> to_string(analysis_id || :new) <> (if breakdown_id, do: "-" <> to_string(breakdown_id), else: "-new"),
                ["text", label],
                [
                  "multi",
                  [
                    ["text", "Review business credits, non-business credits, total credits, and operating expenses for this banking analysis breakdown.", [class: "text-xs text-gray-500 pb-2"]],
                    table_form
                  ]
                ]
              ]
            end)
          end)
        end)
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-banking-breakdowns",
            ["text", "No Banking Analysis"],
            ["text", "Add partnership firm banking analysis before recording breakdown details."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-banking-breakdowns-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-banking-breakdowns-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-banking-breakdowns-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-banking-breakdowns", ["text", "Banking Analysis Breakdowns"], ["tabs", tab_groups]]]
  end
end

unified_banking_breakdowns_action_encoded = unified_banking_breakdowns_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Credit Info Action
unified_credit_info_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_credit_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:credit_bureau, :credit_score, :scored_score_date],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Consent to share credit information", "Credit Info and Existing Loans Verified", "Credit History Remarks*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    company_credit_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:credit_bureau, :credit_score, :scored_score_date],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = [
          "Bureau Response*",
          "History*",
          "Write-off / DBT / LSS / settled OR Account is > 90 dpd*",
          "No of times Overdue > 30 dpd < 90 dpd over last 12m*",
          "No of times >0 DPD over last 6 months*",
          "Suite Filed (SF), Willful Default (WD) etc over 36 months*",
          "Overall Grid*",
          "Highest Sanction Limit*",
          "Bureau Score*",
          "Highest Sanctioned Limit Multiplier*",
          "Highest Sanction Limit * Highest Sanctioned Limit Multiplier*",
          "Verification Status*",
          "Verifier Remarks*"
        ]

        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    partnership_firm_credit_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:credit_bureau, :credit_score, :scored_score_date],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = [
          "Bureau Response*",
          "History*",
          "Write-off / DBT / LSS / settled OR Account is > 90 dpd*",
          "No of times Overdue > 30 dpd < 90 dpd over last 12m*",
          "No of times >0 DPD over last 6 months*",
          "Suite Filed (SF), Willful Default (WD) etc over 36 months*",
          "Overall Grid*",
          "Highest Sanction Limit*",
          "Bureau Score*",
          "Highest Sanctioned Limit Multiplier*",
          "Highest Sanction Limit * Highest Sanctioned Limit Multiplier*",
          "Verification Status*",
          "Verifier Remarks*"
        ]

        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    # Company credit info tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)

        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        credit_info =
          Map.get(company, :company_credit_info) ||
            Map.get(company, "company_credit_info") ||
            []

        credit_records =
          cond do
            is_list(credit_info) -> credit_info
            is_map(credit_info) -> [credit_info]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Credit Information",
              records: credit_records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  Map.get(record, :uuid) ||
                  Map.get(record, "uuid") ||
                  Map.get(record, :temp_id) ||
                  Map.get(record, "temp_id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Credit Bureau", render: fn record ->
                    Map.get(record, :credit_bureau) ||
                      Map.get(record, "credit_bureau") ||
                      "—"
                  end},
                %{label: "Credit Score", render: fn record ->
                    value =
                      Map.get(record, :credit_score) ||
                        Map.get(record, "credit_score")

                    cond do
                      value in [nil, ""] -> "—"
                      true -> to_string(value)
                    end
                  end},
                %{label: "Score Date", render: fn record ->
                    case Map.get(record, :scored_score_date) || Map.get(record, "scored_score_date") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "—"
                      other -> to_string(other)
                    end
                  end},
                AttachmentHelpers.column("company_credit_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.CreditInfoLive.FormComponent,
                  inner_id: "company-credit-info-" <> tab_id,
                  layout_key: "company_credit_info",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name,
                    udv: company_credit_info_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      udv: company_credit_info_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      credit_info: record,
                      udv: company_credit_info_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "credit-info-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "Capture bureau pulls, consents, and scores for this company.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies-credit",
            ["text", "No Companies"],
            ["text", "Create a company before adding credit information."]
          ]]

        data ->
          data
      end

    # Sole prop credit info tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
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
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Bureau", render: fn record ->
                    Map.get(record, :credit_bureau) ||
                      Map.get(record, "credit_bureau") ||
                      "-"
                  end},
                %{label: "Score", render: fn record ->
                    Map.get(record, :credit_score) ||
                      Map.get(record, "credit_score") ||
                      "-"
                  end},
                %{label: "Score Date", render: fn record ->
                    case Map.get(record, :scored_score_date) || Map.get(record, "scored_score_date") do
                      nil -> "-"
                      %Date{} = date -> Date.to_iso8601(date)
                      other -> to_string(other)
                    end
                  end},
                %{label: "Consent", render: fn record ->
                    value = case Map.get(record, :udfd) do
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
                AttachmentHelpers.column("sole_proprietorship_credit_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.CreditInfoLive.FormComponent,
                  inner_id: "credit-info-" <> tab_id,
                  layout_key: "sole_proprietorship_credit_info",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                    udv: sole_prop_credit_info_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      udv: sole_prop_credit_info_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      credit_info: record,
                      udv: sole_prop_credit_info_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "credit-info-" <> tab_id,
          ["text", Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"],
          [
            "multi",
            [
              ["text", "Capture bureau pulls, scores, and consent history for this proprietor.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-credit",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding credit information."]
          ]]

        data ->
          data
      end

    # Partnership firm credit info tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id") || :new
        tab_id = to_string(pf_id)

        credit_info =
          Map.get(pf, :partnership_firm_credit_info) ||
            Map.get(pf, "partnership_firm_credit_info") ||
            []

        credit_records =
          cond do
            is_list(credit_info) -> credit_info
            is_map(credit_info) -> [credit_info]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Credit Information",
              records: credit_records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  Map.get(record, :uuid) ||
                  Map.get(record, "uuid") ||
                  Map.get(record, :temp_id) ||
                  Map.get(record, "temp_id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Bureau", render: fn record ->
                    Map.get(record, :bureau) ||
                      Map.get(record, "bureau") ||
                      "—"
                  end},
                %{label: "Score", render: fn record ->
                    value =
                      Map.get(record, :score) ||
                        Map.get(record, "score")

                    cond do
                      value in [nil, ""] -> "—"
                      true -> to_string(value)
                    end
                  end},
                %{label: "Pull Date", render: fn record ->
                    case Map.get(record, :pull_date) || Map.get(record, "pull_date") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "—"
                      other -> to_string(other)
                    end
                  end},
                AttachmentHelpers.column("partnership_firm_credit_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.CreditInfoLive.FormComponent,
                  inner_id: "partnership-firm-credit-info-" <> tab_id,
                  layout_key: "partnership_firm_credit_info",
                  module_assigns: %{
                    application_id: app_id,
                    partnership_firm_id: pf_id,
                    partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                    udv: partnership_firm_credit_info_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                      udv: partnership_firm_credit_info_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                      credit_info: record,
                      udv: partnership_firm_credit_info_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "partnership-firm-credit-info-" <> tab_id,
          ["text", Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"],
          [
            "multi",
            [
              ["text", "Capture bureau pulls, scores, and consent history for this partnership firm.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-credit",
            ["text", "No Partnership Firms"],
            ["text", "Create a partnership firm before adding credit information."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-credit-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-credit-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-credit-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-credit-info", ["text", "Credit Information"], ["tabs", tab_groups]]]
  end
end

unified_credit_info_action_encoded = unified_credit_info_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Business Info Action
unified_business_info_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props = (Map.get(application, :sole_proprietorships, []) || [])
      |> Enum.filter(fn sp ->
        applicant_type = Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")
        applicant_type == "Applicant"
      end)

    sole_prop_business_info_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:business_name, :nature_of_business, :date_of_incorporation, :years_in_business, :office_type],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Business Remarks*", "Locality Type*", "Type of Structure*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    # Company business info tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)

        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        business_info =
          Map.get(company, :company_business_info) ||
            Map.get(company, "company_business_info") ||
            []

        business_records =
          cond do
            is_list(business_info) -> business_info
            is_map(business_info) -> [business_info]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Business Information",
              records: business_records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  Map.get(record, :uuid) ||
                  Map.get(record, "uuid") ||
                  Map.get(record, :temp_id) ||
                  Map.get(record, "temp_id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Business Name", render: fn record ->
                    Map.get(record, :business_name) ||
                      Map.get(record, "business_name") ||
                      "—"
                  end},
                %{label: "Nature of Business", render: fn record ->
                    Map.get(record, :nature_of_business) ||
                      Map.get(record, "nature_of_business") ||
                      "—"
                  end},
                %{label: "Years In Business", render: fn record ->
                    value =
                      Map.get(record, :years_in_business) ||
                        Map.get(record, "years_in_business")

                    cond do
                      value in [nil, ""] -> "—"
                      true -> to_string(value)
                    end
                  end},
                %{label: "Employees", render: fn record ->
                    value =
                      Map.get(record, :number_of_employees) ||
                        Map.get(record, "number_of_employees")

                    cond do
                      value in [nil, ""] -> "—"
                      true -> to_string(value)
                    end
                  end},
                AttachmentHelpers.column("company_business_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.BusinessInfoLive.FormComponent,
                  inner_id: "company-business-info-" <> tab_id,
                  layout_key: "company_business_info",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      business_info: record
                    }
                  }
                end
              }
            }
          ]

        [
          "business-info-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "Capture the business profile for this company.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies-business",
            ["text", "No Companies"],
            ["text", "Create a company before adding business information."]
          ]]

        data ->
          data
      end

    # Sole prop business info tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)

        business_info =
          Map.get(sp, :sole_proprietorship_business_info, [])

        form_records =
          case business_info do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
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
                %{label: "Business Name", render: fn record ->
                    Map.get(record, :business_name) ||
                      Map.get(record, "business_name") ||
                      "-"
                  end},
                %{label: "Business Type", render: fn record ->
                    Map.get(record, :nature_of_business) ||
                      Map.get(record, "nature_of_business") ||
                      "-"
                  end},
                %{label: "Incorporation Date[as per Udhyam]", render: fn record ->
                    Map.get(record, :date_of_incorporation) ||
                      Map.get(record, "date_of_incorporation") ||
                      "-"
                  end},
                %{label: "Years In Business", render: fn record ->
                    value =
                      Map.get(record, :years_in_business) ||
                        Map.get(record, "years_in_business")

                    if value in [nil, ""] do
                      "-"
                    else
                      to_string(value)
                    end
                  end},
                AttachmentHelpers.column("sole_proprietorship_business_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent,
                  inner_id: "business-info-" <> tab_id,
                  layout_key: "sole_proprietorship_business_info",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                    udv: sole_prop_business_info_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      udv: sole_prop_business_info_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      business_info: record,
                      udv: sole_prop_business_info_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "business-info-" <> tab_id,
          ["text", Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"],
          [
            "multi",
            [
              ["text", "Capture and maintain the core business profile.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-business",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before capturing business information."]
          ]]

        data ->
          data
      end

    # Partnership firm business info tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id")
        tab_id = to_string(pf_id || :new)

        pf_name =
          Map.get(pf, :name) ||
            Map.get(pf, "name") ||
            "Partnership Firm"

        business_info =
          Map.get(pf, :partnership_firm_business_info, [])

        form_records =
          case business_info do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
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
                %{label: "Business Name", render: fn record ->
                    Map.get(record, :business_name) ||
                      Map.get(record, "business_name") ||
                      "—"
                  end},
                %{label: "Business Type", render: fn record ->
                    Map.get(record, :nature_of_business) ||
                      Map.get(record, "nature_of_business") ||
                      "—"
                  end},
                %{label: "Registration Date", render: fn record ->
                    Map.get(record, :date_of_incorporation) ||
                      Map.get(record, "date_of_incorporation") ||
                      "—"
                  end},
                %{label: "Years In Business", render: fn record ->
                    value =
                      Map.get(record, :years_in_business) ||
                        Map.get(record, "years_in_business")

                    if value in [nil, ""] do
                      "—"
                    else
                      to_string(value)
                    end
                  end},
                AttachmentHelpers.column("partnership_firm_business_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.BusinessInfoLive.FormComponent,
                  inner_id: "partnership-firm-business-info-" <> tab_id,
                  layout_key: "partnership_firm_business_info",
                  module_assigns: %{
                    application_id: app_id,
                    partnership_firm_id: pf_id,
                    partnership_firm_name: pf_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      business_info: record
                    }
                  }
                end
              }
            }
          ]

        [
          "partnership-firm-business-info-" <> tab_id,
          ["text", pf_name],
          [
            "multi",
            [
              ["text", "Capture and maintain the core business profile for this partnership firm.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-business",
            ["text", "No Partnership Firms"],
            ["text", "Create a partnership firm before capturing business information."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-business-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-business-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-business-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-business-info", ["text", "Business Information"], ["tabs", tab_groups]]]
  end
end

unified_business_info_action_encoded = unified_business_info_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Office Address Action
unified_office_address_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props = (Map.get(application, :sole_proprietorships, []) || [])
      |> Enum.filter(fn sp ->
        applicant_type = Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")
        applicant_type == "Applicant"
      end)

    sole_prop_office_address_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:address, :city, :state, :pincode, :district],
        message: "This field is required!"
      )
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    office_address_type_options = [
      "Operating address",
      "Registered office",
      "Corporate office",
      "Factory",
      "Godown",
      "Resi-cum-office"
    ]

    company_office_address_layout =
      DashWeb.Company.CompanyOfficeAddressLive.Utils.default_layout()
      |> Enum.map(fn
        ["address_type" = f, _, _t] -> [f, "Address Type", ["options", office_address_type_options]]
        x -> x
      end)
      |> Enum.filter(fn
        [x | _] -> x not in ["lat_long"]
        _ -> true
      end)
      |> LayoutUtils.attachments_at_bottom()

    partnership_firm_office_address_layout =
      DashWeb.PartnershipFirm.PartnershipFirmOfficeAddressLive.Utils.default_layout()
      |> Enum.map(fn
        ["address_type" = f, _, _t] -> [f, "Address Type", ["options", office_address_type_options]]
        x -> x
      end)
      |> Enum.filter(fn
        [x | _] -> x not in ["lat_long"]
        _ -> true
      end)
      |> LayoutUtils.attachments_at_bottom()

    format_text = fn value ->
      case value do
        nil -> "—"
        "" -> "—"
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    format_integer = fn value ->
      case value do
        nil -> "—"
        "" -> "—"
        value when is_integer(value) -> to_string(value)
        value when is_binary(value) -> value
        _ -> "—"
      end
    end

    # Company office address tabs
    company_tabs =
      companies
      |> Enum.flat_map(fn company ->
        business_infos =
          case Map.get(company, :company_business_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        business_infos
        |> Enum.map(fn business_info ->
          business_info_id = Map.get(business_info, :id) || Map.get(business_info, "id") || :new

          office_addresses =
            case Map.get(business_info, :company_office_address) do
              list when is_list(list) -> list
              %{} = address -> [address]
              _ -> []
            end

          company_name = Map.get(company, :name) || Map.get(company, "name") || "Company"
          business_name = Map.get(business_info, :business_name) || Map.get(business_info, "business_name") || "Business"

          label = [company_name, business_name] |> Enum.reject(&is_nil/1) |> Enum.join(" • ")

          table_form =
            [
              "table_form",
              %{
                title: "Office Addresses",
                records: office_addresses,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{label: "Address Type", render: fn record ->
                      format_text.(Map.get(record, :address_type) || Map.get(record, "address_type"))
                    end},
                  %{label: "Address", render: fn record ->
                      format_text.(Map.get(record, :address) || Map.get(record, "address"))
                    end},
                  %{label: "City", render: fn record ->
                      format_text.(Map.get(record, :city) || Map.get(record, "city"))
                    end},
                  %{label: "State", render: fn record ->
                      format_text.(Map.get(record, :state) || Map.get(record, "state"))
                    end},
                  %{label: "Pincode", render: fn record ->
                      format_integer.(Map.get(record, :pincode) || Map.get(record, "pincode"))
                    end},
                  %{label: "District", render: fn record ->
                      format_text.(Map.get(record, :district) || Map.get(record, "district"))
                    end},
                  AttachmentHelpers.column("company_office_address")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.Company.CompanyOfficeAddressLive.FormComponent,
                    inner_id: "company-office-address-" <> to_string(business_info_id),
                    layout_key: "company_office_address",
                    layout: company_office_address_layout,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: Map.get(company, :id) || Map.get(company, "id"),
                      company_name: company_name,
                      company_business_info_id: business_info_id,
                      company_business_info_name: business_name
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      layout_key: "company_office_address",
                      layout: company_office_address_layout,
                      module_assigns: %{
                        application_id: app_id,
                        company_id: Map.get(company, :id) || Map.get(company, "id"),
                        company_name: company_name,
                        company_business_info_id: business_info_id,
                        company_business_info_name: business_name
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      layout_key: "company_office_address",
                      layout: company_office_address_layout,
                      module_assigns: %{
                        application_id: app_id,
                        company_id: Map.get(company, :id) || Map.get(company, "id"),
                        company_name: company_name,
                        company_business_info_id: business_info_id,
                        company_business_info_name: business_name,
                        company_office_address: record
                      }
                    }
                  end
                }
              }
            ]

          [
            "office-address-" <> to_string(business_info_id),
            ["text", label],
            [
              "multi",
              [
                ["text", "Record and manage office addresses for this business location.", [class: "text-xs text-gray-500 pb-2"]],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-companies-office-address",
            ["text", "No Business Information"],
            ["text", "Add business information before recording office addresses."]
          ]]

        data ->
          data
      end

    # Sole prop office address tabs
    sole_prop_tabs =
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

          label =
            [Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor", business_name]
            |> Enum.reject(&is_nil/1)
            |> Enum.join(" • ")

          table_form =
            [
              "table_form",
              %{
                title: "Office Addresses",
                records: office_addresses,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{label: "Address Type", render: fn record ->
                      format_text.(Map.get(record, :address_type) || Map.get(record, "address_type"))
                    end},
                  %{label: "Address", render: fn record ->
                      format_text.(Map.get(record, :address) || Map.get(record, "address"))
                    end},
                  %{label: "City", render: fn record ->
                      format_text.(Map.get(record, :city) || Map.get(record, "city"))
                    end},
                  %{label: "State", render: fn record ->
                      format_text.(Map.get(record, :state) || Map.get(record, "state"))
                    end},
                  %{label: "Pincode", render: fn record ->
                      format_integer.(Map.get(record, :pincode) || Map.get(record, "pincode"))
                    end},
                  %{label: "District", render: fn record ->
                      format_text.(Map.get(record, :district) || Map.get(record, "district"))
                    end},
                  AttachmentHelpers.column("sole_proprietorship_office_address")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.SoleProprietorship.SoleProprietorshipOfficeAddressLive.FormComponent,
                    inner_id: "office-address-" <> to_string(business_info_id),
                    layout_key: "sole_proprietorship_office_address",
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      sole_proprietorship_business_info_id: business_info_id,
                    sole_proprietorship_business_info_name: business_name,
                    udv: sole_prop_office_address_udv
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                        sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                        sole_proprietorship_business_info_id: business_info_id,
                      sole_proprietorship_business_info_name: business_name,
                      udv: sole_prop_office_address_udv
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                        sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                        sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                        sole_proprietorship_business_info_id: business_info_id,
                        sole_proprietorship_business_info_name: business_name,
                      sole_proprietorship_office_address: record,
                      udv: sole_prop_office_address_udv
                      }
                    }
                  end
                }
              }
            ]

          [
            "office-address-" <> to_string(business_info_id),
            ["text", label],
            [
              "multi",
              [
                ["text", "Record and manage office addresses for this business location.", [class: "text-xs text-gray-500 pb-2"]],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-office-address",
            ["text", "No Business Information"],
            ["text", "Add business information before recording office addresses."]
          ]]

        data ->
          data
      end

    # Partnership firm office address tabs (nested under business_info)
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        business_infos =
          case Map.get(pf, :partnership_firm_business_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        business_infos
        |> Enum.map(fn business_info ->
          business_info_id = Map.get(business_info, :id) || Map.get(business_info, "id")

          office_addresses =
            case Map.get(business_info, :partnership_firm_business_info_office_address) do
              list when is_list(list) -> list
              %{} = addr -> [addr]
              _ -> []
            end

          pf_name =
            Map.get(pf, :name) ||
              Map.get(pf, "name") ||
              "Partnership Firm"

          business_name =
            Map.get(business_info, :business_name) ||
              Map.get(business_info, "business_name") ||
              "Business"

          label = "#{pf_name} - #{business_name}"

          table_form =
            [
              "table_form",
              %{
                title: "Office Addresses",
                records: office_addresses,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{label: "Address Type", render: fn record ->
                      format_text.(Map.get(record, :address_type) || Map.get(record, "address_type"))
                    end},
                  %{label: "Address", render: fn record ->
                      format_text.(Map.get(record, :address) || Map.get(record, "address"))
                    end},
                  %{label: "City", render: fn record ->
                      format_text.(Map.get(record, :city) || Map.get(record, "city"))
                    end},
                  %{label: "State", render: fn record ->
                      format_text.(Map.get(record, :state) || Map.get(record, "state"))
                    end},
                  %{label: "Pincode", render: fn record ->
                      format_integer.(Map.get(record, :pincode) || Map.get(record, "pincode"))
                    end},
                  %{label: "District", render: fn record ->
                      format_text.(Map.get(record, :district) || Map.get(record, "district"))
                    end},
                  AttachmentHelpers.column("partnership_firm_business_info_office_address")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.PartnershipFirm.PartnershipFirmOfficeAddressLive.FormComponent,
                    inner_id: "partnership-firm-office-address-" <> to_string(business_info_id),
                    layout_key: "partnership_firm_business_info_office_address",
                    layout: partnership_firm_office_address_layout,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                      partnership_firm_name: pf_name,
                      partnership_firm_business_info_id: business_info_id,
                      partnership_firm_business_info_name: business_name
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      layout_key: "partnership_firm_business_info_office_address",
                      layout: partnership_firm_office_address_layout,
                      module_assigns: %{
                        application_id: app_id,
                        partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                        partnership_firm_name: pf_name,
                        partnership_firm_business_info_id: business_info_id,
                        partnership_firm_business_info_name: business_name
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      layout_key: "partnership_firm_business_info_office_address",
                      layout: partnership_firm_office_address_layout,
                      module_assigns: %{
                        application_id: app_id,
                        partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                        partnership_firm_name: pf_name,
                        partnership_firm_business_info_id: business_info_id,
                        partnership_firm_business_info_name: business_name,
                        partnership_firm_office_address: record
                      }
                    }
                  end
                }
              }
            ]

          [
            "partnership-firm-office-address-" <> to_string(business_info_id || :new),
            ["text", label],
            [
              "multi",
              [
                ["text", "Record and manage office addresses for this business location.", [class: "text-xs text-gray-500 pb-2"]],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-office-address",
            ["text", "No Business Information"],
            ["text", "Add business information before recording office addresses."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-office-address-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-office-address-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-office-address-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-office-address", ["text", "Office Addresses"], ["tabs", tab_groups]]]
  end
end

unified_office_address_action_encoded = unified_office_address_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Existing Loans Action
unified_existing_loans_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_existing_loans_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:loan_amount, :outstanding_amount, :loan_status, :loan_type, :loan_start_date],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = []
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    company_existing_loans_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:loan_amount, :loan_type, :loan_start_date, :loan_status, :outstanding_amount],
        message: "This field is required!"
      )
    end

    partnership_firm_existing_loans_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:loan_amount, :loan_type, :loan_start_date, :loan_status, :outstanding_amount],
        message: "This field is required!"
      )
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "—"
        "" -> "—"
        other -> to_string(other)
      end
    end

    # Company existing loans tabs
    company_tabs =
      companies
      |> Enum.flat_map(fn company ->
        credit_infos =
          case Map.get(company, :company_credit_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        credit_infos
        |> Enum.map(fn info ->
          credit_info_id = Map.get(info, :id) || Map.get(info, "id")

          loans =
            case Map.get(info, :company_existing_loans) do
              list when is_list(list) -> list
              %{} = loan -> [loan]
              _ -> []
            end

          company_name =
            Map.get(company, :name) ||
              Map.get(company, "name") ||
              "Company"

          credit_bureau =
            Map.get(info, :credit_bureau) ||
              Map.get(info, "credit_bureau") ||
              "Bureau"

          label =
            [company_name, credit_bureau]
            |> Enum.reject(&is_nil/1)
            |> Enum.join(" • ")

          table_form =
            [
              "table_form",
              %{
                title: "Existing Loans",
                records: loans,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{label: "Lender", render: fn record ->
                      Map.get(record, :lender_name) ||
                        Map.get(record, "lender_name") ||
                        "—"
                    end},
                  %{label: "Loan Amount", render: fn record ->
                      format_money.(Map.get(record, :loan_amount) || Map.get(record, "loan_amount"))
                    end},
                  %{label: "Outstanding", render: fn record ->
                      format_money.(Map.get(record, :outstanding_amount) || Map.get(record, "outstanding_amount"))
                    end},
                  %{label: "Status", render: fn record ->
                      Map.get(record, :loan_status) ||
                        Map.get(record, "loan_status") ||
                        "—"
                    end},
                  %{label: "Monthly EMI", render: fn record ->
                      format_money.(Map.get(record, :monthly_obligations) || Map.get(record, "monthly_obligations"))
                    end},
                  AttachmentHelpers.column("company_existing_loans")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.Company.ExistingLoansLive.FormComponent,
                    inner_id: "existing-loans-" <> to_string(credit_info_id || :new),
                    layout_key: "company_existing_loans",
                    module_assigns: %{
                      application_id: app_id,
                      company_id: Map.get(company, :id) || Map.get(company, "id"),
                      company_name: company_name,
                      company_credit_info_id: credit_info_id,
                      company_credit_bureau: credit_bureau,
                      udv: company_existing_loans_udv
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        application_id: app_id,
                        company_id: Map.get(company, :id) || Map.get(company, "id"),
                        company_name: company_name,
                        company_credit_info_id: credit_info_id,
                        company_credit_bureau: credit_bureau,
                        udv: company_existing_loans_udv
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                        application_id: app_id,
                        existing_loans: record,
                        udv: company_existing_loans_udv
                      }
                    }
                  end
                }
              }
            ]

          [
            "existing-loans-" <> to_string(credit_info_id || :new),
            ["text", label],
            [
              "multi",
              [
                ["text", "Document active obligations and their repayment details.", [class: "text-xs text-gray-500 pb-2"]],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-companies-loans",
            ["text", "No Credit Information"],
            ["text", "Add credit information before recording existing loans."]
          ]]

        data ->
          data
      end

    # Sole prop existing loans tabs
    sole_prop_tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        credit_infos =
          case Map.get(sp, :sole_proprietorship_credit_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        credit_infos
        |> Enum.map(fn info ->
          credit_info_id = Map.get(info, :id) || Map.get(info, "id")

          loans =
            case Map.get(info, :sole_proprietorship_existing_loans) do
              list when is_list(list) -> list
              %{} = loan -> [loan]
              _ -> []
            end

          label =
            [Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor",
             Map.get(info, :credit_bureau) || Map.get(info, "credit_bureau") || "Bureau"]
            |> Enum.reject(&is_nil/1)
            |> Enum.join(" • ")

          table_form =
            [
              "table_form",
              %{
                title: "Existing Loans",
                records: loans,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{label: "Lender", render: fn record ->
                      Map.get(record, :lender_name) ||
                        Map.get(record, "lender_name") ||
                        "-"
                    end},
                  %{label: "Loan Amount", render: fn record ->
                      format_money.(Map.get(record, :loan_amount) || Map.get(record, "loan_amount"))
                    end},
                  %{label: "Outstanding", render: fn record ->
                      format_money.(Map.get(record, :outstanding_amount) || Map.get(record, "outstanding_amount"))
                    end},
                  %{label: "Status", render: fn record ->
                      Map.get(record, :loan_status) ||
                        Map.get(record, "loan_status") ||
                        "-"
                    end},
                  %{label: "Monthly EMI", render: fn record ->
                      format_money.(Map.get(record, :monthly_obligations) || Map.get(record, "monthly_obligations"))
                    end},
                  AttachmentHelpers.column("sole_proprietorship_existing_loans")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.SoleProprietorship.ExistingLoansLive.FormComponent,
                    inner_id: "existing-loans-" <> to_string(credit_info_id || :new),
                    layout_key: "sole_proprietorship_existing_loans",
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      sole_proprietorship_credit_info_id: credit_info_id,
                    sole_proprietorship_credit_bureau: Map.get(info, :credit_bureau) || Map.get(info, "credit_bureau"),
                    udv: sole_prop_existing_loans_udv
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                        sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                        sole_proprietorship_credit_info_id: credit_info_id,
                      sole_proprietorship_credit_bureau: Map.get(info, :credit_bureau) || Map.get(info, "credit_bureau"),
                      udv: sole_prop_existing_loans_udv
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                      existing_loans: record,
                      udv: sole_prop_existing_loans_udv
                      }
                    }
                  end
                }
              }
            ]

          [
            "existing-loans-" <> to_string(credit_info_id || :new),
            ["text", label],
            [
              "multi",
              [
                ["text", "Document active obligations and their repayment details.", [class: "text-xs text-gray-500 pb-2"]],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-loans",
            ["text", "No Credit Information"],
            ["text", "Add credit information before recording existing loans."]
          ]]

        data ->
          data
      end

    # Partnership firm existing loans tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        credit_infos =
          case Map.get(pf, :partnership_firm_credit_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        credit_infos
        |> Enum.map(fn info ->
          credit_info_id = Map.get(info, :id) || Map.get(info, "id")

          loans =
            case Map.get(info, :partnership_firm_existing_loans) do
              list when is_list(list) -> list
              %{} = loan -> [loan]
              _ -> []
            end

          pf_name =
            Map.get(pf, :name) ||
              Map.get(pf, "name") ||
              "Partnership Firm"

          bureau = Map.get(info, :credit_bureau) || Map.get(info, "credit_bureau") || "—"
          label = "#{pf_name} - #{bureau}"

          table_form =
            [
              "table_form",
              %{
                title: "Existing Loans",
                records: loans,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    Map.get(record, :uuid) ||
                    Map.get(record, "uuid") ||
                    Map.get(record, :temp_id) ||
                    Map.get(record, "temp_id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{label: "Lender", render: fn record ->
                      Map.get(record, :lender_name) ||
                        Map.get(record, "lender_name") ||
                        "—"
                    end},
                  %{label: "Loan Type", render: fn record ->
                      Map.get(record, :loan_type) ||
                        Map.get(record, "loan_type") ||
                        "—"
                    end},
                  %{label: "Outstanding Amount", render: fn record ->
                      format_money.(Map.get(record, :outstanding_amount) || Map.get(record, "outstanding_amount"))
                    end},
                  %{label: "Status", render: fn record ->
                      Map.get(record, :loan_status) ||
                        Map.get(record, "loan_status") ||
                        "—"
                    end},
                  %{label: "Monthly EMI", render: fn record ->
                      format_money.(Map.get(record, :monthly_obligations) || Map.get(record, "monthly_obligations"))
                    end},
                  AttachmentHelpers.column("partnership_firm_existing_loans")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.PartnershipFirm.ExistingLoansLive.FormComponent,
                    inner_id: "partnership-firm-existing-loans-" <> to_string(credit_info_id || :new),
                    layout_key: "partnership_firm_existing_loans",
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                      partnership_firm_name: pf_name,
                      partnership_firm_credit_info_id: credit_info_id,
                      partnership_firm_credit_bureau: bureau,
                      udv: partnership_firm_existing_loans_udv
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        application_id: app_id,
                        partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                        partnership_firm_name: pf_name,
                        partnership_firm_credit_info_id: credit_info_id,
                        partnership_firm_credit_bureau: bureau,
                        udv: partnership_firm_existing_loans_udv
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                        application_id: app_id,
                        partnership_firm_id: Map.get(pf, :id) || Map.get(pf, "id"),
                        partnership_firm_name: pf_name,
                        partnership_firm_credit_info_id: credit_info_id,
                        partnership_firm_credit_bureau: bureau,
                        existing_loans: record,
                        udv: partnership_firm_existing_loans_udv
                      }
                    }
                  end
                }
              }
            ]

          [
            "partnership-firm-existing-loans-" <> to_string(credit_info_id || :new),
            ["text", label],
            [
              "multi",
              [
                ["text", "Document active obligations and their repayment details.", [class: "text-xs text-gray-500 pb-2"]],
                table_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-loans",
            ["text", "No Credit Information"],
            ["text", "Add credit information before recording existing loans."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-loans-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-loans-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-loans-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-existing-loans", ["text", "Existing Loans"], ["tabs", tab_groups]]]
  end
end

unified_existing_loans_action_encoded = unified_existing_loans_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Verification Details Action
unified_verification_details_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_verification_details_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = []
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
            _ -> acc
          end
        end)
      end)
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    # Company verification tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)

        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        verification_details =
          Map.get(company, :company_verification_details) ||
            Map.get(company, "company_verification_details") ||
            []

        verification_records =
          cond do
            is_list(verification_details) -> verification_details
            is_map(verification_details) -> [verification_details]
            true -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "Verification Details",
              records: verification_records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  Map.get(record, :uuid) ||
                  Map.get(record, "uuid") ||
                  Map.get(record, :temp_id) ||
                  Map.get(record, "temp_id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Type Of Verification", render: fn record ->
                    Map.get(record, :type_of_verification) ||
                      Map.get(record, "type_of_verification") ||
                      "—"
                  end},
                %{label: "Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      "—"
                  end},
                %{label: "Verification On", render: fn record ->
                    case Map.get(record, :verification_on) || Map.get(record, "verification_on") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "—"
                      other -> to_string(other)
                    end
                  end},
                %{label: "Verification By", render: fn record ->
                    Map.get(record, :verification_by) ||
                      Map.get(record, "verification_by") ||
                      "—"
                  end},
                %{label: "Person Contacted", render: fn record ->
                    Map.get(record, :name_of_person_contacted) ||
                      Map.get(record, "name_of_person_contacted") ||
                      "—"
                  end},
                AttachmentHelpers.column("company_verification_details")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.VerificationDetailsLive.FormComponent,
                  inner_id: "company-verification-details-" <> tab_id,
                  layout_key: "company_verification_details",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      verification_details: record
                    }
                  }
                end
              }
            }
          ]

        [
          "verification-details-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "Record field visits, tele-verifications, and comments.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies-verification",
            ["text", "No Companies"],
            ["text", "Create a company before capturing verification details."]
          ]]

        data ->
          data
      end

    # Sole prop verification tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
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
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Visit By", render: fn record ->
                    Map.get(record, :visit_by) ||
                      Map.get(record, "verification_by") ||
                      Map.get(record, "visit_by") ||
                      "-"
                  end},
                %{label: "Verification Status", render: fn record ->
                    Map.get(record, :verification_status) ||
                      Map.get(record, "verification_status") ||
                      "-"
                  end},
                %{label: "Visit On", render: fn record ->
                    case Map.get(record, :visit_on) ||
                         Map.get(record, "verification_on") ||
                         Map.get(record, "visit_on") do
                      nil -> "-"
                      %Date{} = date -> Date.to_iso8601(date)
                      other -> to_string(other)
                    end
                  end},
                %{label: "Remarks", render: fn record ->
                    Map.get(record, :verification_comments) ||
                      Map.get(record, "verification_comments") ||
                      "-"
                  end},
                AttachmentHelpers.column("sole_proprietorship_verification_details")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.VerificationDetailsLive.FormComponent,
                  inner_id: "verification-details-" <> tab_id,
                  layout_key: "sole_proprietorship_verification_details",
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                    udv: sole_prop_verification_details_udv
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      udv: sole_prop_verification_details_udv
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                      sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                      verification_details: record,
                      udv: sole_prop_verification_details_udv
                    }
                  }
                end
              }
            }
          ]

        [
          "verification-details-" <> tab_id,
          ["text", Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"],
          [
            "multi",
            [
              ["text", "Track verification progress, dates, and remarks.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-verification",
            ["text", "No Sole Proprietors"],
            ["text", "Create a sole proprietorship before adding verification details."]
          ]]

        data ->
          data
      end

    # Partnership firm verification tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id") || :new
        tab_id = to_string(pf_id)

        verification_details =
          case Map.get(pf, :partnership_firm_verification_details, []) do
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
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  Map.get(record, :uuid) ||
                  Map.get(record, "uuid") ||
                  Map.get(record, :temp_id) ||
                  Map.get(record, "temp_id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Verification Type", render: fn record ->
                    Map.get(record, :verification_type) ||
                      Map.get(record, "verification_type") ||
                      "—"
                  end},
                %{label: "Verification Date", render: fn record ->
                    case Map.get(record, :verification_date) || Map.get(record, "verification_date") do
                      %Date{} = date -> Date.to_iso8601(date)
                      %NaiveDateTime{} = dt -> NaiveDateTime.to_string(dt)
                      nil -> "—"
                      other -> to_string(other)
                    end
                  end},
                %{label: "Status", render: fn record ->
                    Map.get(record, :status) ||
                      Map.get(record, "status") ||
                      "—"
                  end},
                AttachmentHelpers.column("partnership_firm_verification_details")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.VerificationDetailsLive.FormComponent,
                  inner_id: "partnership-firm-verification-details-" <> tab_id,
                  layout_key: "partnership_firm_verification_details",
                  module_assigns: %{
                    application_id: app_id,
                    partnership_firm_id: pf_id,
                    partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm",
                      verification_details: record
                    }
                  }
                end
              }
            }
          ]

        [
          "partnership-firm-verification-details-" <> tab_id,
          ["text", Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"],
          [
            "multi",
            [
              ["text", "Track verification progress, dates, and remarks.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-verification",
            ["text", "No Partnership Firms"],
            ["text", "Create a partnership firm before capturing verification details."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-verification-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-verification-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-verification-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-verification-details", ["text", "Verification Details"], ["tabs", tab_groups]]]
  end
end

unified_verification_details_action_encoded = unified_verification_details_action_ast |> Macro.to_string() |> Base.encode64()



# Unified Financial Info/ITR Action
unified_financial_info_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_itr_financials_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:financial_year, :finance_type],
        message: "This field is required!"
      )
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    # Company ITR & Financials tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        tab_id = to_string(company_id || :new)

        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        financial_info =
          Map.get(company, :company_financial_info) ||
            Map.get(company, "company_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_records =
          financial_info
          |> Map.get(:company_itr_and_financials) ||
            Map.get(financial_info, "company_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "ITR & Financials",
              records: itr_records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Financial Year", render: fn record ->
                    Map.get(record, :financial_year) ||
                      Map.get(record, "financial_year") ||
                      "—"
                  end},
                %{label: "Finance Type", render: fn record ->
                    Map.get(record, :finance_type) ||
                      Map.get(record, "finance_type") ||
                      "—"
                  end},
                %{label: "ITR Form", render: fn record ->
                    itr = Map.get(record, :company_itr) ||
                      Map.get(record, "company_itr") ||
                      %{}

                    Map.get(itr, :itr_form) ||
                      Map.get(itr, "itr_form") ||
                      "—"
                  end},
                %{label: "ITR Filing Date", render: fn record ->
                    itr = Map.get(record, :company_itr) ||
                      Map.get(record, "company_itr") ||
                      %{}

                    case Map.get(itr, :itr_filing_date) || Map.get(itr, "itr_filing_date") do
                      nil -> "—"
                      %Date{} = date -> Date.to_iso8601(date)
                      date when is_binary(date) -> date
                      other -> to_string(other)
                    end
                  end},
                %{label: "Total Tax Liability", render: fn record ->
                    itr = Map.get(record, :company_itr) ||
                      Map.get(record, "company_itr") ||
                      %{}

                    case Map.get(itr, :total_tax_liability) || Map.get(itr, "total_tax_liability") do
                      %Money{} = money -> Money.to_string(money)
                      %{amount: amount} -> to_string(amount)
                      %{"amount" => amount} -> to_string(amount)
                      nil -> "—"
                      other -> to_string(other)
                    end
                  end},
                AttachmentHelpers.column("company_itr_and_financials")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.CompanyITRAndFinancialsLive.FormComponent,
                  inner_id: "itr-financials-" <> tab_id,
                  layout_key: "company_itr_and_financials",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name,
                    company_financial_info_id: financial_info_id
                  }
                ],
                on_new: fn _context ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      company_financial_info_id: financial_info_id
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      company_financial_info_id: financial_info_id,
                      company_itr_and_financials: record
                    }
                  }
                end
              }
            }
          ]

        [
          "itr-financials-" <> tab_id,
          ["text", company_name],
          [
            "multi",
            [
              ["text", "Summarise income tax returns and key financial figures.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-companies-itr-financials",
            ["text", "No Companies"],
            ["text", "Create a company before adding ITR and financials."]
          ]]

        data ->
          data
      end

    # Sole prop financial info/ITR tabs
    sole_prop_tabs =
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
          (current_year - 3)..(current_year + 3)
          |> Enum.map(fn year ->
            "#{year}-#{year + 1}"
          end)

        sole_proprietorship_itr_and_financials_layout = DashWeb.SoleProprietorship.SoleProprietorshipITRAndFinancialsLive.Utils.default_layout()
        |> Enum.map(fn
          ["financial_year" = f, _, _] -> [f, "Financial Year", ["options", year_options]]
          x -> x
        end)
        |> Enum.filter(fn [x | _] ->
          x == "financial_year"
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
                    sole_proprietorship_financial_info_id: financial_info_id,
                    udv: sole_prop_itr_financials_udv
                  }
                ],
                on_new: fn _context ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: sp.id,
                      sole_proprietorship_name: sp.name,
                      sole_proprietorship_financial_info_id: financial_info_id,
                      udv: sole_prop_itr_financials_udv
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
                      sole_proprietorship_itr_and_financials: record,
                      udv: sole_prop_itr_financials_udv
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

    # Partnership firm financial info tabs
    partnership_firm_tabs =
      partnership_firms
      |> Enum.map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id")
        tab_id = to_string(pf_id || :new)

        pf_name =
          Map.get(pf, :name) ||
            Map.get(pf, "name") ||
            "Partnership Firm"

        financial_info =
          Map.get(pf, :partnership_firm_financial_info) ||
            Map.get(pf, "partnership_firm_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_records =
          financial_info
          |> Map.get(:partnership_firm_itr_and_financials) ||
            Map.get(financial_info, "partnership_firm_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        table_form =
          [
            "table_form",
            %{
              title: "ITR & Financials",
              records: itr_records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{label: "Financial Year", render: fn record ->
                    Map.get(record, :financial_year) ||
                      Map.get(record, "financial_year") ||
                      Map.get(record, :assessment_year) ||
                      Map.get(record, "assessment_year") ||
                      "—"
                  end},
                %{label: "Total Income", render: fn record ->
                    value =
                      Map.get(record, :total_income) ||
                        Map.get(record, "total_income")

                    cond do
                      value in [nil, ""] -> "—"
                      true -> to_string(value)
                    end
                  end},
                AttachmentHelpers.column("partnership_firm_itr_and_financials")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.PartnershipFirm.PartnershipFirmITRAndFinancialLive.FormComponent,
                  inner_id: "partnership-firm-itr-financials-" <> tab_id,
                  layout_key: "partnership_firm_itr_and_financials",
                  module_assigns: %{
                    application_id: app_id,
                    partnership_firm_id: pf_id,
                    partnership_firm_name: pf_name,
                    partnership_firm_financial_info_id: financial_info_id
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id,
                      partnership_firm_itr_and_financial: record
                    }
                  }
                end
              }
            }
          ]

        [
          "partnership-firm-itr-financials-" <> tab_id,
          ["text", pf_name],
          [
            "multi",
            [
              ["text", "Summarise income tax returns and key financial figures.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
          ]
        ]
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-financial",
            ["text", "No Partnership Firms"],
            ["text", "Create a partnership firm before adding ITR and financials."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-financial-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-financial-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-financial-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-financial-info", ["text", "Financial Information / ITR"], ["tabs", tab_groups]]]
  end
end

unified_financial_info_action_encoded = unified_financial_info_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Profit & Loss Action
unified_profit_loss_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    sole_prop_income_sources_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:income_source_type, :entity_type, :entity_name],
        message: "This field is required!"
      )
    end

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "—"
        "" -> "—"
        other -> to_string(other)
      end
    end

    # Company Profit & Loss Tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        financial_info =
          Map.get(company, :company_financial_info) ||
            Map.get(company, "company_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_records =
          financial_info
          |> Map.get(:company_itr_and_financials) ||
            Map.get(financial_info, "company_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_tabs =
        itr_records
        |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id")
          period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

          account =
            Map.get(itr, :company_profit_and_loss_account) ||
              Map.get(itr, "company_profit_and_loss_account")

            form_action = if account in [nil, %{}], do: :new, else: :edit

            profit_loss_form =
              [
                "action_form",
                [
                        target_module: DashWeb.Company.CompanyProfitAndLossAccountLive.FormComponent,
                        inner_id: "company-profit-loss-" <> to_string(itr_id),
                        layout_key: "company_profit_and_loss_accounts",
                  action: form_action,
                  module_assigns:
                    if form_action == :edit do
                      %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_itr_and_financials_id: itr_id,
                        company_itr_and_financial_year: period,
                        company_profit_and_loss_account: account
                        }
                    else
                        %{
                            application_id: app_id,
                            company_id: company_id,
                            company_name: company_name,
                            company_financial_info_id: financial_info_id,
                            company_itr_and_financials_id: itr_id,
                            company_itr_and_financial_year: period
                          }
                    end
                ]
              ]

            [
              "itr-" <> to_string(itr_id),
              ["text", period],
              [
                "tabs",
                [
                  [
                    "profit-loss-" <> to_string(itr_id),
                    ["text", "Profit and Loss"],
                [
                  "multi",
                  [
                    ["text", "Track profitability metrics for each filing period.", [class: "text-xs text-gray-500 pb-2"]],
                        profit_loss_form
                  ]
                ]
                  ]
                ]
              ]
            ]
          end)

        if financial_info_id in [nil, ""] or itr_tabs == [] do
          []
        else
          [
            "company-" <> to_string(company_id || :new),
            ["text", company_name],
            ["tabs", itr_tabs]
          ]
          end
        end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-companies-profit-loss",
            ["text", "No Profit and Loss Data"],
            ["text", "Create company ITR records before capturing profit and loss information."]
          ]]

        tabs ->
          tabs
      end

    # Sole Proprietorship Profit & Loss Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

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

        itr_tabs =
          itr_entries
          |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

          financial_year =
            Map.get(itr, :financial_year) ||
              Map.get(itr, "financial_year") ||
              Map.get(itr, :assessment_year) ||
                Map.get(itr, "assessment_year") ||
                "Period"

          account_data =
            itr
            |> Map.get(:sole_proprietorship_profit_and_loss_account) ||
              Map.get(itr, "sole_proprietorship_profit_and_loss_account")

            form_action = if account_data in [nil, %{}], do: :new, else: :edit

            profit_loss_form =
              [
                "action_form",
                [
                    target_module: DashWeb.SoleProprietorship.SoleProprietorshipProfitAndLossAccountLive.FormComponent,
                    inner_id: "profit-loss-" <> to_string(itr_id),
                    layout_key: "sole_proprietorship_profit_and_loss_accounts",
                  action: form_action,
                  module_assigns:
                    if form_action == :edit do
                      %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_financial_info_id: financial_info_id,
                      sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                        sole_proprietorship_itr_and_financial_year: financial_year,
                        sole_proprietorship_profit_and_loss_account: account_data
                      }
                    else
                    %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_financial_info_id: financial_info_id,
                        sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                        sole_proprietorship_itr_and_financial_year: financial_year
                      }
                    end
                ]
              ]

            [
              "itr-" <> to_string(itr_id),
              ["text", financial_year],
              [
                "tabs",
                [
          [
            "profit-loss-" <> to_string(itr_id),
                    ["text", "Profit and Loss"],
            [
              "multi",
              [
                ["text", "Review revenue, profit, and margin values for this filing year.", [class: "text-xs text-gray-500 pb-2"]],
                        profit_loss_form
                      ]
                    ]
                  ]
              ]
            ]
          ]
        end)

        if financial_info_id in [nil, ""] or itr_tabs == [] do
          []
        else
          [
            "sole-prop-" <> to_string(sp_id),
            ["text", sp_name],
            ["tabs", itr_tabs]
          ]
        end
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-sole-props-profit-loss",
            ["text", "No Profit & Loss Accounts"],
            ["text", "Add ITR and financial information before recording profit and loss accounts."]
          ]]

        data ->
          data
      end

    # Partnership firm profit & loss tabs (nested under itr_and_financials)
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id")
        pf_name = Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"

        financial_info =
          Map.get(pf, :partnership_firm_financial_info) ||
            Map.get(pf, "partnership_firm_financial_info") ||
            %{}

        financial_info_id = Map.get(financial_info, :id) || Map.get(financial_info, "id")

        itr_records =
          financial_info
          |> Map.get(:partnership_firm_itr_and_financials) ||
            Map.get(financial_info, "partnership_firm_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_records
        |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id")
          period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

          profit_loss =
            Map.get(itr, :partnership_firm_profit_and_loss_accounts) ||
              Map.get(itr, "partnership_firm_profit_and_loss_accounts")

          form_action = if profit_loss in [nil, %{}], do: :new, else: :edit

          profit_loss_form =
            [
              "action_form",
              [
                target_module: DashWeb.PartnershipFirm.PartnershipFirmProfitAndLossAccountLive.FormComponent,
                inner_id: "partnership-firm-profit-loss-" <> to_string(itr_id),
                layout_key: "partnership_firm_profit_and_loss_accounts",
                action: form_action,
                module_assigns:
                  if form_action == :edit do
                    %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id,
                      partnership_firm_itr_and_financial_id: itr_id,
                      partnership_firm_itr_and_financial_year: period,
                      partnership_firm_profit_and_loss_accounts: profit_loss
                    }
                  else
                    %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id,
                      partnership_firm_itr_and_financial_id: itr_id,
                      partnership_firm_itr_and_financial_year: period
                    }
                  end
              ]
            ]

          [
            "partnership-firm-profit-loss-" <> to_string(itr_id),
            ["text", "#{pf_name} - #{period}"],
            [
              "multi",
              [
                ["text", "Record revenue, expenses, and net profit for the selected period.", [class: "text-xs text-gray-500 pb-2"]],
                profit_loss_form
              ]
            ]
          ]
        end)
      end)
      |> case do
        [] ->
          [[
            "no-partnership-firms-profit-loss",
            ["text", "No Profit & Loss Accounts"],
            ["text", "Add ITR and financial information before recording profit and loss accounts."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-profit-loss-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-profit-loss-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-profit-loss-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-profit-loss", ["text", "Profit & Loss"], ["tabs", tab_groups]]]
  end
end

unified_profit_loss_action_encoded = unified_profit_loss_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Balance Sheet Action
unified_balance_sheet_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "—"
        "" -> "—"
        other -> to_string(other)
      end
    end

    # Company Balance Sheet Tabs
    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        financial_info =
          Map.get(company, :company_financial_info) ||
            Map.get(company, "company_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_records =
          financial_info
          |> Map.get(:company_itr_and_financials) ||
            Map.get(financial_info, "company_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_tabs =
          itr_records
          |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id")
          period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

          balance_sheet =
            Map.get(itr, :company_balance_sheet) ||
              Map.get(itr, "company_balance_sheet")

            form_action = if balance_sheet in [nil, %{}], do: :new, else: :edit

            balance_sheet_form =
              [
                "action_form",
                [
                      target_module: DashWeb.Company.CompanyBalanceSheetLive.FormComponent,
                      inner_id: "company-balance-sheet-" <> to_string(itr_id),
                      layout_key: "company_balance_sheet",
                  action: form_action,
                  module_assigns:
                    if form_action == :edit do
                      %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        company_financial_info_id: financial_info_id,
                        company_itr_and_financials_id: itr_id,
                        company_itr_and_financial_year: period,
                        company_balance_sheet: balance_sheet
                      }
                    else
                      %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_itr_and_financials_id: itr_id,
                          company_itr_and_financial_year: period
                        }
                    end
                ]
              ]

            [
              "itr-" <> to_string(itr_id),
              ["text", period],
              [
                "tabs",
                [
                  [
                    "balance-sheet-" <> to_string(itr_id),
                    ["text", "Balance Sheet"],
              [
                "multi",
                [
                  ["text", "Summarise assets, liabilities, and reviewer comments for the selected period.", [class: "text-xs text-gray-500 pb-2"]],
                        balance_sheet_form
                ]
              ]
                  ]
                ]
              ]
            ]
          end)

        if financial_info_id in [nil, ""] or itr_tabs == [] do
          []
        else
          [
            "company-" <> to_string(company_id || :new),
            ["text", company_name],
            ["tabs", itr_tabs]
          ]
          end
        end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-companies-balance-sheet",
            ["text", "No Balance Sheet Data"],
            ["text", "Create company ITR records before capturing balance sheet information."]
          ]]

        tabs ->
          tabs
      end

    # Sole Proprietorship Balance Sheet Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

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

        itr_tabs =
          itr_entries
          |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

            financial_year =
              Map.get(itr, :financial_year) ||
            Map.get(itr, "financial_year") ||
            Map.get(itr, :assessment_year) ||
                Map.get(itr, "assessment_year") ||
                "Period"

          balance_sheet =
            Map.get(itr, :sole_proprietorship_balance_sheet) ||
              Map.get(itr, "sole_proprietorship_balance_sheet")

            form_action = if balance_sheet in [nil, %{}], do: :new, else: :edit

            balance_sheet_form =
              [
                "action_form",
                [
                    target_module: DashWeb.SoleProprietorship.SoleProprietorshipBalanceSheetLive.FormComponent,
                    inner_id: "balance-sheet-" <> to_string(itr_id),
                    layout_key: "sole_proprietorship_balance_sheet",
                  action: form_action,
                  module_assigns:
                    if form_action == :edit do
                      %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                      sole_proprietorship_financial_info_id: financial_info_id,
                      sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                        sole_proprietorship_itr_and_financial_year: financial_year,
                        sole_proprietorship_balance_sheet: balance_sheet
                      }
                    else
                    %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_financial_info_id: financial_info_id,
                        sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                        sole_proprietorship_itr_and_financial_year: financial_year
                      }
                    end
                ]
              ]

            [
              "itr-" <> to_string(itr_id),
              ["text", financial_year],
              [
                "tabs",
                [
          [
            "balance-sheet-" <> to_string(itr_id),
                    ["text", "Balance Sheet"],
            [
              "multi",
              [
                ["text", "Summarise assets, liabilities, and comments for the selected period.", [class: "text-xs text-gray-500 pb-2"]],
                        balance_sheet_form
                      ]
                    ]
                  ]
              ]
            ]
          ]
        end)

        if financial_info_id in [nil, ""] or itr_tabs == [] do
          []
        else
          [
            "sole-prop-" <> to_string(sp_id),
            ["text", sp_name],
            ["tabs", itr_tabs]
          ]
        end
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-sole-props-balance-sheet",
            ["text", "No Balance Sheet data"],
            ["text", "Add ITR and financial information before recording balance sheet details."]
          ]]

        data ->
          data
      end

    # Partnership firm balance sheet tabs (nested under itr_and_financials)
    partnership_firm_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id")
        pf_name = Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"

        financial_info =
          Map.get(pf, :partnership_firm_financial_info) ||
            Map.get(pf, "partnership_firm_financial_info") ||
            %{}

        financial_info_id = Map.get(financial_info, :id) || Map.get(financial_info, "id")

        itr_records =
          financial_info
          |> Map.get(:partnership_firm_itr_and_financials) ||
            Map.get(financial_info, "partnership_firm_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_records
        |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id")
          period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

          balance_sheet =
            Map.get(itr, :partnership_firm_balance_sheet) ||
              Map.get(itr, "partnership_firm_balance_sheet")

          form_action = if balance_sheet in [nil, %{}], do: :new, else: :edit

          balance_sheet_form =
            [
              "action_form",
              [
                target_module: DashWeb.PartnershipFirm.PartnershipFirmBalanceSheetLive.FormComponent,
                inner_id: "partnership-firm-balance-sheet-" <> to_string(itr_id),
                layout_key: "partnership_firm_balance_sheet",
                action: form_action,
                module_assigns:
                  if form_action == :edit do
                    %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id,
                      partnership_firm_itr_and_financial_id: itr_id,
                      partnership_firm_itr_and_financial_year: period,
                      partnership_firm_balance_sheet: balance_sheet
                    }
                  else
                    %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id,
                      partnership_firm_itr_and_financial_id: itr_id,
                      partnership_firm_itr_and_financial_year: period
                    }
                  end
              ]
            ]

          [
            "partnership-firm-balance-sheet-" <> to_string(itr_id),
            ["text", "#{pf_name} - #{period}"],
            [
              "tabs",
              [
                [
                  "balance-sheet-" <> to_string(itr_id),
                  ["text", "Balance Sheet"],
                  [
                    "multi",
                    [
                      ["text", "Summarise assets, liabilities, and reviewer comments for the selected period.", [class: "text-xs text-gray-500 pb-2"]],
                      balance_sheet_form
                    ]
                  ]
                ]
              ]
            ]
          ]
        end)
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-partnership-firms-balance-sheet",
            ["text", "No Balance Sheet Data"],
            ["text", "Create partnership firm ITR records before capturing balance sheet information."]
          ]]

        tabs ->
          tabs
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-balance-sheet-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-balance-sheet-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-firms-balance-sheet-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_firm_tabs]
      ]
    ]

    [["unified-balance-sheet", ["text", "Balance Sheet"], ["tabs", tab_groups]]]
  end
end

unified_balance_sheet_action_encoded = unified_balance_sheet_action_ast |> Macro.to_string() |> Base.encode64()

# Unified Cash Flow Statement Action (Sole Prop Specific, Company has empty tab)
unified_cash_flow_statement_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    app_id = Map.get(application, :id) || Map.get(application, "id")

    # Empty company tabs for this sole prop specific action
    company_tabs = [[
      "no-companies-cash-flow-statement",
      ["text", "No Companies"],
      ["text", "Cash flow statements are not applicable for companies."]
    ]]

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    # Sole Proprietorship Cash Flow Statement Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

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

        itr_tabs =
          itr_entries
          |> Enum.map(fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id") || :new

            financial_year =
              Map.get(itr, :financial_year) ||
            Map.get(itr, "financial_year") ||
            Map.get(itr, :assessment_year) ||
                Map.get(itr, "assessment_year") ||
                "Period"

          cash_flow_statement =
            Map.get(itr, :sole_proprietorship_cash_flow_statement) ||
              Map.get(itr, "sole_proprietorship_cash_flow_statement")

            form_action = if cash_flow_statement in [nil, %{}], do: :new, else: :edit

            cash_flow_form =
              [
                "action_form",
                [
                    target_module: DashWeb.SoleProprietorship.SoleProprietorshipCashFlowStatementLive.FormComponent,
                    inner_id: "cash-flow-statement-" <> to_string(itr_id),
                    layout_key: "sole_proprietorship_cash_flow_statement",
                  action: form_action,
                  module_assigns:
                    if form_action == :edit do
                      %{
                      application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                      sole_proprietorship_financial_info_id: financial_info_id,
                      sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                        sole_proprietorship_itr_and_financial_year: financial_year,
                        sole_proprietorship_cash_flow_statement: cash_flow_statement
                    }
                    else
                    %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_financial_info_id: financial_info_id,
                        sole_proprietorship_itr_and_financials_id: Map.get(itr, :id) || Map.get(itr, "id"),
                        sole_proprietorship_itr_and_financial_year: financial_year
                      }
                    end
                ]
              ]

            [
              "itr-" <> to_string(itr_id),
              ["text", financial_year],
              [
                "tabs",
                [
          [
            "cash-flow-statement-" <> to_string(itr_id),
                    ["text", "Cash Flow Statement"],
            [
              "multi",
              [
                ["text", "Review cash flow from operations, investing, and financing activities for the selected period.", [class: "text-xs text-gray-500 pb-2"]],
                        cash_flow_form
                      ]
                    ]
                  ]
              ]
            ]
          ]
        end)

        if financial_info_id in [nil, ""] or itr_tabs == [] do
          []
        else
          [
            "sole-prop-" <> to_string(sp_id),
            ["text", sp_name],
            ["tabs", itr_tabs]
          ]
        end
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-sole-props-cash-flow-statement",
            ["text", "No Cash Flow Statement data"],
            ["text", "Add ITR and financial information before recording cash flow statement details."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-cash-flow-statement-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-cash-flow-statement-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ]
    ]

    [["unified-cash-flow-statement", ["text", "Cash Flow Statement"], ["tabs", tab_groups]]]
  end
end

unified_cash_flow_statement_action_encoded = unified_cash_flow_statement_action_ast |> Macro.to_string() |> Base.encode64()

unified_assets_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "—"
        "" -> "—"
        other -> to_string(other)
      end
    end

    # Company Assets Tabs
    company_tabs =
      companies
      |> Enum.flat_map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        financial_info =
          Map.get(company, :company_financial_info) ||
            Map.get(company, "company_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_records =
          financial_info
          |> Map.get(:company_itr_and_financials) ||
            Map.get(financial_info, "company_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        Enum.flat_map(itr_records, fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id")
          period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

          assets =
            Map.get(itr, :company_assets) ||
              Map.get(itr, "company_assets") ||
              []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          if financial_info_id in [nil, ""] or itr_id in [nil, ""] do
            []
          else
            table_form =
              [
                "table_form",
                %{
                  title: "Assets",
                  records: assets,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Name", render: fn record ->
                        Map.get(record, :name) || Map.get(record, "name") || "—"
                      end},
                    %{label: "Type", render: fn record ->
                        Map.get(record, :type) || Map.get(record, "type") || "—"
                      end},
                    %{label: "Vintage", render: fn record ->
                        Map.get(record, :vintage) || Map.get(record, "vintage") || "—"
                      end},
                    %{label: "Market Value", render: fn record ->
                        format_money.(Map.get(record, :market_value) || Map.get(record, "market_value"))
                      end},
                    AttachmentHelpers.column("company_assets")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.Company.CompanyAssetsLive.FormComponent,
                      inner_id: "company-assets-" <> to_string(itr_id),
                      layout_key: "company_assets",
                      module_assigns: %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        company_financial_info_id: financial_info_id,
                        company_itr_and_financials_id: itr_id,
                        company_itr_and_financial_year: period
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_itr_and_financials_id: itr_id,
                          company_itr_and_financial_year: period
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_itr_and_financials_id: itr_id,
                          company_itr_and_financial_year: period,
                          company_assets: record
                        }
                      }
                    end
                  }
                }
              ]

            [[
              "company-assets-" <> to_string(itr_id),
              ["text", Enum.join([company_name, period, "Assets"], " • ")],
              [
                "multi",
                [
                  ["text", "Catalog current and non-current assets supporting the business.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]
            ]]
          end
        end)
      end)
      |> case do
        [] ->
          [[
            "no-companies-assets",
            ["text", "No Assets"],
            ["text", "Create company ITR records before cataloguing assets."]
          ]]

        tabs ->
          tabs
      end

    # Sole Proprietorship Assets Tabs
    sole_prop_tabs =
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
            "no-sole-props-assets",
            ["text", "No Assets data"],
            ["text", "Add ITR and financial information before recording assets details."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-assets-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-assets-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ]
    ]

    [["unified-assets", ["text", "Assets"], ["tabs", tab_groups]]]
  end
end

unified_assets_action_encoded = unified_assets_action_ast |> Macro.to_string() |> Base.encode64()

unified_liabilities_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "—"
        "" -> "—"
        other -> to_string(other)
      end
    end

    # Company Liabilities Tabs
    company_tabs =
      companies
      |> Enum.flat_map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id")
        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        financial_info =
          Map.get(company, :company_financial_info) ||
            Map.get(company, "company_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        itr_records =
          financial_info
          |> Map.get(:company_itr_and_financials) ||
            Map.get(financial_info, "company_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        Enum.flat_map(itr_records, fn itr ->
          itr_id = Map.get(itr, :id) || Map.get(itr, "id")
          period = Map.get(itr, :financial_year) || Map.get(itr, "financial_year") || "Period"

          liabilities =
            Map.get(itr, :company_liabilities) ||
              Map.get(itr, "company_liabilities") ||
              []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          if financial_info_id in [nil, ""] or itr_id in [nil, ""] do
            []
          else
            table_form =
              [
                "table_form",
                %{
                  title: "Liabilities",
                  records: liabilities,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Name", render: fn record ->
                        Map.get(record, :name) || Map.get(record, "name") || "—"
                      end},
                    %{label: "Type", render: fn record ->
                        Map.get(record, :type) || Map.get(record, "type") || "—"
                      end},
                    %{label: "Value", render: fn record ->
                        format_money.(Map.get(record, :value) || Map.get(record, "value"))
                      end},
                    AttachmentHelpers.column("company_liabilities")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.Company.CompanyLiabilitiesLive.FormComponent,
                      inner_id: "company-liabilities-" <> to_string(itr_id),
                      layout_key: "company_liabilities",
                      module_assigns: %{
                        application_id: app_id,
                        company_id: company_id,
                        company_name: company_name,
                        company_financial_info_id: financial_info_id,
                        company_itr_and_financials_id: itr_id,
                        company_itr_and_financial_year: period
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_itr_and_financials_id: itr_id,
                          company_itr_and_financial_year: period
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          application_id: app_id,
                          company_id: company_id,
                          company_name: company_name,
                          company_financial_info_id: financial_info_id,
                          company_itr_and_financials_id: itr_id,
                          company_itr_and_financial_year: period,
                          company_liabilities: record
                        }
                      }
                    end
                  }
                }
              ]

            [[
              "company-liabilities-" <> to_string(itr_id),
              ["text", Enum.join([company_name, period, "Liabilities"], " • ")],
              [
                "multi",
                [
                  ["text", "Track statutory and operating liabilities tied to the period.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]
            ]]
          end
        end)
      end)
      |> case do
        [] ->
          [[
            "no-companies-liabilities",
            ["text", "No Liabilities"],
            ["text", "Create company ITR records before tracking liabilities."]
          ]]

        tabs ->
          tabs
      end

    # Sole Proprietorship Liabilities Tabs
    sole_prop_tabs =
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
            "no-sole-props-liabilities",
            ["text", "No Liabilities data"],
            ["text", "Add ITR and financial information before recording liabilities details."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-liabilities-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-liabilities-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ]
    ]

    [["unified-liabilities", ["text", "Liabilities"], ["tabs", tab_groups]]]
  end
end

unified_liabilities_action_encoded = unified_liabilities_action_ast |> Macro.to_string() |> Base.encode64()

sole_prop_other_income_and_expenses_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
    # Industry Margin Lookup Table (from cam.csv)
    industry_margin_table = %{
      "Unclassified manufacturing" => %{"U" => 20, "R" => 25},
      "Unclassified Wholesale trade" => %{"U" => 10, "R" => 15},
      "Unclassified Retail trade" => %{"U" => 20, "R" => 25},
      "Unclassified B2B Services" => %{"U" => 15, "R" => 20},
      "Unclassified B2C Services" => %{"U" => 25, "R" => 30},
      "Unclassified Transportation and logistics [ small veh owners]" => %{"U" => 25, "R" => 30},
      "Agriculture unclassified" => %{"U" => 25, "R" => 30},
      "Agriculture organic farming" => %{"U" => 25, "R" => 30},
      "Agriculture horticulture and floriculture" => %{"U" => 30, "R" => 35},
      "Agriculture Green house farming" => %{"U" => 40, "R" => 45},
      "Dairy farming unclassified" => %{"U" => 20, "R" => 25},
      "Dairy farming milk production" => %{"U" => 20, "R" => 25},
      "Dairy farming dairy products" => %{"U" => 25, "R" => 30},
      "Dairy farming cattle rearing" => %{"U" => 15, "R" => 20},
      "Poultry farming unclassified" => %{"U" => 10, "R" => 15},
      "Poultry farming egg production" => %{"U" => 10, "R" => 15},
      "Poultry farming boiler chicken farming" => %{"U" => 10, "R" => 20},
      "Poultry farming hatcheries" => %{"U" => 15, "R" => 20},
      "Fisheries and Aqua culture unclassified" => %{"U" => 20, "R" => 25},
      "Fisheries and Aqua culture fish farming" => %{"U" => 20, "R" => 25},
      "Fisheries and Aqua culture shrimp farming" => %{"U" => 25, "R" => 30},
      "Animal husbandry unclassified" => %{"U" => 15, "R" => 20},
      "Animal husbandry goat" => %{"U" => 15, "R" => 20},
      "Animal husbandry sheep" => %{"U" => 15, "R" => 20},
      "Animal husbandry pig" => %{"U" => 20, "R" => 25},
      "Bee keeping unclassified" => %{"U" => 25, "R" => 30},
      "Bee keeping apiary management" => %{"U" => 20, "R" => 25},
      "Bee keeping honey processing" => %{"U" => 30, "R" => 35},
      "Bee keeping bee wax products" => %{"U" => 25, "R" => 30},
      "Food processing unclassified" => %{"U" => 25, "R" => 30},
      "Food processing bakery products" => %{"U" => 30, "R" => 35},
      "Food processing pickle and sauce" => %{"U" => 25, "R" => 30},
      "Food processing spice grinding" => %{"U" => 35, "R" => 40},
      "Food processing flour mill" => %{"U" => 20, "R" => 25},
      "Food processing wafers, namkins" => %{"U" => 30, "R" => 35},
      "retail and trade unclassified" => %{"U" => 20, "R" => 25},
      "retail and trade stationery shops" => %{"U" => 15, "R" => 20},
      "retail and trade medical stores" => %{"U" => 20, "R" => 25},
      "retail and trade grocerry store" => %{"U" => 20, "R" => 25},
      "retail and trade agri supply stores" => %{"U" => 20, "R" => 25},
      "retail and trade mobile and accessories shops" => %{"U" => 20, "R" => 25},
      "retail and trade automobile sub-dealers" => %{"U" => 15, "R" => 20},
      "retail and trade Fruits and vegetables" => %{"U" => 35, "R" => 40},
      "wholesale trade unclassified" => %{"U" => 10, "R" => 15},
      "wholesale trade agri inputs and equipments" => %{"U" => 10, "R" => 15},
      "wholesale trade agri output" => %{"U" => 20, "R" => 25},
      "Handloon and Textile unclassified" => %{"U" => 25, "R" => 30},
      "Handloon and Textile weaving" => %{"U" => 30, "R" => 35},
      "Handloon and Textile kniting" => %{"U" => 25, "R" => 30},
      "Handloon and Textile dyeing and printing" => %{"U" => 30, "R" => 35},
      "Tailoring and garment making unclassified" => %{"U" => 25, "R" => 30},
      "Tailoring and garment making custom tailoring" => %{"U" => 20, "R" => 25},
      "Tailoring and garment making ready made garment production" => %{"U" => 25, "R" => 30},
      "Tailoring and garment making embroidery services" => %{"U" => 30, "R" => 35},
      "Water management and Irrigation unclassified" => %{"U" => 20, "R" => 25},
      "Water management and Irrigation tube well drilling" => %{"U" => 20, "R" => 25},
      "Water management and Irrigation drip irrigation" => %{"U" => 20, "R" => 25},
      "Water management and Irrigation water harvesting solutions" => %{"U" => 20, "R" => 25},
      "construction and building materials unclassified" => %{"U" => 15, "R" => 20},
      "construction and building materials brick making" => %{"U" => 20, "R" => 25},
      "construction and building materials sand and gravel supply" => %{"U" => 15, "R" => 20},
      "construction and building materials small-scale construction services" => %{"U" => 15, "R" => 20},
      "construction and building materials interior decoration" => %{"U" => 25, "R" => 30},
      "construction and building materials real estate brokerage" => %{"U" => 15, "R" => 20},
      "cottage industries unclassified" => %{"U" => 20, "R" => 25},
      "cottage industries soap" => %{"U" => 25, "R" => 30},
      "cottage industries candle" => %{"U" => 30, "R" => 35},
      "cottage industries packaging material" => %{"U" => 20, "R" => 25},
      "cottage industries basket weaving" => %{"U" => 30, "R" => 35},
      "cottage industries mat making" => %{"U" => 25, "R" => 30},
      "cottage industries toy making" => %{"U" => 25, "R" => 30},
      "renewable energy unclassified" => %{"U" => 20, "R" => 25},
      "renewable energy biogas production" => %{"U" => 25, "R" => 30},
      "renewable energy solar energy" => %{"U" => 20, "R" => 25},
      "renewable energy wind energy" => %{"U" => 20, "R" => 25},
      "Mechanized services unclassified" => %{"U" => 20, "R" => 25},
      "Mechanized services vehicle repair workshops" => %{"U" => 20, "R" => 25},
      "Mechanized services auto parts stores" => %{"U" => 15, "R" => 20},
      "Mechanized services car washing services" => %{"U" => 20, "R" => 25},
      "Mechanized services tractor and farm equipment rental" => %{"U" => 20, "R" => 25},
      "Mechanized services small machinery repair" => %{"U" => 20, "R" => 25},
      "Mechanized services welding and fabrication" => %{"U" => 25, "R" => 30},
      "Handicrafts unclassified" => %{"U" => 30, "R" => 35},
      "Handicrafts Pottery and ceramics" => %{"U" => 35, "R" => 40},
      "Handicrafts bamboo and cane products" => %{"U" => 30, "R" => 35},
      "Handicrafts wood, metal, glass carving" => %{"U" => 25, "R" => 30},
      "Herbal and medicinal plants unclassified" => %{"U" => 30, "R" => 35},
      "Herbal and medicinal plants cultivation of herbs" => %{"U" => 25, "R" => 30},
      "Herbal and medicinal plants manufacturing of herbs" => %{"U" => 30, "R" => 35},
      "Herbal and medicinal plants essential oil extraction" => %{"U" => 30, "R" => 35},
      "Educational services unclassified" => %{"U" => 25, "R" => 30},
      "Educational services Coaching Centers" => %{"U" => 30, "R" => 35},
      "Educational services skill development training" => %{"U" => 25, "R" => 30},
      "Educational services literacy programs" => %{"U" => 20, "R" => 25},
      "Educational services computer training" => %{"U" => 25, "R" => 30},
      "tourism unclassified" => %{"U" => 15, "R" => 20},
      "tourism homestays" => %{"U" => 20, "R" => 25},
      "tourism guide tours" => %{"U" => 15, "R" => 20},
      "tourism travel agencies" => %{"U" => 10, "R" => 15},
      "tourism local eateries" => %{"U" => 25, "R" => 30}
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

    sole_prop_other_income_and_expenses_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:income_document_type],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["Month 1 Revenue*", "Month 2 Revenue*", "Month 3 Revenue*"]

        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

            _ ->
              acc
          end
        end)
      end)
      |> then(fn cs ->
        sole_proprietorship_personal_expenses =
          Ecto.Changeset.get_field(cs, :sole_proprietorship_personal_expenses) || %{}

        personal_expenses_fields = [
          :house_rent_per_month,
          :children_education_per_month,
          :medical_cost_per_month,
          :other_personal_expense_per_month
        ]

        Enum.reduce(personal_expenses_fields, cs, fn field_name, acc ->
          case Map.fetch(sole_proprietorship_personal_expenses, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(
                acc,
                :sole_proprietorship_personal_expenses,
                "#{field_name} is required"
              )
              |> then(fn next_cs ->
                udfd = Ecto.Changeset.get_field(next_cs, :udfd) || %{}
                udf_required_fields = [
                  "Chit fund*",
                  "Electricity*",
                  "Groceries*",
                  "Health Insurance*",
                  "Life Insurance*"
                ]

                Enum.reduce(udf_required_fields, next_cs, fn field, udf_acc ->
                  case Map.fetch(udfd, field) do
                    {:ok, value} when value in [nil, "", []] ->
                      Ecto.Changeset.add_error(udf_acc, :udfd, "#{field} is required")

                    _ ->
                      udf_acc
                  end
                end)
              end)

            _ ->
              acc
          end
        end)
      end)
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

      is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
      is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

      cond do
        is_rural -> Map.get(margin_map, "R", 25)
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
          Map.get(financial_info, :sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_entries
        |> Enum.with_index()
        |> Enum.reduce(acc, fn {itr, itr_idx}, acc2 ->
          income_sources =
            Map.get(itr, :sole_proprietorship_income_sources) ||
              Map.get(itr, "sole_proprietorship_income_sources") ||
              []
            |> case do
              nil -> []
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          income_sources
          |> Enum.reduce(acc2, fn record, acc3 ->
            udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

            per_month_sale_value =
              Map.get(udfd_record, "Per month Sale[Units/Quantity]") ||
                Map.get(udfd_record, "Per month Sale") ||
                Map.get(record, :value_1) ||
                Map.get(record, "Per month Sale")

            sale_price_value =
              Map.get(udfd_record, "Sale Price[Price per unit]") ||
                Map.get(udfd_record, "Sale Price") ||
                Map.get(record, :field_2) ||
                Map.get(record, "Sale Price")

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
            net_income_rupees = max(revenue_rupees - expense_rupees, 0)

            net_margin =
              if revenue_rupees > 0 do
                (net_income_rupees / revenue_rupees) * 100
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
      if is_number(foir_value) do
        :erlang.float_to_binary(foir_value * 1.0, decimals: 2) <> "%"
      else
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
      "EPL Loan",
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
    # Check if PD Income is allowed (both Business Credits and Kachha Bills FOIR > 50%)
    pd_allowed_for_turnover = is_number(foir_business) and is_number(foir_kachha) and foir_business > 50 and foir_kachha > 50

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

          itr_entries = Map.get(financial_info, :sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          itr_entries
          |> Enum.reduce(acc, fn itr, acc2 ->
            income_sources = Map.get(itr, :sole_proprietorship_income_sources) ||
              Map.get(itr, "sole_proprietorship_income_sources") ||
              []
              |> case do
                nil -> []
                list when is_list(list) -> list
                %{} = record -> [record]
                _ -> []
              end

            total_revenue_rupees = income_sources
            |> Enum.reduce(0, fn record, revenue_acc ->
              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
              per_month_sale = Map.get(udfd, "Per month Sale[Units/Quantity]") ||
                Map.get(udfd, "Per month Sale") ||
                Map.get(record, :value_1) ||
                Map.get(record, "Per month Sale")
              sale_price = Map.get(udfd, "Sale Price[Price per unit]") ||
                Map.get(udfd, "Sale Price") ||
                Map.get(record, :field_2) ||
                Map.get(record, "Sale Price")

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

                    is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
                    is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

                    # Match BRE logic: check rural first, then urban, default to urban
                    cond do
                      is_rural -> Map.get(margin_map, "R", 25)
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

              foir_table = if show_foir_table_global do
                [
                  "list",
                  ["FOIR Calculation", foir_table_rows_global],
                  [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                ]
              else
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
                            assoc_udf_schemas: assoc_udf_schemas,
                            udv: sole_prop_other_income_and_expenses_udv
                            }
                          ],
                          on_new: fn _ctx ->
                            %{
                              action: :new,
                              module_assigns: %{
                              sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                              sole_proprietorship_name: tab_label,
                              sole_proprietorship_financial_info_id: financial_info_id,
                              assoc_udf_schemas: assoc_udf_schemas,
                              udv: sole_prop_other_income_and_expenses_udv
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
                              assoc_udf_schemas: assoc_udf_schemas,
                              udv: sole_prop_other_income_and_expenses_udv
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

# region agent log (debug)
_dbg_log = fn hypothesis_id, location, message, data ->
  try do
    payload =
      %{
        sessionId: "debug-session",
        runId: System.get_env("ODYSSEY_DEBUG_RUN") || "run1",
        hypothesisId: hypothesis_id,
        location: location,
        message: message,
        data: data,
        timestamp: System.system_time(:millisecond)
      }

    line =
      if Code.ensure_loaded?(Jason) do
        Jason.encode!(payload) <> "\n"
      else
        inspect(payload, limit: :infinity) <> "\n"
      end

    File.write("/Users/kushagra/Documents/odyssey-2/.cursor/debug.log", line, [:append])
  rescue
    _ -> :ok
  end
end

_dbg_log.("H1", "EPL/UDV_udc.exs:sole_prop_other_income_and_expenses_encoded", "encoded built", %{
  bytes: byte_size(sole_prop_other_income_and_expenses_encoded)
})

try do
  decoded = Base.decode64!(sole_prop_other_income_and_expenses_encoded)
  _dbg_log.("H1", "EPL/UDV_udc.exs:sole_prop_other_income_and_expenses_encoded", "base64 decode ok", %{
    decoded_bytes: byte_size(decoded)
  })

  _dbg_log.("H2", "EPL/UDV_udc.exs:sole_prop_other_income_and_expenses_encoded", "module availability", %{
    jason_loaded: Code.ensure_loaded?(Jason),
    money_loaded: Code.ensure_loaded?(Money)
  })

  _dbg_log.("H3", "EPL/UDV_udc.exs:sole_prop_other_income_and_expenses_encoded", "decoded prefix", %{
    prefix: decoded |> String.slice(0, 120)
  })

  # Parsing + compilation sanity check to mirror runtime action decode/compile
  _ = Code.string_to_quoted!(decoded)
  _dbg_log.("H1", "EPL/UDV_udc.exs:sole_prop_other_income_and_expenses_encoded", "string_to_quoted ok", %{})

  _ = Code.compile_string(decoded)
  _dbg_log.("H1", "EPL/UDV_udc.exs:sole_prop_other_income_and_expenses_encoded", "compile_string ok", %{})
rescue
  e ->
    _dbg_log.("H1", "EPL/UDV_udc.exs:sole_prop_other_income_and_expenses_encoded", "decode/compile failed", %{
      error: Exception.message(e),
      error_type: e.__struct__ |> to_string()
    })
end
# endregion agent log (debug)

unified_gst_action_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id = Map.get(application, :id) || Map.get(application, "id")

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        number when is_integer(number) or is_float(number) -> to_string(number)
        binary when is_binary(binary) ->
          trimmed = String.trim(binary)
          if trimmed == "", do: "-", else: trimmed
        _ -> "-"
      end
    end

    format_date = fn value ->
      cond do
        match?(%Date{}, value) -> Date.to_iso8601(value)
        match?(%NaiveDateTime{}, value) -> NaiveDateTime.to_string(value)
        is_binary(value) ->
          trimmed = String.trim(value)
          if trimmed == "", do: "-", else: trimmed
        true -> "-"
      end
    end

    format_period = fn from_value, to_value ->
      from_text = format_date.(from_value)
      to_text = format_date.(to_value)

      cond do
        from_text == "-" and to_text == "-" -> "-"
        from_text == "-" -> to_text
        to_text == "-" -> from_text
        true -> from_text <> " → " <> to_text
      end
    end

    to_list = fn
      nil -> []
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []
      |> case do
        list when is_list(list) -> list
        nil -> []
        other -> [other]
      end

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    company_tabs =
      companies
      |> Enum.map(fn company ->
        company_id = Map.get(company, :id) || Map.get(company, "id") || :new
        company_name = Map.get(company, :name) || Map.get(company, "name") || "Company"

        financial_info =
          Map.get(company, :company_financial_info) ||
            Map.get(company, "company_financial_info") ||
            %{}

        financial_info_id =
          Map.get(financial_info, :id) ||
            Map.get(financial_info, "id")

        gst_info =
          Map.get(financial_info, :company_gst) ||
            Map.get(financial_info, "company_gst") ||
            %{}

        company_gst_id = Map.get(gst_info, :id) || Map.get(gst_info, "id")

        records =
          gst_info
          |> Map.get(:company_gst_returns) ||
            Map.get(gst_info, "company_gst_returns") ||
            []
          |> to_list.()

        table_form =
          [
            "table_form",
            %{
              title: "Company GST Returns",
              records: records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  Map.get(record, :uuid) ||
                  Map.get(record, "uuid") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{
                  label: "GSTIN",
                  render: fn record ->
                    Map.get(record, :gstin) || Map.get(record, "gstin") || "-"
                  end
                },
                %{
                  label: "Scheme",
                  render: fn record ->
                    Map.get(record, :scheme) || Map.get(record, "scheme") || "-"
                  end
                },
                %{
                  label: "Return Type",
                  render: fn record ->
                    Map.get(record, :gst_return) ||
                      Map.get(record, "gst_return") ||
                      Map.get(record, :gst_return_type) ||
                      Map.get(record, "gst_return_type") ||
                      "-"
                  end
                },
                %{
                  label: "Return Period",
                  render: fn record ->
                    format_period.(
                      Map.get(record, :return_period_from) || Map.get(record, "return_period_from"),
                      Map.get(record, :return_period_to) || Map.get(record, "return_period_to")
                    )
                  end
                },
                %{
                  label: "Filing Date",
                  render: fn record ->
                    format_date.(Map.get(record, :return_filing_date) || Map.get(record, "return_filing_date"))
                  end
                },
                %{
                  label: "Gross Sales",
                  render: fn record ->
                    analysis =
                      Map.get(record, :company_gst_analysis) ||
                        Map.get(record, "company_gst_analysis") ||
                        %{}

                    value =
                      Map.get(analysis, :gross_sales) ||
                        Map.get(analysis, "gross_sales")

                    format_money.(value)
                  end
                },
                %{
                  label: "Total GST Liability",
                  render: fn record ->
                    analysis =
                      Map.get(record, :company_gst_analysis) ||
                        Map.get(record, "company_gst_analysis") ||
                        %{}

                    value =
                      Map.get(analysis, :total_gst_liability) ||
                        Map.get(analysis, "total_gst_liability") ||
                        Map.get(analysis, :net_gst_liability) ||
                        Map.get(analysis, "net_gst_liability")

                    format_money.(value)
                  end
                },
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("company_gst_returns")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.Company.CompanyGSTReturnLive.FormComponent,
                  inner_id: "company-gst-return-" <> to_string(company_id),
                  layout_key: "company_gst_returns",
                  module_assigns: %{
                    application_id: app_id,
                    company_id: company_id,
                    company_name: company_name,
                    company_financial_info_id: financial_info_id,
                    company_gst_id: company_gst_id
                  }
                ],
                on_new: fn _ctx ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      company_financial_info_id: financial_info_id,
                      company_gst_id: company_gst_id
                    }
                  }
                end,
                on_edit: fn record, _ctx ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: app_id,
                      company_id: company_id,
                      company_name: company_name,
                      company_financial_info_id: financial_info_id,
                      company_gst_id: company_gst_id,
                      company_gst_return: record
                    }
                  }
                end
              }
            }
          ]

        if financial_info_id in [nil, ""] do
          []
        else
          [
            "company-gst-" <> to_string(company_id),
            ["text", company_name],
            [
              "multi",
              [
                ["text", "Track GST filings captured for this company.", [class: "text-xs text-gray-500 pb-2"]],
                table_form
              ]
            ]
          ]
        end
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-companies-gst",
            ["text", "No Company GST Data"],
            ["text", "Add company GST details before capturing return information."]
          ]]

        data ->
          data
      end

    sole_prop_tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        sp_name = Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"

        financial_infos =
          case Map.get(sp, :sole_proprietorship_financial_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        financial_infos
        |> Enum.map(fn info ->
          financial_info_id = Map.get(info, :id) || Map.get(info, "id")

          gst_info =
            Map.get(info, :sole_proprietorship_gst) ||
              Map.get(info, "sole_proprietorship_gst") ||
              %{}

          gst_id = Map.get(gst_info, :id) || Map.get(gst_info, "id")

          records =
            gst_info
            |> Map.get(:sole_proprietorship_gst_returns) ||
              Map.get(gst_info, "sole_proprietorship_gst_returns") ||
              []
            |> to_list.()

          table_form =
            [
              "table_form",
              %{
                title: "GST Returns",
                records: records,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{
                    label: "GSTIN",
                    render: fn record ->
                      Map.get(record, :gstin) || Map.get(record, "gstin") || "-"
                    end
                  },
                  %{
                    label: "Scheme",
                    render: fn record ->
                      Map.get(record, :scheme) || Map.get(record, "scheme") || "-"
                    end
                  },
                  %{
                    label: "Return Type",
                    render: fn record ->
                      Map.get(record, :gst_return) ||
                        Map.get(record, "gst_return") ||
                        Map.get(record, :gst_return_type) ||
                        Map.get(record, "gst_return_type") ||
                        "-"
                    end
                  },
                  %{
                    label: "Return Period",
                    render: fn record ->
                      format_period.(
                        Map.get(record, :return_period_from) || Map.get(record, "return_period_from"),
                        Map.get(record, :return_period_to) || Map.get(record, "return_period_to")
                      )
                    end
                  },
                  %{
                    label: "Filing Date",
                    render: fn record ->
                      format_date.(Map.get(record, :return_filing_date) || Map.get(record, "return_filing_date"))
                    end
                  },
                  %{
                    label: "Average Sales",
                    render: fn record ->
                      analysis =
                        Map.get(record, :sole_proprietorship_gst_analysis) ||
                          Map.get(record, "sole_proprietorship_gst_analysis") ||
                          %{}

                      value =
                        Map.get(analysis, :average_sales) ||
                          Map.get(analysis, "average_sales") ||
                          Map.get(analysis, :turnover) ||
                          Map.get(analysis, "turnover")

                      format_money.(value)
                    end
                  },
                  %{
                    label: "Net GST Liability",
                    render: fn record ->
                      analysis =
                        Map.get(record, :sole_proprietorship_gst_analysis) ||
                          Map.get(record, "sole_proprietorship_gst_analysis") ||
                          %{}

                      value =
                        Map.get(analysis, :net_gst_liability) ||
                          Map.get(analysis, "net_gst_liability")

                      format_money.(value)
                    end
                  },
                  AttachmentHelpers.column("sole_proprietorship_gst_returns")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.SoleProprietorship.SoleProprietorshipGSTReturnLive.FormComponent,
                    inner_id: "sole-prop-gst-" <> to_string(financial_info_id || sp_id),
                    layout_key: "sole_proprietorship_gst_returns",
                    module_assigns: %{
                      application_id: app_id,
                      sole_proprietorship_id: sp_id,
                      sole_proprietorship_name: sp_name,
                      sole_proprietorship_financial_info_id: financial_info_id,
                      sole_proprietorship_gst_id: gst_id
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_financial_info_id: financial_info_id,
                        sole_proprietorship_gst_id: gst_id
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                        application_id: app_id,
                        sole_proprietorship_id: sp_id,
                        sole_proprietorship_name: sp_name,
                        sole_proprietorship_financial_info_id: financial_info_id,
                        sole_proprietorship_gst_id: gst_id,
                        sole_proprietorship_gst_return: record
                      }
                    }
                  end
                }
              }
            ]

          if financial_info_id in [nil, ""] do
            []
          else
            [
              "sole-prop-gst-" <> to_string(financial_info_id || sp_id),
              ["text", sp_name],
              [
                "multi",
                [
                  ["text", "Review GST return filings mapped to this applicant.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]
            ]
          end
        end)
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-sole-prop-gst",
            ["text", "No Sole Proprietorship GST Data"],
            ["text", "Capture sole proprietorship GST information before validating returns."]
          ]]

        data ->
          data
      end

    partnership_tabs =
      partnership_firms
      |> Enum.flat_map(fn pf ->
        pf_id = Map.get(pf, :id) || Map.get(pf, "id") || :new
        pf_name = Map.get(pf, :name) || Map.get(pf, "name") || "Partnership Firm"

        financial_infos =
          case Map.get(pf, :partnership_firm_financial_info) do
            list when is_list(list) -> list
            %{} = info -> [info]
            _ -> []
          end

        financial_infos
        |> Enum.map(fn info ->
          financial_info_id = Map.get(info, :id) || Map.get(info, "id")

          gst_info =
            Map.get(info, :partnership_firm_gst) ||
              Map.get(info, "partnership_firm_gst") ||
              %{}

          gst_id = Map.get(gst_info, :id) || Map.get(gst_info, "id")

          records =
            gst_info
            |> Map.get(:partnership_firm_gst_returns) ||
              Map.get(gst_info, "partnership_firm_gst_returns") ||
              []
            |> to_list.()

          table_form =
            [
              "table_form",
              %{
                title: "GST Returns",
                records: records,
                row_id: fn record ->
                  Map.get(record, :id) ||
                    Map.get(record, "id") ||
                    to_string(System.unique_integer([:positive]))
                end,
                columns: [
                  %{
                    label: "GSTIN",
                    render: fn record ->
                      Map.get(record, :gstin) || Map.get(record, "gstin") || "-"
                    end
                  },
                  %{
                    label: "Scheme",
                    render: fn record ->
                      Map.get(record, :scheme) || Map.get(record, "scheme") || "-"
                    end
                  },
                  %{
                    label: "Return Type",
                    render: fn record ->
                      Map.get(record, :gst_return) ||
                        Map.get(record, "gst_return") ||
                        Map.get(record, :gst_return_type) ||
                        Map.get(record, "gst_return_type") ||
                        "-"
                    end
                  },
                  %{
                    label: "Return Period",
                    render: fn record ->
                      format_period.(
                        Map.get(record, :return_period_from) || Map.get(record, "return_period_from"),
                        Map.get(record, :return_period_to) || Map.get(record, "return_period_to")
                      )
                    end
                  },
                  %{
                    label: "Filing Date",
                    render: fn record ->
                      format_date.(Map.get(record, :return_filing_date) || Map.get(record, "return_filing_date"))
                    end
                  },
                  %{
                    label: "Average Sales",
                    render: fn record ->
                      analysis =
                        Map.get(record, :partnership_firm_gst_analysis) ||
                          Map.get(record, "partnership_firm_gst_analysis") ||
                          %{}

                      value =
                        Map.get(analysis, :average_sales) ||
                          Map.get(analysis, "average_sales") ||
                          Map.get(analysis, :turnover) ||
                          Map.get(analysis, "turnover")

                      format_money.(value)
                    end
                  },
                  %{
                    label: "Net GST Liability",
                    render: fn record ->
                      analysis =
                        Map.get(record, :partnership_firm_gst_analysis) ||
                          Map.get(record, "partnership_firm_gst_analysis") ||
                          %{}

                      value =
                        Map.get(analysis, :net_gst_liability) ||
                          Map.get(analysis, "net_gst_liability") ||
                          Map.get(analysis, :total_gst_liability) ||
                          Map.get(analysis, "total_gst_liability")

                      format_money.(value)
                    end
                  },
                  AttachmentHelpers.column("partnership_firm_gst_returns")
                ],
                form: %{
                  action_form: [
                    target_module: DashWeb.PartnershipFirm.PartnershipFirmGSTReturnLive.FormComponent,
                    inner_id: "partnership-gst-" <> to_string(financial_info_id || pf_id),
                    layout_key: "partnership_firm_gst_returns",
                    module_assigns: %{
                      application_id: app_id,
                      partnership_firm_id: pf_id,
                      partnership_firm_name: pf_name,
                      partnership_firm_financial_info_id: financial_info_id,
                      partnership_firm_gst_id: gst_id
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        application_id: app_id,
                        partnership_firm_id: pf_id,
                        partnership_firm_name: pf_name,
                        partnership_firm_financial_info_id: financial_info_id,
                        partnership_firm_gst_id: gst_id
                      }
                    }
                  end,
                  on_edit: fn record, _ctx ->
                    %{
                      action: :edit,
                      module_assigns: %{
                        application_id: app_id,
                        partnership_firm_id: pf_id,
                        partnership_firm_name: pf_name,
                        partnership_firm_financial_info_id: financial_info_id,
                        partnership_firm_gst_id: gst_id,
                        partnership_firm_gst_return: record
                      }
                    }
                  end
                }
              }
            ]

          if financial_info_id in [nil, ""] do
            []
          else
            [
              "partnership-gst-" <> to_string(financial_info_id || pf_id),
              ["text", pf_name],
              [
                "multi",
                [
                  ["text", "GST returns linked to this partnership firm.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]
            ]
          end
        end)
      end)
      |> Enum.reject(&(&1 == []))
      |> case do
        [] ->
          [[
            "no-partnership-gst",
            ["text", "No Partnership Firm GST Data"],
            ["text", "Add partnership firm GST details to proceed."]
          ]]

        data ->
          data
      end

    tab_groups = [
      [
        "company-gst-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-prop-gst-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ],
      [
        "partnership-gst-group",
        ["text", "Partnership Firms"],
        ["tabs", partnership_tabs]
      ]
    ]

    [["unified-gst-returns", ["text", "GST Returns"], ["tabs", tab_groups]]]
  end
end

unified_gst_action_encoded = unified_gst_action_ast |> Macro.to_string() |> Base.encode64()

unified_income_sources_action_ast = quote do
  alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
  alias DashWeb.Utils.Layout, as: LayoutUtils
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")

    # Empty company tabs for this sole prop specific action
    company_tabs = [[
      "no-companies-income-sources",
      ["text", "No Companies"],
      ["text", "Income sources are not applicable for companies."]
    ]]

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    # Sole Proprietorship Income Sources Tabs
    sole_prop_tabs =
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
          itr_entries =
            case Map.get(info, :sole_proprietorship_itr_and_financials) do
              list when is_list(list) -> list
              %{} = itr -> [itr]
              _ -> []
            end

          itr_entries
          |> Enum.map(fn itr ->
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
              |> Enum.join(" • ")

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

            table_form =
              [
                "table_form",
                %{
                  title: "Income Sources",
                  records: records,
                  row_id: fn record ->
                    Map.get(record, :id) ||
                      Map.get(record, "id") ||
                      to_string(System.unique_integer([:positive]))
                  end,
                  columns: [
                    %{label: "Source", render: fn record ->
                        Map.get(record, :source) || Map.get(record, "source") || "-"
                      end},
                    %{label: "Amount", render: fn record ->
                        format_money.(Map.get(record, :amount) || Map.get(record, "amount"))
                      end},
                    %{label: "Percentage", render: fn record ->
                        percentage = Map.get(record, :percentage) || Map.get(record, "percentage")
                        cond do
                          percentage in [nil, ""] -> "-"
                          true -> to_string(percentage) <> "%"
                        end
                      end},
                    AttachmentHelpers.column("sole_proprietorship_income_sources")
                  ],
                  form: %{
                    action_form: [
                      target_module: DashWeb.SoleProprietorship.SoleProprietorshipIncomeSourcesLive.FormComponent,
                      inner_id: "income-sources-" <> to_string(itr_id),
                      layout_key: "sole_proprietorship_income_sources",
                      module_assigns: %{
                        application_id: app_id,
                        sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                        sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                        sole_proprietorship_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                        sole_proprietorship_itr_and_financials_id: itr_id,
                        sole_proprietorship_itr_and_financial_year: financial_year,
                        udv: sole_prop_income_sources_udv
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: app_id,
                          sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                          sole_proprietorship_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                          sole_proprietorship_itr_and_financials_id: itr_id,
                          sole_proprietorship_itr_and_financial_year: financial_year,
                          udv: sole_prop_income_sources_udv
                        }
                      }
                    end,
                    on_edit: fn record, _ctx ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          application_id: app_id,
                          sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                          sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                          sole_proprietorship_financial_info_id: Map.get(info, :id) || Map.get(info, "id"),
                          sole_proprietorship_itr_and_financials_id: itr_id,
                          sole_proprietorship_itr_and_financial_year: financial_year,
                          sole_proprietorship_income_sources: record,
                          udv: sole_prop_income_sources_udv
                        }
                      }
                    end
                  }
                }
              ]

            [
              "income-sources-" <> to_string(itr_id),
              ["text", if(label == "", do: "Income Sources", else: label)],
              [
                "multi",
                [
                  ["text", "Document income sources, amounts, and percentage breakdowns for the selected period.", [class: "text-xs text-gray-500 pb-2"]],
                  table_form
                ]
              ]
            ]
          end)
        end)
      end)
      |> case do
        [] ->
          [[
            "no-sole-props-income-sources",
            ["text", "No ITR Records"],
            ["text", "Add ITR and financial information before recording income sources."]
          ]]

        data ->
          data
      end

    # Combine into tab groups
    tab_groups = [
      [
        "companies-income-sources-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-income-sources-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ]
    ]

    [["unified-income-sources", ["text", "Income Sources"], ["tabs", tab_groups]]]

    %{
      "Unclassified manufacturing" => %{"U" => 20, "R" => 25},
      "Unclassified Wholesale trade" => %{"U" => 10, "R" => 15},
      "Unclassified Retail trade" => %{"U" => 20, "R" => 25},
      "Unclassified B2B Services" => %{"U" => 15, "R" => 20},
      "Unclassified B2C Services" => %{"U" => 25, "R" => 30},
      "Unclassified Transportation and logistics [ small veh owners]" => %{"U" => 25, "R" => 30},
      "Agriculture unclassified" => %{"U" => 25, "R" => 30},
      "Agriculture organic farming" => %{"U" => 25, "R" => 30},
      "Agriculture horticulture and floriculture" => %{"U" => 30, "R" => 35},
      "Agriculture Green house farming" => %{"U" => 40, "R" => 45},
      "Dairy farming unclassified" => %{"U" => 20, "R" => 25},
      "Dairy farming milk production" => %{"U" => 20, "R" => 25},
      "Dairy farming dairy products" => %{"U" => 25, "R" => 30},
      "Dairy farming cattle rearing" => %{"U" => 15, "R" => 20},
      "Poultry farming unclassified" => %{"U" => 10, "R" => 15},
      "Poultry farming egg production" => %{"U" => 10, "R" => 15},
      "Poultry farming boiler chicken farming" => %{"U" => 10, "R" => 20},
      "Poultry farming hatcheries" => %{"U" => 15, "R" => 20},
      "Fisheries and Aqua culture unclassified" => %{"U" => 20, "R" => 25},
      "Fisheries and Aqua culture fish farming" => %{"U" => 20, "R" => 25},
      "Fisheries and Aqua culture shrimp farming" => %{"U" => 25, "R" => 30},
      "Animal husbandry unclassified" => %{"U" => 15, "R" => 20},
      "Animal husbandry goat" => %{"U" => 15, "R" => 20},
      "Animal husbandry sheep" => %{"U" => 15, "R" => 20},
      "Animal husbandry pig" => %{"U" => 20, "R" => 25},
      "Bee keeping unclassified" => %{"U" => 25, "R" => 30},
      "Bee keeping apiary management" => %{"U" => 20, "R" => 25},
      "Bee keeping honey processing" => %{"U" => 30, "R" => 35},
      "Bee keeping bee wax products" => %{"U" => 25, "R" => 30},
      "Food processing unclassified" => %{"U" => 25, "R" => 30},
      "Food processing bakery products" => %{"U" => 30, "R" => 35},
      "Food processing pickle and sauce" => %{"U" => 25, "R" => 30},
      "Food processing spice grinding" => %{"U" => 35, "R" => 40},
      "Food processing flour mill" => %{"U" => 20, "R" => 25},
      "Food processing wafers, namkins" => %{"U" => 30, "R" => 35},
      "retail and trade unclassified" => %{"U" => 20, "R" => 25},
      "retail and trade stationery shops" => %{"U" => 15, "R" => 20},
      "retail and trade medical stores" => %{"U" => 20, "R" => 25},
      "retail and trade grocerry store" => %{"U" => 20, "R" => 25},
      "retail and trade agri supply stores" => %{"U" => 20, "R" => 25},
      "retail and trade mobile and accessories shops" => %{"U" => 20, "R" => 25},
      "retail and trade automobile sub-dealers" => %{"U" => 15, "R" => 20},
      "retail and trade Fruits and vegetables" => %{"U" => 35, "R" => 40},
      "wholesale trade unclassified" => %{"U" => 10, "R" => 15},
      "wholesale trade agri inputs and equipments" => %{"U" => 10, "R" => 15},
      "wholesale trade agri output" => %{"U" => 20, "R" => 25},
      "Handloon and Textile unclassified" => %{"U" => 25, "R" => 30},
      "Handloon and Textile weaving" => %{"U" => 30, "R" => 35},
      "Handloon and Textile kniting" => %{"U" => 25, "R" => 30},
      "Handloon and Textile dyeing and printing" => %{"U" => 30, "R" => 35},
      "Tailoring and garment making unclassified" => %{"U" => 25, "R" => 30},
      "Tailoring and garment making custom tailoring" => %{"U" => 20, "R" => 25},
      "Tailoring and garment making ready made garment production" => %{"U" => 25, "R" => 30},
      "Tailoring and garment making embroidery services" => %{"U" => 30, "R" => 35},
      "Water management and Irrigation unclassified" => %{"U" => 20, "R" => 25},
      "Water management and Irrigation tube well drilling" => %{"U" => 20, "R" => 25},
      "Water management and Irrigation drip irrigation" => %{"U" => 20, "R" => 25},
      "Water management and Irrigation water harvesting solutions" => %{"U" => 20, "R" => 25},
      "construction and building materials unclassified" => %{"U" => 15, "R" => 20},
      "construction and building materials brick making" => %{"U" => 20, "R" => 25},
      "construction and building materials sand and gravel supply" => %{"U" => 15, "R" => 20},
      "construction and building materials small-scale construction services" => %{"U" => 15, "R" => 20},
      "construction and building materials interior decoration" => %{"U" => 25, "R" => 30},
      "construction and building materials real estate brokerage" => %{"U" => 15, "R" => 20},
      "cottage industries unclassified" => %{"U" => 20, "R" => 25},
      "cottage industries soap" => %{"U" => 25, "R" => 30},
      "cottage industries candle" => %{"U" => 30, "R" => 35},
      "cottage industries packaging material" => %{"U" => 20, "R" => 25},
      "cottage industries basket weaving" => %{"U" => 30, "R" => 35},
      "cottage industries mat making" => %{"U" => 25, "R" => 30},
      "cottage industries toy making" => %{"U" => 25, "R" => 30},
      "renewable energy unclassified" => %{"U" => 20, "R" => 25},
      "renewable energy biogas production" => %{"U" => 25, "R" => 30},
      "renewable energy solar energy" => %{"U" => 20, "R" => 25},
      "renewable energy wind energy" => %{"U" => 20, "R" => 25},
      "Mechanized services unclassified" => %{"U" => 20, "R" => 25},
      "Mechanized services vehicle repair workshops" => %{"U" => 20, "R" => 25},
      "Mechanized services auto parts stores" => %{"U" => 15, "R" => 20},
      "Mechanized services car washing services" => %{"U" => 20, "R" => 25},
      "Mechanized services tractor and farm equipment rental" => %{"U" => 20, "R" => 25},
      "Mechanized services small machinery repair" => %{"U" => 20, "R" => 25},
      "Mechanized services welding and fabrication" => %{"U" => 25, "R" => 30},
      "Handicrafts unclassified" => %{"U" => 30, "R" => 35},
      "Handicrafts Pottery and ceramics" => %{"U" => 35, "R" => 40},
      "Handicrafts bamboo and cane products" => %{"U" => 30, "R" => 35},
      "Handicrafts wood, metal, glass carving" => %{"U" => 25, "R" => 30},
      "Herbal and medicinal plants unclassified" => %{"U" => 30, "R" => 35},
      "Herbal and medicinal plants cultivation of herbs" => %{"U" => 25, "R" => 30},
      "Herbal and medicinal plants manufacturing of herbs" => %{"U" => 30, "R" => 35},
      "Herbal and medicinal plants essential oil extraction" => %{"U" => 30, "R" => 35},
      "Educational services unclassified" => %{"U" => 25, "R" => 30},
      "Educational services Coaching Centers" => %{"U" => 30, "R" => 35},
      "Educational services skill development training" => %{"U" => 25, "R" => 30},
      "Educational services literacy programs" => %{"U" => 20, "R" => 25},
      "Educational services computer training" => %{"U" => 25, "R" => 30},
      "tourism unclassified" => %{"U" => 15, "R" => 20},
      "tourism homestays" => %{"U" => 20, "R" => 25},
      "tourism guide tours" => %{"U" => 15, "R" => 20},
      "tourism travel agencies" => %{"U" => 10, "R" => 15},
      "tourism local eateries" => %{"U" => 25, "R" => 30}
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

      is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
      is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

      cond do
        is_rural -> Map.get(margin_map, "R", 25)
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
                Map.get(credit, :business_credits) ||
                  Map.get(credit, "business_credits")

              amount_paise = parse_money_paise.(business_credits_amount)

              case amount_paise do
                0 -> {sum, count}
                value -> {sum + value, count + 1}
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
          Map.get(financial_info, :sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

        itr_entries
        |> Enum.reduce(acc, fn itr, acc2 ->
          income_sources =
            Map.get(itr, :sole_proprietorship_income_sources) ||
              Map.get(itr, "sole_proprietorship_income_sources") ||
              []
            |> case do
              nil -> []
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          income_sources
          |> Enum.reduce(acc2, fn record, acc3 ->
            udfd_record = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

            per_month_sale_value =
              Map.get(udfd_record, "Per month Sale[Units/Quantity]") ||
                Map.get(udfd_record, "Per month Sale") ||
                Map.get(record, :value_1) ||
                Map.get(record, "Per month Sale")

            sale_price_value =
              Map.get(udfd_record, "Sale Price[Price per unit]") ||
                Map.get(udfd_record, "Sale Price") ||
                Map.get(record, :field_2) ||
                Map.get(record, "Sale Price")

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
            net_income_rupees = max(revenue_rupees - expense_rupees, 0)

            net_margin =
              if revenue_rupees > 0 do
                (net_income_rupees / revenue_rupees) * 100
              else
                nil
              end

            industry_margin = get_industry_margin.(sp, 0)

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
      if is_number(foir_value) do
        :erlang.float_to_binary(foir_value * 1.0, decimals: 2) <> "%"
      else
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
            Map.get(itr, :sole_proprietorship_income_sources) ||
              Map.get(itr, "sole_proprietorship_income_sources") ||
              []
        |> case do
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
            Map.get(udfd, "Per month Sale[Units/Quantity]") ||
                                        Map.get(udfd, "Per month Sale") ||
                                        Map.get(record, :value_1) ||
                                        Map.get(record, "Per month Sale")

          sale_price_value =
            Map.get(udfd, "Sale Price[Price per unit]") ||
                                    Map.get(udfd, "Sale Price") ||
                                    Map.get(record, :field_2) ||
                                    Map.get(record, "Sale Price")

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

                  is_rural = String.contains?(String.downcase(locality_str || ""), "rural")
                  is_urban = String.contains?(String.downcase(locality_str || ""), "urban")

                  cond do
                    is_rural -> Map.get(margin_map, "R", 25)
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
          Map.get(financial_info, :sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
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

    total_income_considered_paise = salary_income_paise + total_pd_income_considered_paise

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
      "EPL Loan",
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
    is_ubl2 = product == "UBL2"
    {overall_source_type_for_turnover, _} = cond do
      is_ubl2 ->
        if business_income_for_foir_paise >= kachha_income_for_foir_paise do
          {:banking_credit, business_income_for_foir_paise}
        else
          {:other_income, kachha_income_for_foir_paise}
        end
      true ->
        max_income_turnover = max(business_income_for_foir_paise, max(kachha_income_for_foir_paise, pd_income_for_foir_paise))
        cond do
          max_income_turnover == pd_income_for_foir_paise -> {:pd_income, pd_income_for_foir_paise}
          max_income_turnover == kachha_income_for_foir_paise -> {:other_income, kachha_income_for_foir_paise}
          true -> {:banking_credit, business_income_for_foir_paise}
        end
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

          itr_entries = Map.get(financial_info, :sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
            |> case do
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          itr_entries
          |> Enum.reduce(acc, fn itr, acc2 ->
            income_sources = Map.get(itr, :sole_proprietorship_income_sources) ||
              Map.get(itr, "sole_proprietorship_income_sources") ||
              []
              |> case do
                nil -> []
                list when is_list(list) -> list
                %{} = record -> [record]
                _ -> []
              end

            total_revenue_rupees = income_sources
            |> Enum.reduce(0, fn record, revenue_acc ->
              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
              per_month_sale = Map.get(udfd, "Per month Sale[Units/Quantity]") ||
                Map.get(udfd, "Per month Sale") ||
                Map.get(record, :value_1) ||
                Map.get(record, "Per month Sale")
              sale_price = Map.get(udfd, "Sale Price[Price per unit]") ||
                Map.get(udfd, "Sale Price") ||
                Map.get(record, :field_2) ||
                Map.get(record, "Sale Price")

              per_month_rupees = parse_udf_number.(per_month_sale)
              sale_price_rupees = parse_udf_number.(sale_price)
              revenue_acc + (per_month_rupees * sale_price_rupees)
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
          financial_info
          |> Map.get(:sole_proprietorship_itr_and_financials) ||
            Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
            []
          |> case do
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

                  per_month_sale_value = Map.get(udfd, "Per month Sale[Units/Quantity]") ||
                                        Map.get(udfd, "Per month Sale") ||
                                        Map.get(record, :value_1) ||
                                        Map.get(record, "Per month Sale")

                  sale_price_value = Map.get(udfd, "Sale Price[Price per unit]") ||
                                    Map.get(udfd, "Sale Price") ||
                                    Map.get(record, :field_2) ||
                                    Map.get(record, "Sale Price")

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

              foir_table = if show_foir_table_global do
                [
                  "list",
                  ["FOIR Calculation", foir_table_rows_global],
                  [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                ]
              else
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
                              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
                              value = Map.get(udfd, "Per month Sale[Units/Quantity]") ||
                                      Map.get(udfd, "Per month Sale") ||
                                      Map.get(record, :value_1) ||
                                      Map.get(record, "Per month Sale")
                              format_money.(value)
                            end
                          },
                          %{
                            label: "Sale Price[Price per unit]",
                            render: fn record ->
                              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
                              value = Map.get(udfd, "Sale Price[Price per unit]") ||
                                      Map.get(udfd, "Sale Price") ||
                                      Map.get(record, :field_2) ||
                                      Map.get(record, "Sale Price")
                              format_money.(value)
                            end
                          },
                          %{
                            label: "Net Revenue",
                            render: fn record ->
                              # Get UDF fields from udfd map
                              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}

                              # Try to get from UDF first, then fallback to direct record fields
                              per_month_sale_value = Map.get(udfd, "Per month Sale[Units/Quantity]") ||
                                                    Map.get(udfd, "Per month Sale") ||
                                                    Map.get(record, :value_1) ||
                                                    Map.get(record, "Per month Sale")

                              sale_price_value = Map.get(udfd, "Sale Price[Price per unit]") ||
                                                 Map.get(udfd, "Sale Price") ||
                                                 Map.get(record, :field_2) ||
                                                 Map.get(record, "Sale Price")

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
                              per_month_sale_value = Map.get(udfd, "Per month Sale[Units/Quantity]") ||
                                                    Map.get(udfd, "Per month Sale") ||
                                                    Map.get(record, :value_1) ||
                                                    Map.get(record, "Per month Sale")

                              sale_price_value = Map.get(udfd, "Sale Price[Price per unit]") ||
                                                 Map.get(udfd, "Sale Price") ||
                                                 Map.get(record, :field_2) ||
                                                 Map.get(record, "Sale Price")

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

    # Combine into tab groups
    tab_groups = [
      [
        "companies-income-sources-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-income-sources-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ]
    ]

    [["unified-income-sources", ["text", "Income Sources"], ["tabs", tab_groups]]]
  end
end

unified_income_sources_action_encoded = unified_income_sources_action_ast |> Macro.to_string() |> Base.encode64()

unified_salary_action_ast = quote do
  alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
  alias DashWeb.Utils.Layout, as: LayoutUtils
  fn application, _user ->
    app_id = Map.get(application, :id) || Map.get(application, "id")

    # Empty company tabs for this sole prop specific action
    company_tabs = [[
      "no-companies-salary",
      ["text", "No Companies"],
      ["text", "Salary information is not applicable for companies."]
    ]]

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    partnership_firms =
      Map.get(application, :partnership_firms, []) ||
        Map.get(application, "partnership_firms") ||
        []

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    format_date = fn value ->
      case value do
        %Date{} = date -> Date.to_string(date)
        nil -> "-"
        "" -> "-"
        other -> to_string(other)
      end
    end

    # Sole Proprietorship Salary Tabs
    sole_prop_tabs =
      sole_props
      |> Enum.flat_map(fn sp ->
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
            [[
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
            ]]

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

            [[
              "salary-" <> tab_id,
              ["text", sp.name || "Sole Proprietor"],
              section
            ]]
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

    # Combine into tab groups
    tab_groups = [
      [
        "companies-salary-group",
        ["text", "Companies"],
        ["tabs", company_tabs]
      ],
      [
        "sole-props-salary-group",
        ["text", "Sole Proprietorships"],
        ["tabs", sole_prop_tabs]
      ]
    ]

    [["unified-salary", ["text", "Salary"], ["tabs", tab_groups]]]
  end
end

unified_salary_action_encoded = unified_salary_action_ast |> Macro.to_string() |> Base.encode64()


loan_application_fee_ast = quote do
  alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
  alias DashWeb.Utils.Layout, as: LayoutUtils
  fn application, _user ->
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

    loan_application_fee_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:fee_type, :fee_amount, :fee_waiver, :payment_status, :payment_mode, :payment_date, :payment_transaction_id],
        message: "This field is required!"
      )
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
        float when is_float(float) -> :erlang.float_to_binary(float * 1.0, decimals: 2)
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
                application_id: application.id || Map.get(application, "id"),
                udv: loan_application_fee_udv
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  udv: loan_application_fee_udv
                }
              }
            end,
            on_edit: fn record, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  loan_application_fee: record,
                  udv: loan_application_fee_udv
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
  alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
  alias DashWeb.Utils.Layout, as: LayoutUtils
  fn application, _user ->
    to_list = fn value ->
      cond do
        is_list(value) -> value
        is_map(value) -> [value]
        true -> []
      end
    end

    build_display = fn name, applicant_type, doc_type ->
      name_part =
        case {name, applicant_type} do
          {nil, _} -> "-"
          {"", _} -> "-"
          {n, nil} -> n
          {n, ""} -> n
          {n, t} -> "#{n} (#{t})"
        end

      doc_part =
        case doc_type do
          nil -> "-"
          "" -> "-"
          other -> to_string(other)
        end

      "#{name_part} - #{doc_part}"
    end

    companies =
      Map.get(application, :companies) ||
        Map.get(application, "companies") ||
        []

    partnership_firms =
      Map.get(application, :partnership_firms) ||
        Map.get(application, "partnership_firms") ||
        []

    sole_props = Map.get(application, :sole_proprietorships) || Map.get(application, "sole_proprietorships") || []

    company_kyc_records =
      companies
      |> Enum.flat_map(fn company ->
        company_name =
          Map.get(company, :name) ||
            Map.get(company, "name") ||
            "Company"

        kyc_entries =
          (Map.get(company, :company_kyc_info) ||
             Map.get(company, "company_kyc_info") ||
             [])
          |> to_list.()

        Enum.map(kyc_entries, fn entry ->
          doc_type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
          Map.put(entry, :document_display, build_display.(company_name, nil, doc_type))
        end)
      end)

    partnership_kyc_records =
      partnership_firms
      |> Enum.flat_map(fn firm ->
        firm_name =
          Map.get(firm, :name) ||
            Map.get(firm, "name") ||
            "Partnership Firm"

        kyc_entries =
          (Map.get(firm, :partnership_firm_kyc_info) ||
             Map.get(firm, "partnership_firm_kyc_info") ||
             [])
          |> to_list.()

        Enum.map(kyc_entries, fn entry ->
          doc_type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
          Map.put(entry, :document_display, build_display.(firm_name, nil, doc_type))
        end)
      end)

    sole_prop_kyc_records =
      sole_props
      |> Enum.flat_map(fn sp ->
        sp_name =
          Map.get(sp, :name) ||
            Map.get(sp, "name") ||
            "Borrower"

        applicant_type = Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")

        kyc_entries =
          (Map.get(sp, :sole_proprietorship_kyc_info) ||
             Map.get(sp, "sole_proprietorship_kyc_info") ||
             [])
          |> to_list.()

        Enum.map(kyc_entries, fn entry ->
          doc_type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
          Map.put(entry, :document_display, build_display.(sp_name, applicant_type, doc_type))
        end)
      end)

    build_table = fn title, records, attachment_key ->
      case records do
        [] ->
          nil

        _ ->
          [
            "table_form",
            %{
              title: title,
              records: records,
              row_id: fn record ->
                Map.get(record, :id) ||
                  Map.get(record, "id") ||
                  Map.get(record, :uuid) ||
                  Map.get(record, "uuid") ||
                  Map.get(record, :temp_id) ||
                  Map.get(record, "temp_id") ||
                  to_string(System.unique_integer([:positive]))
              end,
              columns: [
                %{
                  label: "Applicant - Document",
                  render: fn record ->
                    Map.get(record, :document_display) || Map.get(record, "document_display") || "-"
                  end
                },
                %{
                  label: "Status",
                  render: fn _record -> ["badge-info", "Available"] end
                },
                AttachmentHelpers.column(attachment_key)
              ],
              form: %{action_form: []}
            }
          ]
      end
    end

    checklist_tables =
      [
        build_table.("KYC Checklist - Sole Proprietorships", sole_prop_kyc_records, "sole_proprietorship_kyc_info"),
        build_table.("KYC Checklist - Companies", company_kyc_records, "company_kyc_info"),
        build_table.("KYC Checklist - Partnership Firms", partnership_kyc_records, "partnership_firm_kyc_info")
      ]
      |> Enum.reject(&is_nil/1)

    checklist_content =
      case checklist_tables do
        [] ->
          [["text", "No KYC entries available for the checklist."]]

        tables ->
          tables
      end

    [
      [
        "document-checklist-summary",
        ["text", "Document Checklist Summary"],
        [
          "multi",
          checklist_content
        ]
      ]
    ]
  end
end

document_checklist_summary_encoded = document_checklist_summary_ast |> Macro.to_string() |> Base.encode64()

sanction_details_ast = quote do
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
        is_float(value) -> :erlang.float_to_binary(value * 1.0, [decimals: 2]) <> "%"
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
              label: "Product",
              render: fn rec -> format_text.(Map.get(rec, :loan_type) || Map.get(rec, "loan_type")) end
            },
            %{
              label: "Processing Fee",
              render: fn rec -> format_money.(Map.get(rec, :processing_fee) || Map.get(rec, "processing_fee")) end
            },
            %{
              label: "Document Fee",
              render: fn rec -> format_money.(Map.get(rec, :document_fee) || Map.get(rec, "document_fee")) end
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

    section =
      [
        "multi",
        [
          ["text", "Review and manage sanction details including loan terms, interest rates, and approval information.", [class: "text-xs text-gray-500 pb-2"]],
          sanction_details_table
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

sanction_details_encoded = sanction_details_ast |> Macro.to_string() |> Base.encode64()

# cad_sanction_details_ast = quote do
#   fn application, _user ->
#     sanction_details =
#       Map.get(application, :sanction_details) ||
#         Map.get(application, "sanction_details")

#     format_money = fn value ->
#       case value do
#         %Money{} = money -> Money.to_string(money)
#         %{amount: amount} -> to_string(amount)
#         %{"amount" => amount} -> to_string(amount)
#         nil -> "-"
#         "" -> "-"
#         other -> to_string(other)
#       end
#     end

#     format_text = fn value ->
#       case value do
#         nil -> "-"
#         "" -> "-"
#         other when is_binary(other) -> String.trim(other)
#         other -> to_string(other)
#       end
#     end

#     format_percent = fn value ->
#       cond do
#         is_float(value) -> :erlang.float_to_binary(value, [decimals: 2]) <> "%"
#         is_integer(value) -> to_string(value) <> "%"
#         value in [nil, "", :undefined] -> "-"
#         true -> to_string(value)
#       end
#     end

#     format_bool = fn value ->
#       case value do
#         true -> "Yes"
#         false -> "No"
#         nil -> "-"
#         other -> to_string(other)
#       end
#     end

#     # Main Sanction Details Table
#     sanction_details_records =
#       case sanction_details do
#         nil -> []
#         record -> [record]
#       end

#     sanction_details_table =
#       [
#         "table_form",
#         %{
#           title: "Sanction Details",
#           records: sanction_details_records,
#           row_id: fn rec ->
#             (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
#             |> to_string()
#           end,
#           columns: [
#             %{
#               label: "Loan Amount",
#               render: fn rec -> format_money.(Map.get(rec, :loan_amount) || Map.get(rec, "loan_amount")) end
#             },
#             %{
#               label: "Loan Type",
#               render: fn rec -> format_text.(Map.get(rec, :loan_type) || Map.get(rec, "loan_type")) end
#             },
#             %{
#               label: "Secured",
#               render: fn rec -> format_bool.(Map.get(rec, :secured) || Map.get(rec, "secured")) end
#             },
#             %{
#               label: "Tenure",
#               render: fn rec ->
#                 tenure_value = Map.get(rec, :tenure) || Map.get(rec, "tenure")
#                 tenure_type = Map.get(rec, :tenure_type) || Map.get(rec, "tenure_type")

#                 case tenure_value do
#                   nil -> "-"
#                   t ->
#                     [to_string(t), tenure_type] |> Enum.reject(&is_nil/1) |> Enum.join(" ") |> String.trim()
#                 end
#               end
#             },
#             %{
#               label: "ROI",
#               render: fn rec -> format_percent.(Map.get(rec, :rate_of_interest) || Map.get(rec, "rate_of_interest")) end
#             },
#             %{
#               label: "APR",
#               render: fn rec -> format_percent.(Map.get(rec, :annualized_percentage_rate) || Map.get(rec, "annualized_percentage_rate")) end
#             },
#             %{
#               label: "Installment",
#               render: fn rec -> format_money.(Map.get(rec, :installment) || Map.get(rec, "installment")) end
#             },
#             %{
#               label: "Approved By",
#               render: fn rec -> format_text.(Map.get(rec, :approved_by) || Map.get(rec, "approved_by")) end
#             },
#             Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sanction_details")
#           ],
#           form: %{
#             action_form: [
#               target_module: DashWeb.SanctionDetailsLive.FormComponent,
#               inner_id: "sanction-details-" <> to_string(application.id || :new),
#               layout_key: "sanction_details",
#               module_assigns: %{
#                 application_id: application.id || Map.get(application, "id")
#               }
#             ],
#             on_new: fn _ctx ->
#               %{
#                 action: :new,
#                 module_assigns: %{
#                   application_id: application.id || Map.get(application, "id")
#                 }
#               }
#             end,
#             on_edit: fn rec, _ctx ->
#               %{
#                 action: :edit,
#                 module_assigns: %{
#                   application_id: application.id || Map.get(application, "id"),
#                   sanction_details: rec
#                 }
#               }
#             end
#           }
#         }
#       ]

#     # Sanction Checklist (NDC-style) using attachments + sanction UDF statuses
#     sa_udf =
#       case sanction_details do
#         nil -> %{}
#         rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
#       end

#     attachments = Map.get(sanction_details || %{}, :attachments) || Map.get(sanction_details || %{}, "attachments") || %{}
#     # Flatten attachment names to compare against expected document keywords (case-insensitive)
#     attachment_names =
#       case attachments do
#         at when is_map(at) ->
#           Enum.reduce(at, [], fn {_k, v}, acc ->
#             cond do
#               is_map(v) and Map.has_key?(v, "client_name") ->
#                 [String.downcase(Map.get(v, "client_name") || "") | acc]
#               is_map(v) and Map.has_key?(v, :client_name) ->
#                 [String.downcase(Map.get(v, :client_name) || "") | acc]
#               is_map(v) and Map.has_key?(v, "application_attachment") ->
#                 nested = get_in(v, ["application_attachment", "attachment"]) || %{}
#                 nested_names =
#                   nested
#                   |> Map.values()
#                   |> Enum.map(fn att -> String.downcase(Map.get(att, "client_name") || Map.get(att, :client_name) || "") end)
#                 nested_names ++ acc
#               is_map(v) and Map.has_key?(v, :attachment) ->
#                 nested = Map.get(v, :attachment) || %{}
#                 nested_names =
#                   nested
#                   |> Map.values()
#                   |> Enum.map(fn att -> String.downcase(Map.get(att, "client_name") || Map.get(att, :client_name) || "") end)
#                 nested_names ++ acc
#               true ->
#                 acc
#             end
#           end)
#         _ -> []
#       end

#     has_attachment_for = fn keywords ->
#       kw = Enum.map(keywords, &String.downcase/1)
#       Enum.any?(attachment_names, fn name ->
#         Enum.any?(kw, fn k -> String.contains?(name, k) end)
#       end)
#     end

#     expect_eq = fn key, expected ->
#       (sa_udf |> Map.get(key)) == expected
#     end

#     checklist_defs = [
#       {"KFS (Key Fact Statement)", "KFS Status", "KFS generated and verified with repayment schedule appended.", ["kfs"]},
#       {"Sanction Letter", "Sanction Letter Status", "Loan sanction terms finalized and approved.", ["sanction"]},
#       {"Demand Promissory Note", "DPN Status", "Demand Promissory Note signed and verified.", ["dpn", "promissory"]},
#       {"D.P. Note Delivery cum Waiver Letter", "DPN Waiver Letter Status", "Waiver letter verified and signed by the borrower.", ["waiver", "dpn"]},
#       {"Stamp Papers for TLA", "TLA Stamp Paper Status", "Stamp papers for TLA verified and reconciled.", ["tla", "stamp"]},
#       {"Term Loan Agreement (TLA)", "TLA Status", "Term Loan Agreement signed and verified.", ["tla", "term", "loan", "agreement"]},
#       {"Stamp Papers for PG", "PG Stamp Paper Status", "Stamp papers for PG verified and reconciled.", ["pg", "stamp"]},
#       {"Deed of Guarantee (PG)", "PG Deed Status", "Deed of Guarantee signed and verified.", ["deed", "guarantee", "pg"]},
#       {"General Declaration & Undertaking", "Declaration Status", "Declaration and undertaking signed and verified.", ["declaration"]},
#       {"NACH Mandate Letter", "NACH Mandate Status", "NACH mandate completed and utility code registered.", ["nach"]},
#       {"Welcome Letter", "Welcome Letter Status", "Welcome letter prepared and shared with borrower.", ["welcome"]},
#       {"Fair Practices Code", "Fair Practices Code Status", "Borrower acknowledgment of fair practices verified.", ["fair", "practices", "fpc"]},
#       {"Indemnity Letter for Communication", "Indemnity Letter Status", "Indemnity letter for communication signed and verified.", ["indemnity"]},
#       {"Self-Declaration Form", "Self-Declaration Status", "Borrower self-declaration form signed and verified.", ["self", "declaration"]},
#       {"Report Authorization Form", "Report Authorization Status", "Report authorization signed and verified.", ["report", "authorization"]},
#       {"Disbursement Request Letter", "Disbursement Request Status", "Disbursement request received and verified.", ["disbursement", "request"]},
#       {"Letter from the Borrower", "Borrower Letter Status", "Borrower's acknowledgment letter verified.", ["borrower", "letter"]},
#       {"Self Declared Net Worth Certificate", "Net Worth Certificate Status", "Net worth certificate verified and uploaded.", ["net", "worth"]},
#       {"Insurance Policy Document", "Insurance Policy Status", "Insurance policy details shared.", ["insurance", "policy"]},
#       {"Customer Consent Documentation", "Consent Documentation Status", "Customer consent document verified and uploaded.", ["consent", "documentation"]},
#       {"Disbursement Note", "Disbursement Note Status", "Disbursement note verified and ready for release.", ["disbursement", "note"]}
#     ]

#     # NDC-style 8-column checklist table
#     sanction_details_id =
#       case sanction_details do
#         nil -> nil
#         %{} = rec -> Map.get(rec, :id) || Map.get(rec, "id")
#       end

#     files_cell =
#       if attachments not in [nil, %{}] do
#         "Refer Sanction Letter Attachment"
#       else
#         "NA"
#       end

#     badge = fn ok? -> if ok?, do: ["badge-info", "Available"], else: ["badge-error", "Not Available"] end

#     sa_list = []

#     # KFS
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("KFS Status", "KFS generated and verified with repayment schedule appended.") do
#         sa_list ++ [["Loan Agreements", "KFS (Key Fact Statement)", "All Borrowers", badge.(true), "Non-Critical", "KFS Verified", files_cell, "KFS generated and verified with repayment schedule appended."]]
#       else
#         sa_list ++ [["Loan Agreements", "KFS (Key Fact Statement)", "All Borrowers", badge.(false), "Non-Critical", "Not Verified", "NA", "KFS not uploaded, preparation required."]]
#       end

#     # Sanction Letter
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Sanction Letter Status", "Loan sanction terms finalized and approved.") do
#         sa_list ++ [["Loan Agreements", "Sanction Letter", "All Borrowers/Guarantor", badge.(true), "Critical", "Verified", files_cell, "Loan sanction terms finalized and approved."]]
#       else
#         sa_list ++ [["Loan Agreements", "Sanction Letter", "All Borrowers/Guarantor", badge.(false), "Non Critical", "E-signature required", "NA", "Sanction letter not available."]]
#       end

#     # DPN
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("DPN Status", "Demand Promissory Note signed and verified.") do
#         sa_list ++ [["Loan Agreements", "Demand Promissory Note", "Borrower", badge.(true), "Critical", "DPN Verified", "Refer Agreement", "Demand Promissory Note signed and verified."]]
#       else
#         sa_list ++ [["Loan Agreements", "Demand Promissory Note", "Borrower", badge.(false), "Critical", "Not Verified", "NA", "Demand Promissory Note not uploaded, execution required."]]
#       end

#     # DPN Waiver Letter
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("DPN Waiver Letter Status", "Waiver letter verified and signed by the borrower.") do
#         sa_list ++ [["Loan Agreements", "D.P. Note Delivery cum Waiver Letter", "Borrower", badge.(true), "Critical", "DP Note Verified", "Refer Agreement", "Waiver letter verified and signed by the borrower."]]
#       else
#         sa_list ++ [["Loan Agreements", "D.P. Note Delivery cum Waiver Letter", "Borrower", badge.(false), "Critical", "Not Verified", "NA", "Waiver letter not uploaded, signing required."]]
#       end

#     # Stamp papers TLA
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("TLA Stamp Paper Status", "Stamp papers for TLA verified and reconciled.") do
#         sa_list ++ [["Loan Agreements", "Stamp Papers for TLA", "All Borrowers", badge.(true), "Non-Critical", "TLA Verified", files_cell, "Stamp papers for TLA verified and reconciled."]]
#       else
#         sa_list ++ [["Loan Agreements", "Stamp Papers for TLA", "All Borrowers", badge.(false), "Non-Critical", "Not Verified", "NA", "Stamp papers for TLA not shared, allocation required."]]
#       end

#     # TLA
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("TLA Status", "Term Loan Agreement signed and verified.") do
#         sa_list ++ [["Loan Agreements", "Term Loan Agreement (TLA)", "Borrower", badge.(true), "Critical", "TLA Verified", "Refer Agreement", "Term Loan Agreement signed and verified."]]
#       else
#         sa_list ++ [["Loan Agreements", "Term Loan Agreement (TLA)", "Borrower", badge.(false), "Critical", "E-signature and stamp papers pending", "NA", "TLA not available, signing and upload required."]]
#       end

#     # PG Stamp Paper
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("PG Stamp Paper Status", "Stamp papers for PG verified and reconciled.") do
#         sa_list ++ [["Loan Agreements", "Stamp Papers for PG", "Guarantor", badge.(true), "Critical", "PG Verified", "Refer Agreement", "Stamp papers for PG verified and reconciled."]]
#       else
#         sa_list ++ [["Loan Agreements", "Stamp Papers for PG", "Guarantor", badge.(false), "Critical", "Pending allocation and printing", "NA", "Stamp papers for PG not shared, allocation required."]]
#       end

#     # PG Deed
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("PG Deed Status", "Deed of Guarantee signed and verified.") do
#         sa_list ++ [["Loan Agreements", "Deed of Guarantee (PG)", "Guarantor", badge.(true), "Critical", "PG Verified", "Refer Agreement", "Deed of Guarantee signed and verified."]]
#       else
#         sa_list ++ [["Loan Agreements", "Deed of Guarantee (PG)", "Guarantor", badge.(false), "Critical", "Pending allocation and printing", "NA", "Deed of Guarantee not available, signing required."]]
#       end

#     # Declaration
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Declaration Status", "Declaration and undertaking signed and verified.") do
#         sa_list ++ [["Loan Agreements", "General Declaration & Undertaking", "Borrower", badge.(true), "Critical", "Declaration Verified", "Refer Agreement", "Declaration and undertaking signed and verified."]]
#       else
#         sa_list ++ [["Loan Agreements", "General Declaration & Undertaking", "Borrower", badge.(false), "Critical", "Pending E-signature", "NA", "Deed of Guarantee not available, signing required."]]
#       end

#     # NACH
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("NACH Mandate Status", "NACH mandate completed and utility code registered.") do
#         sa_list ++ [["Post Sanction Documents", "NACH Mandate Letter", "Borrower", badge.(true), "Critical", "NACH Verified", "Refer Agreement", "NACH mandate completed and utility code registered."]]
#       else
#         sa_list ++ [["Post Sanction Documents", "NACH Mandate Letter", "Borrower", badge.(false), "Critical", "Utility code registration pending", "NA", "NACH mandate not available, registration required."]]
#       end

#     # Welcome Letter
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Welcome Letter Status", "Welcome letter prepared and shared with borrower.") do
#         sa_list ++ [["Post Sanction Documents", "Welcome Letter", "Borrower", badge.(true), "Critical", "Welcome Letter Verified", "Refer Agreement", "Welcome letter prepared and shared with borrower."]]
#       else
#         sa_list ++ [["Post Sanction Documents", "Welcome Letter", "Borrower", badge.(false), "Critical", "Pending generation", "NA", "Welcome letter not available, generation required."]]
#       end

#     # Fair Practices Code
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Fair Practices Code Status", "Borrower acknowledgment of fair practices verified.") do
#         sa_list ++ [["Post Sanction Documents", "Fair Practices Code", "Borrower", badge.(true), "Critical", "Fair Practices Code Verified", "Refer Agreement", "Borrower acknowledgment of fair practices verified."]]
#       else
#         sa_list ++ [["Post Sanction Documents", "Fair Practices Code", "Borrower", badge.(false), "Critical", "E-signature required", "NA", "Fair Practices Code acknowledgment missing, upload required."]]
#       end

#     # Indemnity Letter
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Indemnity Letter Status", "Indemnity letter for communication signed and verified.") do
#         sa_list ++ [["Post Sanction Documents", "Indemnity Letter for Communication", "Borrower", badge.(true), "Critical", "Indemnity Letter for Communication Verified", "Refer Agreement", "Indemnity letter for communication signed and verified."]]
#       else
#         sa_list ++ [["Post Sanction Documents", "Indemnity Letter for Communication", "Borrower", badge.(false), "Critical", "Pending acknowledgment", "NA", "Indemnity letter not uploaded, signing required."]]
#       end

#     # Self-Declaration
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Self-Declaration Status", "Borrower self-declaration form signed and verified.") do
#         sa_list ++ [["Post Sanction Documents", "Self-Declaration Form", "Borrower", badge.(true), "Critical", "Self Declaration Verified", "Refer Agreement", "Borrower self-declaration form signed and verified."]]
#       else
#         sa_list ++ [["Post Sanction Documents", "Self-Declaration Form", "Borrower", badge.(false), "Critical", "Pending E-signature", "NA", "Self-declaration form not available, upload required."]]
#       end

#     # Report Authorization
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Report Authorization Status", "Report authorization signed and verified.") do
#         sa_list ++ [["Post Sanction Documents", "Report Authorization Form", "Borrower", badge.(true), "Critical", "Report Authorization Form Verified", "Refer Agreement", "Report authorization signed and verified."]]
#       else
#         sa_list ++ [["Post Sanction Documents", "Report Authorization Form", "Borrower", badge.(false), "Critical", "Pending E-signature", "NA", "Report authorization not available, upload required."]]
#       end

#     # Disbursement Request
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Disbursement Request Status", "Disbursement request received and verified.") do
#         sa_list ++ [["Post Sanction Documents", "Disbursement Request Letter", "Borrower", badge.(true), "Critical", "Disbursement Request Letter Verified", "Refer Agreement", "Disbursement request received and verified."]]
#       else
#         sa_list ++ [["Post Sanction Documents", "Disbursement Request Letter", "Borrower", badge.(false), "Critical", "Pending updated repayment details", "NA", "Disbursement request not submitted, upload required."]]
#       end

#     # Letter from the Borrower
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Borrower Letter Status", "Borrower's acknowledgment letter verified.") do
#         sa_list ++ [["Post Sanction Documents", "Letter from the Borrower", "Borrower", badge.(true), "Critical", "Letter from the Borrower Verified", "Refer Agreement", "Borrower's acknowledgment letter verified."]]
#       else
#         sa_list ++ [["Post Sanction Documents", "Letter from the Borrower", "Borrower", badge.(false), "Critical", "Acknowledgment of terms required", "NA", "Acknowledgment letter not available, upload required."]]
#       end

#     # Proprietorship Declaration
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Proprietorship Declaration Status", "Proprietorship declaration signed and verified.") do
#         sa_list ++ [["Post Sanction Documents", "Self-Declaration for Proprietorship", "Borrower", badge.(true), "Critical", "Self-Declaration for Proprietorship Verified", "Refer Agreement", "Proprietorship declaration signed and verified."]]
#       else
#         sa_list ++ [["Post Sanction Documents", "Self-Declaration for Proprietorship", "Borrower", ["text", ""], "Critical", "Pending acknowledgment", "NA", "Proprietorship declaration not available, upload required."]]
#       end

#     # Net Worth Certificate
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Net Worth Certificate Status", "Net worth certificate verified and uploaded.") do
#         sa_list ++ [["Post Sanction Documents", "Self Declared Net Worth Certificate", "All Borrowers/Guarantor", badge.(true), "Non Critical", "Verified", files_cell, "Verified"]]
#       else
#         sa_list ++ [["Post Sanction Documents", "Self Declared Net Worth Certificate", "All Borrowers/Guarantor", ["text", ""], "Non Critical", "Not Verified", "NA", "Not Verified"]]
#       end

#     # Insurance Policy
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Insurance Policy Status", "Insurance policy details shared.") do
#         sa_list ++ [["Post Sanction Documents", "Insurance Policy Document", "Borrower", badge.(true), "Critical", "Insurance Policy Document Verified", "Refer Agreement", "Insurance policy details shared."]]
#       else
#         sa_list ++ [["Post Sanction Documents", "Insurance Policy Document", "Borrower", ["text", ""], "Critical", "Issuance or acknowledgment pending", "NA", "Insurance policy details not yet shared."]]
#       end

#     # Customer Consent
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Consent Documentation Status", "Customer consent document verified and uploaded.") do
#         sa_list ++ [["Post Sanction Documents", "Customer Consent Documentation", "Borrower", badge.(true), "Critical", "Customer Consent Documentation Verified", "Refer Agreement", "Customer consent document verified and uploaded."]]
#       else
#         sa_list ++ [["Post Sanction Documents", "Customer Consent Documentation", "Borrower", ["text", ""], "Critical", "Customer consent document not received", "NA", "Customer consent document not available, upload required."]]
#       end

#     # Disbursement Note
#     sa_list =
#       if (attachments not in [nil, %{}]) and expect_eq.("Disbursement Note Status", "Disbursement note verified and ready for release.") do
#         sa_list ++ [["Post Sanction Documents", "Disbursement Note", "All Borrowers/Guarantors", badge.(true), "Critical", "Disbursement Note Verified", "Refer Agreement", "Disbursement note verified and ready for release."]]
#       else
#         sa_list ++ [["Post Sanction Documents", "Disbursement Note", "All Borrowers/Guarantors", badge.(false), "Critical", "Disbursement note not available", "NA", "Disbursement note not available, final check required."]]
#       end

#     checklist_title = ["Document Group", "Document Type", "Applicant Type", "Available/Not Available(NA)", "Criticality"]

#     header_row = Enum.map(checklist_title, fn h -> ["text", h] end)
#     rows =
#       Enum.map(sa_list, fn [g, d, a, b, c | _rest] ->
#         [
#           ["text", g],
#           ["text", d],
#           ["text", a],
#           b,
#           ["text", c]
#         ]
#       end)

#     sanction_ndc_table =
#       [
#         "table",
#         ["Sanction Details", [header_row | rows]],
#         [class: "rounded-lg border border-gray-200 bg-white"]
#       ]

#     section =
#       [
#         "multi",
#         [
#           ["text", "Review and manage sanction details including loan terms, interest rates, and approval information.", [class: "text-xs text-gray-500 pb-2"]],
#           sanction_details_table,
#           sanction_ndc_table
#         ]
#       ]

#     [
#       [
#         "sanction-details",
#         ["text", "Sanction Details"],
#         section
#       ]
#     ]
#   end
# end

# cad_sanction_details_encoded = cad_sanction_details_ast |> Macro.to_string() |> Base.encode64()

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
        float when is_float(float) -> :erlang.float_to_binary(float * 1.0, decimals: 2)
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
                application_id: application.id,
                # udv: disbursal_details_udv
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id,
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  disbursal_details: rec,
                }
              }
            end
          }
        }
      ]
    content_items =
      [
        ["text", "Review disbursal  details.", [class: "text-xs text-gray-500 pb-2"]],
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

# Compile-time validation for "Invoice details" action - mirrors runtime decode/compile.
# If this fails, the error will surface here with full details.
try do
  decoded = Base.decode64!(disbursal_details_encoded)
  _ = Code.string_to_quoted!(decoded)
  _ = Code.compile_string(decoded)
rescue
  e -> reraise(e, __STACKTRACE__)
end

disbursal_esign_ast = quote do
  fn application, _user ->
    alias DashWeb.Utils.Layout, as: LayoutUtils
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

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
                application_id: application.id || Map.get(application, "id"),
                udv: disbursal_esign_udv
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  udv: disbursal_esign_udv
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  disbursal_details: rec,
                  udv: disbursal_esign_udv
                }
              }
            end
          }
        }
      ]

    content_items =
      [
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



# # Independent action AST created at script level (not nested)
# esign_actions_ast = quote do
#   fn application, user ->

#     alias Dash.Integrations
#     alias Dash.Repo
#     IO.inspect("=== CUSTOM ESIGN ACTIONS AST EXECUTED ===", label: "ESIGN_DEBUG")

#     # Template configuration
#     template_name = "Application Form.docx"
#     workflow_name = "#{application.id}-#{template_name}"

#     # Fetch workflow status for inline summary display
#     {esign_status, workflow_details} =
#       case Integrations.get_workflow_details_by_type_and_stub("esign", workflow_name) do
#         %{details: details} -> {Map.get(details, "status", "NOT_STARTED"), details}
#         _ -> {"NOT_STARTED", %{}}
#       end

#     contract_name = Map.get(workflow_details, "Document Type", "Application Form")

#     status_badge =
#       case esign_status do
#         "NOT_STARTED" -> ["badge-info", "Not Started"]
#         "IN_PROGRESS" -> ["badge-warning", "In Progress"]
#         "COMPLETED" -> ["badge-success", "Completed"]
#         "FAILED" -> ["badge-error", "Failed"]
#         "CANCELLED" -> ["badge-warning", "Cancelled"]
#         _ -> ["badge-info", "Unknown"]
#       end

#     action_text =
#       case esign_status do
#         "NOT_STARTED" -> "Initiate E-Sign"
#         "IN_PROGRESS" -> "View Status"
#         "COMPLETED" -> "Download Documents"
#         "FAILED" -> "Retry E-Sign"
#         "CANCELLED" -> "Restart E-Sign"
#         _ -> "Manage Signing"
#       end

#     # Lender signers configuration
#     lender_signers = [
#       %{
#         "signerName" => "Poshita Goyal",
#         "signerEmail" => "poshitagoyal11@gmail.com",
#         "signerMobile" => "8880683271",
#         "signatureType" => "AADHAARESIGN-OTP",
#         "cancelBySigner" => false,
#         "signerType" => "samunnati",
#         "uidLastFourDigits" => "7824",
#         "signatures" => [
#           %{
#             "pageNo" => [7],
#             "signaturePosition" => ["customize"],
#             "xCoordinate" => [
#               64
#           ],
#           "yCoordinate" => [
#               60
#           ]
#           }
#         ]
#       },
#       %{
#         "signerName" => "Chilukuri Lavanya",
#         "signerEmail" => "lavanyashyamchilukuri@gmail.com",
#         "signerMobile" => "6304574550",
#         "signatureType" => "AADHAARESIGN-OTP",
#         "cancelBySigner" => false,
#         "signerType" => "EPL Jn",
#         "uidLastFourDigits" => "8706",
#         "signatures" => [
#           %{
#             "pageNo" => [7],
#             "signaturePosition" => ["customize"],
#             "xCoordinate" => [
#               92
#           ],
#           "yCoordinate" => [
#               370
#           ]
#           }
#         ]
#       }
#     ]

#     # Sort sole_proprietorships by applicant_type priority with index
#     sorted_applicants = (application.sole_proprietorships || [])
#     |> Enum.with_index()
#     |> Enum.sort_by(fn {sp, _index} ->
#       applicant_type = Map.get(sp, :applicant_type, "")
#       case applicant_type do
#         "Applicant" -> 0
#         "Co-Applicant" -> 1
#         _ -> 2  # Any other types go last
#       end
#     end)
#     |> Enum.map(fn {sp, _index} -> sp end)


#     # Helper function to safely extract and validate Aadhar UID
#     get_aadhar_uid = fn sp ->
#       case sp
#            |> Map.get(:sole_proprietorship_kyc_info, [])
#            |> Enum.find(fn ki -> Map.get(ki, :document_type) == "Aadhar" end) do
#         nil ->
#           {:error, "Aadhar document not found for #{Map.get(sp, :name, "applicant")}"}
#         aadhar_doc ->
#           case Map.get(aadhar_doc, :document_uid) do
#             nil ->
#               {:error, "Aadhar UID not found for #{Map.get(sp, :name, "applicant")}"}
#             uid when is_binary(uid) and byte_size(uid) >= 4 ->
#               # Extract last 4 digits from the UID
#               {:ok, String.slice(uid, -4, 4)}
#             uid ->
#               {:error, "Invalid Aadhar UID format for #{Map.get(sp, :name, "applicant")}: #{inspect(uid)}"}
#           end
#       end
#     end

#     # Helper function to create signer object with validation
#     create_signer = fn sp, signer_type, x_coordinate, y_coordinate ->
#       case get_aadhar_uid.(sp) do
#         {:ok, last_four_digits} ->
#           {:ok, %{
#             "signerName" => sp |> Map.get(:name),
#             "signerEmail" => sp |> Map.get(:email),
#             "signerMobile" => sp |> Map.get(:mobile_number),
#             "signatureType" => "AADHAARESIGN-OTP",
#             "cancelBySigner" => true,
#             "signerType" => signer_type,
#             "uidLastFourDigits" => last_four_digits,
#             "signatures" => [
#               %{
#                 "pageNo" => ["all"],
#                 "signaturePosition" => ["customize"],
#                 "xCoordinate" => [x_coordinate],
#                 "yCoordinate" => [y_coordinate]
#               }
#             ]
#           }}
#         {:error, error_msg} ->
#           {:error, error_msg}
#       end
#     end

#     # Collect validation errors and valid signers
#     validation_errors = []
#     valid_signers = []

#     # Check for photo.pdf in application attachments
#     photo_validation_errors = case application do
#       %{attachments: attachments} when is_map(attachments) ->
#         photo_found = Enum.find_value(attachments, fn {_key, attachment} ->
#           case attachment do
#             %{"application_attachment" => %{attachment: nested_attachments}} when is_map(nested_attachments) ->
#               Enum.find_value(nested_attachments, fn {_key, att_data} ->
#                 case att_data do
#                   %{"client_name" => "photo.pdf"} -> true
#                   _ -> nil
#                 end
#               end)
#             %{"client_name" => "photo.pdf"} -> true
#             %{attachment: nested_attachments} when is_map(nested_attachments) ->
#               Enum.find_value(nested_attachments, fn {_key, att_data} ->
#                 case att_data do
#                   %{"client_name" => "photo.pdf"} -> true
#                   _ -> nil
#                 end
#               end)
#             _ -> nil
#           end
#         end)

#         if photo_found == nil do
#           ["Photo document (photo.pdf) is required in Application section"]
#         else
#           []
#         end
#       _ -> ["Photo document (photo.pdf) is required in Application section"]
#     end

#     validation_errors = validation_errors ++ photo_validation_errors

#     # Create individual signer variables based on sorted_applicants with error handling
#     {applicant_signer, validation_errors} = case Enum.at(sorted_applicants, 0) do
#       nil -> {nil, validation_errors}
#       sp ->
#         if Map.get(sp, :applicant_type) == "Applicant" do
#           case create_signer.(sp, "applicant", 236, 60) do
#             {:ok, signer} -> {signer, validation_errors}
#             {:error, error_msg} -> {nil, [error_msg | validation_errors]}
#           end
#         else
#           {nil, validation_errors}
#         end
#     end

#     {co_applicant_1_signer, validation_errors} = case Enum.at(sorted_applicants, 1) do
#       nil -> {nil, validation_errors}
#       sp ->
#         if Map.get(sp, :applicant_type) == "Co-Applicant" do
#           case create_signer.(sp, "co_applicant", 431, 80) do
#             {:ok, signer} -> {signer, validation_errors}
#             {:error, error_msg} -> {nil, [error_msg | validation_errors]}
#           end
#         else
#           {nil, validation_errors}
#         end
#     end

#     {co_applicant_2_signer, validation_errors} = case Enum.at(sorted_applicants, 2) do
#       nil -> {nil, validation_errors}
#       sp ->
#         if Map.get(sp, :applicant_type) == "Co-Applicant" do
#           case create_signer.(sp, "co_applicant", 435, 29) do
#             {:ok, signer} -> {signer, validation_errors}
#             {:error, error_msg} -> {nil, [error_msg | validation_errors]}
#           end
#         else
#           {nil, validation_errors}
#         end
#     end

#     # If there are validation errors, return an error action instead
#     if length(validation_errors) > 0 do
#       error_message = "E-Sign Setup Issues: " <> Enum.join(validation_errors, "; ")
#       [
#         [
#           "esign_error",
#           "E-Sign Configuration Error",
#           ["text", error_message]
#         ]
#       ]
#     else
#       # Proceed with normal signer setup
#       signers = [applicant_signer, co_applicant_1_signer, co_applicant_2_signer]
#       |> Enum.filter(&(!is_nil(&1)))
#       |> Kernel.++(lender_signers)

#       # Configuration for splitting signed documents
#       #signedDocumentSplitConfig = %{
#       #  "sanction_letter" => [1,2],
#       #  "terms_conditions" => [2,3],
#       #}

#       # Build contract details
#       base_contract_details = %{
#         "signerDetails" => signers,
#         "contractName" => "Application Form",
#         "contractExecuterName" => "Mannjal",
#         "successRedirectUrl" => "https://samfin.mannjal.com/success",
#         "failureRedirectUrl" => "https://samfin.mannjal.com/failure",
#         "contractTtl" => 525600
#       }

#       contract_details = base_contract_details


#       # Helper function to extract photo.pdf from application attachments
#       extract_photo_data = fn attachment ->
#         case attachment do
#           %{"application_attachment" => %{attachment: nested_attachments}} when is_map(nested_attachments) ->
#             Enum.find_value(nested_attachments, fn {_key, att_data} ->
#               case att_data do
#                 %{"client_name" => "photo.pdf"} = data -> data
#                 _ -> nil
#               end
#             end)

#           %{"client_name" => "photo.pdf"} = att ->
#             att

#           %{attachment: nested_attachments} when is_map(nested_attachments) ->
#             Enum.find_value(nested_attachments, fn {_key, att_data} ->
#               case att_data do
#                 %{"client_name" => "photo.pdf"} = data -> data
#                 _ -> nil
#               end
#             end)

#           _ -> nil
#         end
#       end

#       # Helper function to infer document type from attachment
#       infer_document_type_from_attachment = fn attachment ->
#         case attachment do
#           %{"client_name" => client_name} ->
#             case Dash.Workflows.Esign.DocumentTypeConfig.type_from_extension(client_name) do
#               {:ok, doc_type} -> doc_type
#               {:error, _} -> nil  # Let validation handle unsupported types
#             end
#           _ -> nil  # Let validation handle missing client_name
#         end
#       end

#       # SAFE TEMPLATE EXTRACTION (WORKING VERSION)
#       template_attachment = try do
#         (application.product.export_application_templates || [])
#         |> Enum.find_value(fn {key, attachment} ->
#           case attachment do
#             %{"client_name" => ^template_name} = data -> {key, data}
#             _ -> nil
#           end
#         end)
#         |> case do
#           {key, data} -> %{key => data}
#           nil -> %{}
#         end
#       rescue
#         _ -> %{}
#       end



#       document_details = %{
#         "type" => "template",
#         "attachment" => template_attachment
#       }

#       # Photo configuration - look for photo.pdf in application attachments
#       photo_attachment =
#         case application do
#           %{attachments: attachments} when is_map(attachments) ->
#             Enum.find_value(attachments, fn {_key, attachment} ->
#               case extract_photo_data.(attachment) do
#                 nil -> nil
#                 att_data -> {"photo_document", att_data}
#               end
#             end)
#           _ -> nil
#         end

#       photo_details = case photo_attachment do
#         {"photo_document", attachment} ->
#           %{
#             "estamp_type" => "back_attached",
#             "type" => infer_document_type_from_attachment.(attachment),
#             "attachment" => %{"estamp_document" => attachment}
#           }
#         _ -> nil
#       end

#       status_rows = [
#         [
#           ["text", "Document Type"],
#           ["text", contract_name]
#         ],
#         [
#           ["text", "Status"],
#           status_badge
#         ],
#         [
#           ["text", "Recommended Action"],
#           ["text", action_text]
#         ]
#       ]

#       summary_list =
#         [
#           "list",
#           ["E-SIGN Status", status_rows],
#           [class: "rounded-lg border border-gray-200 bg-white text-sm"]
#         ]

#       workflow_components =
#         [
#           ["text", "Manage signing progress using the workflow panel.", [class: "text-xs text-gray-500 pb-2"]],
#           [
#             "live_component",
#             %{
#               module: DashWeb.Workflows.Esign.ShowComponent,
#               id: "esign-workflow-#{application.id}-app-form-#{Ecto.UUID.generate()}",
#               contract_details: contract_details,
#               document_details: document_details,
#               stamp_details: photo_details,
#               workflow_name: workflow_name
#             }
#           ]
#         ]

#       layout_content =
#         [
#           "layout",
#           [
#             nil,
#             [
#               ["column", "Status Overview", [summary_list]],
#               ["column", "Workflow", workflow_components]
#             ]
#           ],
#           [class: "grid gap-4 md:grid-cols-2"]
#         ]

#       [
#         [
#           "esign_workflow",
#           ["text", "Manage E-Sign"],
#           layout_content
#         ]
#       ]
#     end
#   end
# end

# esign_actions_encoded = esign_actions_ast |> Macro.to_string() |> Base.encode64()
# # KFS and Sanction Letter E-Sign AST
# kfs_esign_actions_ast = quote do
#   fn application, user ->

#     alias Dash.Integrations
#     alias Dash.Repo
#     IO.inspect("=== KFS ESIGN ACTIONS AST EXECUTED ===", label: "KFS_ESIGN_DEBUG")

#     # Template configuration for merged document
#     template_name = "Loan Docs.docx"
#     workflow_name = "#{application.id}-#{template_name}"

#     # Fetch workflow status for inline summary display
#     {esign_status, workflow_details} =
#       case Integrations.get_workflow_details_by_type_and_stub("esign", workflow_name) do
#         %{details: details} -> {Map.get(details, "status", "NOT_STARTED"), details}
#         _ -> {"NOT_STARTED", %{}}
#       end

#     contract_name = Map.get(workflow_details, "Document Type", "KFS and Sanction Letter")

#     status_badge =
#       case esign_status do
#         "NOT_STARTED" -> ["badge-info", "Not Started"]
#         "IN_PROGRESS" -> ["badge-warning", "In Progress"]
#         "COMPLETED" -> ["badge-success", "Completed"]
#         "FAILED" -> ["badge-error", "Failed"]
#         "CANCELLED" -> ["badge-warning", "Cancelled"]
#         _ -> ["badge-info", "Unknown"]
#       end

#     action_text =
#       case esign_status do
#         "NOT_STARTED" -> "Initiate E-Sign"
#         "IN_PROGRESS" -> "View Status"
#         "COMPLETED" -> "Download Documents"
#         "FAILED" -> "Retry E-Sign"
#         "CANCELLED" -> "Restart E-Sign"
#         _ -> "Manage Signing"
#       end

#     # Sort sole_proprietorships by applicant_type priority with index
#     sorted_applicants = (application.sole_proprietorships || [])
#     |> Enum.with_index()
#     |> Enum.sort_by(fn {sp, _index} ->
#       applicant_type = Map.get(sp, :applicant_type, "")
#       case applicant_type do
#         "Applicant" -> 0
#         "Co-Applicant" -> 1
#         _ -> 2  # Any other types go last
#       end
#     end)
#     |> Enum.map(fn {sp, _index} -> sp end)

#     # Lender signers configuration
#     lender_signers = [
#       %{
#         "signerName" => "Poshita Goyal",
#         "signerEmail" => "poshitagoyal11@gmail.com",
#         "signerMobile" => "8880683271",
#         "signatureType" => "AADHAARESIGN-OTP",
#         "cancelBySigner" => false,
#         "signerType" => "Sammunati",
#         "uidLastFourDigits" => "7824",
#         "signatures" => [
#           %{
#             "pageNo" => [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 31, 39, 40],
#             "signaturePosition" => ["customize"],
#             "xCoordinate" => [64],
#             "yCoordinate" => [60]
#           }
#         ]
#       },
#       %{
#         "signerName" => "Chilukuri Lavanya",
#         "signerEmail" => "lavanyashyamchilukuri@gmail.com",
#         "signerMobile" => "6304574550",
#         "signatureType" => "AADHAARESIGN-OTP",
#         "cancelBySigner" => false,
#         "signerType" => "Sammunati",
#         "uidLastFourDigits" => "8706",
#         "signatures" => [
#           %{
#             "pageNo" => [32],
#             "signaturePosition" => ["customize"],
#             "xCoordinate" => [69],
#             "yCoordinate" => [200]
#           },
#           %{
#             "pageNo" => [34],
#             "signaturePosition" => ["customize"],
#             "xCoordinate" => [339],
#             "yCoordinate" => [375]
#           }
#         ]
#       }
#     ]

#     # Helper function to safely extract and validate Aadhar UID
#     get_aadhar_uid = fn sp ->
#       case sp
#            |> Map.get(:sole_proprietorship_kyc_info, [])
#            |> Enum.find(fn ki -> Map.get(ki, :document_type) == "Aadhar" end) do
#         nil ->
#           {:error, "Aadhar document not found for #{Map.get(sp, :name, "applicant")}"}
#         aadhar_doc ->
#           case Map.get(aadhar_doc, :document_uid) do
#             nil ->
#               {:error, "Aadhar UID not found for #{Map.get(sp, :name, "applicant")}"}
#             uid when is_binary(uid) and byte_size(uid) >= 4 ->
#               # Extract last 4 digits from the UID
#               {:ok, String.slice(uid, -4, 4)}
#             uid ->
#               {:error, "Invalid Aadhar UID format for #{Map.get(sp, :name, "applicant")}: #{inspect(uid)}"}
#           end
#       end
#     end

#     # Helper function to create signer object with validation
#     create_signer = fn sp, signer_type, x_coordinate, y_coordinate, page_numbers ->
#       case get_aadhar_uid.(sp) do
#         {:ok, last_four_digits} ->
#           {:ok, %{
#             "signerName" => sp |> Map.get(:name),
#             "signerEmail" => sp |> Map.get(:email),
#             "signerMobile" => sp |> Map.get(:mobile_number),
#             "signatureType" => "AADHAARESIGN-OTP",
#             "cancelBySigner" => true,
#             "signerType" => signer_type,
#             "uidLastFourDigits" => last_four_digits,
#             "signatures" => [
#               %{
#                 "pageNo" => page_numbers,
#                 "signaturePosition" => ["customize"],
#                 "xCoordinate" => [x_coordinate],
#                 "yCoordinate" => [y_coordinate]
#               }
#             ]
#           }}
#         {:error, error_msg} ->
#           {:error, error_msg}
#       end
#     end

#     # Collect validation errors
#     validation_errors = []

#     # Check for estamp.pdf in sanction_details
#     estamp_validation_errors = case application.sanction_details do
#       %{attachments: attachments} when is_map(attachments) ->
#         estamp_found = Enum.find_value(attachments, fn {_key, attachment} ->
#           case attachment do
#             %{"application_attachment" => %{attachment: nested_attachments}} when is_map(nested_attachments) ->
#               Enum.find_value(nested_attachments, fn {_key, att_data} ->
#                 case att_data do
#                   %{"client_name" => "estamp.pdf"} -> true
#                   _ -> nil
#                 end
#               end)
#             %{"client_name" => "estamp.pdf"} -> true
#             %{attachment: nested_attachments} when is_map(nested_attachments) ->
#               Enum.find_value(nested_attachments, fn {_key, att_data} ->
#                 case att_data do
#                   %{"client_name" => "estamp.pdf"} -> true
#                   _ -> nil
#                 end
#               end)
#             _ -> nil
#           end
#         end)

#         if estamp_found == nil do
#           ["E-Stamp document (estamp.pdf) is required in Sanction Details section"]
#         else
#           []
#         end
#       _ -> ["E-Stamp document (estamp.pdf) is required in Sanction Details section"]
#     end

#     validation_errors = validation_errors ++ estamp_validation_errors

#     # Create individual signer variables based on sorted_applicants with error handling
#     {applicant_signer, validation_errors} = case Enum.at(sorted_applicants, 0) do
#       nil -> {nil, validation_errors}
#       sp ->
#         if Map.get(sp, :applicant_type) == "Applicant" do
#           case create_signer.(sp, "applicant", 236, 60, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 33, 34, 35, 36, 37, 38, 39, 40]) do
#             {:ok, signer} -> {signer, validation_errors}
#             {:error, error_msg} -> {nil, [error_msg | validation_errors]}
#           end
#         else
#           {nil, validation_errors}
#         end
#     end

#     {co_applicant_1_signer, validation_errors} = case Enum.at(sorted_applicants, 1) do
#       nil -> {nil, validation_errors}
#       sp ->
#         if Map.get(sp, :applicant_type) == "Co-Applicant" do
#           case create_signer.(sp, "co_applicant", 431, 80, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 33, 34, 35, 39, 40]) do
#             {:ok, signer} -> {signer, validation_errors}
#             {:error, error_msg} -> {nil, [error_msg | validation_errors]}
#           end
#         else
#           {nil, validation_errors}
#         end
#     end

#     {co_applicant_2_signer, validation_errors} = case Enum.at(sorted_applicants, 2) do
#       nil -> {nil, validation_errors}
#       sp ->
#         if Map.get(sp, :applicant_type) == "Co-Applicant" do
#           case create_signer.(sp, "co_applicant", 435, 29, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 33, 34, 35, 39, 40]) do
#             {:ok, signer} -> {signer, validation_errors}
#             {:error, error_msg} -> {nil, [error_msg | validation_errors]}
#           end
#         else
#           {nil, validation_errors}
#         end
#     end

#     # If there are validation errors, return an error action instead
#     if length(validation_errors) > 0 do
#       error_message = "E-Sign Setup Issues: " <> Enum.join(validation_errors, "; ")
#       [
#         [
#           "esign_error",
#           "E-Sign Configuration Error",
#           ["text", error_message]
#         ]
#       ]
#     else
#       # Proceed with normal signer setup
#       signers = [applicant_signer, co_applicant_1_signer, co_applicant_2_signer]
#       |> Enum.filter(&(!is_nil(&1)))
#       |> Kernel.++(lender_signers)

#       # Configuration for splitting signed documents
#       signedDocumentSplitConfig = %{
#         "KFS" => [1,2,3,4,5],
#         "Sanction Letter" => [6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40],
#       }

#       # Build contract details
#       base_contract_details = %{
#         "signerDetails" => signers,
#         "contractName" => "KFS and Sanction Letter",
#         "contractExecuterName" => "Sammunati",
#         "successRedirectUrl" => "https://samfin.mannjal.com/esign/success",
#         "failureRedirectUrl" => "https://samfin.mannjal.com/esign/failure",
#         "contractTtl" => 525600,
#       }

#       contract_details = if signedDocumentSplitConfig do
#         Map.put(base_contract_details, "signedDocumentSplitConfig", signedDocumentSplitConfig)
#       else
#         base_contract_details
#       end

#       # Helper function to extract estamp.pdf from sanction_details attachments
#       extract_estamp_data = fn attachment ->
#         case attachment do
#           %{"application_attachment" => %{attachment: nested_attachments}} when is_map(nested_attachments) ->
#             Enum.find_value(nested_attachments, fn {_key, att_data} ->
#               case att_data do
#                 %{"client_name" => "estamp.pdf"} = data -> data
#                 _ -> nil
#               end
#             end)

#           %{"client_name" => "estamp.pdf"} = att ->
#             att

#           %{attachment: nested_attachments} when is_map(nested_attachments) ->
#             Enum.find_value(nested_attachments, fn {_key, att_data} ->
#               case att_data do
#                 %{"client_name" => "estamp.pdf"} = data -> data
#                 _ -> nil
#               end
#             end)

#           _ -> nil
#         end
#       end

#       # Helper function to infer document type from attachment
#       infer_document_type_from_attachment = fn attachment ->
#         case attachment do
#           %{"client_name" => client_name} ->
#             case Dash.Workflows.Esign.DocumentTypeConfig.type_from_extension(client_name) do
#               {:ok, doc_type} -> doc_type
#               {:error, _} -> nil  # Let validation handle unsupported types
#             end
#           _ -> nil  # Let validation handle missing client_name
#         end
#       end

#       # SAFE TEMPLATE EXTRACTION for merged document
#       template_attachment = try do
#         (application.product.export_application_templates || [])
#         |> Enum.map(fn {key, attachment} ->
#           extracted = case attachment do
#             %{"application_attachment" => %{attachment: nested_attachments}} when is_map(nested_attachments) ->
#               nested_attachments
#               |> Map.values()
#               |> List.first()

#             %{attachment: nested_attachments} when is_map(nested_attachments) ->
#               nested_attachments
#               |> Map.values()
#               |> List.first()

#             att when is_map(att) -> att

#             _ -> nil
#           end

#           case extracted do
#             %{"client_name" => ^template_name} = data -> {key, data}
#             _ -> nil
#           end
#         end)
#         |> Enum.reject(&is_nil/1)
#         |> Map.new()
#       rescue
#         _ -> %{}
#       end

#       document_details = %{
#         "type" => "template",
#         "attachment" => template_attachment,
#         "modifiers" => ["insert-kfs-table"]
#       }

#       # E-stamp configuration - look for estamp.pdf in sanction_details attachments
#       estamp_attachment =
#         case application.sanction_details do
#           %{attachments: attachments} when is_map(attachments) ->
#             Enum.find_value(attachments, fn {_key, attachment} ->
#               case extract_estamp_data.(attachment) do
#                 nil -> nil
#                 att_data -> {"estamp_document", att_data}
#               end
#             end)
#           _ -> nil
#         end

#       estamp_details = case estamp_attachment do
#         {"estamp_document", attachment} ->
#           %{
#             "estamp_type" => "back_attached",
#             "type" => "pdf",
#             "attachment" => %{"estamp_document" => attachment}
#           }
#         _ -> nil
#       end

#       status_rows = [
#         [
#           ["text", "Document Type"],
#           ["text", contract_name]
#         ],
#         [
#           ["text", "Status"],
#           status_badge
#         ],
#         [
#           ["text", "Recommended Action"],
#           ["text", action_text]
#         ]
#       ]

#       summary_list =
#         [
#           "list",
#           ["E-SIGN Status", status_rows],
#           [class: "rounded-lg border border-gray-200 bg-white text-sm"]
#         ]

#       workflow_components =
#         [
#           ["text", "Manage signing progress using the workflow panel.", [class: "text-xs text-gray-500 pb-2"]],
#           [
#             "live_component",
#             %{
#               module: DashWeb.Workflows.Esign.ShowComponent,
#               id: "esign-workflow-#{application.id}-kfs-sl-#{Ecto.UUID.generate()}",
#               contract_details: contract_details,
#               document_details: document_details,
#               stamp_details: estamp_details,
#               workflow_name: workflow_name
#             }
#           ]
#         ]

#       layout_content =
#         [
#           "layout",
#           [
#             nil,
#             [
#               ["column", "Status Overview", [summary_list]],
#               ["column", "Workflow", workflow_components]
#             ]
#           ],
#           [class: "grid gap-4 md:grid-cols-2"]
#         ]

#       [
#         [
#           "esign_workflow",
#           ["text", "Manage E-Sign"],
#           layout_content
#         ]
#       ]
#     end
#   end
# end

# kfs_esign_actions_encoded = kfs_esign_actions_ast |> Macro.to_string() |> Base.encode64()

sanction_details_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

    sanction_details =
      case sanction_details do
        list when is_list(list) -> List.first(list) || %{}
        %{} = rec -> rec
        _ -> %{}
      end
    sanction_details_udv = fn changeset ->
      # Enforce required base fields (schema/UDL)
      changeset =
        Ecto.Changeset.validate_required(
          changeset,
          [:loan_amount, :loan_type, :tenure_type, :rate_of_interest, :tenure],
          message: "This field is required!"
        )

      changeset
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

    format_percent = fn value ->
      cond do
        is_float(value) -> :erlang.float_to_binary(value * 1.0, [decimals: 2]) <> "%"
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

    data = sanction_details

    user_layout =
      DashWeb.SanctionDetailsLive.Utils.default_layout()
      |> Enum.map(fn
        ["loan_type" = field, _label, type] -> [field, "Loan Type", ["options", ["Invoice Financing"]]]
        other -> other
      end)
      |> Enum.filter(fn [x | _] ->
        x in [
          "loan_amount",
          "loan_type",
          "tenure_type",
          "tenure",
          "rate_of_interest",
          "attachments"
        ]
      end)

    udf = %{
      "sanction_details" => []
    }

    # Sanction Checklist Summary (reuse docgen checklist summary)
    sa_udf = Map.get(data || %{}, :udfd) || Map.get(data || %{}, "udfd") || %{}

    status_options = %{
      "KFS Status" => [
        "KFS generated and verified with repayment schedule appended.",
        "KFS not uploaded, preparation required."
      ],
      "Sanction Letter Status" => [
        "Loan sanction terms finalized and approved.",
        "Sanction letter not available."
      ],
      "DPN Status" => [
        "Demand Promissory Note signed and verified.",
        "Demand Promissory Note not uploaded, execution required."
      ],
      "DPN Waiver Letter Status" => [
        "Waiver letter verified and signed by the borrower.",
        "Waiver letter not uploaded, signing required."
      ],
      "TLA Stamp Paper Status" => [
        "Stamp papers for TLA verified and reconciled.",
        "Stamp papers for TLA not shared, allocation required."
      ],
      "TLA Status" => [
        "Term Loan Agreement signed and verified.",
        "TLA not available, signing and upload required."
      ],
      "PG Stamp Paper Status" => [
        "Stamp papers for PG verified and reconciled.",
        " Stamp papers for PG not shared, allocation required."
      ],
      "PG Deed Status" => [
        "Deed of Guarantee signed and verified.",
        "Deed of Guarantee not available, signing required."
      ],
      "Declaration Status" => [
        "Declaration and undertaking signed and verified.",
        "Declaration and undertaking not available, upload required."
      ],
      "NACH Mandate Status" => [
        "NACH mandate completed and utility code registered.",
        "NACH mandate not available, registration required."
      ],
      "Welcome Letter Status" => [
        "Welcome letter prepared and shared with borrower.",
        "Welcome letter not available, generation required."
      ],
      "Fair Practices Code Status" => [
        "Borrower acknowledgment of fair practices verified.",
        "Fair Practices Code acknowledgment missing, upload required."
      ],
      "Indemnity Letter Status" => [
        "Indemnity letter for communication signed and verified.",
        "Indemnity letter not uploaded, signing required."
      ],
      "Self-Declaration Status" => [
        "Borrower self-declaration form signed and verified.",
        "Self-declaration form not available, upload required."
      ],
      "Report Authorization Status" => [
        "Report authorization signed and verified.",
        "Report authorization not available, upload required."
      ],
      "Disbursement Request Status" => [
        "Disbursement request received and verified.",
        "Disbursement request not submitted, upload required."
      ],
      "Borrower Letter Status" => [
        "Borrower's acknowledgment letter verified.",
        "Acknowledgment letter not available, upload required."
      ],
      "Proprietorship Declaration Status" => [
        "Proprietorship declaration signed and verified.",
        "Proprietorship declaration not available, upload required."
      ],
      "Net Worth Certificate Status" => [
        "Net worth certificate verified and uploaded.",
        "Net worth certificate not available, upload required."
      ],
      "Insurance Policy Status" => [
        "Insurance policy details shared.",
        "Insurance policy details not yet shared."
      ],
      "Consent Documentation Status" => [
        "Customer consent document verified and uploaded.",
        "Customer consent document not available, upload required."
      ],
      "Disbursement Note Status" => [
        "Disbursement note verified and ready for release.",
        "Disbursement note not available, final check required."
      ]
    }

    app_id = Map.get(application, :id) || Map.get(application, "id")

    to_list = fn
      list when is_list(list) -> list
      %{} = rec -> [rec]
      _ -> []
    end

    record_id = fn record ->
      Map.get(record, :id) ||
        Map.get(record, "id") ||
        Map.get(record, :uuid) ||
        Map.get(record, "uuid") ||
        Map.get(record, :temp_id) ||
        Map.get(record, "temp_id")
    end

    attachment_name = fn key, info ->
      Map.get(info, "client_name") ||
        Map.get(info, :client_name) ||
        Map.get(info, "filename") ||
        Map.get(info, :filename) ||
        Map.get(info, "name") ||
        Map.get(info, :name) ||
        to_string(key)
    end

    build_attachment_link = fn entity_path ->
      fn record, key, _info ->
        case record_id.(record) do
          nil -> nil
          id -> "/file/#{entity_path}/attachments/#{to_string(id)}/#{key}"
        end
      end
    end

    readonly_form = fn target_module, inner_id, module_assigns ->
      %{
        action_form: [
          target_module: target_module,
          inner_id: inner_id,
          layout_key: "readonly_attachments",
          layout: [],
          module_assigns: module_assigns
        ],
        on_new: nil,
        on_edit: nil
      }
    end

    attachment_column = fn entity_path ->
      link_fun = build_attachment_link.(entity_path)

      %{
        label: "Documents",
        type: :attachments,
        field: :attachments,
        attachment_name: fn _record, key, info -> attachment_name.(key, info) end,
        attachment_link: link_fun,
        attachment_preview_link: link_fun,
        attachment_download_link: link_fun,
        attachment_copy_link: link_fun
      }
    end

    attachments =
      Map.get(data || %{}, :attachments) ||
        Map.get(data || %{}, "attachments") ||
        %{}

    filter_attachments = fn name_contains ->
      matcher = String.downcase(name_contains)

      cond do
        is_map(attachments) ->
          attachments
          |> Enum.filter(fn {key, info} ->
            attachment_name.(key, info)
            |> String.downcase()
            |> String.contains?(matcher)
          end)
          |> Enum.into(%{})

        is_list(attachments) ->
          Enum.filter(attachments, fn info ->
            attachment_name.("attachment", info)
            |> String.downcase()
            |> String.contains?(matcher)
          end)

        true ->
          %{}
      end
    end

    tla_attachments = filter_attachments.("tla")
    audit_attachments = filter_attachments.("audit")

    nach_kin_attachments =
      cond do
        is_map(attachments) ->
          attachments
          |> Enum.filter(fn {key, info} ->
            name =
              attachment_name.(key, info)
              |> String.downcase()

            String.contains?(name, "nach") || String.contains?(name, "kin")
          end)
          |> Enum.into(%{})

        is_list(attachments) ->
          Enum.filter(attachments, fn info ->
            name =
              attachment_name.("attachment", info)
              |> String.downcase()

            String.contains?(name, "nach") || String.contains?(name, "kin")
          end)

        true ->
          %{}
      end

    sanction_id = Map.get(data || %{}, :id) || Map.get(data || %{}, "id")

    sanction_doc_records = [
      %{id: sanction_id, document_type: "Term Loan Agreement (TLA)", attachments: tla_attachments},
      %{id: sanction_id, document_type: "Audit Trail", attachments: audit_attachments},
      %{id: sanction_id, document_type: "NACH/KIN", attachments: nach_kin_attachments}
    ]

    tla_table =
      [
        "table_form",
        %{
          title: "Sanction Details",
          records: sanction_doc_records,
          row_id: fn rec ->
            (Map.get(rec, :document_type) || Map.get(rec, "document_type") || "sanction-doc")
            |> to_string()
          end,
          columns: [
            %{
              label: "Document Type",
              render: fn rec ->
                Map.get(rec, :document_type) || Map.get(rec, "document_type") || "-"
              end
            },
            attachment_column.("sanction_details")
          ],
          form: readonly_form.(
            DashWeb.SanctionDetailsLive.FormComponent,
            "sanction-details-readonly-" <> to_string(app_id || :new),
            %{application_id: app_id}
          ),
          actions: [],
          show_actions: false,
          show_form: false
        }
      ]

    build_kyc_table = fn title, records, attachment_key, form_config ->
      [
        "table_form",
        %{
          title: title,
          records: records,
          row_id: fn record ->
            Map.get(record, :id) ||
              Map.get(record, "id") ||
              Map.get(record, :uuid) ||
              Map.get(record, "uuid") ||
              Map.get(record, :temp_id) ||
              Map.get(record, "temp_id") ||
              to_string(System.unique_integer([:positive]))
          end,
          columns: [
            %{
              label: "Document Type",
              render: fn record ->
                Map.get(record, :document_type) ||
                  Map.get(record, "document_type") ||
                  "-"
              end
            },
            attachment_column.(attachment_key)
          ],
          form: form_config,
          actions: [],
          show_actions: false,
          show_form: false
        }
      ]
    end

    company_tables =
      application
      |> Map.get(:companies, Map.get(application, "companies") || [])
      |> to_list.()
      |> Enum.map(fn company ->
        company_id = record_id.(company)
        name = Map.get(company, :name) || Map.get(company, "name") || "Company"
        applicant_type = Map.get(company, :applicant_type) || Map.get(company, "applicant_type") || "Applicant"
        title = "#{name} - #{applicant_type}"
        kyc_entries =
          (Map.get(company, :company_kyc_info) ||
             Map.get(company, "company_kyc_info") ||
             [])
          |> to_list.()

        build_kyc_table.(
          title,
          kyc_entries,
          "company_kyc_info",
          readonly_form.(
            DashWeb.Company.KycInfoLive.FormComponent,
            "company-kyc-readonly-" <> to_string(company_id || :new),
            %{application_id: app_id, company_id: company_id, company_name: name}
          )
        )
      end)

    partnership_tables =
      application
      |> Map.get(:partnership_firms, Map.get(application, "partnership_firms") || [])
      |> to_list.()
      |> Enum.map(fn partnership ->
        partnership_id = record_id.(partnership)
        name = Map.get(partnership, :name) || Map.get(partnership, "name") || "Partnership Firm"
        applicant_type = Map.get(partnership, :applicant_type) || Map.get(partnership, "applicant_type") || "Applicant"
        title = "#{name} - #{applicant_type}"
        kyc_entries =
          (Map.get(partnership, :partnership_firm_kyc_info) ||
             Map.get(partnership, "partnership_firm_kyc_info") ||
             [])
          |> to_list.()

        build_kyc_table.(
          title,
          kyc_entries,
          "partnership_firm_kyc_info",
          readonly_form.(
            DashWeb.PartnershipFirm.KycInfoLive.FormComponent,
            "partnership-kyc-readonly-" <> to_string(partnership_id || :new),
            %{application_id: app_id, partnership_firm_id: partnership_id, partnership_firm_name: name}
          )
        )
      end)

    sole_prop_tables =
      application
      |> Map.get(:sole_proprietorships, Map.get(application, "sole_proprietorships") || [])
      |> to_list.()
      |> Enum.map(fn sp ->
        sp_id = record_id.(sp)
        name = Map.get(sp, :name) || Map.get(sp, "name") || "Applicant"
        applicant_type = Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type") || "Applicant"
        title = "#{name} - #{applicant_type}"
        kyc_entries =
          (Map.get(sp, :sole_proprietorship_kyc_info) ||
             Map.get(sp, "sole_proprietorship_kyc_info") ||
             [])
          |> to_list.()

        build_kyc_table.(
          title,
          kyc_entries,
          "sole_proprietorship_kyc_info",
          readonly_form.(
            DashWeb.SoleProprietorship.KycInfoLive.FormComponent,
            "sole-prop-kyc-readonly-" <> to_string(sp_id || :new),
            %{application_id: app_id, sole_proprietorship_id: sp_id, sole_proprietorship_name: name}
          )
        )
      end)

    kyc_tables = company_tables ++ partnership_tables ++ sole_prop_tables

    checklist_content = [tla_table] ++ kyc_tables

    section =
      [
        "multi",
        [
          ["text", "View-only: validate the details captured in previous stages.", [class: "text-base text-red-900 font-semibold pb-2"]],
          ["text", "Raise any discrepancies via Query; edits are not allowed in this view.", [class: "text-base text-red-900 pb-2"]],
          [
            "live_component",
            %{
              module: DashWeb.SanctionDetailsLive.ShowEmbedded,
              id: "sanction-details-readonly-#{application.id || Map.get(application, "id") || :new}",
              data: data,
              user_layout: user_layout,
              udf: udf,
              application_permissions: []
            }
          ]
        ] ++ checklist_content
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

sanction_capture_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    sanction_details_required_fields = [:loan_amount, :loan_type, :tenure_type, :rate_of_interest, :tenure]

    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

    sanction_capture_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        sanction_details_required_fields,
        message: "This field is required!"
      )
    end

    records =
      case sanction_details do
        nil -> []
        list when is_list(list) -> list
        %{} = rec ->
          id = Map.get(rec, :id) || Map.get(rec, "id")
          udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}

          if id || map_size(udfd) > 0 do
            [rec]
          else
            []
          end

        _ ->
          []
      end


    sanction_capture_udf_defs = []

    format_value = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    [
      [
        "sanction-details-capture",
        ["text", "Sanction Details"],
        [
          "multi",
          [
            ["text", "All fields marked in red with asterisk symbols are mandatory", [class: "text-base text-red-600 font-semibold pb-2"]],
        [
          "table_form",
          %{
            title: "Sanction Details",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
              |> to_string()
            end,
            # Show a concise validation table (original fields only)
            columns: [
              %{label: "Sanctioned Limit", render: fn rec -> format_value.(Map.get(rec, :loan_amount) || Map.get(rec, "loan_amount")) end},
              %{label: "Loan Type", render: fn rec -> format_value.(Map.get(rec, :loan_type) || Map.get(rec, "loan_type")) end},
              %{label: "Loan Tenure Type", render: fn rec -> format_value.(Map.get(rec, :tenure_type) || Map.get(rec, "tenure_type")) end},
              %{label: "Rate of Interest", render: fn rec -> format_value.(Map.get(rec, :rate_of_interest) || Map.get(rec, "rate_of_interest")) end},
              AttachmentHelpers.column("sanction_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.SanctionDetailsLive.FormComponent,
                inner_id: "sanction-details-" <> to_string(application.id || Map.get(application, "id") || :new),
                layout_key: "sanction_details",
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                      udv: sanction_capture_udv,
                      udf: sanction_capture_udf_defs
                }
              ],
              on_new: fn _ctx ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application.id || Map.get(application, "id"),
                        udv: sanction_capture_udv,
                        udf: sanction_capture_udf_defs
                  }
                }
              end,
              on_edit: fn rec, _ctx ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application.id || Map.get(application, "id"),
                    sanction_details: rec,
                        udv: sanction_capture_udv,
                        udf: sanction_capture_udf_defs
                  }
                }
              end
            }
          }
            ]
          ]
        ]
      ]
    ]
  end
end


sanction_checklist_form_docgen_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias Dash.Applications.SanctionDetails
    alias DashWeb.SanctionDetailsLive.Utils
    alias DashWeb.Utils.Layout, as: LayoutUtils

    app_id =
      application.id ||
        Map.get(application, "id") ||
        Map.get(application, :application_id) ||
        Map.get(application, "application_id")

    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details") ||
        %{}

    sa_udf = Map.get(sanction_details, :udfd) || Map.get(sanction_details, "udfd") || %{}

    status_fields = [
      {"TLA Status", "TLA Status"}
    ]

    status_options = %{
      "TLA Status" => [
        "Term Loan Agreement signed and verified.",
        "TLA not available, signing and upload required."
      ]
    }

    sanction_checklist_udf_defs = [
      %{"name" => "TLA Status", "type" => "options", "prompt" => "Select the Product", "options" => ["Term Loan Agreement signed and verified.", "TLA not available, signing and upload required."]}
    ]

    checklist_udf_map =
      Enum.map(sanction_checklist_udf_defs, fn %{"name" => name} = defn ->
        type =
          case Map.get(defn, "type") do
            "options" -> ["options", Map.get(defn, "options", [])]
            nil -> "text"
            other -> other
          end

        [name, name, type]
      end)

    checklist_defs = [
      {"Term Loan Agreement (TLA)", "TLA Status"}
    ]

    available_badge = fn ok? -> if ok?, do: ["badge-info", "Available"], else: ["badge-error", "Not Available"] end

    summary_rows =
      Enum.map(checklist_defs, fn {doc_label, status_key} ->
        expected =
          case Map.get(status_options, status_key, []) do
            [first | _] -> first
            _ -> nil
          end

        ok? = Map.get(sa_udf, status_key) == expected

        [
          ["text", doc_label],
          available_badge.(ok?)
        ]
      end)

    summary_header = [["text", "Document Type"], ["text", "Available/Not Available(NA)"]]

    summary_table =
      [
        "table",
        ["Sanction Details", [summary_header | summary_rows]],
        [class: "rounded-lg border border-gray-200 bg-white"]
      ]

    checklist_layout =
      DashWeb.SanctionDetailsLive.Utils.default_layout()
      |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)
      |> Enum.map(fn
        ["udfd" = f, l, ["map", _t]] ->
          [f, l, ["map", checklist_udf_map]]

        x ->
          x
      end)
      |> LayoutUtils.attachments_at_bottom()

    records =
      case sanction_details do
        %SanctionDetails{} = rec ->
          udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
          id = Map.get(rec, :id) || Map.get(rec, "id")

          attachments = Map.get(rec, :attachments) || Map.get(rec, "attachments") || %{}

          if id || map_size(udfd) > 0 do
            [
              %SanctionDetails{
                rec
                | udfd: udfd,
                  id: id,
                  attachments: attachments,
                  application_id: Map.get(rec, :application_id) || Map.get(rec, "application_id") || app_id
              }
            ]
          else
            []
          end

        %{} = rec ->
          udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
          id = Map.get(rec, :id) || Map.get(rec, "id")
          attachments = Map.get(rec, :attachments) || Map.get(rec, "attachments") || %{}

          if id || map_size(udfd) > 0 do
            [%SanctionDetails{udfd: udfd, id: id, attachments: attachments, application_id: app_id}]
          else
            []
          end

        _ ->
          []
      end

    [
      [
        "sanction-checklist-summary",
        ["text", "Sanction Document Checklist Summary"],
        [
          "multi",
          [
            [
              "table_form",
              %{
                title: "Sanction Document Checklist Summary",
                records: records,
                row_id: fn _rec -> "sanction-checklist-summary" end,
                columns:
                  Enum.map(status_fields, fn {udf_key, label} ->
                    %{
                      label: label,
                      render: fn rec ->
                        udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                        Map.get(udfd, udf_key) || Map.get(udfd, String.to_atom(udf_key), "-") || "-"
                      end
                    }
                  end) ++ [AttachmentHelpers.column("sanction_details")],
                form: %{
                  action_form: [
                    target_module: DashWeb.SanctionDetailsLive.FormComponent,
                    inner_id: "sanction-checklist-" <> to_string(application.id || Map.get(application, "id") || :new),
                    layout_key: "sanction_checklist_layout",
                    layout: checklist_layout,
                    module_assigns: %{
                      application_id: app_id,
                      udf: sanction_checklist_udf_defs
                    }
                  ],
                  on_new: fn _ctx ->
                    %{
                      action: :new,
                      module_assigns: %{
                        application_id: app_id,
                        udf: sanction_checklist_udf_defs
                      }
                    }
                  end,
                  on_edit: fn rec, _ctx ->
                    rec_id = Map.get(rec, :id) || Map.get(rec, "id")

                    %{
                      action: if(rec_id, do: :edit, else: :new),
                      module_assigns:
                        if rec_id do
                          %{
                            application_id: app_id,
                            sanction_details: rec,
                            udf: sanction_checklist_udf_defs
                          }
                        else
                          %{
                            application_id: app_id,
                            udf: sanction_checklist_udf_defs
                          }
                        end
                    }
                  end
                }
              }
            ],
            summary_table
          ]
        ]
      ]
    ]
  end
end

sanction_capture_encoded = sanction_capture_ast |> Macro.to_string() |> Base.encode64()

sanction_details_udf = %{
  "sanction_details" => []
}

sanction_arn_update_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.SanctionDetailsLive.Utils
    alias DashWeb.Utils.Layout, as: LayoutUtils

    required_udf_fields = ["ARN*", "Credit Approved Date*"]

    sanction_details =
      Map.get(application, :sanction_details) ||
        Map.get(application, "sanction_details")

    arn_update_udv = fn changeset ->
      udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

      Enum.reduce(required_udf_fields, changeset, fn field_name, acc ->
        case Map.fetch(udfd, field_name) do
          {:ok, value} when value in [nil, "", []] ->
            Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
          :error ->
            Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")
          _ ->
            acc
        end
      end)
    end

    records =
      case sanction_details do
        nil -> []
        list when is_list(list) -> list
        %{} = rec ->
          id = Map.get(rec, :id) || Map.get(rec, "id")
          udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}

          if id || map_size(udfd) > 0 do
            [rec]
          else
            []
          end

        _ ->
          []
      end

    arn_update_udf_defs =
      unquote(Macro.escape(sanction_details_udf))
      |> Map.get("sanction_details", [])

    arn_update_udf_map =
      Enum.map(arn_update_udf_defs, fn %{"name" => name} = defn ->
        type =
          case Map.get(defn, "type") do
            "options" -> ["options", Map.get(defn, "options", [])]
            nil -> "text"
            other -> other
          end

        [name, name, type]
      end)

    arn_update_layout =
      DashWeb.SanctionDetailsLive.Utils.default_layout()
      |> Enum.filter(fn [field | _] -> field in ["udfd"] end)
      |> Enum.map(fn
        ["udfd" = f, l, ["map", _t]] ->
          [f, l, ["map", arn_update_udf_map]]

        x ->
          x
      end)

    format_value = fn value ->
      case value do
        nil -> "-"
        "" -> "-"
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        other when is_binary(other) -> String.trim(other)
        other -> to_string(other)
      end
    end

    table_form =
      [
        "table_form",
        %{
          title: "ARN Update",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "ARN",
              render: fn rec ->
                udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                format_value.(Map.get(udfd, "ARN*"))
              end
            },
            %{
              label: "Credit Approved Date",
              render: fn rec ->
                udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                format_value.(Map.get(udfd, "Credit Approved Date*"))
              end
            }
          ],
          form: %{
            action_form: [
              target_module: DashWeb.SanctionDetailsLive.FormComponent,
              inner_id: "sanction-arn-update-" <> to_string(application.id || Map.get(application, "id") || :new),
              layout_key: "sanction_arn_update_layout",
              layout: arn_update_layout,
              module_assigns: %{
                application_id: application.id || Map.get(application, "id"),
                udv: arn_update_udv,
                udf: arn_update_udf_defs
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  udv: arn_update_udv,
                  udf: arn_update_udf_defs
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id || Map.get(application, "id"),
                  sanction_details: rec,
                  udv: arn_update_udv,
                  udf: arn_update_udf_defs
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
          ["text", "Update ARN and credit approval date.", [class: "text-xs text-gray-500 pb-2"]],
          table_form
        ]
      ]

    [
      [
        "sanction-arn-update",
        ["text", "ARN Update"],
        section
      ]
    ]
  end
end

sanction_arn_update_encoded = sanction_arn_update_ast |> Macro.to_string() |> Base.encode64()

sanction_checklist_form_docgen_encoded = sanction_checklist_form_docgen_ast |> Macro.to_string() |> Base.encode64()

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
        is_float(value) -> :erlang.float_to_binary(value * 1.0, [decimals: 2]) <> "%"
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
              label: "Sanctioned Limit",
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
          ["text", "All fields marked in red with asterisk symbols are mandatory", [class: "text-base text-red-600 font-semibold pb-2"]],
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
        float when is_float(float) -> :erlang.float_to_binary(float * 1.0, decimals: 2)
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


##############################Empty ASTs for API calls##############################
api_banking_analysis_ast = quote do
  fn _application, _user ->
    section = [
      "multi",
      [
        ["text", "Banking analysis API can be configured as per requirement and lender API credentials.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
      ]
    ]

    [
      [
        "api-banking-analysis",
        ["text", "Banking Analysis"],
        section
      ]
    ]
  end
end

api_banking_analysis_encoded = api_banking_analysis_ast |> Macro.to_string() |> Base.encode64()

commercial_bureau_pull_ast = quote do
  fn _application, _user ->
    section = [
      "multi",
      [
        ["text", "Commercial bureau pull API can be configured as per requirement and lender API credentials.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
      ]
    ]

    [
      [
        "commercial-bureau-pull",
        ["text", "Commercial Bureau Pull"],
        section
      ]
    ]
  end
end

commercial_bureau_pull_encoded = commercial_bureau_pull_ast |> Macro.to_string() |> Base.encode64()

esign_ast = quote do
  fn _application, _user ->
    section = [
      "multi",
      [
        ["text", "Esign API can be configured as per requirement and lender API credentials.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
      ]
    ]

    [[
      "esign-config",
      ["text", "Esign"],
      section
    ]]
  end
end
esign_encoded = esign_ast |> Macro.to_string() |> Base.encode64()

escrow_setup_ast = quote do
  fn _application, _user ->
    section = [
      "multi",
      [
        ["text", "Escrow setup API can be configured as per requirement and lender API credentials.", [class: "mb-3 rounded-md border border-amber-300 bg-amber-50 p-3 text-sm font-semibold text-amber-900"]],
      ]
    ]

    [[
      "escrow-setup-config",
      ["text", "Escrow Setup"],
      section
    ]]
  end
end

escrow_setup_encoded = escrow_setup_ast |> Macro.to_string() |> Base.encode64()
##########################################################################################################################

########################################### APPLICATION EXPORT ASTs ###########################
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
##########################################################################################################################

manage_invoices_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias Dash.Repo

    # :invoices is truthy when NotLoaded, so `|| []` is not enough — TableFormComponent calls Enum.map on records.
    invoices =
      case Map.get(application, :invoices) || Map.get(application, "invoices") do
        %Ecto.Association.NotLoaded{} -> []
        nil -> []
        list when is_list(list) and list != [] ->
          # Repayments are often not preloaded on this task; load them so limit math matches saved repayments.
          try do
            Repo.preload(list, :repayments)
          rescue
            _ -> list
          end

        list when is_list(list) ->
          list

        _ ->
          []
      end

    sanction_details_raw =
      case Map.get(application, :sanction_details) || Map.get(application, "sanction_details") do
        %Ecto.Association.NotLoaded{} -> nil
        nil -> nil
        other -> other
      end

    sanction_record =
      case sanction_details_raw do
        nil -> nil
        list when is_list(list) -> List.first(list)
        other -> other
      end

    loan_amount =
      Map.get(sanction_record || %{}, :loan_amount) || Map.get(sanction_record || %{}, "loan_amount")

    invoice_amount_minor = fn inv ->
      amt = Map.get(inv, :invoice_amount_taxable) || Map.get(inv, "invoice_amount_taxable")

      case amt do
        %Money{amount: a} -> a
        %{amount: a} when is_integer(a) -> a
        %{"amount" => a} when is_integer(a) -> a
        _ -> 0
      end
    end

    repayments_for_invoice = fn inv ->
      case Map.get(inv, :repayments) || Map.get(inv, "repayments") do
        %Ecto.Association.NotLoaded{} -> []
        nil -> []
        list when is_list(list) -> list
        _ -> []
      end
    end

    repayment_amount_minor = fn rep ->
      amt =
        Map.get(rep, :repayment_amount) ||
          Map.get(rep, "repayment_amount") ||
          Map.get(rep, :amount) ||
          Map.get(rep, "amount")

      case amt do
        %Money{amount: a} -> a
        %{amount: a} when is_integer(a) -> a
        %{"amount" => a} when is_integer(a) -> a
        %Decimal{} = d ->
          d |> Decimal.round(0) |> Decimal.to_integer()

        n when is_integer(n) ->
          n

        n when is_float(n) ->
          trunc(n)

        s when is_binary(s) ->
          case Decimal.parse(String.trim(s)) do
            {dec, _} -> dec |> Decimal.round(0) |> Decimal.to_integer()
            :error -> 0
          end

        _ ->
          0
      end
    end

    # Only rows that are not clearly draft/pending settlement (stale rows still inflate totals).
    repayment_counts_for_limit? = fn rep ->
      status =
        Map.get(rep, :settlement_status) ||
          Map.get(rep, "settlement_status") ||
          Map.get(rep, :repayment_status) ||
          Map.get(rep, "repayment_status")

      case status do
        nil ->
          true

        "" ->
          true

        s when is_binary(s) ->
          st = s |> String.trim() |> String.downcase()

          st not in [
            "pending",
            "draft",
            "cancelled",
            "rejected",
            "disputed",
            "not settled",
            "unsettled",
            "select"
          ]

        _ ->
          true
      end
    end

    repayments_on_invoice_minor = fn inv ->
      repayments_for_invoice.(inv)
      |> Enum.filter(repayment_counts_for_limit?)
      |> Enum.reduce(0, fn rep, acc -> acc + repayment_amount_minor.(rep) end)
    end

    total_repayments_minor =
      Enum.reduce(invoices, 0, fn inv, acc -> acc + repayments_on_invoice_minor.(inv) end)

    sanction_minor =
      case loan_amount do
        %Money{amount: a} -> a
        %{amount: a} when is_integer(a) -> a
        %{"amount" => a} when is_integer(a) -> a
        _ -> nil
      end

    ref_currency =
      case loan_amount do
        %Money{currency: c} -> c
        _ -> :INR
      end

    invoice_label_short = fn inv ->
      Map.get(inv, :invoice_number) ||
        Map.get(inv, "invoice_number") ||
        Map.get(inv, :id) ||
        Map.get(inv, "id") ||
        "—"
    end

    repayment_detail_table_rows =
      invoices
      |> Enum.map(fn inv ->
        label = invoice_label_short.(inv)

        rows =
          repayments_for_invoice.(inv)
          |> Enum.filter(repayment_counts_for_limit?)

        sub =
          Enum.reduce(rows, 0, fn rep, acc -> acc + repayment_amount_minor.(rep) end)

        {label, sub}
      end)
      |> Enum.filter(fn {_label, sub} -> sub > 0 end)
      |> Enum.map(fn {label, sub} ->
        [
          ["text", to_string(label)],
          ["text", Money.new(sub, ref_currency) |> Money.to_string()]
        ]
      end)

    total_invoiced_minor = Enum.reduce(invoices, 0, fn inv, acc -> acc + invoice_amount_minor.(inv) end)

    # Facility utilization net of repayments (cannot be negative for limit headroom).
    utilization_minor = max(0, total_invoiced_minor - total_repayments_minor)

    format_minor_display = fn minor ->
      if minor == nil do
        "—"
      else
        Money.new(minor, ref_currency) |> Money.to_string()
      end
    end

    # Composite key: invoice_number + invoice_date + buyer_gstin + supplier_gstin (case/whitespace-insensitive for text).
    normalize_invoice_date_for_dedupe = fn
      %Date{} = d -> d
      %NaiveDateTime{} = nd -> NaiveDateTime.to_date(nd)
      %DateTime{} = dt -> DateTime.to_date(dt)
      s when is_binary(s) ->
        case String.trim(s) do
          "" ->
            nil

          trimmed ->
            case Date.from_iso8601(trimmed) do
              {:ok, d} -> d
              _ ->
                case NaiveDateTime.from_iso8601(trimmed <> "T00:00:00.000000") do
                  {:ok, ndt} -> NaiveDateTime.to_date(ndt)
                  _ -> nil
                end
            end
        end

      _ ->
        nil
    end

    normalize_dedupe_str = fn v ->
      case v do
        nil -> ""
        s when is_binary(s) -> s |> String.trim() |> String.downcase()
        other -> other |> to_string() |> String.trim() |> String.downcase()
      end
    end

    invoice_dedupe_fingerprint = fn inv ->
      num = Map.get(inv, :invoice_number) || Map.get(inv, "invoice_number")
      d = Map.get(inv, :invoice_date) || Map.get(inv, "invoice_date")
      bg = Map.get(inv, :buyer_gstin) || Map.get(inv, "buyer_gstin")
      sg = Map.get(inv, :supplier_gstin) || Map.get(inv, "supplier_gstin")

      {
        normalize_dedupe_str.(num),
        normalize_invoice_date_for_dedupe.(d),
        normalize_dedupe_str.(bg),
        normalize_dedupe_str.(sg)
      }
    end

    invoices_udv = fn changeset ->
      num = Ecto.Changeset.get_field(changeset, :invoice_number)
      d = Ecto.Changeset.get_field(changeset, :invoice_date)
      bg = Ecto.Changeset.get_field(changeset, :buyer_gstin)
      sg = Ecto.Changeset.get_field(changeset, :supplier_gstin)
      current_id = Ecto.Changeset.get_field(changeset, :id)

      key = {
        normalize_dedupe_str.(num),
        normalize_invoice_date_for_dedupe.(d),
        normalize_dedupe_str.(bg),
        normalize_dedupe_str.(sg)
      }

      {n, di, b, s} = key

      all_present? = n != "" and di != nil and b != "" and s != ""

      if !all_present? do
        changeset
      else
        duplicate? =
          Enum.any?(invoices, fn other ->
            oid = Map.get(other, :id) || Map.get(other, "id")

            same_record? =
              case {current_id, oid} do
                {nil, _} -> false
                {_, nil} -> false
                {a, b} -> to_string(a) == to_string(b)
              end

            if same_record? do
              false
            else
              invoice_dedupe_fingerprint.(other) == key
            end
          end)

        if duplicate? do
          dup_detail =
            "Warning: Duplicate invoice — another row already uses this invoice number, invoice date, buyer GSTIN, and supplier GSTIN together. Change at least one of these before saving."

          dup_short =
            "Warning: Same combination as another invoice"

          # Real fields so LiveView shows inline errors (many UIs omit :base).
          changeset
          |> Ecto.Changeset.add_error(:invoice_number, dup_detail)
          |> Ecto.Changeset.add_error(:invoice_date, dup_short)
          |> Ecto.Changeset.add_error(:buyer_gstin, dup_short)
          |> Ecto.Changeset.add_error(:supplier_gstin, dup_short)
        else
          changeset
        end
      end
    end

    limit_module_assigns = fn current_invoice ->
      current_m =
        if current_invoice do
          invoice_amount_minor.(current_invoice)
        else
          0
        end

      current_repaid_m =
        if current_invoice do
          repayments_on_invoice_minor.(current_invoice)
        else
          0
        end

      invoiced_excl_current = total_invoiced_minor - current_m
      repayments_excl_current = total_repayments_minor - current_repaid_m

      net_excl_current_minor = invoiced_excl_current - repayments_excl_current
      utilization_excl_current_minor = max(0, net_excl_current_minor)

      available_m =
        if sanction_minor != nil do
          max(0, sanction_minor - utilization_excl_current_minor)
        else
          nil
        end

      %{
        application_id: application.id,
        sanction_limit_display: format_minor_display.(sanction_minor),
        total_invoiced_display: Money.new(total_invoiced_minor, ref_currency) |> Money.to_string(),
        total_repayments_display: Money.new(total_repayments_minor, ref_currency) |> Money.to_string(),
        net_outstanding_display:
          Money.new(utilization_minor, ref_currency) |> Money.to_string(),
        available_limit_display: format_minor_display.(available_m),
        invoiced_excl_current_display: Money.new(invoiced_excl_current, ref_currency) |> Money.to_string(),
        udv: invoices_udv
      }
    end

    available_for_new_minor =
      if sanction_minor != nil do
        max(0, sanction_minor - utilization_minor)
      else
        nil
      end

    # Table layout (same AST shape as KYC "Document Validation Checklist" in this file).
    limit_summary_table = [
      "table",
      [
        "Facility & limit summary",
        [
          [
            ["text", "Metric"],
            ["text", "Value"]
          ],
          [
            ["text", "Sanctioned limit"],
            ["text", format_minor_display.(sanction_minor)]
          ],
          [
            ["text", "Total invoiced (taxable)"],
            ["text", Money.new(total_invoiced_minor, ref_currency) |> Money.to_string()]
          ],
          [
            ["text", "Repayments (posted)"],
            ["text", Money.new(total_repayments_minor, ref_currency) |> Money.to_string()]
          ],
          [
            ["text", "Net outstanding (invoiced − repayments)"],
            ["text", Money.new(utilization_minor, ref_currency) |> Money.to_string()]
          ],
          [
            ["text", "Available for invoicing"],
            ["text", format_minor_display.(available_for_new_minor)]
          ]
        ]
      ],
      [class: "rounded-lg border border-gray-200 bg-white w-full mt-4"]
    ]

    repayments_by_invoice_table =
      if repayment_detail_table_rows == [] do
        []
      else
        [
          [
            "table",
            [
              "Repayments by invoice (excl. pending / draft settlement)",
              [
                [
                  ["text", "Invoice"],
                  ["text", "Repayments total"]
                ] | repayment_detail_table_rows
              ]
            ],
            [class: "rounded-lg border border-amber-200 bg-amber-50/80 w-full mt-3"]
          ]
        ]
      end

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "—"
        other -> to_string(other)
      end
    end

    table_form = [
      "table_form",
      %{
        title: "Invoices",
        records: invoices,
        row_id: fn record ->
          (Map.get(record, :id) || Map.get(record, "id") || to_string(System.unique_integer([:positive])))
          |> to_string()
        end,
        columns: [
          %{
            label: "Invoice No.",
            render: fn record ->
              Map.get(record, :invoice_number) ||
                Map.get(record, "invoice_number") ||
                "—"
            end
          },
          %{
            label: "Buyer",
            render: fn record ->
              Map.get(record, :buyer_name) ||
                Map.get(record, "buyer_name") ||
                "—"
            end
          },
          %{
            label: "Supplier",
            render: fn record ->
              Map.get(record, :supplier_name) ||
                Map.get(record, "supplier_name") ||
                "—"
            end
          },
          %{
            label: "Amount",
            render: fn record ->
              format_money.(
                Map.get(record, :invoice_amount_taxable) ||
                  Map.get(record, "invoice_amount_taxable")
              )
            end
          },
          AttachmentHelpers.column("invoices")
        ],
        form: %{
          action_form: [
            target_module: DashWeb.InvoiceLive.FormComponent,
            inner_id: "invoice-form-" <> to_string(application.id || :new),
            layout_key: "invoices",
            module_assigns: limit_module_assigns.(nil)
          ],
          on_new: fn _ctx ->
            %{
              action: :new,
              module_assigns: limit_module_assigns.(nil)
            }
          end,
          on_edit: fn record, _ctx ->
            %{
              action: :edit,
              module_assigns:
                Map.merge(limit_module_assigns.(record), %{
                  invoice: record
                })
            }
          end
        }
      }
    ]

    [[
      "manage-invoices",
      ["text", "Manage Invoices"],
      [
        "multi",
        [
          ["text", "Create invoices and keep invoice details up to date.", [class: "text-xs text-gray-500 pb-2"]],
          limit_summary_table
        ] ++
          repayments_by_invoice_table ++
          [
            [
              "text",
              "Warning: Saving is blocked if another invoice in this application already has the same invoice number, invoice date, buyer GSTIN, and supplier GSTIN.",
              [
                class:
                  "text-sm text-amber-900 bg-amber-50 border border-amber-200 rounded-lg px-3 py-2 mb-2 block"
              ]
            ],
            table_form
          ]
      ]
    ]]
  end
end

manage_invoices_encoded = manage_invoices_ast |> Macro.to_string() |> Base.encode64()

application_stage_export_ast = quote do
  fn application, user ->
    [
      [
        "export_application",
        ["text", "Export Application (EPL)"],
        [
          "multi",
          [
            [
              "text",
              "Export all application documents and data: Sole Proprietorships, Companies, Partnership Firms (KYC/KYB, Business Info, Credit, Banking, Verification, Financials, Property Info).",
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
                                  {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Companies_export_template.xlsx\")]"},
                                  "template"
                                ],
                                [
                                  [
                                    "pipe",
                                    [
                                      ["export_template", {:jq, ".template"}],
                                      ["convert_to_pdf", {:jq, ".output"}],
                                      ["rename", {:jq, ".output"}, "Companies_export_template.pdf"]
                                    ]
                                  ]
                                ]
                              ]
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
                export_documents_config: Dash.Automation.Helpers.DocumentExportHelper.export_documents_config(application, user, [])
              }
            ]
          ]
        ]
      ]
    ]
  end
end
full_application_export_encoded = full_application_export_ast |> Macro.to_string() |> Base.encode64()


stages = [
  ["Application Creation", []],

  ["Credit Review and Approval", [
    [0, "borrower_profile_review**", "Borrower profile review", "Review exporter/MSME background, business model, vintage, promoter profile, sector, and export track record.", "data_capture", ["maker:role:tm_maker"], [["Collect entity details", create_entities_action_encoded], ["Business Details", unified_business_info_action_encoded]], [], "1d"],
    [1, "kyc_kyb_verification**", "KYC/KYB verification and Comercial Bureau Pull", "Validate entity documents, registration details, ownership, PAN/GST, bank details, and regulatory compliance and pull commercial bureau data.", "validation", ["maker:role:tm_maker"], [["KYC / KYB", unified_kyc_info_action_encoded], ["Commercial Bureau Pull", commercial_bureau_pull_encoded]], [], "1d"],
    [2, "transaction_data_assessment**", "Transaction data assessment and Bank Statement Analysis", "Review trade/transaction data shared from HSBC side to understand order flow, counterparties, payment behaviour, and export cycle.", "assessment", ["maker:role:tm_maker"], [["Loan Requirement", loan_requirements_encoded], ["Credit Information", unified_credit_info_action_encoded], ["Banking Details", unified_bank_account_action_encoded], ["Banking Analysis", api_banking_analysis_encoded]], [], "1d"],
    [3, "credit_approval_decision**", "Credit approval decision", "Capture sanction / reject / conditional approval outcome with remarks and next actions.", "documentation", ["maker:role:tm_maker"], [["Sanction Details", sanction_capture_encoded], ["Credit Note / Overview", application_overview_encoded]], [], "1d"],
    [4, "Application Export", "Application Export", "Export the application with all documents.", "documentation", ["maker:role:tm_maker"], [["Application Export", application_stage_export_encoded]], [], "1d"],
    ]],

  # ["Insurance Coverage", [
  #   [0, "insurance_applicability_check**", "Insurance applicability check", "Determine whether the transaction / borrower / export flow is eligible or suitable for insurance cover.", "assessment", ["maker:role:tm_maker"], [["Insurance / Cover", insurance_encoded]], [], "1d"],
  #   [1, "policy_data_collation**", "Policy data collation", "Collect all required borrower, buyer, shipment, invoice, and financing details for insurance processing.", "data_capture", ["maker:role:tm_maker"], [["Insurance / Cover", insurance_encoded], ["Document Checklist", document_checklist_summary_encoded], ["Transaction / Invoice", disbursal_details_encoded]], [], "1d"],
  #   [2, "coverage_terms_review**", "Coverage terms review", "Review insured amount, exclusions, tenure, claim conditions, premium, and operational obligations.", "validation", ["maker:role:tm_maker"], [["Insurance / Cover", insurance_encoded], ["Sanction Details", sanction_capture_encoded]], [], "1d"],
  #   [3, "policy_issuance_tracking**", "Policy issuance tracking", "Track policy issuance / confirmation and ensure the case is not moved ahead without the required insurance evidence.", "verification", ["maker:role:tm_maker"], [["Insurance / Cover", insurance_encoded], ["Document Checklist", document_checklist_summary_encoded]], [], "1d"],
  # ]],

  ["Document Generation", [
    [0, "loan_agreement_execution**", "Loan Agreement Execution", "Generate loan agreement based on the sanction terms and loan requirement & trigger esign.", "documentation", ["maker:role:tm_maker"], [["Sanction Details", sanction_capture_encoded], ["Esign", esign_encoded]], [], "1d"],
    [1, "escrow_setup**", "Escrow setup", "Setup escrow account based on the sanction terms and loan requirement.", "documentation", ["maker:role:tm_maker"], [["Escrow Setup", escrow_setup_encoded], ["Sanction Details", sanction_capture_encoded]], [], "1d"],
    [2, "limit_request_creation_and_exposure_computation**", "Limit request creation and Exposure computation", "Create the borrower / transaction limit request with requested amount, tenor, purpose, and supporting rationale and calculate proposed exposure at borrower, group, buyer, and program level.", "data_capture", ["maker:role:tm_maker"], [["Loan Requirement", loan_requirements_encoded], ["Application Overview", application_overview_encoded], ["Credit Information", unified_credit_info_action_encoded], ["Existing Loans", unified_existing_loans_action_encoded], ["Financials", unified_financial_info_action_encoded]], [], "1d"],
  ]],

  ["Limit Approval", [
    [0, "final_approver_decision**", "Final approver decision", "Obtain final sign-off from the authorized lender / credit authority for the requested limit.", "documentation", ["maker:role:tm_maker"], [["Sanction Details", sanction_capture_encoded]], [], "1d"],
    [1, "limit_activation**", "Limit activation", "Mark the limit live only after all linked prerequisites such as agreements, insurance, and account setup are completed.", "validation", ["maker:role:tm_maker"], [["Sanction Details", sanction_details_encoded], ["Banking Details", unified_bank_account_action_encoded], ["Document Checklist", document_checklist_summary_encoded]], [], "1d"],
  ]],

  ["Invoice Processing", [
    [0, "invoice_processing**", "Invoice Processing and validation", "Raise invoices and correct any discrepancies in the invoice details. Anchor / Checker will confirm the invoice details and the maker will raise the invoice.", "data_capture", ["maker:role:tm_maker"], [["Manage Invoices", manage_invoices_encoded]], [], "1d", %{task_origin: :udc, disable_user_actions: true}],
    [45, "invoice_financing**", "Invoice Financing and Disbursement", "Financier processes disbursement against anchor-confirmed invoices. Capture disbursal details for each financed invoice.", "assessment", ["maker:role:tm_maker"], [["Disbursal details", disbursal_details_encoded],["Application Export", full_application_export_encoded]], [], "1d"],
  ]],
]

# Set uds to empty map for compatibility
uds = %{}
udf = %{}
#UDF creations

application_udf = %{
  "application" => [
    %{"name" => "Borrower Entity Name", "type" => "text"},
  ]
}
companies_udf = %{
  "companies" => [
    %{"name" => "IE Code", "type" => "text"},
  ]
}
sole_proprietorship_other_income_and_expenses = %{
  "sole_proprietorship_other_income_and_expenses" => [
    %{"name" => "Annual Turnover", "type" => "text"},
    %{"name" => "Month 1 Revenue*", "type" => "text"},
    %{"name" => "Month 2 Revenue*", "type" => "text"},
    %{"name" => "Month 3 Revenue*", "type" => "text"},
    %{"name" => "Business Name", "type" => "text"},
  ]
}

sole_proprietorship_personal_expenses_udf = %{
  "sole_proprietorship_personal_expenses" => [
    %{"name" => "Life Insurance*", "type" => "text"},
    %{"name" => "Health Insurance*", "type" => "text"},
    %{"name" => "Vehicle Insurance*", "type" => "text"},
    %{"name" => "Chit fund*", "type" => "text"},
    %{"name" => "Electricity*", "type" => "text"},
    %{"name" => "Groceries*", "type" => "text"},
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
    %{"name" => "Credit Manager Name*", "type" => "text"},
    %{"name" => "Credit Manager Mobile No*", "type" => "text"},
    %{"name" => "Branch Manager Name*", "type" => "text"},
    %{"name" => "Branch Manager Mobile No*", "type" => "text"},
  ]
}

sole_proprietorship_kyc_info_udf = %{
  "sole_proprietorship_kyc_info" => [
    %{"name" => "Self Attested*", "type" => "options", "prompt" => "Select Status", "options" => ["Yes", "No"]},
  ]
}


 sole_proprietorship_existing_loans = %{
  "sole_proprietorship_existing_loans" => [
    %{"name" => "Balance Tenure", "type" => "text"},
  ]
 }




sole_proprietorship_business_info = %{
  "sole_proprietorship_business_info" => [
    %{"name" => "Number of Customers", "type" => "text"},
    %{"name" => "Number of Suppliers", "type" => "text"},
    %{"name" => "Business/Income Info", "type" => "text"},
    %{"name" => "Locality Type*", "type" => "options", "prompt" => "Select the Locality Type", "options" => ["Urban - commercial"," Urban - industrial", "Semi-Urban - commercial", "Semi-Urban - industrial", "Rural - commercial", "Rural - industrial", "Rural - non-residencial/farm"]},
    %{"name" => "Type of Structure*", "type" => "options", "prompt" => "Select the Structure Type", "options" => ["Office in complex / Apartment", "Shop in complex / Apartment", "Industrial shed", "Fully built Ware-house", "Shop - RCC walls and ceilings", "Shop - RCC walls, Tin shed ceilings", "Shop - RCC walls, Roof tile ceilings", "Shop - tin shed walls & ceilings", "Shop - Wodden structure", "Shop - Kachha structure", "Temporary set up", "Road side vendor", "No set up"]},
    %{"name" => "Income Comments", "type" => "text"},
    # %{"name" => "Biz vintage proof", "type" => "options", "prompt" => "Select the Proof", "options" => ["Udhyam (not recent)",	"Udhyog Aadhar",	"GST registration certificate",	"VAT or Service Tax registration certificate",	"ITR mentioning business name",	"Bank a/c statement with business transactions",	"Shops and establishment certificate",	"FASSAI",	"State or Central govt issued license / certificate",	"Business proof from Association",	"Registered lease deed",	"Property tax receipts",	"Telephone bill",	"Other Utility bills ",	"RC copy of any commercial vehicle",	"Agriculture Land Proof",	"Milk passbook",	"Ownership proof of any farm equipment(s)",	"Notarized lease deed/leave and license along with utility bill in the name of landlord",	"Any other business proof as per the local legislation",	"Neighbour confirmation of 5 years + vintage", "Not available"] },
    # %{"name" => "Udhyam/MSME Certificate", "type" => "boolean"},
    # %{"name" => "Udhyam Number", "type" => "text"},
    # %{"name" => "Udhyam/MSME Status", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Not uploaded"] },
    # %{"name" => "CPV Report Status", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Not uploaded"] },
    # %{"name" => "Alternate Business Proof", "type" => "options", "prompt" => "Select the status", "options" => ["Uploaded", "Not uploaded"] },
  ]
 }

 sole_proprietorship_banking_analysis_breakdowns = %{
  "sole_proprietorship_banking_analysis_breakdown" => [
    %{"name" => "Month*", "type" => "options", "prompt" => "Select Month", "options" => ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]},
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
    %{"name" => "Loan Application Form", "type" => "boolean"},
    %{"name" => "Existing Borrower (enter existing application link)", "type" => "text"}
  ]
 }


 other_declared_income = %{
  "other_declared_income" => [
    %{
      "name" => "Business Description",
      "type" => "textarea",
    },
    %{
      "name" => "Expense Description 1",
      "type" => "text",
    },
    %{
      "name" => "Monthly Expense Amount 1",
      "type" => "number",
    },
    %{
      "name" => "Expense Description 2",
      "type" => "text",
    },
    %{
      "name" => "Monthly Expense Amount 2",
      "type" => "number",
    },
    %{
      "name" => "Expense Description 3",
      "type" => "text",
    },
    %{
      "name" => "Monthly Expense Amount 3",
      "type" => "number",
    },
    %{
      "name" => "Monthly Revenue Amount",
      "type" => "number",
    },
    %{
      "name" => "Income from Business",
      "type" => "number",
    },
    %{
      "name" => "Monthly Income",
      "type" => "number",
    },
    %{
      "name" => "Factoring Percentage",
      "type" => "number",
    },
    %{
      "name" => "Monthly Net Income Considered",
      "type" => "number",
    }
  ]
}

salary_slips = %{
  "salary_slips" => [
    %{
      "name" => "Factoring Percentage",
      "type" => "number"
    }
  ]
}

rent_agreement = %{
  "rent_agreement" => [
    %{
      "name" => "Factoring Percentage",
      "type" => "number"
    }
  ]
}

agri_land = %{
  "agri_land" => [
    %{
      "name" => "Factoring Percentage",
      "type" => "number"
    }
  ]
}

milk_sale_info = %{
  "milk_sale_info" => [
    %{
      "name" => "Factoring Percentage",
      "type" => "number"
    }
  ]
}

applications_udf = %{
  "application" => [
    %{ "name" => "Status Remarks", "type" => "text"},
  ]
}

borrower_udf = %{
  "borrower" => [
    %{ "name" => "KIN", "type" => "number" }
  ]
}

business_info_udf = %{
  "business_info" => [
    %{ "name" => "Official Contact Number", "type" => "text" },
    %{ "name" => "Official Mail ID", "type" => "text" },
    %{ "name" => "Business Category", "type" => "options", "prompt" => "Select Borrower Category", "options" => ["Micro - Rs 5 Crores or less"] }
  ]
}

audited_financials_udf = %{
  "audited_financials" => [
    %{ "name" => "Social Capital", "type" => "number" },
    %{ "name" => "Trade Capital", "type" => "number" }
  ]
}

unaudited_financials_udf = %{
  "unaudited_financials" => [
    %{ "name" => "Social Capital", "type" => "number" },
    %{ "name" => "Trade Capital", "type" => "number" },
    %{ "name" => "Factoring Percentage", "type" => "number" }
  ]
}

credit_info_udf =%{
  "credit_info" => [
    %{ "name" => "Bureau Response", "type" => "options", "prompt" => "Select Option", "options" => ["Success", "Failure"]},
    %{ "name" => "Company PAN", "type" => "text" }
  ]
}

sole_proprietorship_credit_info = %{
  "sole_proprietorship_credit_info" => [
    %{"name" => "Credit Info and Existing Loans Verified", "type" => "boolean"},
    %{"name" => "Consent to share credit information", "type" => "boolean"},
    %{ "name" => "Bureau Response", "type" => "options", "prompt" => "Select Option", "options" => ["Success", "Failure"]},
    %{"name" => "History","type" => "text"},
    %{"name" => "Write-off / DBT / LSS / settled OR Account is > 90 dpd","type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "No of times Overdue > 30 dpd < 90 dpd over last 12m", "type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "No of times >0 DPD over last 6 months","type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "Suite Filed (SF), Willful Default (WD) etc over 36 months", "type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "Overall Grid","type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "Highest Sanction Limit","type" => "number"},
    %{"name" => "Bureau Score","type" => "number"},
    %{"name" => "Highest Sanctioned Limit Multiplier","type" => "number"},
    %{"name" => "Highest Sanction Limit * Highest Sanctioned Limit Multiplier","type" => "number"},
    %{ "name" => "Verification Status", "type" => "options", "prompt" => "Select Option", "options" => ["Yes", "No"]},
    %{"name" => "Verifier Remarks","type" => "text"},
    %{"name" => "Credit History Remarks*", "type" => "text"}

  ]
}


partnership_firm_credit_info= %{
  "partnership_firm_credit_info" => [
    %{ "name" => "Bureau Response*", "type" => "options", "prompt" => "Select Option", "options" => ["Success", "Failure"]},
    %{"name" => "History*","type" => "text"},
    %{"name" => "Write-off / DBT / LSS / settled OR Account is > 90 dpd*","type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "No of times Overdue > 30 dpd < 90 dpd over last 12m*", "type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "No of times >0 DPD over last 6 months*","type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "Suite Filed (SF), Willful Default (WD) etc over 36 months*", "type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "Overall Grid*","type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "Highest Sanction Limit*","type" => "number"},
    %{"name" => "Bureau Score*","type" => "number"},
    %{"name" => "Highest Sanctioned Limit Multiplier*","type" => "number"},
    %{"name" => "Highest Sanction Limit * Highest Sanctioned Limit Multiplier*","type" => "number"},
    %{ "name" => "Verification Status*", "type" => "options", "prompt" => "Select Option", "options" => ["Yes", "No"]},
    %{"name" => "Verifier Remarks*","type" => "text"},

  ]
}

company_credit_info= %{
  "company_credit_info" => [
    %{ "name" => "Bureau Response*", "type" => "options", "prompt" => "Select Option", "options" => ["Success", "Failure"]},
    %{"name" => "History*","type" => "text"},
    %{"name" => "Write-off / DBT / LSS / settled OR Account is > 90 dpd*", "type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "No of times Overdue > 30 dpd < 90 dpd over last 12m*", "type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "No of times >0 DPD over last 6 months*","type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "Suite Filed (SF), Willful Default (WD) etc over 36 months*", "type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "Overall Grid*","type" => "options", "prompt" => "Select Option", "options" => ["High", "Medium", "Low", "Very Low"]},
    %{"name" => "Highest Sanction Limit*","type" => "number"},
    %{"name" => "Bureau Score*","type" => "number"},
    %{"name" => "Highest Sanctioned Limit Multiplier*","type" => "number"},
    %{"name" => "Highest Sanction Limit * Highest Sanctioned Limit Multiplier*","type" => "number"},
    %{"name" => "Verification Status*", "type" => "options", "prompt" => "Select Option", "options" => ["Yes", "No"]},
    %{"name" => "Verifier Remarks*","type" => "text"},
  ]
}

company_business_info = %{
  "company_business_info" => [
    %{"name" => "Import Export Code(IEC)", "type" => "text"}
  ]
}

sole_proprietorship_banking_analysis = %{
  "sole_proprietorship_banking_analysis" => [
    %{"name" => "Bank Statement Provided", "type" => "boolean"},
    %{"name" => "Average Bank Credit", "type" => "text"},
    %{"name" => "Min avg monthly credits >= 10","type" => "text"},
    %{"name" => "Min avg monthly debits >= 5","type" => "text"},
    %{"name" => "Banking Score","type" => "number"},
    %{"name" => "ABB Multiplier","type" => "number"},
    %{"name" => "ABB * Multiplier (Amt)","type" => "number"},
    %{ "name" => "Verification Status", "type" => "options", "prompt" => "Select Option", "options" => ["Yes", "No"]},
    %{"name" => "Verifier Remarks","type" => "text"},  ]
}

partnership_firm_banking_analysis = %{
  "partnership_firm_banking_analysis" => [
    %{"name" => "Min avg monthly credits >= 10","type" => "text"},
    %{"name" => "Min avg monthly debits >= 5","type" => "text"},
    %{"name" => "Banking Score","type" => "number"},
    %{"name" => "ABB Multiplier*","type" => "number"},
    %{"name" => "ABB * Multiplier (Amt)*","type" => "number"},
    %{ "name" => "Verification Status*", "type" => "options", "prompt" => "Select Option", "options" => ["Yes", "No"]},
    %{"name" => "Verifier Remarks","type" => "text"},
  ]
}
company_banking_analysis = %{
  "company_banking_analysis" => [
    %{"name" => "Min avg monthly credits >= 10","type" => "text"},
    %{"name" => "Min avg monthly debits >= 5","type" => "text"},
    %{"name" => "Banking Score","type" => "number"},
    %{"name" => "ABB Multiplier*","type" => "number"},
    %{"name" => "ABB * Multiplier (Amt)*","type" => "number"},
    %{ "name" => "Verification Status*", "type" => "options", "prompt" => "Select Option", "options" => ["Yes", "No"]},
    %{"name" => "Verifier Remarks","type" => "text"},
  ]
}
sole_proprietorship_gst_returns = %{
  "sole_proprietorship_gst_returns" => [
    %{"name" => "Q2/Q1","type" => "number"},
    %{"name" => "Transacting months","type" => "number"},
    %{"name" => "Sales Score","type" => "number"},
    %{"name" => "Sales multiplier","type" => "number"},
    %{"name" => "Avg Sales * Sales multiplier","type" => "number"}
  ]
}

company_gst_returns = %{
  "company_gst_returns" => [
    %{"name" => "Turnover","type" => "number"},
    %{"name" => "Q2/Q1","type" => "number"},
    %{"name" => "Transacting months","type" => "number"},
    %{"name" => "Sales Score","type" => "number"},
    %{"name" => "Sales multiplier","type" => "number"},
    %{"name" => "Avg Sales * Sales multiplier","type" => "number"}
  ]
}

partnership_firm_gst_returns = %{
  "partnership_firm_gst_returns" => [
    %{"name" => "Q2/Q1","type" => "number"},
    %{"name" => "Transacting months","type" => "number"},
    %{"name" => "Sales Score","type" => "number"},
    %{"name" => "Sales multiplier","type" => "number"},
    %{"name" => "Avg Sales * Sales multiplier","type" => "number"}
    ]
}

sanction_details_udf = %{
  "sanction_details" => []
}

loan_application_fee_udf = %{
  "loan_application_fee" => [
    %{ "name" => "Fee Amount in Words*", "type" => "text"},
    ]
}


udf =
  [
    other_declared_income,
    application_udf,
    companies_udf,
    salary_slips,
    rent_agreement,
    agri_land,
    milk_sale_info,
    applications_udf,
    borrower_udf,
    business_info_udf,
    audited_financials_udf,
    unaudited_financials_udf,
    sanction_details_udf,
    credit_info_udf,
    sole_proprietorship_credit_info,
    partnership_firm_credit_info,
    company_credit_info,
    company_business_info,
    sole_proprietorship_banking_analysis,
    partnership_firm_banking_analysis,
    company_banking_analysis,
    sole_proprietorship_gst_returns,
    company_gst_returns,
    partnership_firm_gst_returns,
    loan_requirement,
    loan_application_fee_udf,
    sole_proprietorship_business_info,
    sole_proprietorship_bank_accounts,
    sole_proprietorship_banking_analysis_breakdowns,
    sole_proprietorship_other_income_and_expenses,
    sole_proprietorship_existing_loans,
    sole_proprietorship_personal_expenses_udf,
    sole_proprietorship_salary_udf,
    sole_proprietorship_verification_details_udf,
    sole_proprietorship_kyc_info_udf,

  ]
  |> Enum.reduce(%{}, fn map, acc -> Map.merge(acc, map) end)
#Star marking for mandatory fields
sole_proprietorship_udl =  DashWeb.SoleProprietorship.SoleProprietorshipLive.Utils.default_layout()
    |> Enum.map( fn
    ["name", _, t] -> ["name", "Name", t]
    ["applicant_type" = a, _, t] -> [a, "Applicant Type", t]
    ["dob" = a, _, t] -> [a, "DOB", t]
    ["gender" = a, _, t] -> [a, "Gender", ["options", ["Male", "Female", "Undisclosed"]]]
    ["mobile_number" = a, _, t] -> [a, "Mobile Number", t]
    ["marital_status" = a, _, t] -> [a, "Marital Status", ["options", ["Married", "Unmarried", "Separated", "Widowed"]]]
    ["email" = a, _, t] -> [a, "email", t]
    ["relationship_with_applicant" = a, _, t] -> [a, "Relationship with Applicant", ["options", ["Owner", "Proprietor", "Self", "Spouse", "Father", "Mother", "Father-in-law", "Mother-in-law", "Son", "Daughter", "Daughter-in-law", "Brother", "Brother-in-law", "Sister", "Sister-in-law", "Uncle", "Aunt", "Cousin", "Son-in-law", "Friend", "Neighbour", "Landlord"]]]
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
         ["address" = f, _, t] -> [f, "Address*", t]
         ["pincode" = f, _, t] -> [f, "Pincode*", t]
         ["city" = f, _, t] -> [f, "City*", t]
         ["district" = f, _, t] -> [f, "District*", t]
         ["state" = f, _, t] -> [f, "State*", t]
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
      "alternate_mobile_number", "nationality", "registration_date", "educational_qualification", "differently_abled", "profile_segment", "father_name", "mother_name", "spouse_name", "sole_proprietorship_family_info"]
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
    #["field_1" = f, _, t] -> [f, "Type", ["options", ["PD Assessment", "Rental Income", "Business Income"]]]
    ["value_1" = f, _, t] -> [f, "Per month Sale[Units/Quantity]", t]
    ["field_2" = f, _, t] -> [f, "Sale Price[Price per unit]", t]
    ["value_2" = f, _, t] -> [f, "Purchase Price[Price per unit]", t]
    ["name" = f, _, t] -> [f, "Product/Service", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in ["field_1", "field_3", "field_4", "field_5", "value_3", "value_4", "value_5", "description", "turnover", "income_document", "vintage", "net_income", "periodicity"]
  end)

sole_proprietorship_banking_analysis_breakdown_udl = DashWeb.SoleProprietorship.SoleProprietorshipBankingAnalysisBreakdownLive.Utils.default_layout()
  |> Enum.map(fn
    ["sole_proprietorship_banking_analysis_breakdown_credit" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc",
       t
       |> Enum.map(fn
         ["business_credits" = f, _, t] -> [f, "Business Credits*", t]
         x -> x
       end)
       |> Enum.filter(fn [x | _] ->
         x not in ["cash_deposits", "contra_credits", "credit_from_investments", "debit_reversals", "interest_earned", "loan_disbursals"]
       end)
     ]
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
    ["nature_of_business" = a, _, t] -> [a, "Nature of Business", ["options", ["Unclassified manufacturing", "Unclassified Wholesale trade", "Unclassified Retail trade", "Unclassified B2B Services", "Unclassified B2C Services", "Unclassified Transportation and logistics [ small veh owners]", "Agriculture unclassified", "Agriculture organic farming", "Agriculture horticulture and floriculture", "Agriculture Green house farming", "Dairy farming unclassified", "Dairy farming milk production", "Dairy farming dairy products", "Dairy farming cattle rearing", "Poultry farming unclassified", "Poultry farming egg production", "Poultry farming boiler chicken farming", "Poultry farming hatcheries", "Fisheries and Aqua culture unclassified", "Fisheries and Aqua culture fish farming", "Fisheries and Aqua culture shrimp farming", "Animal husbandry unclassified", "Animal husbandry goat", "Animal husbandry sheep", "Animal husbandry pig", "Bee keeping unclassified", "Bee keeping apiary management", "Bee keeping honey processing", "Bee keeping bee wax products", "Food processing unclassified", "Food processing bakery products", "Food processing pickle and sauce", "Food processing spice grinding", "Food processing flour mill", "Food processing wafers, namkins", "retail and trade unclassified", "retail and trade stationery shops", "retail and trade medical stores", "retail and trade grocerry store", "retail and trade agri supply stores", "retail and trade mobile and accessories shops", "retail and trade automobile sub-dealers", "retail and trade Fruits and vegetables", "wholesale trade unclassified", "wholesale trade agri inputs and equipments", "wholesale trade agri output", "Handloon and Textile unclassified", "Handloon and Textile weaving", "Handloon and Textile kniting", "Handloon and Textile dyeing and printing", "Tailoring and garment making unclassified", "Tailoring and garment making custom tailoring", "Tailoring and garment making ready made garment production", "Tailoring and garment making embroidery services", "Water management and Irrigation unclassified", "Water management and Irrigation tube well drilling", "Water management and Irrigation drip irrigation", "Water management and Irrigation water harvesting solutions", "construction and building materials unclassified", "construction and building materials brick making", "construction and building materials sand and gravel supply", "construction and building materials small-scale construction services", "construction and building materials interior decoration", "construction and building materials real estate brokerage", "cottage industries unclassified", "cottage industries soap", "cottage industries candle", "cottage industries packaging material", "cottage industries basket weaving", "cottage industries mat making", "cottage industries toy making", "renewable energy unclassified", "renewable energy biogas production", "renewable energy solar energy", "renewable energy wind energy", "Mechanized services unclassified", "Mechanized services vehicle repair workshops", "Mechanized services auto parts stores", "Mechanized services car washing services", "Mechanized services tractor and farm equipment rental", "Mechanized services small machinery repair", "Mechanized services welding and fabrication", "Handicrafts unclassified", "Handicrafts Pottery and ceramics", "Handicrafts bamboo and cane products", "Handicrafts wood, metal, glass carving", "Herbal and medicinal plants unclassified", "Herbal and medicinal plants cultivation of herbs", "Herbal and medicinal plants manufacturing of herbs", "Herbal and medicinal plants essential oil extraction", "Educational services unclassified", "Educational services Coaching Centers", "Educational services skill development training", "Educational services literacy programs", "Educational services computer training", "tourism unclassified", "tourism homestays", "tourism guide tours", "tourism travel agencies", "tourism local eateries"]]]
    ["years_in_business" = a, _, t] -> [a, "Years In Business", t]
    ["number_of_employees" = a, _, t] -> [a, "Number of Employees", t]
    ["date_of_incorporation" = a, _, t] -> [a, "Incorporation Date[as per Udhyam]", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
x not in ["subprofile"]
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
         ["loan_type" = f, _, t] -> [f, "Loan Type", ["options", ["Personal Loan",	"Business Loan",	"Credit Card",	"BNPL",	"Cash Credit",	"Overdraft",	"EPL Loan",	"JLG / MFI loan",	"Consumer Durable loan",	"Other Unsecured Term loan",	"Other unsecured loan",	"Home Loan",	"LAP",	"Commercial Vehicle loan",	"Two wheeler loan",	"Auto Loan",	"Gold Loan",	"Agri loan",	"LAS",	"LAD",	"Other Secured Term loan",	"Other Secured loan"]]]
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
      "asset_classification", "dpd_over_30_in_12m", "interest_rate", "dpd_over_90_in_36m", "loan_subtype"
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


# sole_proprietorship_itr_and_financials_udl = DashWeb.SoleProprietorship.SoleProprietorshipITRAndFinancialsLive.Utils.default_layout()
# |> Enum.map(fn
#     ["finance_type" = f, _, t] -> [f, "Finance Type", t]
#     ["financial_year" = f, _, t] -> [f, "Financial year", t]
#   ["sole_proprietorship_itr" = f, l, ["assoc", t]] -> [f, l,
#      [ "assoc", t |> Enum.map(fn
#          ["gross_total_income" = f, _, t] -> [f, "Gross Total Income", t]
#          ["total_tax_liability" = f, _, t] -> [f, "Total Tax Liability", t]
#          ["capital_gains" = f, _, t] -> [f, "Capital Gains", t]
#          x -> x
#       end)
#       |> Enum.filter(fn [x | _] ->
#         x not in [
#           "salary", "income_from_other_sources", "house_property", "comments_on_itr_and_audit_report", "profit_or_gain_from_business_or_profession"
#         ]
#       end)
#       ]
#     ]
#    x -> x
#   end)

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
        ["house_rent_per_month" = f, _, t] -> [f, "House Rent Per Month*", t]
        ["children_education_per_month" = f, _, t] -> [f, "Children Education Per Month*", t]
        ["medical_cost_per_month" = f, _, t] -> [f, "Medical Cost Per Month*", t]
        ["other_personal_expense_per_month" = f, _, t] -> [f, "Other Personal Expense Per Month*", t]
        ["total_personal_expense" = f, _, t] -> [f, "Total Personal Expenses", t]
        x -> x
     end)
     |> Enum.filter(fn [x | _] ->
       x not in ["total_personal_expense"]
     end)
    ]
    ]
         x -> x
      end)
  |> Enum.filter(fn [x | _] ->
      x not in [
      "income_source", "net_monthly_income", "average_gross_receipts_per_month", "gross_profit_margin", "net_profit_margin", "average_gross_profit_per_month", "description", "credit_to_bank"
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
             ["type" = f, _, t] -> [f, "Type", t]
             ["value" = f, _, t] -> [f, "Value", t]
             x -> x
          end)
  |> Enum.filter(fn [x | _] ->
        x in ["name", "type", "value"]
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
    x not in ["lat_long"]
  end)

company_office_address_udl = DashWeb.Company.CompanyOfficeAddressLive.Utils.default_layout()
  |> Enum.map(fn
    ["address_type" = f, _, _t] ->
      [f, "Address Type", ["options", ["Operating address", "Registered office", "Corporate office", "Factory", "Godown", "Resi-cum-office"]]]

    x ->
      x
  end)
  |> Enum.filter(fn
    [x | _] -> x not in ["lat_long"]
    _ -> true
  end)

partnership_firm_business_info_office_address_udl =
  DashWeb.PartnershipFirm.PartnershipFirmOfficeAddressLive.Utils.default_layout()
  |> Enum.map(fn
    ["address_type" = f, _, _t] ->
      [f, "Address Type", ["options", ["Registered", "Office", "Factory", "Warehouse", "Branch", "Other"]]]

    x ->
      x
  end)
  |> Enum.filter(fn
    [x | _] -> x not in ["lat_long"]
    _ -> true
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

partnership_firm_udl = DashWeb.PartnershipFirm.PartnershipFirmLive.Utils.default_layout()
  |> Enum.map(fn
    x -> x
  end)

partnership_firm_kyc_info_udl = DashWeb.PartnershipFirm.KycInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["document_type" = f, _, t] -> [f, "Document Type", ["options",
                  [
                    "PAN",
                    "Udhyam",
                    "Partnership Deed",
                    "Registration Certificate",
                    "Shop & Establishment",
                    "GST",
                    "UBO Declaration",
                    "Professional Tax",
                    "FSSAI",
                    "License from Govt. authority",
                    "Aadhar",
                    "Passport",
                    "Driving License",
                    "Voter ID",
                    "Ration Card",
                    "Electricity Bill",
                    "Telephone Bill",
                    "Water Bill",
                    "Broadband Bill",
                    "Gas Bill",
                    "Bank Passbook",
                    "Photo",
                    "Form60",
                    "Dual Name Affidavit",
                    "Dual DOB Affidavit",
                    "Dual Address Affidavit",
                    "Dual Signature Affidavit",
                    "Other Affidavit",
                    "Form 60",
                    "Dual Name Affidavit",
                    "Dual DOB Affidavit",
                    "Dual Address Affidavit",
                    "Dual Signature Affidavit",
                    "Other Affidavit",
                    "Certificate from governing body",
                    "Rental agreement / Lease deed",
                    "Other bills",
                    "Partnership Authority Letters and affidavits",
                    "Shop Photos"
                  ]]]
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
    ["registration_date" = f, _, t]  -> [f,"Date of Incorporation", t]
    ["mobile_number" = f, _, t]  -> [f,"Mobile Number", t]
    x -> x
  end)

company_kyc_info_udl = DashWeb.Company.KycInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["document_type" = f, _, t] -> [f, "Document Type", ["options",
                  [
                    "PAN",
                    "Udhyam",
                    "Certificate of Incorporation",
                    "MOA-AOA",
                    "Share-holding pattern",
                    "Director's list",
                    "UBO Declaration",
                    "Shop & Establishment",
                    "GST",
                    "Professional Tax",
                    "FSSAI",
                    "License from Govt authority",
                    "Aadhar",
                    "Passport",
                    "Driving License",
                    "Voter ID",
                    "Ration Card",
                    "Electricity Bill",
                    "Telephone Bill",
                    "Water Bill",
                    "Broadband Bill",
                    "Gas Bill",
                    "Bank Passbook",
                    "Photo",
                    "Form60",
                    "Dual Name Affidavit",
                    "Dual DOB Affidavit",
                    "Dual Address Affidavit",
                    "Dual Signature Affidavit",
                    "Other Affidavit",
                    "Form 60",
                    "Dual Name Affidavit",
                    "Dual DOB Affidavit",
                    "Dual Address Affidavit",
                    "Dual Signature Affidavit",
                    "Other Affidavit",
                    "Certificate from governing body",
                    "Rent agreement / Lease deed",
                    "other bills",
                    "Board resolution and affidavits",
                    "Shop Photos"
                  ]]]
    ["verification_status" = f, _, t] -> [f, "Verification Status", t]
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

partnership_firm_ownership_info_udl = DashWeb.Company.OwnershipInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["name" = f, _, t]  -> [f,"Name", t]
    ["owner_type" = f, _, _t]  -> [f,"Owner Type", ["options", [
      "Director",
      "Partner",
      "Minor partner",
      "Sleeping partner",
      "Working partner",
      "Only for profit partner"
    ]]]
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
      ["applied_loan_amount" = f, _, t] -> [f, "Applied Loan Amount", t]
      ["applied_loan_tenure" = f, _, t] -> [f, "Applied Loan Tenure", ["options", ["12", "15", "18", "21", "24", "30", "36"]]]
      ["applied_loan_interest" = f, _, t] -> [f, "Applied Loan Interest", t]
      ["end_use" = f, _, t] -> [f, "End Use", ["options", ["Inventory purchase", "Working capital for business", "Small capex for business expansion", "Loan consolidation for all micro finance loans for single obligation"]]]
         x -> x
    end)

sanction_details_udl = DashWeb.SanctionDetailsLive.Utils.default_layout()
  |> Enum.map(fn
    ["loan_type" = field, _label, type] -> [field, "Loan Type", ["options", ["Invoice Financing"]]]
    other -> other
  end)
  |> Enum.filter(fn [x | _] ->
    x in [
      "loan_amount",
      "loan_type",
      "tenure_type",
      "tenure",
      "rate_of_interest",
      "attachments"
    ]
  end)

loan_application_fee_udl =  DashWeb.LoanApplicationFeeLive.Utils.default_layout()
  |> Enum.map( fn
    ["fee_type", l, _] -> ["fee_type", l, ["options", ["Processing", "Monitoring", "Documentation & Client Visit Charges", "Insurance", "Stamping Charges", "Stamp Duty"]]]
    x -> x
  end)


# Disbursal form: exclude tranche/loan-category style fields; keep e.g. effective loan date, disbursal bank account, UDF, attachments.
disbursal_details_udl =
  DashWeb.DisbursalDetailsLive.Utils.default_layout()
  |> Enum.filter(fn [x | _] ->
    x not in [
      "loan_category",
      "multiple_disbursals",
      "deductions",
      "disbursal_amount",
      "disbursal_tranche_number",
      "disbursal_date",
      "pre_emi_interest",
      "pre_emi_interest_period",
      "effective_loan_date",
    ]
  end)

invoices_udl = DashWeb.InvoiceLive.Utils.default_layout()
  |> Enum.map(fn
    ["po_number" = f, _, t] -> [f, "PO Refernce", t]
    ["invoice_type" = f, _, t] -> [f, "Invoice Type", ["options", ["PO", "PI", "Invoice"]]]
    ["invoice_number" = f, _, t] -> [f, "Invoice / PO / PI Number", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in [
    "available_limit"
    ]
end)

sole_proprietorship_kyc_info_udl =  DashWeb.SoleProprietorship.KycInfoLive.Utils.default_layout()
  |> Enum.map( fn
    [a = "document_type", _, t] -> [a, "Document Type", ["options", ["PAN", "Udhyam", "Partnership Deed", "Registration Certificate", "Shop & Establishment", "GST", "Professional Tax", "FSSAI", "License from Govt. authority", "Aadhar", "Passport", "Driving License", "Voter ID", "Ration Card", "Electricity Bill", "Telephone Bill", "Water Bill", "Broadband Bill", "Gas Bill", "Bank Passbook", "Photo", "Form60", "Dual Name Affidavit", "Dual DOB Affidavit", "Dual Address Affidavit", "Dual Signature Affidavit", "CPV", "Form 60", "Dual Name Affidavit", "Dual DOB Affidavit", "Dual Address Affidavit", "Dual Signature Affidavit", "CPV", "Certificate from governing body", "Rental agreement / Lease deed", "Rental Slips", "Other bills and affidavits", "Shop Photos"]]]
    [a = "verification_status", _, t] -> [a, "Verification Status", t]
    x -> x
  end)
   |> Enum.filter(fn [x | _] ->
      x not in [
      "issued_by", "issuing_date", "last_renewal_date", "valid_till"
      ]
  end)

sole_proprietorship_dependent_info_udl = DashWeb.SoleProprietorship.DependentInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["relationship_with_borrower" = a, _, t] -> [a, "Relationship with Borrower", ["options", ["Self", "Spouse", "Father", "Mother", "Father-in-law", "Mother-in-law", "Son", "Daughter", "Daughter-in-law", "Brother", "Brother-in-law", "Sister", "Sister-in-law", "Grand Mother", "Grand Father"
    ]]]
    x -> x
  end)

query_udl =
    DashWeb.QueryLive.Utils.default_layout() ++
      [["notification_group", "Notification Group", ["options", ["MNJL WG", "MNJL IT", "EPL WG", "SFPL RM", "SFPL IT", "SFPL CAD WG", "SFPL CREDIT WG", "SFPL CREDIT HEAD", "EPL-SFPL ALL"]]]]

application_udl =
  DashWeb.ProductApplicationLive.Utils.default_layout()
  |> Enum.map(fn
    ["lender_unique_id" = field, _label, type] -> [field, "Anchor/Buyer ID", type]
    ["primary_borrower" = field, _label, type] -> [field, "Anchor/Buyer Name", type]
    other -> other
    end)
    |> Enum.filter(fn [x | _] ->
      x not in ["priority", "status_remarks", "branch_name"]
    end)

udl = %{
  "application" => application_udl,
  "sole_proprietorship_business_info" => sole_proprietorship_business_info_udl,
  "sole_proprietorship_credit_info" => sole_proprietorship_credit_info_udl,
  "sole_proprietorships" => sole_proprietorship_udl,
  "sole_proprietorship_banking_analysis" => sole_proprietorship_banking_analysis_udl,
  "sole_proprietorship_existing_loans" => sole_proprietorship_existing_loans_udl,
  "sole_proprietorship_kyc_info" => sole_proprietorship_kyc_info_udl,
  "sole_proprietorship_verification_details" => sole_proprietorship_verification_details_udl,
 # "sole_proprietorship_itr_and_financials" => sole_proprietorship_itr_and_financials_udl,
  "sole_proprietorship_bank_accounts" => sole_proprietorship_bank_accounts_udl,
  "sole_proprietorship_office_address" => sole_proprietorship_office_address_udl,
  "partnership_firm_banking_analysis" => partnership_firm_banking_analysis_udl,
  "partnership_firm_business_info" => partnership_firm_business_info_udl,
  "partnership_firm_business_info_office_address" => partnership_firm_business_info_office_address_udl,
  "partnership_firm_kyc_info" => partnership_firm_kyc_info_udl,
  "sole_proprietorship_employment_info" => sole_proprietorship_employment_info_udl,
  "sole_proprietorship_gst_returns" => sole_proprietorship_gst_returns_udl,
  "sole_proprietorship_salary" => sole_proprietorship_salary_udl,
  "sole_proprietorship_profit_and_loss_accounts" => sole_proprietorship_profit_and_loss_accounts_udl,
  "sole_proprietorship_balance_sheet" => sole_proprietorship_balance_sheet_udl,
  "sole_proprietorship_cash_flow_statement" => sole_proprietorship_cash_flow_statement_udl,
  "loan_requirement" => loan_requirement_udl,
  "sole_proprietorship_other_income_and_expenses" => sole_proprietorship_other_income_and_expenses_udl,
  "company_kyc_info" => company_kyc_info_udl,
  "company_office_address" => company_office_address_udl,
  "ownership_info" => ownership_info_udl,
  "partnership_firm_ownership_info" => partnership_firm_ownership_info_udl,
  "sanction_details" => sanction_details_udl,
  "loan_application_fee" => loan_application_fee_udl,
  "sole_proprietorship_assets" => sole_proprietorship_assets_udl,
  "sole_proprietorship_liabilities" => sole_proprietorship_liabilities_udl,
  "sole_proprietorship_income_sources" => sole_proprietorship_income_sources_udl,
  "sole_proprietorship_banking_analysis_breakdown" => sole_proprietorship_banking_analysis_breakdown_udl,
  "sole_proprietorship_dependent_info" => sole_proprietorship_dependent_info_udl,
  "disbursal_details" => disbursal_details_udl,
  "query" => query_udl,
  "invoices" => invoices_udl
}
