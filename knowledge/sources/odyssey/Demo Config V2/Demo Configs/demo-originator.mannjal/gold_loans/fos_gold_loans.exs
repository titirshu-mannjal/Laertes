product_id = "6e2581a7-46b3-45dc-bb8c-de0592b82f78"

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
  # Added KYB docs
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
mandatory_kyc_document_types = ["PAN", "Aadhar", "Consent Letter"]
optional_kyc_document_types = ["Voter ID", "Driving License", "Passport"]

# New Constants
core_kyc_document_types = ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport"]
min_kyc_docs_required = 3

alias DashWeb.Components.Actions.ChecklistActionTemplate
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.ApplicantWithoutBureau
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.KycInfo
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.VerificationDetails
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.BankAccount
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.BankingAnalysis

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
check_icon = fn check_result ->
  if check_result,
    do: "hero-check-circle h-4 w-4 text-green-500 flex-none",
    else: "hero-x-circle h-4 w-4 text-red-500 flex-none"
end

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
      ["text", "", [class: check_icon.(check_result)]],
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

  consent_uploaded = Enum.any?(kyc_docs, fn kyc_info ->
    Map.get(kyc_info, :document_type, "") == "Consent Letter" and
    Map.get(kyc_info, :attachments, %{}) != %{}
  end)

  # Count uploaded mandatory documents
  uploaded_count = [pan_uploaded, aadhaar_uploaded, consent_uploaded]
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
check_consent_present = fn applicant -> check_kyb_doc_present.(applicant, "Consent Letter") end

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
    document_type in ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport", "Consent Letter",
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
  {"KYC (Know Your Customer   Personal Identity Proof)", [
    "PAN", "Aadhar", "Voter ID", "Driving License", "Passport", "Consent Letter"
  ]},
  {"KYB (Know Your Business   Business Proof)", [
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
  kyc_docs = ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport", "Consent Letter"]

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

generate_document_checklist_tables = fn application ->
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
    all_rows = Enum.flat_map(document_categories, fn {category_name, document_types} ->
      # Add category header row - make all category headers bold
      formatted_category_name = ["text", category_name, [class: "font-bold"]]

      category_header = [formatted_category_name] ++
                       List.duplicate([""], length(sorted_entities))

        # Generate rows for documents in this category
        document_rows = Enum.map(document_types, fn document_type ->
          # Check if any entity has this document uploaded
          should_show_document = cond do
            # Special handling for KYC documents - show if any entity has uploaded it
            document_type in ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport", "Consent Letter"] ->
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
              document_type in ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport", "Consent Letter"] ->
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
                ["text", "[OK] #{status}"]
              else
                if status == "Not Applicable" do
                  ["text", "[NA] #{status}"]
                else
                  ["text", "[Missing] #{status}"]
                end
              end
            else
              # This shouldn't happen with current logic, but just in case
              ["text", ""]
            end
          end)

          [["text", "  #{document_type}"]] ++ entity_statuses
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

    # Check if all entities have PAN, Aadhar, and Consent Letter uploaded (with attachments)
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

      consent_uploaded = Enum.any?(kyc_docs, fn kyc_info ->
        Map.get(kyc_info, :document_type, "") == "Consent Letter" and
        has_attachments.(Map.get(kyc_info, :attachments))
      end)

      pan_uploaded and aadhar_uploaded and consent_uploaded
    end)

    all_entities_have_kyc
  end
end

######################################################################
#         Create Applicant without Bureau Check actions              #
######################################################################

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
      text: "Mandatory KYC documents (PAN, Aadhar, Consent Letter) should be uploaded for all applicants"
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

    consent_uploaded = Enum.any?(kyc_docs, fn kyc_info ->
      Map.get(kyc_info, :document_type, "") == "Consent Letter" and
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
      check_list_action.(aadhaar_uploaded, "Aadhaar Document"),
      check_list_action.(consent_uploaded, "Consent Letter")
    ], [class: "space-y-1"]]

    [
      ["text", "#{Map.get(entity, :name, "Not Specified")} (#{Map.get(entity, :applicant_type, "Not Specified")})"],
      ["text", entity_type_display],
      ChecklistActionTemplate.checklist_action_auto_text([
        %{
          check_fn: fn _application, _user ->
            kyc_info_field = get_kyc_info_field.(entity)
            Map.get(entity, kyc_info_field, [])
            |> Enum.any?(fn kyc_info ->
              Map.get(kyc_info, :document_type) == "PAN" and Map.get(kyc_info, :attachments) not in [nil, %{}]
            end)
          end
        }
      ]),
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

manage_applicant_action = fn application, user ->
  all_entities = get_all_entities.(application)

  # Summary tab with checklist, table, and mandatory docs message
  summary_content = if length(all_entities) < max_applicants_allowed do
    ["multi", [
      application_checklist_action.(application, user),
      applicant_table_action.(application, user),
      ["text", "  Mandatory Documents Required:", [class: "font-semibold text-gray-700 mb-2"]],
      ["text", "  PAN Document with Number", [class: "text-red-600 text-sm mb-1"]],
      ["text", "  Aadhaar Document with Number", [class: "text-red-600 text-sm mb-1"]],
      ["text", "  Consent Letter", [class: "text-red-600 text-sm mb-1"]],
      ["text", "All documents must be uploaded and verified before proceeding.", [class: "text-gray-600 text-xs mb-4 p-2 bg-yellow-50 border-l-4 border-yellow-400"]],
      ["text", "Select a tab above to create a new applicant.", [class: "text-sm text-gray-600 italic"]]
    ]]
  else
    ["multi", [
      application_checklist_action.(application, user),
      applicant_table_action.(application, user),
      ["text", "Maximum of #{max_applicants_allowed} applicants limit reached", [class: "text-sm text-amber-600 p-4 bg-amber-50 border-l-4 border-amber-400"]]
    ]]
  end

  summary_tab = ["summary", "Summary", summary_content]

  # Create entity tabs (only if we can add more applicants)
  entity_tabs = if length(all_entities) < max_applicants_allowed do
    create_sole_prop_tab = [
      "create_sole_proprietorship",
      "Enter Borrower Info",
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
              ),
              # Consent Letter - Mandatory
              KycInfo.create_form_action(%Dash.SoleProprietorships.KycInfo{document_type: "Consent Letter"},
                layout: [["attachments", "Consent Letter *", "files"]],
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
              ),
              # Consent Letter - Mandatory
              KycInfo.create_form_action(%Dash.Companies.KycInfo{document_type: "Consent Letter"},
                layout: [["attachments", "Consent Letter *", "files"]],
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
              ),
              # Consent Letter - Mandatory
              KycInfo.create_form_action(%Dash.PartnershipFirms.KycInfo{document_type: "Consent Letter"},
                layout: [["attachments", "Consent Letter *", "files"]],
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

  # Define stages in order to check if we're past Lead/Application stages (edit disabled after Sanction)
  stages_after_capture = [
    "Sanction",
    "Pre-Disbursal Compliance",
    "Disbursement",
    "Active Monitoring",
    "Delinquency",
    "Auction",
    "Closure"
  ]

  # Normalize stage name (trim whitespace, handle case variations)
  normalized_stage = if current_stage, do: String.trim(to_string(current_stage)), else: nil

  # Check if current stage is after Application Capture (edit disabled)
  is_edit_disabled = cond do
    normalized_stage == nil -> false
    normalized_stage in ["Lead Creation", "Application Capture", "Gold Appraisal & PD", "Credit & PSL Classification"] -> false
    normalized_stage in stages_after_capture -> true
    Enum.any?(stages_after_capture, fn stage -> String.contains?(normalized_stage || "", stage) end) -> true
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

      # Return tab definition with format: "Name (Applicant Type) - Edit"
      applicant_type = Map.get(entity, :applicant_type, "")
      ["edit_applicant_#{entity.id}", "#{entity_name} (#{applicant_type}) - Edit", edit_form]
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
    field not in ["type_of_verification", "place_of_verification", "verification_on", "visit_by", "verification_by"]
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
  field not in ["type_of_verification", "place_of_verification", "verification_on", "visit_by", "verification_by"]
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

entity_verification_details_action = fn application, user, entity ->
  entity_type_display = get_entity_type_display.(entity)
  entity_name = Map.get(entity, :name, "Unknown")

  # Get existing verification details using pattern matching
  verification_details_field = get_verification_details_field.(entity)
  existing_verification_details = Map.get(entity, verification_details_field, []) || []

  # Find existing residence verification details
  residence_verification = Enum.find(existing_verification_details, fn vd ->
    Map.get(vd, :type_of_verification) == "Residence"
  end)

  # Create verification details structs based on entity type
  residence_verification_data = case entity do
    %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
      residence_verification || %Dash.SoleProprietorships.VerificationDetails{
        sole_proprietorship_id: sp.id,
        type_of_verification: "Residence"
      }
    %Dash.Companies.Company{} = company ->
      residence_verification || %Dash.Companies.VerificationDetails{
        company_id: company.id,
        type_of_verification: "Residence"
      }
    %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
      residence_verification || %Dash.PartnershipFirms.VerificationDetails{
        partnership_firm_id: pf.id,
        type_of_verification: "Residence"
      }
  end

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
              layout: verification_details_form_fields,
              udf_schema: verification_details_udf_schema
            )
          ]
        }
      }
    ]
  ]

  not_applicable_tab = [
    "not_applicable_#{entity.id}",
    "Business",
    ["text", "Business verification is not applicable for #{entity_type_display}.", [class: "text-gray-600 p-4"]]
  ]

  # Return tabs based on entity type:
  # - Sole Proprietorship: Residence tab only (no Business tab)
  # - Company/Partnership Firm: "Not Applicable" tab
  case entity do
    %Dash.SoleProprietorships.SoleProprietorship{} ->
      [residence_tab]
    _ ->
      # Company and Partnership Firm show "not applicable"
      [not_applicable_tab]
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
    # Sole Proprietorship: Residence only
    # Company/Partnership Firm: Not Applicable
    headers = ["Applicant/Guarantor Name", "Verification Type", "Status"]
    rows = sorted_entities
    |> Enum.map(fn entity ->
      entity_name = Map.get(entity, :name, "Unknown")
      verification_details_field = get_verification_details_field.(entity)
      verification_details = Map.get(entity, verification_details_field, [])

      case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} ->
          residence_exists = Enum.any?(verification_details, fn vd ->
            Map.get(vd, :type_of_verification) == "Residence"
          end)
          [
            ["text", entity_name],
            ["text", "Residence"],
            check_list_action.(residence_exists, if(residence_exists, do: "Created", else: "Not Created"))
          ]
        _ ->
          # Company and Partnership Firm - Not Applicable
          [
            ["text", entity_name],
            ["text", "Business"],
            ["text", "Not Applicable", [class: "text-gray-500 italic"]]
          ]
      end
    end)

    table = ["table", ["Verification Details Status", [headers | rows]]]
    summary_tab = ["summary", "Summary", ["multi", [table], [class: "p-4"]]]

    # Entity tabs for create/edit
    entity_tabs = sorted_entities
    |> Enum.flat_map(fn entity ->
      entity_type_display = get_entity_type_display.(entity)
      entity_name = Map.get(entity, :name, "Unknown")
      applicant_type = Map.get(entity, :applicant_type, "")
      tabs = entity_verification_details_action.(application, user, entity)

      # Format tabs with name and applicant type
      Enum.map(tabs, fn [tab_id, verification_type, content] ->
        ["#{tab_id}_#{entity.id}", "#{entity_name} (#{applicant_type}) - #{verification_type}", content]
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
        ),
        # Find or create Consent Letter
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Consent Letter" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Consent Letter"},
          layout: [["attachments", "Consent Letter", "files"]]
        )
      ]

    %Dash.Companies.Company{} = company ->
      # Company KYC: Only PAN (business PAN) - personal identity docs not applicable
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "PAN" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "PAN"},
          layout: kyc_kyb_info_layout.("Company PAN", "Company PAN Number")
        ),
        # Find or create Consent Letter
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Consent Letter" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "Consent Letter"},
          layout: [["attachments", "Consent Letter", "files"]]
        )
      ]

    %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
      # Partnership Firm KYC: Only PAN (firm PAN) - personal identity docs not applicable
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "PAN" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "PAN"},
          layout: kyc_kyb_info_layout.("Firm PAN", "Firm PAN Number")
        ),
        # Find or create Consent Letter
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Consent Letter" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "Consent Letter"},
          layout: [["attachments", "Consent Letter", "files"]]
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

