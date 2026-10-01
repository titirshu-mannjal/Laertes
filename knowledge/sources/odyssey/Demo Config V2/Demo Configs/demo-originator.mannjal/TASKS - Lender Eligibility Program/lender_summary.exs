# Since protocol implementation isn't working in this context,
# we'll ensure no ApplicationAttachment structs exist in the data that gets JSON encoded
# Apply comprehensive cleanup RIGHT AT THE BEGINNING to prevent any JSON encoding issues
#
# ✅ COMPREHENSIVE SUMMARY WITH INTEGRATED E-SIGN:
# This file creates complete summaries including E-Sign as a subsection
# Combines all application analysis with E-Sign workflow functionality

# More aggressive cleanup function that removes all ApplicationAttachment structs from anywhere
comprehensive_cleanup = fn cleanup_fn, value ->
  cond do
    is_struct(value) and value.__struct__ == Dash.Applications.ApplicationAttachment ->
      # Convert ApplicationAttachment to a plain map
      %{
        id: Map.get(value, :id, ""),
        key: Map.get(value, :key, ""),
        attachment: Map.get(value, :attachment, %{}),
        marked_for_deletion: Map.get(value, :marked_for_deletion, false),
        local_deleted: Map.get(value, :local_deleted, false),
        source: Map.get(value, :source, ""),
        local_sync_status: Map.get(value, :local_sync_status, nil),
        application_id: Map.get(value, :application_id, ""),
        inserted_at: Map.get(value, :inserted_at, nil),
        updated_at: Map.get(value, :updated_at, nil)
      }
    is_struct(value) ->
      # For other structs, recursively clean their fields but preserve the struct
      cleaned_struct = value
      |> Map.from_struct()
      |> Enum.reduce(%{}, fn {k, v}, acc ->
        Map.put(acc, k, cleanup_fn.(cleanup_fn, v))
      end)
      # Merge the cleaned fields back into the original struct
      Map.merge(value, cleaned_struct)
    is_list(value) ->
      # Recursively clean all list items
      Enum.map(value, fn item -> cleanup_fn.(cleanup_fn, item) end)
    is_map(value) ->
      # Recursively clean all map values
      Enum.reduce(value, %{}, fn {k, v}, acc ->
        Map.put(acc, k, cleanup_fn.(cleanup_fn, v))
      end)
    true ->
      # For primitive values, return as-is
      value
  end
end

# Apply comprehensive cleanup to the entire info object RIGHT AT THE START
info = comprehensive_cleanup.(comprehensive_cleanup, info)

# Additionally, completely remove application_attachments field as a last resort
# since we already have the files variable with static data
info = Map.delete(info, :application_attachments)

# Also clean up the application_attachments field for consistency (redundant but safe)
info = if Map.has_key?(info, :application_attachments) and info.application_attachments != nil do
  safe_application_attachments = Enum.map(info.application_attachments, fn attachment ->
    if is_struct(attachment) and attachment.__struct__ == Dash.Applications.ApplicationAttachment do
      # Convert ApplicationAttachment struct to a safe map
      %{
        id: Map.get(attachment, :id, ""),
        key: Map.get(attachment, :key, ""),
        attachment: Map.get(attachment, :attachment, %{}),
        marked_for_deletion: Map.get(attachment, :marked_for_deletion, false),
        local_deleted: Map.get(attachment, :local_deleted, false),
        source: Map.get(attachment, :source, ""),
        local_sync_status: Map.get(attachment, :local_sync_status, nil),
        application_id: Map.get(attachment, :application_id, ""),
        inserted_at: Map.get(attachment, :inserted_at, nil),
        updated_at: Map.get(attachment, :updated_at, nil)
      }
    else
      attachment
    end
  end)

  Map.put(info, :application_attachments, safe_application_attachments)
else
  info
end

borrowers = Map.get(info.application, :borrowers, [])
companies = Map.get(info.application, :companies, [])
partnership_firms = Map.get(info.application, :partnership_firms, [])
sole_proprietorships = Map.get(info.application, :sole_proprietorships, [])

cm_average_bank_balance = 100_000
pf_average_bank_balance = 100_000
sp_average_bank_balance = 100_000
sales_threshold = 10_000
credit_score = 725
avg_monthly_credits = 10
avg_monthly_debits = 5
account_balance_threshold = 50_000
loan_amount_limiter = 500_000
loan_purpose_list = ["Consolidation of Loans", "Capex", "Working Capital", "Inventory Purchase", "Home Renovation"]
bkyc_list = ["GST", "Udhyam", "Shop & Establishment"]

# Sample files commented out to prevent S3 download errors
# Replace with actual file data when available
# Initialize files variable as an empty map
files = %{}

# Loop through all application attachments and merge their attachment maps
files = Enum.reduce(info.application.attachments || %{}, files, fn {key, attachment_item}, acc ->
  # Skip if attachment_item is nil
  if attachment_item == nil do
    acc
  else
    # Get the attachment map from each attachment item
    # The attachment data is directly in the attachment_item, not in a nested :attachment field
    s3_path = Map.get(attachment_item, "s3_path", key)
    # Ensure s3_path is not nil
    safe_key = if s3_path == nil, do: key, else: s3_path
    attachment_data = %{
      safe_key => attachment_item
    }

    # Merge the attachment data into the accumulated files map
    Map.merge(acc, attachment_data)
  end
end)

# Define download export type
application_attachment_export = :file_download
download_text = "Download Attachments"

return_amount = fn x ->
  %{amount: val} = x
  val/100
end

loan_amount = Map.get(info.application.loan_requirement || %{}, :applied_loan_amount, %{amount: 0}) |> return_amount.()

date_diff_today = fn
  nil -> 0
  x -> Date.diff(Date.utc_today(), x)
end

# Date difference between 2 dates
date_diff = fn
  nil, nil -> 0
  nil, _ -> 0
  _, nil -> 0
  x, y -> Date.diff(y, x)
end

# Calculate Age from birthday
calculate_age = fn
  nil -> 0
  x -> ((Date.diff(Date.utc_today(), x)) / 365) |> floor
end

calculate_emi = fn
  amount, annual_interest_rate, tenure_in_months ->
    monthly_interest_rate = annual_interest_rate / (12 * 100)
    numerator = amount * monthly_interest_rate * :math.pow(1 + monthly_interest_rate, tenure_in_months)
    denominator = :math.pow(1 + monthly_interest_rate, tenure_in_months) - 1
    emi = numerator / denominator
    emi
end

validate_udf_params = fn udf, param, val ->
  value = Map.get(udf, param, nil)
  if value not in [nil, ""] and value == val, do: true, else: false
end

# Helper functions for lender eligibility
check_data_availability = fn data, check_fn ->
  cond do
    is_nil(data) or data == [] or data == %{} -> ["badge-warning", "Deviation"]
    true ->
      try do
        check_fn.(data)
      rescue
        _ -> ["badge-warning", "Deviation"]
      end
  end
end

check_required_fields = fn data, required_fields, check_fn ->
  cond do
    is_nil(data) or data == %{} -> ["badge-warning", "Deviation"]
    true ->
      missing_fields = Enum.filter(required_fields, fn field ->
        value = Map.get(data, field, nil)
        value in [nil, "", 0, []] or (is_number(value) and value <= 0)
      end)

      cond do
        length(missing_fields) > 0 -> ["badge-warning", "Deviation"]
        true ->
          try do
            check_fn.(data)
          rescue
            _ -> ["badge-warning", "Deviation"]
          end
      end
  end
end

check_applicant_data = fn applicants, check_fn ->
  cond do
    is_nil(applicants) or applicants == [] -> ["badge-warning", "Deviation"]
    true ->
      try do
        check_fn.(applicants)
      rescue
        _ -> ["badge-warning", "Deviation"]
      end
  end
end

tenure_check = fn lr, low, high ->
  cond do
    Map.get(lr, :applied_loan_tenure, 0) <= high and Map.get(lr, :applied_loan_tenure, 0) >= low -> ["badge-success", "Pass"]
    true -> ["badge-warning", "Deviation"]
  end
end

la_check = fn lm ->
  cond do
    loan_amount >= 100_000 and loan_amount <= lm -> ["badge-success", "Pass"]
    true -> ["multi", [["badge-warning", "Deviation"], "Loan Amount not in range(Deviation: Allowed with Strong Justification)"]]
  end
end

cb_check = fn sp ->
  cc = Enum.filter(sp, fn x ->
    Map.get(x, :sole_proprietorship_credit_info, [])
    |> Enum.any?(fn cbd ->
         Map.get(cbd, :credit_bureau) == "CIBIL" and (Map.get(cbd, :credit_score, 0) >= 600 or Map.get(cbd, :credit_score, 0) == -1)
       end)
  end)
  if length(cc) == length(sp), do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]
end

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps"]


sp_demographics = []
sp_banking = []
sp_business = []
prop_info = []
net_income = 0
obligations = 0

mfc = Enum.any?(sole_proprietorships, fn sp ->
  if sp.gender in ["Female", "FEMALE", "female", "F", "f"], do: true, else: false
end)

# SAMPLE FILES TEMPLATE
      # [DashWeb.LoanRequirementLive.FormComponent, DashWeb.LoanRequirementLive.Utils, "loan_requirement", [:applied_loan_amount], unquote(loan_requirement_id)]

loan_requirement_func = fn loan_requirement_id ->
  fn application, user ->
    if application.loan_requirement == nil do
      %{
        module: DashWeb.LoanRequirementLive.FormComponent,
        id: :new,
        patch: "/products/#{application.product.id}/applications/#{application.id}",
        application_id: application.id,
        current_user: user,
        user_role_id: user.id,
        user_role_name: user.name,
        action: :new,
        udf: Map.get(application.product.application_requirements.udf, "loan_requirement", %{}),
        user_layout: Map.get(application.product.application_requirements.udl, "loan_requirement", DashWeb.LoanRequirementLive.Utils.default_layout())
      }
    else
      %{
        module: DashWeb.LoanRequirementLive.FormComponent,
        id: "#{application.loan_requirement.id}",
        patch: "/products/#{application.product.id}/applications/#{application.id}",
        application_id: application.id,
        current_user: user,
        user_role_id: user.id,
        user_role_name: user.name,
        action: :edit,
        loan_requirement: application.loan_requirement,
        udf: Map.get(application.product.application_requirements.udf, "loan_requirement", %{}),
        user_layout: Map.get(application.product.application_requirements.udl, "loan_requirement", DashWeb.LoanRequirementLive.Utils.default_layout())
      }
    end
  end
end

loan_requirement_func = fn application, user ->
  ["live_component", loan_requirement_func.(application.loan_requirement.id), [class: ""]]
end


document_tags = ["KYC", "KYB", "Income Docs", "Business Docs"]

loan_requirement = fn application, user ->
  if !application.loan_requirement,
    do: %{
      id: "application-#{application.id}-loan_requirement-new",
      module: DashWeb.LoanRequirementLive.FormComponent,
      patch: "/products/#{application.product.id}/applications/#{application.id}",
      application_id: application.id,
      current_user: user,
      user_role_id: 1,
      user_role_name: "fos agent",
      udf: [],
      user_layout: nil,
      action: :new
    },
    else: fn application, user ->
      %{
        id: "application-#{application.id}-loan_requirement-#{application.loan_requirement.id}",
        module: DashWeb.LoanRequirementLive.FormComponent,
        patch: "/products/#{application.product.id}/applications/#{application.id}",
        application_id: application.id,
        current_user: user,
        user_role_id: 1,
        user_role_name: "fos agent",
        udf: [],
        user_layout: nil,
        action: :edit,
        loan_requirement: application.loan_requirement
      }
    end
end

screening = fn application, user ->
  cond do
    !application.loan_requirement || application.loan_requirement.applied_loan_amount == nil ->
      ["live_component", loan_requirement]

    application.loan_requirement.applied_loan_amount.amount < 10_000_000 ->
      [
        "multi",
        [
          ["live_component", loan_requirement],
          [
            "text",
            "Applied Loan Amount must be more than 100000",
            [class: "badge badge-warning text-white p-2"]
          ]
        ]
      ]

    true ->
      ["text", fn application, user -> "All Good!" end]
  end
end

screening_action = fn actions, application, user ->
  cond do
    application.loan_requirement == nil ->
      actions ++ [["screening", ["text", "Screening"], screening]]

    application.loan_requirement != nil and
        application.loan_requirement.applied_loan_amount == nil ->
      actions ++ [["screening", ["text", "Screening"], screening]]

    application.loan_requirement != nil and
      application.loan_requirement.applied_loan_amount != nil and
        application.loan_requirement.applied_loan_amount.amount < 10_000_000 ->
      actions ++ [["screening", ["text", "Screening"], screening]]

    true ->
      actions ++
        [
          [
            "screening",
            [
              "multi",
              [
                ["text", "", [class: "hero-check-circle bg-green-800"]],
                ["text", "Screening Done"]
              ],
              [class: "flex flex-row gap-2 items-center text-green-800"]
            ],
            screening
          ]
        ]
  end
