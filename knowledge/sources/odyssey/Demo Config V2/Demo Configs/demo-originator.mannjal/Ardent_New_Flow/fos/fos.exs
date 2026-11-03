import Ecto.Query
alias Dash.Repo

product_id = "04df355a-df18-42f4-8f0e-7a48d90e0000"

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
  "GST",
  "Alternate Business Proof",
  "CPV",
  # Existing docs (ensure no duplicates)
  "Ownership Proof",
  "Property Docs",
  "Business Photos",
  "Residence Photos",
  "Bank Statement",
  "Income Proof",
  "Audited Financials + UDIN (2y)",
  "ITR (2y)",
  "GSTR (12M)",
  "Bank Statement 12M",
  "Bank Statement 6M (DST)",
  "Business Registration Proof",
  "Ownership Proof (sale deed + EB bill)",
  "Rent Agreement",
  "CPV Reports",
  "FI Report",
  "Applicant at Business Premises Photo",
  "Cash-Sales Ledger/Bills (DST)",
  # "Last 3 Months Payslip",
  "Dual Name Affidavit",
  "Dual DOB Affidavit",
  "Dual Address Affidavit",
  "Dual Signature Affidavit",
  "Other Affidavit"
]
|> Enum.uniq() # Ensure uniqueness



affidavit_udf_fields = [
  %{"name" => "dual_name_affidavit_required", "type" => "boolean"},
  %{"name" => "dual_dob_affidavit_required", "type" => "boolean"},
  %{"name" => "dual_address_affidavit_required", "type" => "boolean"},
  %{"name" => "dual_signature_affidavit_required", "type" => "boolean"},
  %{"name" => "other_affidavit_required", "type" => "boolean"}
]

sole_proprietorship_udf = %{
  "sole_proprietorship" => affidavit_udf_fields
}

company_udf = %{
  "company" => affidavit_udf_fields
}

partnership_firm_udf = %{
  "partnership_firm" => affidavit_udf_fields
}

udf = %{}

applications_udf = %{
  "application" => [
    %{"name" => "Sourcing Channel", "type" => "options", "prompt" => "Select Sourcing Channel", "options" => ["DST", "Retail(2-100L)", "Kerela"]},
    %{"name" => "Constitution", "type" => "options", "prompt" => "Select Constitution", "options" => [
      "Proprietorship",
      "Self Employed Professional",
      "Partnerships",
      "Limited Liability Partnerships",
      "One Person Company",
      "Private Limited Company",
      "Public Limited Company"
    ]}
  ]
}

udf = Map.merge(udf, sole_proprietorship_udf)
udf = Map.merge(udf, company_udf)
udf = Map.merge(udf, partnership_firm_udf)
udf = Map.merge(udf, applications_udf)



actions = []

######################################################################
#                         condition checks                             #
######################################################################

max_applicants_allowed = 4
min_applicants_required = 2

# Applicant creation policy is driven by the application-level Constitution UDF.
# Counts are deliberately kept per entity type so reaching one limit does not
# hide creation for another allowed type.
applicant_creation_policy = fn application ->
  constitution = get_in(Map.get(application, :udfd) || %{}, ["Constitution"])

  case constitution do
    value when value in ["Proprietorship", "Self Employed Professional"] ->
      %{sole_proprietorship: 4, company: 0, partnership_firm: 0}

    value when value in ["Partnerships", "Limited Liability Partnerships"] ->
      %{sole_proprietorship: 3, company: 0, partnership_firm: 1}

    value when value in ["One Person Company", "Private Limited Company", "Public Limited Company"] ->
      %{sole_proprietorship: 3, company: 1, partnership_firm: 0}

    _ ->
      %{sole_proprietorship: 0, company: 0, partnership_firm: 0}
  end
end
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
alias DashWeb.Components.Actions.PropertyInfoActionTemplate
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.BankAccount
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.BankingAnalysis
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.ITRAndFinancials
alias DashWeb.Live.FOS.ApplicationLive.Actions.Templates.Forms.OtherIncomeAndExpenses

######################################################################
#                    Entity Collection Helpers                      #
######################################################################

get_selected_sourcing_channel = fn application ->
  (Map.get(application, :udfd) || %{})
  |> Map.get("Sourcing Channel")
end

# Application-level Constitution UDF drives which entity types are visible
get_selected_constitution = fn application ->
  (Map.get(application, :udfd) || %{})
  |> Map.get("Constitution")
end

allowed_entity_types = fn application ->
  constitution_types =
    case get_selected_constitution.(application) do
      value when value in ["Proprietorship", "Self Employed Professional"] ->
        [:sole_proprietorship]

      value when value in ["Partnerships", "Limited Liability Partnerships"] ->
        [:sole_proprietorship, :partnership_firm]

      value when value in ["One Person Company", "Private Limited Company", "Public Limited Company"] ->
        [:sole_proprietorship, :company]

      _ ->
        [:sole_proprietorship, :company, :partnership_firm]
    end

  case get_selected_sourcing_channel.(application) do
    "DST" ->
      [:sole_proprietorship, :partnership_firm]

    _ ->
      constitution_types
  end
end

# Get all entities from application, filtered by Sourcing Channel and Constitution.
# Used by all FOS tabs except Document Checklist and Loan/Lender Eligibility.
get_all_entities = fn application ->
  allowed = MapSet.new(allowed_entity_types.(application))
  sole_props = if MapSet.member?(allowed, :sole_proprietorship), do: Map.get(application, :sole_proprietorships, []) || [], else: []
  companies = if MapSet.member?(allowed, :company), do: Map.get(application, :companies, []) || [], else: []
  partnership_firms = if MapSet.member?(allowed, :partnership_firm), do: Map.get(application, :partnership_firms, []) || [], else: []
  sole_props ++ companies ++ partnership_firms
end

# Unfiltered entity list — Document Checklist (and eligibility helpers) only
get_all_entities_unfiltered = fn application ->
  (Map.get(application, :sole_proprietorships, []) || []) ++
    (Map.get(application, :companies, []) || []) ++
    (Map.get(application, :partnership_firms, []) || [])
end

# Sole Prop tab/label depends on Constitution:
# - Proprietorship / SEP → "Individual/Sole Proprietorship"
# - Partnership or Company constitutions → "Authorized Signatory/Sole Proprietorship"
sole_prop_display_name = fn application ->
  case get_selected_constitution.(application) do
    value when value in [
      "Partnerships",
      "Limited Liability Partnerships",
      "One Person Company",
      "Private Limited Company",
      "Public Limited Company"
    ] ->
      "Authorized Signatory/Sole Proprietorship"

    _ ->
      "Individual/Sole Proprietorship"
  end
end

# Get entity type display name (Sole Prop label is Constitution-aware)
get_entity_type_display = fn
  %Dash.SoleProprietorships.SoleProprietorship{}, application ->
    sole_prop_display_name.(application)

  %Dash.Companies.Company{}, _application ->
    "Authorized Signatory/Company"

  %Dash.PartnershipFirms.PartnershipFirm{}, _application ->
    "Authorized Signatory/Partnership Firm"

  _, _application ->
    "Unknown"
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

get_business_info_field = fn
  %Dash.SoleProprietorships.SoleProprietorship{} -> :sole_proprietorship_business_info
  %Dash.Companies.Company{} -> :company_business_info
  %Dash.PartnershipFirms.PartnershipFirm{} -> :partnership_firm_business_info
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
check_gst_present = fn applicant -> check_kyb_doc_present.(applicant, "GST") end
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
                      "Udyam", "GST", # "Alternate Business Proof",
                      "CPV", "Ownership Proof",
                      "Audited Financials + UDIN (2y)", "ITR (2y)",
                      "GSTR (12M)", "Bank Statement 12M", "Bank Statement 6M (DST)",
                      "Business Registration Proof", "Applicant at Business Premises Photo",
                      "Ownership Proof (sale deed + EB bill)",
                      "Rent Agreement", "CPV Reports", "FI Report",
                      "Cash-Sales Ledger/Bills (DST)",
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
    "PAN", "Aadhar", "Voter ID", "Driving License", "Passport", "Consent Letter"
  ]},
  {"KYB (Know Your Business – Business Proof)", [
    "Udyam", "GST", # "Alternate Business Proof",
    "CPV", "Ownership Proof"
  ]},
  {"Income Documents", [
    "Bank Statement", "Income Proof", "Audited Financials + UDIN (2y)", "ITR (2y)",
    "GSTR (12M)", "Bank Statement 12M", "Bank Statement 6M (DST)" # , "Last 3 Months Payslip"
  ]},
  {"Property Documents", [
    "Ownership Proof", "Ownership Proof (sale deed + EB bill)", "Rent Agreement",
    "Property Docs", "Residence Photos"
  ]},
  {"Business Documents", [
    "Business Photos", "Business Registration Proof", "Applicant at Business Premises Photo",
    "CPV Reports", "FI Report",
    "Cash-Sales Ledger/Bills (DST)"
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
    "Missing"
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

  status = if is_uploaded, do: "Available", else: "Missing"
  if requirement == "Mandatory" do
    "#{status} (#{requirement})"
  else
    "#{status} (#{requirement})"
  end
end

generate_document_checklist_tables = fn application ->
  # Document Status is exempt from Sourcing Channel and Constitution filtering.
  all_entities = get_all_entities_unfiltered.(application)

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
                entity_type = get_entity_type_display.(entity, application)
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
                  "Missing"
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
                  "Missing"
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
              ["text", ""]
            end
          end)

          [["text", "• #{if(document_type == "Aadhar", do: "Aadhaar", else: document_type)}"]] ++ entity_statuses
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

    ["table", ["Document Availability", [headers | all_rows]]]
  else
    [["text", "No applicants found. Add an applicant to review required documents."]]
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
      # `Map.get(entity, :current_address, %{})` is NOT nil-safe here: the
      # struct always has the key, so a nil address (applicant created by the
      # digilocker mini form, before eAadhaar fills the address) returns nil,
      # not the default — || is the actual guard.
      pincode_value = (Map.get(entity, :current_address) || %{}) |> Map.get(:pincode)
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

    # Sole proprietorships require Aadhaar; company and partnership entities do not.
    all_entities_have_kyc = Enum.all?(all_entities, fn entity ->
      kyc_info_field = get_kyc_info_field.(entity)
      kyc_docs = Map.get(entity, kyc_info_field, [])

      pan_uploaded = Enum.any?(kyc_docs, fn kyc_info ->
        Map.get(kyc_info, :document_type, "") == "PAN" and
        has_attachments.(Map.get(kyc_info, :attachments))
      end)

      aadhar_uploaded = case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} ->
          Enum.any?(kyc_docs, fn kyc_info ->
            Map.get(kyc_info, :document_type, "") == "Aadhar" and
              has_attachments.(Map.get(kyc_info, :attachments))
          end)
        _ -> true
      end

      # consent_uploaded = Enum.any?(kyc_docs, fn kyc_info ->
      #   Map.get(kyc_info, :document_type, "") == "Consent Letter" and
      #   has_attachments.(Map.get(kyc_info, :attachments))
      # end)

      # pan_uploaded and aadhar_uploaded and consent_uploaded
      pan_uploaded and aadhar_uploaded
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
      entity_type = get_entity_type_display.(entity, application)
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
      text: "Mandatory KYC documents should be uploaded for all applicants"
    },
    %{
      check_fn: fn app, _user ->
        policy = applicant_creation_policy.(app)
        sole_props = Map.get(app, :sole_proprietorships, []) || []
        companies = Map.get(app, :companies, []) || []
        partnership_firms = Map.get(app, :partnership_firms, []) || []

        length(sole_props) <= policy.sole_proprietorship and
          length(companies) <= policy.company and
          length(partnership_firms) <= policy.partnership_firm
      end,
      text: "Applicants must remain within the limits for the selected Constitution"
    }
  ])
end

applicant_table_action = fn application, user ->
  headers = ["Applicant", "KYC Status", "Relationship", "Mandatory Fields", "Mandatory Documents"]
  all_entities = get_all_entities.(application)
  |> Enum.filter(&match?(%Dash.SoleProprietorships.SoleProprietorship{}, &1))
  rows = all_entities
  |> Enum.sort_by(fn entity ->
    applicant_type = Map.get(entity, :applicant_type, "")
    if applicant_type == "Applicant", do: 0, else: 1
  end)
  |> Enum.map(fn entity ->
    # Get individual mandatory field checks
    name_check = Map.get(entity, :name) not in [nil, ""]
    mobile_check = Map.get(entity, :mobile_number) not in [nil, ""]

    # DOB and address only for SoleProprietorship
    {dob_check, address_check, pincode_check} = case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        dob = Map.get(entity, :dob) not in [nil, ""]
        addr = Map.get(entity, :current_address) not in [nil, %{}]
        # `Map.get(entity, :current_address, %{})` is NOT nil-safe here: the
        # struct always has the key, so a nil address (applicant created by the
        # digilocker mini form, before eAadhaar fills the address) returns nil,
        # not the default — || is the actual guard.
        pincode_value = (Map.get(entity, :current_address) || %{}) |> Map.get(:pincode)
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
          check_list_action.(mobile_check, "Mobile")
        ]
    end

    mandatory_fields_multi = ["multi", mandatory_fields_items, [class: "space-y-1"]]

    # Build mandatory documents multi
    mandatory_docs = case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        [check_list_action.(pan_uploaded, "PAN Document"),
         check_list_action.(aadhaar_uploaded, "Aadhaar Document")]
      _ ->
        [check_list_action.(pan_uploaded, "PAN Document"),
         check_list_action.(consent_uploaded, "Consent Letter")]
    end
    mandatory_docs_multi = ["multi", mandatory_docs, [class: "space-y-1"]]

    [
      ["text", "#{Map.get(entity, :name, "Not Specified")} (#{Map.get(entity, :applicant_type, "Not Specified")})"],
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

business_applicant_table_action = fn application, entity_module, title ->
  entities =
    case entity_module do
      Dash.Companies.Company -> Map.get(application, :companies, []) || []
      Dash.PartnershipFirms.PartnershipFirm -> Map.get(application, :partnership_firms, []) || []
      _ -> []
    end

  headers = ["Applicant", "KYC Status", "Relationship", "Mandatory Fields", "Mandatory Documents"]

  rows =
    entities
    |> Enum.sort_by(fn entity ->
      {Map.get(entity, :applicant_type, "") == "Applicant", Map.get(entity, :name, "")}
    end)
    |> Enum.map(fn entity ->
      kyc_info_field = get_kyc_info_field.(entity)
      kyc_docs = Map.get(entity, kyc_info_field, []) || []
      name_check = Map.get(entity, :name) not in [nil, ""]
      mobile_check = Map.get(entity, :mobile_number) not in [nil, ""]

      document_check = fn document_type, field ->
        Enum.any?(kyc_docs, fn kyc_info ->
          Map.get(kyc_info, :document_type, "") == document_type and
            (field == :number and Map.get(kyc_info, :document_uid) not in [nil, ""] or
              field == :upload and Map.get(kyc_info, :attachments, %{}) not in [nil, %{}])
        end)
      end

      mandatory_fields = [
        check_list_action.(name_check, "Name"),
        check_list_action.(document_check.("PAN", :number), "PAN Number"),
        check_list_action.(mobile_check, "Mobile")
      ]

      mandatory_documents = [
        check_list_action.(document_check.("PAN", :upload), "PAN Document"),
        check_list_action.(document_check.("Consent Letter", :upload), "Consent Letter")
      ]

      [
        ["text", "#{Map.get(entity, :name, "Not Specified")} (#{Map.get(entity, :applicant_type, "Not Specified")})"],
        ChecklistActionTemplate.checklist_action_auto_text([
          %{
            check_fn: fn _application, _user ->
              Enum.any?(kyc_docs, fn kyc_info ->
                Map.get(kyc_info, :document_type) == "PAN" and
                  Map.get(kyc_info, :attachments) not in [nil, %{}]
              end)
            end
          }
        ]),
        ["text", Map.get(entity, :relationship_with_applicant, "Not Specified")],
        ["multi", mandatory_fields, [class: "space-y-1"]],
        ["multi", mandatory_documents, [class: "space-y-1"]]
      ]
    end)

  if entities == [], do: ["text", "No #{title} applicants created yet."], else: ["table", [title, [headers | rows]]]
end

entity_summary_tables_action = fn application, _user ->
  entities = get_all_entities.(application)
    |> Enum.sort_by(fn entity ->
      {if(Map.get(entity, :applicant_type, "") == "Applicant", do: 0, else: 1), Map.get(entity, :name, "")}
    end)

  checklist = fn entity ->
    docs = Map.get(entity, get_kyc_info_field.(entity), []) || []
    has_number = fn type -> Enum.any?(docs, &(&1.document_type == type and &1.document_uid not in [nil, ""])) end
    has_upload = fn type -> Enum.any?(docs, &(&1.document_type == type and &1.attachments not in [nil, %{}])) end
    name? = Map.get(entity, :name) not in [nil, ""]
    mobile? = Map.get(entity, :mobile_number) not in [nil, ""]

    {fields, documents, kyc_complete?} = case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        address = Map.get(entity, :current_address) || %{}
        {
          [check_list_action.(name?, "Name"), check_list_action.(Map.get(entity, :dob) not in [nil, ""], "DOB"), check_list_action.(has_number.("PAN"), "PAN Number"), check_list_action.(has_number.("Aadhar"), "Aadhaar Number"), check_list_action.(address != %{}, "Address"), check_list_action.(Map.get(address, :pincode) not in [nil, ""], "PIN Code"), check_list_action.(mobile?, "Mobile")],
          [check_list_action.(has_upload.("PAN"), "PAN Document"), check_list_action.(has_upload.("Aadhar"), "Aadhaar Document")],
          has_upload.("PAN") and has_upload.("Aadhar")
        }
      _ ->
        {[check_list_action.(name?, "Name"), check_list_action.(has_number.("PAN"), "PAN Number"), check_list_action.(mobile?, "Mobile")], [check_list_action.(has_upload.("PAN"), "PAN Document"), check_list_action.(has_upload.("Consent Letter"), "Consent Letter")], has_upload.("PAN") and has_upload.("Consent Letter")}
    end
    {fields, documents, kyc_complete?}
  end

  status_rows = Enum.map(entities, fn entity ->
    {_fields, _documents, complete?} = checklist.(entity)
    [["text", "#{Map.get(entity, :name, "Not Specified")} (#{get_entity_type_display.(entity, application)})"], ["text", Map.get(entity, :applicant_type, "Not Specified")], ["text", if(complete?, do: "Complete", else: "Incomplete")]]
  end)

  entity_tables = Enum.map(entities, fn entity ->
    {fields, documents, _complete?} = checklist.(entity)
    title = "#{Map.get(entity, :name, "Not Specified")} (#{get_entity_type_display.(entity, application)})"
    ["table", [title, [["Mandatory Fields", "Mandatory Documents"], [["multi", fields], ["multi", documents]]]]]
  end)

  ["multi", [["table", ["KYC Status", [["Name (Entity type)", "Applicant Type", "KYC Status"] | status_rows]]]] ++ entity_tables]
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
  integration_secret =
    Dash.Repo.all(Dash.Integrations.IntegrationSecrets)
    |> Enum.find(&(&1.type == "SIGNZY_EQUIFAX_LITE_CONFIG"))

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
  policy = applicant_creation_policy.(application)
  sole_prop_count = length(Map.get(application, :sole_proprietorships, []) || [])
  company_count = length(Map.get(application, :companies, []) || [])
  partnership_count = length(Map.get(application, :partnership_firms, []) || [])
  can_create? = sole_prop_count < policy.sole_proprietorship or
    company_count < policy.company or
    partnership_count < policy.partnership_firm

  max_reached_messages =
    [
      if(policy.sole_proprietorship > 0 and sole_prop_count >= policy.sole_proprietorship,
        do: ["text", "Maximum sole proprietorship applicants reached.", [class: "text-sm text-amber-600 p-4 bg-amber-50 border-l-4 border-amber-400"]],
        else: nil),
      if(policy.company > 0 and company_count >= policy.company,
        do: ["text", "Maximum company applicants reached.", [class: "text-sm text-amber-600 p-4 bg-amber-50 border-l-4 border-amber-400"]],
        else: nil),
      if(policy.partnership_firm > 0 and partnership_count >= policy.partnership_firm,
        do: ["text", "Maximum partnership firm applicants reached.", [class: "text-sm text-amber-600 p-4 bg-amber-50 border-l-4 border-amber-400"]],
        else: nil)
    ]
    |> Enum.reject(&is_nil/1)

  constitution = get_in(Map.get(application, :udfd) || %{}, ["Constitution"])

  entity_summary_tables =
    [entity_summary_tables_action.(application, user)]

  mandatory_doc_lines = [
    ["text", "• PAN Document with Number", [class: "text-red-600 text-sm mb-1"]]
  ] ++ if constitution in ["Proprietorship", "Self Employed Professional"] do
    [["text", "• Aadhaar Document with Number", [class: "text-red-600 text-sm mb-1"]]]
  else
    []
  end

  # Summary tab with checklist, table, and mandatory docs message
  summary_content = if can_create? do
    ["multi", [
      application_checklist_action.(application, user),
    ] ++ entity_summary_tables ++ [
      ["text", "📋 Mandatory Documents Required:", [class: "font-semibold text-gray-700 mb-2"]]
    ] ++ mandatory_doc_lines ++ [
      ["text", "All documents must be uploaded and verified before proceeding.", [class: "text-gray-600 text-xs mb-4 p-2 bg-yellow-50 border-l-4 border-yellow-400"]],
      ["text", "Select a tab above to create a new applicant.", [class: "text-sm text-gray-600 italic"]]
    ]]
  else
    ["multi", [
      application_checklist_action.(application, user),
    ] ++ entity_summary_tables ++ max_reached_messages]
  end

  summary_tab = ["summary", "Summary", summary_content]

  # Create entity tabs according to the selected Constitution and remaining capacity.
  entity_tabs = if can_create? do
    create_sole_prop_tab = [
      "create_sole_proprietorship",
      "Create #{sole_prop_display_name.(application)}",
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
      "Create Authorized Signatory/Company",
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
      "Create Authorized Signatory/Partnership Firm",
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

    allowed = MapSet.new(allowed_entity_types.(application))

    []
    |> then(fn tabs ->
      if MapSet.member?(allowed, :sole_proprietorship) and
           sole_prop_count < policy.sole_proprietorship,
        do: tabs ++ [create_sole_prop_tab],
        else: tabs
    end)
    |> then(fn tabs ->
      if MapSet.member?(allowed, :company) and company_count < policy.company,
        do: tabs ++ [create_company_tab],
        else: tabs
    end)
    |> then(fn tabs ->
      if MapSet.member?(allowed, :partnership_firm) and
           partnership_count < policy.partnership_firm,
        do: tabs ++ [create_partnership_firm_tab],
        else: tabs
    end)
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
    normalized_stage == "Application and Case Preparation" -> false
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
      entity_type_display = get_entity_type_display.(entity, application)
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
    field not in ["type_of_verification", "place_of_verification", "verification_on", "visit_by", "verification_by"]
  end)
  |> Enum.map(fn
    ["name_of_person_contacted", _, t] -> ["name_of_person_contacted", "Person Met", t]
    ["relationship_with_borrowers", _, t] -> ["relationship_with_borrowers", "Relationship with Applicant", t]
    ["contact_no", _, t] -> ["contact_no", "Contact Number", t]
    [field, "Contact no", t] -> [field, "Contact Number", t]
    ["visit_on", _, t] -> ["visit_on", "Visit Date", t]
    ["visit_at", _, t] -> ["visit_at", "Visit Time", t]
    ["attachments", _, t] -> ["attachments", "Residence Premises Photos", t]
    ["verification_comments", _, _] -> ["verification_comments", "Verification Feedback / Comments", "textarea"]
    ["verification_status", _, t] -> ["verification_status", "Verification Status", t]
    ["tpc_reference", _, t] -> ["tpc_reference", "TPC Reference", t]
    [field, "Tpc reference", t] -> [field, "TPC Reference", t]
    ["address_pincode", _, t] -> ["address_pincode", "Address", t]
    [field, "Address pincode", t] -> [field, "Address", t]
    ["verified_vintage", _, t] -> ["verified_vintage", "Known Since (Months)", t]
    [field, "Verified Vintage", t] -> [field, "Known Since (Months)", t]
    [field, "Verified vintage", t] -> [field, "Known Since (Months)", t]
    x -> x
  end)

# Residence Verification core order: visit cores → UDFs → outcome → Additional (Known Since / TPC).
# Address is shown read-only from application (not editable here). Premises photos stay on this form
# so they save with Save Residence Verification; KYC proofs use Save Residence Documents.
residence_verification_core_layout =
  verification_details_form_fields
  |> Enum.reject(fn [field | _] ->
    field in [
      "address_pincode",
      "verified_vintage",
      "tpc_reference",
      "attachments",
      "verification_status",
      "verification_comments",
      "udfd"
    ]
  end)
  |> Kernel.++(
    Enum.filter(verification_details_form_fields, fn [field | _] ->
      field == "udfd"
    end)
  )
  |> Kernel.++(
    Enum.filter(verification_details_form_fields, fn [field | _] ->
      field in ["verification_status", "verification_comments"]
    end)
  )
  |> Kernel.++(
    Enum.filter(verification_details_form_fields, fn [field | _] ->
      field in ["verified_vintage", "tpc_reference"]
    end)
  )
  |> Kernel.++(
    Enum.filter(verification_details_form_fields, fn [field | _] ->
      field == "attachments"
    end)
  )



business_verification_details_form_fields = Dash.SoleProprietorships.VerificationDetails.default_layout()
|> Enum.filter(fn [field, _label, _] ->
  field not in ["type_of_verification", "place_of_verification", "verification_on", "visit_by", "verification_by"]
end)
|> Enum.map(fn
  ["name_of_person_contacted", _, t] -> ["name_of_person_contacted", "Person Met", t]
  ["relationship_with_borrowers", _, t] -> ["relationship_with_borrowers", "Relationship with Applicant", t]
  ["contact_no", _, t] -> ["contact_no", "Contact Number", t]
  [field, "Contact no", t] -> [field, "Contact Number", t]
  ["visit_on", _, t] -> ["visit_on", "Visit Date", t]
  ["visit_at", _, t] -> ["visit_at", "Visit Time", t]
  ["attachments", _, t] -> ["attachments", "Business Premises Photos", t]
  ["verification_comments", _, _] -> ["verification_comments", "Verification Feedback / Comments", "textarea"]
  ["verification_status", _, t] -> ["verification_status", "Verification Status", t]
  ["tpc_reference", _, t] -> ["tpc_reference", "TPC Reference", t]
  [field, "Tpc reference", t] -> [field, "TPC Reference", t]
  ["address_pincode", _, t] -> ["address_pincode", "Address", t]
  [field, "Address pincode", t] -> [field, "Address", t]
  # Known since / TPC stay available but are ordered under Additional Verification Details
  # via explicit layout rebuild below — keep remaps here as fallback.
  ["verified_vintage", _, t] -> ["verified_vintage", "Known since (Months)", t]
  [field, "Verified Vintage", t] -> [field, "Known since (Months)", t]
  [field, "Verified vintage", t] -> [field, "Known since (Months)", t]
  x -> x
end)

# Explicit Business Verification core field order for sectioned UX.
# Visit cores → observation UDFs → Verification Outcome → Additional (Known since / TPC).
# Premises photo attachments stay with outcome; KYC supporting docs are a separate form.
business_verification_core_layout =
  business_verification_details_form_fields
  |> Enum.reject(fn [field | _] ->
    field in ["verified_vintage", "tpc_reference", "attachments", "verification_status", "verification_comments", "udfd"]
  end)
  |> Kernel.++(
    Enum.filter(business_verification_details_form_fields, fn [field | _] ->
      field == "udfd"
    end)
  )
  |> Kernel.++(
    Enum.filter(business_verification_details_form_fields, fn [field | _] ->
      field in ["verification_status", "verification_comments", "attachments"]
    end)
  )
  |> Kernel.++(
    Enum.filter(business_verification_details_form_fields, fn [field | _] ->
      field in ["verified_vintage", "tpc_reference"]
    end)
  )

verification_details_udf_schema = [
  %{
    "type" => "text",
    "name" => "Stability (Months)",
    "label" => "Residence Stability in Current House (Months)"
  },
  %{
    "type" => "geotag",
    "name" => "Geo Location",
    "label" => "Geo Location"
  }
]

# HVR observation UDFs on Residence VerificationDetails.udfd.
# Stability (Months) key preserved; label = Residence Stability in Current House (Months).
build_residence_verification_udf_schema = fn opts ->
  has_co_applicant = Keyword.get(opts, :has_co_applicant, false)
  show_rent_amount = Keyword.get(opts, :show_rent_amount, false)
  yes_no = ["Yes", "No"]

  visit_fields = [
    %{"type" => "text", "name" => "Nearest Landmark", "label" => "Nearest Landmark"},
    %{"type" => "geotag", "name" => "Geo Location", "label" => "Geo Location"},
    %{
      "type" => "options",
      "name" => "Met with Applicant?",
      "label" => "Met with Applicant?",
      "prompt" => "Select",
      "options" => yes_no
    }
  ]

  visit_fields =
    visit_fields ++
      if has_co_applicant do
        [
          %{
            "type" => "options",
            "name" => "Met with All Co-applicants?",
            "label" => "Met with All Co-applicants?",
            "prompt" => "Select",
            "options" => yes_no
          }
        ]
      else
        []
      end

  branch_fields = [
    %{"type" => "text", "name" => "Nearest Ardent Branch Name", "label" => "Nearest Ardent Branch Name"},
    %{
      "type" => "number",
      "name" => "Distance from Nearest Ardent Branch",
      "label" => "Distance from Nearest Ardent Branch (km)",
      "prompt" => "Kilometres"
    },
    %{
      "type" => "options",
      "name" => "RM/BM Located at Nearest Ardent Branch?",
      "label" => "RM/BM Located at Nearest Ardent Branch?",
      "prompt" => "Select",
      "options" => yes_no
    },
    %{
      "type" => "options",
      "name" => "Residence Locality Area Observed",
      "label" => "Residence Locality Area Observed",
      "prompt" => "Select",
      "options" => [
        "Slum",
        "Main Road",
        "Developed Market Area",
        "Colony / Township",
        "City Outskirts",
        "Rural Area"
      ]
    }
  ]

  proximity_fields = [
    %{"type" => "boolean", "name" => "Proximity — Auto Stand", "label" => "Auto Stand"},
    %{"type" => "boolean", "name" => "Proximity — Railway Station", "label" => "Railway Station"},
    %{"type" => "boolean", "name" => "Proximity — Bus Stand", "label" => "Bus Stand"},
    %{"type" => "boolean", "name" => "Proximity — Market", "label" => "Market"}
  ]

  ownership_fields =
    [
      %{
        "type" => "text",
        "name" => "Stability (Months)",
        "label" => "Residence Stability in Current House (Months)"
      },
      %{
        "type" => "number",
        "name" => "Residence Stability in Same City (Months)",
        "label" => "Residence Stability in Same City (Months)",
        "prompt" => "Months"
      },
      %{
        "type" => "options",
        "name" => "Residence Ownership Verified As",
        "label" => "Residence Ownership Verified As",
        "prompt" => "Select",
        "options" => [
          "Self-owned",
          "Parent-owned",
          "Spouse-owned",
          "Co-owned",
          "Rented House"
        ]
      }
    ] ++
      if show_rent_amount do
        [
          %{
            "type" => "number",
            "name" => "Monthly Rent Amount",
            "label" => "Monthly Rent Amount",
            "prompt" => "Amount in INR"
          }
        ]
      else
        []
      end

  physical_fields = [
    %{
      "type" => "options",
      "name" => "Type of Residence",
      "label" => "Type of Residence",
      "prompt" => "Select",
      "options" => ["Flat", "Individual House", "Bungalow", "Others"]
    },
    %{
      "type" => "text",
      "name" => "Property Owner Name as per Latest Utility Bill",
      "label" => "Property Owner Name as per Latest Utility Bill"
    },
    %{
      "type" => "options",
      "name" => "Residence Condition",
      "label" => "Residence Condition",
      "prompt" => "Select",
      "options" => ["Tin Shed", "Asbestos Roof", "In a Building", "RCC Roofed", "Others"]
    },
    %{
      "type" => "number",
      "name" => "Approximate House Measurement (sq. ft.)",
      "label" => "Approximate House Measurement (sq. ft.)",
      "prompt" => "Square feet"
    }
  ]

  reference_fields = [
    %{
      "type" => "options",
      "name" => "Neighbour Reference Check",
      "label" => "Neighbour Reference Check",
      "prompt" => "Select",
      "options" => ["Positive", "Negative"]
    },
    %{
      "type" => "textarea",
      "name" => "Neighbour Reference Feedback",
      "label" => "Neighbour Reference Feedback"
    },
    %{
      "type" => "options",
      "name" => "Relative Reference Check",
      "label" => "Relative Reference Check",
      "prompt" => "Select",
      "options" => ["Positive", "Negative"]
    },
    %{
      "type" => "textarea",
      "name" => "Relative Reference Feedback",
      "label" => "Relative Reference Feedback"
    },
    %{
      "type" => "options",
      "name" => "Applicant Photo Taken at Residence Premises?",
      "label" => "Applicant Photo Taken at Residence Premises?",
      "prompt" => "Select",
      "options" => yes_no
    }
  ]

  visit_fields ++ branch_fields ++ proximity_fields ++ ownership_fields ++ physical_fields ++
    reference_fields
end

residence_proximity_keys = [
  "Proximity — Auto Stand",
  "Proximity — Railway Station",
  "Proximity — Bus Stand",
  "Proximity — Market"
]

# FOS-local business-proof vocabulary (from document_tags / KYB + Business Documents — not UDC).
business_proof_document_options = [
  "Udyam",
  "GST",
  "Alternate Business Proof",
  "Business Registration Proof"
]

# ACPL verification document uploads (kyc_info) — Residence vs Business split
residence_verification_document_types = [
  "Ownership Proof (sale deed + EB bill)",
  "Rent Agreement",
  "Applicant at Residence Premises Photo"
]

residence_verification_document_labels = %{
  "Ownership Proof (sale deed + EB bill)" => "Residence Ownership / Occupancy Proof",
  "Rent Agreement" => "Rent Agreement",
  "Applicant at Residence Premises Photo" => "Applicant at Residence Premises Photo"
}

business_verification_document_types = [
  "Business Registration Proof",
  "Applicant at Business Premises Photo",
  "CPV Reports",
  "FI Report"
]

business_verification_document_labels = %{
  "Business Registration Proof" => "Business Proof Document",
  "Applicant at Business Premises Photo" => "Applicant at Business Premises Photo",
  "CPV Reports" => "CPV Reports",
  "FI Report" => "FI Report"
}

# Shared helper: build attachment-only KYC forms for the given document types.
# label_map remaps attachment UI labels without changing document_type storage.
build_entity_kyc_document_forms = fn entity, document_types, label_map ->
  kyc_info_field = get_kyc_info_field.(entity)
  existing_kyc_info = Map.get(entity, kyc_info_field, [])

  Enum.map(document_types, fn doc_type ->
    existing = Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == doc_type end)

    kyc_struct =
      case {entity, existing} do
        {_, %{} = found} ->
          found

        {%Dash.SoleProprietorships.SoleProprietorship{} = sp, _} ->
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: doc_type}

        {%Dash.Companies.Company{} = company, _} ->
          %Dash.Companies.KycInfo{company_id: company.id, document_type: doc_type}

        {%Dash.PartnershipFirms.PartnershipFirm{} = pf, _} ->
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: doc_type}
      end

    attach_label = Map.get(label_map, doc_type, doc_type)
    KycInfo.create_form_action(kyc_struct, layout: [["attachments", attach_label, "files"]])
  end)
