product_id = "8d0726b7-4c76-4c72-a61e-10fa148f04e4"

document_tags = [
  "PAN",
  "Aadhar",
  "Voter ID",
  "Driving License",
  "Passport",
  "Electricity Bill",
  "Telephone Bill",
  "Water Bill",
  "Broadband Bill",
  "Gas Bill",
  "Photo",
  "Consent Letter",
  "Udyam",
  "GST Certificate",
  "Alternate Business Proof",
  "CPV",
  # Existing docs (ensure no duplicates)
  "Ownership Proof",
  "Property Docs",
  "Business Photos",
  "Residence Photos",
  "Bank Statement",
  "Income Proof",
  # "Last 3 Months Payslip",
  "Dual Name Affidavit",
  "Dual DOB Affidavit",
  "Dual Address Affidavit",
  "Dual Signature Affidavit",
  "Other Affidavit"
]
|> Enum.uniq() # Ensure uniqueness



sole_proprietorship_udf = %{
  "sole_proprietorship" => [
    %{"name" => "dual_name_affidavit_required", "type" => "boolean"},
    %{"name" => "dual_dob_affidavit_required", "type" => "boolean"},
    %{"name" => "dual_address_affidavit_required", "type" => "boolean"},
    %{"name" => "dual_signature_affidavit_required", "type" => "boolean"},
    %{"name" => "other_affidavit_required", "type" => "boolean"}
  ]
}

udf = %{}

applications_udf = %{
  "application" => [
    %{ "name" => "Requested Loan Amount", "type" => "text"},
    %{ "name" => "LSP/BC Partner", "type" => "options", "prompt" => "Select Product", "options" => ["UBL", "Micro LAP/LAP", "SCF"]},
   ]
}

udf = Map.merge(udf, sole_proprietorship_udf)
udf = Map.merge(udf, applications_udf)



actions = []

mask_account_number = fn value ->
  value = if is_nil(value), do: "", else: to_string(value)
  cond do
    value in ["", "N/A"] -> "N/A"
    String.length(value) <= 4 -> String.duplicate("*", String.length(value))
    true -> "****" <> String.slice(value, -4, 4)
  end
end

######################################################################
#                         condition checks                             #
######################################################################

max_applicants_allowed = 4
min_applicants_required = 2
female_applicants_relationship_list = ["Mother", "Wife", "Daughter", "Sister"]
mandatory_kyc_document_types = ["PAN", "Aadhar"]
optional_kyc_document_types = ["Voter ID", "Driving License", "Passport"]

# New Constants
core_kyc_document_types = ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport"]
min_kyc_docs_required = 2

alias DashWeb.Components.Actions.ChecklistActionTemplate
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.ApplicantWithoutBureau
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.KycInfo
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.VerificationDetails
alias DashWeb.Components.Actions.PropertyInfoActionTemplate
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.BankAccount
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.BankingAnalysis
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.ITRAndFinancials
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.OtherIncomeAndExpenses

######################################################################
#                    Entity Collection Helpers                      #
######################################################################

# Get all entities from application
get_all_entities = fn application ->
  sole_props = Map.get(application, :sole_proprietorships, [])
  companies = Map.get(application, :companies, [])
  partnership_firms = Map.get(application, :partnership_firms, [])
  sole_props ++ companies ++ partnership_firms
end

# Get entity type display name using pattern matching
get_entity_type_display = fn
  %Dash.SoleProprietorships.SoleProprietorship{} -> "Sole Proprietorship"
  %Dash.Companies.Company{} -> "Company"
  %Dash.PartnershipFirms.PartnershipFirm{} -> "Partnership Firm"
  _ -> "Unknown"
end

# Get entity-specific field names using pattern matching
get_kyc_info_field = fn
  %Dash.SoleProprietorships.SoleProprietorship{} -> :sole_proprietorship_kyc_info
  %Dash.Companies.Company{} -> :company_kyc_info
  %Dash.PartnershipFirms.PartnershipFirm{} -> :partnership_firm_kyc_info
end

get_financial_info_field = fn
  %Dash.SoleProprietorships.SoleProprietorship{} -> :sole_proprietorship_financial_info
  %Dash.Companies.Company{} -> :company_financial_info
  %Dash.PartnershipFirms.PartnershipFirm{} -> :partnership_firm_financial_info
end

get_verification_details_field = fn
  %Dash.SoleProprietorships.SoleProprietorship{} -> :sole_proprietorship_verification_details
  %Dash.Companies.Company{} -> :company_verification_details
  %Dash.PartnershipFirms.PartnershipFirm{} -> :partnership_firm_verification_details
end

get_bank_accounts_field = fn
  %Dash.SoleProprietorships.SoleProprietorship{} -> :sole_proprietorship_bank_accounts
  %Dash.Companies.Company{} -> :company_bank_accounts
  %Dash.PartnershipFirms.PartnershipFirm{} -> :partnership_firm_bank_accounts
end

get_itr_and_financials_field = fn
  %Dash.SoleProprietorships.SoleProprietorship{} -> :sole_proprietorship_itr_and_financials
  %Dash.Companies.Company{} -> :company_itr_and_financials
  %Dash.PartnershipFirms.PartnershipFirm{} -> :partnership_firm_itr_and_financials
end

get_other_income_and_expenses_field = fn
  %Dash.SoleProprietorships.SoleProprietorship{} -> :sole_proprietorship_other_income_and_expenses
  %Dash.PartnershipFirms.PartnershipFirm{} -> :partnership_firm_other_income_and_expenses
end

######################################################################
#                         Helper Functions                           #
######################################################################

# --- UI Helpers ---
# Helper to add mandatory field styling
mandatory_field_class = "border-l-4 border-red-500 bg-red-50 focus:bg-white focus:border-red-600"
mandatory_label = fn label -> "#{label} *" end

# Relationship options for relationship_with_applicant field
relationship_options = ["Self", "Husband", "Wife", "Father", "Mother", "Father-in-law", "Mother-in-law", "Son", "Daughter", "Daughter-in-law", "Brother", "Brother-in-law", "Sister", "Sister-in-law", "Nephew", "Niece", "Uncle", "Aunt", "GrandFather", "GrandMother"]
|> Enum.reject(fn opt -> opt == "Spouse" end)  # Remove "Spouse"
|> Enum.uniq()  # Ensure uniqueness

check_list_action = fn check_result, text ->
  [
    "multi",
    [
      ["text", if(check_result, do: "✅", else: "❌")],
      ["text", text]
    ],
    [class: "flex flex-row items-center gap-2"]
  ]
end

# --- Logic Checks ---
get_kyc_document_from_entity = fn entity, type ->
  kyc_info_field = get_kyc_info_field.(entity)
  Map.get(entity, kyc_info_field, [])
  |> Enum.find(fn kyc_info ->
    Map.get(kyc_info, :document_type) == type and Map.get(kyc_info, :attachments) not in [nil, %{}]
  end)
end

get_uploaded_core_kyc_count = fn entity ->
  # Get all KYC documents using pattern matching
  kyc_info_field = get_kyc_info_field.(entity)
  kyc_docs = Map.get(entity, kyc_info_field, [])

  # Count documents that are uploaded (have attachments)
  # Check each core document type
  pan_uploaded = Enum.any?(kyc_docs, fn kyc_info ->
    Map.get(kyc_info, :document_type, "") == "PAN" and
    Map.get(kyc_info, :attachments, %{}) != %{}
  end)

  aadhaar_uploaded = Enum.any?(kyc_docs, fn kyc_info ->
    Map.get(kyc_info, :document_type, "") == "Aadhar" and
    Map.get(kyc_info, :attachments, %{}) != %{}
  end)

  # Count uploaded mandatory documents
  uploaded_count = [pan_uploaded, aadhaar_uploaded]
  |> Enum.count(fn uploaded -> uploaded end)

  uploaded_count
end

check_min_kyc_docs_present = fn entity, min_count ->
  get_uploaded_core_kyc_count.(entity) >= min_count
end

check_kyb_doc_present = fn entity, doc_type ->
  # Reuses the same logic as get_kyc_document_from_entity
  kyc_info_field = get_kyc_info_field.(entity)
  Map.get(entity, kyc_info_field, [])
  |> Enum.find(fn kyc_info ->
    Map.get(kyc_info, :document_type) == doc_type and Map.get(kyc_info, :attachments) not in [nil, %{}]
  end) != nil
end

check_udyam_present = fn applicant -> check_kyb_doc_present.(applicant, "Udyam") end
# check_gst_present = fn applicant -> check_kyb_doc_present.(applicant, "GST Certificate") end
# check_alt_proof_present = fn applicant -> check_kyb_doc_present.(applicant, "Alternate Business Proof") end
check_cpv_present = fn applicant -> check_kyb_doc_present.(applicant, "CPV") end
check_ownership_proof_present = fn applicant -> check_kyb_doc_present.(applicant, "Ownership Proof") end

# Validation helpers for documents that require verification flags within KYC info
check_cpv_verified = fn entity ->
  kyc_info_field = get_kyc_info_field.(entity)
  Map.get(entity, kyc_info_field, [])
  |> Enum.any?(fn kyc_info ->
    Map.get(kyc_info, :document_type, "") == "CPV" and
    Map.get(kyc_info, :attachments, %{}) != %{} and
    Map.get(kyc_info, :verification_status, "") == "Yes"
  end)
end

check_ownership_proof_verified = fn entity ->
  kyc_info_field = get_kyc_info_field.(entity)
  Map.get(entity, kyc_info_field, [])
  |> Enum.any?(fn kyc_info ->
    Map.get(kyc_info, :document_type, "") == "Ownership Proof" and
    Map.get(kyc_info, :attachments, %{}) != %{} and
    Map.get(kyc_info, :verification_status, "") == "Yes"
  end)
end

# Document Checklist Helper Functions (application-aware)
check_document_uploaded_impl = fn entity, document_type, application ->
  cond do
    # KYC and KYB documents typically live under entity-specific kyc_info
    document_type in ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport",
                      "Udyam", # "GST Certificate", "Alternate Business Proof",
                      "CPV", "Ownership Proof",
                      "Dual Name Affidavit", "Dual DOB Affidavit", "Dual Address Affidavit",
                      "Dual Signature Affidavit", "Other Affidavit"] ->
      kyc_info_field = get_kyc_info_field.(entity)
      kyc_info_list = Map.get(entity, kyc_info_field, [])
      Enum.any?(kyc_info_list, fn kyc_info ->
        doc_type = Map.get(kyc_info, :document_type)
        attachments = Map.get(kyc_info, :attachments)
        doc_type == document_type and attachments not in [nil, %{}]
      end)

    # Banking documents are stored in entity-specific bank_accounts -> banking_analysis
    # Require at least one statement for each bank account
    document_type == "Bank Statement" ->
      financial_info_field = get_financial_info_field.(entity)
      financial_info = Map.get(entity, financial_info_field, %{})
      bank_accounts_field = get_bank_accounts_field.(entity)
      bank_accounts = Map.get(financial_info, bank_accounts_field, [])
      # If no bank accounts exist, return false
      if length(bank_accounts) == 0 do
        false
      else
        # Check that ALL bank accounts have at least one statement
        Enum.all?(bank_accounts, fn bank_account ->
          # Check banking_analysis entries for attachments
          banking_analysis_list = case entity do
            %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(bank_account, :sole_proprietorship_banking_analysis, [])
            %Dash.Companies.Company{} -> Map.get(bank_account, :company_banking_analysis, [])
            %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(bank_account, :partnership_firm_banking_analysis, [])
            _ -> []
          end
          # At least one banking_analysis entry must have attachments
          Enum.any?(banking_analysis_list || [], fn banking_analysis ->
            attachments = Map.get(banking_analysis, :attachments)
            attachments not in [nil, %{}]
          end)
        end)
      end

    # Income documents are stored in entity-specific itr_and_financials
    document_type in ["Income Proof"] -> # "Last 3 Months Payslip"
      financial_info_field = get_financial_info_field.(entity)
      financial_info = Map.get(entity, financial_info_field, %{})
      itr_field = get_itr_and_financials_field.(entity)
      itr_financials = Map.get(financial_info, itr_field, [])
      Enum.any?(itr_financials, fn itr_financial ->
        attachments = Map.get(itr_financial, :attachments)
        attachments not in [nil, %{}]
      end)

    # Property/Business photos may be stored at application level
    document_type in ["Property Docs", "Residence Photos", "Business Photos"] ->
      if application do
        property_info = case Map.get(application, :property_info, []) do
          [first | _] -> first
          [] -> %{}
        end
        attachments = Map.get(property_info, :attachments, %{})
        Map.has_key?(attachments, document_type) and map_size(Map.get(attachments, document_type, %{})) > 0
      else
        # Fallback: check entity-level collections if application not provided
        case document_type do
          "Business Photos" ->
            # Business info field varies by entity type - for now check if field exists
            business_info = case entity do
              %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(entity, :sole_proprietorship_business_info, [])
              %Dash.Companies.Company{} -> Map.get(entity, :company_business_info, [])
              %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(entity, :partnership_firm_business_info, [])
              _ -> []
            end
            Enum.any?(business_info, fn business ->
              attachments = Map.get(business, :attachments)
              attachments not in [nil, %{}]
            end)
          _ ->
            # Property info field varies by entity type
            property_info = case entity do
              %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(entity, :sole_proprietorship_property_info, [])
              _ -> []
            end
            Enum.any?(property_info, fn property ->
              attachments = Map.get(property, :attachments)
              attachments not in [nil, %{}]
            end)
        end
      end

    # Default fallback - check KYC info
    true ->
      kyc_info_field = get_kyc_info_field.(entity)
      kyc_info_list = Map.get(entity, kyc_info_field, [])
      Enum.any?(kyc_info_list, fn kyc_info ->
        doc_type = Map.get(kyc_info, :document_type)
        attachments = Map.get(kyc_info, :attachments)
        doc_type == document_type and attachments not in [nil, %{}]
      end)
  end
end

# Public alias to keep call-sites simple
check_document_uploaded = check_document_uploaded_impl

# Document categorization (ordered list to maintain sequence)
document_categories = [
  {"KYC (Know Your Customer – Personal Identity Proof)", [
    "PAN", "Aadhar", "Voter ID", "Driving License", "Passport"
  ]},
  {"KYB (Know Your Business – Business Proof)", [
    "Udyam", # "Alternate Business Proof",
    "CPV", "Ownership Proof"
  ]},
  {"Income Documents", [
    "Bank Statement", "Income Proof" # , "Last 3 Months Payslip"
  ]},
  {"Property Documents", [
    "Ownership Proof", "Property Docs", "Residence Photos"
  ]},
  {"Business Documents", [
    "Business Photos"
  ]},
  {"Affidavits", [
    "Dual Name Affidavit", "Dual DOB Affidavit", "Dual Address Affidavit",
    "Dual Signature Affidavit", "Other Affidavit"
  ]}
]

# Get KYC documents status with special logic
get_kyc_documents_status = fn entity ->
  kyc_docs = ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport"]

  # Check which KYC documents are uploaded
  uploaded_kyc_docs = Enum.filter(kyc_docs, fn doc_type ->
    check_document_uploaded.(entity, doc_type, nil)
  end)

  # Only show up to 2 uploaded KYC documents (take first 2 uploaded)
  available_kyc_docs = Enum.take(uploaded_kyc_docs, 2)

  # Create status map with the first 2 uploaded KYC documents
  status_map = Enum.reduce(available_kyc_docs, %{}, fn doc_type, acc ->
    Map.put(acc, doc_type, "Available")
  end)

  # Return only the documents that should be shown:
  # - Up to 2 uploaded KYC documents
  # - Other KYC documents that are not uploaded are not included in the map
  status_map
end

# Get document status for non-KYC documents
get_document_status = fn entity, document_type, application ->
  if check_document_uploaded.(entity, document_type, application) do
    "Available"
  else
    "Not Available"
  end
end

# Get affidavit requirement status based on manual checkbox selection
get_affidavit_requirement = fn entity, affidavit_type ->
  udf = Map.get(entity, :udfd, %{}) || %{}
  is_required = case affidavit_type do
    "Dual Name Affidavit" -> Map.get(udf, "dual_name_affidavit_required", false)
    "Dual DOB Affidavit" -> Map.get(udf, "dual_dob_affidavit_required", false)
    "Dual Address Affidavit" -> Map.get(udf, "dual_address_affidavit_required", false)
    "Dual Signature Affidavit" -> Map.get(udf, "dual_signature_affidavit_required", false)
    "Other Affidavit" -> Map.get(udf, "other_affidavit_required", false)
    _ -> false
  end

  if is_required, do: "Mandatory", else: "Non-Mandatory"