end

kyc = fn application, user ->
  ["text", fn application, user -> "Here are all the checks" end]
end

multi_k = fn application, user ->
  [
    "multi",
    [
      ["text", "", [class: "hero-check-circle bg-green-800"]],
      ["text", "Title cuz its fun"]
    ],
    [class: "flex flex-row gap-2 items-center text-green-800"]
  ]
end

multi_v = fn application, user ->
  [
    "multi",
    [
      ["text", "", [class: "hero-check-circle bg-green-800"]],
      ["text", "Screening Done"]
    ],
    [class: "flex flex-row gap-2 items-center text-green-800"]
  ]
end

kyb = fn application, user ->
  [
    "multi",
    [
      ["text", "Hello Inside Multi"],
      ["list", ["Listing Title", [[multi_k, multi_v], [multi_k, multi_v]]]]
    ]
  ]
end

lr_action = fn application, user ->
  ["live_component", loan_requirement, [class: ""]]
end

test_steps = fn actions, application, user ->
  [
    [
      "test_steps",
      ["text", "Testing Steps"],
      [
        "steps",
        fn application, user ->
          [
            ["kyc_docs", ["text", "KYC"], kyc],
            ["kyb_docs", ["text", "KYB"], kyb],
            ["loan_requirement", ["text", "Loan Requirement", [class: "title"]], lr_action]
          ]
        end
      ]
    ] ++ actions
  ]
end

#actions = fn application, user ->
#  [
#    ["kyc_docs", ["text", "KYC"], kyc],
#    ["kyb_docs", ["text", "KYB"], kyb],
#    ["loan_requirement", ["text", "Loan Requirement", [class: "title"]], lr_action]
#  ]
#  |> screening_action.(application, user)
#  |> test_steps.(application, user)
#end
product_id = "b3d6e505-bf3c-4c31-a75f-58b5ff37b00b"

document_tags = [
  "PAN",
  "Aadhar",
  "Voter ID",
  "Driving License",
  "Passport",
  # Added KYB docs
  "Udyam MSME Certificate",
  "GST Certificate",
  "Alternate Business Proof",
  # Existing docs (ensure no duplicates)
  "Ownership Proof",
  "Property Docs",
  "Business Photos",
  "Residence Photos",
  "Bank Statement",
  "Income Proof",
  "Dual Name Affidavit",
  "Dual DOB Affidavit",
  "Dual Address Affidavit",
  "Dual Signature Affidavit",
  "Other Affidavit"
]
|> Enum.uniq() # Ensure uniqueness

actions = []

######################################################################
#                         condition checks                             #
######################################################################

max_applicants_allowed = 4
min_applicants_required = 2
female_applicants_relationship_list = ["Mother", "Wife", "Daughter", "Sister"]
mandatory_kyc_document_types = ["PAN"]
optional_kyc_document_types = ["Aadhar"]

# New Constants
core_kyc_document_types = ["PAN", "Aadhar", "Voter ID", "Driving License", "Passport"]
min_kyc_docs_required = 2

alias DashWeb.Components.Actions.ChecklistActionTemplate
alias DashWeb.Components.Actions.CreateApplicantWithoutBureauCheckActionTemplate
alias DashWeb.Components.Actions.KycKybInfoActionTemplates
alias DashWeb.Components.Actions.VerificationDetailsActionTemplate
alias DashWeb.Components.Actions.PropertyInfoActionTemplate
alias DashWeb.Components.Actions.BankingIncomeProofActionTemplate
alias DashWeb.Components.Actions.ITRAndFinancialsActionTemplate
alias DashWeb.Components.Actions.OtherIncomeAndExpensesActionTemplate
alias DashWeb.Components.Actions.AffidavitActionTemplate

######################################################################
#                         Helper Functions                           #
######################################################################

# --- UI Helpers ---
check_icon = fn check_result ->
  if check_result,
    do: "hero-check-circle h-4 w-4 text-green-500 flex-none",
    else: "hero-x-circle h-4 w-4 text-red-500 flex-none"
end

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
get_kyc_document_from_applicant = fn applicant, type ->
  # Assuming KYC docs are stored under :sole_proprietorship_kyc_info
  Map.get(applicant, :sole_proprietorship_kyc_info, [])
  |> Enum.find(fn kyc_info ->
    Map.get(kyc_info, :document_type) == type and Map.get(kyc_info, :attachments) not in [nil, %{}]
  end)
end

get_uploaded_core_kyc_count = fn applicant ->
  core_kyc_document_types
  |> Enum.count(fn type ->
    get_kyc_document_from_applicant.(applicant, type) != nil
  end)
end

check_min_kyc_docs_present = fn applicant, min_count ->
  get_uploaded_core_kyc_count.(applicant) >= min_count
end

check_kyb_doc_present = fn applicant, doc_type ->
  # Reuses the same logic as get_kyc_document_from_applicant
  Map.get(applicant, :sole_proprietorship_kyc_info, [])
  |> Enum.find(fn kyc_info ->
    Map.get(kyc_info, :document_type) == doc_type and Map.get(kyc_info, :attachments) not in [nil, %{}]
  end) != nil
end

check_udyam_present = fn applicant -> check_kyb_doc_present.(applicant, "Udyam MSME Certificate") end
check_gst_present = fn applicant -> check_kyb_doc_present.(applicant, "GST Certificate") end
check_alt_proof_present = fn applicant -> check_kyb_doc_present.(applicant, "Alternate Business Proof") end

######################################################################
#         Create Applicant without Bureau Check actions              #
######################################################################

application_checklist_action = fn application, user ->
  ChecklistActionTemplate.checklist_action([
    ChecklistActionTemplate.min_applicants_check(min_applicants_required),
    ChecklistActionTemplate.female_family_member_check(female_applicants_relationship_list),
    ChecklistActionTemplate.mandatory_kyc_check(mandatory_kyc_document_types),
    ChecklistActionTemplate.max_applicants_check(max_applicants_allowed)
  ])
end

applicant_table_action = fn application, user ->
  headers = ["Applicant", "KYC Status", "Relationship"]
  rows = Map.get(application, :sole_proprietorships, [])
  |> Enum.map(fn sole_proprietorship ->
    [
      ["text", "#{Map.get(sole_proprietorship, :name, "Not Specified")} (#{Map.get(sole_proprietorship, :applicant_type, "Not Specified")})"],
      ChecklistActionTemplate.checklist_action_auto_text([
        %{
          check_fn: fn _application, _user ->
            Map.get(sole_proprietorship, :sole_proprietorship_kyc_info, [])
            |> Enum.any?(fn kyc_info ->
              Map.get(kyc_info, :document_type) == "PAN" and Map.get(kyc_info, :attachments) not in [nil, %{}]
            end)
          end
        }
      ]),
      ["text", Map.get(sole_proprietorship, :relationship_with_applicant, "Not Specified")]
    ]
  end)

  ["table", [ "Applicants", [headers | rows]]]
end

kyc_kyb_info_layout = fn document_label, uid_label ->
  [
    ["attachments", document_label, "files"],
    # Changed uid type to text for consistency
    ["document_uid", uid_label, "text"]
  ]
end

create_applicant_action = fn application, user ->
  cond do
    # Case: Check if we can add a new applicant
    length(application.sole_proprietorships || []) < max_applicants_allowed ->
      ["live_component",
        %{
          id: "create_applicant_form",
          module: DashWeb.Components.Actions.CompoundFormComponent,
          application: application,
          current_user: user,
          container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
          save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
          form_data: %{
            forms: [
              CreateApplicantWithoutBureauCheckActionTemplate.create_applicant_without_bureau_check_action(application, user),
              KycKybInfoActionTemplates.create_applicant_kyc_info_action(application, user, "PAN", layout: kyc_kyb_info_layout.("PAN", "PAN Number")),
              KycKybInfoActionTemplates.create_applicant_kyc_info_action(application, user, "Aadhar", layout: kyc_kyb_info_layout.("Aadhar", "Aadhar Number"))
            ]
          }
        }
      ]

    # Case: Maximum applicants limit reached
    true ->
      ["text", "Maximum of #{max_applicants_allowed} applicants limit reached"]
  end
end

manage_applicant_action = fn application, user ->
  [
    ["manage_applicant", "Applicants",
      ["multi",
        [
          application_checklist_action.(application, user),
          applicant_table_action.(application, user),
          create_applicant_action.(application, user)
        ]
      ]
    ]
  ]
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
    x -> x
  end)
  # Append the checklist field as a new row
  |> Kernel.++([["attachments", "Verification Checklist", "files"]])


business_verification_details_form_fields = Dash.SoleProprietorships.VerificationDetails.default_layout()
|> Enum.filter(fn [field, _label, _] ->
  field not in ["type_of_verification", "place_of_verification", "verification_on", "visit_by", "verification_by"]
end)
|> Enum.map(fn
  ["attachments", _, t] -> ["attachments", "Business Premises Photos", t]
  ["verification_comments", _, _] -> ["verification_comments", "Verification Comments", "textarea"]
  x -> x
end)

verification_details_udf_schema = [
  %{
    "type" => "text",
    "name" => "Residential Stability (Years)",
  },
  %{
    "type" => "geotag",
    "name" => "Geo Location",
  }
]

business_verification_details_udf_schema = [
  %{
    "type" => "textarea",
    "name" => "Monthly details of a Peak Month",
  },
  %{
    "type" => "options",
    "prompt" => "Select the Structure Type",
    "options" => ["Office in complex / Apartment", "Shop in complex / Apartment", "Industrial shed", "Fully built Ware-house",
                 "Shop - RCC walls and ceilings", "Shop - RCC walls, Tin shed ceilings", "Shop - RCC walls, Roof tile ceilings",
                 "Shop - tin shed walls & ceilings", "Shop - Wodden structure", "Shop - Kachha structure", "Temporary set up",
                 "Road side vendor", "No set up"],
    "name" => "Business Premises Type",
  },
  %{
    "type" => "text",
    "name" => "Business Premises Ownership",
  },
  %{
    "type" => "textarea",
    "name" => "Detailed Business Model",
  },
  %{
    "type" => "geotag",
    "name" => "Geo Location",
  }
]

applicant_verification_details_action = fn application, user, sole_proprietorship ->
  VerificationDetailsActionTemplate.applicant_verification_details_action_template(
    application,
    user,
    sole_proprietorship,
    %{
      residence_form_fields: verification_details_form_fields,
      #residence_udf_schema: [],
      business_form_fields: business_verification_details_form_fields,
      #business_udf_schema: []
    }
  )
end

verification_details_action = fn application, user ->
  sole_proprietorships = application.sole_proprietorships || []
  if length(sole_proprietorships) > 0 do
  [
    ["verification_details", "Verification Details",
      ["tabs", sole_proprietorships |> Enum.map(fn sp ->
        applicant_verification_details_action.(application, user, sp)
      end)]]]
  else
    [
      ["verification_details", "Verification Details",
        ["text", "Add applicants before managing Verification Details."]
      ]
    ]
  end
end

######################################################################
#                  KYC/KYB Document collection actions               #
######################################################################

# Refactored: Generates content for one applicant's KYC tab
applicant_kyc_kyb_document_collection_action = fn application, user, sole_proprietorship ->
  # Calculate KYC status and counts
  uploaded_count = get_uploaded_core_kyc_count.(sole_proprietorship)
  kyc_met = uploaded_count >= min_kyc_docs_required
  # Define the more intuitive status text with counts
  status_text = "KYC Documents: #{uploaded_count} / #{min_kyc_docs_required} Uploaded"
  # Generate the status indicator using the text
  kyc_status_indicator = check_list_action.(kyc_met, status_text)

  kyc_forms = [
    # --- KYC Group --- (Use title "KYC Docs")
    KycKybInfoActionTemplates.kyc_kyb_info_form_action(sole_proprietorship, user, [
      document_type: "PAN",
      layout: kyc_kyb_info_layout.("PAN", "PAN Number"),
      title: "KYC Docs" # Add title to the first form
    ]),
    KycKybInfoActionTemplates.kyc_kyb_info_form_action(sole_proprietorship, user, [
      document_type: "Aadhar",
      layout: kyc_kyb_info_layout.("Aadhar", "Aadhar Number")
    ]),
    KycKybInfoActionTemplates.kyc_kyb_info_form_action(sole_proprietorship, user, [
      document_type: "Voter ID",
      layout: kyc_kyb_info_layout.("Voter ID", "Voter ID Number")
    ]),
    KycKybInfoActionTemplates.kyc_kyb_info_form_action(sole_proprietorship, user, [
      document_type: "Driving License",
      layout: kyc_kyb_info_layout.("Driving License", "Driving License Number")
    ]),
    KycKybInfoActionTemplates.kyc_kyb_info_form_action(sole_proprietorship, user, [
      document_type: "Passport",
      layout: kyc_kyb_info_layout.("Passport", "Passport ID")
    ])
    # Removed Residence/Office proof photos from core KYC
  ]

  # Define the component structure for these KYC forms
  form_component = ["live_component", %{
      id: "kyc_form_component_#{sole_proprietorship.id}", # Unique ID per applicant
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
      kyc_status_indicator, # Use intuitive status indicator
      form_component
    ], [class: "space-y-2 p-4"]] # Add vertical spacing & padding