end

# BVR observation UDFs on Business VerificationDetails.udfd.
# Stability (Months) key is preserved (name == storage key); "label" is display-only.
yes_no = ["Yes", "No"]
yes_no_not_required = ["Yes", "No", "Not Required"]

bvr_proximity_keys = [
  "Proximity — Auto Stand",
  "Proximity — Railway Station",
  "Proximity — Bus Stand"
]

build_business_verification_udf_sections = fn opts ->
  has_co_applicant = Keyword.get(opts, :has_co_applicant, false)
  show_name_board_mismatch = Keyword.get(opts, :show_name_board_mismatch, false)
  include_sourcing_rm_field = Keyword.get(opts, :include_sourcing_rm_field, true)

  visit =
    (if include_sourcing_rm_field,
       do: [%{"type" => "text", "name" => "Sourcing RM Name", "label" => "Sourcing RM Name"}],
       else: []) ++
      [
        %{"type" => "text", "name" => "Nearest Landmark", "label" => "Nearest Landmark"},
        %{"type" => "geotag", "name" => "Geo Location", "label" => "Geo Location"}
      ]

  proof =
    [
      %{
        "type" => "options",
        "name" => "Document Submitted as Business Proof",
        "label" => "Document Submitted as Business Proof",
        "prompt" => "Select",
        "options" => business_proof_document_options
      },
      %{
        "type" => "text",
        "name" => "Business Name as per Submitted Proof",
        "label" => "Business Name as per Submitted Proof"
      },
      %{
        "type" => "options",
        "name" => "Business Name Board Seen?",
        "label" => "Business Name Board Seen?",
        "prompt" => "Select",
        "options" => yes_no
      }
    ] ++
      if show_name_board_mismatch do
        [
          %{
            "type" => "options",
            "name" => "Business Name Mismatch Between Business Proof and Name Board?",
            "label" => "Business Name Mismatch Between Business Proof and Name Board?",
            "prompt" => "Select when name board was seen",
            "options" => yes_no
          }
        ]
      else
        []
      end

  branch = [
    %{"type" => "text", "name" => "Nearest Ardent Branch Name", "label" => "Nearest Ardent Branch Name"},
    %{
      "type" => "number",
      "name" => "Distance from Nearest Ardent Branch",
      "label" => "Distance from Nearest Ardent Branch (km)",
      "prompt" => "Kilometres"
    },
    %{
      "type" => "options",
      "name" => "RM/BM Located at Nearest Ardent Branch?",
      "label" => "RM/BM Located at Nearest Ardent Branch?",
      "prompt" => "Select",
      "options" => yes_no
    },
    %{
      "type" => "options",
      "name" => "Business Locality Area Observed",
      "label" => "Business Locality Area Observed",
      "prompt" => "Select",
      "options" => [
        "Slum",
        "Main Road",
        "Developed Market Area",
        "Colony / Township",
        "City Outskirts",
        "Rural Area"
      ]
    }
  ]

  proximity = [
    %{
      "type" => "boolean",
      "name" => "Proximity — Auto Stand",
      "label" => "Auto Stand"
    },
    %{
      "type" => "boolean",
      "name" => "Proximity — Railway Station",
      "label" => "Railway Station"
    },
    %{
      "type" => "boolean",
      "name" => "Proximity — Bus Stand",
      "label" => "Bus Stand"
    }
  ]

  observation = [
    %{
      "type" => "options",
      "name" => "Main Activity Seen",
      "label" => "Main Activity Seen",
      "prompt" => "Select",
      "options" => ["No Activity Seen", "Trading", "Services", "Job Work", "Manufacturing"]
    },
    %{"type" => "text", "name" => "Main Product Seen", "label" => "Main Product Seen"},
    %{
      "type" => "textarea",
      "name" => "Observed Business Activity Details",
      "label" => "Observed Business Activity Details"
    },
    %{
      "type" => "number",
      "name" => "Number of Employees Seen",
      "label" => "Number of Employees Seen",
      "prompt" => "Minimum 0"
    },
    %{
      "type" => "text",
      "name" => "Stability (Months)",
      "label" => "Current Business Premises Stability (Months)"
    },
    %{
      "type" => "options",
      "name" => "Stocks Seen During PD?",
      "label" => "Stocks Seen During PD?",
      "prompt" => "Select",
      "options" => yes_no
    }
  ]

  gst = [
    %{
      "type" => "options",
      "name" => "GST Proof Taken?",
      "label" => "GST Proof Taken?",
      "prompt" => "Select",
      "options" => yes_no_not_required
    },
    %{
      "type" => "options",
      "name" => "ITR / Tax Compliant",
      "label" => "ITR / Tax Compliant?",
      "prompt" => "Select",
      "options" => yes_no
    },
    %{
      "type" => "options",
      "name" => "ITR / Tax Proof Taken?",
      "label" => "ITR / Tax Proof Taken?",
      "prompt" => "Select",
      "options" => yes_no_not_required
    }
  ]

  presence =
    [
      %{
        "type" => "options",
        "name" => "Met with Applicant?",
        "label" => "Met with Applicant?",
        "prompt" => "Select",
        "options" => yes_no
      }
    ] ++
      if has_co_applicant do
        [
          %{
            "type" => "options",
            "name" => "Met with All Co-applicants?",
            "label" => "Met with All Co-applicants?",
            "prompt" => "Select",
            "options" => yes_no
          }
        ]
      else
        []
      end ++
      [
        %{
          "type" => "options",
          "name" => "Applicant Photo Taken at Business Premises?",
          "label" => "Applicant Photo Taken at Business Premises?",
          "prompt" => "Select",
          "options" => yes_no
        }
      ]

  neighbour = [
    %{
      "type" => "options",
      "name" => "Business Neighbour Reference Check",
      "label" => "Business Neighbour Reference Check",
      "prompt" => "Select",
      "options" => ["Positive", "Negative"]
    },
    %{
      "type" => "textarea",
      "name" => "Business Neighbour Reference Feedback",
      "label" => "Business Neighbour Reference Feedback"
    }
  ]

  %{
    visit: visit,
    proof: proof,
    branch: branch,
    proximity: proximity,
    observation: observation,
    gst: gst,
    presence: presence,
    neighbour: neighbour
  }
end

build_business_verification_udf_schema = fn opts ->
  s = build_business_verification_udf_sections.(opts)
  s.visit ++ s.proof ++ s.branch ++ s.proximity ++ s.observation ++ s.gst ++ s.presence ++ s.neighbour
end

# Backward-compatible default (no co-applicant / no mismatch gate).
business_verification_details_udf_schema = build_business_verification_udf_schema.([])

# Company VerificationDetails uses Ecto.Enum atoms (Partnership uses spaced strings):
#   type_of_verification: :VirtualPD | :PhysicalPD | :PhysicalFI | :TeleVerification | :ReferenceVerification
#   place_of_verification: :Residence | :Office | :Factory | :Property | :RentalPremises | :PermanentAddress
# FOS "Business" tab maps to :PhysicalPD @ :Office — never type_of_verification: "Business" / "Physical PD".
company_business_verification_types = [:PhysicalPD, :PhysicalFI, "PhysicalPD", "PhysicalFI"]
company_business_places = [:Office, :Factory, "Office", "Factory"]

is_company_business_verification? = fn vd ->
  type = Map.get(vd, :type_of_verification)
  place = Map.get(vd, :place_of_verification)
  type in company_business_verification_types or place in company_business_places
end

# Partnership firm options (master_schema) use spaced string labels
partnership_business_verification_types = ["Physical PD", "Physical FI", "PhysicalPD", "PhysicalFI", :PhysicalPD, :PhysicalFI]

is_partnership_business_verification? = fn vd ->
  type = Map.get(vd, :type_of_verification)
  place = Map.get(vd, :place_of_verification)
  type in partnership_business_verification_types or place in ["Office", "Factory", :Office, :Factory]
end

# --- BVR trade references (Supplier / Buyer) on VerificationDetails ---
# Discriminators: type_of_verification (entity-canonical) + udfd Reference Context/Type.
# Do not filter on relationship_with_borrowers alone.
trade_ref_udfd? = fn vd ->
  udfd = Map.get(vd, :udfd) || Map.get(vd, "udfd") || %{}
  Map.get(udfd, "Reference Context") == "Business" and
    Map.get(udfd, "Reference Type") in ["Supplier", "Buyer"]
end

reference_verification_type_for = fn
  %Dash.Companies.Company{} -> "ReferenceVerification"
  _ -> "Reference Verification"
end

is_reference_verification_type? = fn vd, entity ->
  type = Map.get(vd, :type_of_verification)
  case entity do
    %Dash.Companies.Company{} ->
      type in ["ReferenceVerification", :ReferenceVerification]

    _ ->
      type in ["Reference Verification", "ReferenceVerification", :ReferenceVerification]
  end
end

is_business_observation_vd? = fn entity, vd ->
  cond do
    trade_ref_udfd?.(vd) ->
      false

    match?(%Dash.Companies.Company{}, entity) ->
      is_company_business_verification?.(vd)

    match?(%Dash.PartnershipFirms.PartnershipFirm{}, entity) ->
      is_partnership_business_verification?.(vd)

    true ->
      Map.get(vd, :type_of_verification) == "Business"
  end
end

list_business_trade_refs = fn entity, kind ->
  ref_type = if(kind == :supplier, do: "Supplier", else: "Buyer")
  verification_details_field = get_verification_details_field.(entity)
  existing = Map.get(entity, verification_details_field, []) || []

  Enum.filter(existing, fn vd ->
    udfd = Map.get(vd, :udfd) || %{}

    is_reference_verification_type?.(vd, entity) and
      Map.get(udfd, "Reference Context") == "Business" and
      Map.get(udfd, "Reference Type") == ref_type
  end)
end

trade_ref_form_layout = [
  ["name_of_person_contacted", "Name of Person", "text"],
  ["address_pincode", "Address", "textarea"],
  ["contact_no", "Contact Number", "text"],
  ["verified_vintage", "Number of Years Known", "integer"],
  ["verification_comments", "Feedback", "textarea"]
]

build_trade_ref_struct = fn entity, kind ->
  ref_type = if(kind == :supplier, do: "Supplier", else: "Buyer")
  # Company VerificationDetails.relationship_with_borrowers is Ecto.Enum (atoms).
  # SP / PF use string options from master_schema.
  relationship =
    case {entity, kind} do
      {%Dash.Companies.Company{}, :supplier} -> :Supplier
      {%Dash.Companies.Company{}, _} -> :Customer
      {_, :supplier} -> "Supplier"
      {_, _} -> "Customer"
    end

  type = reference_verification_type_for.(entity)

  udfd = %{
    "Reference Context" => "Business",
    "Reference Type" => ref_type
  }

  case entity do
    %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
      %Dash.SoleProprietorships.VerificationDetails{
        sole_proprietorship_id: sp.id,
        type_of_verification: type,
        relationship_with_borrowers: relationship,
        udfd: udfd
      }

    %Dash.Companies.Company{} = company ->
      %Dash.Companies.VerificationDetails{
        company_id: company.id,
        type_of_verification: :ReferenceVerification,
        relationship_with_borrowers: relationship,
        udfd: udfd
      }

    %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
      %Dash.PartnershipFirms.VerificationDetails{
        partnership_firm_id: pf.id,
        type_of_verification: type,
        relationship_with_borrowers: relationship,
        udfd: udfd
      }
  end
end

trade_ref_udv = fn entity, kind ->
  ref_type = if(kind == :supplier, do: "Supplier", else: "Buyer")

  relationship =
    case {entity, kind} do
      {%Dash.Companies.Company{}, :supplier} -> :Supplier
      {%Dash.Companies.Company{}, _} -> :Customer
      {_, :supplier} -> "Supplier"
      {_, _} -> "Customer"
    end

  type = reference_verification_type_for.(entity)

  fn changeset ->
    udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

    udfd =
      udfd
      |> Map.put("Reference Context", "Business")
      |> Map.put("Reference Type", ref_type)

    changeset
    |> Ecto.Changeset.put_change(:udfd, udfd)
    |> Ecto.Changeset.put_change(
      :type_of_verification,
      if(match?(%Dash.Companies.Company{}, entity), do: :ReferenceVerification, else: type)
    )
    |> Ecto.Changeset.put_change(:relationship_with_borrowers, relationship)
  end
end

trade_ref_form_component_module = fn
  %Dash.SoleProprietorships.SoleProprietorship{} ->
    DashWeb.SoleProprietorship.VerificationDetailsLive.FormComponent

  %Dash.Companies.Company{} ->
    DashWeb.Company.VerificationDetailsLive.FormComponent

  %Dash.PartnershipFirms.PartnershipFirm{} ->
    DashWeb.PartnershipFirm.VerificationDetailsLive.FormComponent
end

trade_ref_save_button_text = fn kind, action ->
  case {kind, action} do
    {:supplier, :new} -> "Add Supplier / Seller Reference"
    {:supplier, _} -> "Update Supplier / Seller Reference"
    {:buyer, :new} -> "Add Buyer Reference"
    {:buyer, _} -> "Update Buyer Reference"
  end
end

trade_ref_entity_assigns = fn entity ->
  case entity do
    %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
      %{
        sole_proprietorship_id: sp.id,
        sole_proprietorship_name: Map.get(sp, :name),
        layout_key: "sole_proprietorship_verification_details"
      }

    %Dash.Companies.Company{} = company ->
      %{
        company_id: company.id,
        company_name: Map.get(company, :name),
        layout_key: "company_verification_details"
      }

    %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
      %{
        partnership_firm_id: pf.id,
        partnership_firm_name: Map.get(pf, :name),
        layout_key: "partnership_firm_verification_details"
      }
  end
end

# Supplier / Buyer references — original FOS pattern: table + edit forms + add form
# as live_components on the Business tab (no table_form / ActionForm, no sibling tabs).
build_trade_ref_form_assigns = fn entity, user, application, kind, record, action, form_id ->
  entity_assigns = trade_ref_entity_assigns.(entity) |> Map.drop([:layout_key])

  base =
    Map.merge(entity_assigns, %{
      id: form_id,
      module: trade_ref_form_component_module.(entity),
      action: action,
      application: application,
      current_user: user,
      application_id: application.id,
      product_id: product_id,
      patch: "/fos/applications/#{application.id}",
      user_layout: trade_ref_form_layout,
      udf: [],
      udv: trade_ref_udv.(entity, kind)
    })

  if action == :edit and not is_nil(record) do
    Map.put(base, :verification_details, record)
  else
    base
  end
end

build_trade_refs_section = fn entity, user, application, kind ->
  label = if(kind == :supplier, do: "Supplier / Seller Reference", else: "Buyer Reference")
  refs = list_business_trade_refs.(entity, kind)
  kind_s = to_string(kind)

  table =
    if length(refs) > 0 do
      headers = ["Name of Person", "Contact Number", "Years Known", "Feedback"]

      rows =
        Enum.map(refs, fn rec ->
          [
            ["text", Map.get(rec, :name_of_person_contacted) || "—"],
            ["text", Map.get(rec, :contact_no) || "—"],
            ["text", to_string(Map.get(rec, :verified_vintage) || "—")],
            ["text", Map.get(rec, :verification_comments) || "—"]
          ]
        end)

      ["table", [label <> "s", [headers | rows]]]
    else
      ["text", "No #{label} records yet. Add one below."]
    end

  edit_forms =
    refs
    |> Enum.filter(fn rec -> not is_nil(Map.get(rec, :id)) end)
    |> Enum.map(fn rec ->
      [
        "live_component",
        build_trade_ref_form_assigns.(
          entity,
          user,
          application,
          kind,
          rec,
          :edit,
          "bvr_#{kind_s}_#{entity.id}_#{rec.id}"
        )
      ]
    end)

  new_form = [
    "live_component",
    build_trade_ref_form_assigns.(
      entity,
      user,
      application,
      kind,
      nil,
      :new,
      "bvr_#{kind_s}_new_#{entity.id}"
    )
  ]

  [
    "rows",
    (
      [[[ "column", nil, ["text", label] ]]] ++
        [[[ "column", nil, table ]]] ++
        Enum.map(edit_forms, fn form -> [["column", nil, form]] end) ++
        [[[ "column", nil, new_form ]]]
    )
  ]
end

# Geotag does NOT render via ProductApplication / BusinessInfo `udf:` expansion.
# Verified pattern: VerificationDetails.create_form_action with an `udfd` layout
# row + udf_schema geotag (same as Residence/Business verification tabs).
# `layout: []` leaves only a dead label — CompoundForm has nowhere to expand UDFs.
pd_geo_location_udf_schema = [
  %{"type" => "geotag", "name" => "Geo Location"}
]

pd_geo_location_layout = [
  ["udfd", "Location", "udf"]
]

build_pd_geo_verification_struct = fn entity, kind ->
  verification_details_field = get_verification_details_field.(entity)
  existing = Map.get(entity, verification_details_field, []) || []

  found =
    case kind do
      :residence ->
        Enum.find(existing, fn vd ->
          type = Map.get(vd, :type_of_verification)
          place = Map.get(vd, :place_of_verification)
          type in ["Residence", :Residence] or place in ["Residence", :Residence]
        end)

      :business ->
        Enum.find(existing, fn vd ->
          is_business_observation_vd?.(entity, vd)
        end)
    end

  found ||
    case {entity, kind} do
      {%Dash.SoleProprietorships.SoleProprietorship{} = sp, :residence} ->
        %Dash.SoleProprietorships.VerificationDetails{
          sole_proprietorship_id: sp.id,
          type_of_verification: "Residence"
        }

      {%Dash.SoleProprietorships.SoleProprietorship{} = sp, :business} ->
        %Dash.SoleProprietorships.VerificationDetails{
          sole_proprietorship_id: sp.id,
          type_of_verification: "Business"
        }

      {%Dash.Companies.Company{} = company, :residence} ->
        %Dash.Companies.VerificationDetails{
          company_id: company.id,
          type_of_verification: :PhysicalPD,
          place_of_verification: :Residence
        }

      {%Dash.Companies.Company{} = company, :business} ->
        %Dash.Companies.VerificationDetails{
          company_id: company.id,
          type_of_verification: :PhysicalPD,
          place_of_verification: :Office
        }

      {%Dash.PartnershipFirms.PartnershipFirm{} = pf, :residence} ->
        %Dash.PartnershipFirms.VerificationDetails{
          partnership_firm_id: pf.id,
          type_of_verification: "Physical PD",
          place_of_verification: "Residence"
        }

      {%Dash.PartnershipFirms.PartnershipFirm{} = pf, :business} ->
        %Dash.PartnershipFirms.VerificationDetails{
          partnership_firm_id: pf.id,
          type_of_verification: "Physical PD",
          place_of_verification: "Office"
        }
    end
end