# # Generates content for primary entity's KYB tab
# entity_kyb_action = fn application, user, primary_entity ->
#   # Calculate status for each KYB doc
#   udyam_uploaded = check_udyam_present.(primary_entity)
#   cpv_uploaded = check_cpv_present.(primary_entity)
#   ownership_proof_uploaded = check_ownership_proof_present.(primary_entity)

#   # Generate status indicators
#   udyam_status = check_list_action.(udyam_uploaded, "Udyam Uploaded")
#   cpv_status = check_list_action.(cpv_uploaded, "CPV Uploaded")
#   ownership_proof_status = check_list_action.(ownership_proof_uploaded, "Ownership Proof Uploaded")

#   # Get existing KYC info using pattern matching
#   kyc_info_field = get_kyc_info_field.(primary_entity)
#   existing_kyc_info = Map.get(primary_entity, kyc_info_field, [])

#   # Create KYB forms using pattern matching
#   kyb_forms = case primary_entity do
#     %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
#       [
#         KycInfo.create_form_action(
#           Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Udyam" end) ||
#           %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Udyam"},
#           layout: kyc_kyb_info_layout.("Udyam", "Udyam Registration Number")
#         ),
#         KycInfo.create_form_action(
#           Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "CPV" end) ||
#           %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "CPV"},
#           layout: kyc_kyb_info_layout.("CPV", "CPV")
#         ),
#         KycInfo.create_form_action(
#           Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Ownership Proof" end) ||
#           %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Ownership Proof"},
#           layout: kyc_kyb_info_layout.("(Ebill, Water bill, Gas bill, Telephone bill, etc.)", "Ownership Proof")
#         )
#       ]