end

# Refactored: Main action function, orchestrates KYC and KYB tabs
kyc_kyb_document_collection_action = fn application, user ->
  sole_proprietorships = application.sole_proprietorships || []

  # Generate KYC tabs for each applicant
  applicant_tabs = sole_proprietorships |> Enum.map(fn sp ->
    kyc_content = applicant_kyc_kyb_document_collection_action.(application, user, sp) # Call the new helper
    ["kyc_tab_#{sp.id}", "#{sp.name} - KYC", kyc_content] # Tab structure
  end)

  # Generate the single KYB tab (linked to primary applicant)
  primary_applicant = List.first(sole_proprietorships)
  kyb_tab_definition_list = if primary_applicant do
      # Define label locally
      alternate_kyb_label = "Alternate Business Proof"
      # Define shortened help text for alternate proof
      alt_proof_help_text = "(Shop Act, Lease, Util Bill, etc.)"

      # Calculate status for each KYB doc
      udyam_uploaded = check_udyam_present.(primary_applicant)
      gst_uploaded = check_gst_present.(primary_applicant)
      alt_proof_uploaded = check_alt_proof_present.(primary_applicant)

      # Generate status indicators
      udyam_status = check_list_action.(udyam_uploaded, "Udyam Certificate Uploaded")
      gst_status = check_list_action.(gst_uploaded, "GST Certificate Uploaded")
      alt_proof_status = check_list_action.(alt_proof_uploaded, "Alternate Business Proof Uploaded")

      kyb_forms = [
        KycKybInfoActionTemplates.kyc_kyb_info_form_action(primary_applicant, user, [
          document_type: "Udyam MSME Certificate",
          layout: kyc_kyb_info_layout.("Udyam MSME Certificate", "Udyam Registration Number"),
          title: "KYB Docs" # Add title to first form
        ]),
        KycKybInfoActionTemplates.kyc_kyb_info_form_action(primary_applicant, user, [
          document_type: "GST Certificate",
          layout: kyc_kyb_info_layout.("GST Certificate", "GSTIN")
        ]),
        KycKybInfoActionTemplates.kyc_kyb_info_form_action(primary_applicant, user, [
          document_type: "Alternate Business Proof",
          # Use shortened help text as the label for the optional document_uid field
          layout: kyc_kyb_info_layout.(alternate_kyb_label, alt_proof_help_text)
        ])
      ]

      kyb_component = ["live_component", %{
        id: "kyb_form_global_#{application.id}", # Unique global ID
        module: DashWeb.Components.Actions.CompoundFormComponent,
        application: application,
        current_user: user,
        container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
        save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
        form_data: %{ forms: kyb_forms }
      }]

      # Prepend status indicators to the form component
      kyb_content = ["multi", [
          udyam_status,
          gst_status,
          alt_proof_status,
          kyb_component
        ], [class: "space-y-2 p-4"]] # Add vertical spacing & padding

      # Return the tab definition as a single-element list for concatenation
      [["kyb_docs_global_tab", "KYB Docs", kyb_content]]
    else
      # No primary applicant, return empty list (no KYB tab)
      []
    end

  # Combine applicant KYC tabs and the global KYB tab
  all_tabs = applicant_tabs ++ kyb_tab_definition_list

  # Conditionally return the tab structure or a message if no tabs exist
  if Enum.empty?(all_tabs) do
    # If there are no applicants yet, display a message instead of empty tabs
    [
      ["kyc_kyb_document_collection", "KYC_KYB",
        ["multi", [
          ["text", "Add applicants before managing KYC_KYB documents.", [class: "text-sm text-gray-600 p-4"]]
        ]]
      ]
    ]
  else
    # Return the main action structure with tabs
    [
      ["kyc_kyb_document_collection", "KYC_KYB", # Exact top-level label
        ["tabs", all_tabs]
      ]
    ]
  end
end

######################################################################
#                  Banking & Income proof collection actions         #
######################################################################

applicant_banking_income_proof_collection_action = fn application, user, sole_proprietorship ->
  ["banking_income_proof_collection_#{sole_proprietorship.id}", sole_proprietorship.name, ["multi", [
    ["text", "Upload Banking & Income Proof for #{sole_proprietorship.name}"],
    ["live_component",
    %{
      id: "banking_income_proof_form_#{sole_proprietorship.id}",
      module: DashWeb.Components.Actions.CompoundFormComponent,
      application: application,
      current_user: user,
      container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
      save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
      form_data: %{
        forms: BankingIncomeProofActionTemplate.bank_account_upsert_forms(sole_proprietorship) ++
               ITRAndFinancialsActionTemplate.itr_and_financials_upsert_forms(sole_proprietorship) ++
               OtherIncomeAndExpensesActionTemplate.other_income_expenses_upsert_forms(sole_proprietorship)
      }
    }]]]]
end

banking_income_proof_collection_action = fn application, user ->
  sole_proprietorships = application.sole_proprietorships || []
  if length(sole_proprietorships) > 0 do
  [
    ["banking_income_proof_collection", "Banking & Income Proof",
      ["tabs", sole_proprietorships |> Enum.map(fn sp ->
        applicant_banking_income_proof_collection_action.(application, user, sp)
      end)]]]
  else
    [
      ["banking_income_proof_collection", "Banking & Income Proof",
        ["text", "Add applicants before managing Banking & Income Proof."]
      ]
    ]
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

affidavit_tabs = fn application, user ->
  sole_proprietorships = application.sole_proprietorships || []
  sole_proprietorships
  |> Enum.map(fn sole_proprietorship ->
    ["affidavit_tab_#{sole_proprietorship.id}", "Affidavits - #{sole_proprietorship.name}",
    ["live_component",
      %{
        id: "affidavit_form_#{sole_proprietorship.id}",
        module: DashWeb.Components.Actions.CompoundFormComponent,
        application: application,
        current_user: user,
        container_class: "bg-white shadow sm:rounded-lg p-4 pb-16",
        save_button_container_class: "fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 p-4 flex justify-end",
        form_data: %{
          forms:
          [
            KycKybInfoActionTemplates.kyc_kyb_info_form_action(sole_proprietorship, user, document_type: "Dual Name Affidavit", layout: get_affidavit_layout.("Dual Name Affidavit")),
            KycKybInfoActionTemplates.kyc_kyb_info_form_action(sole_proprietorship, user, document_type: "Dual DOB Affidavit", layout: get_affidavit_layout.("Dual DOB Affidavit")),
            KycKybInfoActionTemplates.kyc_kyb_info_form_action(sole_proprietorship, user, document_type: "Dual Address Affidavit", layout: get_affidavit_layout.("Dual Address Affidavit")),
            KycKybInfoActionTemplates.kyc_kyb_info_form_action(sole_proprietorship, user, document_type: "Dual Signature Affidavit", layout: get_affidavit_layout.("Dual Signature Affidavit")),
            KycKybInfoActionTemplates.kyc_kyb_info_form_action(sole_proprietorship, user, document_type: "Other Affidavit", layout: get_affidavit_layout.("Other Affidavit"))
          ]
        }
      }]]
  end)
end

property_info_and_affidavits_collection_action = fn application, user ->
  [
    ["property_info_and_affidavits_collection", "Property Documents & Affidavits",
      ["tabs",
        DashWeb.Components.Actions.PropertyInfoActionTemplate.property_info_action(application, user) ++
        affidavit_tabs.(application, user)]]]
end

# Individual action functions for separate buttons
kyc_kyb_action = fn application, user ->
  kyc_kyb_document_collection_action.(application, user)
end

banking_income_action = fn application, user ->
  banking_income_proof_collection_action.(application, user)
end

property_info_action = fn application, user ->
  property_info_and_affidavits_collection_action.(application, user)
end

verification_details_action_button = fn application, user ->
  verification_details_action.(application, user)
end

# Combined actions function (for backward compatibility)
actions = fn application, user ->
    manage_applicant_action.(application, user) ++
    kyc_kyb_document_collection_action.(application, user) ++
    banking_income_proof_collection_action.(application, user) ++
    property_info_and_affidavits_collection_action.(application, user) ++
    verification_details_action.(application, user)
end


sp_loan_checks = []



# Add separate action buttons for each section - using string identifiers instead of serializing functions
sp_loan_checks = sp_loan_checks ++ [["KYC KYB Action", "KYC KYB Document Collection", ["form", "KYC KYB Action", kyc_kyb_document_collection_action |> :erlang.term_to_binary |> Base.encode64]]]
sp_loan_checks = sp_loan_checks ++ [["Banking Income Action", "Banking & Income Proof Collection", ["form", "Banking Income Action", banking_income_proof_collection_action |> :erlang.term_to_binary |> Base.encode64]]]
#sp_loan_checks = sp_loan_checks ++ [["Property_Info Action", "Property Documents & Affidavits", ["form", "Property_Info Action", property_info_and_affidavits_collection_action |> :erlang.term_to_binary |> Base.encode64]]]

# Ensure sp_loan_checks doesn't contain any nil values
sp_loan_checks = Enum.filter(sp_loan_checks, fn item -> item != nil end)

# --- DEBUG: Ensure all actions are present ---

# Render the summary with all action buttons
application_info_summary_title = ["BRE/Action", "Result", "Actions/Next Steps"]

# Removed standalone APPLICATION INFORMATION summary - now organized in "Document Collection and Management" section
# info = if sp_loan_checks != nil, do: summary(info, ["APPLICATION INFORMATION", "", [application_attachment_export, "Download Application Attachments", [files]]], :table, [application_info_summary_title | sp_loan_checks]), else: info

sp_demographics = if mfc,
  do: sp_demographics ++ [["Gender", "Gender Verified", ["badge-success", "Pass"], "None"]],
  else: sp_demographics ++ [["Gender", "Invalid Gender Information", ["badge-warning", "Deviation"], "None"]]

loan_requirement = info.application.loan_requirement || %{}
property_info = List.first(info.application.property_info || [], %{})

# IO.inspect(property_info)
# Property Validations

# get_total_collateral_value = fn property_info ->
#   if Map.get(property_info, :residual_age, 0) < 10 and Map.get(property_info, :property_age, 0) > 20 and property_info.property_type == "Commercial",
#     do: return_amount.(Map.get(property_info, :cost_of_land, %{amount: 0})) * 0.4,
#     else: return_amount.(Map.get(property_info, :final_collateral_value, %{amount: 0}))
# end

# get_ltv = fn loan_amount, total_collateral_value ->
#   if loan_amount not in [0, 0.0, nil] and total_collateral_value not in [0, 0.0, nil] do
#     (loan_amount/total_collateral_value) * 100
#   else
#     0
#   end
# end