end

# Get enhanced affidavit status (Available/Not Available + Mandatory/Non-Mandatory)
get_affidavit_status = fn entity, affidavit_type ->
  is_uploaded = check_document_uploaded.(entity, affidavit_type, nil)
  requirement = get_affidavit_requirement.(entity, affidavit_type)

  status = if is_uploaded, do: "Available", else: "Not Available"
  if requirement == "Mandatory" do
    "#{status} (#{requirement})"
  else
    "#{status} (#{requirement})"
  end
end

generate_document_checklist_tables = fn application, categories ->
  all_entities = get_all_entities.(application)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first, followed by Co-Applicants
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      # Return 0 for "Applicant" so it appears first, 1 for others (Co-Applicant)
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    # Create headers with entity names and types (using sorted list)
    headers = ["Document Type"] ++
              Enum.map(sorted_entities, fn entity ->
                entity_type = get_entity_type_display.(entity)
                entity_name = Map.get(entity, :name, "Unknown")
                applicant_type = Map.get(entity, :applicant_type, "Unknown")
                "#{entity_name} (#{entity_type} - #{applicant_type})"
              end)

    # Generate all rows for single table
    all_rows = Enum.flat_map(categories, fn {category_name, document_types} ->
      # Add category header row - make all category headers bold
      formatted_category_name = ["text", category_name, [class: "font-bold"]]

      category_header = [formatted_category_name] ++
                       List.duplicate([""], length(sorted_entities))

        # Generate rows for documents in this category
        document_rows = Enum.map(document_types, fn document_type ->
          # Check if any entity has this document uploaded
          should_show_document = cond do
            # Special handling for KYC documents - show if any entity has uploaded it
            document_type in ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport"] ->
              # For KYC docs, show if any entity has uploaded it
              Enum.any?(sorted_entities, fn entity ->
                check_document_uploaded.(entity, document_type, application)
              end)
            # Special handling for affidavit documents - only show if any entity has uploaded it
            document_type in ["Dual Name Affidavit", "Dual DOB Affidavit", "Dual Address Affidavit", "Dual Signature Affidavit", "Other Affidavit"] ->
              Enum.any?(sorted_entities, fn entity ->
                check_document_uploaded.(entity, document_type, application)
              end)
            # Application-level documents (Property/Residence/Business Photos)
            document_type in ["Property Docs", "Residence Photos", "Business Photos"] ->
              check_document_uploaded.(
                case sorted_entities do
                  [first | _] -> first
                  [] -> %{}
                end,
                document_type,
                application
              )
            # Regular handling for other documents - always show them
            true ->
              true
          end

        if should_show_document do
          # Get status for each entity
          entity_statuses = Enum.map(sorted_entities, fn entity ->
            # Check if this is a co-applicant (not the primary applicant)
            is_co_applicant = Map.get(entity, :applicant_type, "") != "Applicant"

            status = cond do
              # Special handling for KYC documents - all entities need these
              document_type in ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport"] ->
                if check_document_uploaded.(entity, document_type, application) do
                  "Available"
                else
                  "Not Available"
                end
              # Special handling for affidavit documents - only show if uploaded
              document_type in ["Dual Name Affidavit", "Dual DOB Affidavit", "Dual Address Affidavit", "Dual Signature Affidavit", "Other Affidavit"] ->
                if check_document_uploaded.(entity, document_type, application) do
                  "Available"
                else
                  nil  # This will be filtered out since we only show uploaded affidavits
                end
              # Application-level documents - same status for all
              document_type in ["Property Docs", "Residence Photos", "Business Photos"] ->
                if check_document_uploaded.(entity, document_type, application) do
                  "Available"
                else
                  "Not Available"
                end
              # Regular handling for other documents - only required for primary applicant
              true ->
                if is_co_applicant do
                  # For co-applicants, check if document is actually uploaded
                  if check_document_uploaded.(entity, document_type, application) do
                    "Available"
                  else
                    "Not Applicable"
                  end
                else
                  get_document_status.(entity, document_type, application)
                end
            end

            # Show the status for all documents
            if status do
              if String.starts_with?(status, "Available") do
                ["text", "✅ #{status}"]
              else
                if status == "Not Applicable" do
                  ["text", "➖ #{status}"]
                else
                  ["text", "❌ #{status}"]
                end
              end
            else
              # This shouldn't happen with current logic, but just in case
              ["text", "—"]
            end
          end)

          [["text", "• #{document_type}"]] ++ entity_statuses
        else
          # Don't show this document row at all
          nil
        end
      end)

      # Filter out nil rows (documents that shouldn't be shown)
      document_rows = Enum.filter(document_rows, fn row -> row != nil end)

      # Only add category if it has documents to show
      if length(document_rows) > 0 do
        [category_header] ++ document_rows
      else
        []
      end
    end)

    ["table", ["Document Checklist", [headers | all_rows]]]
  else
    [["text", "No applicants found. Please add applicants first to view document checklist."]]
  end
end

# Check mandatory entity fields
check_mandatory_fields = fn entity ->
  name_check = Map.get(entity, :name) not in [nil, ""]
#  father_name_check = Map.get(entity, :father_name) not in [nil, ""]
  # DOB and current_address only exist for SoleProprietorship
  {dob_check, address_check, pincode_check} = case entity do
    %Dash.SoleProprietorships.SoleProprietorship{} ->
      dob = Map.get(entity, :dob) not in [nil, ""]
      addr = Map.get(entity, :current_address) not in [nil, %{}]
      pincode_value = Map.get(entity, :current_address, %{}) |> Map.get(:pincode)
      pin = pincode_value not in [nil, ""]
      {dob, addr, pin}
    # Company and PartnershipFirm do NOT have current_address or dob
    _ -> {true, true, true}
  end
  mobile_check = Map.get(entity, :mobile_number) not in [nil, ""]

  # Check for PAN and Aadhaar numbers in document_uid field (not requiring document upload)
  kyc_info_field = get_kyc_info_field.(entity)
  pan_check = Map.get(entity, kyc_info_field, [])
  |> Enum.any?(fn kyc_info ->
    Map.get(kyc_info, :document_type) == "PAN" and Map.get(kyc_info, :document_uid) not in [nil, ""]
  end)

  aadhaar_check = Map.get(entity, kyc_info_field, [])
  |> Enum.any?(fn kyc_info ->
    Map.get(kyc_info, :document_type) == "Aadhar" and Map.get(kyc_info, :document_uid) not in [nil, ""]
  end)

  [
    ["Name", name_check],
#    ["Father's Name", father_name_check],
    ["Date of Birth", dob_check],
    ["PAN Number", pan_check],
    ["Aadhaar Number", aadhaar_check],
    ["Address", address_check],
    ["PIN Code", pincode_check],
    ["Mobile Number", mobile_check]
  ]
end

# Check if female family member requirement is met
check_female_family_member = fn application ->
  all_entities = get_all_entities.(application)

  if length(all_entities) == 0 do
    false
  else
    # Helper to check if gender is female (handles various formats)
    is_female_gender = fn gender ->
      gender_str = if is_binary(gender), do: String.trim(String.downcase(gender)), else: ""
      gender_str in ["female", "f", "fem"]
    end

    # Check if primary applicant is female (only sole proprietorships have gender)
    primary_applicant = Enum.find(all_entities, fn entity ->
      Map.get(entity, :applicant_type, "") == "Applicant"
    end)

    primary_is_female = if primary_applicant do
      case primary_applicant do
        %Dash.SoleProprietorships.SoleProprietorship{} ->
          gender = Map.get(primary_applicant, :gender, "")
          is_female_gender.(gender)
        _ -> false  # Companies and partnership firms don't have gender
      end
    else
      false
    end

    # Check if any co-applicant is female with valid relationship (only sole proprietorships)
    co_applicant_is_female = Enum.any?(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type != "Applicant" do
        case entity do
          %Dash.SoleProprietorships.SoleProprietorship{} ->
            gender = Map.get(entity, :gender, "")
            relationship = Map.get(entity, :relationship_with_applicant, "")
            is_female = is_female_gender.(gender)
            has_valid_relationship = relationship in female_applicants_relationship_list
            is_female and has_valid_relationship
          _ -> false  # Companies and partnership firms don't have gender
        end
      else
        false
      end
    end)

    primary_is_female or co_applicant_is_female
  end
end

# Check if mandatory KYC documents are uploaded for all entities
check_mandatory_kyc_documents = fn application ->
  all_entities = get_all_entities.(application)

  if length(all_entities) == 0 do
    false
  else
    # Helper to check if attachments exist and are not empty
    has_attachments = fn attachments ->
      cond do
        is_nil(attachments) -> false
        attachments == %{} -> false
        is_map(attachments) -> map_size(attachments) > 0
        true -> false
      end
    end

    # Check if all entities have PAN and Aadhar uploaded (with attachments)
    all_entities_have_kyc = Enum.all?(all_entities, fn entity ->
      kyc_info_field = get_kyc_info_field.(entity)
      kyc_docs = Map.get(entity, kyc_info_field, [])

      pan_uploaded = Enum.any?(kyc_docs, fn kyc_info ->
        Map.get(kyc_info, :document_type, "") == "PAN" and
        has_attachments.(Map.get(kyc_info, :attachments))
      end)

      aadhar_uploaded = Enum.any?(kyc_docs, fn kyc_info ->
        Map.get(kyc_info, :document_type, "") == "Aadhar" and
        has_attachments.(Map.get(kyc_info, :attachments))
      end)

      pan_uploaded and aadhar_uploaded
    end)

    all_entities_have_kyc
  end
end

get_loan_amount_rupees = fn application ->
  loan_requirement = Map.get(application, :loan_requirement) || %{}
  applied_loan_amount = Map.get(loan_requirement, :applied_loan_amount) || %{amount: 0}
  Map.get(applied_loan_amount, :amount, 0) / 100
end

check_coapplicant_present = fn application ->
  get_all_entities.(application)
  |> Enum.any?(fn entity -> Map.get(entity, :applicant_type, "") == "Co-Applicant" end)
end

check_primary_kyb_doc = fn application, doc_type ->
  primary =
    get_all_entities.(application)
    |> Enum.find(fn entity -> Map.get(entity, :applicant_type, "") == "Applicant" end)

  if primary do
    kyc_info_field = get_kyc_info_field.(primary)
    Map.get(primary, kyc_info_field, [])
    |> Enum.any?(fn kyc_info ->
      Map.get(kyc_info, :document_type, "") == doc_type and
        Map.get(kyc_info, :attachments, %{}) != %{}
    end)
  else
    false
  end
end

check_property_uploaded = fn application ->
  case Map.get(application, :property_info, []) do
    [first | _] -> Map.get(first, :attachments, %{}) != %{}
    [] -> false
  end
end

check_itr_present = fn application ->
  Enum.any?(get_all_entities.(application), fn entity ->
    financial_info =
      case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(entity, :sole_proprietorship_financial_info)
        %Dash.Companies.Company{} -> Map.get(entity, :company_financial_info)
        %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(entity, :partnership_firm_financial_info)
      end

    itr_list =
      if financial_info do
        case entity do
          %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(financial_info, :sole_proprietorship_itr_and_financials, [])
          %Dash.Companies.Company{} -> Map.get(financial_info, :company_itr_and_financials, [])
          %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(financial_info, :partnership_firm_itr_and_financials, [])
        end
      else
        []
      end

    length(itr_list || []) > 0
  end)
end

sum_average_bank_balance = fn application ->
  Enum.reduce(get_all_entities.(application), 0, fn entity, acc ->
    financial_info =
      case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(entity, :sole_proprietorship_financial_info)
        %Dash.Companies.Company{} -> Map.get(entity, :company_financial_info)
        %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(entity, :partnership_firm_financial_info)
      end

    entity_sum =
      if financial_info do
        bank_accounts =
          case entity do
            %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(financial_info, :sole_proprietorship_bank_accounts, [])
            %Dash.Companies.Company{} -> Map.get(financial_info, :company_bank_accounts, [])
            %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(financial_info, :partnership_firm_bank_accounts, [])
          end

        Enum.reduce(bank_accounts || [], 0, fn ba, ba_acc ->
          (Map.get(ba, :average_balance, 0) || 0) + ba_acc
        end)
      else
        0
      end

    acc + entity_sum
  end)
end

has_bank_account_with_statements = fn application ->
  Enum.any?(get_all_entities.(application), fn entity ->
    financial_info =
      case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(entity, :sole_proprietorship_financial_info)
        %Dash.Companies.Company{} -> Map.get(entity, :company_financial_info)
        %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(entity, :partnership_firm_financial_info)
      end

    if financial_info do
      bank_accounts =
        case entity do
          %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(financial_info, :sole_proprietorship_bank_accounts, [])
          %Dash.Companies.Company{} -> Map.get(financial_info, :company_bank_accounts, [])
          %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(financial_info, :partnership_firm_bank_accounts, [])
        end

      Enum.any?(bank_accounts || [], fn ba ->
        analysis_list =
          case entity do
            %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(ba, :sole_proprietorship_banking_analysis, [])
            %Dash.Companies.Company{} -> Map.get(ba, :company_banking_analysis, [])
            %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(ba, :partnership_firm_banking_analysis, [])
          end

        length(analysis_list || []) > 0
      end)
    else
      false
    end
  end)
end

check_bounce_policy_ubl = fn application ->
  Enum.all?(get_all_entities.(application), fn entity ->
    financial_info =
      case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(entity, :sole_proprietorship_financial_info)
        _ -> nil
      end

    if financial_info do
      bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, [])

      if length(bank_accounts || []) == 0 do
        true
      else
        Enum.all?(bank_accounts, fn ba ->
          bounces_6m = Map.get(ba, :emi_bounces_in_6m, 0) || 0
          bounces_12m = Map.get(ba, :emi_bounces_in_12m, Map.get(ba, :emi_bounces, 0)) || 0
          bounces_6m == 0 and bounces_12m <= 3
        end)
      end
    else
      true
    end
  end)
end

check_verification_present = fn application, verification_type ->
  Enum.any?(get_all_entities.(application), fn entity ->
    verification_details_field = get_verification_details_field.(entity)
    Map.get(entity, verification_details_field, [])
    |> Enum.any?(fn vd -> Map.get(vd, :type_of_verification) == verification_type end)
  end)
end

has_any_bank_account = fn application ->
  Enum.any?(get_all_entities.(application), fn entity ->
    financial_info =
      case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(entity, :sole_proprietorship_financial_info)
        %Dash.Companies.Company{} -> Map.get(entity, :company_financial_info)
        %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(entity, :partnership_firm_financial_info)
      end

    if financial_info do
      bank_accounts =
        case entity do
          %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(financial_info, :sole_proprietorship_bank_accounts, [])
          %Dash.Companies.Company{} -> Map.get(financial_info, :company_bank_accounts, [])
          %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(financial_info, :partnership_firm_bank_accounts, [])
        end

      length(bank_accounts || []) > 0
    else
      false
    end
  end)
end

check_other_income_present = fn application ->
  Enum.any?(get_all_entities.(application), fn entity ->
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        fi = Map.get(entity, :sole_proprietorship_financial_info)
        fi && length(Map.get(fi, :sole_proprietorship_other_income_and_expenses, []) || []) > 0
      %Dash.PartnershipFirms.PartnershipFirm{} ->
        fi = Map.get(entity, :partnership_firm_financial_info)
        fi && length(Map.get(fi, :partnership_firm_other_income_and_expenses, []) || []) > 0
      _ ->
        false
    end
  end)
end

applicant_ubl_summary = fn application, user ->
  applicant_count = length(get_all_entities.(application))
  [
    "multi",
    [
      check_list_action.(applicant_count >= min_applicants_required, "At least #{min_applicants_required} applicants required"),
      check_list_action.(check_female_family_member.(application), "One applicant should be a female family member (Mother, Wife, Daughter, Sister) or the applicant herself"),
      check_list_action.(check_mandatory_kyc_documents.(application), "Mandatory KYC documents (PAN, Aadhar) should be uploaded for all applicants"),
      check_list_action.(applicant_count > 0 and applicant_count <= max_applicants_allowed, "Maximum of #{max_applicants_allowed} applicants allowed")
    ],
    [class: "space-y-1"]
  ]
end

applicant_lap_summary = fn application, _user ->
  applicant_count = length(get_all_entities.(application))
  [
    "multi",
    [
      check_list_action.(applicant_count >= min_applicants_required, "Minimum #{min_applicants_required} applicants"),
      check_list_action.(check_coapplicant_present.(application), "Co-applicant present"),
      check_list_action.(check_female_family_member.(application), "One female family member among applicants"),
      check_list_action.(check_mandatory_kyc_documents.(application), "Mandatory KYC (PAN, Aadhaar) uploaded for all applicants")
    ],
    [class: "space-y-1"]
  ]