#     %Dash.Companies.Company{} = company ->
#       [
#         KycInfo.create_form_action(
#           Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Udyam" end) ||
#           %Dash.Companies.KycInfo{company_id: company.id, document_type: "Udyam"},
#           layout: kyc_kyb_info_layout.("Udyam", "Udyam Registration Number")
#         ),
#         KycInfo.create_form_action(
#           Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "CPV" end) ||
#           %Dash.Companies.KycInfo{company_id: company.id, document_type: "CPV"},
#           layout: kyc_kyb_info_layout.("CPV", "CPV")
#         ),
#         KycInfo.create_form_action(
#           Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Ownership Proof" end) ||
#           %Dash.Companies.KycInfo{company_id: company.id, document_type: "Ownership Proof"},
#           layout: kyc_kyb_info_layout.("(Ebill, Water bill, Gas bill, Telephone bill, etc.)", "Ownership Proof")
#         )
#       ]

#     %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
#       [
#         KycInfo.create_form_action(
#           Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Udyam" end) ||
#           %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "Udyam"},
#           layout: kyc_kyb_info_layout.("Udyam", "Udyam Registration Number")
#         ),
#         KycInfo.create_form_action(
#           Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "CPV" end) ||
#           %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "CPV"},
#           layout: kyc_kyb_info_layout.("CPV", "CPV")
#         ),
#         KycInfo.create_form_action(
#           Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Ownership Proof" end) ||
#           %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "Ownership Proof"},
#           layout: kyc_kyb_info_layout.("(Ebill, Water bill, Gas bill, Telephone bill, etc.)", "Ownership Proof")
#         )
#       ]
#   end