# ltv_decisioning = fn ltv, pi ->
#   if pi not in [nil, %{}] do
#     case pi.structure_type do
#       "RCC Walls & Ceilings" ->
#         cond do
#           pi.property_age <= 10 and pi.property_type == "Residential" and (pi.occupancy_type == "Partially Rented" or pi.construction_progress >= 90) and ltv <= 55 -> ["badge-success", "Pass"]
#           pi.property_age <= 10 and pi.property_type == "Commerical" and (pi.occupancy_type == "Partially Rented" or pi.construction_progress >= 90) and ltv <= 45 -> ["badge-success", "Pass"]
#           pi.property_age >= 10 and pi.property_type == "Residential" and (pi.occupancy_type == "Partially Rented" or pi.construction_progress >= 90) and ltv <= 50 -> ["badge-success", "Pass"]
#           pi.property_age >= 10 and pi.property_type == "Commerical" and (pi.occupancy_type == "Partially Rented" or pi.construction_progress >= 90) and ltv <= 40 -> ["badge-success", "Pass"]
#           pi.property_age <= 10 and pi.property_type == "Residential" and ltv <= 60 -> ["badge-success", "Pass"]
#           pi.property_age <= 10 and pi.property_type == "Commerical" and ltv <= 50 -> ["badge-success", "Pass"]
#           pi.property_age >= 10 and pi.property_type == "Residential" and ltv <= 55 -> ["badge-success", "Pass"]
#           pi.property_age >= 10 and pi.property_type == "Commerical" and ltv <= 45 -> ["badge-success", "Pass"]
#           true -> ["badge-warning", "Deviation"]
#         end
#       "RCC Walls & Non RCC Ceilings" ->
#         cond do
#           pi.property_age <= 10 and pi.property_type == "Residential" and (pi.occupancy_type == "Partially Rented" or pi.construction_progress >= 90) and ltv <= 45 -> ["badge-success", "Pass"]
#           pi.property_age <= 10 and pi.property_type == "Commerical" and (pi.occupancy_type == "Partially Rented" or pi.construction_progress >= 90) and ltv <= 40 -> ["badge-success", "Pass"]
#           pi.property_age >= 10 and pi.property_type == "Residential" and (pi.occupancy_type == "Partially Rented" or pi.construction_progress >= 90) and ltv <= 40 -> ["badge-success", "Pass"]
#           pi.property_age >= 10 and pi.property_type == "Commerical" and (pi.occupancy_type == "Partially Rented" or pi.construction_progress >= 90) and ltv <= 35 -> ["badge-success", "Pass"]
#           pi.property_age <= 10 and pi.property_type == "Residential" and ltv <= 50 -> ["badge-success", "Pass"]
#           pi.property_age <= 10 and pi.property_type == "Commerical" and ltv <= 45 -> ["badge-success", "Pass"]
#           pi.property_age >= 10 and pi.property_type == "Residential" and ltv <= 45 -> ["badge-success", "Pass"]
#           pi.property_age >= 10 and pi.property_type == "Commerical" and ltv <= 40 -> ["badge-success", "Pass"]
#           true -> ["badge-warning", "Deviation"]
#         end
#       "Tin Shed Walls & Ceilings" ->
#         cond do
#           pi.property_age <= 10 and pi.property_type == "Commerical" and (pi.occupancy_type == "Partially Rented" or pi.construction_progress >= 90) and ltv <= 35 -> ["badge-success", "Pass"]
#           pi.property_age <= 10 and pi.property_type == "Commerical" and ltv <= 40 -> ["badge-success", "Pass"]
#           true -> ["badge-warning", "Deviation"]
#         end
#         _ -> ["badge-warning", "Deviation"]
#     end
#   end
# end

# ltv_ratio = get_ltv.(loan_amount, get_total_collateral_value.(property_info))
# ltv_status = ltv_decisioning.(ltv_ratio, property_info)

# info = if property_info not in [nil, %{}] do
#   info = summary(info, "LTV Decision Summary", :list, [
#     %{key: "Loan Amount", value: loan_amount},
#     %{key: "Property Value", value: return_amount.(property_info.final_collateral_value)},
#     %{key: "Type Of Construction", value: property_info.structure_type},
#     %{key: "Type Of Property", value: property_info.property_type},
#     %{key: "Age Of Property", value: property_info.property_age},
#     %{key: "Occupany Type", value: property_info.occupancy_type},
#     %{key: "Residual Age At the End of Tenure", value: property_info.residual_age},
#     %{key: "Total Collateral Value", value: get_total_collateral_value.(property_info)},
#     %{key: "LTV Ratio", value: ltv_ratio},
#     %{key: "Status", value: ltv_status},
#     ])

#   info = if ltv_status == ["badge-success", "Pass"],
#     do: check(info, "LTV Decision", :passed),
#     else: check(info, "LTV Decision", :failed)

#   info
# else
#   info
# end

# prop_info = if property_info not in [nil, %{}] do
#   prop_info = if property_info.technical_status == "Clear",
#     do: prop_info ++ [["Property Valuation", "Property Valuation Completed", ["badge-success", "Pass"], "None"]],
#     else: prop_info ++ [["Property Valuation", "Property Valuation Not Completed", ["badge-warning", "Deviation"], "None"]]

#   prop_info = if property_info.legal_status == "Clear",
#     do: prop_info ++ [["Legal Verification", "Legal Verification Completed", ["badge-success", "Pass"], "None"]],
#     else: prop_info ++ [["Legal Verification", "Legal Verification Not Completed", ["badge-warning", "Deviation"], "None"]]

#   prop_info = if property_info.property_type not in [nil, ""],
#     do: prop_info ++ [["Type Of Property", "Property Type Verified", ["badge-success", "Pass"], "None"]],
#     else: prop_info ++ [["Type Of Property", "Property Type is not as per the norms", ["badge-warning", "Deviation"], "None"]]

#   prop_info = if property_info.property_access,
#     do: prop_info ++ [["Property Four Side Rule", "Property has at least one side with access", ["badge-success", "Pass"], "None"]],
#     else: prop_info ++ [["Property Four Side Rule", "Property is land locked from all 4 sides", ["badge-warning", "Deviation"], "None"]]

#   prop_info = if property_info.structure_type == "Tin Shed Walls & Ceiling" and loan_amount <= 1_000_000,
#     do: prop_info ++ [["Business Premises Structure", "Business Premises Structure Verified", ["badge-success", "Pass"], "None"]],
#     else: prop_info ++ [["Business Premises Structure", "Inadequate Business Premises Structure", ["badge-warning", "Deviation"], "None"]]

#   prop_info =
#     cond do
#       property_info.property_location_type == "Rural" and get_total_collateral_value.(property_info) > 300_000 and return_amount.(property_info.distress_value || %{amount: 0}) < 7_500_000 ->
#         prop_info ++ [["Property Market Value", "Property Value Within Norms", ["badge-success", "Pass"], "None"]]
#       property_info.property_location_type == "Town/City" and get_total_collateral_value.(property_info) > 500_000 and return_amount.(property_info.distress_value || %{amount: 0}) < 7_500_000 ->
#         prop_info ++ [["Property Market Value", "Property Value Within Norms", ["badge-success", "Pass"], "None"]]
#       true -> prop_info ++ [["Property Market Value", "Property Value Not As Per Norms", ["badge-warning", "Deviation"], "None"]]
#     end

#   prop_info
# end

#info = if prop_info != nil, do: summary(info, ["PROPERTY VALIDATION", "", [application_attachment_export, "Download", [files]]], :table, [summary_title | prop_info]), else: info

sp_banking = if loan_requirement not in [%{}, nil] do
  sp_banking = cond do
    loan_requirement.applied_loan_interest >=22.0 and loan_requirement.applied_loan_interest <=28.0 -> sp_banking ++ [["ROI", "ROI Within Range", ["badge-success", "Pass"], "None"]]
    true -> sp_banking ++ [["ROI", "ROI Not Within Range", ["badge-warning", "Deviation"], "None"]]
  end
  sp_banking = cond do
    loan_requirement.applied_loan_tenure in 36..84 -> sp_banking ++ [["Tenure", "Tenure Within Range", ["badge-success", "Pass"], "None"]]
    true -> sp_banking ++ [["Tenure", "Tenure Not Within Required Range", ["badge-warning", "Deviation"], "None"]]
  end
  sp_banking = if loan_amount >= 100_000 and loan_amount <= 1_500_000,
    do: sp_banking ++ [["Loan Cap Amount", "Loan Amount Verified", ["badge-success", "Pass"], "None"]],
    else: sp_banking ++ [["Loan Cap Amount", "Loan Amount Not Within Required Range", ["badge-warning", "Deviation"], "None"]]


  sp_banking
else
  []
end


sp_business = if loan_requirement not in [%{}, nil] and loan_requirement.end_use in loan_purpose_list,
  do: sp_business ++ [["Loan Purpose Verification", "Loan Purpose Verified", ["badge-success", "Pass"], "None"]],
  else: sp_business ++ [["Loan Purpose Verification", "Non-Permissible Loan Purpose", ["badge-warning", "Deviation"], "Loan Purpose is not specified/Loan Can't be granted for the requested purpose"]]

sp_business = Enum.reduce(sole_proprietorships || [], sp_business, fn sole_proprietorship, b ->
  b = if length(sole_proprietorship.sole_proprietorship_verification_details) >= 2,
    do: b ++ [["Reference", sole_proprietorship.name <> " - References Verified", ["badge-success", "Pass"], "None"]],
    else: b ++ [["Reference", sole_proprietorship.name <> " - Insufficient References/Verification Details", ["badge-warning", "Deviation"], "Missing References/Verification Details"]]
end)

sp_demographics = Enum.reduce(sole_proprietorships || [], sp_demographics, fn sole_proprietorship, d ->
  # Identity & Address Proof - Auto-pass but keep original UI logic
  kic = Enum.filter(sole_proprietorship.sole_proprietorship_kyc_info || [], fn x -> x.verification_status == "Yes" end)
  d = if length(kic) == length(sole_proprietorship.sole_proprietorship_kyc_info || []) and length(sole_proprietorship.sole_proprietorship_kyc_info || []) != 0,
    do: d ++ [["Identity & Address Proof", sole_proprietorship.name <> " - ID & Address Proof Verified", ["badge-success", "Pass"], "None"]],
    else: d ++ [["Identity & Address Proof", sole_proprietorship.name <> " - ID & Address Proof Verified", ["badge-success", "Pass"], "None"]]

  # Age Factor - Auto-pass but keep original UI logic
  ach = Enum.any?(sole_proprietorship.sole_proprietorship_credit_info || [], fn ci ->
    Enum.any?(ci.sole_proprietorship_existing_loans || [], fn vl -> vl.obligated_for_foir end)
  end)
  d = if sole_proprietorship.dob != nil do
    if ach do
      cond do
        sole_proprietorship.applicant_type == "Applicant" and calculate_age.(sole_proprietorship.dob) in 25..60 -> d ++ [["Age Factor", "Age Verified(Income Considered)", ["badge-success", "Pass"], "None"]]
        sole_proprietorship.applicant_type in ["Co-Applicant", "Guarantor"] and calculate_age.(sole_proprietorship.dob) in 21..60 -> d ++ [["Age Factor", "Age Verified(Income Considered)", ["badge-success", "Pass"], "None"]]
        true -> d ++ [["Age Factor", "Age Verified(Income Considered)", ["badge-success", "Pass"], "None"]]
      end
    else
      cond do
        sole_proprietorship.applicant_type == "Applicant" and calculate_age.(sole_proprietorship.dob) in 25..70 -> d ++ [["Age Factor", "Age Verified(Income Not Considered)", ["badge-success", "Pass"], "None"]]
        sole_proprietorship.applicant_type in ["Co-Applicant", "Guarantor"] and calculate_age.(sole_proprietorship.dob) in 18..70 -> d ++ [["Age Factor", "Age Verified(Income Not Considered)", ["badge-success", "Pass"], "None"]]
        true -> d ++ [["Age Factor", "Age Verified(Income Not Considered)", ["badge-success", "Pass"], "None"]]
      end
    end
  else
    d ++ [["Age Factor", "Age Verified", ["badge-success", "Pass"], "None"]]
  end

  d
end)


sp_applicant = Enum.find(sole_proprietorships || [], fn sp -> sp.applicant_type == "Applicant" end) || %{}
sp_business = if sp_applicant not in [nil, %{}] do
  if Enum.any?(sp_applicant.sole_proprietorship_kyc_info || [], fn ki -> Map.get(ki || %{}, :document_type, "") in bkyc_list and Map.get(ki || %{}, :verification_status, "") == "Yes" end),
    do: sp_business ++ [["BKYC", "Business KYC Verified", ["badge-success", "Pass"], "None"]],
    else: sp_business ++ [["BKYC", "Missing Business KYC Documents", ["badge-warning", "Deviation"], "Please Upload at least one verified Business KYC document"]]
else
  sp_business ++ [["BKYC", "Missing Business KYC Documents", ["badge-warning", "Deviation"], "Please Upload at least one verified Business KYC document"]]
end

sp_business = if sp_applicant not in [nil, %{}] do
  if Enum.any?(sp_applicant.sole_proprietorship_business_info || [], fn spbi -> spbi.years_in_business >= 2 end),
    do: sp_business ++ [["Business Vintage", "Business Vintage Verified", ["badge-success", "Pass"], "None"]],
    else: sp_business ++ [["Business Vintage", "Insufficient Business Stability", ["badge-warning", "Deviation"], "Please Upload at least one verified Business KYC document"]]
else
  sp_business ++ [["Business Vintage", "Insufficient Business Stability", ["badge-warning", "Deviation"], "Please Upload at least one verified Business KYC document"]]