end

applicant_scf_summary = fn application, _user ->
  applicant_count = length(get_all_entities.(application))
  [
    "multi",
    [
      check_list_action.(applicant_count >= 1, "Minimum 1 applicant"),
      check_list_action.(check_mandatory_kyc_documents.(application), "Mandatory KYC (PAN, Aadhaar) uploaded for all applicants")
    ],
    [class: "space-y-1"]
  ]
end

# KYC/KYB tab — only documents captured on this tab (see kyc_kyb_action table)
kyc_ubl_summary = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(check_mandatory_kyc_documents.(application), "Mandatory KYC (PAN, Aadhar) uploaded for all applicants"),
      check_list_action.(check_primary_kyb_doc.(application, "Udyam"), "Udyam certificate uploaded"),
      check_list_action.(check_primary_kyb_doc.(application, "CPV"), "CPV uploaded"),
      check_list_action.(check_primary_kyb_doc.(application, "Ownership Proof"), "Ownership proof uploaded")
    ],
    [class: "space-y-1"]
  ]
end

kyc_lap_summary = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(check_mandatory_kyc_documents.(application), "Mandatory KYC (PAN, Aadhar) uploaded for all applicants"),
      check_list_action.(check_primary_kyb_doc.(application, "Udyam"), "Udyam certificate uploaded"),
      check_list_action.(check_primary_kyb_doc.(application, "CPV"), "CPV uploaded"),
      check_list_action.(check_primary_kyb_doc.(application, "Ownership Proof"), "Ownership proof uploaded")
    ],
    [class: "space-y-1"]
  ]
end

kyc_scf_summary = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(check_mandatory_kyc_documents.(application), "Mandatory KYC (PAN, Aadhar) uploaded for all applicants"),
      check_list_action.(check_primary_kyb_doc.(application, "Udyam"), "Udyam certificate uploaded")
    ],
    [class: "space-y-1"]
  ]
end

# Verification tab — only verification records created on this tab
verification_ubl_summary = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(check_verification_present.(application, "Residence"), "Residence verification created"),
      check_list_action.(check_verification_present.(application, "Business"), "Business verification created")
    ],
    [class: "space-y-1"]
  ]
end

verification_lap_summary = fn application, _user ->
  verification_ubl_summary.(application, nil)
end

verification_scf_summary = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(check_verification_present.(application, "Business"), "Business verification created")
    ],
    [class: "space-y-1"]
  ]
end

# Bank Accounts tab — only accounts and statements captured on this tab
bank_ubl_summary = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(has_any_bank_account.(application), "At least one bank account added"),
      check_list_action.(has_bank_account_with_statements.(application), "Bank statements uploaded")
    ],
    [class: "space-y-1"]
  ]
end

bank_lap_summary = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(has_any_bank_account.(application), "At least one bank account added"),
      check_list_action.(has_bank_account_with_statements.(application), "Bank statements uploaded")
    ],
    [class: "space-y-1"]
  ]
end

bank_scf_summary = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(has_any_bank_account.(application), "At least one bank account added"),
      check_list_action.(has_bank_account_with_statements.(application), "Bank statements uploaded")
    ],
    [class: "space-y-1"]
  ]
end

# ITR tab — only ITR/financials captured on this tab
itr_ubl_summary = fn application, _user ->
  loan_amt = get_loan_amount_rupees.(application)
  itr_required = loan_amt > 99_000
  itr_ok = check_itr_present.(application)
  itr_passes = (itr_required == false) or itr_ok
  [
    "multi",
    [
      check_list_action.(itr_passes, "ITR uploaded when loan amount > ₹99,000")
    ],
    [class: "space-y-1"]
  ]
end

itr_lap_summary = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(check_itr_present.(application), "ITR & financials uploaded")
    ],
    [class: "space-y-1"]
  ]
end

itr_scf_summary = fn _application, _user ->
  [
    "multi",
    [
      ["text", "ITR & financials not captured on this tab for SCF", [class: "text-gray-500 text-sm"]]
    ],
    [class: "space-y-1"]
  ]
end

# Other Income tab — only other income entries captured on this tab
other_income_ubl_summary = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(check_other_income_present.(application), "Other income entry added (optional)")
    ],
    [class: "space-y-1"]
  ]
end

other_income_lap_summary = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(check_other_income_present.(application), "Other income entry added (optional)")
    ],
    [class: "space-y-1"]
  ]
end

other_income_scf_summary = fn _application, _user ->
  [
    "multi",
    [
      ["text", "Other income not captured on this tab for SCF", [class: "text-gray-500 text-sm"]]
    ],
    [class: "space-y-1"]
  ]
end

# Property tab — only property docs and affidavits captured on this tab
property_ubl_summary = fn _application, _user ->
  [
    "multi",
    [
      ["text", "Property documents not required for UBL", [class: "text-gray-500 text-sm"]]
    ],
    [class: "space-y-1"]
  ]
end

property_lap_summary = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(check_property_uploaded.(application), "Property documents uploaded")
    ],
    [class: "space-y-1"]
  ]
end

property_scf_summary = fn _application, _user ->
  [
    "multi",
    [
      ["text", "Property documents not required for SCF", [class: "text-gray-500 text-sm"]]
    ],
    [class: "space-y-1"]
  ]
end

ubl_document_categories =
  Enum.reject(document_categories, fn {category_name, _docs} ->
    category_name == "Property Documents"
  end)

scf_document_categories =
  document_categories
  |> Enum.map(fn
    {"KYB (Know Your Business – Business Proof)", _docs} ->
      {"KYB (Know Your Business – Business Proof)", ["Udyam"]}
    {"Property Documents", _docs} ->
      nil
    {category_name, docs} ->
      {category_name, docs}
  end)
  |> Enum.reject(fn x -> x == nil end)

applicant_product_grid = fn application, user ->
  [
    "multi",
    [
      [
        "multi",
        [
          [
            "multi",
            [
              ["text", "Unsecured Business Loan [UBL]", [class: "font-semibold mb-1"]],
              applicant_ubl_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Micro LAP / LAP", [class: "font-semibold mb-1"]],
              applicant_lap_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Supply Chain Finance [SCF]", [class: "font-semibold mb-1"]],
              applicant_scf_summary.(application, user)
            ],
            [class: "space-y-2"]
          ]
        ],
        [class: "grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6 p-4 border-b border-gray-200"]
      ]
    ]
  ]
end

verification_product_grid = fn application, user ->
  [
    "multi",
    [
      [
        "multi",
        [
          [
            "multi",
            [
              ["text", "Unsecured Business Loan [UBL]", [class: "font-semibold mb-1"]],
              verification_ubl_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Micro LAP / LAP", [class: "font-semibold mb-1"]],
              verification_lap_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Supply Chain Finance [SCF]", [class: "font-semibold mb-1"]],
              verification_scf_summary.(application, user)
            ],
            [class: "space-y-2"]
          ]
        ],
        [class: "grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6 p-4 border-b border-gray-200"]
      ]
    ]
  ]
end

kyc_product_grid = fn application, user ->
  [
    "multi",
    [
      [
        "multi",
        [
          [
            "multi",
            [
              ["text", "Unsecured Business Loan [UBL]", [class: "font-semibold mb-1"]],
              kyc_ubl_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Micro LAP / LAP", [class: "font-semibold mb-1"]],
              kyc_lap_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Supply Chain Finance [SCF]", [class: "font-semibold mb-1"]],
              kyc_scf_summary.(application, user)
            ],
            [class: "space-y-2"]
          ]
        ],
        [class: "grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6 p-4 border-b border-gray-200"]
      ]
    ]
  ]
end

bank_product_grid = fn application, user ->
  [
    "multi",
    [
      [
        "multi",
        [
          [
            "multi",
            [
              ["text", "Unsecured Business Loan [UBL]", [class: "font-semibold mb-1"]],
              bank_ubl_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Micro LAP / LAP", [class: "font-semibold mb-1"]],
              bank_lap_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Supply Chain Finance [SCF]", [class: "font-semibold mb-1"]],
              bank_scf_summary.(application, user)
            ],
            [class: "space-y-2"]
          ]
        ],
        [class: "grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6 p-4 border-b border-gray-200"]
      ]
    ]
  ]
end

itr_product_grid = fn application, user ->
  [
    "multi",
    [
      [
        "multi",
        [
          [
            "multi",
            [
              ["text", "Unsecured Business Loan [UBL]", [class: "font-semibold mb-1"]],
              itr_ubl_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Micro LAP / LAP", [class: "font-semibold mb-1"]],
              itr_lap_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Supply Chain Finance [SCF]", [class: "font-semibold mb-1"]],
              itr_scf_summary.(application, user)
            ],
            [class: "space-y-2"]
          ]
        ],
        [class: "grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6 p-4 border-b border-gray-200"]
      ]
    ]
  ]
end

other_income_product_grid = fn application, user ->
  [
    "multi",
    [
      [
        "multi",
        [
          [
            "multi",
            [
              ["text", "Unsecured Business Loan [UBL]", [class: "font-semibold mb-1"]],
              other_income_ubl_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Micro LAP / LAP", [class: "font-semibold mb-1"]],
              other_income_lap_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Supply Chain Finance [SCF]", [class: "font-semibold mb-1"]],
              other_income_scf_summary.(application, user)
            ],
            [class: "space-y-2"]
          ]
        ],
        [class: "grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6 p-4 border-b border-gray-200"]
      ]
    ]
  ]
end

property_product_grid = fn application, user ->
  [
    "multi",
    [
      [
        "multi",
        [
          [
            "multi",
            [
              ["text", "Unsecured Business Loan [UBL]", [class: "font-semibold mb-1"]],
              property_ubl_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Micro LAP / LAP", [class: "font-semibold mb-1"]],
              property_lap_summary.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Supply Chain Finance [SCF]", [class: "font-semibold mb-1"]],
              property_scf_summary.(application, user)
            ],
            [class: "space-y-2"]
          ]
        ],
        [class: "grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6 p-4 border-b border-gray-200"]
      ]
    ]
  ]
end


# Create mandatory fields checklist display
mandatory_fields_checklist = fn application, user ->
  all_entities = get_all_entities.(application)
  |> Enum.sort_by(fn entity ->
    applicant_type = Map.get(entity, :applicant_type, "")
    if applicant_type == "Applicant", do: 0, else: 1
  end)

  if length(all_entities) > 0 do
    Enum.map(all_entities, fn entity ->
      entity_name = Map.get(entity, :name, "Unknown Applicant")
      entity_type = get_entity_type_display.(entity)
      field_checks = check_mandatory_fields.(entity)

      # Create checklist items for each field
      checklist_items = Enum.map(field_checks, fn [field_name, is_filled] ->
        check_list_action.(is_filled, field_name)
      end)

      [
        "multi",
        [
          ["text", "Mandatory Fields - #{entity_type} - #{entity_name}"],
          ["list", checklist_items]
        ]
      ]
    end)
  else
    [["text", "No applicants found. Please add applicants first."]]
  end
end

application_checklist_action = fn application, user ->
  ChecklistActionTemplate.checklist_action([
    ChecklistActionTemplate.min_applicants_check(min_applicants_required),
    %{
      check_fn: fn app, _user -> check_female_family_member.(app) end,
      text: "One applicant should be a female family member (Mother, Wife, Daughter, Sister) or the applicant herself"
    },
    %{
      check_fn: fn app, _user -> check_mandatory_kyc_documents.(app) end,
      text: "Mandatory KYC documents (PAN, Aadhar) should be uploaded for all applicants"
    },
    %{
      check_fn: fn app, _user ->
        all_entities = get_all_entities.(app)
        count = length(all_entities)
        count > 0 and count <= max_applicants_allowed
      end,
      text: "Maximum of #{max_applicants_allowed} applicants allowed"
    }
  ])
end

applicant_table_action = fn application, user ->
  headers = ["Applicant", "Type", "KYC Status", "Relationship", "Mandatory Fields", "Mandatory Documents"]
  all_entities = get_all_entities.(application)
  rows = all_entities
  |> Enum.sort_by(fn entity ->
    applicant_type = Map.get(entity, :applicant_type, "")
    if applicant_type == "Applicant", do: 0, else: 1
  end)
  |> Enum.map(fn entity ->
    entity_type_display = get_entity_type_display.(entity)

    # Get individual mandatory field checks
    name_check = Map.get(entity, :name) not in [nil, ""]
    mobile_check = Map.get(entity, :mobile_number) not in [nil, ""]

    # DOB and address only for SoleProprietorship
    {dob_check, address_check, pincode_check} = case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        dob = Map.get(entity, :dob) not in [nil, ""]
        addr = Map.get(entity, :current_address) not in [nil, %{}]
        pincode_value = Map.get(entity, :current_address, %{}) |> Map.get(:pincode)
        pin = pincode_value not in [nil, ""]
        {dob, addr, pin}
      _ -> {true, true, true}  # Not applicable for Company/PartnershipFirm
    end

    # Check for PAN and Aadhaar numbers in document_uid field
    kyc_info_field = get_kyc_info_field.(entity)
    kyc_docs = Map.get(entity, kyc_info_field, [])

    pan_number_check = Enum.any?(kyc_docs, fn kyc_info ->
      Map.get(kyc_info, :document_type) == "PAN" and Map.get(kyc_info, :document_uid) not in [nil, ""]
    end)

    aadhaar_number_check = Enum.any?(kyc_docs, fn kyc_info ->
      Map.get(kyc_info, :document_type) == "Aadhar" and Map.get(kyc_info, :document_uid) not in [nil, ""]
    end)

    # Check mandatory document uploads
    pan_uploaded = Enum.any?(kyc_docs, fn kyc_info ->
      Map.get(kyc_info, :document_type, "") == "PAN" and
      Map.get(kyc_info, :attachments, %{}) != %{}
    end)

    aadhaar_uploaded = Enum.any?(kyc_docs, fn kyc_info ->
      Map.get(kyc_info, :document_type, "") == "Aadhar" and
      Map.get(kyc_info, :attachments, %{}) != %{}
    end)

    # Build mandatory fields multi - only show applicable fields per entity type
    mandatory_fields_items = case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        [
          check_list_action.(name_check, "Name"),
          check_list_action.(dob_check, "DOB"),
          check_list_action.(pan_number_check, "PAN Number"),
          check_list_action.(aadhaar_number_check, "Aadhaar Number"),
          check_list_action.(address_check, "Address"),
          check_list_action.(pincode_check, "PIN Code"),
          check_list_action.(mobile_check, "Mobile")
        ]
      _ ->
        # Company and PartnershipFirm - only show applicable fields
        [
          check_list_action.(name_check, "Name"),
          check_list_action.(pan_number_check, "PAN Number"),
          check_list_action.(aadhaar_number_check, "Aadhaar Number"),
          check_list_action.(mobile_check, "Mobile")
        ]
    end

    mandatory_fields_multi = ["multi", mandatory_fields_items, [class: "space-y-1"]]

    # Build mandatory documents multi
    mandatory_docs_multi = ["multi", [
      check_list_action.(pan_uploaded, "PAN Document"),
      check_list_action.(aadhaar_uploaded, "Aadhaar Document")
    ], [class: "space-y-1"]]

    kyc_check = Enum.any?(kyc_docs, fn kyc_info ->
      Map.get(kyc_info, :document_type) == "PAN" and Map.get(kyc_info, :attachments) not in [nil, %{}]
    end)

    [
      ["text", "#{Map.get(entity, :name, "Not Specified")} (#{Map.get(entity, :applicant_type, "Not Specified")})"],
      ["text", entity_type_display],
      check_list_action.(kyc_check, if(kyc_check, do: "Pass", else: "Fail")),
      ["text", Map.get(entity, :relationship_with_applicant, "Not Specified")],
      mandatory_fields_multi,
      mandatory_docs_multi
    ]
  end)

  ["table", [ "Applicants", [headers | rows]]]
end

kyc_kyb_info_layout = fn document_label, uid_label ->
  [
    ["attachments", document_label, "files"],
    # Changed uid type to text for consistency with mandatory field styling
    ["document_uid", mandatory_label.(uid_label), "text"]
  ]
end

######################################################################
#                    Credit Soft Pull (Equifax Lite)                  #
######################################################################