build_pd_geo_form = fn application, user, entity, kind, form_id ->
  vd = build_pd_geo_verification_struct.(entity, kind)

  [
    "live_component",
    %{
      id: form_id,
      module: DashWeb.Components.Actions.CompoundFormComponent,
      application: application,
      current_user: user,
      container_class: "bg-white shadow sm:rounded-lg p-4 mt-4",
      save_button_container_class: "mt-3 flex justify-end",
      form_data: %{
        forms: [
          VerificationDetails.create_form_action(vd,
            layout: pd_geo_location_layout,
            udf_schema: pd_geo_location_udf_schema
          )
        ]
      }
    }
  ]
end

entity_verification_details_action = fn application, user, entity ->
  _entity_type_display = get_entity_type_display.(entity, application)
  is_primary_applicant = Map.get(entity, :applicant_type, "") == "Applicant"

  # Preload application associations used by Declared Context + Loan End Use.
  application =
    Dash.Repo.preload(
      application,
      [
        :loan_requirement,
        sole_proprietorships: [
          :sole_proprietorship_business_info,
          :sole_proprietorship_verification_details,
          :sole_proprietorship_kyc_info,
          :sole_proprietorship_dependent_info,
          :sole_proprietorship_family_info,
          :current_address
        ],
        companies: [:company_business_info, :company_verification_details, :company_kyc_info],
        partnership_firms: [
          :partnership_firm_business_info,
          :partnership_firm_verification_details,
          :partnership_firm_kyc_info
        ]
      ],
      force: true
    )

  # Rebind entity from preloaded application so BI / VD / KYC are loaded.
  entity =
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{id: id} ->
        Enum.find(application.sole_proprietorships || [], fn e -> e.id == id end) || entity

      %Dash.Companies.Company{id: id} ->
        Enum.find(application.companies || [], fn e -> e.id == id end) || entity

      %Dash.PartnershipFirms.PartnershipFirm{id: id} ->
        Enum.find(application.partnership_firms || [], fn e -> e.id == id end) || entity

      other ->
        other
    end

  entity_name = Map.get(entity, :name, "Unknown")

  has_co_applicant =
    Enum.any?(get_all_entities.(application), fn e ->
      Map.get(e, :applicant_type, "") == "Co-Applicant"
    end)

  verification_details_field = get_verification_details_field.(entity)
  existing_verification_details = Map.get(entity, verification_details_field, []) || []

  residence_verification =
    Enum.find(existing_verification_details, fn vd ->
      type = Map.get(vd, :type_of_verification)
      place = Map.get(vd, :place_of_verification)
      type in ["Residence", :Residence] or place in ["Residence", :Residence]
    end)

  business_verification =
    Enum.find(existing_verification_details, fn vd ->
      is_business_observation_vd?.(entity, vd)
    end)

  {residence_verification_data, business_verification_data} =
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
        {
          residence_verification ||
            %Dash.SoleProprietorships.VerificationDetails{
              sole_proprietorship_id: sp.id,
              type_of_verification: "Residence"
            },
          business_verification ||
            %Dash.SoleProprietorships.VerificationDetails{
              sole_proprietorship_id: sp.id,
              type_of_verification: "Business"
            }
        }

      %Dash.Companies.Company{} = company ->
        {
          residence_verification ||
            %Dash.Companies.VerificationDetails{
              company_id: company.id,
              type_of_verification: :PhysicalPD,
              place_of_verification: :Residence
            },
          business_verification ||
            %Dash.Companies.VerificationDetails{
              company_id: company.id,
              type_of_verification: :PhysicalPD,
              place_of_verification: :Office
            }
        }

      %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
        {
          residence_verification ||
            %Dash.PartnershipFirms.VerificationDetails{
              partnership_firm_id: pf.id,
              type_of_verification: "Physical PD",
              place_of_verification: "Residence"
            },
          business_verification ||
            %Dash.PartnershipFirms.VerificationDetails{
              partnership_firm_id: pf.id,
              type_of_verification: "Physical PD",
              place_of_verification: "Office"
            }
        }
    end

  staff_name =
    Map.get(user, :name) || Map.get(user, "name") ||
      Map.get(user, :email) || Map.get(user, "email") || ""

  app_udfd = Map.get(application, :udfd) || %{}

  sourcing_rm =
    Map.get(app_udfd, "RM Name") ||
      Map.get(app_udfd, "Sourcing RM Name") ||
      Map.get(app_udfd, "Sourcing RM") ||
      ""

  sourcing_rm =
    if is_binary(sourcing_rm), do: String.trim(sourcing_rm), else: to_string(sourcing_rm || "")

  sourcing_rm_available? = sourcing_rm not in [nil, ""]

  # --- Declared Business Context: entity-type-specific BI resolution ---
  normalize_bi_records = fn raw ->
    cond do
      match?(%Ecto.Association.NotLoaded{}, raw) ->
        []

      is_list(raw) ->
        Enum.reject(raw, fn rec -> match?(%Ecto.Association.NotLoaded{}, rec) end)

      is_struct(raw) and Map.has_key?(Map.from_struct(raw), :__meta__) ->
        # Loaded has_many/has_one BI struct
        [raw]

      is_map(raw) and (Map.has_key?(raw, :id) or Map.has_key?(raw, "id") or
                         Map.has_key?(raw, :nature_of_business) or Map.has_key?(raw, "nature_of_business") or
                         Map.has_key?(raw, :udfd) or Map.has_key?(raw, "udfd")) ->
        [raw]

      true ->
        []
    end
  end

  bi_filled? = fn rec ->
    id = Map.get(rec, :id) || Map.get(rec, "id")
    name = Map.get(rec, :business_name) || Map.get(rec, "business_name")
    nature = Map.get(rec, :nature_of_business) || Map.get(rec, "nature_of_business")
    office = Map.get(rec, :office_type) || Map.get(rec, "office_type")
    udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}

    not is_nil(id) or
      (is_binary(name) and String.trim(to_string(name)) != "") or
      (is_binary(nature) and String.trim(to_string(nature)) != "") or
      (is_binary(office) and String.trim(to_string(office)) != "") or
      map_size(udfd) > 0
  end

  bi_from_entity = fn e ->
    field = get_business_info_field.(e)
    records = normalize_bi_records.(Map.get(e, field))
    Enum.find(records, &bi_filled?.(&1)) || List.first(records)
  end

  # Prefer selected entity BI; else PD-target entity (Applicant with filled BI); else any filled BI.
  {bi, bi_entity} =
    case bi_from_entity.(entity) do
      nil ->
        all =
          (application.sole_proprietorships || []) ++
            (application.companies || []) ++
            (application.partnership_firms || [])

        sorted =
          Enum.sort_by(all, fn e ->
            if Map.get(e, :applicant_type, "") == "Applicant", do: 0, else: 1
          end)

        case Enum.find_value(sorted, fn e ->
               case bi_from_entity.(e) do
                 nil -> nil
                 rec -> {rec, e}
               end
             end) do
          {rec, e} -> {rec, e}
          nil -> {nil, entity}
        end

      rec ->
        {rec, entity}
    end

  bi_udfd =
    if is_map(bi) do
      Map.get(bi, :udfd) || Map.get(bi, "udfd") || %{}
    else
      %{}
    end

  bi_get = fn key ->
    if is_map(bi) do
      Map.get(bi, key) || Map.get(bi, to_string(key))
    else
      nil
    end
  end

  udfd_get = fn keys ->
    Enum.find_value(List.wrap(keys), fn k ->
      v = Map.get(bi_udfd, k)
      if v in [nil, ""], do: nil, else: v
    end)
  end

  gst_registered = udfd_get.(["GST Registered"])

  loan_requirement = Map.get(application, :loan_requirement)

  lr_udfd =
    if is_map(loan_requirement) do
      Map.get(loan_requirement, :udfd) || Map.get(loan_requirement, "udfd") || %{}
    else
      %{}
    end

  loan_end_use =
    Map.get(lr_udfd, "Loan End Use") || Map.get(lr_udfd, "Loan End Use — Others")

  registration_date =
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        bi_get.(:date_of_incorporation) || bi_get.(:registration_date)

      %Dash.Companies.Company{} ->
        Map.get(bi_entity, :registration_date) || Map.get(bi_entity, "registration_date") ||
          bi_get.(:date_of_incorporation) || bi_get.(:registration_date)

      %Dash.PartnershipFirms.PartnershipFirm{} ->
        Map.get(bi_entity, :registration_date) || Map.get(bi_entity, "registration_date") ||
          bi_get.(:date_of_incorporation) || bi_get.(:registration_date)

      _ ->
        bi_get.(:date_of_incorporation) || bi_get.(:registration_date)
    end

  display_ctx = fn v ->
    case v do
      nil -> "—"
      "" -> "—"
      %Date{} = d -> Date.to_iso8601(d)
      other -> to_string(other)
    end
  end

  display_stock = fn v ->
    case v do
      nil -> "Not captured in Business PD"
      "" -> "Not captured in Business PD"
      other -> to_string(other)
    end
  end

  # Stamp staff / RM / proximity defaults / GST suggest onto observation VD.
  business_verification_data =
    (
      udfd = Map.get(business_verification_data, :udfd) || %{}

      udfd =
        Enum.reduce(bvr_proximity_keys, udfd, fn key, acc ->
          Map.put_new(acc, key, false)
        end)

      udfd =
        if sourcing_rm_available? do
          Map.put(udfd, "Sourcing RM Name", to_string(sourcing_rm))
        else
          udfd
        end

      udfd =
        if staff_name not in [nil, ""] do
          Map.put(udfd, "Visiting Ardent Staff Name", to_string(staff_name))
        else
          udfd
        end

      udfd =
        if Map.get(udfd, "GST Proof Taken?") in [nil, ""] and gst_registered == "No" do
          Map.put(udfd, "GST Proof Taken?", "Not Required")
        else
          udfd
        end

      Map.put(business_verification_data, :udfd, udfd)
    )

  saved_udfd = Map.get(business_verification_data, :udfd) || %{}
  show_name_board_mismatch = Map.get(saved_udfd, "Business Name Board Seen?") == "Yes"
  show_stock_context = Map.get(saved_udfd, "Stocks Seen During PD?") == "Yes"

  flat_udf_schema =
    build_business_verification_udf_schema.(
      has_co_applicant: has_co_applicant,
      show_name_board_mismatch: show_name_board_mismatch,
      include_sourcing_rm_field: not sourcing_rm_available?
    )

  section_card = fn title, rows ->
    if rows in [nil, []] do
      ["text", title]
    else
      ["list", [title, rows]]
    end
  end

  declared_context =
    section_card.("Declared Business Context", [
      ["Business Entity Name", display_ctx.(Map.get(bi_entity, :name) || entity_name)],
      ["Declared Main Activity", display_ctx.(bi_get.(:nature_of_business))],
      ["Main Product", display_ctx.(udfd_get.(["Main Product"]))],
      ["GST Registered", display_ctx.(gst_registered)],
      ["Business Ownership Type", display_ctx.(bi_get.(:office_type))],
      ["Business Registration Date", display_ctx.(registration_date)],
      ["Business Facility Type", display_ctx.(udfd_get.(["Business Facility Type"]))],
      ["Shop Size", display_ctx.(udfd_get.(["Shop Size"]))],
      ["Branch-to-Business Distance", display_ctx.(udfd_get.(["Branch-to-Business Distance"]))],
      ["Stock Observed", display_ctx.(udfd_get.(["Stock Observed"]))],
      ["Annual Turnover", display_ctx.(udfd_get.(["Turnover (Annual)", "Annual Turnover"]))],
      ["Loan End Use", display_ctx.(loan_end_use)]
    ])

  visit_readonly_rows =
    [["Visiting Ardent Staff Name", display_ctx.(staff_name)]] ++
      if sourcing_rm_available? do
        [["Sourcing RM Name", display_ctx.(sourcing_rm)]]
      else
        []
      end

  stock_under_observation =
    if show_stock_context do
      section_card.("Physical Business Observation — Stock Observed", [
        ["Stock Observed", display_stock.(udfd_get.(["Stock Observed"]))]
      ])
    else
      nil
    end

  visit_readonly =
    section_card.("Visit Details", visit_readonly_rows)

  # Single observation form — one Save (avoids per-section Save clutter).
  visit_core_field_order = [
    "name_of_person_contacted",
    "contact_no",
    "address_pincode",
    "relationship_with_borrowers",
    "visit_on",
    "visit_at"
  ]

  visit_cores =
    visit_core_field_order
    |> Enum.map(fn field ->
      Enum.find(business_verification_details_form_fields, fn [f | _] -> f == field end)
    end)
    |> Enum.reject(&is_nil/1)

  outcome_fields =
    ["verification_status", "verification_comments", "attachments"]
    |> Enum.map(fn field ->
      Enum.find(business_verification_details_form_fields, fn [f | _] -> f == field end)
    end)
    |> Enum.reject(&is_nil/1)

  additional_fields =
    ["verified_vintage", "tpc_reference"]
    |> Enum.map(fn field ->
      Enum.find(business_verification_details_form_fields, fn [f | _] -> f == field end)
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.map(fn
      ["verified_vintage", _, t] -> ["verified_vintage", "Known Since (Months)", t]
      other -> other
    end)

  combined_layout =
    visit_cores ++
      [["udfd", "Business Verification", "udf"]] ++
      outcome_fields ++
      additional_fields

  # Single CompoundForm — one Save for the whole visit (no per-section Save buttons).
  business_form = [
    "live_component",
    %{
      id: "business_verification_form_#{entity.id}",
      module: DashWeb.Components.Actions.CompoundFormComponent,
      application: application,
      current_user: user,
      container_class: "bg-white shadow sm:rounded-lg p-4 mt-2",
      save_button_container_class: "mt-4 flex justify-end border-t border-gray-100 pt-3",
      save_button_text: "Save Business Verification",
      button_text: "Save Business Verification",
      title: "Save Business Verification",
      form_data: %{
        forms: [
          VerificationDetails.create_form_action(business_verification_data,
            layout: combined_layout,
            udf_schema: flat_udf_schema
          )
        ]
      }
    }
  ]

  observation_block =
    [visit_readonly, stock_under_observation, business_form]
    |> Enum.reject(&is_nil/1)

  # --- Residence Verification (HVR observation) ---
  app_udfd_res = Map.get(application, :udfd) || %{}

  format_address = fn addr ->
    cond do
      is_nil(addr) or addr == %{} ->
        nil

      match?(%Ecto.Association.NotLoaded{}, addr) ->
        nil

      true ->
        parts =
          [
            Map.get(addr, :address_line_1) || Map.get(addr, "address_line_1"),
            Map.get(addr, :address_line_2) || Map.get(addr, "address_line_2"),
            Map.get(addr, :city) || Map.get(addr, "city"),
            Map.get(addr, :state) || Map.get(addr, "state"),
            Map.get(addr, :pincode) || Map.get(addr, "pincode")
          ]
          |> Enum.reject(fn v -> v in [nil, ""] end)
          |> Enum.map(&to_string/1)

        if parts == [], do: nil, else: Enum.join(parts, ", ")
    end
  end

  residence_address_text =
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        format_address.(Map.get(entity, :current_address))

      _ ->
        nil
    end

  # Prefill Address on residence VD when blank
  residence_verification_data =
    if residence_address_text not in [nil, ""] and
         Map.get(residence_verification_data, :address_pincode) in [nil, ""] do
      Map.put(residence_verification_data, :address_pincode, residence_address_text)
    else
      residence_verification_data
    end

  family_info_list =
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        raw = Map.get(entity, :sole_proprietorship_family_info) || []
        cond do
          match?(%Ecto.Association.NotLoaded{}, raw) -> []
          is_list(raw) -> raw
          is_map(raw) -> [raw]
          true -> []
        end

      _ ->
        []
    end

  family_info = List.first(family_info_list)

  declared_ownership =
    Map.get(app_udfd_res, "Residence Ownership Type") ||
      (if is_map(family_info),
         do: Map.get(family_info, :accomodation_type) || Map.get(family_info, "accomodation_type"),
         else: nil)

  total_earning =
    Map.get(app_udfd_res, "Total Earning Members") ||
      (if is_map(family_info),
         do: Map.get(family_info, :no_earning_members) || Map.get(family_info, "no_earning_members"),
         else: nil)

  family_members =
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        raw = Map.get(entity, :sole_proprietorship_dependent_info) || []
        cond do
          match?(%Ecto.Association.NotLoaded{}, raw) -> []
          is_list(raw) -> raw
          true -> []
        end

      _ ->
        []
    end

  family_summary =
    family_members
    |> Enum.map(fn m ->
      name = Map.get(m, :name) || "—"
      rel = Map.get(m, :relationship_with_borrower) || "—"
      age = Map.get(m, :age_in_years) || "—"
      "#{name} (#{rel}, age #{age})"
    end)
    |> case do
      [] -> "—"
      rows -> Enum.join(rows, "; ")
    end

  household_context_rows =
    [
      ["Applicant Profile", display_ctx.(Map.get(app_udfd_res, "Customer Profile"))],
      ["Declared Residence Ownership Type", display_ctx.(declared_ownership)],
      [
        "Number of Dependants — Applicant",
        display_ctx.(Map.get(app_udfd_res, "Number of Dependants — Applicant"))
      ],
      ["Total Earning Members", display_ctx.(total_earning)],
      ["Additional Family Income", display_ctx.(Map.get(app_udfd_res, "Additional Family Income"))],
      ["Family-member summary", family_summary],
      [
        "Branch-to-Residence Distance",
        display_ctx.(Map.get(app_udfd_res, "Branch-to-Residence Distance"))
      ],
      ["Residence Area Status", display_ctx.(Map.get(app_udfd_res, "Residence Area Status"))]
    ] ++
      if has_co_applicant do
        [
          [
            "Number of Dependants — Co-applicant",
            display_ctx.(Map.get(app_udfd_res, "Number of Dependants — Co-applicant"))
          ],
          [
            "Co-applicant Profile",
            display_ctx.(
              Map.get(app_udfd_res, "Co-applicant Profile") ||
                Map.get(app_udfd_res, "Customer Profile — Co-applicant")
            )
          ]
        ]
      else
        []
      end

  declared_household_context =
    section_card.("Declared Household Context", household_context_rows)

  residence_staff_name =
    Map.get(user, :name) || Map.get(user, "name") ||
      Map.get(user, :email) || Map.get(user, "email") || ""

  residence_verification_data =
    (
      udfd = Map.get(residence_verification_data, :udfd) || %{}

      udfd =
        Enum.reduce(residence_proximity_keys, udfd, fn key, acc ->
          Map.put_new(acc, key, false)
        end)

      udfd =
        if residence_staff_name not in [nil, ""] do
          Map.put(udfd, "Visiting Ardent Staff Name", to_string(residence_staff_name))
        else
          udfd
        end

      Map.put(residence_verification_data, :udfd, udfd)
    )

  res_saved_udfd = Map.get(residence_verification_data, :udfd) || %{}
  show_rent_amount = Map.get(res_saved_udfd, "Residence Ownership Verified As") == "Rented House"
  show_rent_agreement_doc = show_rent_amount

  residence_udf_schema =
    build_residence_verification_udf_schema.(
      has_co_applicant: has_co_applicant,
      show_rent_amount: show_rent_amount
    )

  residence_visit_readonly =
    section_card.("Visit Details", [
      ["Visiting Ardent Staff Name", display_ctx.(residence_staff_name)]
    ] ++
      if residence_address_text not in [nil, ""] do
        [["Address (from application)", display_ctx.(residence_address_text)]]
      else
        []
      end)

  residence_form = [
    "live_component",
    %{
      id: "residence_verification_form_#{entity.id}",
      module: DashWeb.Components.Actions.CompoundFormComponent,
      application: application,
      current_user: user,
      container_class: "bg-white shadow sm:rounded-lg p-4 mt-2",
      save_button_container_class: "mt-4 flex justify-end border-t border-gray-100 pt-3",
      save_button_text: "Save Residence Verification",
      button_text: "Save Residence Verification",
      title: "Save Residence Verification",
      form_data: %{
        forms: [
          VerificationDetails.create_form_action(residence_verification_data,
            layout: residence_verification_core_layout,
            udf_schema: residence_udf_schema
          )
        ]
      }
    }
  ]

  residence_doc_types =
    if show_rent_agreement_doc do
      residence_verification_document_types
    else
      Enum.reject(residence_verification_document_types, &(&1 == "Rent Agreement"))
    end

  residence_doc_forms =
    build_entity_kyc_document_forms.(
      entity,
      residence_doc_types,
      residence_verification_document_labels
    )

  residence_docs_form = [
    "live_component",
    %{
      id: "residence_verification_docs_#{entity.id}",
      module: DashWeb.Components.Actions.CompoundFormComponent,
      application: application,
      current_user: user,
      container_class: "bg-white shadow sm:rounded-lg p-4 mt-2",
      save_button_container_class: "mt-3 flex justify-end",
      save_button_text: "Save Residence Documents",
      button_text: "Save Residence Documents",
      form_data: %{
        forms: residence_doc_forms
      }
    }
  ]

  residence_tab_content =
    [
      "rows",
      (
        [
          declared_household_context,
          residence_visit_readonly,
          residence_form,
          residence_docs_form
        ]
        |> Enum.reject(&is_nil/1)
        |> Enum.map(fn block -> [["column", nil, block]] end)
      )
    ]

  residence_tab = [
    "residence_verification_#{entity.id}",
    "Residence",
    residence_tab_content
  ]

  business_doc_forms =
    build_entity_kyc_document_forms.(
      entity,
      business_verification_document_types,
      business_verification_document_labels
    )

  supporting_docs_form = [
    "live_component",
    %{
      id: "business_verification_docs_#{entity.id}",
      module: DashWeb.Components.Actions.CompoundFormComponent,
      application: application,
      current_user: user,
      container_class: "bg-white shadow sm:rounded-lg p-4 mt-2",
      save_button_container_class: "mt-3 flex justify-end",
      save_button_text: "Save Supporting Documents",
      button_text: "Save Supporting Documents",
      form_data: %{
        forms: business_doc_forms
      }
    }
  ]

  supplier_section = build_trade_refs_section.(entity, user, application, :supplier)
  buyer_section = build_trade_refs_section.(entity, user, application, :buyer)

  business_tab_content =
    [
      "rows",
      (
        ([declared_context] ++ observation_block ++
           [
             section_card.("Supporting Documents", []),
             supporting_docs_form,
             section_card.("Supplier / Seller References", []),
             supplier_section,
             section_card.("Buyer References", []),
             buyer_section
           ])
        |> Enum.reject(&is_nil/1)
        |> Enum.map(fn block -> [["column", nil, block]] end)
      )
    ]

  business_tab = [
    "business_verification_#{entity.id}",
    "Business",
    business_tab_content
  ]

  case entity do
    %Dash.SoleProprietorships.SoleProprietorship{} ->
      if is_primary_applicant do
        [residence_tab, business_tab]
      else
        [residence_tab]
      end

    _ ->
      [business_tab]
  end
end

# Application-level PD tab (irrespective of entity / Residence-Business gating).
# Inline UDFs — Band D in UBL_udc.exs is owned separately; see PD_TAB_UDC_HANDOVER.md.
# PD UDF segregation: Common header | Business PD | Residence PD
# FormComponents expand bare ["udfd", label, "udf"] + udf: defs.
# Do NOT use ["udfd", label, ["map", ...]] here — DynamicForm tries to render
# the whole udfd map as an HTML input attribute and crashes.
pd_udf_section_layout = fn title ->
  [["udfd", title, "udf"]]
end

# --- A. Common PD Header (application.udfd) ---
pd_header_udf_defs = [
  %{"name" => "PD Date", "type" => "date"},
  %{
    "name" => "Case Type",
    "type" => "options",
    "prompt" => "Select case type",
    "options" => ["Fresh", "Top-up", "Balance Transfer (BL)"]
  },
  %{
    "name" => "Previous Ardent Loanee",
    "type" => "options",
    "prompt" => "Select",
    "options" => ["Yes", "No"]
  }
]

# --- C. Residence PD application-level fields (application.udfd) ---
pd_residence_application_udf_defs = [
  %{
    "name" => "Applicant's Education Level",
    "type" => "options",
    "prompt" => "Select education level",
    "options" => [
      "Can write name & sign",
      "Illiterate",
      "7th pass",
      "10th pass",
      "12th pass",
      "Graduate",
      "Post-graduate",
      "Doctorate"
    ]
  },
  %{
    "name" => "Customer Profile",
    "type" => "options",
    "prompt" => "Select customer profile",
    "options" => [
      "Unmarried, not with parents",
      "Unmarried, with parents",
      "Married, with family",
      "Married, with joint family"
    ]
  },
  %{
    "name" => "Number of Dependants — Applicant",
    "type" => "number",
    "prompt" => "Whole number; minimum 0"
  },
  %{
    "name" => "Number of Dependants — Co-applicant",
    "type" => "number",
    "prompt" => "Whole number; minimum 0"
  },
  %{"name" => "Residence Ownership Document Name", "type" => "text"},
  %{
    "name" => "Branch-to-Residence Distance",
    "type" => "number",
    "prompt" => "Distance value"
  },
  %{
    "name" => "Residence Area Status",
    "type" => "options",
    "prompt" => "Select status",
    "options" => ["Positive", "Negative"]
  },
  %{
    "name" => "Additional Family Income",
    "type" => "number",
    "prompt" => "Amount in INR"
  }
]

# Co/PF only — SP uses family_info cores for these
pd_residence_ownership_udf = %{
  "name" => "Residence Ownership Type",
  "type" => "options",
  "prompt" => "Select residence ownership",
  "options" => ["Own House", "Rented House"]
}

pd_total_earning_members_udf = %{
  "name" => "Total Earning Members",
  "type" => "number",
  "prompt" => "Whole number; minimum 0"
}

# --- D. PD Approval fields (application.udfd) ---
# Separate storage keys per PD tab so Business and Residence approvals do not share values.
# Visible labels stay "BCM / CM …" / "CM / Chief Manager …" on each tab.
pd_approval_visible_defs_for = fn prefix ->
  [
    %{
      "name" => "#{prefix} BCM / CM Name",
      "label" => "BCM / CM Name",
      "type" => "text"
    },
    %{
      "name" => "#{prefix} BCM / CM Verification[I have verified]",
      "label" => "BCM / CM verification confirmed",
      "type" => "boolean"
    },
    %{
      "name" => "#{prefix} CM / Chief Manager Name",
      "label" => "CM / Chief Manager Name",
      "type" => "text"
    },
    %{
      "name" => "#{prefix} CM / Chief Manager Verification[I have verified]",
      "label" => "CM / Chief Manager verification confirmed",
      "type" => "boolean"
    }
  ]
end

pd_approval_stamp_defs_for = fn prefix ->
  [
    %{"name" => "#{prefix} BCM / CM Verified By", "type" => "text"},
    %{"name" => "#{prefix} BCM / CM Verified At", "type" => "text"},
    %{"name" => "#{prefix} CM / Chief Manager Verified By", "type" => "text"},
    %{"name" => "#{prefix} CM / Chief Manager Verified At", "type" => "text"}
  ]
end

pd_business_approval_visible_udf_defs = pd_approval_visible_defs_for.("Business PD")
pd_residence_approval_visible_udf_defs = pd_approval_visible_defs_for.("Residence PD")

pd_approval_udf_defs =
  pd_business_approval_visible_udf_defs ++
    pd_approval_stamp_defs_for.("Business PD") ++
    pd_residence_approval_visible_udf_defs ++
    pd_approval_stamp_defs_for.("Residence PD") ++
    # Legacy shared keys (pre-split) — keep in vocabulary so old saves are not wiped.
    [
      %{"name" => "BCM / CM Name", "type" => "text"},
      %{"name" => "BCM / CM Verification[I have verified]", "type" => "boolean"},
      %{"name" => "CM / Chief Manager Name", "type" => "text"},
      %{"name" => "CM / Chief Manager Verification[I have verified]", "type" => "boolean"},
      %{"name" => "BCM / CM Verified By", "type" => "text"},
      %{"name" => "BCM / CM Verified At", "type" => "text"},
      %{"name" => "CM / Chief Manager Verified By", "type" => "text"},
      %{"name" => "CM / Chief Manager Verified At", "type" => "text"}
    ]

# Full application UDF vocabulary (Band D / wipe-safe when passed to every app form)
pd_application_udf_defs =
  pd_header_udf_defs ++
    pd_residence_application_udf_defs ++
    [pd_residence_ownership_udf, pd_total_earning_members_udf] ++
    pd_approval_udf_defs

pd_loan_requirement_layout =
  DashWeb.LoanRequirementLive.Utils.default_layout()
  |> Enum.filter(fn
    ["applied_loan_amount" | _] -> true
    ["udfd" | _] -> true
    _ -> false
  end)
  |> Enum.map(fn
    ["applied_loan_amount", _, t] -> ["applied_loan_amount", "Total Loan Requirement", t]
    x -> x
  end)

pd_loan_end_use_options = [
  "Working Capital",
  "CI – New/Old Machine Purchase",
  "Debt Consolidation",
  "CI – Renovation",
  "CI & Working Capital",
  "New Dealership",
  "CI – Construction",
  "CI and Debt Consolidation"
]

pd_loan_requirement_udf_defs = [
  %{
    "name" => "Loan End Use",
    "type" => "options",
    "prompt" => "Select loan end use",
    "options" => pd_loan_end_use_options
  },
  %{
    "name" => "Loan End Use — Others",
    "type" => "text",
    "prompt" => "Free-text specification"
  }
]

parse_pd_date = fn
  %Date{} = d -> {:ok, d}
  %NaiveDateTime{} = ndt -> {:ok, NaiveDateTime.to_date(ndt)}
  %DateTime{} = dt -> {:ok, DateTime.to_date(dt)}
  date_str when is_binary(date_str) ->
    trimmed = String.trim(date_str)

    cond do
      trimmed == "" -> :empty
      true ->
        case Date.from_iso8601(trimmed) do
          {:ok, _} = ok -> ok
          :error ->
            case Regex.run(~r/^(\d{4})-(\d{2})-(\d{2})/, trimmed) do
              [_, y, m, d] ->
                Date.new(String.to_integer(y), String.to_integer(m), String.to_integer(d))

              _ ->
                :error
            end
        end
    end

  nil -> :empty
  _ -> :error
end

parse_pd_non_negative_int = fn
  nil -> :empty
  "" -> :empty
  n when is_integer(n) -> {:ok, n}
  n when is_float(n) ->
    if n == Float.floor(n), do: {:ok, trunc(n)}, else: :not_whole
  s when is_binary(s) ->
    trimmed = String.trim(s)

    cond do
      trimmed == "" ->
        :empty

      true ->
        case Integer.parse(trimmed) do
          {n, ""} -> {:ok, n}
          {_, _} -> :not_whole
          :error ->
            case Float.parse(trimmed) do
              {f, ""} ->
                if f == Float.floor(f), do: {:ok, trunc(f)}, else: :not_whole

              _ ->
                :error
            end
        end
    end

  _ ->
    :error
end

pd_header_udv = fn changeset ->
  udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

  case parse_pd_date.(Map.get(udfd, "PD Date")) do
    {:ok, d} ->
      if Date.compare(d, Date.utc_today()) == :gt do
        Ecto.Changeset.add_error(changeset, :udfd, "PD Date should not be a future date")
      else
        changeset
      end

    :empty ->
      changeset

    :error ->
      Ecto.Changeset.add_error(changeset, :udfd, "PD Date must be a valid date")
  end
end

pd_residence_application_udv = fn changeset ->
  udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

  changeset =
    Enum.reduce(
      [
        "Number of Dependants — Applicant",
        "Number of Dependants — Co-applicant",
        "Total Earning Members"
      ],
      changeset,
      fn field_name, acc ->
        case parse_pd_non_negative_int.(Map.get(udfd, field_name)) do
          :empty ->
            acc

          {:ok, n} when n >= 0 ->
            acc

          {:ok, _} ->
            Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be greater than or equal to 0")

          :not_whole ->
            Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a whole number")

          :error ->
            Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a whole number")
        end
      end
    )

  Enum.reduce(
    ["Branch-to-Residence Distance", "Additional Family Income"],
    changeset,
    fn field_name, acc ->
      case Map.get(udfd, field_name) do
        v when v in [nil, ""] ->
          acc

        n when is_number(n) and n >= 0 ->
          acc

        s when is_binary(s) ->
          case Float.parse(String.trim(s)) do
            {f, ""} when f >= 0 -> acc
            _ -> Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a number >= 0")
          end

        _ ->
          Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a number >= 0")
      end
    end
  )
end

# Back-compat alias used nowhere after rebuild; keep UDV entry points clear
pd_application_udv = pd_header_udv

pd_loan_requirement_udv = fn changeset ->
  amount = Ecto.Changeset.get_field(changeset, :applied_loan_amount)

  numeric =
    case amount do
      %Money{amount: a} when is_integer(a) -> a
      %{amount: a} when is_integer(a) -> a
      %{"amount" => a} when is_integer(a) -> a
      n when is_number(n) -> n
      _ -> nil
    end

  cond do
    is_nil(numeric) ->
      changeset

    numeric < 0 ->
      Ecto.Changeset.add_error(
        changeset,
        :applied_loan_amount,
        "Total Loan Requirement must be greater than or equal to 0"
      )

    true ->
      changeset
  end
end

# --- B. Business PD (entity business_info cores + BI UDFs) ---
pd_main_activity_options = [
  "Manufacturing",
  "Trading (Wholesale)",
  "Trading (Retail)",
  "Job Work",
  "Service"
]

pd_business_ownership_options = ["Own Shop", "Rented Shop"]
pd_residence_ownership_options = ["Own House", "Rented House"]

pd_business_udf_defs = [
  %{
    "name" => "GST Registered",
    "type" => "options",
    "prompt" => "Select",
    "options" => ["Yes", "No"]
  },
  %{"name" => "Main Product", "type" => "text"},
  %{
    "name" => "Principal Manufacturer Reference Check",
    "type" => "options",
    "prompt" => "Applicable when Main Activity = Job Work",
    "options" => ["Yes", "No"]
  },
  %{"name" => "Business Ownership Document Name", "type" => "text"},
  %{"name" => "Business Started By — Relation", "type" => "text"},
  %{
    "name" => "Geographic Spread of Business",
    "type" => "options",
    "prompt" => "Select geographic spread",
    "options" => [
      "In the Locality",
      "Whole City",
      "Whole District",
      "Whole State",
      "Few States",
      "Pan India"
    ]
  },
  %{
    "name" => "Investment in Plant and/or Machinery",
    "type" => "number",
    "prompt" => "Amount in INR"
  },
  %{
    "name" => "PSL Proof Nature",
    "type" => "options",
    "prompt" => "Select PSL proof nature",
    "options" => ["Invoice", "Audited Financials", "CA Certification"]
  },
  %{
    "name" => "Business Facility Type",
    "type" => "options",
    "prompt" => "Select facility type",
    "options" => ["Tin Shed", "RCC Roofed", "Asbestos Roof", "In a Building", "Others"]
  },
  %{
    "name" => "Business / Shop Area",
    "type" => "options",
    "prompt" => "Select shop area",
    "options" => [
      "Slum",
      "Main Road",
      "Developed Market Area",
      "Colony",
      "Marketing Complex",
      "City Outskirts",
      "Others"
    ]
  },
  %{"name" => "Shop Size", "type" => "number", "prompt" => "Size in feet"},
  %{
    "name" => "Business Area Status",
    "type" => "options",
    "prompt" => "Select status",
    "options" => ["Positive", "Negative"]
  },
  %{
    "name" => "Branch-to-Business Distance",
    "type" => "number",
    "prompt" => "Distance value"
  },
  %{"name" => "Stock Observed", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Receivables", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Creditors / Payables", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Average Monthly Sales", "type" => "number", "prompt" => "Amount in INR"},
  %{"name" => "Average Monthly Purchases", "type" => "number", "prompt" => "Amount in INR"},
  %{
    "name" => "Customer Business Margin",
    "type" => "number",
    "prompt" => "Percentage value"
  },
  %{
    "name" => "Turnover (Annual)",
    "type" => "number",
    "prompt" => "Annual amount in INR"
  },
  %{
    "name" => "Net Worth Apart from Business",
    "type" => "number",
    "prompt" => "Amount in INR"
  },
  %{
    "name" => "Business Transaction Type",
    "type" => "options",
    "prompt" => "Select transaction type",
    "options" => ["Cash", "Cheque/Card/Online", "Both"]
  },
  %{
    "name" => "Business Transaction Verified By",
    "type" => "options",
    "prompt" => "Select verification source",
    "options" => [
      "Sales/Purchase Invoice",
      "Register Book",
      "Diary Maintained (Khata)"
    ]
  },
  %{
    "name" => "Supplier Reference Check",
    "type" => "options",
    "prompt" => "Select",
    "options" => ["Yes", "No"]
  },
  %{
    "name" => "Buyer Reference Check",
    "type" => "options",
    "prompt" => "Select",
    "options" => ["Yes", "No"]
  },
  # Assets Created (single-row for now; no has_many assoc — see handover)
  %{
    "name" => "Asset Created",
    "type" => "text",
    "prompt" => "Free-text description of the asset"
  },
  %{
    "name" => "Amount Invested",
    "type" => "number",
    "prompt" => "Amount invested in INR"
  },
  %{
    "name" => "Proof Collected",
    "type" => "options",
    "prompt" => "Select",
    "options" => ["Yes", "No"]
  },
  %{
    "name" => "Branch-to-Collateral Distance",
    "type" => "number",
    "prompt" => "Distance value"
  },
  %{
    "name" => "Collateral Area Status",
    "type" => "options",
    "prompt" => "Select status",
    "options" => ["Positive", "Negative"]
  },
  %{
    "name" => "Collateral Area",
    "type" => "options",
    "prompt" => "Select collateral area",
    "options" => [
      "Slum",
      "Main Road",
      "Developed Market Area",
      "Colony",
      "Marketing Complex",
      "City Outskirts",
      "Others"
    ]
  },
  %{
    "name" => "Collateral Condition",
    "type" => "options",
    "prompt" => "Select collateral condition",
    "options" => ["Tin Shed", "Asbestos Roof", "In a Building", "RCC Roofed", "Others"]
  }
]

# Alias used by older references in this file during transition
pd_business_udf_defs_base = pd_business_udf_defs

pd_business_numeric_udf_names = [
  "Investment in Plant and/or Machinery",
  "Shop Size",
  "Stock Observed",
  "Receivables",
  "Creditors / Payables",
  "Average Monthly Sales",
  "Average Monthly Purchases",
  "Branch-to-Business Distance",
  "Branch-to-Collateral Distance",
  "Turnover (Annual)",
  "Net Worth Apart from Business",
  "Amount Invested"
]

# --- PD family members (sole_proprietorship_dependent_info cores + Monthly Income UDF) ---
# dependent_info exists only on sole proprietorships; family members belong to the individual.
pd_family_member_udf_defs = [
  %{
    "name" => "Monthly Income",
    "type" => "number",
    "prompt" => "Monthly income amount in INR"
  }
]

pd_family_member_layout =
  DashWeb.SoleProprietorship.DependentInfoLive.Utils.default_layout()
  |> Enum.filter(fn [field | _] ->
    field in ["name", "relationship_with_borrower", "age_in_years", "occupation", "udfd"]
  end)
  |> Enum.map(fn
    ["name", _, t] -> ["name", "Family Member Name", t]
    ["relationship_with_borrower", _, t] -> ["relationship_with_borrower", "Relation to Applicant", t]
    ["age_in_years", _, t] -> ["age_in_years", "Age", t]
    ["occupation", _, t] -> ["occupation", "Occupation", t]
    x -> x
  end)

pd_family_member_udv = fn changeset ->
  udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

  changeset =
    case Ecto.Changeset.get_field(changeset, :age_in_years) do
      nil -> changeset
      age when is_integer(age) and age >= 0 -> changeset
      _ -> Ecto.Changeset.add_error(changeset, :age_in_years, "Age must be a whole number >= 0")
    end

  case Map.get(udfd, "Monthly Income") do
    v when v in [nil, ""] ->
      changeset

    n when is_number(n) and n >= 0 ->
      changeset

    s when is_binary(s) ->
      case Float.parse(String.trim(s)) do
        {f, ""} when f >= 0 -> changeset
        _ -> Ecto.Changeset.add_error(changeset, :udfd, "Monthly Income must be a number >= 0")
      end

    _ ->
      Ecto.Changeset.add_error(changeset, :udfd, "Monthly Income must be a number >= 0")
  end
end

# Family members hang off the individual applicant, not the business-info entity
resolve_pd_family_entity = fn application ->
  sole_props = Map.get(application, :sole_proprietorships, []) || []

  Enum.find(sole_props, fn sp -> Map.get(sp, :applicant_type, "") == "Applicant" end) ||
    List.first(sole_props)
end

normalize_business_info_list = fn bi ->
  cond do
    is_list(bi) -> bi
    is_map(bi) and map_size(bi) > 0 -> [bi]
    true -> []
  end
end

business_info_filled? = fn entity ->
  field = get_business_info_field.(entity)
  records = normalize_business_info_list.(Map.get(entity, field, []) || [])

  Enum.any?(records, fn rec ->
    id = Map.get(rec, :id) || Map.get(rec, "id")
    name = Map.get(rec, :business_name) || Map.get(rec, "business_name")
    not is_nil(id) or (is_binary(name) and String.trim(name) != "")
  end)
end

resolve_pd_business_entity = fn application ->
  entities = get_all_entities_unfiltered.(application)

  sorted =
    Enum.sort_by(entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

  applicants = Enum.filter(sorted, fn e -> Map.get(e, :applicant_type, "") == "Applicant" end)

  case Enum.find(applicants, fn e -> business_info_filled?.(e) end) do
    nil ->
      case Enum.find(sorted, fn e -> business_info_filled?.(e) end) do
        nil -> List.first(applicants) || List.first(sorted)
        bi -> bi
      end

    bi ->
      bi
  end
end

first_business_info_record = fn entity ->
  field = get_business_info_field.(entity)
  normalize_business_info_list.(Map.get(entity, field, []) || []) |> List.first()
end

pd_business_info_udv = fn changeset ->
  nature = Ecto.Changeset.get_field(changeset, :nature_of_business)
  udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

  changeset =
    if nature == "Job Work" do
      case Map.get(udfd, "Principal Manufacturer Reference Check") do
        v when v in [nil, "", []] ->
          Ecto.Changeset.add_error(
            changeset,
            :udfd,
            "Principal Manufacturer Reference Check is required when Main Activity is Job Work"
          )

        _ ->
          changeset
      end
    else
      changeset
    end

  changeset =
    Enum.reduce(pd_business_numeric_udf_names, changeset, fn field_name, acc ->
      case parse_pd_non_negative_int.(Map.get(udfd, field_name)) do
        :empty ->
          acc

        {:ok, n} when n >= 0 ->
          acc

        {:ok, _} ->
          Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be greater than or equal to 0")

        :not_whole ->
          # amounts may be decimals; Shop Size must be whole
          if field_name == "Shop Size" do
            Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a whole number")
          else
            case Map.get(udfd, field_name) do
              n when is_number(n) and n >= 0 -> acc
              s when is_binary(s) ->
                case Float.parse(String.trim(s)) do
                  {f, ""} when f >= 0 -> acc
                  _ -> Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be greater than or equal to 0")
                end
              _ ->
                Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be greater than or equal to 0")
            end
          end

        :error ->
          Ecto.Changeset.add_error(acc, :udfd, "#{field_name} must be a valid number >= 0")
      end
    end)

  # Customer Business Margin — percentage 0..100
  case Map.get(udfd, "Customer Business Margin") do
    v when v in [nil, ""] ->
      changeset

    n when is_number(n) and n >= 0 and n <= 100 ->
      changeset

    s when is_binary(s) ->
      case Float.parse(String.trim(s)) do
        {f, ""} when f >= 0 and f <= 100 ->
          changeset

        {_f, ""} ->
          Ecto.Changeset.add_error(
            changeset,
            :udfd,
            "Customer Business Margin must be between 0 and 100"
          )

        _ ->
          Ecto.Changeset.add_error(
            changeset,
            :udfd,
            "Customer Business Margin must be a valid percentage"
          )
      end

    n when is_number(n) ->
      Ecto.Changeset.add_error(
        changeset,
        :udfd,
        "Customer Business Margin must be between 0 and 100"
      )

    _ ->
      Ecto.Changeset.add_error(
        changeset,
        :udfd,
        "Customer Business Margin must be a valid percentage"
      )
  end
end

build_pd_business_info_layout = fn entity ->
  core_fields =
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        ["nature_of_business", "office_type", "date_of_incorporation"]

      _ ->
        ["nature_of_business", "office_type"]
    end

  utils_mod =
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        DashWeb.SoleProprietorship.BusinessInfoLive.Utils

      %Dash.Companies.Company{} ->
        DashWeb.Company.BusinessInfoLive.Utils

      %Dash.PartnershipFirms.PartnershipFirm{} ->
        DashWeb.PartnershipFirm.BusinessInfoLive.Utils
    end

  cores =
    utils_mod.default_layout()
    |> Enum.filter(fn [field | _] -> field in core_fields end)
    |> Enum.map(fn
      ["nature_of_business", _, _] ->
        ["nature_of_business", "Main Activity", ["options", pd_main_activity_options]]

      ["office_type", _, _] ->
        ["office_type", "Business Ownership Type", ["options", pd_business_ownership_options]]

      ["date_of_incorporation", _, t] ->
        ["date_of_incorporation", "Business Registration Date", t]

      x ->
        x
    end)

  cores ++ pd_udf_section_layout.("Business PD fields")
end

build_pd_bi_form = fn application, user, product_id, pd_entity, bi_record, bi_layout ->
  case pd_entity do
    %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
      if is_nil(bi_record) or is_nil(Map.get(bi_record, :id) || Map.get(bi_record, "id")) do
        [
          "live_component",
          %{
            id: "pd_bi_new_#{sp.id}",
            module: DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent,
            action: :new,
            application: application,
            current_user: user,
            application_id: application.id,
            product_id: product_id,
            sole_proprietorship_id: sp.id,
            sole_proprietorship_name: sp.name,
            patch: "/fos/applications/#{application.id}",
            user_layout: bi_layout,
            udf: pd_business_udf_defs,
            udv: pd_business_info_udv
          }
        ]
      else
        [
          "live_component",
          %{
            id: "pd_bi_#{Map.get(bi_record, :id) || Map.get(bi_record, "id")}",
            module: DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent,
            action: :edit,
            application: application,
            current_user: user,
            application_id: application.id,
            product_id: product_id,
            sole_proprietorship_id: sp.id,
            sole_proprietorship_name: sp.name,
            business_info: bi_record,
            patch: "/fos/applications/#{application.id}",
            user_layout: bi_layout,
            udf: pd_business_udf_defs,
            udv: pd_business_info_udv
          }
        ]
      end

    %Dash.Companies.Company{} = company ->
      if is_nil(bi_record) or is_nil(Map.get(bi_record, :id) || Map.get(bi_record, "id")) do
        [
          "live_component",
          %{
            id: "pd_bi_new_#{company.id}",
            module: DashWeb.Company.BusinessInfoLive.FormComponent,
            action: :new,
            application: application,
            current_user: user,
            application_id: application.id,
            product_id: product_id,
            company_id: company.id,
            company_name: company.name,
            patch: "/fos/applications/#{application.id}",
            user_layout: bi_layout,
            udf: pd_business_udf_defs,
            udv: pd_business_info_udv
          }
        ]
      else
        [
          "live_component",
          %{
            id: "pd_bi_#{Map.get(bi_record, :id) || Map.get(bi_record, "id")}",
            module: DashWeb.Company.BusinessInfoLive.FormComponent,
            action: :edit,
            application: application,
            current_user: user,
            application_id: application.id,
            product_id: product_id,
            company_id: company.id,
            company_name: company.name,
            business_info: bi_record,
            patch: "/fos/applications/#{application.id}",
            user_layout: bi_layout,
            udf: pd_business_udf_defs,
            udv: pd_business_info_udv
          }
        ]
      end

    %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
      if is_nil(bi_record) or is_nil(Map.get(bi_record, :id) || Map.get(bi_record, "id")) do
        [
          "live_component",
          %{
            id: "pd_bi_new_#{pf.id}",
            module: DashWeb.PartnershipFirm.BusinessInfoLive.FormComponent,
            action: :new,
            application: application,
            current_user: user,
            application_id: application.id,
            product_id: product_id,
            partnership_firm_id: pf.id,
            partnership_firm_name: pf.name,
            patch: "/fos/applications/#{application.id}",
            user_layout: bi_layout,
            udf: pd_business_udf_defs,
            udv: pd_business_info_udv
          }
        ]
      else
        [
          "live_component",
          %{
            id: "pd_bi_#{Map.get(bi_record, :id) || Map.get(bi_record, "id")}",
            module: DashWeb.PartnershipFirm.BusinessInfoLive.FormComponent,
            action: :edit,
            application: application,
            current_user: user,
            application_id: application.id,
            product_id: product_id,
            partnership_firm_id: pf.id,
            partnership_firm_name: pf.name,
            business_info: bi_record,
            patch: "/fos/applications/#{application.id}",
            user_layout: bi_layout,
            udf: pd_business_udf_defs,
            udv: pd_business_info_udv
          }
        ]
      end
  end
end

build_pd_tab = fn application, user ->
  product = Map.get(application, :product)
  product_name =
    cond do
      is_map(product) -> Map.get(product, :name) || Map.get(product, "name") || "—"
      true -> "—"
    end

  branch_name = Map.get(application, :branch_name) || Map.get(application, "branch_name") || "—"

  product_id =
    Map.get(application, :product_id) ||
      (is_map(product) && (Map.get(product, :id) || Map.get(product, "id"))) ||
      nil

  assigned_to_meta =
    Map.get(application, :assigned_to_meta) || Map.get(application, "assigned_to_meta") || %{}

  assigned_to_fe =
    cond do
      is_map(assigned_to_meta) ->
        Map.get(assigned_to_meta, "name") ||
          Map.get(assigned_to_meta, :name) ||
          Map.get(assigned_to_meta, "email") ||
          Map.get(assigned_to_meta, :email) ||
          "—"

      true ->
        "—"
    end

  # --- A. Common PD Header ---
  common_header_context = [
    "list",
    [
      "PD Context",
      [
        ["Product Name", product_name],
        ["Branch Name", branch_name],
        ["Assigned to FE", assigned_to_fe]
      ]
    ]
  ]

  loan_requirement = Map.get(application, :loan_requirement)

  loan_requirement_form =
    if loan_requirement do
      [
        "live_component",
        %{
          id: "pd_loan_requirement_form_#{application.id}",
          module: DashWeb.LoanRequirementLive.FormComponent,
          action: :edit,
          application: application,
          application_id: application.id,
          product_id: product_id,
          current_user: user,
          loan_requirement: loan_requirement,
          patch: "/fos/applications/#{application.id}",
          udf: pd_loan_requirement_udf_defs,
          user_layout: pd_loan_requirement_layout,
          udv: pd_loan_requirement_udv
        }
      ]
    else
      [
        "live_component",
        %{
          id: "pd_loan_requirement_form_#{application.id}_new",
          module: DashWeb.LoanRequirementLive.FormComponent,
          action: :new,
          application: application,
          application_id: application.id,
          product_id: product_id,
          current_user: user,
          patch: "/fos/applications/#{application.id}",
          udf: pd_loan_requirement_udf_defs,
          user_layout: pd_loan_requirement_layout,
          udv: pd_loan_requirement_udv
        }
      ]
    end

  common_header = [
    "multi",
    [common_header_context, loan_requirement_form]
  ]

  # BCM / CM approval — separate application.udfd keys per PD tab (Business vs Residence).
  pd_approval_verified? = fn value ->
    value in [true, "true", "True", "Yes", "yes", 1, "1"]
  end

  pd_approval_user_display =
    Map.get(user, :name) || Map.get(user, "name") ||
      Map.get(user, :email) || Map.get(user, "email") ||
      to_string(Map.get(user, :id) || Map.get(user, "id") || "")

  # One-time in-memory migrate: old shared keys → Residence PD keys (where Warner was entered).
  # Business PD starts blank unless its own keys are set.
  application =
    (
      udfd = Map.get(application, :udfd) || %{}

      copy_if_blank = fn udfd, new_key, old_key ->
        new_val = Map.get(udfd, new_key)
        old_val = Map.get(udfd, old_key)

        if (new_val in [nil, ""]) and old_val not in [nil, ""] do
          Map.put(udfd, new_key, old_val)
        else
          udfd
        end
      end

      udfd =
        udfd
        |> copy_if_blank.("Residence PD BCM / CM Name", "BCM / CM Name")
        |> copy_if_blank.(
          "Residence PD BCM / CM Verification[I have verified]",
          "BCM / CM Verification[I have verified]"
        )
        |> copy_if_blank.("Residence PD CM / Chief Manager Name", "CM / Chief Manager Name")
        |> copy_if_blank.(
          "Residence PD CM / Chief Manager Verification[I have verified]",
          "CM / Chief Manager Verification[I have verified]"
        )
        |> copy_if_blank.("Residence PD BCM / CM Verified By", "BCM / CM Verified By")
        |> copy_if_blank.("Residence PD BCM / CM Verified At", "BCM / CM Verified At")
        |> copy_if_blank.("Residence PD CM / Chief Manager Verified By", "CM / Chief Manager Verified By")
        |> copy_if_blank.("Residence PD CM / Chief Manager Verified At", "CM / Chief Manager Verified At")

      Map.put(application, :udfd, udfd)
    )

  build_pd_approval_udv = fn prefix ->
    fn changeset ->
      udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}
      now = DateTime.utc_now() |> DateTime.to_iso8601()

      bcm_name_key = "#{prefix} BCM / CM Name"
      bcm_check_key = "#{prefix} BCM / CM Verification[I have verified]"
      bcm_by_key = "#{prefix} BCM / CM Verified By"
      bcm_at_key = "#{prefix} BCM / CM Verified At"
      cm_name_key = "#{prefix} CM / Chief Manager Name"
      cm_check_key = "#{prefix} CM / Chief Manager Verification[I have verified]"
      cm_by_key = "#{prefix} CM / Chief Manager Verified By"
      cm_at_key = "#{prefix} CM / Chief Manager Verified At"

      udfd =
        if pd_approval_verified?.(Map.get(udfd, bcm_check_key)) do
          udfd
          |> Map.put(bcm_by_key, pd_approval_user_display)
          |> Map.put(bcm_at_key, now)
          |> then(fn u ->
            case Map.get(u, bcm_name_key) do
              name when name in [nil, ""] -> Map.put(u, bcm_name_key, pd_approval_user_display)
              _ -> u
            end
          end)
        else
          udfd
          |> Map.delete(bcm_by_key)
          |> Map.delete(bcm_at_key)
        end

      udfd =
        if pd_approval_verified?.(Map.get(udfd, cm_check_key)) do
          udfd
          |> Map.put(cm_by_key, pd_approval_user_display)
          |> Map.put(cm_at_key, now)
          |> then(fn u ->
            case Map.get(u, cm_name_key) do
              name when name in [nil, ""] -> Map.put(u, cm_name_key, pd_approval_user_display)
              _ -> u
            end
          end)
        else
          udfd
          |> Map.delete(cm_by_key)
          |> Map.delete(cm_at_key)
        end

      Ecto.Changeset.put_change(changeset, :udfd, udfd)
    end
  end

  build_pd_application_form = fn form_id, prefix, approval_defs ->
    approval_udv = build_pd_approval_udv.(prefix)

    [
      "live_component",
      %{
        id: form_id,
        module: DashWeb.ProductApplicationLive.FormComponent,
        action: :edit,
        application: application,
        current_user: user,
        application_id: application.id,
        product: product,
        product_id: product_id,
        patch: "/fos/applications/#{application.id}",
        udf: pd_header_udf_defs ++ approval_defs,
        user_layout: pd_udf_section_layout.("PD Details and Approval"),
        udv: fn changeset -> approval_udv.(pd_header_udv.(changeset)) end
      }
    ]
  end

  # --- B. Business PD ---
  pd_entity = resolve_pd_business_entity.(application)

  business_pd_content =
    if is_nil(pd_entity) do
      [
        "multi",
        [
          [
            "text",
            "Add an applicant to capture Business PD details."
          ],
          build_pd_application_form.(
            "pd_business_application_#{application.id}",
            "Business PD",
            pd_business_approval_visible_udf_defs
          )
        ]
      ]
    else
      entity_type_display = get_entity_type_display.(pd_entity, application)
      entity_name = Map.get(pd_entity, :name, "Unknown")
      bi_record = first_business_info_record.(pd_entity)
      bi_layout = build_pd_business_info_layout.(pd_entity)
      bi_form = build_pd_bi_form.(application, user, product_id, pd_entity, bi_record, bi_layout)

      entity_target_list = [
        "list",
        [
          "Business PD target",
          [["Editing business info for", "#{entity_type_display} — #{entity_name}"]]
        ]
      ]

      registration_form =
        case pd_entity do
          %Dash.Companies.Company{} = company ->
            [
              "live_component",
              %{
                id: "pd_reg_date_company_#{company.id}",
                module: DashWeb.Company.CompanyLive.FormComponent,
                action: :edit,
                application: application,
                current_user: user,
                udf: [],
                application_id: application.id,
                company: company,
                company_id: company.id,
                product_id: product_id,
                patch: "/fos/applications/#{application.id}",
                user_layout: [
                  ["registration_date", "Business Registration Date", "date"]
                ]
              }
            ]

          %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
            [
              "live_component",
              %{
                id: "pd_reg_date_pf_#{pf.id}",
                module: DashWeb.PartnershipFirm.PartnershipFirmLive.FormComponent,
                action: :edit,
                application: application,
                current_user: user,
                udf: [],
                application_id: application.id,
                partnership_firm: pf,
                partnership_firm_id: pf.id,
                product_id: product_id,
                patch: "/fos/applications/#{application.id}",
                user_layout: [
                  ["registration_date", "Business Registration Date", "date"]
                ]
              }
            ]

          _ ->
            nil
        end

      # Assets Created — table preview of current BI UDF row (true multi-row needs new assoc)
      bi_udfd =
        if is_map(bi_record) do
          Map.get(bi_record, :udfd) || Map.get(bi_record, "udfd") || %{}
        else
          %{}
        end

      assets_preview =
        if Map.get(bi_udfd, "Asset Created") in [nil, ""] and
             Map.get(bi_udfd, "Amount Invested") in [nil, ""] and
             Map.get(bi_udfd, "Proof Collected") in [nil, ""] do
          [
            "text",
            "Assets Created — capture Asset Created / Amount Invested / Proof Collected in the Business form below (single row until a dedicated assets association exists)."
          ]
        else
          [
            "table",
            [
              "Assets Created",
              [
                ["Asset Created", "Amount Invested", "Proof Collected"],
                [
                  ["text", to_string(Map.get(bi_udfd, "Asset Created") || "—")],
                  ["text", to_string(Map.get(bi_udfd, "Amount Invested") || "—")],
                  ["text", to_string(Map.get(bi_udfd, "Proof Collected") || "—")]
                ]
              ]
            ]
          ]
        end

      parts =
        [
          entity_target_list,
          assets_preview,
          bi_form,
          registration_form,
          build_pd_geo_form.(application, user, pd_entity, :business, "pd_business_geo_#{pd_entity.id}"),
          build_pd_application_form.(
            "pd_business_application_#{application.id}",
            "Business PD",
            pd_business_approval_visible_udf_defs
          )
        ]
        |> Enum.reject(&is_nil/1)

      ["multi", parts]
    end

  # --- C. Residence PD ---
  family_entity = resolve_pd_family_entity.(application)

  residence_app_defs =
    case family_entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        pd_residence_application_udf_defs

      _ ->
        pd_residence_application_udf_defs ++
          [pd_residence_ownership_udf, pd_total_earning_members_udf]
    end

  residence_application_form = [
    "live_component",
    %{
      id: "pd_residence_application_form_#{application.id}",
      module: DashWeb.ProductApplicationLive.FormComponent,
      action: :edit,
      application: application,
      current_user: user,
      application_id: application.id,
      product: product,
      product_id: product_id,
      patch: "/fos/applications/#{application.id}",
      udf: residence_app_defs,
      user_layout: pd_udf_section_layout.("Residence / Household"),
      udv: pd_residence_application_udv
    }
  ]

  sp_family_form =
    case family_entity do
      %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
        family_layout = [
          [
            "sole_proprietorship_family_info",
            "Residence / Household",
            [
              "assoc",
              [
                [
                  "accomodation_type",
                  "Residence Ownership Type",
                  ["options", pd_residence_ownership_options]
                ],
                [
                  "no_earning_members",
                  "Total Earning Members",
                  "integer"
                ]
              ]
            ]
          ]
        ]

        [
          "live_component",
          %{
            id: "pd_residence_sp_#{sp.id}",
            module: DashWeb.SoleProprietorship.SoleProprietorshipLive.FormComponent,
            action: :edit,
            application: application,
            current_user: user,
            udf: [],
            application_id: application.id,
            sole_proprietorship: sp,
            sole_proprietorship_id: sp.id,
            product_id: product_id,
            patch: "/fos/applications/#{application.id}",
            user_layout: family_layout
          }
        ]

      _ ->
        nil
    end

  family_section =
    if is_nil(family_entity) do
      [
        [
          "text",
          "Add an individual/sole proprietor applicant to capture family member details."
        ]
      ]
    else
      family_members =
        Map.get(family_entity, :sole_proprietorship_dependent_info, []) || []

      existing_table =
        if length(family_members) > 0 do
          headers = ["Family Member Name", "Relation to Applicant", "Age", "Occupation", "Monthly Income"]

          rows =
            Enum.map(family_members, fn member ->
              member_udfd = Map.get(member, :udfd) || %{}

              [
                ["text", Map.get(member, :name) || "—"],
                ["text", to_string(Map.get(member, :relationship_with_borrower) || "—")],
                ["text", to_string(Map.get(member, :age_in_years) || "—")],
                ["text", Map.get(member, :occupation) || "—"],
                ["text", to_string(Map.get(member_udfd, "Monthly Income") || "—")]
              ]
            end)

          ["table", ["Family Members", [headers | rows]]]
        else
          [
            "text",
            "No family members added for #{Map.get(family_entity, :name, "this applicant")} yet."
          ]
        end

      edit_forms =
        family_members
        |> Enum.filter(fn member -> not is_nil(Map.get(member, :id)) end)
        |> Enum.map(fn member ->
          [
            "live_component",
            %{
              id: "pd_family_member_#{member.id}",
              module: DashWeb.SoleProprietorship.DependentInfoLive.FormComponent,
              action: :edit,
              application: application,
              current_user: user,
              application_id: application.id,
              product_id: product_id,
              sole_proprietorship_id: family_entity.id,
              sole_proprietorship_name: Map.get(family_entity, :name),
              dependent_info: member,
              patch: "/fos/applications/#{application.id}",
              user_layout: pd_family_member_layout,
              udf: pd_family_member_udf_defs,
              udv: pd_family_member_udv
            }
          ]
        end)

      new_form = [
        "live_component",
        %{
          id: "pd_family_member_new_#{family_entity.id}",
          module: DashWeb.SoleProprietorship.DependentInfoLive.FormComponent,
          action: :new,
          application: application,
          current_user: user,
          application_id: application.id,
          product_id: product_id,
          sole_proprietorship_id: family_entity.id,
          sole_proprietorship_name: Map.get(family_entity, :name),
          patch: "/fos/applications/#{application.id}",
          user_layout: pd_family_member_layout,
          udf: pd_family_member_udf_defs,
          udv: pd_family_member_udv
        }
      ]

      [existing_table] ++ edit_forms ++ [new_form]
    end

  residence_pd_content = [
    "multi",
    (
      residence_parts =
        [residence_application_form, sp_family_form] ++
          family_section ++
          [
            if family_entity do
              build_pd_geo_form.(
                application,
                user,
                family_entity,
                :residence,
                "pd_residence_geo_#{family_entity.id}"
              )
            else
              nil
            end,
            build_pd_application_form.(
              "pd_residence_application_#{application.id}",
              "Residence PD",
              pd_residence_approval_visible_udf_defs
            )
          ]

      residence_parts
      |> Enum.reject(&is_nil/1)
    )
  ]

  pd_sections = [
    "tabs",
    [
      ["business_pd", "Business PD", business_pd_content],
      ["residence_pd", "Residence PD", residence_pd_content]
    ]
  ]

  # Do NOT wrap tabs inside multi — multi treats unknown children as HTML lists
  # and crashes on [class: ...] keyword tuples. Use rows/column stack instead.
  [
    "pd",
    "PD",
    [
      "rows",
      [
        [["column", nil, common_header]],
        [["column", nil, pd_sections]]
      ]
    ]
  ]
end


# Unified verification details action - Summary + PD + Entity tabs
verification_details_action = fn application, user ->
  all_entities = get_all_entities.(application)
  pd_tab = build_pd_tab.(application, user)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    # Summary tab — one card per entity (name + type as header, not repeated per row).
    # Columns: PD/Verification type, Geo Location, Reviewer/Manager (existing sources only —
    # do not recreate BCM/CM approval fields merely to populate this view).
    summary_headers = [
      "PD Type / Verification Type",
      "Geo Location",
      "CM / BCM / Chief Manager Name"
    ]

    blank_meta? = fn v ->
      v in [nil, "", "—", "Unknown"] or (is_binary(v) and String.trim(v) == "")
    end

    meta_name = fn meta ->
      cond do
        not is_map(meta) ->
          nil

        true ->
          Map.get(meta, "name") || Map.get(meta, :name) ||
            Map.get(meta, "email") || Map.get(meta, :email)
      end
    end

    assigned_fe_name =
      application
      |> then(fn app -> Map.get(app, :assigned_to_meta) || Map.get(app, "assigned_to_meta") || %{} end)
      |> meta_name.()

    parse_lat_lng_string = fn trimmed ->
      cond do
        trimmed in [nil, ""] ->
          nil

        Regex.match?(~r/^-?\d+(\.\d+)?\s*,\s*-?\d+(\.\d+)?$/, trimmed) ->
          [lat, lng] = String.split(trimmed, ~r/\s*,\s*/, parts: 2)
          {lat, lng}

        true ->
          case Regex.run(~r/(-?\d+\.?\d*)\s*,\s*(-?\d+\.?\d*)/, trimmed) do
            [_, lat, lng] -> {lat, lng}
            _ -> nil
          end
      end
    end

    extract_lat_lng = fn raw ->
      cond do
        is_nil(raw) or raw == "" or raw == %{} ->
          nil

        is_map(raw) ->
          lat =
            Map.get(raw, "lat") || Map.get(raw, :lat) ||
              Map.get(raw, "latitude") || Map.get(raw, :latitude)

          lng =
            Map.get(raw, "lng") || Map.get(raw, :lng) ||
              Map.get(raw, "longitude") || Map.get(raw, :longitude) ||
              Map.get(raw, "lon") || Map.get(raw, :lon)

          coords = Map.get(raw, "coordinates") || Map.get(raw, :coordinates)
          nested = Map.get(raw, "value") || Map.get(raw, :value)

          cond do
            not blank_meta?.(lat) and not blank_meta?.(lng) ->
              {to_string(lat), to_string(lng)}

            is_list(coords) and length(coords) >= 2 ->
              {to_string(Enum.at(coords, 0)), to_string(Enum.at(coords, 1))}

            is_binary(nested) ->
              parse_lat_lng_string.(String.trim(nested))

            true ->
              nil
          end

        is_binary(raw) ->
          parse_lat_lng_string.(String.trim(raw))

        true ->
          nil
      end
    end

    # FOS table cells support text reliably; show coordinates (and URL as plain text when present).
    format_geo_cell = fn raw ->
      case extract_lat_lng.(raw) do
        {lat, lng} ->
          ["text", "#{lat}, #{lng}"]

        nil ->
          cond do
            blank_meta?.(raw) ->
              ["text", "—"]

            is_binary(raw) and String.starts_with?(String.trim(raw), "http") ->
              ["text", "View Location: #{String.trim(raw)}"]

            true ->
              ["text", to_string(raw)]
          end
      end
    end

    # PD Approval names — separate Business PD vs Residence PD keys on application.udfd.
    app_udfd_summary = Map.get(application, :udfd) || %{}

    manager_names_for = fn prefix ->
      bcm =
        Map.get(app_udfd_summary, "#{prefix} BCM / CM Name") ||
          Map.get(app_udfd_summary, "#{prefix} BCM / CM Verified By")

      chief =
        Map.get(app_udfd_summary, "#{prefix} CM / Chief Manager Name") ||
          Map.get(app_udfd_summary, "#{prefix} CM / Chief Manager Verified By")

      # Legacy shared keys only fall back for Residence (pre-split values like Warner).
      {bcm, chief} =
        if prefix == "Residence PD" do
          {
            bcm || Map.get(app_udfd_summary, "BCM / CM Name") ||
              Map.get(app_udfd_summary, "BCM / CM Verified By"),
            chief || Map.get(app_udfd_summary, "CM / Chief Manager Name") ||
              Map.get(app_udfd_summary, "CM / Chief Manager Verified By")
          }
        else
          {bcm, chief}
        end

      {bcm, chief}
    end

    format_manager_cell = fn prefix ->
      {bcm_name, chief_manager_name} = manager_names_for.(prefix)

      parts =
        []
        |> then(fn acc ->
          if blank_meta?.(bcm_name), do: acc, else: acc ++ ["BCM — #{bcm_name}"]
        end)
        |> then(fn acc ->
          if blank_meta?.(chief_manager_name),
            do: acc,
            else: acc ++ ["Chief Manager — #{chief_manager_name}"]
        end)

      case parts do
        [] ->
          if blank_meta?.(assigned_fe_name) do
            ["text", "—"]
          else
            ["text", "FE — #{assigned_fe_name}"]
          end

        _ ->
          ["text", Enum.join(parts, "; ")]
      end
    end

    vd_geo = fn vd ->
      udfd = (vd && (Map.get(vd, :udfd) || %{})) || %{}
      Map.get(udfd, "Geo Location") || Map.get(udfd, :geo_location)
    end

    find_residence_vd = fn entity ->
      verification_details_field = get_verification_details_field.(entity)
      verification_details = Map.get(entity, verification_details_field, []) || []

      Enum.find(verification_details, fn vd ->
        type = Map.get(vd, :type_of_verification)
        place = Map.get(vd, :place_of_verification)
        type in ["Residence", :Residence] or place in ["Residence", :Residence]
      end)
    end

    find_business_vd = fn entity ->
      verification_details_field = get_verification_details_field.(entity)
      verification_details = Map.get(entity, verification_details_field, []) || []

      Enum.find(verification_details, fn vd ->
        is_business_observation_vd?.(entity, vd)
      end)
    end

    summary_row = fn type_label, geo_raw, approval_prefix ->
      [
        ["text", type_label],
        format_geo_cell.(geo_raw),
        format_manager_cell.(approval_prefix)
      ]
    end

    applicant_summary_cards =
      Enum.map(sorted_entities, fn entity ->
        entity_name = Map.get(entity, :name, "Unknown")
        entity_type_display =
          get_entity_type_display.(entity, application)
          |> to_string()
          |> String.replace("/", " / ")

        is_primary_applicant = Map.get(entity, :applicant_type, "") == "Applicant"
        residence_vd = find_residence_vd.(entity)
        business_vd = find_business_vd.(entity)

        # Application-level PD rows sit on the primary applicant card only.
        # Manager column uses tab-specific BCM / Chief Manager keys.
        rows =
          case entity do
            %Dash.SoleProprietorships.SoleProprietorship{} ->
              residence_rows =
                if is_primary_applicant do
                  [
                    summary_row.("Residence PD", vd_geo.(residence_vd), "Residence PD"),
                    summary_row.("Residence Verification", vd_geo.(residence_vd), "Residence PD")
                  ]
                else
                  [
                    summary_row.("Residence Verification", vd_geo.(residence_vd), "Residence PD")
                  ]
                end

              business_rows =
                if is_primary_applicant do
                  [
                    summary_row.("Business PD", vd_geo.(business_vd), "Business PD"),
                    summary_row.("Business Verification", vd_geo.(business_vd), "Business PD")
                  ]
                else
                  []
                end

              residence_rows ++ business_rows

            _ ->
              if is_primary_applicant do
                [
                  summary_row.("Business PD", vd_geo.(business_vd), "Business PD"),
                  summary_row.("Business Verification", vd_geo.(business_vd), "Business PD")
                ]
              else
                [
                  summary_row.("Business Verification", vd_geo.(business_vd), "Business PD")
                ]
              end
          end

        card_title = "#{entity_name} — #{entity_type_display}"
        ["table", [card_title, [summary_headers | rows]]]
      end)

    summary_content =
      [
        "rows",
        Enum.map(applicant_summary_cards, fn card ->
          [["column", nil, card]]
        end)
      ]

    summary_tab = ["summary", "Summary", summary_content]

    all_tabs = [summary_tab, pd_tab]

    [
      ["verification_details", "Field Verification",
        ["tabs", all_tabs]
      ]
    ]
  else
    # PD still available with no applicants (irrespective of entity presence)
    [
      ["verification_details", "Field Verification",
        ["tabs", [pd_tab]]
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
        # Find or create Aadhaar
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Aadhar" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Aadhar"},
          layout: kyc_kyb_info_layout.("Aadhaar", "Aadhaar Number")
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
        # Ownership Proof (moved from KYB)
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Ownership Proof" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "Ownership Proof"},
          layout: kyc_kyb_info_layout.("(Ebill, Water bill, Gas bill, Telephone bill, etc.)", "Ownership Proof")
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
      # Company KYC: PAN, GST, Consent Letter
      # Business documents such as GST are collected in the KYB tab.
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "PAN" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "PAN"},
          layout: kyc_kyb_info_layout.("Company PAN", "Company PAN Number")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Consent Letter" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "Consent Letter"},
          layout: [["attachments", "Consent Letter", "files"]]
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Ownership Proof" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "Ownership Proof"},
          layout: kyc_kyb_info_layout.("(Ebill, Water bill, Gas bill, Telephone bill, etc.)", "Ownership Proof")
        )
      ]

    %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
      # Partnership Firm KYC: PAN, Consent Letter
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "PAN" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "PAN"},
          layout: kyc_kyb_info_layout.("Firm PAN", "Firm PAN Number")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Consent Letter" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "Consent Letter"},
          layout: [["attachments", "Consent Letter", "files"]]
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "Ownership Proof" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "Ownership Proof"},
          layout: kyc_kyb_info_layout.("(Ebill, Water bill, Gas bill, Telephone bill, etc.)", "Ownership Proof")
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
  gst_uploaded = check_gst_present.(primary_entity)
  cpv_uploaded = check_cpv_present.(primary_entity)

  # Generate status indicators
  udyam_status = check_list_action.(udyam_uploaded, "Udyam Uploaded")
  gst_status = check_list_action.(gst_uploaded, "GST Uploaded")
  cpv_status = check_list_action.(cpv_uploaded, "CPV Uploaded")

  # Get existing KYC info using pattern matching
  kyc_info_field = get_kyc_info_field.(primary_entity)
  existing_kyc_info = Map.get(primary_entity, kyc_info_field, [])

  # Create KYB forms using pattern matching (Ownership Proof lives on KYC tabs)
  kyb_forms = case primary_entity do
    %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "GST" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "GST"},
          layout: kyc_kyb_info_layout.("GST", "GSTIN")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "CPV" end) ||
          %Dash.SoleProprietorships.KycInfo{sole_proprietorship_id: sp.id, document_type: "CPV"},
          layout: kyc_kyb_info_layout.("CPV", "CPV")
        )
      ]

    %Dash.Companies.Company{} = company ->
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "GST" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "GST"},
          layout: kyc_kyb_info_layout.("GST", "GSTIN")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "CPV" end) ||
          %Dash.Companies.KycInfo{company_id: company.id, document_type: "CPV"},
          layout: kyc_kyb_info_layout.("CPV", "CPV")
        )
      ]

    %Dash.PartnershipFirms.PartnershipFirm{} = pf ->
      [
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "GST" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "GST"},
          layout: kyc_kyb_info_layout.("GST", "GSTIN")
        ),
        KycInfo.create_form_action(
          Enum.find(existing_kyc_info, fn k -> Map.get(k, :document_type) == "CPV" end) ||
          %Dash.PartnershipFirms.KycInfo{partnership_firm_id: pf.id, document_type: "CPV"},
          layout: kyc_kyb_info_layout.("CPV", "CPV")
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
      gst_status,
      cpv_status,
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

    # Summary tab — one card/table per applicant.
    # DigiLocker (eAadhaar + PAN) writes document_uid, verification_status="Yes",
    # and attachments onto kyc_info; surface those columns so FOS can see pull status.
    # Different document types per entity type:
    # - Sole Proprietorship: Personal KYC docs (PAN, Aadhaar, Voter ID, etc.) + KYB docs
    # - Company/Partnership Firm: PAN, Aadhaar, Consent Letter + KYB docs
    headers = ["Document Type", "Verification Status", "Document"]

    applicant_summary_cards =
      Enum.map(sorted_entities, fn entity ->
        entity_name = Map.get(entity, :name, "Unknown")
        entity_type_display = get_entity_type_display.(entity, application)
        applicant_type = Map.get(entity, :applicant_type, "")
        kyc_info_field = get_kyc_info_field.(entity)
        kyc_docs = Map.get(entity, kyc_info_field, []) || []
        is_primary_applicant = applicant_type == "Applicant"

        kyc_document_types =
          case entity do
            %Dash.SoleProprietorships.SoleProprietorship{} ->
              ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport", "Photo", "Consent Letter", "Ownership Proof"]

            %Dash.Companies.Company{} ->
              # Company KYC includes GST (Co-Applicants have no KYB tab)
              ["PAN", "GST", "Aadhar", "Consent Letter", "Ownership Proof"]

            _ ->
              # Partnership Firm: PAN, Aadhaar, Consent Letter, Ownership Proof
              ["PAN", "Aadhar", "Consent Letter", "Ownership Proof"]
          end

        kyb_document_types =
          if is_primary_applicant do
            ["Udyam", "GST", "CPV"]
          else
            []
          end

        rows =
          Enum.map(kyc_document_types ++ kyb_document_types, fn doc_type ->
            rec =
              Enum.find(kyc_docs, fn kyc_info ->
                Map.get(kyc_info, :document_type) == doc_type
              end)

            display_type = if(doc_type == "Aadhar", do: "Aadhaar", else: doc_type)

            verification_badge =
              cond do
                is_nil(rec) ->
                  ["badge", "neutral", "Not added"]

                to_string(Map.get(rec, :verification_status, "")) == "Yes" ->
                  ["badge", "success", "Verified"]

                true ->
                  ["badge", "warning", "Pending"]
              end

            attachments = (rec && Map.get(rec, :attachments)) || %{}

            fetched? =
              is_map(attachments) and map_size(attachments) > 0

            fetched_badge =
              cond do
                fetched? ->
                  ["badge", "success", "Uploaded"]

                not is_nil(rec) ->
                  ["badge", "warning", "Not uploaded"]

                true ->
                  ["badge", "neutral", "—"]
              end

            [
              ["text", display_type],
              verification_badge,
              fetched_badge
            ]
          end)

        title_bits =
          [entity_name, entity_type_display]
          |> then(fn parts ->
            if applicant_type in [nil, ""], do: parts, else: parts ++ [applicant_type]
          end)
          |> Enum.join(" — ")

        ["table", ["#{title_bits} — KYC/KYB", [headers | rows]]]
      end)

    summary_content =
      [
        "rows",
        Enum.map(applicant_summary_cards, fn card ->
          [["column", nil, card]]
        end)
      ]

    summary_tab = ["summary", "Summary", summary_content]

    # Get primary applicant for KYB
    primary_entity = List.first(sorted_entities)
    is_primary_applicant = Map.get(primary_entity, :applicant_type, "") == "Applicant"

    # Keep KYC and KYB forms separate so each document group has its own tab.
    kyc_tabs = sorted_entities
    |> Enum.map(fn entity ->
      entity_type_display = get_entity_type_display.(entity, application)
      entity_name = Map.get(entity, :name, "Unknown")

      [
        "kyc_tab_#{entity.id}",
        "#{entity_type_display} - #{entity_name}",
        entity_kyc_action.(application, user, entity)
      ]
    end)

    # Generate KYB tab for primary applicant only
    kyb_tabs = if is_primary_applicant and primary_entity do
      entity_type_display = get_entity_type_display.(primary_entity, application)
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
#              KYC/KYB Verification (DAG workflows)                  #
######################################################################

# Resolves-or-creates per-record workflow runs and mounts DagExecutorComponent.
# Prerequisite: upload workflows under FOS product (Product → Workflows).
# Stubs: fos-kyc-verification, fos-gst-extraction,
#        fos-business-pan-verification (Company / Partnership Firm PAN via Signzy),
#        fos-pan-kyc-id-link-status (Sole Proprietorship PAN/Aadhar linkage).
# (Udyam moved to the dedicated phone→udyam tab, stub "udhyam-workflow" —
# keeping a :udyam route here would mint a competing run against the same
# Udyam KycInfo row.)
kyc_verification_action = fn application, user ->
  orchestrator = Dash.Automation.Workflows.Orchestrator
  opts = [orchestrator: orchestrator]

  # Match gst extraction workflow aliases (document_type may be "GST Certificate").
  gst_aliases = ["GST", "GST Certificate"]

  sole_prop_supported = [
    {:kyc, "Driving License", "Driving License"},
    {:kyc, "Voter ID", "Voter ID"},
    {:pan_aadhar_link, "Aadhar PAN Linkage", "PAN / Aadhaar Linkage"},
    {:gst, "GST", "GST"}
  ]

  # Company / firm: Business PAN + GST extraction (GST lives on company KYC).
  company_kyb_supported = [
    {:business_pan, "PAN", "Business PAN"},
    {:gst, "GST", "GST"}
  ]

  workflow_stub_for = fn
    :kyc -> "fos-kyc-verification"
    :gst -> "fos-gst-extraction"
    :business_pan -> "fos-business-pan-verification"
    :pan_aadhar_link -> "fos-pan-kyc-id-link-status"
  end

  run_stub_for = fn route, rec_id ->
    # fos-v17: mount DagExecutor outside leaf type-tabs so GST wakes immediately.
    case route do
      :kyc -> "fos-v8-kyc-verif-" <> to_string(rec_id)
      :gst -> "fos-v17-gst-extr-" <> to_string(rec_id)
      :business_pan -> "fos-v8-biz-pan-verif-" <> to_string(rec_id)
      :pan_aadhar_link -> "fos-v2-pan-aadhar-link-" <> to_string(rec_id)
    end
  end

  component_prefix_for = fn
    :kyc -> "fos-kyc-verif-"
    :gst -> "fos-gst-extr-"
    :business_pan -> "fos-biz-pan-verif-"
    :pan_aadhar_link -> "fos-pan-aadhar-link-"
  end

  workflow_inputs_for = fn route, entity_kind, rec_id ->
    case {route, entity_kind} do
      {:business_pan, :company} ->
        %{"company_kyc_info_id" => rec_id}

      {:business_pan, :partnership_firm} ->
        %{"partnership_firm_kyc_info_id" => rec_id}

      {:gst, :company} ->
        %{"company_kyc_info_id" => rec_id}

      {:gst, :partnership_firm} ->
        %{"partnership_firm_kyc_info_id" => rec_id}

      {:gst, _} ->
        %{"sole_prop_kyc_info_id" => rec_id}

      {:pan_aadhar_link, :sole_prop} ->
        %{"sole_proprietorship_id" => rec_id}

      _ ->
        %{"sole_prop_kyc_info_id" => rec_id}
    end
  end

  dl_note =
    "Note: Only Driving Licenses from Delhi, Karnataka, Rajasthan, Punjab and " <>
      "Bihar are currently supported."

  mount_type_tabs = fn visible_supported, find_rec, entity_kind ->
    visible_supported
    |> Enum.map(fn {route, dt, label} -> {route, dt, label, find_rec.(route, dt, label)} end)
    |> Enum.filter(fn {_route, _dt, _label, rec} -> rec != nil end)
    |> Enum.map(fn {route, dt, label, rec} ->
      wf_stub = workflow_stub_for.(route)
      run_stub = run_stub_for.(route, rec.id)
      component_prefix = component_prefix_for.(route)
      inputs = workflow_inputs_for.(route, entity_kind, rec.id)

      resolved =
        case orchestrator.get_latest_run(wf_stub, application.id, run_stub, opts) do
          {:ok, run} ->
            {:ok, run}

          _ ->
            {:error, :not_found}
        end

      try do
        run_id =
          case resolved do
            {:ok, run} -> Map.get(run, :id) || Map.get(run, "id")
            _ -> nil
          end

        :logger.info(
          "[fos-kyc-verif] route=#{route} entity=#{entity_kind} stub=#{run_stub} " <>
            "resolved=#{elem(resolved, 0)} run_id=#{inspect(run_id)} inputs=#{inspect(Map.keys(inputs))}"
        )
      rescue
        _ -> :ok
      end

      exec =
        case resolved do
          {:ok, run} ->
            case orchestrator.ui_component(run.id, opts) do
              {:ok, ui_module} ->
                [
                  "live_component",
                  %{
                    module: ui_module,
                    id: component_prefix <> application.id <> "-" <> run.id,
                    workflow_run_id: run.id,
                    orchestrator: orchestrator,
                    application: application,
                    current_user: user,
                    mobile: true,
                    presentation: :pipeline,
                    show_workflow_title: true,
                    hide_step_numbers: true
                  }
                ]

              {:error, reason} ->
                ["text", "Workflow UI unavailable: " <> inspect(reason)]
            end

          {:error, :not_found} ->
            [
              "live_component",
              %{
                module: DashWeb.WorkflowsLive.WorkflowComponent,
                id: component_prefix <> application.id <> "-start",
                workflow_stub: wf_stub,
                run_stub: run_stub,
                application_id: application.id,
                application: application,
                current_user: user,
                inputs: inputs,
                orchestrator: orchestrator,
                embed_ui?: true,
                actions: [:start],
                mobile: true,
                presentation: :pipeline,
                show_workflow_title: true,
                hide_step_numbers: true
              }
            ]

          {:error, reason} ->
            ["text", "Workflow unavailable: " <> inspect(reason)]

          other ->
            ["text", "Workflow unavailable: " <> inspect(other)]
        end

      check = if rec.verification_status == "Yes", do: " ✓", else: ""

      body =
        if dt == "Driving License",
          do: ["multi", [["text", dl_note], exec]],
          else: exec

      ["type-" <> rec.id, ["text", label <> check], body]
    end)
  end

  entity_tab_label = fn entity, default_name, seen ->
    base =
      case Map.get(entity, :name) do
        name when is_binary(name) and name != "" -> name
        _ -> default_name
      end

    {base, seen}
  end

  app =
    Dash.Repo.preload(
      application,
      [
        sole_proprietorships: :sole_proprietorship_kyc_info,
        companies: :company_kyc_info,
        partnership_firms: :partnership_firm_kyc_info
      ],
      force: true
    )

  sole_props =
    (app.sole_proprietorships || [])
    |> Enum.sort_by(fn sp -> {sp.name || "", sp.id} end)

  companies =
    (app.companies || [])
    |> Enum.sort_by(fn c -> {c.name || "", c.id} end)

  partnership_firms =
    (app.partnership_firms || [])
    |> Enum.sort_by(fn pf -> {pf.name || "", pf.id} end)

  allowed = MapSet.new(allowed_entity_types.(application))
  sole_props = if MapSet.member?(allowed, :sole_proprietorship), do: sole_props, else: []
  companies = if MapSet.member?(allowed, :company), do: companies, else: []
  partnership_firms = if MapSet.member?(allowed, :partnership_firm), do: partnership_firms, else: []

  {sole_prop_tabs, seen_after_sp} =
    Enum.map_reduce(sole_props, %{}, fn sp, seen ->
      kyc = sp.sole_proprietorship_kyc_info || []
      is_applicant = (Map.get(sp, :applicant_type) || "") == "Applicant"

      find_rec = fn route, _dt, label ->
        case route do
          :pan_aadhar_link ->
            linkage = Enum.find(kyc, fn k -> k.document_type == "Aadhar PAN Linkage" end)

            %{
              id: sp.id,
              document_type: "Aadhar PAN Linkage",
              document_uid: nil,
              verification_status: linkage && linkage.verification_status
            }

          :gst ->
            Enum.find(kyc, fn k ->
              to_string(k.document_type || "") in gst_aliases
            end)

          :kyc ->
            Enum.find(kyc, fn k -> k.document_type == label end)
        end
      end

      visible_supported =
        Enum.filter(sole_prop_supported, fn {route, _dt, _label} ->
          route in [:kyc, :pan_aadhar_link] or is_applicant
        end)

      type_tabs = mount_type_tabs.(visible_supported, find_rec, :sole_prop)

      app_content =
        case type_tabs do
          [] ->
            [
              "text",
              "No KYC/KYB rows for this applicant yet. Add documents under KYC/KYB Documents, then open a verification tab to complete the workflow form."
            ]

          _ ->
            ["tabs", type_tabs]
        end

      {label, seen} = entity_tab_label.(sp, sole_prop_display_name.(application), seen)
      tab = ["appl-" <> sp.id, ["text", label], app_content]
      {tab, seen}
    end)

  {company_tabs, seen_after_co} =
    Enum.map_reduce(companies, seen_after_sp, fn company, seen ->
      kyc = company.company_kyc_info || []

      find_rec = fn route, _dt, _label ->
        case route do
          :business_pan ->
            Enum.find(kyc, fn k -> k.document_type == "PAN" end)

          :gst ->
            Enum.find(kyc, fn k ->
              to_string(k.document_type || "") in gst_aliases
            end)

          _ ->
            nil
        end
      end

      type_tabs = mount_type_tabs.(company_kyb_supported, find_rec, :company)

      app_content =
        case type_tabs do
          [] ->
            [
              "text",
              "No Company PAN/GST rows yet. Add them under KYC/KYB Documents, then open the Business PAN or GST tab to run verification/extraction."
            ]

          _ ->
            ["tabs", type_tabs]
        end

      {label, seen} = entity_tab_label.(company, "Authorized Signatory/Company", seen)
      tab = ["co-" <> company.id, ["text", "Authorized Signatory/Company — " <> label], app_content]
      {tab, seen}
    end)

  {firm_tabs, _seen} =
    Enum.map_reduce(partnership_firms, seen_after_co, fn pf, seen ->
      kyc = pf.partnership_firm_kyc_info || []

      find_rec = fn route, _dt, _label ->
        case route do
          :business_pan ->
            Enum.find(kyc, fn k -> k.document_type == "PAN" end)

          :gst ->
            Enum.find(kyc, fn k ->
              to_string(k.document_type || "") in gst_aliases
            end)

          _ ->
            nil
        end
      end

      type_tabs = mount_type_tabs.(company_kyb_supported, find_rec, :partnership_firm)

      app_content =
        case type_tabs do
          [] ->
            [
              "text",
              "No Firm PAN/GST rows yet. Add them under KYC/KYB Documents, then open the Business PAN or GST tab to run verification/extraction."
            ]

          _ ->
            ["tabs", type_tabs]
        end

      {label, seen} = entity_tab_label.(pf, "Authorized Signatory/Partnership Firm", seen)
      tab = ["pf-" <> pf.id, ["text", "Authorized Signatory/Partnership Firm — " <> label], app_content]
      {tab, seen}
    end)

  applicant_tabs = sole_prop_tabs ++ company_tabs ++ firm_tabs

  top_content =
    case applicant_tabs do
      [] ->
        ["text", "No applicants found for this application."]

      _ ->
        ["tabs", applicant_tabs]
    end

  [
    ["kyc_verification", "KYC/KYB Verification", top_content]
  ]
end

merged_kyc_kyb_action = fn application, user ->
  kyc_action = kyc_kyb_action.(application, user)
  verification_action = kyc_verification_action.(application, user)

  {label, document_tabs, verification_tabs, fallback_content} =
    case {kyc_action, verification_action} do
      {[[_, label, ["tabs", document_tabs]]], [[_, _, ["tabs", verification_tabs]]]} ->
        {label, document_tabs, verification_tabs, nil}

      {[[_, label, content]], _} ->
        {label, [], [], content}
    end

  if fallback_content do
    [["kyc_kyb", label, fallback_content]]
  else

  app =
    Dash.Repo.preload(
      application,
      [
        sole_proprietorships: :sole_proprietorship_kyc_info,
        companies: :company_kyc_info,
        partnership_firms: :partnership_firm_kyc_info
      ],
      force: true
    )

  entity_for = fn entity_id ->
    Enum.find((app.sole_proprietorships || []), &(&1.id == entity_id)) ||
      Enum.find((app.companies || []), &(&1.id == entity_id)) ||
      Enum.find((app.partnership_firms || []), &(&1.id == entity_id))
  end

  status_table_for = fn entity_id ->
    entity = entity_for.(entity_id)

    {document_types, verification_types, kyc_info} =
      case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} = sp ->
          {
            ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport", "Photo", "Consent Letter"],
            ["PAN / Aadhar Linkage"],
            sp.sole_proprietorship_kyc_info || []
          }

        %Dash.Companies.Company{} = company ->
          {
            ["PAN", "GST", "Consent Letter", "CPV", "Ownership Proof"],
            ["Business PAN", "GST"],
            company.company_kyc_info || []
          }

        %Dash.PartnershipFirms.PartnershipFirm{} = firm ->
          {
            ["PAN", "GST", "Consent Letter", "CPV", "Ownership Proof"],
            ["Business PAN", "GST"],
            firm.partnership_firm_kyc_info || []
          }

        _ ->
          {[], [], []}
      end

    rows =
      (document_types ++ verification_types)
      |> Enum.uniq()
      |> Enum.map(fn document_type ->
        present? =
          if document_type == "PAN / Aadhar Linkage" do
            Enum.any?(kyc_info, fn kyc ->
              kyc.document_type == "Aadhar PAN Linkage" and kyc.verification_status == "Yes"
            end)
          else
            check_document_uploaded.(
              entity,
              if(document_type == "Business PAN", do: "PAN", else: document_type),
              application
            )
          end

        display_name =
          case document_type do
            "Aadhar" -> "Aadhaar"
            "PAN / Aadhar Linkage" -> "PAN / Aadhaar Linkage"
            value -> value
          end

        [display_name, if(present?, do: "Available", else: "Missing")]
      end)

    ["table", ["KYC/KYB Status", [["Entry", "Status"] | rows]]]
  end

  summary_tab = Enum.find(document_tabs, fn [id | _] -> id == "summary" end)

  document_tabs_for = fn entity_id ->
    kyc_tab = Enum.find(document_tabs, fn [id | _] -> id == "kyc_tab_" <> entity_id end)
    kyb_tab = Enum.find(document_tabs, fn [id | _] -> id == "kyb_tab_" <> entity_id end)

    case {kyc_tab, kyb_tab} do
      {nil, nil} ->
        [
          [
            "documents-" <> entity_id,
            "KYC Documents",
            ["text", "No KYC/KYB document forms are available for this applicant."]
          ]
        ]

      {kyc_tab, kyb_tab} ->
        [
          if kyc_tab do
            [_id, _label, body] = kyc_tab
            ["documents-" <> entity_id, "KYC Documents", body]
          end,
          if kyb_tab do
            [_id, _label, body] = kyb_tab
            ["business-documents-" <> entity_id, "KYB Documents", body]
          end
        ]
        |> Enum.reject(&is_nil/1)
    end
  end

  entity_tabs =
    Enum.map(verification_tabs, fn [id, entity_label, verification_body] ->
      entity_id =
        id
        |> String.replace_prefix("appl-", "")
        |> String.replace_prefix("co-", "")
        |> String.replace_prefix("pf-", "")

      verification_tabs_for_entity =
        case entity_for.(entity_id) do
          %Dash.SoleProprietorships.SoleProprietorship{} ->
            linkage_body =
              case verification_body do
                ["tabs", type_tabs] ->
                  case Enum.find(type_tabs, fn
                         [tab_id | _] -> tab_id == "type-" <> entity_id
                         _ -> false
                       end) do
                    [_tab_id, _tab_label, body] -> body
                    _ -> verification_body
                  end

                _ ->
                  verification_body
              end

            [["verification-" <> entity_id, "PAN / Aadhaar Linkage", linkage_body]]

          _ ->
            []
        end

      [
        id,
        entity_label,
        [
          "rows",
          [
            [["column", nil, status_table_for.(entity_id)]],
            [
              [
                "column",
                nil,
                [
                  "tabs",
                  document_tabs_for.(entity_id) ++
                    verification_tabs_for_entity
                ]
              ]
            ]
          ],
          [class: "space-y-6 w-full"]
        ]
      ]
    end)

  [
    ["kyc_kyb", label, ["tabs", [summary_tab | entity_tabs]]]
  ]
  end