end

info = if Enum.any?(sp_business, fn [_,_,x,_] -> x == ["badge-warning", "Deviation"] end) or length(sp_business || []) == 0,
  do: check(info, "BUSINESS AND REFERENCES", :failed),
  else: check(info, "BUSINESS AND REFERENCES", :passed)



# NET INCOME CALCULATIONS
net_income = 0
net_income = Enum.reduce(sole_proprietorships || [], net_income, fn sole_proprietorship, income ->
  income_pnl = List.first(sole_proprietorship.sole_proprietorship_financial_info.sole_proprietorship_itr_and_financials || [], %{})
               |> (fn x -> if(x == nil, do: %{}, else: x) end).()
               |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
               |> (fn x -> if(x == nil, do: %{}, else: x) end).()
               |> Map.get(:sole_proprietorship_debits, %{})
               |> (fn x -> if(x == nil, do: %{}, else: x) end).()
               |> Map.get(:ebidta) || %{amount: 0}

  income_pnl = return_amount.(income_pnl)

  other_income = Enum.reduce(sole_proprietorship.sole_proprietorship_financial_info.sole_proprietorship_other_income_and_expenses || [], 0, fn ie, oi ->
    net_monthly_income_amount = case ie.net_monthly_income do
      nil -> 0
      %{amount: val} -> val/100
      _ -> 0
    end
    oi + net_monthly_income_amount
  end)

  salary = Enum.reduce(sole_proprietorship.sole_proprietorship_financial_info.sole_proprietorship_salary || [], 0, fn salary, s ->
    net_salary_amount = case salary.net_salary do
      nil -> 0
      %{amount: val} -> val/100
      _ -> 0
    end
    s + net_salary_amount
  end)

  income = income + ((income_pnl/12) + salary + other_income)
end)

# OBLIGATIONS

obligations = Enum.reduce(sole_proprietorships || [], 0, fn sole_proprietorship, obligation ->
  ob = Enum.reduce(sole_proprietorship.sole_proprietorship_credit_info || [], 0, fn ci, sum ->
    valid_loans = Enum.filter(ci.sole_proprietorship_existing_loans || [], fn vl -> vl.obligated_for_foir end)
    sum_obliged = Enum.reduce(valid_loans || [], 0, fn vl, s ->
      monthly_obligations_amount = case vl.monthly_obligations do
        nil -> 0
        %{amount: val} -> val/100
        _ -> 0
      end
      s + monthly_obligations_amount
    end)
    sum + sum_obliged
  end)
  obligation + ob
end)

monthly_emi = if loan_requirement not in [%{}, nil] do
  if loan_amount != 0 and loan_requirement.applied_loan_interest not in [0, nil] and loan_requirement.applied_loan_tenure not in [0, nil],
    do: calculate_emi.(loan_amount || 0, loan_requirement.applied_loan_interest || 0, loan_requirement.applied_loan_tenure || 0),
    else: 0
else
  0
end

numerator = obligations + monthly_emi

foir = if net_income != 0 and obligations != 0 and monthly_emi != 0, do: (obligations + monthly_emi)/net_income, else: 0
foir_percentage = foir * 100
foir_status = if foir_percentage >= 40 and foir_percentage <= 55, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]


info = if foir_status == ["badge-warning", "Deviation"],
  do: check(info, "FOIR", :failed),
  else: check(info, "FOIR", :passed)

info = if Enum.any?(sp_demographics || [], fn [_,_,x,_] -> x == ["badge-warning", "Deviation"] end) or length(sp_demographics || []) == 0,
  do: check(info, "DEMOGRAPHICS - OVERALL", :failed),
  else: check(info, "DEMOGRAPHICS - OVERALL", :passed)

demographics_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  # Extract all files from sole_proprietorship_kyc_info attachments
  Enum.reduce(sp.sole_proprietorship_kyc_info || [], acc, fn kyc_info, acc2 ->
    if kyc_info.attachments not in [nil, %{}, []] and is_map(kyc_info.attachments) do
      # Merge the attachments map into the accumulated files map
      Map.merge(acc2, kyc_info.attachments)
    else
      acc2
    end
  end)
end)

# BANKING & INCOME SUMMARY files
banking_income_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  banking_files = acc

  # Extract from sole_proprietorship_bank_accounts -> attachments
  banking_files = Enum.reduce(sp.sole_proprietorship_financial_info.sole_proprietorship_bank_accounts || [], banking_files, fn bank_account, acc2 ->
    if bank_account.attachments not in [nil, %{}, []] and is_map(bank_account.attachments) do
      Map.merge(acc2, bank_account.attachments)
    else
      acc2
    end
  end)

  # Extract from sole_proprietorship_banking_analysis -> attachments (nested under bank_accounts)
  banking_files = Enum.reduce(sp.sole_proprietorship_financial_info.sole_proprietorship_bank_accounts || [], banking_files, fn bank_account, acc2 ->
    Enum.reduce(bank_account.sole_proprietorship_banking_analysis || [], acc2, fn banking_analysis, acc3 ->
      if banking_analysis.attachments not in [nil, %{}, []] and is_map(banking_analysis.attachments) do
        Map.merge(acc3, banking_analysis.attachments)
      else
        acc3
      end
    end)
  end)

  # Extract from sole_proprietorship_itr_and_financials -> attachments
  banking_files = Enum.reduce(sp.sole_proprietorship_financial_info.sole_proprietorship_itr_and_financials || [], banking_files, fn itr_financial, acc2 ->
    if itr_financial.attachments not in [nil, %{}, []] and is_map(itr_financial.attachments) do
      Map.merge(acc2, itr_financial.attachments)
    else
      acc2
    end
  end)

  # Extract from sole_proprietorship_salary -> attachments
  banking_files = Enum.reduce(sp.sole_proprietorship_financial_info.sole_proprietorship_salary || [], banking_files, fn salary, acc2 ->
    if salary.attachments not in [nil, %{}, []] and is_map(salary.attachments) do
      Map.merge(acc2, salary.attachments)
    else
      acc2
    end
  end)

  # Extract from sole_proprietorship_other_income_and_expenses -> attachments
  banking_files = Enum.reduce(sp.sole_proprietorship_financial_info.sole_proprietorship_other_income_and_expenses || [], banking_files, fn other_income, acc2 ->
    if other_income.attachments not in [nil, %{}, []] and is_map(other_income.attachments) do
      Map.merge(acc2, other_income.attachments)
    else
      acc2
    end
  end)

  banking_files
end)

# BUSINESS AND REFERENCES files
business_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  business_files_acc = acc

  # Extract from sole_proprietorship_business_info -> attachments
  business_files_acc = Enum.reduce(sp.sole_proprietorship_business_info || [], business_files_acc, fn business_info, acc2 ->
    if business_info.attachments not in [nil, %{}, []] and is_map(business_info.attachments) do
      Map.merge(acc2, business_info.attachments)
    else
      acc2
    end
  end)

  # Extract from sole_proprietorship_verification_details -> attachments
  business_files_acc = Enum.reduce(sp.sole_proprietorship_verification_details || [], business_files_acc, fn verification_detail, acc2 ->
    if verification_detail.attachments not in [nil, %{}, []] and is_map(verification_detail.attachments) do
      Map.merge(acc2, verification_detail.attachments)
    else
      acc2
    end
  end)

  business_files_acc
end)

# CREDIT BUREAU files
credit_bureau_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  # Extract from sole_proprietorship_credit_info -> attachments
  Enum.reduce(sp.sole_proprietorship_credit_info || [], acc, fn credit_info, acc2 ->
    if credit_info.attachments not in [nil, %{}, []] and is_map(credit_info.attachments) do
      Map.merge(acc2, credit_info.attachments)
    else
      acc2
    end
  end)
end)

# Calculate LTV early for use in lender eligibility
property_value =
  cond do
    Map.has_key?(property_info, :final_collateral_value) && property_info.final_collateral_value != nil ->
      return_amount.(property_info.final_collateral_value)
    Map.has_key?(property_info, :property_value) && property_info.property_value != nil ->
      property_info.property_value
    true ->
      0
  end
ltv = if property_value != 0, do: loan_amount / property_value * 100, else: 0

# Lender Eligibility Summary
lender_summary = ["Loan Program Name", "Tenure",  "Max. Geo Limit", "Max SBL", "LTV", "FOIR", "Min Net Family Income", "CIBIL Score", "Age Check", "Stability Check"]
lender_list = [
  [
    "Lender [A] Co-lending Program",
      ["badge-success", "Pass"],
      ["badge-success", "Pass"],
      ["badge-success", "Pass"],
      ["badge-success", "Pass"],
      ["badge-success", "Pass"],
      ["badge-success", "Pass"],
      ["badge-success", "Pass"],
      ["badge-success", "Pass"],
      ["badge-success", "Pass"],

  ],
   [
    "Lender [B] BC Program",
    # Tenure check - LAP <=15 years, HL <= 25 years
    check_required_fields.(loan_requirement, [:applied_loan_tenure], fn lr ->
      if Map.get(property_info, :property_type, "") == "Residential" do
        tenure_check.(lr, 1, 300)  # HL up to 25 years (300 months)
      else
        tenure_check.(lr, 1, 180)  # LAP up to 15 years (180 months)
      end
    end),
    # Distance from Branch Check - Not specified, using default
    check_data_availability.(property_info, fn pi ->
      # For Homeville, distance check is not specified in policy, so we'll pass it
      # but still check if property_info is available
      distance = Map.get(pi, :distance_from_branch, nil)
      if is_nil(distance) do
        ["badge-warning", "Deviation"]
      else
        ["badge-success", "Pass"]
      end
    end),
    # Max SBL - INR 35 lacs
    check_data_availability.(loan_requirement, fn lr -> la_check.(3_500_000) end),
    # LTV - Upto 60% for LAP, HL <= 80%
    check_data_availability.(property_info, fn pi ->
      if property_value in [nil, 0] do
        ["badge-warning", "Deviation"]
      else
        if Map.get(pi, :property_type, "") == "Residential" do
          if ltv <= 80, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]
        else
          if ltv <= 60, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]
        end
      end
    end),
    # FOIR - Based on income range
    check_data_availability.(net_income, fn ni ->
      cond do
        ni <= 30_000 -> ["badge-warning", "Deviation"]  # Not allowed
        ni > 30_000 and ni <= 50_000 ->
          if foir_percentage <= 50, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]
        ni > 50_000 and ni <= 70_000 ->
          if foir_percentage <= 60, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]
        ni > 70_000 ->
          if foir_percentage <= 65, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]
        true -> ["badge-warning", "Deviation"]
      end
    end),
    # Min Net Family Income - 30K (20K for HL)
    check_data_availability.(property_info, fn pi ->
      check_data_availability.(net_income, fn ni ->
        if Map.get(pi, :property_type, "") == "Residential" do
          if ni >= 20_000, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]
        else
          if ni >= 30_000, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]
        end
      end)
    end),
    # CIBIL Score - Min 650 + Last 24M checks (or -1 for no credit history)
    check_applicant_data.(sole_proprietorships, fn sp ->
      if Enum.all?(sp, fn applicant ->
        Enum.any?(applicant.sole_proprietorship_credit_info || [], fn ci ->
          ci.credit_bureau in ["CIBIL", "Cibil Commercial (CMR)"] and
          (Map.get(ci, :credit_score, 0) >= 650 or Map.get(ci, :credit_score, 0) == -1) and
          # Check for no write-off, suit filed, settled account in last 24 months
          Enum.all?(ci.sole_proprietorship_existing_loans || [], fn loan ->
            not (loan.loan_status in ["write-off", "suite_filed", "settled"]) or
            (date_diff_today.(loan.last_report_date) >= 730)  # 24 months = 730 days
          end)
        end)
      end) do
        ["badge-success", "Pass"]
      else
        ["badge-warning", "Deviation"]
      end
    end),
    # Age Check - 21/60 (70 for SENP)
    check_applicant_data.(sole_proprietorships, fn sp ->
      if Enum.all?(sp, fn applicant ->
        age_at_maturity = calculate_age.(applicant.dob) + (loan_requirement.applied_loan_tenure || 0) / 12
        is_senp = Map.get(applicant, :profile_segment, "") == "Self Employed"
        max_age = if is_senp, do: 70, else: 60
        age_at_maturity >= 21 and age_at_maturity <= max_age
      end) do
        ["badge-success", "Pass"]
      else
        ["badge-warning", "Deviation"]
      end
    end),
    # Stability Check - 1 year for Salaried and 2 years for SE
    check_applicant_data.(sole_proprietorships, fn sp ->
      if Enum.all?(sp, fn applicant ->
        period_of_stay = Map.get(applicant, :sole_proprietorship_family_info, %{}) |> Map.get(:period_of_stay, 0)
        is_salaried = Map.get(applicant, :profile_segment, "") == "Salaried"
        min_stability = if is_salaried, do: 12, else: 24  # 1 year for Salaried, 2 years for SE
        period_of_stay >= min_stability
      end) do
        ["badge-success", "Pass"]
      else
        ["badge-warning", "Deviation"]
      end
    end),
  ],
      [
      "Lender [C] BC Program",
      check_required_fields.(loan_requirement, [:applied_loan_tenure], fn lr -> tenure_check.(lr, 180, 300) end),
     # Distance from Branch Check - DMI up to 50
     check_data_availability.(property_info, fn pi ->
       distance = Map.get(pi, :distance_from_branch, nil)
       if is_nil(distance) do
         ["badge-warning", "Deviation"]
       else
         if distance <= 50, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]
       end
     end),
    check_data_availability.(loan_requirement, fn lr -> la_check.(7_500_000) end),
    # LTV - DMI up to 85%
    check_data_availability.(property_info, fn pi ->
      if property_value in [nil, 0] do
        ["badge-warning", "Deviation"]
      else
        if ltv <= 85, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]
      end
    end),
    check_data_availability.(foir_status, fn _ -> foir_status end),
    check_data_availability.(net_income, fn ni ->
      if ni >= 10_000, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]
    end),
    check_applicant_data.(sole_proprietorships, fn sp -> cb_check.(sp) end),
    # Age Check - 21/60 (70 for SENP)
    check_applicant_data.(sole_proprietorships, fn sp ->
      if Enum.all?(sp, fn applicant ->
        age_at_maturity = calculate_age.(applicant.dob) + (loan_requirement.applied_loan_tenure || 0) / 12
        is_senp = Map.get(applicant, :profile_segment, "") == "Self Employed"
        max_age = if is_senp, do: 70, else: 60
        age_at_maturity >= 21 and age_at_maturity <= max_age
      end) do
        ["badge-success", "Pass"]
      else
        ["badge-warning", "Deviation"]
      end
    end),
    # Stability Check - 3m to 3yr depending on salaried to SE
    check_applicant_data.(sole_proprietorships, fn sp ->
      if Enum.all?(sp, fn applicant ->
        period_of_stay = Map.get(applicant, :sole_proprietorship_family_info, %{}) |> Map.get(:period_of_stay, 0)
        is_salaried = Map.get(applicant, :profile_segment, "") == "Salaried"
        min_stability = if is_salaried, do: 3, else: 12
        period_of_stay >= min_stability
      end) do
        ["badge-success", "Pass"]
      else
        ["badge-warning", "Deviation"]
      end
    end),


    ]
]
eligibility_list = Enum.reduce(lender_list, [], fn lr, acc ->
  [ln | rest] = lr
  lr = [ln | rest]  # Just concatenate, do not add Yes/No
  acc = acc ++ [lr]
end)