equifax_lite_component_action = fn applicant, application, user ->
  # Get the integration secret for Equifax Lite
  integration_secret = Dash.Integrations.IntegrationSecrets
  |> where(type: "SIGNZY_EQUIFAX_LITE_CONFIG")
  |> Repo.all()
  |> List.first()

  # Same consent as KYC tab (document_type "Consent Letter"); EquifaxLiteComponent should use this
  # instead of a second upload when non-nil. Requires applicant to include sole_proprietorship_kyc_info.
  kyc_consent_letter = get_kyc_document_from_entity.(applicant, "Consent Letter")

  [
    "multi", # Outer multi for the component title + live_component itself
    [
      ["text", "Applicant Equifax Lite Credit Check"], # Title for the component
      ["live_component", %{
        id: "equifax_lite_component_#{applicant.id || "new"}", # Unique ID
        module: DashWeb.FOSApplicationLive.Actions.EquifaxLiteComponent,
        application: application,
        current_user: user,
        integration_secret: integration_secret,
        sole_proprietorship_id: applicant.id,
        sole_proprietorship: (if applicant.id, do: applicant, else: nil), # Pass applicant data
        kyc_consent_letter: kyc_consent_letter
      }]
    ]
  ]
end

# Credit Check Action - Shows Equifax Lite component for applicants needing checks
credit_check_action = fn application, user ->
  all_entities = get_all_entities.(application)
  sole_proprietorships = Enum.filter(all_entities, fn entity ->
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} -> true
      _ -> false
    end
  end)

  if length(sole_proprietorships) > 0 do
    # Create tabs for each applicant's credit check
    credit_check_tabs = Enum.map(sole_proprietorships, fn sp ->
      applicant_name = Map.get(sp, :name, "Unknown Applicant")
      credit_content = equifax_lite_component_action.(sp, application, user)
      ["credit_check_#{sp.id}", "#{applicant_name} - Credit Check", credit_content]
    end)

    [
      ["credit_check", "Credit Soft Pull (Equifax Lite)",
        ["tabs", credit_check_tabs]
      ]
    ]
  else
    [
      ["credit_check", "Credit Soft Pull (Equifax Lite)",
        ["text", "Please add applicants first before running credit checks."]
      ]
    ]
  end
end

manage_applicant_action = fn application, user ->
  all_entities = get_all_entities.(application)

  # Summary tab with checklist, table, and mandatory docs message
  summary_content = if length(all_entities) < max_applicants_allowed do
    ["multi", [
      applicant_product_grid.(application, user),
      applicant_table_action.(application, user),
      ["text", "📋 Mandatory Documents Required:", [class: "font-semibold text-gray-700 mb-2"]],
      ["text", "• PAN Document with Number", [class: "text-red-600 text-sm mb-1"]],
      ["text", "• Aadhaar Document with Number", [class: "text-red-600 text-sm mb-1"]],
      ["text", "All documents must be uploaded and verified before proceeding.", [class: "text-gray-600 text-xs mb-4 p-2 bg-yellow-50 border-l-4 border-yellow-400"]],
      ["text", "Select a tab above to create a new applicant.", [class: "text-sm text-gray-600 italic"]]
    ]]
  else
    ["multi", [
      applicant_product_grid.(application, user),
      applicant_table_action.(application, user),
      ["text", "Maximum of #{max_applicants_allowed} applicants limit reached", [class: "text-sm text-amber-600 p-4 bg-amber-50 border-l-4 border-amber-400"]]
    ]]
  end

  summary_tab = ["summary", "Summary", summary_content]

  # Create entity tabs (only if we can add more applicants)
  entity_tabs = if length(all_entities) < max_applicants_allowed do
    create_sole_prop_tab = [
      "create_sole_proprietorship",
      "Create Sole Proprietorship",
      ["live_component",
        %{
          id: "create_sole_proprietorship_form",
          module: DashWeb.Components.Actions.CompoundFormComponent,
          application: application,
          current_user: user,
          container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
          save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
          form_data: %{
            forms: [
              ApplicantWithoutBureau.create_form_action(application, user, :sole_proprietorship,
                layout: DashWeb.SoleProprietorship.SoleProprietorshipLive.Utils.default_layout()
                |> Enum.filter(fn [field, _label, _type] ->
                  field in ["name", "dob", "mobile_number", "applicant_type", "relationship_with_applicant", "father_name", "gender"]
                end)
                |> Enum.map(fn
                  [field, label, type] when field in ["name", "dob", "mobile_number", "father_name"] ->
                    [field, mandatory_label.(label), type]
                  ["relationship_with_applicant", label, _type] ->
                    ["relationship_with_applicant", label, ["options", relationship_options]]
                  x -> x
                end)
                |> Kernel.++([["current_address", "Current Address", ["assoc", Dash.Applications.Address.default_layout()
                |> Enum.filter(fn [field, _label, _type] ->
                field in ["address", "city", "state", "district", "pincode"]
              end)
              |> Enum.map(fn
                [field, label, type] when field in ["address", "pincode"] ->
                  [field, mandatory_label.(label), type]
                x -> x
              end)]]])
              ),
              # PAN Document - Mandatory
              KycInfo.create_form_action(%Dash.SoleProprietorships.KycInfo{document_type: "PAN"},
                layout: kyc_kyb_info_layout.("PAN Document *", "PAN *"),
                parent_key: "0"
              ),
              # Aadhaar Document - Mandatory
              KycInfo.create_form_action(%Dash.SoleProprietorships.KycInfo{document_type: "Aadhar"},
                layout: kyc_kyb_info_layout.("Aadhaar Document *", "Aadhaar Number *"),
                parent_key: "0"
              )
            ]
          }
        }
      ]
    ]

    # Note: Company does NOT have current_address association
    create_company_tab = [
      "create_company",
      "Create Company",
      ["live_component",
        %{
          id: "create_company_form",
          module: DashWeb.Components.Actions.CompoundFormComponent,
          application: application,
          current_user: user,
          container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
          save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
          form_data: %{
            forms: [
              ApplicantWithoutBureau.create_form_action(application, user, :company,
                layout: DashWeb.Company.CompanyLive.Utils.default_layout()
                |> Enum.filter(fn [field, _label, _type] ->
                  field in ["name", "mobile_number", "applicant_type", "relationship_with_applicant"]
                end)
                |> Enum.map(fn
                  [field, label, type] when field in ["name", "mobile_number"] ->
                    [field, mandatory_label.(label), type]
                  ["relationship_with_applicant", label, _type] ->
                    ["relationship_with_applicant", label, ["options", relationship_options]]
                  x -> x
                end)
              ),
              # PAN Document - Mandatory
              KycInfo.create_form_action(%Dash.Companies.KycInfo{document_type: "PAN"},
                layout: kyc_kyb_info_layout.("PAN Document *", "PAN *"),
                parent_key: "0"
              ),
              # Aadhaar Document - Mandatory
              KycInfo.create_form_action(%Dash.Companies.KycInfo{document_type: "Aadhar"},
                layout: kyc_kyb_info_layout.("Aadhaar Document *", "Aadhaar Number *"),
                parent_key: "0"
              )
            ]
          }
        }
      ]
    ]

    # Note: PartnershipFirm does NOT have current_address association
    create_partnership_firm_tab = [
      "create_partnership_firm",
      "Create Partnership Firm",
      ["live_component",
        %{
          id: "create_partnership_firm_form",
          module: DashWeb.Components.Actions.CompoundFormComponent,
          application: application,
          current_user: user,
          container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
          save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
          form_data: %{
            forms: [
              ApplicantWithoutBureau.create_form_action(application, user, :partnership_firm,
                layout: DashWeb.PartnershipFirm.PartnershipFirmLive.Utils.default_layout()
                |> Enum.filter(fn [field, _label, _type] ->
                  field in ["name", "mobile_number", "applicant_type", "relationship_with_applicant"]
                end)
                |> Enum.map(fn
                  [field, label, type] when field in ["name", "mobile_number"] ->
                    [field, mandatory_label.(label), type]
                  ["relationship_with_applicant", label, _type] ->
                    ["relationship_with_applicant", label, ["options", relationship_options]]
                  x -> x
                end)
              ),
              # PAN Document - Mandatory
              KycInfo.create_form_action(%Dash.PartnershipFirms.KycInfo{document_type: "PAN"},
                layout: kyc_kyb_info_layout.("PAN Document *", "PAN *"),
                parent_key: "0"
              ),
              # Aadhaar Document - Mandatory
              KycInfo.create_form_action(%Dash.PartnershipFirms.KycInfo{document_type: "Aadhar"},
                layout: kyc_kyb_info_layout.("Aadhaar Document *", "Aadhaar Number *"),
                parent_key: "0"
              )
            ]
          }
        }
      ]
    ]

    [create_sole_prop_tab]
  else
    []
  end

  # TABS AT TOP LEVEL - this ensures step_index is initialized via live_component mount
  [
    ["manage_applicant", "Applicants",
      ["tabs", [summary_tab] ++ entity_tabs]
    ]
  ]
end


edit_applicant_action = fn application, user ->
  # Check if application has moved past CAM Creation stage
  # The stage is stored in :completed_stage field (as seen in the error log)
  current_stage = cond do
    # Try completed_stage first (this is the actual field name)
    Map.has_key?(application, :completed_stage) -> Map.get(application, :completed_stage)
    # Try struct access
    true -> (try do
      application.completed_stage
    rescue
      _ -> nil
    end)
  end

  # Fallback to other possible field names if completed_stage is not found
  current_stage = current_stage || cond do
    Map.has_key?(application, :current_stage) -> Map.get(application, :current_stage)
    Map.has_key?(application, :stage_name) -> Map.get(application, :stage_name)
    Map.has_key?(application, :stage) -> Map.get(application, :stage)
    Map.has_key?(application, "completed_stage") -> Map.get(application, "completed_stage")
    Map.has_key?(application, "current_stage") -> Map.get(application, "current_stage")
    Map.has_key?(application, "stage_name") -> Map.get(application, "stage_name")
    Map.has_key?(application, "stage") -> Map.get(application, "stage")
    true -> (try do
      application.current_stage || application.stage_name || application.stage
    rescue
      _ -> nil
    end)
  end

  # Define stages in order to check if we're past CAM Creation
  stages_after_cam = [
    "Lender Credit Review and Approval",
    "Document Generation",
    "Final Approval and LSA Validation",
    "Disbursement"
  ]

  # Normalize stage name (trim whitespace, handle case variations)
  normalized_stage = if current_stage, do: String.trim(to_string(current_stage)), else: nil

  # Check if current stage is after CAM Creation
  is_edit_disabled = cond do
    normalized_stage == nil -> false
    normalized_stage == "CAM Creation" -> false
    normalized_stage == "Application Creation" -> false
    normalized_stage in stages_after_cam -> true
    # Also check if it contains any of the stage names (for partial matches)
    Enum.any?(stages_after_cam, fn stage -> String.contains?(normalized_stage, stage) end) -> true
    true -> false
  end

  # If edit is disabled, return a message instead of edit forms
  if is_edit_disabled do
    [
      ["edit_applicants", "Edit Applicants",
        ["multi", [
          ["text", "Edit is not possible now that the application has moved past 'CAM Creation' stage to '#{normalized_stage || "a later stage"}'.",
           [class: "text-sm text-gray-600 p-4 bg-gray-50 border-l-4 border-gray-400"]]
        ]]
      ]
    ]
  else
    # Get all entities and sort to ensure Applicant appears first
    all_entities = get_all_entities.(application)
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    edit_tabs = Enum.map(sorted_entities, fn entity ->
      entity_type_display = get_entity_type_display.(entity)
      entity_name = Map.get(entity, :name, "Unknown")

      # Create edit form based on entity type using pattern matching
      edit_form = case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
          ["live_component",
            %{
              id: "edit_applicant_#{sp.id}_form",
              module: DashWeb.SoleProprietorship.SoleProprietorshipLive.FormComponent,
              action: :edit,
              application: application,
              current_user: user,
              udf: [],
              application_id: application.id,
              sole_proprietorship: sp,
              sole_proprietorship_id: sp.id,
              product_id: application.product_id,
              patch: "/fos/applications/#{application.id}",
              user_layout: DashWeb.SoleProprietorship.SoleProprietorshipLive.Utils.default_layout()
              |> Enum.filter(fn [field, _label, _type] ->
                field in ["name", "dob", "mobile_number", "applicant_type", "relationship_with_applicant", "father_name", "gender"]
              end)
              |> Enum.map(fn
                [field, label, type] when field in ["name", "dob", "mobile_number", "father_name"] ->
                  [field, mandatory_label.(label), type]
                ["relationship_with_applicant", label, _type] ->
                  ["relationship_with_applicant", label, ["options", relationship_options]]
                x -> x
              end)
              |> Kernel.++([["current_address", "Current Address", ["assoc", Dash.Applications.Address.default_layout
              |> Enum.filter(fn [field, _label, _type] ->
              field in ["address", "city", "state", "district", "pincode"]
            end)
            |> Enum.map(fn
              [field, label, type] when field in ["address", "pincode"] ->
                [field, mandatory_label.(label), type]
              x -> x
            end)]]])
            }
          ]

        # Note: Company does NOT have current_address association
        %Dash.Companies.Company{} = company ->
          ["live_component",
            %{
              id: "edit_applicant_#{company.id}_form",
              module: DashWeb.Company.CompanyLive.FormComponent,
              action: :edit,
              application: application,
              current_user: user,
              udf: [],
              application_id: application.id,
              company: company,
              company_id: company.id,
              product_id: application.product_id,
              patch: "/fos/applications/#{application.id}",
              user_layout: DashWeb.Company.CompanyLive.Utils.default_layout()
              |> Enum.filter(fn [field, _label, _type] ->
                field in ["name", "mobile_number", "applicant_type", "relationship_with_applicant"]
              end)
              |> Enum.map(fn
                [field, label, type] when field in ["name", "mobile_number"] ->
                  [field, mandatory_label.(label), type]
                ["relationship_with_applicant", label, _type] ->
                  ["relationship_with_applicant", label, ["options", relationship_options]]
                x -> x
              end)
            }
          ]

        # Note: PartnershipFirm does NOT have current_address association
        %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
          ["live_component",
            %{
              id: "edit_applicant_#{pf.id}_form",
              module: DashWeb.PartnershipFirm.PartnershipFirmLive.FormComponent,
              action: :edit,
              application: application,
              current_user: user,
              udf: [],
              application_id: application.id,
              partnership_firm: pf,
              partnership_firm_id: pf.id,
              product_id: application.product_id,
              patch: "/fos/applications/#{application.id}",
              user_layout: DashWeb.PartnershipFirm.PartnershipFirmLive.Utils.default_layout()
              |> Enum.filter(fn [field, _label, _type] ->
                field in ["name", "mobile_number", "applicant_type", "relationship_with_applicant"]
              end)
              |> Enum.map(fn
                [field, label, type] when field in ["name", "mobile_number"] ->
                  [field, mandatory_label.(label), type]
                ["relationship_with_applicant", label, _type] ->
                  ["relationship_with_applicant", label, ["options", relationship_options]]
                x -> x
              end)
            }
          ]
      end

      # Return tab definition with format: "Entity Type - Name - Edit"
      ["edit_applicant_#{entity.id}", "#{entity_type_display} - #{entity_name} - Edit", edit_form]
    end)

    # Return the edit actions wrapped in tabs or a message if no entities exist
    cond do
      length(sorted_entities) > 0 ->
        [
          ["edit_applicants", "Edit Applicants",
            ["tabs", edit_tabs]
          ]
        ]

      true ->
        [
          ["edit_applicants", "Edit Applicants",
            ["multi", [
              ["text", "No applicants found to edit.", [class: "text-sm text-gray-600 p-4"]]
            ]]
          ]
        ]
    end
  end
end
######################################################################
#                  Verification Details actions                       #
######################################################################

verification_details_form_fields =
  Dash.SoleProprietorships.VerificationDetails.default_layout()
  |> Enum.filter(fn [field, _label, _] ->
    field not in ["type_of_verification", "place_of_verification", "verification_on", "visit_by", "verification_by", "udfd"]
  end)
  |> Enum.map(fn
    ["attachments", _, t] -> ["attachments", "Residential Photos", t]
    ["verification_comments", _, _] -> ["verification_comments", "Verification Comments", "textarea"]
    ["address_pincode", _, t] -> ["address_pincode", "Address", t]
    [field, "Address pincode", t] -> [field, "Address", t]
    ["verified_vintage", _, t] -> ["verified_vintage", "Known since (Months)", t]
    [field, "Verified Vintage", t] -> [field, "Known since (Months)", t]
    [field, "Verified vintage", t] -> [field, "Known since (Months)", t]
    x -> x
  end)



