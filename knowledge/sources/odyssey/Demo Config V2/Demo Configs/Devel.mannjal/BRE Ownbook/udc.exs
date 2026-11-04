# Attachments helper (for preview/download links in table columns)


# imple two-column Create Sole Proprietorship action
create_sole_prop_ast = quote do
  fn application, _user ->
    sole_props = Map.get(application, :sole_proprietorships, []) || []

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
            ["text", "Review existing sole proprietorships and add or edit records.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

sole_prop_dependent_info_ast = quote do
  fn application, _user ->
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
    loan_requirement =
      Map.get(application, :loan_requirement) ||
        Map.get(application, "loan_requirement")

    records =
      case loan_requirement do
        nil -> []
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
          records: records,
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
                calculated_emi = case {principal, monthly_rate, months} do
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

                # Display calculated EMI or fallback to stored value
                case calculated_emi do
                  %Money{} = emi -> format_money.(emi)
                  nil -> format_money.(Map.get(rec, :affordable_emi) || Map.get(rec, "affordable_emi"))
                end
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

loan_requirements_encoded = loan_requirements_ast |> Macro.to_string() |> Base.encode64()


complete_sp_kyc_ast = quote do
  fn application, _user ->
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
        pan_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(["pan"], String.downcase(to_string(type)))
          end)

        # If no PAN, check for Form 60 (declaration that they don't have PAN)
        form_60_aliases = ["form_60", "form60", "form-60"]
        form_60_record =
          if pan_record do
            nil
          else
            Enum.find(kyc_entries, fn entry ->
              type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
              type && Enum.member?(form_60_aliases, String.downcase(to_string(type)))
            end)
          end

        # If Form 60 exists, check for actual KYC documents (Voter ID, Driving License, etc.)
        # Note: Aadhaar is NOT included here as it's checked separately as a required document
        kyc_document_aliases = [
          "voter_id", "voterid", "voter-id", "voter_card", "votercard", "voter id", "voter id card",
          "driving_license", "drivinglicense", "driving_licence", "driving licence", "dl", "driving license",
          "ration_card", "rationcard", "ration card"
        ]

        # Helper function to normalize document type for matching
        normalize_doc_type = fn type_str ->
          type_str
          |> String.downcase()
          |> String.replace(~r/[_\s-]/, "")  # Remove spaces, underscores, hyphens
        end

        normalized_aliases = Enum.map(kyc_document_aliases, normalize_doc_type)

        kyc_document_record =
          if pan_record || is_nil(form_60_record) do
            nil
          else
            # First, find all valid KYC documents (excluding Aadhaar)
            valid_kyc_docs =
              Enum.filter(kyc_entries, fn entry ->
                type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
                if type do
                  type_str = String.downcase(to_string(type))
                  # Explicitly exclude Aadhaar - it's checked separately as a required document
                  is_not_aadhaar = !String.contains?(type_str, "aadhaar") && !String.contains?(type_str, "aadhar")
                  # Normalize and check if it matches any allowed KYC document
                  normalized_type = normalize_doc_type.(type_str)
                  is_valid_kyc = Enum.member?(normalized_aliases, normalized_type)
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
        pan_display_label =
          cond do
            pan_record -> "PAN"
            form_60_record && kyc_document_record ->
              kyc_type = Map.get(kyc_document_record, :document_type) || Map.get(kyc_document_record, "document_type")
              kyc_type_str = String.downcase(to_string(kyc_type))
              kyc_label =
                cond do
                  String.contains?(kyc_type_str, "voter") -> "Voter ID"
                  String.contains?(kyc_type_str, "driving") || String.contains?(kyc_type_str, "dl") -> "Driving License"
                  String.contains?(kyc_type_str, "ration") -> "Ration Card"
                  true -> String.replace(to_string(kyc_type), "_", " ") |> String.split() |> Enum.map(&String.capitalize/1) |> Enum.join(" ")
                end
              "PAN (Form 60 + #{kyc_label})"
            form_60_record && is_nil(kyc_document_record) ->
              "PAN (Form 60 - Missing KYC)"
            true -> "PAN"
          end

        # Check for BKYC - Udhyam is mandatory
        udhyam_aliases = ["udhyam", "udyam", "udyog_aadhaar", "udyogaadhaar", "udyog aadhaar", "msme", "udhyam_registration", "udhyam registration"]
        udhyam_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            if type do
              type_str = String.downcase(to_string(type))
              normalized_type = normalize_doc_type.(type_str)
              normalized_udhyam_aliases = Enum.map(udhyam_aliases, normalize_doc_type)
              Enum.member?(normalized_udhyam_aliases, normalized_type)
            else
              false
            end
          end)

        # Check for BKYC - CPV is mandatory (along with Udhyam)
        cpv_aliases = ["cpv", "customer_proof_verification", "customer proof verification", "cpv_document", "cpv document"]
        cpv_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            if type do
              type_str = String.downcase(to_string(type))
              normalized_type = normalize_doc_type.(type_str)
              normalized_cpv_aliases = Enum.map(cpv_aliases, normalize_doc_type)
              Enum.member?(normalized_cpv_aliases, normalized_type)
            else
              false
            end
          end)

        # Check for Ownership Proof documents
        # Can be: Electricity bill, telephone bill, water bill, broadband bill, gas bill, certificate from governing body
        ownership_proof_aliases = [
          "electricity_bill", "electricity bill", "electricity", "power_bill", "power bill", "eb_bill", "eb bill",
          "telephone_bill", "telephone bill", "phone_bill", "phone bill", "landline_bill", "landline bill",
          "water_bill", "water bill", "water",
          "broadband_bill", "broadband bill", "internet_bill", "internet bill", "wifi_bill", "wifi bill",
          "gas_bill", "gas bill", "lpg_bill", "lpg bill", "cng_bill", "cng bill",
          "certificate_from_governing_body", "certificate from governing body", "governing_body_certificate",
          "governing body certificate", "ownership_certificate", "ownership certificate", "property_certificate", "property certificate"
        ]

        ownership_proof_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            if type do
              type_str = String.downcase(to_string(type))
              normalized_type = normalize_doc_type.(type_str)
              normalized_ownership_aliases = Enum.map(ownership_proof_aliases, normalize_doc_type)
              Enum.member?(normalized_ownership_aliases, normalized_type)
            else
              false
            end
          end)

        # Check for Photo documents
        photo_aliases = [
          "photo", "passphoto", "passport photo", "passport_photo", "pass_photo",
          "applicant_photo", "applicant photo", "profile_photo", "profile photo",
          "picture", "passport_picture", "passport picture", "Passport size photo", "passport size photo"
        ]

        photo_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            if type do
              type_str = String.downcase(to_string(type))
              normalized_type = normalize_doc_type.(type_str)
              normalized_photo_aliases = Enum.map(photo_aliases, normalize_doc_type)
              Enum.member?(normalized_photo_aliases, normalized_type)
            else
              false
            end
          end)

        # Standard document checks (Aadhaar, BKYC/Udhyam, Ownership Proof, etc.)
        # BKYC and Ownership Proof only for Applicants, not Co-Applicants
        base_documents = [
          {pan_display_label, ["pan"], pan_satisfied, pan_display_record},
          {"Aadhaar", ["aadhaar", "aadhar"], nil, nil},
          {"Photo", photo_aliases, nil, photo_record}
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
                  # Use normalized matching for better consistency
                  normalized_aliases_list = Enum.map(aliases, normalize_doc_type)
                  found_record = Enum.find(kyc_entries, fn entry ->
                    type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
                    if type do
                      type_str = String.downcase(to_string(type))
                      normalized_type = normalize_doc_type.(type_str)
                      Enum.member?(normalized_aliases_list, normalized_type)
                    else
                      false
                    end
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
        aadhaar_record =
          Enum.find(kyc_entries, fn entry ->
            type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
            type && Enum.member?(["aadhaar", "aadhar"], String.downcase(to_string(type)))
          end)

        # Check if there's a valid KYC document but Form 60 is missing (for warning message)
        valid_kyc_without_form60 =
          if is_nil(form_60_record) && is_nil(pan_record) && !is_nil(aadhaar_record) do
            # Check if any valid KYC document exists
            Enum.find(kyc_entries, fn entry ->
              type = Map.get(entry, :document_type) || Map.get(entry, "document_type")
              if type do
                type_str = String.downcase(to_string(type))
                is_not_aadhaar = !String.contains?(type_str, "aadhaar") && !String.contains?(type_str, "aadhar")
                normalized_type = normalize_doc_type.(type_str)
                is_valid_kyc = Enum.member?(normalized_aliases, normalized_type)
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
                %{label: "Attachments", render: fn record -> if(map_size(record.attachments || %{}) > 0, do: "✅", else: "❌") end},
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
            [
              ["text", "Review and manage bank account details for this sole proprietorship.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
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
            label = [sp.name || "Sole Proprietor", account.bank_name || "Bank"] |> Enum.reject(&is_nil/1) |> Enum.join(" • ")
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
          |> Enum.flat_map(fn account ->
            analyses = Map.get(account, :sole_proprietorship_banking_analysis, []) || []

            Enum.map(analyses, fn analysis ->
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
                |> Enum.join(" • ")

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

              # Calculate Net Monthly Income (before factoring) = Average Business Credits - Operating Expenses
              net_monthly_income_money =
                case {average_business_credits_money, total_operating_expenses_money} do
                  {nil, _} -> nil
                  {_, nil} -> average_business_credits_money
                  {%Money{amount: avg_amount}, %Money{amount: exp_amount}} ->
                    net_amount = avg_amount - exp_amount
                    %Money{amount: net_amount, currency: :INR}
                end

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
                ]
              ]

              summary_list =
                [
                  "list",
                  ["Income Summary", summary_rows],
                  [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                ]

              section =
                [
                  "multi",
                  [
                    ["text", "Review business credits, non-business credits, total credits, and operating expenses for this banking analysis breakdown.", [class: "text-xs text-gray-500 pb-2"]],
                    ["text", "Add new record for every Month", [class: "text-s text-black-500 pb-2"]],
                    summary_list,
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
            [
              ["text", "Capture bureau pulls, scores, and consent history for this proprietor.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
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
    sole_props = (Map.get(application, :sole_proprietorships, []) || [])
      |> Enum.filter(& &1.applicant_type == "Applicant")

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
              ["text", "Capture and maintain the core business profile.", [class: "text-xs text-gray-500 pb-2"]],
              table_form
            ]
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
            |> Enum.join(" • ")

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
    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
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
            |> Enum.join(" • ")

          content =
            [
              "multi",
              [
                ["text", "Document active obligations and their repayment details.", [class: "text-xs text-gray-500 pb-2"]],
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
              ]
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
    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = sp.id || :new
        tab_id = to_string(sp_id)

        financial_info = Map.get(sp, :sole_proprietorship_financial_info, %{})
        financial_info_id = financial_info |> Map.get(:id) || Map.get(financial_info, "id")

        itr_records = Map.get(financial_info, :sole_proprietorship_itr_and_financials, [])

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
                %{label: "Finance Type", render: fn record ->
                    Map.get(record, :finance_type) ||
                      Map.get(record, "finance_type") ||
                      "-"
                  end},
                %{label: "ITR Form", render: fn record ->
                    itr = if record do
                      Map.get(record, :sole_proprietorship_itr) ||
                        Map.get(record, "sole_proprietorship_itr") ||
                        %{}
                    else
                      %{}
                    end

                    Map.get(itr, :itr_form) ||
                      Map.get(itr, "itr_form") ||
                      "-"
                  end},

                %{label: "ITR Filing Date", render: fn record ->
                    itr = Map.get(record, :sole_proprietorship_itr) ||
                      Map.get(record, "sole_proprietorship_itr") ||
                      %{}

                    case Map.get(itr, :itr_filing_date) || Map.get(itr, "itr_filing_date") do
                      nil -> "-"
                      %Date{} = date -> Date.to_string(date)
                      date when is_binary(date) -> date
                      other -> to_string(other)
                    end
                  end},
                %{label: "Total Tax Liability", render: fn record ->
                    itr = Map.get(record, :sole_proprietorship_itr) ||
                      Map.get(record, "sole_proprietorship_itr") ||
                      %{}

                    case Map.get(itr, :total_tax_liability) || Map.get(itr, "total_tax_liability") do
                      %Money{} = money -> Money.to_string(money)
                      %{amount: amount} -> to_string(amount)
                      %{"amount" => amount} -> to_string(amount)
                      nil -> "-"
                      other -> to_string(other)
                    end
                  end},
                Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("sole_proprietorship_itr_and_financials")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.SoleProprietorshipITRAndFinancialsLive.FormComponent,
                  inner_id: "itr-financials-" <> tab_id,
                  layout_key: "sole_proprietorship_itr_and_financials",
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
            |> Enum.join(" • ")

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
              is_number(value) -> :erlang.float_to_binary(value * 1.0, decimals: 2)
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
            |> Enum.join(" • ")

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
            |> Enum.join(" • ")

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
            |> Enum.join(" • ")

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
            |> Enum.join(" • ")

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
                        label: "Field 1",
                            render: fn record ->
                          format_text.(Map.get(record, :field_1) || Map.get(record, "field_1"))
                            end
                          },
                          %{
                        label: "Value 1",
                            render: fn record ->
                          format_text.(Map.get(record, :value_1) || Map.get(record, "value_1"))
                            end
                          },
                          %{
                        label: "Field 2",
                            render: fn record ->
                          format_text.(Map.get(record, :field_2) || Map.get(record, "field_2"))
                            end
                          },
                          %{
                        label: "Value 2",
                            render: fn record ->
                          format_text.(Map.get(record, :value_2) || Map.get(record, "value_2"))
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
              calculate_record_summary = fn record ->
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

                # Calculate Average Net Monthly Revenue = average of Month 1, 2, 3 Revenue (all in rupees)
                revenue_count = [amount1, amount2, amount3]
                  |> Enum.filter(fn x -> x > 0 end)
                  |> length()

                average_net_monthly_revenue_money = case revenue_count do
                  0 -> nil
                  count ->
                    total = amount1 + amount2 + amount3
                    average_amount_rupees = div(total, count)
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

                {business_name, average_net_monthly_revenue_money, operating_expenses_money, net_monthly_income_before_factoring_money}
              end

              # Generate summary sections for each record
              summary_sections = all_other_income_records
                |> Enum.map(fn record ->
                  {business_name, avg_revenue, operating_expenses, net_income} = calculate_record_summary.(record)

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
                      ]
                    ]],
                    [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                  ]
                end)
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
                    ]
                  ] ++ summary_sections ++ [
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

              # Calculate Net Monthly Income (before factoring) = Total Net Income - Operating Expenses
              net_monthly_income_before_factoring_money =
                case {total_net_income_money, total_operating_expenses_money} do
                  {nil, _} -> nil
                  {_, nil} -> total_net_income_money
                  {%Money{amount: net_amount}, %Money{amount: exp_amount}} ->
                    net_monthly_amount = net_amount - exp_amount
                    %Money{amount: net_monthly_amount, currency: :INR}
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
                        ]
                      ]],
                      [class: "rounded-lg border border-gray-200 bg-white text-sm mb-4"]
                    ],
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

    [["sole-prop-income-sources", ["text", "Income Sources"], ["tabs", tabs]]]
  end
end

sole_prop_income_sources_encoded = sole_prop_income_sources_ast |> Macro.to_string() |> Base.encode64()

sole_proprietorship_salary_ast = quote do
  fn application, _user ->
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
                          is_map(attachments) -> if(map_size(attachments) > 0, do: "✅", else: "❌")
                          is_list(attachments) -> if(length(attachments) > 0, do: "✅", else: "❌")
                          attachments in [nil, "", %{}] -> "❌"
                          true -> "✅"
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

sanction_details_ast = quote do
  fn application, _user ->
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
        sa_list ++ [["Post Sanction Documents", "Self-Declaration for Proprietorship", "Borrower", badge.(false), "Critical", "Pending acknowledgment", "NA", "Proprietorship declaration not available, upload required."]]
      end

    # Net Worth Certificate
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Net Worth Certificate Status", "Net worth certificate verified and uploaded.") do
        sa_list ++ [["Post Sanction Documents", "Self Declared Net Worth Certificate", "All Borrowers/Guarantor", badge.(true), "Non Critical", "Verified", files_cell, "Verified"]]
      else
        sa_list ++ [["Post Sanction Documents", "Self Declared Net Worth Certificate", "All Borrowers/Guarantor", badge.(false), "Non Critical", "Not Verified", "NA", "Not Verified"]]
      end

    # Insurance Policy
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Insurance Policy Status", "Insurance policy details shared.") do
        sa_list ++ [["Post Sanction Documents", "Insurance Policy Document", "Borrower", badge.(true), "Critical", "Insurance Policy Document Verified", "Refer Agreement", "Insurance policy details shared."]]
      else
        sa_list ++ [["Post Sanction Documents", "Insurance Policy Document", "Borrower", badge.(false), "Critical", "Issuance or acknowledgment pending", "NA", "Insurance policy details not yet shared."]]
      end

    # Customer Consent
    sa_list =
      if (attachments not in [nil, %{}]) and expect_eq.("Consent Documentation Status", "Customer consent document verified and uploaded.") do
        sa_list ++ [["Post Sanction Documents", "Customer Consent Documentation", "Borrower", badge.(true), "Critical", "Customer Consent Documentation Verified", "Refer Agreement", "Customer consent document verified and uploaded."]]
      else
        sa_list ++ [["Post Sanction Documents", "Customer Consent Documentation", "Borrower", badge.(false), "Critical", "Customer consent document not received", "NA", "Customer consent document not available, upload required."]]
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

sanction_details_encoded = sanction_details_ast |> Macro.to_string() |> Base.encode64()

sanction_letter_fees_ast = quote do
  fn application, _user ->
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
        "signerName" => "Poshita Goyal",
        "signerEmail" => "poshitagoyal11@gmail.com",
        "signerMobile" => "8880683271",
        "signatureType" => "AADHAARESIGN-OTP",
        "cancelBySigner" => false,
        "signerType" => "samunnati",
        "uidLastFourDigits" => "7824",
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
        "signerName" => "Chilukuri Lavanya",
        "signerEmail" => "lavanyashyamchilukuri@gmail.com",
        "signerMobile" => "6304574550",
        "signatureType" => "AADHAARESIGN-OTP",
        "cancelBySigner" => false,
        "signerType" => "Mudra Jn",
        "uidLastFourDigits" => "8706",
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
        "successRedirectUrl" => "https://samfin.mannjal.com/success",
        "failureRedirectUrl" => "https://samfin.mannjal.com/failure",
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
            case DashWeb.Workflows.Esign.DocumentTypeConfig.type_from_extension(client_name) do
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

###########################################################
## Integration AST's
###########################################################

esign_actions_encoded = esign_actions_ast |> Macro.to_string() |> Base.encode64()
# KFS and Sanction Letter E-Sign AST
kfs_esign_actions_ast = quote do
  fn application, user ->

    alias Dash.Integrations
    alias Dash.Repo

    # Template configuration for merged document
    template_name = "Loan Docs.docx"
    workflow_name = "#{application.id}-#{template_name}"

    # Fetch workflow status for inline summary display
    {esign_status, workflow_details} =
      case Integrations.get_workflow_details_by_type_and_stub("esign", workflow_name) do
        %{details: details} -> {Map.get(details, "status", "NOT_STARTED"), details}
        _ -> {"NOT_STARTED", %{}}
      end

    contract_name = Map.get(workflow_details, "Document Type", "KFS and Sanction Letter")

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

    # Lender signers configuration
    lender_signers = [
      %{
        "signerName" => "Poshita Goyal",
        "signerEmail" => "poshitagoyal11@gmail.com",
        "signerMobile" => "8880683271",
        "signatureType" => "AADHAARESIGN-OTP",
        "cancelBySigner" => false,
        "signerType" => "Sammunati",
        "uidLastFourDigits" => "7824",
        "signatures" => [
          %{
            "pageNo" => [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 31, 39, 40],
            "signaturePosition" => ["customize"],
            "xCoordinate" => [64],
            "yCoordinate" => [60]
          }
        ]
      },
      %{
        "signerName" => "Chilukuri Lavanya",
        "signerEmail" => "lavanyashyamchilukuri@gmail.com",
        "signerMobile" => "6304574550",
        "signatureType" => "AADHAARESIGN-OTP",
        "cancelBySigner" => false,
        "signerType" => "Sammunati",
        "uidLastFourDigits" => "8706",
        "signatures" => [
          %{
            "pageNo" => [32],
            "signaturePosition" => ["customize"],
            "xCoordinate" => [69],
            "yCoordinate" => [200]
          },
          %{
            "pageNo" => [34],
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
    {applicant_signer, validation_errors} = case Enum.at(sorted_applicants, 0) do
      nil -> {nil, validation_errors}
      sp ->
        if Map.get(sp, :applicant_type) == "Applicant" do
          case create_signer.(sp, "applicant", 236, 60, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 33, 34, 35, 36, 37, 38, 39, 40]) do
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
          case create_signer.(sp, "co_applicant", 431, 80, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 33, 34, 35, 39, 40]) do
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
          case create_signer.(sp, "co_applicant", 435, 29, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 33, 34, 35, 39, 40]) do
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
      signedDocumentSplitConfig = %{
        "KFS" => [1,2,3,4,5],
        "Sanction Letter" => [6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40],
      }

      # Build contract details
      base_contract_details = %{
        "signerDetails" => signers,
        "contractName" => "KFS and Sanction Letter",
        "contractExecuterName" => "Sammunati",
        "successRedirectUrl" => "https://samfin.mannjal.com/esign/success",
        "failureRedirectUrl" => "https://samfin.mannjal.com/esign/failure",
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
            case DashWeb.Workflows.Esign.DocumentTypeConfig.type_from_extension(client_name) do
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
              id: "esign-workflow-#{application.id}-kfs-sl-#{Ecto.UUID.generate()}",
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
          ["text", "Manage E-Sign"],
          layout_content
        ]
      ]
    end
  end
end

kfs_esign_actions_encoded = kfs_esign_actions_ast |> Macro.to_string() |> Base.encode64()

scoreme_bsa_analysis_ast = quote do
    fn application, _user ->
      alias Dash.Integrations
      alias DashWeb.Workflows.ScoreMeBSA.ConfigHelpers
      alias Timex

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


stages = [
    ["Application Creation", []],

    ["Data Review and Approval", [
        [0, "review_basic_and _bureau_data**", "Review Basic Info and Bureau Data", "Lender operations team should review the extracted data and update details if required.", "validation", ["maker:role:maker_role"], [["Borrower Info", create_sole_prop_encoded], ["Family members Info", sole_prop_dependent_info_encoded], ["Loan Requirement", loan_requirements_encoded], ["KYC/KYB", complete_sp_kyc_encoded], ["Business Details", sole_prop_business_info_encoded], ["Business Address", sole_prop_office_address_encoded], ["Credit Information", sole_prop_credit_info_encoded], ["Existing Loans", sole_prop_existing_loans_encoded], ["Verification Details", sole_prop_verification_details_encoded], ["ITR & Financials", sole_prop_itr_financials_encoded], ["Assets", sole_prop_assets_encoded], ["Liabilities", sole_prop_liabilities_encoded], ["Business Credits ", sole_prop_banking_analysis_breakdowns_encoded], ["Kachha Bills", sole_prop_other_income_and_expenses_encoded], ["PD Income Assesment", sole_prop_income_sources_encoded]], [], "1d"],
        [1, "bank_statement_analysis**", "Bank Statement Analysis", "Capture bank account details for applicant and co-applicant and initiate bank statement analysis.", "assessment", ["maker:role:maker_role"], [["Banking Details", sole_prop_bank_info_encoded], ["Initiate BSA", scoreme_bsa_analysis_encoded], ["Banking Analysis", sole_prop_banking_analysis_encoded]], [], "1d"],
    ]],
    ["Business Rule Evaluation",[]]
]
uds = %{}


#udl modifications and filters
sole_proprietorship_udl =  DashWeb.SoleProprietorship.SoleProprietorshipLive.Utils.default_layout()
    |> Enum.map( fn
    ["name", _, t] -> ["name", "Name**", t]
    ["applicant_type" = a, _, t] -> [a, "Applicant Type**", t]
    ["dob" = a, _, t] -> [a, "DOB**", t]
    ["gender" = a, _, t] -> [a, "Gender**", ["options", ["Male", "Female", "Undisclosed"]]]
    ["mobile_number" = a, _, t] -> [a, "Mobile Number**", t]
    ["marital_status" = a, _, t] -> [a, "Marital Status**", ["options", ["Married", "Unmarried", "Separated", "Widowed"]]]
    ["email" = a, _, t] -> [a, "Email*", t]
    ["educational_qualification" = a, _, t] -> [a, "Educational Qualification*", ["options", ["Graduate", "High school", "Primary School"]]]
    ["relationship_with_applicant" = a, _, t] -> [a, "Relationship with Applicant*", ["options", ["Applicant", "Spouse", "Father", "Mother", "Father-in-law", "Mother-in-law", "Son", "Daughter", "Daughter-in-law", "Brother", "Brother-in-law", "Sister", "Sister-in-law"
    ]]]
    ["sole_proprietorship_family_info" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["period_of_stay" = f, _, t] -> [f, "Period of Stay (months)*", t]
         ["no_earning_members" = f, _, t] -> [f, "No of Earning Members**", t]
         ["no_of_dependents" = f, _, t] -> [f, "No of Dependents*", t]
         ["accomodation_type" = f, _, t] -> [f, "Accomodation Type/Owned By**", ["options", ["Applicant", "Co-Applicant", "Parents", "Siblings", "Relatives", "Rented"]]]
         x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
          "no_members",
          "rent_per_month"]
      end)
     ]
    ]
    ["current_address" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["address" = f, _, t] -> [f, "Address**", t]
         ["pincode" = f, _, t] -> [f, "Pincode**", t]
         ["city" = f, _, t] -> [f, "City**", t]
         ["district" = f, _, t] -> [f, "District**", t]
         ["state" = f, _, t] -> [f, "State**", t]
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
         ["address" = f, _, t] -> [f, "Address**", t]
         ["pincode" = f, _, t] -> [f, "Pincode**", t]
         ["city" = f, _, t] -> [f, "City**", t]
         ["district" = f, _, t] -> [f, "District**", t]
         ["state" = f, _, t] -> [f, "State**", t]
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
      "alternate_mobile_number", "nationality", "registration_date", "differently_abled", "father_name", "mother_name", "spouse_name", "profile_segment"]
  end)

  sole_proprietorship_Business_info_udl =  DashWeb.SoleProprietorship.BusinessInfoLive.Utils.default_layout()
  |> Enum.map( fn
    ["business_name"= f, _, t] -> [f, "Business Name**", t]
        ["years_in_business"= f, _, t] -> [f, "Years in Business*", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
      x not in [
      "number_of_employees", "office_type", "subprofile", "date_of_incorporation"]
  end)

  sole_proprietorship_credit_info_udl = DashWeb.SoleProprietorship.CreditInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["credit_bureau" = f, _, t] -> [f, "Credit Bureau**", t]
    ["credit_score" = f, _, t] -> [f, "Credit Score**", t]
    ["scored_score_date" = f, _, t] -> [f, "Scored Score Date**", t]
    x -> x
  end)

  sole_proprietorship_existing_loans_udl = DashWeb.SoleProprietorship.ExistingLoansLive.Utils.default_layout()
  |> Enum.map(fn
    ["loan_type" = f, _, t] -> [f, "Loan Type*", ["options", ["Personal Loan",	"Business Loan",	"Credit Card",	"Gold Loan", "Loan Against Property", "Home Loan", "TW Loan", "Car Loan", "Commercial Vehicle Loan", "Other Loan"]]]
    ["loan_amount" = f, _, t] -> [f, "Loan Amount*", t]
    ["monthly_obligations" = f, _, t] -> [f, "EMI/Monthly Obligations**", t]
    ["loan_status" = f, _, t] -> [f, "Loan Status*", ["options", ["Active", "Closed", "Overdue", "Partially Paid", "Fully Paid", "Defaulted", "Foreclosed", "Written Off", "Restructured"]]]
    ["overdue" = f, _, t] -> [f, "Overdue amount*", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
      x not in [
      "lender_name", "asset_classification", "dpd_over_30_in_12m", "dpd_over_90_in_36m", "loan_subtype", "dpd_over_60_in_12m", "dpd_over_90_in_12m", "ownership_type"]
  end)



  sole_proprietorship_bank_accounts_udl = DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.Utils.default_layout()
  |> Enum.map(fn
    ["account_number" = f, _, t] -> [f, "Account Number**", t]
    ["bank_name" = f, _, t] -> [f, "Bank Name**", t]
    ["comments_on_banking" = f, _, t] -> [f, "Comments on Banking Details*", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
      x not in [
     "account_age","ifsc_code", "account_balance"]
  end)

  sole_proprietorship_banking_analysis_udl = DashWeb.SoleProprietorship.SoleProprietorshipBankingAnalysisLive.Utils.default_layout()
  |> Enum.map(fn
    ["statement_from" = f, _, t] -> [f, "Statement From*", t]
    ["statement_to" = f, _, t] -> [f, "Statement To*", t]
    ["average_bank_balance" = f, _, t] -> [f, "Average Bank Balance**", t]
    ["sole_proprietorship_banking_debit" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
      ["no_of_debit_transactions" = f, _, t] -> [f, "No of Debit Transactions*", t]
      ["total_debits" = f, _, t] -> [f, "Total Debits*", t]
      ["loan_repayments_or_emis" = f, _, t] -> [f, "Total EMI Debits*", t]
      ["cash_withdrawals" = f, _, t] -> [f, "Cash Withdrawals*", t]
      ["interest_paid" = f, _, t] -> [f, "Interest Paid*", t]
      ["no_of_unique_emis" = f, _, t] -> [f, "No of Unique EMIs*", t]
      ["contra_debits" = f, _, t] -> [f, "MAB charges debited*", t]
      ["net_outflow" = f, _, t] -> [f, "Other bank charges debited*", t]
      x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
         "debit_for_investments"]
      end)
      ]
    ]
    ["sole_proprietorship_banking_credit" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
      ["no_of_credit_transactions" = f, _, t] -> [f, "No of Credit Transactions*", t]
      ["total_credits" = f, _, t] -> [f, "Total Credits*", t]
      ["interest_earned" = f, _, t] -> [f, "Interest Earned*", t]
      ["cash_deposits" = f, _, t] -> [f, "Cash Deposits*", t]
      ["credit_from_investments" = f, _, t] -> [f, "Credit from Investments*", t]
      x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
         "business_credits", "debit_reversals", "loan_disbursals", "non_business_credits", "contra_credits"]
      end)
      ]
    ]
    ["sole_proprietorship_hygiene_check" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
      ["no_of_emi_bounces" = f, _, t] -> [f, "No of EMI Bounces*", t]
      ["no_of_iw_cheque_returns" = f, _, t] -> [f, "No of IW Cheque Returns*", t]
      ["no_of_ow_cheque_returns" = f, _, t] -> [f, "No of OW Cheque Returns*", t]
      ["no_of_minimum_balance_charges" = f, _, t] -> [f, "No of Cheque issues*", t]
      x -> x
      end)
      |> Enum.filter(fn [x | _] ->
        x not in [
         "no_of_days_limits_overdrawn"]
      end)
     ]
    ]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
      x not in [
      "last_transaction_date", "cc_od_utilization"]
  end)

  sole_proprietorship_banking_debit_udl = DashWeb.SoleProprietorship.SoleProprietorshipBankingDebitLive.Utils.default_layout()
  |> Enum.map(fn
    ["total_debits" = f, _, t] -> [f, "Total Debits*", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
      x not in [
      "contra_debits","net_outflow"]
  end)

  sole_proprietorship_verification_details_udl = DashWeb.SoleProprietorship.VerificationDetailsLive.Utils.default_layout()
  |> Enum.map(fn
    ["type_of_verification" = f, _, t] -> [f, "Type of Verification**", t]
    ["place_of_verification" = f, _, t] -> [f, "Place of Verification**", t]
    ["verification_comments" = f, _, t] -> [f, "Business Description*", t]
    ["verification_by" = f, _, t] -> [f, "PD done by*", t]
    ["verified_vintage" = f, _, t] -> [f, "Residence Vintage (years)*", t]
    x -> x
  end)
  |> Enum.filter(fn [x | _] ->
    x not in [
      "address_pincode", "visit_at", "verification_on", "tpc_reference","visit_by","verification_by","name_of_person_contacted"]
  end)

  sole_proprietorship_other_income_and_expenses_udl = DashWeb.SoleProprietorship.SoleProprietorshipOtherIncomeAndExpensesLive.Utils.default_layout()
  |> Enum.map(fn
     ["income_source" = f, _, _t] -> [f, "Income Type", ["options", ["Rental", "Business", "Salary"]]]
       ["sole_proprietorship_business_expenses" = f, l, ["assoc", t]] -> [f, l,
     [ "assoc", t |> Enum.map(fn
         ["fixed_business_expense_per_month" = f, _, t] -> [f, "Other Business Expenses", t]
         x -> x
      end) ]
    ]

      ["sole_proprietorship_personal_expenses" = f, l, ["assoc", t]] -> [f, l,
      [ "assoc", t |> Enum.map(fn
          ["total_personal_expense" = f, _, t] -> [f, "Electricity for House", t]
          ["other_personal_expense_per_month" = f, _, t] -> [f, "Other Personal Expenses", t]
          ["house_rent_per_month" = f, _, t] -> [f, "House-hold Expenses", t]
          x -> x
       end) ]
     ]
          x -> x

  end)



  udl = %{
  "sole_proprietorships" => sole_proprietorship_udl,
  "sole_proprietorship_business_info" => sole_proprietorship_Business_info_udl,
  "sole_proprietorship_bank_accounts" => sole_proprietorship_bank_accounts_udl,
  "sole_proprietorship_banking_analysis" => sole_proprietorship_banking_analysis_udl,
  "sole_proprietorship_banking_debit" => sole_proprietorship_banking_debit_udl,
  "sole_proprietorship_credit_info" => sole_proprietorship_credit_info_udl,
  "sole_proprietorship_existing_loans" => sole_proprietorship_existing_loans_udl,
  "sole_proprietorship_verification_details" => sole_proprietorship_verification_details_udl,
  "sole_proprietorship_other_income_and_expenses" => sole_proprietorship_other_income_and_expenses_udl,
  }



#udf creations
 sole_proprietorship_credit_info = %{
  "sole_proprietorship_credit_info" => [
    %{"name" => "No of enquiries in last 6 months*", "type" => "number"},
    %{"name" => "No of enquiries in last 30 days*", "type" => "number"},
    %{"name" => "DOB as per Bureau*", "type" => "text"},
    %{"name" => "Name as per Bureau*", "type" => "text"},
    ]
 }




 sole_proprietorship_banking_analysis = %{
  "sole_proprietorship_banking_analysis" => [
    %{"name" => "Disbursements (No of credit entries)*", "type" => "number"},
    %{"name" => "Intra-bank transactions (credit amount)*", "type" => "number"},
    %{"name" => "Total high value transaction credit*", "type" => "number"},
    %{"name" => "No of unique customers*", "type" => "number"},
    %{"name" => "No of unique suppliers*", "type" => "number"},
    %{"name" => "Disbursements (Amount)*", "type" => "number"},
   ]
 }



 sole_proprietorship_verification_details = %{
  "sole_proprietorship_verification_details" => [
    %{"name" => "Furnishing**", "type" => "options", "prompt" => "Select the Furnishing", "options" => ["Fully Furnished", "Semi Furnished", "Non Furnished"]},
    %{"name" => "Distance from Branch**", "type" => "number"},
    %{"name" => "Traceability**", "type" => "options", "prompt" => "Select the Traceability", "options" => ["Very Easy", "Moderate to Easy", "Difficult to Moderate"]},
    %{"name" => "Population density / Residential location**", "type" => "text"},
    %{"name" => "Approach Road Type*", "type" => "text"},
    %{"name" => "Constructed Area of House**", "type" => "number"},
    %{"name" => "Area of land on which the house is built**", "type" => "number"},
    %{"name" => "Resi Built**", "type" => "text"},
    %{"name" => "Vehicle ownership**", "type" => "options", "prompt" => "Select the Vehicle Ownership", "options" => ["Car", "Tractor", "Commercial Vehicle", "Two Wheeler", "No Vehicle"]},
    %{"name" => "Value of Land/Property purchased in last 5 years**", "type" => "number"},
    %{"name" => "Value of Gold Purchased in last 5 years**", "type" => "number"},
    %{"name" => "Agriculture land holding**", "type" => "number"},
    %{"name" => "Value of residential house (land + building)**", "type" => "number"},
    %{"name" => "Business premises owned by*", "type" => "options", "prompt" => "Select the Business Premises Owned By", "options" => ["Applicant", "Co-Applicant", "Parents", "Siblings", "Relatives", "Rented"]},
    %{"name" => "Business vintage as per documents (years)*", "type" => "number"},
    %{"name" => "Business vintage as verified during PD (years)*", "type" => "number"},
  ]
 }

 sole_proprietorship_other_income_and_expenses = %{
  "sole_proprietorship_other_income_and_expenses" => [
    %{"name" => "Average Daily Sales*", "type" => "number"},
    %{"name" => "No of days working in a month*", "type" => "number"},
    %{"name" => "Average Monthly Purchases*", "type" => "number"},
    %{"name" => "Value of stock / inventories", "type" => "number"},
    %{"name" => "Value of receivables", "type" => "number"},
    %{"name" => "value of payables", "type" => "number"},
    %{"name" => "Other Income", "type" => "number"},
    %{"name" => "Recived in bank", "type" => "options", "prompt" => "Select the Recived in bank", "options" => ["Yes", "No"]},
    ]
 }

 sole_proprietorship_existing_loans = %{
  "sole_proprietorship_existing_loans" => [
    %{"name" => "Current DPD*", "type" => "number"},
    %{"name" => "Max DPD in L3M*", "type" => "number"},
    %{"name" => "Max DPD in L6M*", "type" => "number"},
    %{"name" => "Max DPD in L12M*", "type" => "number"},
    %{"name" => "Loan Ownership type*", "type" => "options", "prompt" => "Select the Loan Ownership Type", "options" => ["Individual", "Joint", "Company"]},
    %{"name" => "Loan entity name*", "type" => "options", "prompt" => "Select the Loan Entity Name", "options" => ["Unique", "Repeat"]},
    ]
  }

 loan_requirement = %{
  "loan_requirement" => [
    %{"name" => "Processing Fee (%)", "type" => "number"},
    %{"name" => "Sourcing Branch", "type" => "text"},
    %{"name" => "Sales Officer", "type" => "text"},
  ]
 }

udf = %{}
udf = Map.merge(udf, sole_proprietorship_verification_details)
udf = Map.merge(udf, sole_proprietorship_banking_analysis)
udf = Map.merge(udf, sole_proprietorship_credit_info)
udf = Map.merge(udf, sole_proprietorship_existing_loans)
udf = Map.merge(udf, sole_proprietorship_other_income_and_expenses)
udf = Map.merge(udf, loan_requirement)