end

#            Phone → Udyam Verification (DAG workflow)               #
######################################################################

# Prerequisite: upload fos_workflows/phone_to_udyam_workflow.exs under the
# FOS product with stub: "udhyam-workflow" (Product → Workflows). Parent run
# has no child_of; the workflow spawns child attempt runs itself.
# Replaces the manual Udyam upload form that used to live in the KYB tab;
# the workflow saves into the same Udyam KycInfo row, so the KYC/KYB Summary
# and Document Checklist rows still flip to Uploaded on completion.
phone_to_udyam_action = fn application, user ->
  orchestrator = Dash.Automation.Workflows.Orchestrator
  opts = [orchestrator: orchestrator]
  wf_stub = "udhyam-workflow"

  app =
    Dash.Repo.preload(
      application,
      [
        sole_proprietorships: :sole_proprietorship_kyc_info,
        companies: :company_kyc_info,
        partnership_firms: :partnership_firm_kyc_info
      ],
      force: true
    )

  entities =
    ((app.sole_proprietorships || []) ++ (app.companies || []) ++ (app.partnership_firms || []))
    |> Enum.sort_by(fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      {if(applicant_type == "Applicant", do: 0, else: 1), Map.get(entity, :name) || "", entity.id}
    end)

  entity_kind = fn
    %Dash.SoleProprietorships.SoleProprietorship{} -> "sole_prop"
    %Dash.Companies.Company{} -> "company"
    %Dash.PartnershipFirms.PartnershipFirm{} -> "partnership_firm"
  end

  kyc_info_for = fn entity ->
    field = get_kyc_info_field.(entity)
    Map.get(entity, field, []) || []
  end

  find_udyam_kyc = fn entity ->
    Enum.find(kyc_info_for.(entity), fn k ->
      to_string(Map.get(k, :document_type) || "") in ["Udyam", "Udhyam"]
    end)
  end

  # Alias-tolerant (the KycInfo dropdown offers "Udhyam"; the workflow saves
  # into whichever row it adopted without renaming it).
  udyam_saved? = fn entity ->
    Enum.any?(kyc_info_for.(entity), fn k ->
      to_string(Map.get(k, :document_type) || "") in ["Udyam", "Udhyam"] and
        Map.get(k, :attachments) not in [nil, %{}]
    end)
  end

  mount_udyam_run = fn run_stub, inputs, component_id ->
    resolved =
      case orchestrator.get_latest_run(wf_stub, application.id, run_stub, opts) do
        {:ok, run} ->
          {:ok, run}

        _ ->
          {:error, :not_found}
      end

    try do
      run_id =
        case resolved do
          {:ok, run} -> Map.get(run, :id) || Map.get(run, "id")
          _ -> nil
        end

      :logger.info(
        "[fos-phone-udyam] stub=#{run_stub} resolved=#{elem(resolved, 0)} " <>
          "run_id=#{inspect(run_id)} inputs=#{inspect(Map.keys(inputs))}"
      )
    rescue
      _ -> :ok
    end

    case resolved do
      {:ok, run} ->
        case orchestrator.ui_component(run.id, opts) do
          {:ok, ui_module} ->
            [
              "live_component",
              %{
                module: ui_module,
                id: component_id <> "-" <> run.id,
                workflow_run_id: run.id,
                orchestrator: orchestrator,
                application: application,
                current_user: user,
                mobile: true,
                presentation: :pipeline,
                show_workflow_title: true,
                hide_step_numbers: true
              }
            ]

          {:error, reason} ->
            ["text", "Udyam workflow UI unavailable: " <> inspect(reason)]
        end

      {:error, :not_found} ->
        [
          "live_component",
          %{
            module: DashWeb.WorkflowsLive.WorkflowComponent,
            id: component_id <> "-start",
            workflow_stub: wf_stub,
            run_stub: run_stub,
            application_id: application.id,
            application: application,
            current_user: user,
            inputs: inputs,
            orchestrator: orchestrator,
            embed_ui?: true,
            actions: [:start],
            mobile: true,
            presentation: :pipeline,
            show_workflow_title: true,
            hide_step_numbers: true
          }
        ]

      {:error, reason} ->
        ["text", "Udyam workflow unavailable: " <> inspect(reason)]

      other ->
        ["text", "Udyam workflow unavailable: " <> inspect(other)]
    end
  end

  applicant_tabs =
    Enum.map(entities, fn entity ->
      entity_id = to_string(entity.id)
      saved? = udyam_saved?.(entity)
      check = if saved?, do: " ✓", else: ""
      kind = entity_kind.(entity)
      pan = Enum.find(kyc_info_for.(entity), fn k -> to_string(Map.get(k, :document_type) || "") in ["PAN", "Pan"] end)
      phone = Map.get(entity, :mobile_number) || Map.get(entity, :alternate_mobile_number)

      label = "Udyam#{check}"

      udyam_kyc = find_udyam_kyc.(entity)
      kyc_info_id = udyam_kyc && to_string(udyam_kyc.id)
      run_key = kyc_info_id || entity_id

      inputs =
        %{
          "entity_id" => entity_id,
          "entity_kind" => kind,
          "phone" => to_string(phone || ""),
          "pan" => to_string(Map.get(pan || %{}, :document_uid) || "")
        }
        |> then(fn inputs ->
          if kyc_info_id, do: Map.put(inputs, "sole_prop_kyc_info_id", kyc_info_id), else: inputs
        end)

      body = mount_udyam_run.("fos-v1-phone-udyam-" <> run_key, inputs, "fos-phone-udyam-" <> run_key)

      [
        "udyam-" <> kind <> "-" <> entity_id,
        label,
        ["multi", [body], [class: "p-4"]]
      ]
    end)

  # Summary table
  headers = ["Applicant", "Type", "Udyam", "Udyam No.", "Updated at"]

  rows =
    Enum.map(entities, fn entity ->
      udyam_kyc = find_udyam_kyc.(entity)
      saved? = udyam_saved?.(entity)

      status =
        if saved?,
          do: ["badge", "success", "Saved"],
          else: ["badge", "neutral", "Not run"]

      uid =
        case udyam_kyc && udyam_kyc.document_uid do
          uid when uid not in [nil, ""] -> uid
          _ -> "—"
        end

      [
        ["text", Map.get(entity, :name) || "—"],
        ["text", Map.get(entity, :applicant_type) || "—"],
        status,
        ["text", uid],
        ["text", if(saved?, do: to_string(Map.get(udyam_kyc, :updated_at)), else: "—")]
      ]
    end)

  content =
    if length(entities) > 0 do
      [
        "rows",
        [
          [["column", nil, ["table", ["Udyam Lookup Status", [headers | rows]]]]],
          [["column", nil, ["tabs", applicant_tabs]]]
        ]
      ]
    else
      [
        "text",
        "No applicants yet. Phone → Udyam lookup is available for sole proprietorships, companies, and partnership firms."
      ]
    end

  [
    ["phone_to_udyam", "Udyam", content]
  ]