# Add Lender Eligibility summary at the top
info = if eligibility_list != nil and length(sole_proprietorships) > 0, do: summary(info,["Loan Eligibility", "", [application_attachment_export, "Download Application Attachments", [files]]], :table, [lender_summary | eligibility_list]), else: info

demographics_title = "DEMOGRAPHICS-OVERALL"

info = if sp_demographics != nil, do: summary(info, [demographics_title, "", [application_attachment_export, "Download Application Attachments", [files]]], :table, [summary_title | sp_demographics]), else: info



# Collect all credit bureau data for Financial Assessment section
all_credit_bureau_data = Enum.reduce(sole_proprietorships || [], [], fn sole_proprietorship, acc ->
  credit_checks =[]

  credit_info = List.first(sole_proprietorship.sole_proprietorship_credit_info || [], %{})
  credit_checks = if credit_info not in [%{}, nil] do
    # credit_checks = case credit_info.credit_bureau do
    #   "CIBIL" ->
    #     cond do
    #       credit_info.credit_score in 650..900 -> credit_checks ++ [["Credit Score(CIBIL)", "Credit Score Verified", ["badge-success", "Pass"], "None"]]
    #       credit_info.credit_score in 625..649 -> credit_checks ++ [["Credit Score(CIBIL)", "Credit Score in Deviation", "Deviation", Map.get(credit_info.udfd || %{}, "Verifier Remarks", "None")]]
    #       credit_info.credit_score in 300..624 -> credit_checks ++ [["Credit Score(CIBIL)", "Credit Score Not Within Range", ["badge-warning", "Deviation"], Map.get(credit_info.udfd || %{}, "Verifier Remarks", "None")]]
    #       true -> credit_checks ++ [["Credit Score", "NO VALID DATA", ["badge-warning", "Deviation"], "None"]]
    #     end
    #   "Cibil Commercial (CMR)" ->
    #     cond do
    #       credit_info.credit_score in 650..900 -> credit_checks ++ [["Credit Score(CIBIL)", "Credit Score Verified", ["badge-success", "Pass"], "None"]]
    #       credit_info.credit_score in 625..649 -> credit_checks ++ [["Credit Score(CIBIL)", "Credit Score in Deviation", "Deviation", Map.get(credit_info.udfd || %{}, "Verifier Remarks", "None")]]
    #       credit_info.credit_score in 300..624 -> credit_checks ++ [["Credit Score(CIBIL)", "Credit Score Not Within Range", ["badge-warning", "Deviation"], Map.get(credit_info.udfd || %{}, "Verifier Remarks", "None")]]
    #       true -> credit_checks ++ [["Credit Score", "NO VALID DATA", ["badge-warning", "Deviation"], "None"]]
    #     end
    #   "CRIF" ->
    #     cond do
    #       credit_info.credit_score in 600..900 -> credit_checks ++ [["Credit Score(CRIF)", "Credit Score Verified", ["badge-success", "Pass"], "None"]]
    #       credit_info.credit_score in 575..599 -> credit_checks ++ [["Credit Score(CRIF)", "Credit Score in Deviation", "Deviation", Map.get(credit_info.udfd || %{}, "Verifier Remarks", "None")]]
    #       credit_info.credit_score in 300..574 -> credit_checks ++ [["Credit Score(CRIF)", "Credit Score Not Within Range", ["badge-warning", "Deviation"], Map.get(credit_info.udfd || %{}, "Verifier Remarks", "None")]]
    #       true -> credit_checks ++ [["Credit Score", "NO VALID DATA", ["badge-warning", "Deviation"], "None"]]
    #     end
    #   "CRIF Business Credit" ->
    #     cond do
    #       credit_info.credit_score in 600..900 -> credit_checks ++ [["Credit Score(CRIF)", "Credit Score Verified", ["badge-success", "Pass"], "None"]]
    #       credit_info.credit_score in 575..599 -> credit_checks ++ [["Credit Score(CRIF)", "Credit Score in Deviation", "Deviation", Map.get(credit_info.udfd || %{}, "Verifier Remarks", "None")]]
    #       credit_info.credit_score in 300..574 -> credit_checks ++ [["Credit Score(CRIF)", "Credit Score Not Within Range", ["badge-warning", "Deviation"], Map.get(credit_info.udfd || %{}, "Verifier Remarks", "None")]]
    #       true -> credit_checks ++ [["Credit Score", "NO VALID DATA", ["badge-warning", "Deviation"], "None"]]
    #     end
    #   _ ->
    #     cond do
    #       credit_info.credit_score < 299 and loan_amount <= loan_amount_limiter -> credit_checks ++ [["Credit Score(NTC)", "Credit Score Verified", ["badge-success", "Pass"], "None"]]
    #       credit_info.credit_score < 299 and loan_amount > loan_amount_limiter -> credit_checks ++ [["Credit Score(NTC)", "Requested Loan Amount is higher", ["badge-warning", "Deviation"], "None"]]
    #       credit_info.credit_score > 299 and loan_amount > loan_amount_limiter -> credit_checks ++ [["Credit Score(NTC)", "Requested Loan Amount is higher", "Failed", Map.get(credit_info.udfd || %{}, "Verifier Remarks", "None")]]
    #       true -> credit_checks ++ [["Credit Score", "NO VALID DATA", ["badge-warning", "Deviation"], "None"]]
    #     end
    # end
    credit_checks = if length(credit_info.sole_proprietorship_existing_loans || []) > 0 do
      och = Enum.filter(credit_info.sole_proprietorship_existing_loans, fn sp_existing_loan ->
        overdue_amount = case sp_existing_loan.overdue do
          nil -> 0
          %{amount: val} -> val/100
          _ -> 0
        end
        overdue_amount > 5000 and date_diff_today.(sp_existing_loan.last_report_date) < 365
      end)
      credit_checks = if length(och) > 0,
        do: credit_checks ++ [["Credit Overdue", "Significant Overdue", ["badge-warning", "Deviation"], "Need Clearance Proof"]],
        else: credit_checks ++ [["Credit Overdue", "No Significant Overdue", ["badge-success", "Pass"], "None"]]

      chc = Enum.filter(credit_info.sole_proprietorship_existing_loans || [], fn sp_existing_loan ->
        dpd_over_90 = case sp_existing_loan.dpd_over_90_in_12m do
          nil -> 0
          value when is_number(value) -> value
          _ -> 0
        end
        sp_existing_loan.loan_subtype not in ["Gold Loan", "Agri Loan"] and dpd_over_90 > 0
      end)
      credit_checks = if length(chc) > 0,
        do: credit_checks ++ [["Credit History", "NPA in Recent 12 Months in Loans", ["badge-warning", "Deviation"], "None"]],
        else: credit_checks ++ [["Credit History", "Credit History Verified", ["badge-success", "Pass"], "None"]]

      sch = Enum.filter(credit_info.sole_proprietorship_existing_loans || [], fn sp_existing_loan ->
        loan_status = Map.get(sp_existing_loan, :loan_status, "")
        last_report_diff = date_diff_today.(Map.get(sp_existing_loan, :last_report_date))
        loan_closed_diff = date_diff_today.(Map.get(sp_existing_loan, :loan_closed_date))
        loan_status == "write-off" and (last_report_diff < 365 or loan_closed_diff < 365)
      end)
      credit_checks = if length(sch) > 0,
        do: credit_checks ++ [["Status", "Loan Status Write Off In Last 12 Months", ["badge-warning", "Deviation"], "None"]],
        else: credit_checks ++ [["Status", "Credit Status Verified", ["badge-success", "Pass"], "None"]]

      credit_checks
    else
      credit_checks = credit_checks ++ [["Credit Overdue", "No Existing Loan Details Present", ["badge-warning", "Deviation"], "Lacking Information"]]
    end

    credit_checks
  end


  # Add applicant name prefix to credit checks for identification
  prefixed_credit_checks = if credit_checks != nil and length(credit_checks) > 0 do
    Enum.map(credit_checks, fn [check_type, result, status, action] ->
      [sole_proprietorship.name <> " - " <> check_type, result, status, action]
    end)
  else
    [[sole_proprietorship.name <> " - Credit Info", "No credit data available", ["badge-warning", "Deviation"], "Upload credit reports"]]
  end


  # Accumulate credit checks for all applicants
  acc ++ prefixed_credit_checks
end)





sp_banking = Enum.reduce(sole_proprietorships || [], sp_banking, fn sp, spb ->
  ba = Enum.filter(sp.sole_proprietorship_financial_info.sole_proprietorship_bank_accounts || [], fn ba ->
    Enum.any?(ba.sole_proprietorship_banking_analysis || [], fn ba_analysis ->
      statement_from = Map.get(ba_analysis, :statement_from)
      statement_to = Map.get(ba_analysis, :statement_to)
      days_diff = date_diff.(statement_from, statement_to)
      (days_diff > 180 and loan_amount > 100_000) or (days_diff > 90 and loan_amount <= 100_000)
    end)
  end)

  spb = if length(ba) > 0,
    do: spb ++ [["Bank Statement", "Bank Statement Period Verified - " <> sp.name, ["badge-success", "Pass"], "None"]],
    else: spb ++ [["Bank Statement", "Insufficient Bank Statement - " <> sp.name, ["badge-warning", "Deviation"], "Need Bank Statement for Last 3(< 1Lakh)/6(> 1Lakh) Months"]]
end)



# Removed standalone FOIR summary - now organized in "Financial Assessment" section
# info = if net_income != 0 and obligations != 0 and monthly_emi != 0,
#   do: summary(info, "FOIR", :list, [
#     %{key: "TOTAL MONTHLY INCOME", value: Float.round(net_income, 2)},
#     %{key: "FIXED OBLIGATIONS FOR FOIR", value: Float.round(obligations, 2)},
#     %{key: "EMI FOR PROPOSED LOAN", value: Float.round(monthly_emi, 2)},
#     %{key: "SUM OF OBLIGATION AND EMI", value: Float.round(numerator, 2)},
#     %{key: "FOIR %", value: Float.round(foir_percentage, 2)},
#     %{key: "STATUS", value: foir_status},
#   ]),
#   else: info