business_verification_details_form_fields = Dash.SoleProprietorships.VerificationDetails.default_layout()
|> Enum.filter(fn [field, _label, _] ->
  field not in ["type_of_verification", "place_of_verification", "verification_on", "visit_by", "verification_by", "udfd"]
end)
|> Enum.map(fn
  ["attachments", _, t] -> ["attachments", "Business Premises Photos", t]
  ["verification_comments", _, _] -> ["verification_comments", "Verification Comments", "textarea"]
  ["address_pincode", _, t] -> ["address_pincode", "Address", t]
  [field, "Address pincode", t] -> [field, "Address", t]
  ["verified_vintage", _, t] -> ["verified_vintage", "Known since (Months)", t]
  [field, "Verified Vintage", t] -> [field, "Known since (Months)", t]
  [field, "Verified vintage", t] -> [field, "Known since (Months)", t]
  x -> x
end)

verification_details_udf_schema = [
  %{
    "type" => "text",
    "name" => "Stability (Months)",
  },
  %{
    "type" => "geotag",
    "name" => "Geo Location",
  }
]

business_verification_details_udf_schema = [
  %{
    "type" => "text",
    "name" => "Stability (Months)",
  },
  # %{
  #   "type" => "textarea",
  #   "name" => "Monthly details of a Peak Month",
  # },
 # %{
  #  "type" => "options",
   # "prompt" => "Select the Structure Type",
  #   #"options" => ["Office in complex / Apartment", "Shop in complex / Apartment", "Industrial shed", "Fully built Ware-house",
  #                "Shop - RCC walls and ceilings", "Shop - RCC walls, Tin shed ceilings", "Shop - RCC walls, Roof tile ceilings",
  #                "Shop - tin shed walls & ceilings", "Shop - Wodden structure", "Shop - Kachha structure", "Temporary set up",
  #                "Road side vendor", "No set up"],
  #   "name" => "Business Premises Type",
  # },
  # %{
  #   "type" => "textarea",
  #   "name" => "Detailed Business Model",
  # },
  %{
    "type" => "geotag",
    "name" => "Geo Location",
  }
]

# CompoundForm renders UDF inputs as text fields. Seed every declared field
# and keep unset values as strings so the form component never receives nil.
normalize_verification_details_udf = fn verification_details, schema ->
  udfd = Map.get(verification_details, :udfd, %{}) || %{}

  normalized_udfd =
    schema
    |> Enum.reduce(udfd, fn field, acc ->
      Map.put_new(acc, field["name"], "")
    end)
    |> Enum.map(fn {key, value} ->
      {key, if(value in [nil, ""], do: "", else: to_string(value))}
    end)
    |> Map.new()

  Map.put(verification_details, :udfd, normalized_udfd)
end

entity_verification_details_action = fn application, user, entity ->
  entity_type_display = get_entity_type_display.(entity)
  entity_name = Map.get(entity, :name, "Unknown")
  # Check if this is the primary applicant
  is_primary_applicant = Map.get(entity, :applicant_type, "") == "Applicant"

  # Get existing verification details using pattern matching
  verification_details_field = get_verification_details_field.(entity)
  existing_verification_details = Map.get(entity, verification_details_field, []) || []

  # Find existing residence verification details
  residence_verification = Enum.find(existing_verification_details, fn vd ->
    Map.get(vd, :type_of_verification) == "Residence"
  end)

  # Find existing business verification details
  business_verification = Enum.find(existing_verification_details, fn vd ->
    Map.get(vd, :type_of_verification) == "Business"
  end)

  # Create verification details structs based on entity type
  {residence_verification_data, business_verification_data} = case entity do
    %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
      {
        residence_verification || %Dash.SoleProprietorships.VerificationDetails{
          sole_proprietorship_id: sp.id,
          type_of_verification: "Residence"
        },
        business_verification || %Dash.SoleProprietorships.VerificationDetails{
          sole_proprietorship_id: sp.id,
          type_of_verification: "Business"
        }
      }
    %Dash.Companies.Company{} = company ->
      {
        residence_verification || %Dash.Companies.VerificationDetails{
          company_id: company.id,
          type_of_verification: "Residence"
        },
        business_verification || %Dash.Companies.VerificationDetails{
          company_id: company.id,
          type_of_verification: "Business"
        }
      }
    %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
      {
        residence_verification || %Dash.PartnershipFirms.VerificationDetails{
          partnership_firm_id: pf.id,
          type_of_verification: "Residence"
        },
        business_verification || %Dash.PartnershipFirms.VerificationDetails{
          partnership_firm_id: pf.id,
          type_of_verification: "Business"
        }
      }
  end

  residence_verification_data =
    normalize_verification_details_udf.(residence_verification_data, verification_details_udf_schema)

  business_verification_data =
    normalize_verification_details_udf.(business_verification_data, business_verification_details_udf_schema)

  residence_tab = [
    "residence_verification_#{entity.id}",
    "Residence",
    ["live_component",
      %{
        id: "residence_verification_form_#{entity.id}",
        module: DashWeb.Components.Actions.CompoundFormComponent,
        application: application,
        current_user: user,
        container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
        save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
        form_data: %{
          forms: [
            VerificationDetails.create_form_action(residence_verification_data,
              layout: verification_details_form_fields
            )
          ]
        }
      }
    ]
  ]

  business_tab = [
    "business_verification_#{entity.id}",
    "Business",
    ["live_component",
      %{
        id: "business_verification_form_#{entity.id}",
        module: DashWeb.Components.Actions.CompoundFormComponent,
        application: application,
        current_user: user,
        container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
        save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
        form_data: %{
          forms: [
            VerificationDetails.create_form_action(business_verification_data,
              layout: business_verification_details_form_fields
            )
          ]
        }
      }
    ]
  ]

  # Return tabs based on entity type:
  # - Sole Proprietorship: Residence tab (and Business for primary applicant)
  # - Company/Partnership Firm: Business tab only (no Residence)
  case entity do
    %Dash.SoleProprietorships.SoleProprietorship{} ->
      if is_primary_applicant do
        [residence_tab, business_tab]
      else
        [residence_tab]
      end
    _ ->
      # Company and Partnership Firm only have Business verification
      [business_tab]
  end
end

# Unified verification details action - Summary tab + Entity tabs
verification_details_action = fn application, user ->
  all_entities = get_all_entities.(application)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    # Summary tab - table showing existing verification details
    # Sole Proprietorship: Residence (and Business for primary)
    # Company/Partnership Firm: Business only
    headers = ["Entity Type", "Entity Name", "Verification Type", "Status"]
    rows = sorted_entities
    |> Enum.flat_map(fn entity ->
      entity_type_display = get_entity_type_display.(entity)
      entity_name = Map.get(entity, :name, "Unknown")
      verification_details_field = get_verification_details_field.(entity)
      verification_details = Map.get(entity, verification_details_field, [])
      is_primary_applicant = Map.get(entity, :applicant_type, "") == "Applicant"

      residence_exists = Enum.any?(verification_details, fn vd ->
        Map.get(vd, :type_of_verification) == "Residence"
      end)
      business_exists = Enum.any?(verification_details, fn vd ->
        Map.get(vd, :type_of_verification) == "Business"
      end)

      case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} ->
          residence_status = case residence_exists do
            true -> "Created"
            false -> "Not Created"
          end
          residence_row = [
            ["text", entity_type_display],
            ["text", entity_name],
            ["text", "Residence"],
            check_list_action.(residence_exists, residence_status)
          ]
          if is_primary_applicant do
            business_status = case business_exists do
              true -> "Created"
              false -> "Not Created"
            end
            business_row = [
              ["text", entity_type_display],
              ["text", entity_name],
              ["text", "Business"],
              check_list_action.(business_exists, business_status)
            ]
            [residence_row, business_row]
          else
            [residence_row]
          end
        _ ->
          # Company and Partnership Firm only have Business verification
          business_status = case business_exists do
            true -> "Created"
            false -> "Not Created"
          end
          [[
            ["text", entity_type_display],
            ["text", entity_name],
            ["text", "Business"],
            check_list_action.(business_exists, business_status)
          ]]
      end
    end)

    table = ["table", ["Verification Details Status", [headers | rows]]]
    summary_tab = ["summary", "Summary", ["multi", [
      verification_product_grid.(application, user),
      table
    ], [class: "p-4"]]]

    # Entity tabs for create/edit
    entity_tabs = sorted_entities
    |> Enum.flat_map(fn entity ->
      entity_type_display = get_entity_type_display.(entity)
      entity_name = Map.get(entity, :name, "Unknown")
      tabs = entity_verification_details_action.(application, user, entity)

      # Format tabs with entity type and name
      Enum.map(tabs, fn [tab_id, verification_type, content] ->
        ["#{tab_id}_#{entity.id}", "#{entity_type_display} - #{entity_name} - #{verification_type}", content]
      end)
    end)

    all_tabs = [summary_tab] ++ entity_tabs

    [
      ["verification_details", "Verification Details",
        ["tabs", all_tabs]
      ]
    ]
  else
    [
      ["verification_details", "Verification Details",
        ["text", "Please add applicants first before managing Verification Details."]
      ]
    ]
  end
end

######################################################################
#                  KYC/KYB Document collection actions               #
######################################################################

# Generates content for one entity's KYC tab
entity_kyc_action = fn application, user, entity ->
  # Calculate KYC status and counts
  uploaded_count = get_uploaded_core_kyc_count.(entity)
  kyc_met = uploaded_count >= min_kyc_docs_required
  # Define the more intuitive status text with counts
  status_text = "KYC Documents: #{uploaded_count} / #{min_kyc_docs_required} Uploaded"
  # Generate the status indicator using the text
  kyc_status_indicator = check_list_action.(kyc_met, status_text)

  # Get existing KYC info using pattern matching
  kyc_info_field = get_kyc_info_field.(entity)
  existing_kyc_info = Map.get(entity, kyc_info_field, [])

  # Create KYC forms using pattern matching on entity type
  kyc_forms = case entity do
    %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
      [
        # Find or create PAN
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "PAN" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "PAN"},
          layout: kyc_kyb_info_layout.("PAN", "PAN")
        ),
        # Find or create Aadhar
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Aadhar" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Aadhar"},
          layout: kyc_kyb_info_layout.("Aadhar", "Aadhar Number")
        ),
        # Find or create Voter ID
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Voter ID" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Voter ID"},
          layout: kyc_kyb_info_layout.("Voter ID", "Voter ID Number")
        ),
        # Find or create Driving License
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Driving License" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Driving License"},
          layout: kyc_kyb_info_layout.("Driving License", "Driving License Number")
        ),
        # Find or create Passport
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Passport" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Passport"},
          layout: kyc_kyb_info_layout.("Passport", "Passport ID")
        ),
        # Find or create Photo
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Photo" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Photo"},
          layout: [["attachments", "Passport Size Photo", "files"]]
        )
      ]

    %Dash.Companies.Company{} = company ->
      # Company KYC: Only PAN (business PAN) - personal identity docs not applicable
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "PAN" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "PAN"},
          layout: kyc_kyb_info_layout.("Company PAN", "Company PAN Number")
        )
      ]

    %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
      # Partnership Firm KYC: Only PAN (firm PAN) - personal identity docs not applicable
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "PAN" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "PAN"},
          layout: kyc_kyb_info_layout.("Firm PAN", "Firm PAN Number")
        )
      ]
  end

  # Define the component structure for these KYC forms
  form_component = ["live_component", %{
      id: "kyc_form_component_#{entity.id}",
      module: DashWeb.Components.Actions.CompoundFormComponent,
      application: application,
      current_user: user,
      container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
      save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
      form_data: %{ forms: kyc_forms }
    }
  ]

  # Return the structure: Status Indicator -> Form Component
  ["multi", [
      kyc_status_indicator,
      form_component
    ], [class: "space-y-2 p-4"]]
end

# Generates content for primary entity's KYB tab
entity_kyb_action = fn application, user, primary_entity ->
  # Calculate status for each KYB doc
  udyam_uploaded = check_udyam_present.(primary_entity)
  cpv_uploaded = check_cpv_present.(primary_entity)
  ownership_proof_uploaded = check_ownership_proof_present.(primary_entity)

  # Generate status indicators
  udyam_status = check_list_action.(udyam_uploaded, "Udyam Uploaded")
  cpv_status = check_list_action.(cpv_uploaded, "CPV Uploaded")
  ownership_proof_status = check_list_action.(ownership_proof_uploaded, "Ownership Proof Uploaded")

  # Get existing KYC info using pattern matching
  kyc_info_field = get_kyc_info_field.(primary_entity)
  existing_kyc_info = Map.get(primary_entity, kyc_info_field, [])

  # Create KYB forms using pattern matching
  kyb_forms = case primary_entity do
    %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Udyam" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Udyam"},
          layout: kyc_kyb_info_layout.("Udyam", "Udyam Registration Number")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "CPV" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "CPV"},
          layout: kyc_kyb_info_layout.("CPV", "CPV")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Ownership Proof" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Ownership Proof"},
          layout: kyc_kyb_info_layout.("(Ebill, Water bill, Gas bill, Telephone bill, etc.)", "Ownership Proof")
        )
      ]

    %Dash.Companies.Company{} = company ->
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Udyam" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "Udyam"},
          layout: kyc_kyb_info_layout.("Udyam", "Udyam Registration Number")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "CPV" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "CPV"},
          layout: kyc_kyb_info_layout.("CPV", "CPV")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Ownership Proof" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "Ownership Proof"},
          layout: kyc_kyb_info_layout.("(Ebill, Water bill, Gas bill, Telephone bill, etc.)", "Ownership Proof")
        )
      ]

    %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Udyam" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "Udyam"},
          layout: kyc_kyb_info_layout.("Udyam", "Udyam Registration Number")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "CPV" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "CPV"},
          layout: kyc_kyb_info_layout.("CPV", "CPV")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Ownership Proof" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "Ownership Proof"},
          layout: kyc_kyb_info_layout.("(Ebill, Water bill, Gas bill, Telephone bill, etc.)", "Ownership Proof")
        )
      ]
  end

  kyb_component = ["live_component", %{
    id: "kyb_form_#{primary_entity.id}",
    module: DashWeb.Components.Actions.CompoundFormComponent,
    application: application,
    current_user: user,
    container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
    save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
    form_data: %{ forms: kyb_forms }
  }]

  # Prepend status indicators to the form component
  ["multi", [
      udyam_status,
      cpv_status,
      ownership_proof_status,
      kyb_component
    ], [class: "space-y-2 p-4"]]
end

# Unified KYC/KYB action - Summary tab + Entity tabs
kyc_kyb_action = fn application, user ->
  all_entities = get_all_entities.(application)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    # Summary tab - table showing existing KYC/KYB documents
    # Different document types per entity type:
    # - Sole Proprietorship: Personal KYC docs (PAN, Aadhaar, Voter ID, etc.) + KYB docs
    # - Company/Partnership Firm: Business PAN only + KYB docs
    headers = ["Entity Type", "Entity Name", "Document Type", "Status"]
    rows = sorted_entities
    |> Enum.flat_map(fn entity ->
      entity_type_display = get_entity_type_display.(entity)
      entity_name = Map.get(entity, :name, "Unknown")
      kyc_info_field = get_kyc_info_field.(entity)
      kyc_docs = Map.get(entity, kyc_info_field, [])
      is_primary_applicant = Map.get(entity, :applicant_type, "") == "Applicant"

      # Get document types based on entity type
      kyc_document_types = case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} ->
          ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport", "Photo"]
        _ ->
          # Company and Partnership Firm only have business PAN
          ["PAN"]
      end

      # KYB documents only for primary applicant
      kyb_document_types = if is_primary_applicant do
        ["Udyam", "CPV", "Ownership Proof"]
      else
        []
      end

      all_document_types = kyc_document_types ++ kyb_document_types

      Enum.map(all_document_types, fn doc_type ->
        exists = Enum.any?(kyc_docs, fn kyc_info ->
          Map.get(kyc_info, :document_type) == doc_type and
          Map.get(kyc_info, :attachments, %{}) != %{}
        end)

        upload_status = case exists do
          true -> "Uploaded"
          false -> "Not Uploaded"
        end

        [
          ["text", entity_type_display],
          ["text", entity_name],
          ["text", doc_type],
          check_list_action.(exists, upload_status)
        ]
      end)
    end)

    table = ["table", ["KYC/KYB Documents Status", [headers | rows]]]
    summary_tab = ["summary", "Summary", ["multi", [
      kyc_product_grid.(application, user),
      table
    ], [class: "p-4"]]]

    # Get primary applicant for KYB
    primary_entity = List.first(sorted_entities)
    is_primary_applicant = Map.get(primary_entity, :applicant_type, "") == "Applicant"

    # Generate KYC tabs for each entity
    kyc_tabs = sorted_entities
    |> Enum.map(fn entity ->
      entity_type_display = get_entity_type_display.(entity)
      entity_name = Map.get(entity, :name, "Unknown")
      kyc_content = entity_kyc_action.(application, user, entity)
      ["kyc_tab_#{entity.id}", "#{entity_type_display} - #{entity_name} - KYC", kyc_content]
    end)

    # Generate KYB tab for primary applicant only
    kyb_tabs = if is_primary_applicant and primary_entity do
      entity_type_display = get_entity_type_display.(primary_entity)
      entity_name = Map.get(primary_entity, :name, "Unknown")
      kyb_content = entity_kyb_action.(application, user, primary_entity)
      [["kyb_tab_#{primary_entity.id}", "#{entity_type_display} - #{entity_name} - KYB", kyb_content]]
    else
      []
    end

    all_tabs = [summary_tab] ++ kyc_tabs ++ kyb_tabs

    [
      ["kyc_kyb", "KYC/KYB Documents",
        ["tabs", all_tabs]
      ]
    ]
  else
    [
      ["kyc_kyb", "KYC/KYB Documents",
        ["text", "Please add applicants first before managing KYC/KYB documents."]
      ]
    ]
  end