end

base_kyc_kyb_action = merged_kyc_kyb_action

merged_kyc_kyb_action = fn application, user ->
  base_action = base_kyc_kyb_action.(application, user)

  if match?([[_, _, ["tabs", _]]], base_action) do
  [[_, label, ["tabs", tabs]]] = base_action
  [[_, _, ["rows", [_summary_row, entity_row]]]] = phone_to_udyam_action.(application, user)
  [["column", nil, ["tabs", udyam_tabs]]] = entity_row

  entity_tabs =
    Enum.map(tabs, fn
      ["summary", _, _] = summary_tab ->
        summary_tab

      [id, entity_label, ["rows", rows, rows_attrs]] ->
        [id, entity_label, ["rows", rows, rows_attrs]]

      [id, entity_label, ["rows", [status_row, [["column", nil, ["tabs", inner_tabs]]]], _rows_attrs]] ->
        entity_id =
          id
          |> String.replace_prefix("appl-", "")
          |> String.replace_prefix("co-", "")
          |> String.replace_prefix("pf-", "")

        udyam_tab =
          Enum.find(udyam_tabs, fn [udyam_id | _] ->
            String.ends_with?(udyam_id, entity_id)
          end)

        updated_inner_tabs = if udyam_tab, do: inner_tabs ++ [udyam_tab], else: inner_tabs

        [
          id,
          entity_label,
          ["rows", [status_row, [["column", nil, ["tabs", updated_inner_tabs]]]]]
        ]
    end)

  [["kyc_kyb", label, ["tabs", entity_tabs]]]
  else
    base_action
  end