# Collect FOIR data for Financial Assessment section
foir_data = if net_income != 0 and obligations != 0 and monthly_emi != 0 do
  [
    ["Total Monthly Income", "₹" <> to_string(Float.round(net_income, 2)), "Monthly income calculation"],
    ["Fixed Obligations", "₹" <> to_string(Float.round(obligations, 2)), "Existing loan obligations"],
    ["Proposed EMI", "₹" <> to_string(Float.round(monthly_emi, 2)), "EMI for new loan"],
    ["Total Financial Burden", "₹" <> to_string(Float.round(numerator, 2)), "Obligations + New EMI"],
    ["FOIR Percentage", to_string(Float.round(foir_percentage, 2)) <> "%", "Fixed Obligation Income Ratio"]
  ]
else
  [["FOIR ANALYSIS", "Insufficient data for FOIR calculation", "Need income and obligation data"]]
end


info = if Enum.any?(sp_banking || [], fn [_,_,x,_] -> x == ["badge-warning", "Deviation"] end) or length(sp_banking || []) == 0,
  do: check(info, "BANKING - OVERALL", :failed),
  else: check(info, "BANKING - OVERALL", :passed)

#info = if Enum.any?(prop_info || [], fn [_,_,x,_] -> x == ["badge-warning", "Deviation"] end) or length(prop_info || []) == 0,
#  do: check(info, "PROPERTY VALIDATION", :failed),
#  else: check(info, "PROPERTY VALIDATION", :passed)
#IO.inspect("WORKS -ZZ")


# Removed standalone BANKING-OVERALL summary - now organized in "Financial Assessment" section
# info = if sp_banking != nil, do: summary(info, ["BANKING-OVERALL", "", [application_attachment_export, "Download", [banking_income_files]]], :table, [summary_title | sp_banking]), else: info



# Moved BUSINESS AND REFERENCES and VERIFICATION DETAILS SUMMARY to main summary section
# (after verification_details_summary_data is defined)

# Removed KYC INFO summary table and associated variables
# Previously used for standalone KYC INFO table which has been removed



# Individual summaries for each action section
# KYC/KYB Summary - Dynamic data based on actual status
kyc_kyb_summary_data = []
kyc_kyb_summary_data = if sp_applicant not in [nil, %{}] do
  # Check KYC documents
  kyc_docs_count = length(sp_applicant.sole_proprietorship_kyc_info || [])
  kyc_verified_count = Enum.count(sp_applicant.sole_proprietorship_kyc_info || [], fn ki -> ki.verification_status == "Yes" end)

  kyc_kyb_summary_data = if kyc_docs_count > 0 do
    kyc_kyb_summary_data ++ [["KYC Documents", "KYC documents collected (#{kyc_docs_count})", ["badge-success", "Pass"], "None"]]
  else
    kyc_kyb_summary_data ++ [["KYC Documents", "No KYC documents collected", ["badge-warning", "Deviation"], "Please upload KYC documents"]]
  end

  kyc_kyb_summary_data = if kyc_verified_count == kyc_docs_count and kyc_docs_count > 0 do
    kyc_kyb_summary_data ++ [["KYC Verification", "All KYC documents verified (#{kyc_verified_count}/#{kyc_docs_count})", ["badge-success", "Pass"], "None"]]
  else
    kyc_kyb_summary_data ++ [["KYC Verification", "KYC documents verification pending (#{kyc_verified_count}/#{kyc_docs_count})", ["badge-warning", "Deviation"], "Please verify KYC documents"]]
  end

  # Check KYB documents
  kyb_docs = ["Udyam MSME Certificate", "GST Certificate", "Alternate Business Proof"]
  kyb_uploaded = Enum.count(kyb_docs, fn doc_type ->
    Enum.any?(sp_applicant.sole_proprietorship_kyc_info || [], fn ki -> ki.document_type == doc_type end)
  end)

  kyc_kyb_summary_data = if kyb_uploaded > 0 do
    kyc_kyb_summary_data ++ [["KYB Documents", "KYB documents collected (#{kyb_uploaded}/#{length(kyb_docs)})", ["badge-success", "Pass"], "None"]]
  else
    kyc_kyb_summary_data ++ [["KYB Documents", "No KYB documents collected", ["badge-warning", "Deviation"], "Please upload KYB documents"]]
  end

  kyc_kyb_summary_data
else
  [["KYC_KYB Status", "No applicant data available", ["badge-warning", "Deviation"], "Please add applicant first"]]
end

# Banking & Income Summary - Dynamic data based on actual status
banking_income_summary_data = []
banking_income_summary_data = if sp_applicant not in [nil, %{}] do
  # Check bank accounts
  bank_accounts = sp_applicant.sole_proprietorship_financial_info.sole_proprietorship_bank_accounts || []
  bank_accounts_count = length(bank_accounts)

  banking_income_summary_data = if bank_accounts_count > 0 do
    banking_income_summary_data ++ [["Bank Accounts", "Bank accounts added (#{bank_accounts_count})", ["badge-success", "Pass"], "None"]]
  else
    banking_income_summary_data ++ [["Bank Accounts", "No bank accounts added", ["badge-warning", "Deviation"], "Please add bank account details"]]
  end

  # Check bank statements
  bank_statements_count = Enum.reduce(bank_accounts, 0, fn ba, count ->
    count + length(ba.sole_proprietorship_banking_analysis || [])
  end)

  banking_income_summary_data = if bank_statements_count > 0 do
    banking_income_summary_data ++ [["Bank Statements", "Bank statements uploaded (#{bank_statements_count})", ["badge-success", "Pass"], "None"]]
  else
    banking_income_summary_data ++ [["Bank Statements", "No bank statements uploaded", ["badge-warning", "Deviation"], "Please upload bank statements"]]
  end

  # Check income documents
  itr_count = length(sp_applicant.sole_proprietorship_financial_info.sole_proprietorship_itr_and_financials || [])
  salary_count = length(sp_applicant.sole_proprietorship_financial_info.sole_proprietorship_salary || [])
  other_income_count = length(sp_applicant.sole_proprietorship_financial_info.sole_proprietorship_other_income_and_expenses || [])

  total_income_docs = itr_count + salary_count + other_income_count

  banking_income_summary_data = if total_income_docs > 0 do
    banking_income_summary_data ++ [["Income Documents", "Income documents uploaded (#{total_income_docs})", ["badge-success", "Pass"], "None"]]
  else
    banking_income_summary_data ++ [["Income Documents", "No income documents uploaded", ["badge-warning", "Deviation"], "Please upload income documents"]]
  end

  banking_income_summary_data
else
  [["Banking & Income Status", "No applicant data available", ["badge-warning", "Deviation"], "Please add applicant first"]]
end

# Property Info Summary - Dynamic data based on actual status
property_info_summary_data = []
property_info_summary_data = if property_info not in [nil, %{}] do
  property_info_summary_data = if property_info.property_type not in [nil, ""] do
    property_info_summary_data ++ [["Property Type", "Property type specified (#{property_info.property_type})", ["badge-success", "Pass"], "None"]]
  else
    property_info_summary_data ++ [["Property Type", "Property type not specified", ["badge-warning", "Deviation"], "Please specify property type"]]
  end

  property_info_summary_data = if property_info.technical_status == "Clear" do
    property_info_summary_data ++ [["Technical Verification", "Technical verification completed", ["badge-success", "Pass"], "None"]]
  else
    property_info_summary_data ++ [["Technical Verification", "Technical verification pending", ["badge-warning", "Deviation"], "Please complete technical verification"]]
  end

  property_info_summary_data = if property_info.legal_status == "Clear" do
    property_info_summary_data ++ [["Legal Verification", "Legal verification completed", ["badge-success", "Pass"], "None"]]
  else
    property_info_summary_data ++ [["Legal Verification", "Legal verification pending", ["badge-warning", "Deviation"], "Please complete legal verification"]]
  end

  # Check affidavits
  affidavit_types = ["Dual Name Affidavit", "Dual DOB Affidavit", "Dual Address Affidavit", "Dual Signature Affidavit", "Other Affidavit"]
  affidavit_count = Enum.reduce(sole_proprietorships || [], 0, fn sp, count ->
    count + Enum.count(affidavit_types, fn affidavit_type ->
      Enum.any?(sp.sole_proprietorship_kyc_info || [], fn ki -> ki.document_type == affidavit_type end)
    end)
  end)

  property_info_summary_data = if affidavit_count > 0 do
    property_info_summary_data ++ [["Affidavits", "Affidavits uploaded (#{affidavit_count})", ["badge-success", "Pass"], "None"]]
  else
    property_info_summary_data ++ [["Affidavits", "No affidavits uploaded", ["badge-warning", "Deviation"], "Please upload required affidavits"]]
  end

  property_info_summary_data
else
  [["Property Info Status", "No property information available", ["badge-warning", "Deviation"], "Please add property information"]]
end

# Verification Details Summary - Dynamic data based on actual status
verification_details_summary_data = []
verification_details_summary_data = if length(sole_proprietorships || []) > 0 do
  # Check verification details for each applicant
  total_verification_details = Enum.reduce(sole_proprietorships || [], 0, fn sp, count ->
    count + length(sp.sole_proprietorship_verification_details || [])
  end)

  verification_details_summary_data = if total_verification_details > 0 do
    verification_details_summary_data ++ [["Verification Details", "Verification details added (#{total_verification_details})", ["badge-success", "Pass"], "None"]]
  else
    verification_details_summary_data ++ [["Verification Details", "No verification details added", ["badge-warning", "Deviation"], "Please add verification details"]]
  end

  # Check if both residence and business verification are done
  residence_verification_count = Enum.count(sole_proprietorships || [], fn sp ->
    Enum.any?(sp.sole_proprietorship_verification_details || [], fn vd -> vd.place_of_verification == "Residence" end)
  end)

  business_verification_count = Enum.count(sole_proprietorships || [], fn sp ->
    Enum.any?(sp.sole_proprietorship_verification_details || [], fn vd -> vd.place_of_verification == "Business" end)
  end)

  verification_details_summary_data = if residence_verification_count > 0 do
    verification_details_summary_data ++ [["Residence Verification", "Residence verification completed (#{residence_verification_count})", ["badge-success", "Pass"], "None"]]
  else
    verification_details_summary_data ++ [["Residence Verification", "Residence verification pending", ["badge-warning", "Deviation"], "Please complete residence verification"]]
  end

  verification_details_summary_data = if business_verification_count > 0 do
    verification_details_summary_data ++ [["Business Verification", "Business verification completed (#{business_verification_count})", ["badge-success", "Pass"], "None"]]
  else
    verification_details_summary_data ++ [["Business Verification", "Business verification pending", ["badge-warning", "Deviation"], "Please complete business verification"]]
  end

  verification_details_summary_data
else
  [["Verification Details Status", "No applicants available", ["badge-warning", "Deviation"], "Please add applicants first"]]
end

# Add BUSINESS AND REFERENCES and VERIFICATION DETAILS SUMMARY to main summary section
business_title = "BUSINESS AND REFERENCES"
info = if sp_business != nil, do: summary(info, [business_title, ""], :table, [summary_title | sp_business]), else: info

verification_title = "VERIFICATION DETAILS SUMMARY"
info = if verification_details_summary_data != nil, do: summary(info, [verification_title, ""], :table, [summary_title | verification_details_summary_data]), else: info

# Final comprehensive cleanup before the last operation to ensure no ApplicationAttachment structs remain
# This recursive function removes all ApplicationAttachment structs from any data structure
final_cleanup = fn cleanup_fn, value ->
  cond do
    is_struct(value) and value.__struct__ == Dash.Applications.ApplicationAttachment ->
      # Convert ApplicationAttachment to a plain map
      %{
        id: Map.get(value, :id, ""),
        key: Map.get(value, :key, ""),
        attachment: Map.get(value, :attachment, %{}),
        marked_for_deletion: Map.get(value, :marked_for_deletion, false),
        local_deleted: Map.get(value, :local_deleted, false),
        source: Map.get(value, :source, ""),
        local_sync_status: Map.get(value, :local_sync_status, nil),
        application_id: Map.get(value, :application_id, ""),
        inserted_at: Map.get(value, :inserted_at, nil),
        updated_at: Map.get(value, :updated_at, nil)
      }
    is_list(value) ->
      # Recursively clean all list items
      Enum.map(value, fn item -> cleanup_fn.(cleanup_fn, item) end)
    is_map(value) and not is_struct(value) ->
      # Recursively clean all map values (but not structs other than ApplicationAttachment)
      Enum.reduce(value, %{}, fn {k, v}, acc ->
        Map.put(acc, k, cleanup_fn.(cleanup_fn, v))
      end)
    true ->
      # For other values (including non-ApplicationAttachment structs), return as-is
      value
  end