#   kyb_component = ["live_component", %{
#     id: "kyb_form_#{primary_entity.id}",
#     module: DashWeb.Components.Actions.CompoundFormComponent,
#     application: application,
#     current_user: user,
#     container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
#     save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
#     form_data: %{ forms: kyb_forms }
#   }]

#   # Prepend status indicators to the form component
#   ["multi", [
#       udyam_status,
#       cpv_status,
#       ownership_proof_status,
#       kyb_component
#     ], [class: "space-y-2 p-4"]]
# end

# # Unified KYC/KYB action - Summary tab + Entity tabs
# kyc_kyb_action = fn application, user ->
#   all_entities = get_all_entities.(application)

#   if length(all_entities) > 0 do
#     # Sort entities to ensure Applicant appears first
#     sorted_entities = Enum.sort_by(all_entities, fn entity ->
#       applicant_type = Map.get(entity, :applicant_type, "")
#       if applicant_type == "Applicant", do: 0, else: 1
#     end)

#     # Summary tab - table showing existing KYC/KYB documents
#     # Different document types per entity type:
#     # - Sole Proprietorship: Personal KYC docs (PAN, Aadhaar, Voter ID, etc.) + KYB docs
#     # - Company/Partnership Firm: Business PAN only + KYB docs
#     headers = ["Entity Type", "Entity Name", "Document Type", "Status"]
#     rows = sorted_entities
#     |> Enum.flat_map(fn entity ->
#       entity_type_display = get_entity_type_display.(entity)
#       entity_name = Map.get(entity, :name, "Unknown")
#       kyc_info_field = get_kyc_info_field.(entity)
#       kyc_docs = Map.get(entity, kyc_info_field, [])
#       is_primary_applicant = Map.get(entity, :applicant_type, "") == "Applicant"