end

# DigiLocker onboarding workflow action.
# Prerequisite: upload the product workflow with stub
# "fos-digilocker-onboarding" before enabling this action.
digilocker_onboarding_action = fn application, user ->
  orchestrator = Dash.Automation.Workflows.Orchestrator
  opts = [orchestrator: orchestrator]
  workflow_stub = "fos-digilocker-onboarding"
  run_stub = "fos-v1-digilocker-" <> to_string(application.id)

  rendered =
    case orchestrator.get_latest_run(workflow_stub, application.id, run_stub, opts) do
      {:ok, run} -> {:ok, run}

      _ ->
        orchestrator.create_workflow_run(
          %{
            workflow_stub: workflow_stub,
            application_id: application.id,
            stub: run_stub,
            inputs: %{"application_id" => application.id},
            instance: orchestrator.local_instance_id()
          },
          opts
        )
    end

  case rendered do
    {:ok, run} ->
      case orchestrator.ui_component(run.id, opts) do
        {:ok, ui_module} ->
          [
            "live_component",
            %{
              module: ui_module,
              id: "fos-digilocker-" <> to_string(run.id),
              workflow_run_id: run.id,
              orchestrator: orchestrator,
              application: application,
              current_user: user
            }
          ]

        {:error, reason} ->
          ["text", "DigiLocker workflow UI unavailable: " <> inspect(reason)]
      end

    {:error, reason} ->
      ["text", "DigiLocker workflow unavailable: " <> inspect(reason)]

    other ->
      ["text", "DigiLocker workflow unavailable: " <> inspect(other)]
  end