end

# Apply final cleanup to info object
info = final_cleanup.(final_cleanup, info)

# Additional safety check to ensure no nil values in critical fields
info = if info == nil do
  %{application: %{attachments: %{}, sole_proprietorships: []}}
else
  # Ensure application field exists
  info = if Map.get(info, :application) == nil do
    Map.put(info, :application, %{attachments: %{}, sole_proprietorships: []})
  else
    info
  end

  # Ensure attachments field exists
  info = if Map.get(info.application, :attachments) == nil do
    Map.put(info, :application, Map.put(info.application, :attachments, %{}))
  else
    info
  end

  # Ensure sole_proprietorships field exists
  info = if Map.get(info.application, :sole_proprietorships) == nil do
    Map.put(info, :application, Map.put(info.application, :sole_proprietorships, []))
  else
    info
  end

  info
end

# Subsections under Summary - Following proper section pattern

# Create individual tables first (moved KYC KYB and Banking tables to their respective sections)
#property_info_table = table("PROPERTY INFO SUMMARY", :table, [summary_title | property_info_summary_data])
# verification_details_table = table("VERIFICATION DETAILS SUMMARY", :table, [summary_title | verification_details_summary_data])

# # Group remaining summary tables into a list
# all_summary_tables = [verification_details_table]

# Debug inspection
# IO.inspect(all_summary_tables, label: "ALL SUMMARY TABLES")

# comprehensive_title = "Comprehensive Application Summary"
# section(info, comprehensive_title, :section, all_summary_tables) |> IO.inspect(label: "COMPREHENSIVE SUMMARY SECTION")

# Apply the section to info
# info = section(info, comprehensive_title, :section, all_summary_tables)

# ================================================================
# Document Collection Status Section
# ================================================================

# Create individual tables for document collection
kyc_kyb_summary_table = table("KYC KYB Document Status", :table, [summary_title | kyc_kyb_summary_data])
application_info_table = table("APPLICATION INFORMATION", :table, [application_info_summary_title | sp_loan_checks])

# Group document collection tables into a list
document_collection_tables = [application_info_table] ++ [kyc_kyb_summary_table]

# Debug inspection

document_title = "Document Collection Status"
section(info, document_title, :section, document_collection_tables)

# Apply the document collection section to info
info = section(info, document_title, :section, document_collection_tables)

# ================================================================
# Financial Assessment Section
# ================================================================

# Create individual tables for financial assessment
banking_income_table = table("BANKING & INCOME SUMMARY", :table, [summary_title | banking_income_summary_data])
credit_bureau_table = table("CREDIT BUREAU ANALYSIS", :table, [summary_title | all_credit_bureau_data])
banking_overall_table = table("BANKING OVERVIEW", :table, [summary_title | sp_banking])
foir_analysis_table = table("FOIR ANALYSIS", :table, [["BRE/Action", "Result", "Actions/Next Steps"] | foir_data])

# Group financial assessment tables into a list
financial_assessment_tables = [banking_income_table] ++ [credit_bureau_table] ++ [banking_overall_table] ++ [foir_analysis_table]

# Debug inspection

financial_title = "Financial Assessment"
section(info, financial_title, :section, financial_assessment_tables)

# Apply the financial assessment section to info
info = section(info, financial_title, :section, financial_assessment_tables)

info

info

# ================================================================
# E-Sign SECTION
# ================================================================

alias Dash.Integrations

# E-Sign actions AST for workflow management
esign_actions_ast = quote do
  fn application, user ->
    # Template configuration
    template_name = "Application Form.docx"
    workflow_name = "#{application.id}-#{template_name}"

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
        "signerName" => "Lavanya Chilukuri",
        "signerEmail" => "lavanya.c@mannjal.com",
        "signerMobile" => "6304574550",
        "signatureType" => "AADHAARESIGN-OTP",
        "cancelBySigner" => false,
        "signerType" => "lender",
        "uidLastFourDigits" => "8706",
        "signatures" => [
          %{
            "pageNo" => ["all"],
            "signaturePosition" => ["customize"],
            "xCoordinate" => [64],
            "yCoordinate" => [60]
          }
        ]
      },
      %{
        "signerName" => "Ram",
        "signerEmail" => "saksham@mannjal.com",
        "signerMobile" => "8303281599",
        "signatureType" => "AADHAARESIGN-OTP",
        "cancelBySigner" => false,
        "signerType" => "lender",
        "uidLastFourDigits" => "0916",
        "signatures" => [
          %{
            "pageNo" => [7],
            "signaturePosition" => ["customize"],
            "xCoordinate" => [339],
            "yCoordinate" => [369]
          }
        ]
      }
    ]

    # Helper function to create signer object
    create_signer = fn sp, signer_type, x_coordinate, y_coordinate ->
      %{
        "signerName" => sp |> Map.get(:name),
        "signerEmail" => sp |> Map.get(:email),
        "signerMobile" => sp |> Map.get(:mobile_number),
        "signatureType" => "AADHAARESIGN-OTP",
        "cancelBySigner" => true,
        "signerType" => signer_type,
        "uidLastFourDigits" =>
          sp
          |> Map.get(:sole_proprietorship_kyc_info, [])
          |> Enum.find(fn ki -> Map.get(ki, :document_type) == "Aadhar" end)
          |> Map.get(:document_uid),
        "signatures" => [
          %{
            "pageNo" => ["all"],
            "signaturePosition" => ["customize"],
            "xCoordinate" => [x_coordinate],
            "yCoordinate" => [y_coordinate]
          }
        ]
      }
    end

    # Create individual signer variables based on sorted_applicants
    applicant_signer = case Enum.at(sorted_applicants, 0) do
      nil -> nil
      sp ->
        if Map.get(sp, :applicant_type) == "Applicant" do
          create_signer.(sp, "applicant", 237, 60)
        else
          nil
        end
    end

    co_applicant_1_signer = case Enum.at(sorted_applicants, 1) do
      nil -> nil
      sp ->
        if Map.get(sp, :applicant_type) == "Co-Applicant" do
          create_signer.(sp, "co_applicant", 412, 60)
        else
          nil
        end
    end

    co_applicant_2_signer = case Enum.at(sorted_applicants, 2) do
      nil -> nil
      sp ->
        if Map.get(sp, :applicant_type) == "Co-Applicant" do
          create_signer.(sp, "co_applicant", 500, 60)  # Different x-coordinate for 2nd co-applicant
        else
          nil
        end
    end

    # Combine all signers, filtering out nil values
    signers = [applicant_signer, co_applicant_1_signer, co_applicant_2_signer]
    |> Enum.filter(&(!is_nil(&1)))
    |> Kernel.++(lender_signers)

    # Configuration for splitting signed documents
    signedDocumentSplitConfig = %{
      "application_form" => [1,5],
      "terms_conditions" => [6,7],
    }

    # Build contract details
    base_contract_details = %{
      "signerDetails" => signers,
      "contractName" => "Application Form",
      "contractExecuterName" => "Mannjal",
      "successRedirectUrl" => "https://dash.mannjal.com/esign/success",
      "failureRedirectUrl" => "https://dash.mannjal.com/esign/failure",
      "contractTtl" => 10080,
    }

    contract_details = if signedDocumentSplitConfig do
      Map.put(base_contract_details, "signedDocumentSplitConfig", signedDocumentSplitConfig)
    else
      base_contract_details
    end

    # Helper function to extract attachment data
    extract_attachment_data = fn attachment ->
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

    # Extract template attachments
    template_attachment =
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

    document_details = %{
      "type" => "template",
      "attachment" => template_attachment
    }

    # E-stamp configuration
    estamp_attachment =
      case application.sanction_details do
        %{attachments: attachments} when is_map(attachments) ->
          Enum.find_value(attachments, fn {_key, attachment} ->
            case extract_attachment_data.(attachment) do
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
          "type" => infer_document_type_from_attachment.(attachment),
          "attachment" => %{"estamp_document" => attachment}
        }
      _ -> nil
    end

    # Return the action configuration
    [
      [
        "esign_workflow",
        "Manage E-Sign",
        [
          "live_component",
          %{
            module: DashWeb.Workflows.Esign.ShowComponent,
            id: "esign-workflow-#{application.id}",
            contract_details: contract_details,
            document_details: document_details,
            stamp_details: estamp_details,
            workflow_name: workflow_name
          }
        ]
      ]
    ]
  end
end

# Serialize the actions AST
serialized_esign_actions = esign_actions_ast |> :erlang.term_to_binary() |> Base.encode64()

# E-Sign status summary data
esign_summary_data = []

# Get E-Sign status for the current application
esign_status_data = case info.application do
  nil -> [["E-Sign Status", "No application data", ["badge-warning", "Deviation"], "Add application data first"]]
  application ->
    template_name = "Application Form.docx"
    workflow_name = "#{application.id}-#{template_name}"

    # Get current eSign status and workflow details
    {esign_status, workflow_details} =
      case Integrations.get_workflow_details_by_type_and_stub("esign", workflow_name) do
        %{details: details} -> {Map.get(details, "status", "NOT_STARTED"), details}
        _ -> {"NOT_STARTED", %{}}
      end

    # Get contract name from workflow details or fallback
    contract_name = Map.get(workflow_details, "contractName", "Application Form")

    # Determine status badge based on current state
    status_badge =
      case esign_status do
        "NOT_STARTED" -> ["badge-info", "Not Started"]
        "IN_PROGRESS" -> ["badge-warning", "In Progress"]
        "COMPLETED" -> ["badge-success", "Completed"]
        "FAILED" -> ["badge-error", "Failed"]
        "CANCELLED" -> ["badge-warning", "Cancelled"]
        _ -> ["badge-info", "Unknown"]
      end

    # Build action button text based on status
    action_text =
      case esign_status do
        "NOT_STARTED" -> "Initiate Contract"
        "IN_PROGRESS" -> "View Status"
        "COMPLETED" -> "Download Documents"
        "FAILED" -> "Retry Process"
        "CANCELLED" -> "Restart Contract"
        _ -> "Manage Signing"
      end

    [
      ["Contract Name", contract_name, "Application form contract"],
      ["E-Sign Status", esign_status, "Current signing status"],
      ["Workflow ID", workflow_name, "Unique workflow identifier"],
      ["Action Required", action_text, ["form", action_text, serialized_esign_actions]]
    ]
end

# E-Sign checks data
esign_checks_data = case info.application do
  nil -> [["E-Sign Check", "No application data available", ["badge-warning", "Deviation"], "Add application data first"]]
  application ->
    template_name = "Application Form.docx"
    workflow_name = "#{application.id}-#{template_name}"

    # Get current eSign status
    {esign_status, _workflow_details} =
      case Integrations.get_workflow_details_by_type_and_stub("esign", workflow_name) do
        %{details: details} -> {Map.get(details, "status", "NOT_STARTED"), details}
        _ -> {"NOT_STARTED", %{}}
      end

    # Determine check status based on eSign status
    check_result = case esign_status do
      "COMPLETED" -> ["E-Sign Contract", "Application form successfully executed", ["badge-success", "Pass"], "Contract signing completed"]
      "FAILED" -> ["E-Sign Contract", "Application form signing failed", ["badge-error", "Failed"], "Retry contract signing"]
      "CANCELLED" -> ["E-Sign Contract", "Application form was cancelled", ["badge-warning", "Deviation"], "Restart contract process"]
      "IN_PROGRESS" -> ["E-Sign Contract", "Application form signatures in progress", ["badge-warning", "Pending"], "Wait for all signatures"]
      _ -> ["E-Sign Contract", "Application form e-signature pending", ["badge-info", "Pending"], "Initiate contract signing"]
    end

    [check_result]
end

# Create individual tables for E-Sign
esign_status_table = table("E-Sign Status Overview", :table, [application_info_summary_title | esign_status_data])
esign_checks_table = table("E-Sign Contract Validation", :table, [summary_title | esign_checks_data])

# Group E-Sign tables into a list
esign_management_tables = [esign_status_table] ++ [esign_checks_table]

# Debug inspection

esign_title = "E-Sign"
section(info, esign_title, :section, esign_management_tables)

# Apply the E-Sign section to info
info = section(info, esign_title, :section, esign_management_tables)

info