#       # Get document types based on entity type
#       kyc_document_types = case entity do
#         %Dash.SoleProprietorships.SoleProprietorship{} ->
#           ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport", "Photo", "Consent Letter"]
#         _ ->
#           # Company and Partnership Firm only have business PAN and Consent Letter
#           ["PAN", "Consent Letter"]
#       end

#       # KYB documents only for primary applicant
#       kyb_document_types = if is_primary_applicant do
#         ["Udyam", "CPV", "Ownership Proof"]
#       else
#         []
#       end

#       all_document_types = kyc_document_types ++ kyb_document_types

#       Enum.map(all_document_types, fn doc_type ->
#         exists = Enum.any?(kyc_docs, fn kyc_info ->
#           Map.get(kyc_info, :document_type) == doc_type and
#           Map.get(kyc_info, :attachments, %{}) != %{}
#         end)

#         [
#           ["text", entity_type_display],
#           ["text", entity_name],
#           ["text", doc_type],
#           check_list_action.(exists, if(exists, do: "Uploaded", else: "Not Uploaded"))
#         ]
#       end)
#     end)

#     table = ["table", ["KYC/KYB Documents Status", [headers | rows]]]
#     summary_tab = ["summary", "Summary", ["multi", [table], [class: "p-4"]]]

#     # Get primary applicant for KYB
#     primary_entity = List.first(sorted_entities)
#     is_primary_applicant = Map.get(primary_entity, :applicant_type, "") == "Applicant"

#     # Generate KYC tabs for each entity
#     kyc_tabs = sorted_entities
#     |> Enum.map(fn entity ->
#       entity_type_display = get_entity_type_display.(entity)
#       entity_name = Map.get(entity, :name, "Unknown")
#       kyc_content = entity_kyc_action.(application, user, entity)
#       ["kyc_tab_#{entity.id}", "#{entity_type_display} - #{entity_name} - KYC", kyc_content]
#     end)

#     # Generate KYB tab for primary applicant only
#     kyb_tabs = if is_primary_applicant and primary_entity do
#       entity_type_display = get_entity_type_display.(primary_entity)
#       entity_name = Map.get(primary_entity, :name, "Unknown")
#       kyb_content = entity_kyb_action.(application, user, primary_entity)
#       [["kyb_tab_#{primary_entity.id}", "#{entity_type_display} - #{entity_name} - KYB", kyb_content]]
#     else
#       []
#     end

#     all_tabs = [summary_tab] ++ kyc_tabs ++ kyb_tabs

#     [
#       ["kyc_kyb", "KYC/KYB Documents",
#         ["tabs", all_tabs]
#       ]
#     ]
#   else
#     [
#       ["kyc_kyb", "KYC/KYB Documents",
#         ["text", "Please add applicants first before managing KYC/KYB documents."]
#       ]
#     ]
#   end
# end