end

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

    # Summary tab - saved bank accounts only
    headers = ["Applicant Name", "Bank Name", "Account Number", "Statements"]
    rows =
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
          ["text", account_number],
          check_list_action.(analysis_count > 0, "#{analysis_count}/3 Statements")
        ]
      end)

    saved_table = if length(all_bank_accounts) > 0 do
      ["table", ["Saved bank accounts & statements", [headers | rows]]]
    else
      ["text", "No bank accounts saved. Select an applicant tab, then choose New Account.", [class: "text-gray-600 p-2"]]
    end

    summary_content =
      if length(all_bank_accounts) > 0 do
        [
          [
            "text",
            "Review saved accounts here. Select an applicant tab to add an account or update statements."
          ],
          saved_table
        ]
      else
        [saved_table]
      end

    summary_tab = [
      "summary",
      "Summary",
      [
        "multi",
        summary_content,
        [class: "p-4 space-y-4"]
      ]
    ]

    # Create entity tabs - each entity has nested tabs for New Account + existing account edits
    entity_tabs = sorted_entities
    |> Enum.map(fn entity ->
      entity_type_display = get_entity_type_display.(entity, application)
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
              ["text", account_number || "N/A"],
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
# ACPL financial document uploads stored as entity kyc_info (shared labels with UBL_udc checklist)
itr_financial_document_types = [
  "Audited Financials + UDIN (2y)",
  "ITR (2y)",
  "GSTR (12M)",
  "Bank Statement 12M",
  "Bank Statement 6M (DST)"
]

build_itr_financial_document_forms = fn entity ->
  build_entity_kyc_document_forms.(entity, itr_financial_document_types, %{})
end

itr_financials_action = fn application, user ->
  all_entities = get_all_entities.(application)

  if length(all_entities) > 0 do
    # Sort entities to ensure Applicant appears first
    sorted_entities = Enum.sort_by(all_entities, fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      if applicant_type == "Applicant", do: 0, else: 1
    end)

    # Summary tab - table showing ITR + financial document status per entity
    headers = ["Applicant Name", "ITR Status"] ++ itr_financial_document_types
    rows = sorted_entities
    |> Enum.map(fn entity ->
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

      doc_status_cells =
        Enum.map(itr_financial_document_types, fn doc_type ->
          uploaded = check_document_uploaded.(entity, doc_type, application)
          check_list_action.(uploaded, if(uploaded, do: "Uploaded", else: "Missing"))
        end)

      [
        ["text", entity_name],
        check_list_action.(has_itr, if(has_itr, do: "ITR Added", else: "No ITR"))
      ] ++ doc_status_cells
    end)

    table = ["table", ["Financial Document Status", [headers | rows]]]
    summary_tab = ["summary", "Summary", ["multi", [table], [class: "p-4"]]]

    # ITR tabs for each entity
    itr_tabs = sorted_entities
    |> Enum.map(fn entity ->
      entity_type_display = get_entity_type_display.(entity, application)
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

      financial_doc_forms = build_itr_financial_document_forms.(entity)

      content = if financial_info && itr_struct do
        form = ITRAndFinancials.create_form_action(itr_struct, entity_type_atom)
        ["live_component", %{
          id: "itr_financials_form_#{entity.id}",
          module: DashWeb.Components.Actions.CompoundFormComponent,
          application: application,
          current_user: user,
          container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
          save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
          form_data: %{forms: [form] ++ financial_doc_forms}
        }]
      else
        ["multi", [
          ["text", "Financial information has not been created for this entity yet. Please save the entity first.", [class: "text-amber-600 p-4 bg-amber-50 rounded"]],
          ["live_component", %{
            id: "itr_financial_docs_form_#{entity.id}",
            module: DashWeb.Components.Actions.CompoundFormComponent,
            application: application,
            current_user: user,
            container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
            save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
            form_data: %{forms: financial_doc_forms}
          }]
        ]]
      end

      ["itr_#{entity.id}", "#{entity_type_display} - #{entity_name} - ITR", content]
    end)

    all_tabs = [summary_tab] ++ itr_tabs

    [
      ["itr_financials", "Financial Documents",
        ["tabs", all_tabs]
      ]
    ]
  else
    [
      ["itr_financials", "Financial Documents",
        ["text", "Add an applicant before uploading financial documents."]
      ]
    ]
  end
end

######################################################################
#              ITR OCR Pull (Signzy DAG workflow)                    #
######################################################################

# Prerequisite: upload fos_workflows/itr_ocr_pull_workflow.exs under the FOS
# product with stub: "fos-itr-ocr-pull" (Product → Workflows). Parent run has
# no child_of; the workflow spawns child attempt runs itself.
# Async Signzy product: submit ITR PDFs + the proprietor's verified PAN →
# requestId, poll until the JSON/Excel analytics reports are ready, then save
# both reports onto the SAME ITR & Financials record the Upload Financial
# Documents tab edits (so its "ITR Added" status stays consistent).
itr_ocr_pull_action = fn application, user ->
  orchestrator = Dash.Automation.Workflows.Orchestrator
  opts = [orchestrator: orchestrator]
  wf_stub = "fos-itr-ocr-pull"

  app =
    Dash.Repo.preload(
      application,
      [
        sole_proprietorships: [
          :sole_proprietorship_kyc_info,
          sole_proprietorship_financial_info: :sole_proprietorship_itr_and_financials
        ]
      ],
      force: true
    )

  # Sole proprietorships only — the workflow derives the proprietor's PAN from
  # the PAN KYC row; companies/firms are out of scope for V1.
  sole_props =
    (app.sole_proprietorships || [])
    |> Enum.sort_by(fn sp ->
      applicant_type = Map.get(sp, :applicant_type, "")
      {if(applicant_type == "Applicant", do: 0, else: 1), sp.name || "", sp.id}
    end)

  itr_of = fn sp ->
    case Map.get(sp, :sole_proprietorship_financial_info) do
      nil -> nil
      fi -> (Map.get(fi, :sole_proprietorship_itr_and_financials) || []) |> List.first()
    end
  end

  report_saved? = fn sp ->
    case itr_of.(sp) do
      nil -> false
      itr -> get_in(Map.get(itr, :udfd) || %{}, ["itr_ocr", "status"]) == "completed"
    end
  end

  pan_of = fn sp ->
    Enum.find_value(sp.sole_proprietorship_kyc_info || [], fn k ->
      if to_string(Map.get(k, :document_type) || "") == "PAN" and
           Map.get(k, :document_uid) not in [nil, ""],
         do: k.document_uid
    end)
  end

  # The workflow's only required input is the ITR & Financials row id; the
  # financial_info and ITR rows are created here when missing. attachments
  # MUST be %{} not NULL: jsonb NULL || x is NULL (later uploads would
  # vanish). Guarded so an insert failure degrades to an error text instead
  # of killing the page.
  get_or_create_itr = fn sp ->
    try do
      financial_info =
        Map.get(sp, :sole_proprietorship_financial_info) ||
          Dash.SoleProprietorships.create_sole_proprietorship_financial_info(%{
            "sole_proprietorship_id" => sp.id
          })

      itr_of.(sp) ||
        Dash.SoleProprietorships.create_sole_proprietorship_itr_and_financials(%{
          "sole_proprietorship_financial_info_id" => financial_info.id,
          "attachments" => %{}
        })
    rescue
      _ -> nil
    end
  end

  mount_itr_run = fn run_stub, inputs, component_id ->
    resolved =
      case orchestrator.get_latest_run(wf_stub, application.id, run_stub, opts) do
        {:ok, run} ->
          {:ok, run}

        _ ->
          {:error, :not_found}
      end

    try do
      run_id =
        case resolved do
          {:ok, run} -> Map.get(run, :id) || Map.get(run, "id")
          _ -> nil
        end

      :logger.info(
        "[fos-itr-ocr] stub=#{run_stub} resolved=#{elem(resolved, 0)} " <>
          "run_id=#{inspect(run_id)} inputs=#{inspect(Map.keys(inputs))}"
      )
    rescue
      _ -> :ok
    end

    case resolved do
      {:ok, run} ->
        case orchestrator.ui_component(run.id, opts) do
          {:ok, ui_module} ->
            [
              "live_component",
              %{
                module: ui_module,
                id: component_id <> "-" <> run.id,
                workflow_run_id: run.id,
                orchestrator: orchestrator,
                application: application,
                current_user: user,
                mobile: true,
                presentation: :pipeline,
                show_workflow_title: true,
                hide_step_numbers: true
              }
            ]

          {:error, reason} ->
            ["text", "ITR OCR workflow UI unavailable: " <> inspect(reason)]
        end

      {:error, :not_found} ->
        [
          "live_component",
          %{
            module: DashWeb.WorkflowsLive.WorkflowComponent,
            id: component_id <> "-start",
            workflow_stub: wf_stub,
            run_stub: run_stub,
            application_id: application.id,
            application: application,
            current_user: user,
            inputs: inputs,
            orchestrator: orchestrator,
            embed_ui?: true,
            actions: [:start],
            mobile: true,
            presentation: :pipeline,
            show_workflow_title: true,
            hide_step_numbers: true
          }
        ]

      {:error, reason} ->
        ["text", "ITR OCR workflow unavailable: " <> inspect(reason)]

      other ->
        ["text", "ITR OCR workflow unavailable: " <> inspect(other)]
    end
  end

  applicant_tabs =
    Enum.map(sole_props, fn sp ->
      sp_id = to_string(sp.id)
      saved? = report_saved?.(sp)
      check = if saved?, do: " ✓", else: ""
      name = Map.get(sp, :name) || "Applicant"
      applicant_type = Map.get(sp, :applicant_type) || ""

      label =
        if applicant_type != "",
          do: "#{name} (#{applicant_type})#{check}",
          else: "#{name}#{check}"

      body =
        case get_or_create_itr.(sp) do
          nil ->
            ["text", "Could not create the ITR & Financials record for this applicant — reload to retry."]

          itr ->
            itr_id = to_string(itr.id)

            mount_itr_run.(
              "fos-v1-itr-ocr-" <> itr_id,
              %{"itr_record_id" => itr_id},
              "fos-itr-ocr-" <> itr_id
            )
        end

      [
        "itr-ocr-sp-" <> sp_id,
        label,
        ["multi", [body], [class: "p-4"]]
      ]
    end)

  # Summary table
  headers = ["Applicant", "Type", "PAN (verified)", "ITR Docs", "OCR Report", "Updated at"]

  rows =
    Enum.map(sole_props, fn sp ->
      itr = itr_of.(sp)
      saved? = report_saved?.(sp)
      pan = pan_of.(sp)

      docs_uploaded? = itr && Map.get(itr, :attachments) not in [nil, %{}]

      status =
        if saved?,
          do: ["badge", "success", "Saved"],
          else: ["badge", "neutral", "Not run"]

      [
        ["text", Map.get(sp, :name) || "—"],
        ["text", Map.get(sp, :applicant_type) || "—"],
        ["text", pan || "—"],
        ["text", if(docs_uploaded?, do: "Uploaded", else: "—")],
        status,
        ["text", if(saved?, do: to_string(Map.get(itr, :updated_at)), else: "—")]
      ]
    end)

  content =
    if length(sole_props) > 0 do
      [
        "rows",
        [
          [["column", nil, ["table", ["ITR Document Analysis Status", [headers | rows]]]]],
          [["column", nil, ["tabs", applicant_tabs]]]
        ]
      ]
    else
      [
        "text",
        "Add a sole proprietorship applicant to analyze ITR documents."
      ]
    end

  [
    ["itr_ocr_pull", "ITR Document Analysis", content]
  ]
end

######################################################################
#            GSTR Analytics OCR (Signzy DAG workflow)                #
######################################################################

# Prerequisite: upload fos_workflows/gstr_ocr_workflow.exs under the FOS
# product with stub: "fos-gstr-ocr" (Product → Workflows). Parent run has no
# child_of; the workflow spawns child attempt runs itself.
# Async Signzy product: submit GSTR filing PDFs + GSTIN + period range →
# requestId, poll fetch-data until the consolidated gstr1/2a/2b/3b raw data
# is ready. The inline payload is stored as an encrypted S3 attachment on the
# GST Return record; the record's udfd carries a bounded summary digest.
gstr_ocr_action = fn application, user ->
  orchestrator = Dash.Automation.Workflows.Orchestrator
  opts = [orchestrator: orchestrator]
  wf_stub = "fos-gstr-ocr"

  entities = get_all_entities.(application)

  entities =
    entities
    |> Enum.sort_by(fn entity ->
      applicant_type = Map.get(entity, :applicant_type, "")
      {if(applicant_type == "Applicant", do: 0, else: 1), Map.get(entity, :name, ""), Map.get(entity, :id)}
    end)

  gst_return_of = fn entity ->
    financial_field = get_financial_info_field.(entity)
    gst_field = if match?(%Dash.Companies.Company{}, entity), do: :company_gst, else: if(match?(%Dash.PartnershipFirms.PartnershipFirm{}, entity), do: :partnership_firm_gst, else: :sole_proprietorship_gst)
    return_field = if match?(%Dash.Companies.Company{}, entity), do: :company_gst_returns, else: if(match?(%Dash.PartnershipFirms.PartnershipFirm{}, entity), do: :partnership_firm_gst_returns, else: :sole_proprietorship_gst_returns)

    case Map.get(entity, financial_field) do
      nil ->
        nil

      fi ->
        case Map.get(fi, gst_field) do
          nil -> nil
          gst -> (Map.get(gst, return_field) || []) |> List.first()
        end
    end
  end

  data_saved? = fn sp ->
    case gst_return_of.(sp) do
      nil -> false
      gst_return -> get_in(Map.get(gst_return, :udfd) || %{}, ["gstr_ocr", "status"]) == "completed"
    end
  end

  # GSTIN prefill: the GST extraction workflow saves the GSTIN as the GST KYC
  # row's document_uid — reuse it when creating the GST Return row.
  gstin_of = fn entity ->
    Enum.find_value(Map.get(entity, get_kyc_info_field.(entity)) || [], fn k ->
      if to_string(Map.get(k, :document_type) || "") in ["GST", "GST Certificate"] and
           Map.get(k, :document_uid) not in [nil, ""],
         do: k.document_uid
    end)
  end

  # The workflow's only required input is the GST Return row id; the
  # financial_info → gst → gst_return chain is created here when missing.
  # attachments MUST be %{} not NULL: jsonb NULL || x is NULL (later uploads
  # would vanish). Guarded so an insert failure degrades to an error text
  # instead of killing the page.
  get_or_create_gst_return = fn entity ->
    try do
      {financial_info, gst, create_return} =
        case entity do
          %Dash.Companies.Company{} = company ->
            fi = Map.get(company, :company_financial_info) || Dash.Companies.create_company_financial_info(%{"company_id" => company.id})
            gst = case Map.get(fi, :company_gst) do %Dash.Companies.CompanyFinancialInfo.CompanyGST{} = g -> g; _ -> Dash.Companies.create_company_gst(%{"company_financial_info_id" => fi.id}) end
            {fi, gst, fn -> Dash.Companies.create_company_gst_return(%{"company_gst_id" => gst.id, "gstin" => gstin_of.(entity), "attachments" => %{}}) end}

          %Dash.PartnershipFirms.PartnershipFirm{} = firm ->
            fi = Map.get(firm, :partnership_firm_financial_info) || Dash.PartnershipFirms.create_partnership_firm_financial_info(%{"partnership_firm_id" => firm.id})
            gst = case Map.get(fi, :partnership_firm_gst) do %Dash.PartnershipFirms.PartnershipFirmFinancialInfo.PartnershipFirmGST{} = g -> g; _ -> Dash.PartnershipFirms.create_partnership_firm_gst(%{"partnership_firm_financial_info_id" => fi.id}) end
            {fi, gst, fn -> Dash.PartnershipFirms.create_partnership_firm_gst_return(%{"partnership_firm_gst_id" => gst.id, "gstin" => gstin_of.(entity), "attachments" => %{}}) end}

          %Dash.SoleProprietorships.SoleProprietorship{} = sole_prop ->
            fi = Map.get(sole_prop, :sole_proprietorship_financial_info) || Dash.SoleProprietorships.create_sole_proprietorship_financial_info(%{"sole_proprietorship_id" => sole_prop.id})
            gst = case Map.get(fi, :sole_proprietorship_gst) do %Dash.SoleProprietorships.SoleProprietorshipFinancialInfo.SoleProprietorshipGST{} = g -> g; _ -> Dash.SoleProprietorships.create_sole_proprietorship_gst(%{"sole_proprietorship_financial_info_id" => fi.id}) end
            {fi, gst, fn -> Dash.SoleProprietorships.create_sole_proprietorship_gst_return(%{"sole_proprietorship_gst_id" => gst.id, "gstin" => gstin_of.(entity), "attachments" => %{}}) end}
        end

      gst_return_of.(entity) || create_return.()
    rescue
      _ -> nil
    end
  end

  mount_gstr_run = fn run_stub, inputs, component_id ->
    resolved =
      case orchestrator.get_latest_run(wf_stub, application.id, run_stub, opts) do
        {:ok, run} ->
          {:ok, run}

        _ ->
          {:error, :not_found}
      end

    try do
      run_id =
        case resolved do
          {:ok, run} -> Map.get(run, :id) || Map.get(run, "id")
          _ -> nil
        end

      :logger.info(
        "[fos-gstr-ocr] stub=#{run_stub} resolved=#{elem(resolved, 0)} " <>
          "run_id=#{inspect(run_id)} inputs=#{inspect(Map.keys(inputs))}"
      )
    rescue
      _ -> :ok
    end

    case resolved do
      {:ok, run} ->
        case orchestrator.ui_component(run.id, opts) do
          {:ok, ui_module} ->
            [
              "live_component",
              %{
                module: ui_module,
                id: component_id <> "-" <> run.id,
                workflow_run_id: run.id,
                orchestrator: orchestrator,
                application: application,
                current_user: user,
                mobile: true,
                presentation: :pipeline,
                show_workflow_title: true,
                hide_step_numbers: true
              }
            ]

          {:error, reason} ->
            ["text", "GSTR OCR workflow UI unavailable: " <> inspect(reason)]
        end

      {:error, :not_found} ->
        [
          "live_component",
          %{
            module: DashWeb.WorkflowsLive.WorkflowComponent,
            id: component_id <> "-start",
            workflow_stub: wf_stub,
            run_stub: run_stub,
            application_id: application.id,
            application: application,
            current_user: user,
            inputs: inputs,
            orchestrator: orchestrator,
            embed_ui?: true,
            actions: [:start],
            mobile: true,
            presentation: :pipeline,
            show_workflow_title: true,
            hide_step_numbers: true
          }
        ]

      {:error, reason} ->
        ["text", "GSTR OCR workflow unavailable: " <> inspect(reason)]

      other ->
        ["text", "GSTR OCR workflow unavailable: " <> inspect(other)]
    end
  end

  applicant_tabs =
    Enum.map(entities, fn entity ->
      entity_id = to_string(entity.id)
      saved? = data_saved?.(entity)
      check = if saved?, do: " ✓", else: ""
      name = Map.get(entity, :name) || "Applicant"
      applicant_type = Map.get(entity, :applicant_type) || ""

      label =
        if applicant_type != "",
          do: "#{name} (#{applicant_type})#{check}",
          else: "#{name}#{check}"

      body =
        case get_or_create_gst_return.(entity) do
          nil ->
            ["text", "Could not create the GST Return record for this applicant — reload to retry."]

          gst_return ->
            gst_return_id = to_string(gst_return.id)

            mount_gstr_run.(
              "fos-v1-gstr-ocr-" <> gst_return_id,
              %{
                "gst_return_id" => gst_return_id,
                "entity_type" =>
                  cond do
                    match?(%Dash.Companies.Company{}, entity) -> "company"
                    match?(%Dash.PartnershipFirms.PartnershipFirm{}, entity) -> "partnership_firm"
                    true -> "sole_proprietorship"
                  end
              },
              "fos-gstr-ocr-" <> gst_return_id
            )
        end

      [
        "gstr-ocr-" <> entity_id,
        label,
        ["multi", [body], [class: "p-4"]]
      ]
    end)

  # Summary table
  headers = ["Applicant", "Type", "GSTIN", "Filings", "GSTR Data", "Updated at"]

  rows =
    Enum.map(entities, fn entity ->
      gst_return = gst_return_of.(entity)
      saved? = data_saved?.(entity)

      gstin =
        (gst_return && Map.get(gst_return, :gstin)) || gstin_of.(entity)

      docs_uploaded? = gst_return && Map.get(gst_return, :attachments) not in [nil, %{}]

      status =
        if saved?,
          do: ["badge", "success", "Saved"],
          else: ["badge", "neutral", "Not run"]

      [
        ["text", Map.get(entity, :name) || "—"],
        ["text", Map.get(entity, :applicant_type) || "—"],
        ["text", gstin || "—"],
        ["text", if(docs_uploaded?, do: "Uploaded", else: "—")],
        status,
        ["text", if(saved?, do: to_string(Map.get(gst_return, :updated_at)), else: "—")]
      ]
    end)

  content =
    if length(entities) > 0 do
      [
        "rows",
        [
          [["column", nil, ["table", ["GSTR Document Analysis Status", [headers | rows]]]]],
          [["column", nil, ["tabs", applicant_tabs]]]
        ]
      ]
    else
      [
        "text",
        "Add a business applicant to analyze GSTR documents."
      ]
    end

  [
    ["gstr_ocr", "GSTR Document Analysis", content]
  ]
end

######################################################################
#                  Other Income & Expenses Action                    #
######################################################################

# Other Income & Expenses Action - Summary + Entity tabs (SP and PF only)
other_income_document_types = [
  "Cash-Sales Ledger/Bills (DST)"
]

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
          ["text", "No applicable entities. Other Income & Expenses applies to Individual/Sole Proprietorships and Authorized Signatory/Partnership Firms only.", [class: "text-gray-600 p-4"]]
        ]
      ]
    else
      # Sort entities to ensure Applicant appears first
      sorted_entities = Enum.sort_by(applicable_entities, fn entity ->
        applicant_type = Map.get(entity, :applicant_type, "")
        if applicant_type == "Applicant", do: 0, else: 1
      end)

      # Summary tab - table showing other income status per entity
      headers = ["Applicant Name", "Status"] ++ other_income_document_types
      rows = sorted_entities
      |> Enum.map(fn entity ->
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

        doc_status_cells =
          Enum.map(other_income_document_types, fn doc_type ->
            uploaded = check_document_uploaded.(entity, doc_type, application)
            check_list_action.(uploaded, if(uploaded, do: "Uploaded", else: "Missing"))
          end)

        [
          ["text", entity_name],
          check_list_action.(has_entry, if(has_entry, do: "Entry Added", else: "No Entry"))
        ] ++ doc_status_cells
      end)

      table = ["table", ["Other Income & Expenses Status", [headers | rows]]]
      summary_tab = ["summary", "Summary", ["multi", [table], [class: "p-4"]]]

      # Other income tabs for each applicable entity
      other_income_tabs = sorted_entities
      |> Enum.map(fn entity ->
        entity_type_display = get_entity_type_display.(entity, application)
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

        cash_sales_doc_forms = build_entity_kyc_document_forms.(entity, other_income_document_types, %{})

        content = if financial_info && other_income_struct do
          form = OtherIncomeAndExpenses.create_form_action(other_income_struct)
          ["live_component", %{
            id: "other_income_form_#{entity.id}",
            module: DashWeb.Components.Actions.CompoundFormComponent,
            application: application,
            current_user: user,
            container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
            save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
            form_data: %{forms: [form] ++ cash_sales_doc_forms}
          }]
        else
          ["multi", [
            ["text", "Financial information has not been created for this entity yet. Please save the entity first.", [class: "text-amber-600 p-4 bg-amber-50 rounded"]],
            ["live_component", %{
              id: "other_income_docs_form_#{entity.id}",
              module: DashWeb.Components.Actions.CompoundFormComponent,
              application: application,
              current_user: user,
              container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
              save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
              form_data: %{forms: cash_sales_doc_forms}
            }]
          ]]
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
  entity_type_display = get_entity_type_display.(entity, application)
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
    headers = ["Applicant Name", "Document Type", "Status"]
    rows = sorted_entities
    |> Enum.flat_map(fn entity ->
      entity_name = Map.get(entity, :name, "Unknown")
      kyc_info_field = get_kyc_info_field.(entity)
      kyc_docs = Map.get(entity, kyc_info_field, [])

      affidavit_types_list = ["Dual Name Affidavit", "Dual DOB Affidavit", "Dual Address Affidavit", "Dual Signature Affidavit", "Other Affidavit"]

      Enum.map(affidavit_types_list, fn affidavit_type ->
        exists = Enum.any?(kyc_docs, fn kyc_info ->
          Map.get(kyc_info, :document_type) == affidavit_type and
          Map.get(kyc_info, :attachments, %{}) != %{}
        end)

        [
          ["text", entity_name],
          ["text", affidavit_type],
          check_list_action.(exists, if(exists, do: "Uploaded", else: "Not uploaded"))
        ]
      end)
    end)

    # Add property info row (application level)
    property_info_exists = case Map.get(application, :property_info, []) do
      [first | _] -> Map.get(first, :attachments, %{}) != %{}
      [] -> false
    end

    property_row = [
      ["text", "Application"],
      ["text", "Property Documents"],
      check_list_action.(property_info_exists, if(property_info_exists, do: "Uploaded", else: "Not uploaded"))
    ]

    table = ["table", ["Property Documents & Affidavits Status", [headers | rows ++ [property_row]]]]
    summary_tab = ["summary", "Summary", ["multi", [table], [class: "p-4"]]]

    # Property info tab (application level)
    property_info_tab = DashWeb.Components.Actions.PropertyInfoActionTemplate.property_info_action(application, user)

    # Affidavit tabs for each entity
    affidavit_tabs = sorted_entities
    |> Enum.map(fn entity ->
      entity_type_display = get_entity_type_display.(entity, application)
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
# Exempt from allowed_entity_types — shows all entity types.         #
######################################################################

document_checklist_action = fn application, user ->
  checklist_content = generate_document_checklist_tables.(application)

  checklist_components =
    case checklist_content do
      [type | _] when is_binary(type) -> [checklist_content]
      components when is_list(components) -> components
    end

  [
    ["document_checklist", "Document Status",
      ["multi", [
        ["text", "Required Documents by Applicant"],
        ["text", "Review which required documents are available or missing for each applicant."]
        | checklist_components
      ]]
    ]
  ]
end

######################################################################
#                    Lender Eligibility Checks                       #
# Exempt from allowed_entity_types routing (uses all sole props).    #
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
#              ACPL UBL Schedules A–E (FOS checklist)               #
# Mapped to real application data (same sources as BRE / lender).   #
######################################################################

# --- Shared extractors / helpers ---

loan_elig_money = fn
  %{amount: a} when is_number(a) -> a / 100.0
  %{"amount" => a} when is_number(a) -> a / 100.0
  n when is_number(n) -> n * 1.0
  _ -> 0.0
end

loan_elig_to_num = fn
  nil -> nil
  "" -> nil
  n when is_number(n) -> n * 1.0
  s when is_binary(s) ->
    cleaned = s |> String.trim() |> String.replace(~r/[,\s]/, "")
    case Float.parse(cleaned) do
      {n, _} -> n
      :error -> nil
    end
  _ -> nil
end

loan_elig_udf = fn record, key ->
  udfd = Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
  Map.get(udfd, key)
end

loan_elig_entities = fn application ->
  get_all_entities_unfiltered.(application)
end

loan_elig_loan_amount = fn application ->
  lr = Map.get(application, :loan_requirement) || %{}
  loan_elig_money.(Map.get(lr, :applied_loan_amount) || Map.get(lr, "applied_loan_amount"))
end

loan_elig_tenure_months = fn application ->
  lr = Map.get(application, :loan_requirement) || %{}
  loan_elig_to_num.(Map.get(lr, :applied_loan_tenure) || Map.get(lr, :tenure) || Map.get(lr, "applied_loan_tenure")) || 0.0
end

loan_elig_interest = fn application ->
  lr = Map.get(application, :loan_requirement) || %{}
  loan_elig_to_num.(
    Map.get(lr, :applied_loan_interest) ||
      Map.get(lr, :rate_of_interest) ||
      Map.get(lr, "applied_loan_interest")
  ) || 0.0
end

loan_elig_emi = fn application ->
  amount = loan_elig_loan_amount.(application)
  rate = loan_elig_interest.(application)
  tenure = loan_elig_tenure_months.(application)

  cond do
    amount <= 0 or tenure <= 0 -> 0.0
    rate <= 0 -> amount / tenure
    true -> calculate_emi.(amount, rate, tenure)
  end
end

loan_elig_business_infos = fn application ->
  Enum.flat_map(loan_elig_entities.(application), fn entity ->
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        Map.get(entity, :sole_proprietorship_business_info, []) || []

      %Dash.Companies.Company{} ->
        Map.get(entity, :company_business_info, []) || []

      %Dash.PartnershipFirms.PartnershipFirm{} ->
        Map.get(entity, :partnership_firm_business_info, []) || []

      _ ->
        []
    end
  end)
end

loan_elig_vintage_years = fn application ->
  loan_elig_business_infos.(application)
  |> Enum.map(fn bi -> loan_elig_to_num.(Map.get(bi, :years_in_business) || Map.get(bi, "years_in_business")) end)
  |> Enum.reject(&is_nil/1)
  |> case do
    [] -> nil
    vals -> Enum.max(vals)
  end
end

loan_elig_stability_years = fn application ->
  # Prefer CPV/verification verified_vintage (years; >15 treated as months)
  verifs =
    Enum.flat_map(loan_elig_entities.(application), fn entity ->
      field = get_verification_details_field.(entity)
      Map.get(entity, field, []) || []
    end)

  raw =
    Enum.find_value(verifs, fn vd ->
      type = to_string(Map.get(vd, :type_of_verification) || Map.get(vd, :place_of_verification) || "")
      vintage = loan_elig_to_num.(Map.get(vd, :verified_vintage) || Map.get(vd, "verified_vintage"))

      cond do
        is_nil(vintage) -> nil
        String.contains?(String.downcase(type), "business") -> vintage
        true -> vintage
      end
    end)

  lr = Map.get(application, :loan_requirement) || %{}
  fallback = loan_elig_to_num.(loan_elig_udf.(lr, "Business Stability (years)"))

  cond do
    is_number(raw) and raw > 15 -> raw / 12.0
    is_number(raw) -> raw
    is_number(fallback) -> fallback
    true -> nil
  end
end

loan_elig_catchment_km = fn application ->
  lr = Map.get(application, :loan_requirement) || %{}
  from_lr = loan_elig_to_num.(loan_elig_udf.(lr, "Catchment Distance (km)"))
  from_app = loan_elig_to_num.(loan_elig_udf.(application, "Catchment Distance (km)"))
  property = List.first(Map.get(application, :property_info, []) || [], %{})
  from_prop = loan_elig_to_num.(Map.get(property, :distance_from_branch) || Map.get(property, "distance_from_branch"))

  from_lr || from_app || from_prop
end

loan_elig_turnover = fn application ->
  loan_elig_business_infos.(application)
  |> Enum.map(fn bi -> loan_elig_to_num.(loan_elig_udf.(bi, "Assessed Annual Turnover")) end)
  |> Enum.reject(&is_nil/1)
  |> case do
    [] -> nil
    vals -> Enum.max(vals)
  end
end

loan_elig_credit_infos = fn application ->
  Enum.flat_map(loan_elig_entities.(application), fn entity ->
    case entity do
      %Dash.SoleProprietorships.SoleProprietorship{} ->
        Map.get(entity, :sole_proprietorship_credit_info, []) || []

      %Dash.Companies.Company{} ->
        Map.get(entity, :company_credit_info, []) || []

      %Dash.PartnershipFirms.PartnershipFirm{} ->
        Map.get(entity, :partnership_firm_credit_info, []) || []

      _ ->
        []
    end
  end)
end

loan_elig_cibil_score = fn application ->
  loan_elig_credit_infos.(application)
  |> Enum.map(fn ci -> loan_elig_to_num.(Map.get(ci, :credit_score) || Map.get(ci, "credit_score")) end)
  |> Enum.reject(&is_nil/1)
  |> List.first()
end

loan_elig_cmr = fn application ->
  loan_elig_credit_infos.(application)
  |> Enum.map(fn ci -> loan_elig_to_num.(loan_elig_udf.(ci, "CMR Rank (1-10)")) end)
  |> Enum.reject(&is_nil/1)
  |> List.first()
end

loan_elig_banking_analyses = fn application ->
  Enum.flat_map(loan_elig_entities.(application), fn entity ->
    fin_field = get_financial_info_field.(entity)
    fin = Map.get(entity, fin_field) || %{}
    ba_field = get_bank_accounts_field.(entity)
    accounts = Map.get(fin, ba_field, []) || []

    Enum.flat_map(accounts, fn acct ->
      case entity do
        %Dash.SoleProprietorships.SoleProprietorship{} ->
          Map.get(acct, :sole_proprietorship_banking_analysis, []) || []

        %Dash.Companies.Company{} ->
          Map.get(acct, :company_banking_analysis, []) || []

        %Dash.PartnershipFirms.PartnershipFirm{} ->
          Map.get(acct, :partnership_firm_banking_analysis, []) || []

        _ ->
          []
      end
    end)
  end)
end

loan_elig_abb = fn application ->
  loan_elig_banking_analyses.(application)
  |> Enum.map(fn an ->
    bal = Map.get(an, :average_bank_balance) || Map.get(an, "average_bank_balance")
    loan_elig_money.(bal)
  end)
  |> Enum.filter(fn v -> is_number(v) and v > 0 end)
  |> case do
    [] -> nil
    vals -> Enum.sum(vals) / length(vals)
  end
end

loan_elig_net_banking_credits = fn application ->
  loan_elig_banking_analyses.(application)
  |> Enum.reduce(0.0, fn an, acc ->
    credit =
      Map.get(an, :sole_proprietorship_banking_credit) ||
        Map.get(an, :company_banking_credit) ||
        Map.get(an, :partnership_firm_banking_credits) ||
        %{}

    total = loan_elig_money.(Map.get(credit, :total_credits) || Map.get(credit, "total_credits"))
    contra = loan_elig_money.(Map.get(credit, :contra_credits) || Map.get(credit, "contra_credits"))
    acc + (total - contra)
  end)
end

loan_elig_churn_pct = fn application ->
  turnover = loan_elig_turnover.(application)
  credits = loan_elig_net_banking_credits.(application)

  if is_number(turnover) and turnover > 0 and credits > 0 do
    credits / turnover * 100.0
  else
    nil
  end
end

loan_elig_monthly_obligations = fn application ->
  loan_elig_credit_infos.(application)
  |> Enum.flat_map(fn ci ->
    (Map.get(ci, :sole_proprietorship_existing_loans) || []) ++
      (Map.get(ci, :partnership_firm_existing_loans) || []) ++
      (Map.get(ci, :company_existing_loans) || []) ++
      (Map.get(ci, :existing_loans) || [])
  end)
  |> Enum.reduce(0.0, fn loan, acc ->
    obligated? = Map.get(loan, :obligated_for_foir) || Map.get(loan, "obligated_for_foir")
    include? =
      obligated? in [true, "true", "True", "Yes", "yes", 1, "1"] or is_nil(obligated?)

    if include? do
      emi =
        loan_elig_to_num.(
          Map.get(loan, :monthly_obligations) ||
            Map.get(loan, :emi) ||
            Map.get(loan, "monthly_obligations")
        ) || 0.0

      acc + emi
    else
      acc
    end
  end)
end

loan_elig_net_income = fn application ->
  Enum.reduce(Map.get(application, :sole_proprietorships, []) || [], 0.0, fn sp, acc ->
    acc + (loan_elig_to_num.(Map.get(sp, :declared_income)) || 0.0)
  end)
end

loan_elig_foir_pct = fn application ->
  income = loan_elig_net_income.(application)
  emi = loan_elig_emi.(application)
  obligations = loan_elig_monthly_obligations.(application)

  if income > 0 and emi > 0 do
    (obligations + emi) / income * 100.0
  else
    nil
  end
end

loan_elig_abb_emi_ratio = fn application ->
  abb = loan_elig_abb.(application)
  emi = loan_elig_emi.(application)

  if is_number(abb) and emi > 0 do
    abb / emi
  else
    nil
  end
end

# --- Pass/fail predicates ---

loan_elig_exposure_in = fn application, min_amt, max_amt ->
  amt = loan_elig_loan_amount.(application)
  amt > 0 and amt >= min_amt and amt <= max_amt
end

loan_elig_exposure_above_to = fn application, exclusive_min, max_amt ->
  amt = loan_elig_loan_amount.(application)
  amt > exclusive_min and amt <= max_amt
end

loan_elig_age_ok = fn application, min_age, max_at_maturity ->
  sps = Map.get(application, :sole_proprietorships, []) || []
  tenure_y = loan_elig_tenure_months.(application) / 12.0

  applicants =
    Enum.filter(sps, fn sp -> Map.get(sp, :applicant_type, "") == "Applicant" end)
    |> then(fn list -> if list == [], do: sps, else: list end)

  applicants != [] and
    Enum.all?(applicants, fn sp ->
      age_now = calculate_age.(Map.get(sp, :dob))
      age_now > 0 and age_now >= min_age and (age_now + tenure_y) <= max_at_maturity
    end)
end

loan_elig_vintage_ok = fn application, min_years ->
  case loan_elig_vintage_years.(application) do
    nil -> false
    y -> y >= min_years
  end
end

loan_elig_stability_ok = fn application, min_years ->
  case loan_elig_stability_years.(application) do
    nil -> false
    y -> y >= min_years
  end
end

loan_elig_catchment_ok = fn application, max_km ->
  case loan_elig_catchment_km.(application) do
    nil -> false
    km -> km <= max_km
  end
end

loan_elig_owned_premises_ok = fn application ->
  residence =
    loan_elig_udf.(application, "Residence Ownership Type") ||
      loan_elig_udf.(Map.get(application, :loan_requirement) || %{}, "Residence Ownership Type") ||
      ""

  business_owned =
    Enum.any?(loan_elig_business_infos.(application), fn bi ->
      type = safe_downcase.(Map.get(bi, :office_type) || Map.get(bi, "office_type") || "")
      type in ["own shop", "owned", "own", "ancestral", "self owned", "self-owned"]
    end)

  residence_owned = safe_downcase.(residence) in ["own house", "owned", "ancestral", "own"]

  business_owned or residence_owned
end

loan_elig_cibil_ok = fn application, min_score ->
  case loan_elig_cibil_score.(application) do
    nil -> false
    # NTC / no history
    score when score in [0.0, -1.0, 0, -1] -> true
    score -> score >= min_score
  end
end

loan_elig_cmr_ok = fn application, max_cmr ->
  case loan_elig_cmr.(application) do
    nil -> false
    cmr -> cmr <= max_cmr
  end
end

loan_elig_churn_ok = fn application, min_pct ->
  case loan_elig_churn_pct.(application) do
    nil -> false
    pct -> pct >= min_pct
  end
end

loan_elig_foir_ok = fn application, max_pct ->
  case loan_elig_foir_pct.(application) do
    nil -> false
    pct -> pct <= max_pct
  end
end

loan_elig_abb_emi_ok = fn application, min_ratio ->
  case loan_elig_abb_emi_ratio.(application) do
    nil -> false
    ratio -> ratio >= min_ratio
  end
end

loan_elig_turnover_ok = fn application, min_turnover ->
  case loan_elig_turnover.(application) do
    nil -> false
    t -> t >= min_turnover
  end
end

loan_elig_bank_statements_ok = fn application, min_months ->
  analyses =
    loan_elig_banking_analyses.(application)
    |> Enum.filter(fn an ->
      attachments = Map.get(an, :attachments) || Map.get(an, "attachments") || %{}
      attachments not in [nil, %{}, []]
    end)

  if analyses == [] do
    false
  else
    span_months =
      analyses
      |> Enum.map(fn an ->
        from = Map.get(an, :statement_from) || Map.get(an, "statement_from")
        to = Map.get(an, :statement_to) || Map.get(an, "statement_to")

        case {from, to} do
          {%Date{} = f, %Date{} = t} -> max(div(Date.diff(t, f), 30), 1)
          _ -> 1
        end
      end)
      |> Enum.sum()

    # Prefer date span; fall back to count of uploaded statement slots
    span_months >= min_months or length(analyses) >= min(min_months, 3)
  end
end

loan_elig_itr_financials_ok = fn application, min_years ->
  count =
    Enum.reduce(loan_elig_entities.(application), 0, fn entity, acc ->
      fin = Map.get(entity, get_financial_info_field.(entity)) || %{}
      itrs = Map.get(fin, get_itr_and_financials_field.(entity), []) || []

      with_docs =
        Enum.count(itrs, fn itr ->
          attachments = Map.get(itr, :attachments) || Map.get(itr, "attachments") || %{}
          attachments not in [nil, %{}, []]
        end)

      acc + with_docs
    end)

  count >= min_years
end

loan_elig_kyc_ok = fn application ->
  check_mandatory_kyc_documents.(application)
end

loan_elig_udyam_gst_ok = fn application ->
  entities = loan_elig_entities.(application)

  has_doc = fn doc_aliases ->
    Enum.any?(entities, fn entity ->
      kyc_field = get_kyc_info_field.(entity)
      docs = Map.get(entity, kyc_field, []) || []

      Enum.any?(docs, fn ki ->
        type = safe_downcase.(Map.get(ki, :document_type) || "")
        attachments = Map.get(ki, :attachments) || %{}
        type in doc_aliases and attachments not in [nil, %{}, []]
      end)
    end)
  end

  has_doc.(["udyam", "udhyam", "udyam msme certificate", "udhyam msme certificate"]) and
    has_doc.(["gst", "gstin", "gst certificate"])
end

loan_elig_not_rubber_ok = fn application ->
  Enum.all?(loan_elig_business_infos.(application), fn bi ->
    neg = to_string(loan_elig_udf.(bi, "Negative-List Activity*") || "")
    nature = to_string(Map.get(bi, :nature_of_business) || "")
    combined = safe_downcase.(neg <> " " <> nature)
    not String.contains?(combined, "rubber")
  end)
end

loan_elig_kerala_geo_ok = fn application ->
  channel = to_string((Map.get(application, :udfd) || %{})["Sourcing Channel"] || "")
  channel_ok = channel in ["Kerela", "Kerala"]

  state_ok =
    Enum.any?(loan_elig_entities.(application), fn entity ->
      addr = Map.get(entity, :current_address) || %{}
      state = safe_downcase.(Map.get(addr, :state) || "")
      String.contains?(state, "kerala")
    end)

  property = List.first(Map.get(application, :property_info, []) || [], %{})
  prop_state = safe_downcase.(Map.get(property, :state) || Map.get(property, :property_state) || "")
  prop_ok = String.contains?(prop_state, "kerala")

  channel_ok or state_ok or prop_ok
end

loan_elig_dst_sourcing_ok = fn application ->
  channel = to_string((Map.get(application, :udfd) || %{})["Sourcing Channel"] || "")
  channel == "DST"
end

loan_elig_dst_constitution_ok = fn application ->
  constitution = to_string((Map.get(application, :udfd) || %{})["Constitution"] || "")

  constitution in [
    "Proprietorship",
    "Self Employed Professional",
    "Self Employed professional",
    "Partnerships",
    "Limited Liability Partnerships",
    "Limited liability partnerships",
    # legacy Entity values
    "Sole Proprietorship",
    "Partnership Firm"
  ]
end

loan_elig_core_vintage_ok = fn application ->
  amt = loan_elig_loan_amount.(application)
  min_y = if amt > 2_000_000, do: 5, else: 3
  loan_elig_vintage_ok.(application, min_y)
end

loan_elig_core_foir_ok = fn application ->
  amt = loan_elig_loan_amount.(application)
  max_pct = if amt > 2_000_000, do: 60, else: 65
  loan_elig_foir_ok.(application, max_pct)
end

loan_elig_core_abb_emi_ok = fn application ->
  amt = loan_elig_loan_amount.(application)
  min_ratio = if amt > 2_000_000, do: 1.5, else: 1.3
  loan_elig_abb_emi_ok.(application, min_ratio)
end

loan_elig_kerala_abb_emi_ok = fn application ->
  amt = loan_elig_loan_amount.(application)
  min_ratio = if amt > 5_000_000, do: 1.5, else: 1.2
  loan_elig_abb_emi_ok.(application, min_ratio)
end

loan_elig_kerala_catchment_ok = fn application ->
  amt = loan_elig_loan_amount.(application)
  max_km = if amt > 5_000_000, do: 75, else: 50
  loan_elig_catchment_ok.(application, max_km)
end

loan_elig_kerala_stability_ok = fn application ->
  amt = loan_elig_loan_amount.(application)
  min_years = if amt > 2_000_000, do: 3, else: 2
  loan_elig_stability_ok.(application, min_years)
end

loan_elig_dst_vintage_tenure_ok = fn application ->
  vintage = loan_elig_vintage_years.(application)
  tenure = loan_elig_tenure_months.(application)
  amount = loan_elig_loan_amount.(application)

  cond do
    is_nil(vintage) or vintage < 1 -> false
    tenure > 0 and tenure > vintage * 12 -> false
    # Soft cap: ~₹5L per year of vintage, hard-capped at ₹10L band
    amount > min(vintage * 500_000, 1_000_000) -> false
    true -> true
  end
end

# --- Schedule A — National Retail UBL ₹3–5L ---
product1_checklist_action = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(loan_elig_exposure_in.(application, 300_000, 500_000), "Exposure ₹3 lakh to ₹5 lakh"),
      check_list_action.(loan_elig_age_ok.(application, 25, 65), "Applicant age 25–65 at facility expiry"),
      check_list_action.(loan_elig_vintage_ok.(application, 3), "Business vintage ≥ 3 years"),
      check_list_action.(loan_elig_stability_ok.(application, 2), "Business stability ≥ 2 years"),
      check_list_action.(loan_elig_catchment_ok.(application, 50), "Catchment ≤ 50 km of ACPL"),
      check_list_action.(loan_elig_owned_premises_ok.(application), "Residence or business place owned/ancestral"),
      check_list_action.(loan_elig_cibil_ok.(application, 650), "CIBIL ≥ 650 or 0/-1"),
      check_list_action.(loan_elig_cmr_ok.(application, 6), "CMR ≤ 6"),
      check_list_action.(loan_elig_churn_ok.(application, 60), "Banking churn ≥ 60% of turnover"),
      check_list_action.(loan_elig_foir_ok.(application, 65), "FOIR ≤ 65% (GTP)"),
      check_list_action.(loan_elig_abb_emi_ok.(application, 1.0), "ABB/EMI ≥ 1.0 (GTP)"),
      check_list_action.(loan_elig_bank_statements_ok.(application, 12), "Latest 12 months bank statements"),
      check_list_action.(loan_elig_kyc_ok.(application), "KYC / PAN complete for applicants")
    ],
    [class: "space-y-1"]
  ]
