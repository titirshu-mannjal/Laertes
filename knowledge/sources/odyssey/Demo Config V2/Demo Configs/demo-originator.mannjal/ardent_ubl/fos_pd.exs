# Ardent UBL PD-only FOS
#
# This file intentionally exposes only the Verification Details action.
# Application intake, KYC/KYB, banking, financials, exports, and e-sign are
# handled through the API/JSON integrations and are not rendered here.

product_id = "cfe01fd2-dcc1-4d86-a449-5e2c0500b9ea"
document_tags = []
udf = %{}
udl = %{}
custom_messages = %{}

alias DashWeb.Components.Actions.CompoundFormComponent
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.VerificationDetails

verification_layout =
  Dash.SoleProprietorships.VerificationDetails.default_layout()
  |> Enum.filter(fn [field | _] ->
    field not in ["type_of_verification", "place_of_verification", "verification_on", "visit_by", "verification_by"]
  end)

# These are the verification UDFs declared by UBL_udc.exs. Keep them local to
# this FOS because FOS form rendering requires the schema at runtime.
verification_business_udf_defs = [
  %{"name" => "GST Registered", "type" => "options", "prompt" => "Select", "options" => ["Yes", "No"]},
  %{"name" => "Main Product", "type" => "text"},
  %{"name" => "Principal Manufacturer Reference Check", "type" => "options", "prompt" => "Applicable when Main Activity = Job Work", "options" => ["Yes", "No"]},
  %{"name" => "Business Ownership Document Name", "type" => "text"},
  %{"name" => "Business Started By - Relation", "type" => "text"},
  %{"name" => "Geographic Spread of Business", "type" => "options", "prompt" => "Select geographic spread", "options" => ["In the Locality", "Whole City", "Whole District", "Whole State", "Few States", "Pan India"]},
  %{"name" => "Investment in Plant and/or Machinery", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "PSL Proof Nature", "type" => "options", "prompt" => "Select PSL proof nature", "options" => ["Invoice", "Audited Financials", "CA Certification"]},
  %{"name" => "Business Facility Type", "type" => "options", "prompt" => "Select facility type", "options" => ["Tin Shed", "RCC Roofed", "Asbestos Roof", "In a Building", "Others"]},
  %{"name" => "Business / Shop Area", "type" => "options", "prompt" => "Select shop area", "options" => ["Slum", "Main Road", "Developed Market Area", "Colony", "Marketing Complex", "City Outskirts", "Others"]},
  %{"name" => "Shop Size", "type" => "number", "prompt" => "Size in feet"},
  %{"name" => "Business Area Status", "type" => "options", "prompt" => "Select status", "options" => ["Positive", "Negative"]},
  %{"name" => "Branch-to-Business Distance", "type" => "number", "prompt" => "Distance value"},
  %{"name" => "Stock Observed", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Receivables", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Creditors / Payables", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Average Monthly Sales", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Average Monthly Purchases", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Customer Business Margin", "type" => "number", "prompt" => "Percentage value"},
  %{"name" => "Turnover (Annual)", "type" => "number", "prompt" => "Annual amount in INR"},
  %{"name" => "Net Worth Apart from Business", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Business Transaction Type", "type" => "options", "prompt" => "Select transaction type", "options" => ["Cash", "Cheque/Card/Online", "Both"]},
  %{"name" => "Business Transaction Verified By", "type" => "options", "prompt" => "Select verification source", "options" => ["Sales/Purchase Invoice", "Register Book", "Diary Maintained (Khata)"]},
  %{"name" => "Supplier Reference Check", "type" => "options", "prompt" => "Select", "options" => ["Yes", "No"]},
  %{"name" => "Buyer Reference Check", "type" => "options", "prompt" => "Select", "options" => ["Yes", "No"]},
  %{"name" => "Asset Created", "type" => "text", "prompt" => "Free-text description of the asset"},
  %{"name" => "Amount Invested", "type" => "number", "prompt" => "Amount invested in INR"},
  %{"name" => "Proof Collected", "type" => "options", "prompt" => "Select", "options" => ["Yes", "No"]},
  %{"name" => "Branch-to-Collateral Distance", "type" => "number", "prompt" => "Distance value"},
  %{"name" => "Collateral Area Status", "type" => "options", "prompt" => "Select status", "options" => ["Positive", "Negative"]},
  %{"name" => "Collateral Area", "type" => "options", "prompt" => "Select collateral area", "options" => ["Slum", "Main Road", "Developed Market Area", "Colony", "Marketing Complex", "City Outskirts", "Others"]},
  %{"name" => "Collateral Condition", "type" => "options", "prompt" => "Select collateral condition", "options" => ["Tin Shed", "Asbestos Roof", "In a Building", "RCC Roofed", "Others"]}
]

sole_prop_verification_udf_defs = [
  %{"name" => "Verification Remarks", "type" => "textarea"},
  %{"name" => "Credit Manager Name*", "type" => "text"},
  %{"name" => "Credit Manager Mobile No*", "type" => "text"},
  %{"name" => "Branch Manager Name*", "type" => "text"},
  %{"name" => "Branch Manager Mobile No*", "type" => "text"}
] ++ verification_business_udf_defs

verification_udf_schema_for = fn entity ->
  case entity do
    %Dash.SoleProprietorships.SoleProprietorship{} -> sole_prop_verification_udf_defs
    _ -> verification_business_udf_defs
  end
end

verification_details_field = fn
  %Dash.SoleProprietorships.SoleProprietorship{} -> :sole_proprietorship_verification_details
  %Dash.Companies.Company{} -> :company_verification_details
  %Dash.PartnershipFirms.PartnershipFirm{} -> :partnership_firm_verification_details
  _ -> nil
end

entity_name = fn entity ->
  Map.get(entity, :name) || Map.get(entity, "name") || "Unnamed applicant"
end

entity_verification_tabs = fn application, current_user, entity ->
  field = verification_details_field.(entity)
  existing = if field, do: Map.get(entity, field, []) || [], else: []

  find_verification = fn kind ->
    Enum.find(existing, fn record ->
      type = Map.get(record, :type_of_verification)
      place = Map.get(record, :place_of_verification)

      case kind do
        :residence -> type in ["Residence", :Residence] or place in ["Residence", :Residence]
        :business ->
          type in ["Business", "Physical PD", "PhysicalPD", "Physical FI", "PhysicalFI", :PhysicalPD, :PhysicalFI] or
            place in ["Office", "Factory", :Office, :Factory]
      end
    end)
  end

  form_for = fn record, label ->
    [
      "live_component",
      %{
        id: "#{label}_verification_form_#{Map.get(entity, :id) || Map.get(entity, "id")}",
        module: CompoundFormComponent,
        application: application,
        current_user: current_user,
        container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
        save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
        save_button_text: "Save #{label} Verification",
        button_text: "Save #{label} Verification",
        title: "Save #{label} Verification",
        form_data: %{
          forms: [
            VerificationDetails.create_form_action(record,
              layout: verification_layout,
              udf_schema: verification_udf_schema_for.(entity)
            )
          ]
        }
      }
    ]
  end

  tabs = []

  tabs =
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} = sole_prop ->
        residence_record =
          find_verification.(:residence) ||
            %Dash.SoleProprietorships.VerificationDetails{
              sole_proprietorship_id: sole_prop.id,
              type_of_verification: "Residence"
            }

        residence_tab = [
          "residence_verification_#{sole_prop.id}",
          "Residence Verification",
          form_for.(residence_record, "Residence")
        ]

        if Map.get(sole_prop, :applicant_type) == "Applicant" do
          business_record =
            find_verification.(:business) ||
              %Dash.SoleProprietorships.VerificationDetails{
                sole_proprietorship_id: sole_prop.id,
                type_of_verification: "Business"
              }

          [residence_tab,
           ["business_verification_#{sole_prop.id}", "Business Verification", form_for.(business_record, "Business")]]
        else
          [residence_tab]
        end

      %Dash.Companies.Company{} = company ->
        business_record =
          find_verification.(:business) ||
            %Dash.Companies.VerificationDetails{
              company_id: company.id,
              type_of_verification: :PhysicalPD,
              place_of_verification: :Office
            }

        [["business_verification_#{company.id}", "Business Verification", form_for.(business_record, "Business")]]

      %Dash.PartnershipFirms.PartnershipFirm{} = partnership ->
        business_record =
          find_verification.(:business) ||
            %Dash.PartnershipFirms.VerificationDetails{
              partnership_firm_id: partnership.id,
              type_of_verification: "Physical PD",
              place_of_verification: "Office"
            }

        [["business_verification_#{partnership.id}", "Business Verification", form_for.(business_record, "Business")]]

      _ ->
        []
    end

  {entity_name.(entity), tabs}
end

verification_details_action = fn application, current_user ->
  entities =
    (Map.get(application, :sole_proprietorships) || []) ++
      (Map.get(application, :companies) || []) ++
      (Map.get(application, :partnership_firms) || [])

  tabs =
    entities
    |> Enum.sort_by(fn entity -> if Map.get(entity, :applicant_type) == "Applicant", do: 0, else: 1 end)
    |> Enum.flat_map(fn entity ->
      {name, entity_tabs} = entity_verification_tabs.(application, current_user, entity)
      Enum.map(entity_tabs, fn [stub, title, content] -> ["#{stub}_#{name}", title, content] end)
    end)

  content =
    if tabs == [] do
      ["text", "No applicants are available for verification."]
    else
      ["tabs", tabs]
    end

  [["verification_details", ["text", "Verification Details"], content]]
end

actions = fn application, current_user ->
  verification_details_action.(application, current_user)
end