end

######################################################################
#                  Bank Accounts Action                              #
######################################################################

# Helper to get all bank accounts for all entities
get_all_bank_accounts = fn application ->
  all_entities = get_all_entities.(application)
  Enum.flat_map(all_entities, fn entity ->
    financial_info = case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(entity, :sole_proprietorship_financial_info)
      %Dash.Companies.Company{} -> Map.get(entity, :company_financial_info)
      %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(entity, :partnership_firm_financial_info)
    end

    if financial_info do
      bank_accounts = case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(financial_info, :sole_proprietorship_bank_accounts, [])
        %Dash.Companies.Company{} -> Map.get(financial_info, :company_bank_accounts, [])
        %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(financial_info, :partnership_firm_bank_accounts, [])
      end
      Enum.map(bank_accounts || [], fn ba -> {entity, ba} end)
    else
      []
    end
  end)
end

# Bank Accounts Action - Summary + Nested tabs per entity (New Account + Edit tabs)
bank_accounts_action = fn application, user ->
  all_entities = get_all_entities.(application)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    # Get all existing bank accounts
    all_bank_accounts = get_all_bank_accounts.(application)

    # Summary tab - table showing existing bank accounts and banking analysis status
    headers = ["Entity Type", "Entity Name", "Bank Name", "Account Number", "Statements"]
    rows = if length(all_bank_accounts) > 0 do
      Enum.map(all_bank_accounts, fn {entity, bank_account} ->
        entity_type_display = get_entity_type_display.(entity)
        entity_name = Map.get(entity, :name, "Unknown")
        bank_name = Map.get(bank_account, :bank_name, "N/A")
        account_number = Map.get(bank_account, :account_number, "N/A")

        # Check how many banking analysis entries exist
        banking_analysis_list = case entity do
          %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(bank_account, :sole_proprietorship_banking_analysis, [])
          %Dash.Companies.Company{} -> Map.get(bank_account, :company_banking_analysis, [])
          %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(bank_account, :partnership_firm_banking_analysis, [])
        end
        analysis_count = length(banking_analysis_list || [])

        [
          ["text", entity_type_display],
          ["text", entity_name],
          ["text", bank_name],
          ["text", mask_account_number.(account_number)],
          check_list_action.(analysis_count > 0, "#{analysis_count}/3 Statements")
        ]
      end)
    else
      [[["text", "No bank accounts created yet. Use the tabs below to add bank accounts for each entity."]]]
    end

    table = if length(all_bank_accounts) > 0 do
      ["table", ["Bank Accounts & Statements", [headers | rows]]]
    else
      ["text", "No bank accounts created yet. Use the tabs below to add bank accounts for each entity.", [class: "text-gray-600 p-4"]]
    end
    summary_tab = ["summary", "Summary", ["multi", [
      bank_product_grid.(application, user),
      table
    ], [class: "p-4"]]]

    # Create entity tabs - each entity has nested tabs for New Account + existing account edits
    entity_tabs = sorted_entities
    |> Enum.map(fn entity ->
      entity_type_display = get_entity_type_display.(entity)
      entity_name = Map.get(entity, :name, "Unknown")

      # Get financial_info for this entity
      {financial_info, bank_account_struct} = case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
          fi = Map.get(sp, :sole_proprietorship_financial_info)
          if fi do
            ba = %Dash.SoleProprietorships.SoleProprietorshipFinancialInfo.SoleProprietorshipBankAccount{sole_proprietorship_financial_info_id: fi.id}
            {fi, ba}
          else
            {nil, nil}
          end
        %Dash.Companies.Company{} = company ->
          fi = Map.get(company, :company_financial_info)
          if fi do
            ba = %Dash.Companies.CompanyFinancialInfo.CompanyBankAccount{company_financial_info_id: fi.id}
            {fi, ba}
          else
            {nil, nil}
          end
        %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
          fi = Map.get(pf, :partnership_firm_financial_info)
          if fi do
            ba = %Dash.PartnershipFirms.PartnershipFirmFinancialInfo.PartnershipFirmBankAccount{partnership_firm_financial_info_id: fi.id}
            {fi, ba}
          else
            {nil, nil}
          end
      end

      # Get existing bank accounts for this entity
      entity_bank_accounts = all_bank_accounts
      |> Enum.filter(fn {e, _ba} -> e.id == entity.id end)
      |> Enum.map(fn {_e, ba} -> ba end)

      # Create "New Account" tab for this entity
      new_account_tab = if financial_info && bank_account_struct do
        bank_account_form = BankAccount.create_form_action(bank_account_struct,
          layout: [
            ["bank_name", "Bank name", "text"],
            ["account_number", "Account Number", "text"]
          ]
        )

        # Build existing accounts table for this entity
        existing_accounts_section = if length(entity_bank_accounts) > 0 do
          existing_headers = ["Bank Name", "Account Number", "Statements"]
          existing_rows = Enum.map(entity_bank_accounts, fn ba ->
            bank_name = Map.get(ba, :bank_name, "N/A")
            account_number = Map.get(ba, :account_number, "N/A")
            # Count banking analysis entries
            analysis_list = case entity do
              %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(ba, :sole_proprietorship_banking_analysis, [])
              %Dash.Companies.Company{} -> Map.get(ba, :company_banking_analysis, [])
              %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(ba, :partnership_firm_banking_analysis, [])
            end
            analysis_count = length(analysis_list || [])

            [
              ["text", bank_name],
              ["text", mask_account_number.(account_number || "N/A")],
              ["text", "#{analysis_count}/3"]
            ]
          end)

          ["table", ["Existing Bank Accounts", [existing_headers | existing_rows]]]
        else
          ["text", "No bank accounts created yet for this entity.", [class: "text-gray-500 text-sm p-2 bg-gray-50 rounded"]]
        end

        content = ["multi", [
          existing_accounts_section,
          ["live_component", %{
            id: "new_bank_account_form_#{entity.id}",
            module: DashWeb.Components.Actions.CompoundFormComponent,
            application: application,
            current_user: user,
            container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
            save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
            form_data: %{forms: [bank_account_form]}
          }]
        ], [class: "space-y-4"]]

        ["new_account_#{entity.id}", "New Account", content]
      else
        ["new_account_#{entity.id}", "New Account",
          ["text", "Financial information has not been created for this entity yet. Please save the entity first.", [class: "text-amber-600 p-4 bg-amber-50 rounded"]]
        ]
      end

      # Create edit tabs for existing bank accounts
      edit_account_tabs = entity_bank_accounts
      |> Enum.map(fn bank_account ->
        bank_name = Map.get(bank_account, :bank_name, "Account")

        # Get existing banking analysis or create new structs with proper FK
        {existing_analyses, new_analysis_struct} = case entity do
          %Dash.SoleProprietorships.SoleProprietorship{} ->
            existing = Map.get(bank_account, :sole_proprietorship_banking_analysis, []) || []
            new_struct = %Dash.SoleProprietorships.SoleProprietorshipFinancialInfo.SoleProprietorshipBankAccount.SoleProprietorshipBankingAnalysis{
              sole_proprietorship_bank_account_id: bank_account.id
            }
            {existing, new_struct}
          %Dash.Companies.Company{} ->
            existing = Map.get(bank_account, :company_banking_analysis, []) || []
            new_struct = %Dash.Companies.CompanyFinancialInfo.CompanyBankAccount.CompanyBankingAnalysis{
              company_bank_account_id: bank_account.id
            }
            {existing, new_struct}
          %Dash.PartnershipFirms.PartnershipFirm{} ->
            existing = Map.get(bank_account, :partnership_firm_banking_analysis, []) || []
            new_struct = %Dash.PartnershipFirms.PartnershipFirmFinancialInfo.PartnershipFirmBankAccount.PartnershipFirmBankingAnalysis{
              partnership_firm_bank_account_id: bank_account.id
            }
            {existing, new_struct}
        end

        # Pad existing analyses to always have 3 slots
        padded_analyses = existing_analyses ++ List.duplicate(new_analysis_struct, max(0, 3 - length(existing_analyses)))
        analysis_structs = Enum.take(padded_analyses, 3)

        bank_account_form = BankAccount.create_form_action(bank_account)

        analysis_parent_key = case bank_account do
          %Dash.SoleProprietorships.SoleProprietorshipFinancialInfo.SoleProprietorshipBankAccount{} -> "sole_proprietorship_bank_account"
          %Dash.Companies.CompanyFinancialInfo.CompanyBankAccount{} -> "company_bank_account"
          %Dash.PartnershipFirms.PartnershipFirmFinancialInfo.PartnershipFirmBankAccount{} -> "partnership_firm_bank_account"
          _ -> nil
        end

        banking_analysis_forms = Enum.with_index(analysis_structs, 1) |> Enum.map(fn {analysis, idx} ->
          BankingAnalysis.create_form_action(analysis,
            layout: [
              ["statement_from", "Statement #{idx} - From", "date"],
              ["statement_to", "Statement #{idx} - To", "date"],
              ["attachments", "Bank Statement #{idx}", "files"]
            ],
            parent_key: analysis_parent_key
          )
        end)

        content = ["live_component", %{
          id: "edit_bank_account_form_#{bank_account.id}",
          module: DashWeb.Components.Actions.CompoundFormComponent,
          application: application,
          current_user: user,
          container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
          save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
          form_data: %{forms: [bank_account_form] ++ banking_analysis_forms}
        }]

        ["edit_account_#{bank_account.id}", "Upload Statements - " <> bank_name, content]
      end)

      # Combine new account tab + edit tabs into nested tabs for this entity
      nested_tabs = [new_account_tab] ++ edit_account_tabs

      ["entity_#{entity.id}", "#{entity_name} (#{entity_type_display})", ["tabs", nested_tabs]]
    end)

    all_tabs = [summary_tab] ++ entity_tabs

    [
      ["bank_accounts", "Bank Accounts",
        ["tabs", all_tabs]
      ]
    ]
  else
    [
      ["bank_accounts", "Bank Accounts",
        ["text", "Please add applicants first before managing Bank Accounts."]
      ]
    ]
  end
end


######################################################################
#                  ITR & Financials Action                           #
######################################################################

# ITR & Financials Action - Summary + Entity tabs
itr_financials_action = fn application, user ->
  all_entities = get_all_entities.(application)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    # Summary tab - table showing ITR status per entity
    headers = ["Entity Type", "Entity Name", "ITR Status"]
    rows = sorted_entities
    |> Enum.map(fn entity ->
      entity_type_display = get_entity_type_display.(entity)
      entity_name = Map.get(entity, :name, "Unknown")

      # Check if ITR exists for this entity
      financial_info = case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(entity, :sole_proprietorship_financial_info)
        %Dash.Companies.Company{} -> Map.get(entity, :company_financial_info)
        %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(entity, :partnership_firm_financial_info)
      end

      itr_list = if financial_info do
        case entity do
          %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(financial_info, :sole_proprietorship_itr_and_financials, [])
          %Dash.Companies.Company{} -> Map.get(financial_info, :company_itr_and_financials, [])
          %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(financial_info, :partnership_firm_itr_and_financials, [])
        end
      else
        []
      end
      has_itr = length(itr_list || []) > 0

      itr_status = case has_itr do
        true -> "ITR Added"
        false -> "No ITR"
      end

      [
        ["text", entity_type_display],
        ["text", entity_name],
        check_list_action.(has_itr, itr_status)
      ]
    end)

    table = ["table", ["ITR & Financials Status", [headers | rows]]]
    summary_tab = ["summary", "Summary", ["multi", [
      itr_product_grid.(application, user),
      table
    ], [class: "p-4"]]]

    # ITR tabs for each entity
    itr_tabs = sorted_entities
    |> Enum.map(fn entity ->
      entity_type_display = get_entity_type_display.(entity)
      entity_name = Map.get(entity, :name, "Unknown")

      # Get financial_info and existing ITR or create new struct
      {financial_info, itr_struct, entity_type_atom} = case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
          fi = Map.get(sp, :sole_proprietorship_financial_info)
          if fi do
            existing = Map.get(fi, :sole_proprietorship_itr_and_financials, []) |> List.first()
            new_s = %Dash.SoleProprietorships.SoleProprietorshipFinancialInfo.SoleProprietorshipITRAndFinancials{
              sole_proprietorship_financial_info_id: fi.id
            }
            {fi, existing || new_s, :sole_proprietorship}
          else
            {nil, nil, :sole_proprietorship}
          end
        %Dash.Companies.Company{} = company ->
          fi = Map.get(company, :company_financial_info)
          if fi do
            existing = Map.get(fi, :company_itr_and_financials, []) |> List.first()
            new_s = %Dash.Companies.CompanyFinancialInfo.CompanyITRAndFinancials{
              company_financial_info_id: fi.id
            }
            {fi, existing || new_s, :company}
          else
            {nil, nil, :company}
          end
        %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
          fi = Map.get(pf, :partnership_firm_financial_info)
          if fi do
            existing = Map.get(fi, :partnership_firm_itr_and_financials, []) |> List.first()
            new_s = %Dash.PartnershipFirms.PartnershipFirmFinancialInfo.PartnershipFirmITRAndFinancial{
              partnership_firm_financial_info_id: fi.id
            }
            {fi, existing || new_s, :partnership_firm}
          else
            {nil, nil, :partnership_firm}
          end
      end

      content = if financial_info && itr_struct do
        form = ITRAndFinancials.create_form_action(itr_struct, entity_type_atom)
        ["live_component", %{
          id: "itr_financials_form_#{entity.id}",
          module: DashWeb.Components.Actions.CompoundFormComponent,
          application: application,
          current_user: user,
          container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
          save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
          form_data: %{forms: [form]}
        }]
      else
        ["text", "Financial information has not been created for this entity yet. Please save the entity first.", [class: "text-amber-600 p-4 bg-amber-50 rounded"]]
      end

      ["itr_#{entity.id}", "#{entity_type_display} - #{entity_name} - ITR", content]
    end)

    all_tabs = [summary_tab] ++ itr_tabs

    [
      ["itr_financials", "Upload Financial Documents",
        ["tabs", all_tabs]
      ]
    ]
  else
    [
      ["itr_financials", "Upload Financial Documents",
        ["text", "Please add applicants first before managing Upload Financial Documents."]
      ]
    ]
  end
end

######################################################################
#                  Other Income & Expenses Action                    #
######################################################################