# Unified KYC action - Summary tab + Entity tabs (KYB removed)
kyc_action = fn application, user ->
  all_entities = get_all_entities.(application)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    # Summary tab - table showing existing KYC documents
    # Different document types per entity type:
    # - Sole Proprietorship: Personal KYC docs (PAN, Aadhaar, Voter ID, etc.)
    # - Company/Partnership Firm: Business PAN only
    headers = ["Applicant/Guarantor Name", "Document Type", "Status"]
    rows = sorted_entities
    |> Enum.flat_map(fn entity ->
      entity_name = Map.get(entity, :name, "Unknown")
      kyc_info_field = get_kyc_info_field.(entity)
      kyc_docs = Map.get(entity, kyc_info_field, [])

      # Get document types based on entity type
      kyc_document_types = case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} ->
          ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport", "Photo", "Consent Letter"]
        _ ->
          # Company and Partnership Firm only have business PAN and Consent Letter
          ["PAN", "Consent Letter"]
      end

      Enum.map(kyc_document_types, fn doc_type ->
        exists = Enum.any?(kyc_docs, fn kyc_info ->
          Map.get(kyc_info, :document_type) == doc_type and
          Map.get(kyc_info, :attachments, %{}) != %{}
        end)

        [
          ["text", entity_name],
          ["text", doc_type],
          check_list_action.(exists, if(exists, do: "Uploaded", else: "Not Uploaded"))
        ]
      end)
    end)

    table = ["table", ["KYC Documents Status", [headers | rows]]]
    summary_tab = ["summary", "Summary", ["multi", [table], [class: "p-4"]]]

    # Generate KYC tabs for each entity
    kyc_tabs = sorted_entities
    |> Enum.map(fn entity ->
      entity_name = Map.get(entity, :name, "Unknown")
      applicant_type = Map.get(entity, :applicant_type, "")
      kyc_content = entity_kyc_action.(application, user, entity)
      ["kyc_tab_#{entity.id}", "#{entity_name} (#{applicant_type}) - KYC", kyc_content]
    end)

    all_tabs = [summary_tab] ++ kyc_tabs

    [
      ["kyc", "KYC Documents",
        ["tabs", all_tabs]
      ]
    ]
  else
    [
      ["kyc", "KYC Documents",
        ["text", "Please add applicants first before managing KYC documents."]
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
    headers = ["Applicant/Guarantor Name", "Bank Name", "Account Number", "Statements"]
    rows = if length(all_bank_accounts) > 0 do
      Enum.map(all_bank_accounts, fn {entity, bank_account} ->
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
    summary_tab = ["summary", "Summary", ["multi", [table], [class: "p-4"]]]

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
      applicant_type = Map.get(entity, :applicant_type, "")

      ["entity_#{entity.id}", "#{entity_name} (#{applicant_type})", ["tabs", nested_tabs]]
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
#                  Document Checklist Action                         #
######################################################################

document_checklist_action = fn application, user ->
  [
    ["document_checklist", "Document Checklist",
      ["multi", [
        ["text", "Document Upload Status Overview"],
        ["text", "This shows the availability status of all required documents for each applicant, organized by category."],
        generate_document_checklist_tables.(application),
        ["live_component",
          %{
            id: "move_stage_component",
            module: DashWeb.Fos.ApplicationLive.Actions.ApplicationStageComponent,
            application: application,
            current_user: user,
            direction: :next,
            button_label: "Move to Next Stage",
            confirm_text: "Are you sure you want to move to the next stage?"
          }
        ]
      ]]
    ]
  ]
end

######################################################################
#                  Move Stage Action                                 #
######################################################################

move_stage_action = fn application, user ->
  [
    ["move_stage", "Move Stage",
      ["live_component",
        %{
          id: "move_stage_component",
          module: DashWeb.Fos.ApplicationLive.Actions.ApplicationStageComponent,
          application: application,
          current_user: user,
          direction: :next,
          button_label: "Move to Next Stage",
          confirm_text: "Are you sure you want to move to the next stage?"
        }
      ]
    ]
  ]
end

######################################################################
#                  Application Overview Action                        #
######################################################################

application_overview_action = fn application, _user ->
  records = [application]

  table_form =
    [
      "table_form",
      %{
        title: "Application Details",
        records: records,
        row_id: fn rec ->
          (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
          |> to_string()
        end,
        columns: [
          %{
            label: "Application ID",
            render: fn rec ->
              Map.get(rec, :lender_unique_id) || Map.get(rec, "lender_unique_id") || "-"
            end
          },
          %{
            label: "Primary Borrower",
            render: fn rec ->
              Map.get(rec, :primary_borrower) || Map.get(rec, "primary_borrower") || "-"
            end
          },
          %{
            label: "Branch",
            render: fn rec ->
              Map.get(rec, :branch_name) || Map.get(rec, "branch_name") || "-"
            end
          }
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

  [
    [
      "application_overview",
      "Application",
      [
        "multi",
        [
          ["text", "Capture application-level details and PSL inputs.", [class: "text-xs text-gray-500 pb-2"]],
          table_form
        ]
      ]
    ]
  ]
end

######################################################################
#               CGT/GRT Verification Checklist Actions               #
######################################################################

# Helper function to get checklist table content
get_cgt_checklist_table = fn application ->
  all_entities = get_all_entities.(application)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    headers = ["Applicant/Guarantor Name", "Status"]
    rows = sorted_entities
    |> Enum.map(fn entity ->
      entity_name = Map.get(entity, :name, "Unknown")
      verification_details_field = get_verification_details_field.(entity)
      verification_details = Map.get(entity, verification_details_field, []) || []

      cgt_exists = Enum.any?(verification_details, fn vd ->
        Map.get(vd, :type_of_verification) == "CGT"
      end)

      [
        ["text", entity_name],
        check_list_action.(cgt_exists, if(cgt_exists, do: "Created", else: "Not Created"))
      ]
    end)

    ["table", ["CGT Verification Details Status", [headers | rows]]]
  else
    [["text", "Please add applicants first before viewing CGT Verification Checklist."]]
  end
end

# Helper function to get checklist table content
get_grt_checklist_table = fn application ->
  all_entities = get_all_entities.(application)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    headers = ["Applicant/Guarantor Name", "Status"]
    rows = sorted_entities
    |> Enum.map(fn entity ->
      entity_name = Map.get(entity, :name, "Unknown")
      verification_details_field = get_verification_details_field.(entity)
      verification_details = Map.get(entity, verification_details_field, []) || []

      grt_exists = Enum.any?(verification_details, fn vd ->
        Map.get(vd, :type_of_verification) == "GRT"
      end)

      [
        ["text", entity_name],
        check_list_action.(grt_exists, if(grt_exists, do: "Created", else: "Not Created"))
      ]
    end)

    ["table", ["GRT Verification Details Status", [headers | rows]]]
  else
    [["text", "Please add applicants first before viewing GRT Verification Checklist."]]
  end
end

# CGT Verification Checklist Action (for use in tabs)
cgt_verification_checklist_action = fn application, user ->
  table = get_cgt_checklist_table.(application)
  [
    ["cgt_verification_checklist", "CGT Verification Checklist",
      ["multi", [table], [class: "p-4"]]
    ]
  ]
end

# GRT Verification Checklist Action (for use in tabs)
grt_verification_checklist_action = fn application, user ->
  table = get_grt_checklist_table.(application)
  [
    ["grt_verification_checklist", "GRT Verification Checklist",
      ["multi", [table], [class: "p-4"]]
    ]
  ]
end

# CGT Checklist and Move Stage Action (combined)
cgt_checklist_and_move_stage_action = fn application, user ->
  table = get_cgt_checklist_table.(application)

  [
    ["cgt_checklist_and_move_stage", "Verify CGT & Proceed",
      ["multi", [
        table,
        ["live_component",
          %{
            id: "move_stage_component_cgt",
            module: DashWeb.Fos.ApplicationLive.Actions.ApplicationStageComponent,
            application: application,
            current_user: user,
            direction: :next,
            button_label: "Move to Next Stage",
            confirm_text: "Are you sure you want to move to the next stage?"
          }
        ]
      ], [class: "p-4"]]
    ]
  ]
end

# GRT Checklist and Move Stage Action (combined)
grt_checklist_and_move_stage_action = fn application, user ->
  table = get_grt_checklist_table.(application)

  [
    ["grt_checklist_and_move_stage", "Verify GRT & Proceed",
      ["multi", [
        table,
        ["live_component",
          %{
            id: "move_stage_component_grt",
            module: DashWeb.Fos.ApplicationLive.Actions.ApplicationStageComponent,
            application: application,
            current_user: user,
            direction: :next,
            button_label: "Move to Next Stage",
            confirm_text: "Are you sure you want to move to the next stage?"
          }
        ]
      ], [class: "p-4"]]
    ]
  ]
end

######################################################################
#               Verfication Details for CGT Action                   #
######################################################################

# Plain verification details form fields (no Residence/Business distinction)
plain_verification_details_form_fields = Dash.SoleProprietorships.VerificationDetails.default_layout()
  |> Enum.filter(fn [field, _label, _] ->
    field not in ["type_of_verification", "place_of_verification", "verification_on", "visit_by", "verification_by"]
  end)
  |> Enum.map(fn
    ["attachments", _, t] -> ["attachments", "Photos", t]
    ["verification_comments", _, _] -> ["verification_comments", "Verification Comments", "textarea"]
    ["address_pincode", _, t] -> ["address_pincode", "Address", t]
    [field, "Address pincode", t] -> [field, "Address", t]
    ["verified_vintage", _, t] -> ["verified_vintage", "Known since (Months)", t]
    [field, "Verified Vintage", t] -> [field, "Known since (Months)", t]
    [field, "Verified vintage", t] -> [field, "Known since (Months)", t]
    x -> x
  end)

# Create a single plain verification details form for an entity
create_plain_verification_form = fn application, user, entity, verification_type ->
  # Get existing verification details (filter by verification_type)
  verification_details_field = get_verification_details_field.(entity)
  existing_verification_details = Map.get(entity, verification_details_field, []) || []

  # Filter existing verification details by type_of_verification matching verification_type
  matching_verification = Enum.find(existing_verification_details, fn vd ->
    Map.get(vd, :type_of_verification) == verification_type
  end)

  # Use matching verification detail or create a new one with type_of_verification set
  verification_data = case matching_verification do
    nil ->
      case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
          %Dash.SoleProprietorships.VerificationDetails{
            sole_proprietorship_id: sp.id,
            type_of_verification: verification_type
          }
        %Dash.Companies.Company{} = company ->
          %Dash.Companies.VerificationDetails{
            company_id: company.id,
            type_of_verification: verification_type
          }
        %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
          %Dash.PartnershipFirms.VerificationDetails{
            partnership_firm_id: pf.id,
            type_of_verification: verification_type
          }
      end
    existing -> existing
  end

  ["live_component",
    %{
      id: "verification_details_form_#{entity.id}_#{verification_type}",
      module: DashWeb.Components.Actions.CompoundFormComponent,
      application: application,
      current_user: user,
      container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
      save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
      form_data: %{
        forms: [
          VerificationDetails.create_form_action(verification_data,
            layout: plain_verification_details_form_fields,
            udf_schema: verification_details_udf_schema
          )
        ]
      }
    }
  ]
end

# Verification details action for CGT stage - Checklist tab + Single tab per entity with plain form
verification_details_cgt_action = fn application, user ->
  all_entities = get_all_entities.(application)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    # Create one tab per entity with plain verification form (prefilled with CGT type)
    entity_tabs = sorted_entities
    |> Enum.map(fn entity ->
      entity_name = Map.get(entity, :name, "Unknown")
      applicant_type = Map.get(entity, :applicant_type, "")
      form_content = create_plain_verification_form.(application, user, entity, "CGT")

      ["verification_details_#{entity.id}", "#{entity_name} (#{applicant_type})", form_content]
    end)

    # Entity tabs only (checklist is in separate action)
    all_tabs = entity_tabs

    [
      ["verification_details_cgt", "Conduct & Complete CGT",
        ["tabs", all_tabs]
      ]
    ]
  else
    [
      ["verification_details_cgt", "Conduct & Complete CGT",
        ["text", "Please add applicants first before managing Verification Details."]
      ]
    ]
  end
end

######################################################################
#               Verfication Details for GRT Action                   #
######################################################################

# Verification details action for GRT stage - Checklist tab + Single tab per entity with plain form
verification_details_grt_action = fn application, user ->
  all_entities = get_all_entities.(application)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    # Create one tab per entity with plain verification form (prefilled with GRT type)
    entity_tabs = sorted_entities
    |> Enum.map(fn entity ->
      entity_name = Map.get(entity, :name, "Unknown")
      applicant_type = Map.get(entity, :applicant_type, "")
      form_content = create_plain_verification_form.(application, user, entity, "GRT")

      ["verification_details_#{entity.id}", "#{entity_name} (#{applicant_type})", form_content]
    end)

    # Entity tabs only (checklist is in separate action)
    all_tabs = entity_tabs

    [
      ["verification_details_grt", "Conduct & Complete GRT",
        ["tabs", all_tabs]
      ]
    ]
  else
    [
      ["verification_details_grt", "Conduct & Complete GRT",
        ["text", "Please add applicants first before managing Verification Details."]
      ]
    ]
  end
end




actions = fn application, user ->
  current_stage =
    Map.get(application, :current_stage) ||
      Map.get(application, :stage_name) ||
      Map.get(application, :stage) ||
      Map.get(application, "current_stage") ||
      Map.get(application, "stage_name") ||
      Map.get(application, "stage") ||
      Map.get(application, :completed_stage) ||
      Map.get(application, "completed_stage")

  normalized_stage = if current_stage, do: String.trim(to_string(current_stage)), else: nil
  stage_lower = if normalized_stage, do: String.downcase(normalized_stage), else: ""

  # Route by 11-stage blueprint (case-insensitive matching)
  cond do
    # Stage 1: Lead Creation (or nil / blank   default to lead creation)
    stage_lower in ["", "lead creation"] ->
      application_overview_action.(application, user) ++
        manage_applicant_action.(application, user) ++
        kyc_action.(application, user)

    # Stage 2: Application Capture (also matches legacy "Application Creation")
    String.contains?(stage_lower, "application capture") or
      String.contains?(stage_lower, "application creation") ->
      application_overview_action.(application, user) ++
        manage_applicant_action.(application, user) ++
        kyc_action.(application, user)

    # Stage 6: Pre-Disbursal Compliance   PDD Tracking
    String.contains?(stage_lower, "pre-disbursal compliance") or
      String.contains?(stage_lower, "pdd tracking") or
      String.contains?(stage_lower, "pdd_tracking") ->
      document_checklist_action.(application, user)

    # Fallback: show application overview for all other stages in FOS
    true ->
      application_overview_action.(application, user)
  end
end