end

# --- Schedule B — National Retail UBL above ₹5–10L ---
product2_checklist_action = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(loan_elig_exposure_above_to.(application, 500_000, 1_000_000), "Exposure above ₹5 lakh to ₹10 lakh"),
      check_list_action.(loan_elig_age_ok.(application, 25, 65), "Applicant age 25–65 at facility expiry"),
      check_list_action.(loan_elig_vintage_ok.(application, 3), "Business vintage ≥ 3 years"),
      check_list_action.(loan_elig_catchment_ok.(application, 100), "Catchment ≤ 100 km"),
      check_list_action.(loan_elig_owned_premises_ok.(application), "Residence or business place owned/ancestral"),
      check_list_action.(loan_elig_turnover_ok.(application, 15_000_000), "Turnover ≥ ₹1.5 Cr (Mfg/Trading/Services)"),
      check_list_action.(loan_elig_cibil_ok.(application, 650), "CIBIL ≥ 650 or 0/-1"),
      check_list_action.(loan_elig_foir_ok.(application, 65), "FOIR ≤ 65% (GTP)"),
      check_list_action.(loan_elig_abb_emi_ok.(application, 1.3), "ABB/EMI ≥ 1.3 (GTP)"),
      check_list_action.(loan_elig_bank_statements_ok.(application, 12), "Latest 12 months bank statements"),
      check_list_action.(loan_elig_itr_financials_ok.(application, 2), "Last 2 years audited financials"),
      check_list_action.(loan_elig_itr_financials_ok.(application, 2), "Last 2 years ITRs"),
      check_list_action.(loan_elig_kyc_ok.(application), "KYC documents complete for all applicants")
    ],
    [class: "space-y-1"]
  ]
end

# --- Schedule C — Core UBL ---
product3_checklist_action = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(loan_elig_exposure_above_to.(application, 1_000_000, 10_000_000), "Exposure above ₹10 lakh up to ₹100 lakh"),
      check_list_action.(loan_elig_age_ok.(application, 25, 60), "Applicant age 25–60 at facility expiry"),
      check_list_action.(loan_elig_core_vintage_ok.(application), "Vintage ≥ 3y (≤₹20L) or ≥ 5y (>₹20L)"),
      check_list_action.(loan_elig_catchment_ok.(application, 100), "Catchment ≤ 100 km"),
      check_list_action.(loan_elig_owned_premises_ok.(application), "Residence or business place owned/ancestral"),
      check_list_action.(loan_elig_cibil_ok.(application, 680), "CIBIL ≥ 680 or 0/-1"),
      check_list_action.(loan_elig_cmr_ok.(application, 7), "CMR ≤ 7"),
      check_list_action.(loan_elig_churn_ok.(application, 80), "Banking churn ≥ 80%"),
      check_list_action.(loan_elig_core_foir_ok.(application), "FOIR ≤ 65%/60% by amount (GTP)"),
      check_list_action.(loan_elig_core_abb_emi_ok.(application), "ABB/EMI ≥ 1.3/1.5 by amount (GTP)"),
      check_list_action.(loan_elig_bank_statements_ok.(application, 12), "Latest 12 months bank statements"),
      check_list_action.(loan_elig_itr_financials_ok.(application, 2), "Last 2 years audited financials + ITR"),
      check_list_action.(loan_elig_kyc_ok.(application), "KYC documents complete for all applicants")
    ],
    [class: "space-y-1"]
  ]
end

# --- Schedule D — Kerala UBL ₹10–100L ---
product4_checklist_action = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(
        loan_elig_kerala_geo_ok.(application) and loan_elig_exposure_in.(application, 1_000_000, 10_000_000),
        "Kerala geography; exposure ₹10–100 lakh"
      ),
      check_list_action.(loan_elig_age_ok.(application, 25, 60), "Applicant age 25–60 at facility expiry"),
      check_list_action.(loan_elig_core_vintage_ok.(application), "Business vintage ≥ 3y (≤₹20L) or ≥ 5y (>₹20L)"),
      check_list_action.(loan_elig_kerala_stability_ok.(application), "Business stability ≥ 2y (≤₹20L) or ≥ 3y (>₹20L)"),
      check_list_action.(loan_elig_kerala_catchment_ok.(application), "Catchment ≤ 50 km (≤₹50L) or ≤ 75 km (>₹50L)"),
      check_list_action.(loan_elig_owned_premises_ok.(application), "Residence or business place owned/ancestral"),
      check_list_action.(loan_elig_turnover_ok.(application, 60_000_000), "Turnover ≥ ₹6 Cr (Mfg/Trading/Services)"),
      check_list_action.(loan_elig_cibil_ok.(application, 650), "CIBIL ≥ 650 or 0/-1"),
      check_list_action.(loan_elig_cmr_ok.(application, 6), "CMR ≤ 6"),
      check_list_action.(loan_elig_churn_ok.(application, 60), "Banking churn ≥ 60% of turnover"),
      check_list_action.(loan_elig_foir_ok.(application, 65), "FOIR ≤ 65%"),
      check_list_action.(loan_elig_kerala_abb_emi_ok.(application), "ABB/EMI ≥ 1.2 (≤₹50L) or ≥ 1.5 (>₹50L)"),
      check_list_action.(loan_elig_not_rubber_ok.(application), "Not rubber-related business"),
      check_list_action.(loan_elig_bank_statements_ok.(application, 12), "Latest 12 months bank statements"),
      check_list_action.(loan_elig_itr_financials_ok.(application, 2), "Last 2 years audited financials + ITR"),
      ["text", "Detailed Kerala DPD, repayment-track, cheque/ECS and BKP evidence checks run in Credit Assessment."],
      check_list_action.(loan_elig_kyc_ok.(application), "KYC documents complete for all applicants")
    ],
    [class: "space-y-1"]
  ]
end

# --- Schedule E — DST UBL ₹2–10L ---
product5_checklist_action = fn application, _user ->
  [
    "multi",
    [
      check_list_action.(
        loan_elig_dst_sourcing_ok.(application) and loan_elig_exposure_in.(application, 200_000, 1_000_000),
        "DST sourcing; exposure ₹2–10 lakh"
      ),
      check_list_action.(loan_elig_dst_constitution_ok.(application), "Constitution: Proprietorship / Partnership / SEP only"),
      check_list_action.(loan_elig_age_ok.(application, 25, 65), "Applicant age 25–65 at facility expiry"),
      check_list_action.(loan_elig_catchment_ok.(application, 35), "Catchment ≤ 35 km"),
      check_list_action.(loan_elig_cibil_ok.(application, 680), "CIBIL ≥ 680 or 0/-1"),
      check_list_action.(loan_elig_cmr_ok.(application, 7), "CMR ≤ 7"),
      check_list_action.(loan_elig_foir_ok.(application, 75), "FOIR ≤ 75% (GTP)"),
      check_list_action.(loan_elig_abb_emi_ok.(application, 1.5), "ABB/EMI ≥ 1.5"),
      check_list_action.(loan_elig_dst_vintage_tenure_ok.(application), "Vintage-linked loan/tenure cap met"),
      check_list_action.(loan_elig_bank_statements_ok.(application, 6), "Latest 6 months bank statements"),
      check_list_action.(loan_elig_udyam_gst_ok.(application), "Udyam and GST registration"),
      check_list_action.(loan_elig_kyc_ok.(application), "KYC documents complete for all applicants")
    ],
    [class: "space-y-1"]
  ]
end

# Side-by-side comparison — ACPL UBL Schedules A–E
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
              ["text", "Schedule A — National Retail UBL ₹3–5L", [class: "font-semibold mb-1"]],
              product1_checklist_action.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Schedule B — National Retail UBL above ₹5–10L", [class: "font-semibold mb-1"]],
              product2_checklist_action.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Schedule C — Core UBL", [class: "font-semibold mb-1"]],
              product3_checklist_action.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Schedule D — Kerala UBL ₹10–100L", [class: "font-semibold mb-1"]],
              product4_checklist_action.(application, user)
            ],
            [class: "space-y-2"]
          ],
          [
            "multi",
            [
              ["text", "Schedule E — DST UBL ₹2–10L", [class: "font-semibold mb-1"]],
              product5_checklist_action.(application, user)
            ],
            [class: "space-y-2"]
          ],
        ],
        [class: "grid grid-cols-1 xl:grid-cols-2 gap-4"]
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
    merged_kyc_kyb_action.(application, user) ++                # Documents + PAN/Aadhar linkage and KYC/KYB verification
    [["digilocker_onboarding", "DigiLocker Onboarding", digilocker_onboarding_action.(application, user)]] ++
    bank_accounts_action.(application, user) ++                 # Bank Accounts + Banking Analysis
    verification_details_action.(application, user) ++          # Unified
    itr_financials_action.(application, user) ++                # Split - ITR
    itr_ocr_pull_action.(application, user) ++                  # ITR OCR Pull (Signzy DAG)
    gstr_ocr_action.(application, user) ++                      # GSTR Analytics OCR (Signzy DAG)
    other_income_expenses_action.(application, user) ++         # Split - Other Income
    document_checklist_action.(application, user) ++            # Document Checklist
    loan_eligibility_action.(application, user)              # Loan Eligibility
end