# Other Income & Expenses Action - Summary + Entity tabs (SP and PF only)
other_income_expenses_action = fn application, user ->
  all_entities = get_all_entities.(application)

  # Filter to only Sole Proprietorships and Partnership Firms (Companies don't have this)
  applicable_entities = Enum.filter(all_entities, fn entity ->
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} -> true
      %Dash.PartnershipFirms.PartnershipFirm{} -> true
      _ -> false
    end
  end)

  if length(all_entities) == 0 do
    [
      ["other_income_expenses", "Other Income & Expenses",
        ["text", "Please add applicants first before managing Other Income & Expenses."]
      ]
    ]
  else
    if length(applicable_entities) == 0 do
      [
        ["other_income_expenses", "Other Income & Expenses",
          ["text", "No applicable entities. Other Income & Expenses applies to Sole Proprietorships and Partnership Firms only.", [class: "text-gray-600 p-4"]]
        ]
      ]
    else
      # Sort entities to ensure Applicant appears first
      sorted_entities = Enum.sort_by(applicable_entities, fn entity ->
        applicant_type = Map.get(entity, :applicant_type, "")
        if applicant_type == "Applicant", do: 0, else: 1
      end)

      # Summary tab - table showing other income status per entity
      headers = ["Entity Type", "Entity Name", "Status"]
      rows = sorted_entities
      |> Enum.map(fn entity ->
        entity_type_display = get_entity_type_display.(entity)
        entity_name = Map.get(entity, :name, "Unknown")

        # Check if other income exists for this entity
        financial_info = case entity do
          %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(entity, :sole_proprietorship_financial_info)
          %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(entity, :partnership_firm_financial_info)
        end

        other_income_list = if financial_info do
          case entity do
            %Dash.SoleProprietorships.SoleProprietorship{} -> Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, [])
            %Dash.PartnershipFirms.PartnershipFirm{} -> Map.get(financial_info, :partnership_firm_other_income_and_expenses, [])
          end
        else
          []
        end
        has_entry = length(other_income_list || []) > 0

        entry_status = case has_entry do
          true -> "Entry Added"
          false -> "No Entry"
        end

        [
          ["text", entity_type_display],
          ["text", entity_name],
          check_list_action.(has_entry, entry_status)
        ]
      end)

      table = ["table", ["Other Income & Expenses Status", [headers | rows]]]
      summary_tab = ["summary", "Summary", ["multi", [
        other_income_product_grid.(application, user),
        table
      ], [class: "p-4"]]]

      # Other income tabs for each applicable entity
      other_income_tabs = sorted_entities
      |> Enum.map(fn entity ->
        entity_type_display = get_entity_type_display.(entity)
        entity_name = Map.get(entity, :name, "Unknown")

        # Get financial_info and existing other income or create new struct
        {financial_info, other_income_struct} = case entity do
          %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
            fi = Map.get(sp, :sole_proprietorship_financial_info)
            if fi do
              existing = Map.get(fi, :sole_proprietorship_other_income_and_expenses, []) |> List.first()
              new_s = %Dash.SoleProprietorships.SoleProprietorshipFinancialInfo.SoleProprietorshipOtherIncomeAndExpenses{
                sole_proprietorship_financial_info_id: fi.id
              }
              {fi, existing || new_s}
            else
              {nil, nil}
            end
          %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
            fi = Map.get(pf, :partnership_firm_financial_info)
            if fi do
              existing = Map.get(fi, :partnership_firm_other_income_and_expenses, []) |> List.first()
              new_s = %Dash.PartnershipFirms.PartnershipFirmFinancialInfo.PartnershipFirmOtherIncomeAndExpenses{
                partnership_firm_financial_info_id: fi.id
              }
              {fi, existing || new_s}
            else
              {nil, nil}
            end
        end

        content = if financial_info && other_income_struct do
          form = OtherIncomeAndExpenses.create_form_action(other_income_struct)
          ["live_component", %{
            id: "other_income_form_#{entity.id}",
            module: DashWeb.Components.Actions.CompoundFormComponent,
            application: application,
            current_user: user,
            container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
            save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
            form_data: %{forms: [form]}
          }]
        else
          ["text", "Financial information has not been created for this entity yet. Please save the entity first.", [class: "text-amber-600 p-4 bg-amber-50 rounded"]]
        end

        ["other_income_#{entity.id}", "#{entity_type_display} - #{entity_name} - Other Income", content]
      end)

      all_tabs = [summary_tab] ++ other_income_tabs

      [
        ["other_income_expenses", "Other Income & Expenses",
          ["tabs", all_tabs]
        ]
      ]
    end
  end
end

######################################################################
#                  Property Docs and Affidavits Collection           #
######################################################################

affidavit_types = [
  ["Dual Name Affidavit", "Dual Name Affidavit"],
  ["Dual DOB Affidavit", "Dual DOB Affidavit"],
  ["Dual Address Affidavit", "Dual Address Affidavit"],
  ["Dual Signature Affidavit", "Dual Signature Affidavit"],
  ["Other Affidavit", "Other Affidavit"]
]

get_affidavit_layout = fn document_type ->
  [["attachments", document_type, "files"]]
end

entity_affidavit_action = fn application, user, entity ->
  entity_type_display = get_entity_type_display.(entity)
  entity_name = Map.get(entity, :name, "Unknown")
  kyc_info_field = get_kyc_info_field.(entity)
  existing_kyc_info = Map.get(entity, kyc_info_field, [])

  # Create affidavit forms using pattern matching
  affidavit_forms = case entity do
    %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Dual Name Affidavit" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Dual Name Affidavit"},
          layout: get_affidavit_layout.("Dual Name Affidavit")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Dual DOB Affidavit" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Dual DOB Affidavit"},
          layout: get_affidavit_layout.("Dual DOB Affidavit")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Dual Address Affidavit" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Dual Address Affidavit"},
          layout: get_affidavit_layout.("Dual Address Affidavit")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Dual Signature Affidavit" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Dual Signature Affidavit"},
          layout: get_affidavit_layout.("Dual Signature Affidavit")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Other Affidavit" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Other Affidavit"},
          layout: get_affidavit_layout.("Other Affidavit")
        )
      ]

    %Dash.Companies.Company{} = company ->
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Dual Name Affidavit" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "Dual Name Affidavit"},
          layout: get_affidavit_layout.("Dual Name Affidavit")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Dual DOB Affidavit" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "Dual DOB Affidavit"},
          layout: get_affidavit_layout.("Dual DOB Affidavit")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Dual Address Affidavit" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "Dual Address Affidavit"},
          layout: get_affidavit_layout.("Dual Address Affidavit")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Dual Signature Affidavit" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "Dual Signature Affidavit"},
          layout: get_affidavit_layout.("Dual Signature Affidavit")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Other Affidavit" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "Other Affidavit"},
          layout: get_affidavit_layout.("Other Affidavit")
        )
      ]

    %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Dual Name Affidavit" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "Dual Name Affidavit"},
          layout: get_affidavit_layout.("Dual Name Affidavit")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Dual DOB Affidavit" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "Dual DOB Affidavit"},
          layout: get_affidavit_layout.("Dual DOB Affidavit")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Dual Address Affidavit" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "Dual Address Affidavit"},
          layout: get_affidavit_layout.("Dual Address Affidavit")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Dual Signature Affidavit" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "Dual Signature Affidavit"},
          layout: get_affidavit_layout.("Dual Signature Affidavit")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Other Affidavit" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "Other Affidavit"},
          layout: get_affidavit_layout.("Other Affidavit")
        )
      ]
  end

  ["live_component",
    %{
      id: "affidavit_form_#{entity.id}",
      module: DashWeb.Components.Actions.CompoundFormComponent,
      application: application,
      current_user: user,
      container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
      save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
      form_data: %{ forms: affidavit_forms }
    }
  ]
end

# Unified property docs action - Summary tab + Entity tabs
property_docs_action = fn application, user ->
  all_entities = get_all_entities.(application)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    # Summary tab - table showing existing property docs and affidavits
    headers = ["Entity Type", "Entity Name", "Document Type", "Status"]
    rows = sorted_entities
    |> Enum.flat_map(fn entity ->
      entity_type_display = get_entity_type_display.(entity)
      entity_name = Map.get(entity, :name, "Unknown")
      kyc_info_field = get_kyc_info_field.(entity)
      kyc_docs = Map.get(entity, kyc_info_field, [])

      affidavit_types_list = ["Dual Name Affidavit", "Dual DOB Affidavit", "Dual Address Affidavit", "Dual Signature Affidavit", "Other Affidavit"]

      Enum.map(affidavit_types_list, fn affidavit_type ->
        exists = Enum.any?(kyc_docs, fn kyc_info ->
          Map.get(kyc_info, :document_type) == affidavit_type and
          Map.get(kyc_info, :attachments, %{}) != %{}
        end)

        affidavit_status = case exists do
          true -> "Uploaded"
          false -> "Not Uploaded"
        end

        [
          ["text", entity_type_display],
          ["text", entity_name],
          ["text", affidavit_type],
          check_list_action.(exists, affidavit_status)
        ]
      end)
    end)

    # Add property info row (application level)
    property_info_exists = case Map.get(application, :property_info, []) do
      [first | _] -> Map.get(first, :attachments, %{}) != %{}
      [] -> false
    end

    property_status = case property_info_exists do
      true -> "Uploaded"
      false -> "Not Uploaded"
    end

    property_row = [
      ["text", "Application"],
      ["text", "N/A"],
      ["text", "Property Documents"],
      check_list_action.(property_info_exists, property_status)
    ]

    table = ["table", ["Property Documents & Affidavits Status", [headers | rows ++ [property_row]]]]
    summary_tab = ["summary", "Summary", ["multi", [
      property_product_grid.(application, user),
      table
    ], [class: "p-4"]]]

    # Property info tab (application level)
    property_info_tab = DashWeb.Components.Actions.PropertyInfoActionTemplate.property_info_action(application, user)

    # Affidavit tabs for each entity
    affidavit_tabs = sorted_entities
    |> Enum.map(fn entity ->
      entity_type_display = get_entity_type_display.(entity)
      entity_name = Map.get(entity, :name, "Unknown")
      content = entity_affidavit_action.(application, user, entity)
      ["affidavit_#{entity.id}", "#{entity_type_display} - #{entity_name} - Affidavits", content]
    end)

    all_tabs = [summary_tab] ++ property_info_tab ++ affidavit_tabs

    [
      ["property_docs", "Property Documents & Affidavits",
        ["tabs", all_tabs]
      ]
    ]
  else
    [
      ["property_docs", "Property Documents & Affidavits",
        ["text", "Please add applicants first before managing Property Documents & Affidavits."]
      ]
    ]
  end
end

######################################################################
#                  Document Checklist Action                         #
######################################################################

document_checklist_action = fn application, user ->
  [
    ["document_checklist", "Document Checklist",
      ["multi", [
        ["text", "Document Upload Status Overview"],
        ["text", "Compare document requirements across UBL, Micro LAP/LAP, and SCF products."],
        [
          "multi",
          [
            [
              "multi",
              [
                [
                  "multi",
                  [
                    ["text", "Unsecured Business Loan [UBL]", [class: "font-semibold mb-2"]],
                    generate_document_checklist_tables.(application, ubl_document_categories)
                  ],
                  [class: "space-y-2"]
                ],
                [
                  "multi",
                  [
                    ["text", "Micro LAP / LAP", [class: "font-semibold mb-2"]],
                    generate_document_checklist_tables.(application, document_categories)
                  ],
                  [class: "space-y-2"]
                ],
                [
                  "multi",
                  [
                    ["text", "Supply Chain Finance [SCF]", [class: "font-semibold mb-2"]],
                    generate_document_checklist_tables.(application, scf_document_categories)
                  ],
                  [class: "space-y-2"]
                ]
              ],
              [class: "grid grid-cols-1 lg:grid-cols-3 gap-6"]
            ]
          ]
        ]
      ]]
    ]
  ]
end

######################################################################
#                    Lender Eligibility Checks                       #
######################################################################

# --- Utility Functions for Lender Eligibility ---
return_amount = fn x ->
  %{amount: val} = x
  val/100
end

calculate_age = fn
  nil -> 0
  x -> ((Date.diff(Date.utc_today(), x)) / 365) |> floor
end

date_diff_today = fn
  nil -> 0
  x -> Date.diff(Date.utc_today(), x)
end

calculate_emi = fn
  amount, annual_interest_rate, tenure_in_months ->
    monthly_interest_rate = annual_interest_rate / (12 * 100)
    numerator = amount * monthly_interest_rate * :math.pow(1 + monthly_interest_rate, tenure_in_months)
    denominator = :math.pow(1 + monthly_interest_rate, tenure_in_months) - 1
    emi = numerator / denominator
    emi
end

safe_downcase = fn
  nil -> ""
  x when is_binary(x) -> String.downcase(x)
  x -> x |> to_string() |> String.downcase()
end

# --- CLIX specific checks ---
clix_property_eligibility = fn application ->
  property = List.first(Map.get(application, :property_info, []), %{})
  property_type = Map.get(property, :property_type, "")
  occupancy = Map.get(property, :occupancy_status, "")
  is_under_construction = Map.get(property, :is_under_construction, false)
  tenants_count = Map.get(property, :tenants_count, 0)

  has_property = property != %{} and String.trim(to_string(property_type)) != ""
  normalized_type = safe_downcase.(property_type)
  recognized_type = normalized_type in ["residential", "commercial", "mixed use"]
  not_plot = normalized_type != "plot"
  not_under_construction = is_under_construction == false

  res_ok = if normalized_type == "residential" do
    occupancy in ["Self-Occupied", "Partly Rented"]
  else
    true
  end

  comm_ok = if normalized_type == "commercial" do
    occupancy in ["Self-Occupied", "Partly Rented"]
  else
    true
  end

  tenants_ok = tenants_count <= 5

  has_property and recognized_type and not_plot and not_under_construction and res_ok and comm_ok and tenants_ok
end

clix_geography_ok = fn application ->
  property = List.first(Map.get(application, :property_info, []), %{})
  if property == %{} or (not Map.has_key?(property, :distance_from_branch)) do
    false
  else
    Map.get(property, :distance_from_branch, 0) <= 75
  end
end

clix_age_ok = fn application ->
  lr = Map.get(application, :loan_requirement) || %{}
  tenure_months = Map.get(lr, :applied_loan_tenure, 0)

  Enum.all?(Map.get(application, :sole_proprietorships, []), fn sp ->
    age_now = calculate_age.(Map.get(sp, :dob))
    age_at_maturity = age_now + (tenure_months / 12)

    is_income_considered = Map.get(sp, :is_income_considered, true)
    is_property_owner = Map.get(sp, :is_property_owner, false)
    employment_type = safe_downcase.(Map.get(sp, :employment_type, ""))
    is_pensioner = Map.get(sp, :is_pensioner, false)

    min_age = if (not is_income_considered) and (not is_property_owner), do: 18, else: 21

    max_at_maturity =
      cond do
        employment_type == "salaried" -> 60
        is_pensioner -> 65
        employment_type in ["senp", "sep", "self employed", "self-employed", "professional"] -> 65
        (not is_income_considered) and (not is_property_owner) -> 75
        true -> 65
      end

    age_now >= min_age and age_at_maturity <= max_at_maturity
  end)
end

clix_bureau_ok = fn application ->
  sole_proprietorships = Map.get(application, :sole_proprietorships, [])

  has_any_ci = Enum.any?(sole_proprietorships, fn sp ->
    Enum.any?(sp.sole_proprietorship_credit_info || [], fn _ -> true end)
  end)
  if Enum.empty?(sole_proprietorships) or (not has_any_ci) do
    false
  else
  Enum.all?(sole_proprietorships, fn sp ->
    score_ok = Enum.any?(sp.sole_proprietorship_credit_info || [], fn ci ->
      Map.get(ci, :credit_score, 0) >= 650
    end)

    writeoff_ok = Enum.all?(sp.sole_proprietorship_credit_info || [], fn ci ->
      Enum.all?(ci.sole_proprietorship_existing_loans || [], fn loan ->
        status = Map.get(loan, :loan_status, "")
        last_report_date = Map.get(loan, :last_report_date)
        not (status in ["write-off", "settled", "restructured"] and (date_diff_today.(last_report_date) < 730))
      end)
    end)

    dpd_ok = Enum.all?(sp.sole_proprietorship_credit_info || [], fn ci ->
      Enum.all?(ci.sole_proprietorship_existing_loans || [], fn loan ->
        (Map.get(loan, :dpd_over_30_in_6m, 0) || 0) == 0 and
        (Map.get(loan, :dpd_over_60_in_12m, 0) || 0) == 0 and
        (Map.get(loan, :dpd_over_90_in_24m, 0) || 0) == 0
      end)
    end)

    score_ok and writeoff_ok and dpd_ok
  end)
  end
end

clix_bounce_policy_ok = fn application ->
  sps = Map.get(application, :sole_proprietorships, [])
  has_accounts = Enum.any?(sps, fn sp ->
    Map.get(sp, :sole_proprietorship_financial_info, %{})
    |> Map.get(:sole_proprietorship_bank_accounts, [])
    |> Enum.any?(fn _ -> true end)
  end)
  if Enum.empty?(sps) or (not has_accounts) do
    false
  else
  Enum.all?(sps, fn sp ->
    accounts = Map.get(sp, :sole_proprietorship_financial_info, %{}) |> Map.get(:sole_proprietorship_bank_accounts, [])
    sum_12m = Enum.reduce(accounts, 0, fn ba, acc -> (Map.get(ba, :emi_bounces_in_12m, Map.get(ba, :emi_bounces, 0)) || 0) + acc end)
    sum_6m = Enum.reduce(accounts, 0, fn ba, acc -> (Map.get(ba, :emi_bounces_in_6m, 0) || 0) + acc end)
    sum_12m <= 3 and sum_6m == 0
  end)
  end
end

clix_ltv_ok = fn application ->
  property = List.first(Map.get(application, :property_info, []), %{})
  mv = Map.get(property, :market_value, %{amount: 0}) |> return_amount.()
  property_type = safe_downcase.(Map.get(property, :property_type, ""))
  program = safe_downcase.(Map.get(application, :income_program_type, "assessed"))

  lr = Map.get(application, :loan_requirement) || %{}
  loan_amt = Map.get(lr, :applied_loan_amount, %{amount: 0}) |> return_amount.()
  ltv = if mv > 0, do: (loan_amt / mv) * 100, else: 0

  cap =
    case {property_type, program} do
      {"residential", "documented"} -> 60
      {"residential", _} -> 50
      {"commercial", "documented"} -> 50
      {"commercial", _} -> 40
      _ -> 50
    end

  mv > 0 and loan_amt > 0 and (property_type in ["residential", "commercial"]) and ltv <= cap
end

clix_foir_ok = fn application ->
  program = safe_downcase.(Map.get(application, :income_program_type, "assessed"))

  loan_requirement = Map.get(application, :loan_requirement) || %{}
  loan_amount = Map.get(loan_requirement, :applied_loan_amount, %{amount: 0}) |> return_amount.()
  monthly_emi = if loan_amount > 0, do: calculate_emi.(loan_amount, Map.get(loan_requirement, :applied_loan_interest, 0), Map.get(loan_requirement, :applied_loan_tenure, 0)), else: 0

  net_income = Enum.reduce(Map.get(application, :sole_proprietorships, []), 0, fn sp, income ->
    (Map.get(sp, :declared_income, 0) || 0) + income
  end)

  obligations = 0
  foir = if net_income > 0, do: ((obligations + monthly_emi) / net_income) * 100, else: 0

  case program do
    "documented" ->
      (monthly_emi > 0 and net_income > 0) and (cond do
        net_income >= 50_001 -> foir <= 60
        net_income >= 25_001 -> foir <= 55
        true -> foir <= 55
      end)
    "semi_documented" -> monthly_emi > 0 and net_income > 0 and foir <= 50
    _ -> monthly_emi > 0 and net_income > 0 and foir <= 50
  end
end

clix_checklist_action = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(clix_property_eligibility.(application), "Property eligibility (no plot/under-construction; occupancy rules; tenants≤5)"),
      check_list_action.(clix_geography_ok.(application), "Geography ≤ 75 km from branch"),
      check_list_action.(clix_age_ok.(application), "Age policy (min age & max at maturity per profile)"),
      check_list_action.(clix_bureau_ok.(application), "Bureau policy (score≥650; no write-off/settlement in 24M; clean DPD)"),
      check_list_action.(clix_bounce_policy_ok.(application), "Bounce policy (≤3 in 12M and 0 in last 6M)"),
      check_list_action.(clix_ltv_ok.(application), "LTV within program cap"),
      check_list_action.(clix_foir_ok.(application), "FOIR within program cap")
    ],
    [class: "space-y-1"]
  ]
end

# --- Quasi Secured specific checks ---
quasi_female_applicant_present = fn application ->
  Enum.any?(Map.get(application, :sole_proprietorships, []), fn sp ->
    safe_downcase.(Map.get(sp, :gender, "")) == "female"
  end)
end

quasi_coapplicant_present = fn application ->
  Enum.any?(Map.get(application, :sole_proprietorships, []), fn sp ->
    Map.get(sp, :applicant_type, "") == "Co-Applicant"
  end)
end

quasi_udhyam_present = fn application ->
  Enum.any?(Map.get(application, :sole_proprietorships, []), fn sp ->
    Enum.any?(Map.get(sp, :sole_proprietorship_kyc_info, []), fn ki ->
      safe_downcase.(Map.get(ki, :document_type, "")) in ["udhyam", "udyam", "udhyam msme certificate", "udyam msme certificate"] and Map.get(ki, :verification_status, "") == "Yes"
    end)
  end)
end

quasi_income_thresholds_ok = fn application ->
  sps = Map.get(application, :sole_proprietorships, [])
  total_income = Enum.reduce(sps, 0, fn sp, acc -> (Map.get(sp, :declared_income, 0) || 0) + acc end)
  primary_ok = Enum.any?(sps, fn sp -> (Map.get(sp, :declared_income, 0) || 0) >= 10_000 end)
  total_income >= 20_000 and primary_ok
end

quasi_bureau_ok = fn application ->
  sps = Map.get(application, :sole_proprietorships, [])
  has_any_ci = Enum.any?(sps, fn sp -> Enum.any?(sp.sole_proprietorship_credit_info || [], fn _ -> true end) end)
  if Enum.empty?(sps) or (not has_any_ci) do
    false
  else
    Enum.all?(sps, fn sp ->
      score_ok = Enum.any?(sp.sole_proprietorship_credit_info || [], fn ci ->
        bureau = safe_downcase.(Map.get(ci, :credit_bureau, ""))
        score = Map.get(ci, :credit_score, 0)
        cond do
          bureau in ["crif", "crif highmark", "highmark"] -> score >= 600
          bureau in ["cibil", "equifax"] -> score >= 650
          true -> score >= 650
        end
      end)

      writeoff_12m_ok = Enum.all?(sp.sole_proprietorship_credit_info || [], fn ci ->
        Enum.all?(ci.sole_proprietorship_existing_loans || [], fn loan ->
          status = Map.get(loan, :loan_status, "")
          last_report_date = Map.get(loan, :last_report_date)
          not (status in ["write-off", "settled", "restructured"] and (date_diff_today.(last_report_date) < 365))
        end)
      end)

      dpd_90_ok = Enum.all?(sp.sole_proprietorship_credit_info || [], fn ci ->
        Enum.all?(ci.sole_proprietorship_existing_loans || [], fn loan ->
          (Map.get(loan, :dpd_over_90_in_12m, 0) || 0) == 0 and (Map.get(loan, :dpd_over_90_in_24m, 0) || 0) == 0
        end)
      end)

      score_ok and writeoff_12m_ok and dpd_90_ok
    end)
  end
end

quasi_banking_ok = fn application ->
  loan_requirement = Map.get(application, :loan_requirement) || %{}
  loan_amount = Map.get(loan_requirement, :applied_loan_amount, %{amount: 0}) |> return_amount.()
  monthly_emi = if loan_amount > 0, do: calculate_emi.(loan_amount, Map.get(loan_requirement, :applied_loan_interest, 0), Map.get(loan_requirement, :applied_loan_tenure, 0)), else: 0

  sps = Map.get(application, :sole_proprietorships, [])
  aob_sum = Enum.reduce(sps, 0, fn sp, acc ->
    Map.get(sp, :sole_proprietorship_financial_info, %{})
    |> Map.get(:sole_proprietorship_bank_accounts, [])
    |> Enum.map(fn ba -> Map.get(ba, :average_balance, 0) || 0 end)
    |> Enum.sum()
    |> Kernel.+(acc)
  end)

  has_accounts = Enum.any?(sps, fn sp ->
    Map.get(sp, :sole_proprietorship_financial_info, %{})
    |> Map.get(:sole_proprietorship_bank_accounts, [])
    |> Enum.any?(fn _ -> true end)
  end)

  has_accounts and monthly_emi > 0 and aob_sum >= 0.5 * monthly_emi
end

quasi_business_vintage_ok = fn application ->
  Enum.any?(Map.get(application, :sole_proprietorships, []), fn sp ->
    Enum.any?(Map.get(sp, :sole_proprietorship_business_info, []), fn bi ->
      (Map.get(bi, :years_in_business, 0) || 0) >= 2
    end)
  end)
end

quasi_age_ok = fn application ->
  lr = Map.get(application, :loan_requirement) || %{}
  tenure_months = Map.get(lr, :applied_loan_tenure, 0)

  sps = Map.get(application, :sole_proprietorships, [])
  if Enum.empty?(sps) do
    false
  else
  Enum.all?(sps, fn sp ->
    age_now = calculate_age.(Map.get(sp, :dob))
    age_at_maturity = age_now + (tenure_months / 12)
    is_primary = Map.get(sp, :is_primary_income_earner, Map.get(sp, :applicant_type, "") == "Applicant")

    min_age = if is_primary, do: 24, else: 18
    max_at_maturity = 65

    age_now >= min_age and age_at_maturity <= max_at_maturity
  end)
  end
end

quasi_property_ok = fn application ->
  property = List.first(Map.get(application, :property_info, []), %{})
  property_type = safe_downcase.(Map.get(property, :property_type, ""))
  occupancy = Map.get(property, :occupancy_status, "")
  construction_percent = Map.get(property, :construction_completion_percent, 100)
  is_under_construction = Map.get(property, :is_under_construction, false)

  has_property = property != %{} and String.trim(to_string(property_type)) != ""
  recognized_type = property_type in ["residential", "commercial", "mixed use"]
  occupancy_ok = occupancy in ["Self-Occupied", "Partly Rented", "Mixed Use Self-Occupied"]
  ucr_ok = if is_under_construction, do: construction_percent >= 80, else: true

  has_property and recognized_type and case property_type do
    "residential" -> occupancy_ok and ucr_ok
    "commercial" -> occupancy_ok and ucr_ok
    "mixed use" -> occupancy_ok and ucr_ok
    _ -> false
  end
end

quasi_ltv_ok = fn application ->
  property = List.first(Map.get(application, :property_info, []), %{})
  mv = Map.get(property, :market_value, %{amount: 0}) |> return_amount.()
  construction_type = safe_downcase.(Map.get(property, :construction_type, "rcc"))
  property_type = safe_downcase.(Map.get(property, :property_type, "residential"))
  occupancy = Map.get(property, :occupancy_status, "")
  is_under_construction = Map.get(property, :is_under_construction, false)

  lr = Map.get(application, :loan_requirement) || %{}
  loan_amt = Map.get(lr, :applied_loan_amount, %{amount: 0}) |> return_amount.()
  ltv = if mv > 0, do: (loan_amt / mv) * 100, else: 0

  base_cap =
    case {property_type, construction_type} do
      {"residential", "rcc"} -> 60
      {"residential", _} -> 50
      {"commercial", "rcc"} -> 50
      {"commercial", _} -> 45
      _ -> 50
    end

  cap = if occupancy == "Partly Rented" or is_under_construction, do: base_cap - 5, else: base_cap

  mv > 0 and loan_amt > 0 and (property_type in ["residential", "commercial"]) and ltv <= cap
end

quasi_checklist_action = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(quasi_age_ok.(application), "Age policy (primary ≥24; others ≥18; maturity ≤65)"),
      check_list_action.(quasi_coapplicant_present.(application), "Co-applicant present"),
      check_list_action.(quasi_female_applicant_present.(application), "At least one female applicant"),
      check_list_action.(quasi_udhyam_present.(application), "Udhyam registration present and verified"),
      check_list_action.(quasi_business_vintage_ok.(application), "Business vintage ≥ 24 months"),
      check_list_action.(quasi_income_thresholds_ok.(application), "Income thresholds (primary ≥₹10k; family ≥₹20k)"),
      check_list_action.(quasi_bureau_ok.(application), "Bureau policy (score; no write-off in 12M; no 90+ DPD)"),
      check_list_action.(quasi_banking_ok.(application), "Banking norms (ABB ≥ 0.5× proposed EMI)"),
      check_list_action.(quasi_property_ok.(application), "Property eligibility (occupancy; ≥80% if under-construction)"),
      check_list_action.(quasi_ltv_ok.(application), "LTV within property-type cap")
    ],
    [class: "space-y-1"]
  ]
end

# Side-by-side comparison action
lender_comparison_checklist_action = fn application, user ->
  [
    "multi",
    [
      [
        "multi",
        [
          [
            "multi",
            [
              ["text", "Lender 1", [class: "font-semibold mb-1"]],
              clix_checklist_action.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Lender 2", [class: "font-semibold mb-1"]],
              quasi_checklist_action.(application, user)
            ],
            [class: "space-y-2"]
          ],
        ],
        [class: "grid grid-cols-1 md:grid-cols-2 gap-6"]
      ]
    ]
  ]
end

######################################################################
#                    Loan Eligibility Checks                        #
######################################################################

# --- UBL product eligibility checks ---
ubl_product_eligibility_checklist = fn application, _user ->
  loan_amt = get_loan_amount_rupees.(application)
  itr_required = loan_amt > 99_000
  itr_ok = check_itr_present.(application)
  itr_passes = (itr_required == false) or itr_ok
  [
    "multi",
    [
      check_list_action.(length(get_all_entities.(application)) >= min_applicants_required, "Minimum #{min_applicants_required} applicants"),
      check_list_action.(check_female_family_member.(application), "Female family member among applicants"),
      check_list_action.(check_mandatory_kyc_documents.(application), "KYC complete for all applicants"),
      check_list_action.(check_primary_kyb_doc.(application, "Udyam"), "Udyam certificate uploaded"),
      check_list_action.(check_primary_kyb_doc.(application, "CPV"), "CPV uploaded"),
      check_list_action.(check_primary_kyb_doc.(application, "Ownership Proof"), "Ownership proof uploaded"),
      check_list_action.(has_any_bank_account.(application), "At least one bank account added"),
      check_list_action.(has_bank_account_with_statements.(application), "Bank statements uploaded"),
      check_list_action.(check_bounce_policy_ubl.(application), "Bounce policy (0 in 6M; ≤3 in 12M)"),
      check_list_action.(itr_passes, "ITR required when loan > ₹99,000"),
      check_list_action.(check_verification_present.(application, "Residence"), "Residence verification created"),
      check_list_action.(check_verification_present.(application, "Business"), "Business verification created")
    ],
    [class: "space-y-1"]
  ]
end

# --- Micro LAP / LAP product eligibility checks ---
lap_product_eligibility_checklist = fn application, user ->
  quasi_checklist_action.(application, user)
end

# --- SCF product eligibility checks ---
scf_product_eligibility_checklist = fn application, _user ->
  abb = sum_average_bank_balance.(application)
  [
    "multi",
    [
      check_list_action.(length(get_all_entities.(application)) >= 1, "Minimum 1 applicant"),
      check_list_action.(check_mandatory_kyc_documents.(application), "KYC complete for all applicants"),
      check_list_action.(check_primary_kyb_doc.(application, "Udyam"), "Udyam certificate uploaded"),
      check_list_action.(has_bank_account_with_statements.(application), "Bank statements uploaded"),
      check_list_action.(abb >= 100_000, "ABB ≥ ₹1,00,000"),
      ["text", "CPV / Ownership proof — N/A for SCF", [class: "text-gray-500 text-sm"]],
      ["text", "Property documents — N/A for SCF", [class: "text-gray-500 text-sm"]],
      ["text", "ITR & financials — N/A for SCF", [class: "text-gray-500 text-sm"]]
    ],
    [class: "space-y-1"]
  ]
end

# Side-by-side comparison action for all three loan products
loan_comparison_checklist_action = fn application, user ->
  [
    "multi",
    [
      [
        "multi",
        [
          [
            "multi",
            [
              ["text", "Unsecured Business Loan [UBL]", [class: "font-semibold mb-1"]],
              ubl_product_eligibility_checklist.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Micro LAP / LAP", [class: "font-semibold mb-1"]],
              lap_product_eligibility_checklist.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Supply Chain Finance [SCF]", [class: "font-semibold mb-1"]],
              scf_product_eligibility_checklist.(application, user)
            ],
            [class: "space-y-2"]
          ],
        ],
        [class: "grid grid-cols-1 lg:grid-cols-3 gap-6"]
      ]
    ]
  ]
end

# Loan Eligibility Action
loan_eligibility_action = fn application, user ->
  [
    ["loan_eligibility", "Loan Eligibility", loan_comparison_checklist_action.(application, user)]
  ]
end

# Lender Eligibility Action
lender_eligibility_action = fn application, user ->
  [
    ["lender_eligibility", "Lender Eligibility", lender_comparison_checklist_action.(application, user)]
  ]
end

actions = fn application, user ->
    manage_applicant_action.(application, user) ++
    edit_applicant_action.(application, user) ++
    credit_check_action.(application, user) ++                  # Credit Soft Pull (Equifax Lite)
    kyc_kyb_action.(application, user) ++                       # Unified
    bank_accounts_action.(application, user) ++                 # Bank Accounts + Banking Analysis
    verification_details_action.(application, user) ++          # Unified
    itr_financials_action.(application, user) ++                # Split - ITR
    other_income_expenses_action.(application, user) ++         # Split - Other Income
    property_docs_action.(application, user) ++                 # Unified
    document_checklist_action.(application, user) ++
    loan_eligibility_action.(application, user) ++              # Loan Eligibility
    lender_eligibility_action.(application, user)               # Lender Eligibility
end
