#LOAN Requirment Informations
<%= Map.get(@application,  :id)%> (Mannjal application id - dash auto generation id)
<%= Map.get(@application, :lender_unique_id) %>

<%= Map.get(@application, :inserted_at) %> - For Login Date
<%= @application.inserted_at |> Calendar.strftime("%d/%m/%Y") %>


<%= applicant(@borrowers, "Applicant", 0) |> get(:name) %>

<%= Map.get(@application, :branch_name) || "Chennai" %>

<%= Map.get(@application, :branch_name) %>
<%= Map.get(@application, :loan_requirements, %{}) |> udf() |> Map.get("Product**") %>
<%= Map.get(@application, :loan_requirements, %{}) |> Map.get(:end_use) %>
<%= Map.get(@application,  :primary_borrower) || ""  %>

<%= Map.get((Map.get(@application, :loan_requirements, %{}) |> udf()) || %{}, "Product**") %>


only for SAMFIN <%= (Map.get(@application, :loan_requirement, %{}) || %{}) |> udf() |> get("SAMFIN ARN") %>

<%= (Map.get(@application, :loan_requirement, %{}) || %{}) |> udf() |> get("SAMFIN ARN Date") %>

<%= (Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_amount, %{amount: 0}) |> return_amount() %>
<%= (Map.get(@application, :loan_requirement, %{}) || %{}) |> udf() |> get("Loan Amount in Words*") %> - Udf must be created in that section. If UDF is not created then it wont work.
<%= (Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_amount, %{amount: 0}) |> return_amount() %>
<%= (Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_tenure) %>
<%= (Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_interest) %>
<%= (Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:affordable_emi) %>


<%= (Map.get(@application, :loan_requirement, %{}) || %{}) |> udf() |> Map.get(:applied_loan_tenure) %>


<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:father_name) |> then(&if(&1 == nil, do: "", else: &1)) |> String.split(" ") |> List.first() %>

#Applicant/Co-applicant informations
<%= applicant(@borrowers, "Applicant", 0) |> udf() |> get("Salutation*") %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:father_name) |> then(&if(&1 == nil, do: "", else: &1)) |> String.split(" ") |> List.first() %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:father_name) |> then(&if(&1 == nil, do: "", else: &1)) |> String.split(" ") |> then(&if(length(&1) == 3, do: Enum.at(&1, 1), else: "")) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:father_name) |> then(&if(&1 == nil, do: "", else: &1)) |> String.split(" ") |> then(&if(length(&1) >1, do: List.last(&1), else: "")) %>


<%= applicant(@borrowers, "Applicant", 0) |> get(:name) %> (for Full Name)
<%= applicant(@borrowers, "Co-Applicant", 1) |> get(:name) %> (for Full Name)

<%= applicant(@borrowers, "Applicant", 0) |> get(:name) |> then(&if(&1 == nil, do: "", else: &1)) |> String.split(" ") |> List.first() %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:name) |> then(&if(&1 == nil, do: "", else: &1)) |> String.split(" ") |> List.first() %>

<%= applicant(@borrowers, "Applicant", 0) |> get(:name) |> then(&if(&1 == nil, do: "", else: &1)) |> String.split(" ") |> then(&if(length(&1) == 3, do: Enum.at(&1, 1), else: "")) %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:name) |> then(&if(&1 == nil, do: "", else: &1)) |> String.split(" ") |> then(&if(length(&1) >1, do: List.last(&1), else: "")) %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:dob) %>
<%= applicant(@borrowers, "Co-Applicant", 1) |> get(:dob) %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:gender) %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:mobile_number) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:mobile_number) %>

<%= applicant(@borrowers, "Applicant", 0) |> get(:email) %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:educational_qualification) %>
<%= applicant(@borrowers, "Applicant", 0)|> udf() |> get("Occupation**") %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:marital_status) %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:profile_segment) %>

<%= applicant(@borrowers, "Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:no_of_dependents) %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:no_members) %>
<%= applicant(@borrowers, "Applicant", 0) |> current_address() %>
<%= applicant(@borrowers, "Applicant", 0) |>get(:current_address) |> get(:pincode) %>
<%= applicant(@borrowers, "Applicant", 0) |>get(:current_address) |> get(:city)%>
<%= applicant(@borrowers, "Applicant", 0) |>get(:current_address) |> get(:district) %>
<%= applicant(@borrowers, "Applicant", 0) |>get(:current_address) |> get(:state) %>
<%= applicant(@borrowers, "Applicant", 0) |>get(:current_address) |> get(:lat_long) %>

<%= get(get(applicant(@borrowers, "Applicant", 0), :current_address) || %{}, :lat_long) %>

#Address Split
<%= String.slice(applicant(@borrowers, "Applicant", 0) |> current_address(), 0, 40) %> #for 1st 40 characters
<%= String.slice(applicant(@borrowers, "Applicant", 0) |> current_address(), 40, 40) %> #for 2nd 40 characters (41 to 80)

<%= String.slice(applicant(@borrowers, "Co-Applicant", 0) |> current_address(), 0, 40) %> #for 1st 40 characters
<%= String.slice(applicant(@borrowers, "Co-Applicant", 0) |> current_address(), 40, 40) %> #for 2nd 40 characters (41 to 80)
<%= applicant(@borrowers, "Co-Applicant", 0) |>get(:current_address) |> get(:pincode) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |>get(:current_address) |> get(:city)%>
<%= applicant(@borrowers, "Co-Applicant", 0) |>get(:current_address) |> get(:district) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |>get(:current_address) |> get(:state) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |>get(:current_address) |> get(:lat_long) %>


<%= String.slice(applicant(@borrowers, "Co-Applicant", 0) |> permanent_address(), 0, 40) %>
<%= String.slice(applicant(@borrowers, "Co-Applicant", 0) |> permanent_address(), 40, 40) %>


<%= applicant(@borrowers, "Co-Applicant", 0) |>get(:permanent_address) |> get(:pincode) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |>get(:permanent_address) |> get(:city) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |>get(:permanent_address) |> get(:district) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |>get(:permanent_address) |> get(:state) %>


<%= applicant(@borrowers, "Applicant", 0) |> get(:profile_segment) %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:relationship_with_applicant) %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay) %>
<%= applicant(@borrowers, "Applicant", 0) |> udf() |> get("Personal & Family Info**") %>
<%= applicant(@borrowers, "Applicant", 0) |> kyc_info_list() |> kyc_filter("PAN") |> get(:document_uid) %>
<%= applicant(@borrowers, "Applicant", 0) |> kyc_info_list() |> Enum.reduce([], fn x, acc -> acc ++ [x.document_type] end) |> List.to_string() %>
<%= applicant(@borrowers, "Applicant", 0) |> business_info() |> udf() |> get("Incorporation Date*") %>
<%= applicant(@borrowers, "Applicant", 0) |> business_info() |> udf() |> get("Sector**") %>

<%= applicant(@borrowers, "Applicant", 0) |> business_info() |> get(:business_name) %>
<%= applicant(@borrowers, "Applicant", 0) |> business_info() |> get(:years_in_business) %>
<%= applicant(@borrowers, "Applicant", 0) |> business_info() |> Map.get(:sole_proprietorship_office_address, []) %>

<%= get((applicant(@borrowers, "Applicant", 0) |> business_info()) || %{}, :office_type) %>
<%= get((applicant(@borrowers, "Co-Applicant", 0) |> business_info()) || %{}, :office_type) %>


<%= String.slice(applicant(@borrowers, "Applicant", 0) |> business_info() |> Map.get(:sole_proprietorship_office_address, []), 0, 40) %>
<%= String.slice(applicant(@borrowers, "Applicant", 0) |> business_info() |> Map.get(:sole_proprietorship_office_address, []), 40, 40) %>


<%= (applicant(@borrowers, "Applicant", 0) |> business_info() |> Map.get(:sole_proprietorship_office_address, []) |> List.first() |> get(:pincode)) %>
<%= (applicant(@borrowers, "Applicant", 0) |> business_info() |> Map.get(:sole_proprietorship_office_address, []) |> List.first() |> get(:city)) %>
<%= (applicant(@borrowers, "Applicant", 0) |> business_info() |> Map.get(:sole_proprietorship_office_address, []) |> List.first() |> get(:district)) %>
<%= (applicant(@borrowers, "Applicant", 0) |> business_info() |> Map.get(:sole_proprietorship_office_address, []) |> List.first() |> get(:state)) %>
<%= applicant(@borrowers, "Applicant", 0) |> financial_info() |> gst() |> gst_returns() |> gst_analysis() |> get(:turnover) %>
<%= applicant(@borrowers, "Applicant", 0) |> kyc_info_list() |> kyc_filter("Udhyam") |> get(:document_uid) %>
<%= applicant(@borrowers, "Applicant", 0) |> kyc_info_list() |> kyc_filter("Aadhar") |> get(:document_uid) %>
<%= applicant(@borrowers, "Applicant", 0) |> kyc_info_list() |> kyc_filter("PAN") |> get(:document_uid) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:name) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> kyc_info_list() |> kyc_filter("Aadhar") |> get(:document_uid) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> kyc_info_list() |> kyc_filter("PAN") |> get(:document_uid) %>

Loan Fee Details
<%= (Map.get(@application, :loan_application_fee, []) || []) |> Enum.find(fn x -> x.fee_type == "Processing" end) |> get(:fee_amount) |> return_amount() %>
<%= (Map.get(@application, :loan_application_fee, []) || []) |> Enum.find(fn x -> x.fee_type == "Monitoring" end) |> get(:fee_amount) |> return_amount() %>


<%= (Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get("Sanction Reference No*") %>


<%= (Map.get(@application, :loan_application_fee, []) || []) |> Enum.find(fn x -> x.fee_type == "Documentation & Client Visit Charges" end) |> get(:fee_amount) |> return_amount() %>
<%= (Map.get(@application, :loan_application_fee, []) || []) |> Enum.find(fn x -> x.fee_type == "Insurance" end) |> get(:fee_amount) |> return_amount() %>

<%= (Map.get(@application, :sanction_details, %{}) || %{}) |> Map.get(:annualized_percentage_rate) %>%

<%= (Map.get(@application, :sanction_details, %{}) || %{}) |> Map.get(:loan_amount) %>

Credit Info
<%= applicant(@borrowers, "Applicant", 0) |> get(:name) %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_bureau) %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score) %>
<%= applicant(@borrowers, "Applicant", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:scored_score_date) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:name) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_bureau) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:scored_score_date) %>

Existing Loans
<%= applicant(@borrowers, "Applicant", 0) |> credit_info() |> existing_loans(0) |> get(:lender_name) %>
<%= applicant(@borrowers, "Applicant", 0) |> credit_info() |> existing_loans(0) |> get(:loan_type) %>
<%= applicant(@borrowers, "Applicant", 0) |> credit_info() |> get(:sole_proprietorship_existing_loans ) |> List.first |>  get(:loan_amount ) %>
<%= applicant(@borrowers, "Applicant", 0) |> credit_info() |> existing_loans(0) |> get(:outstanding_amount) |> return_amount() %>
<%= applicant(@borrowers, "Applicant", 0) |> credit_info() |> existing_loans(0) |> get(:monthly_obligations) |> return_amount() %>
<%= applicant(@borrowers, "Applicant", 0) |> credit_info() |> existing_loans(0) |> get(:obligated_for_foir) %>

FOIR
<%= foir(@application.summary, "Data Extracted & Validated") |> get("total_monthly_income") %> -  mention summary header correctly
<%= foir(@application.summary, "Data Extracted & Validated") |> get("sum_of_obligation_and_emi") %>
<%= foir(@application.summary, "Data Extracted & Validated") |> get("foir_percentage") %>
<%= foir(@application.summary, "Data Extracted & Validated") |> get("fixed_obligation_for_foir") %>


FOIR (For Kamal Fincap)
<%= foir(@application.summary, "Credit Appraisal Completed - Kamal FinCap") |> get("total_monthly_income") %> -  mention summary header correctly
<%= foir(@application.summary, "Credit Appraisal Completed - Kamal FinCap") |> get("sum_of_obligation_and_emi") %>
<%= foir(@application.summary, "Credit Appraisal Completed - Kamal FinCap") |> get("foir_percentage") %>
<%= foir(@application.summary, "Credit Appraisal Completed - Kamal FinCap") |> get("fixed_obligation_for_foir") %>


Bank Account Details
<%= applicant(@borrowers, "Applicant", 0) |> financial_info() |> bank_account() |> get(:bank_name) %>
<%= applicant(@borrowers, "Applicant", 0) |> financial_info() |> bank_account() |> get(:account_number) %>
<%= applicant(@borrowers, "Applicant", 0) |> financial_info() |> bank_account() |> get(:account_holder_name) %>
<%= applicant(@borrowers, "Applicant", 0) |> financial_info() |> bank_account() |> get(:account_type) %>
<%= applicant(@borrowers, "Applicant", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:average_bank_balance) |> return_amount() %>
<%= applicant(@borrowers, "Applicant", 0) |> financial_info() |> bank_account() |> get(:account_age) %>
<%= applicant(@borrowers, "Applicant", 0) |> financial_info() |> bank_account() |> get(:ifsc_code) %>
<%= applicant(@borrowers, "Applicant", 0) |> financial_info() |> bank_account() |> get(:branch_name) %>


<%= applicant(@borrowers, "Applicant", 0) |> financial_info() |> bank_account() |> udf() |> get("NACH UMRN*") %>
Verification Info
<%= applicant(@borrowers, "Applicant", 0) |> verification_details(0) |> get(:name_of_person_contacted) %>
<%= applicant(@borrowers, "Applicant", 0) |> verification_details(0) |> get(:relationship_with_borrowers) %>
<%= applicant(@borrowers, "Applicant", 0) |> verification_details(0) |> get(:contact_no) %>
<%= applicant(@borrowers, "Applicant", 0) |> verification_details(0) |> get(:address_pincode) %>
<%= applicant(@borrowers, "Applicant", 0) |> verification_details(0) |> get(:visit_on) |> Calendar.strftime("%d/%m/%Y") %>
<%= applicant(@borrowers, "Applicant", 0) |> verification_details(0) |> get(:place_of_verification) %>
<%= applicant(@borrowers, "Applicant", 0) |> verification_details(0) |> get(:verification_status) %>
<%= applicant(@borrowers, "Applicant", 0) |> verification_details(0) |> get(:verification_comments) %>

Assets
<%= applicant(@borrowers, "Applicant", 0) |> udf() |> get("Immovable Properties**") %>
<%= applicant(@borrowers, "Applicant", 0) |> udf() |> get("Movable Assets**") %>
<%= applicant(@borrowers, "Applicant", 0) |> udf() |> get("Electronics / Consumer Durables Assets**") %>
<%= applicant(@borrowers, "Applicant", 0) |> udf() |> get("Liquid Assets**") %>


<%= (Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get("LSA Ref No*") %>
<%= (Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get("Sanction Reference No*") %>

<%= (Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get("Sanction Reference No*") %>

<%= applicant(@borrowers, "Co-Applicant", 0) |> verification_details(0) |> get(:name_of_person_contacted) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> verification_details(0) |> get(:contact_no) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> verification_details(1) |> get(:name_of_person_contacted) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> verification_details(1) |> get(:contact_no) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> verification_details(1) |> get(:relationship_with_borrowers) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> verification_details(2) |> get(:name_of_person_contacted) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> verification_details(2) |> get(:contact_no) %>
<%= applicant(@borrowers, "Co-Applicant", 0) |> verification_details(2) |> get(:relationship_with_borrowers) %>

<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay) do nil -> ""; months when is_integer(months) -> Float.round(months / 12, 2); _ -> "" end %>

<%= case applicant(@borrowers, "Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay) do nil -> ""; months when is_integer(months) -> Float.round(months / 12); _ -> "" end %>

<%= case applicant(@borrowers, "Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay) do nil -> ""; months when is_integer(months) -> round(months / 12); _ -> "" end %>

<%= case applicant(@borrowers, "Co-Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay) do nil -> ""; months when is_integer(months) -> round(months / 12); _ -> "" end %>

<%= (applicant(@borrowers, "Applicant", 0) |> business_info() |> get(:years_in_business) || 0) * 12 %>
<%= (applicant(@borrowers, "Co-Applicant", 0) |> business_info() |> get(:years_in_business) || 0) * 12 %>

<%= if dob = applicant(@borrowers, "Co-Applicant", 0) |> get(:dob), do: Date.utc_today().year - dob.year - if Date.utc_today() < %Date{dob | year: Date.utc_today().year}, do: 1, else: 0 %>
<%= if dob = applicant(@borrowers, "Co-Applicant", 1) |> get(:dob), do: Date.utc_today().year - dob.year - if Date.utc_today() < %Date{dob | year: Date.utc_today().year}, do: 1, else: 0 %>


#Split the period_of stay in months into Years and months seperately. (example if value is 18 months, result will be 1-2 years, 8 months)
<%= if months = applicant(@borrowers, "Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay), do: "#{div(months, 12)}-#{div(months, 12) + 1} years" %>
<%= if months = applicant(@borrowers, "Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay), do: "#{rem(months, 12)} months" %>

<%= if months = applicant(@borrowers, "Co-Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay), do: "#{div(months, 12)}-#{div(months, 12) + 1} years" %>
<%= if months = applicant(@borrowers, "Co-Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay), do: "#{rem(months, 12)} months" %>


<%= (Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []) || []) |> Enum.find(fn x -> Map.get(x, :place_of_verification) == "Office" end) |> get(:name_of_person_contacted) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []) || [], fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :name_of_person_contacted) %>

<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :name_of_person_contacted) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :contact_no) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :address_pincode) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :relationship_with_borrowers) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :verified_vintage) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :verification_status) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :tpc_reference) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :verification_comments) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :visit_by) %>
<%= case get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :visit_on) do nil -> ""; d -> Calendar.strftime(d, "%d-%m-%Y") end %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :visit_at) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :verification_by) %>
<%= case get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 0), :verification_on) do nil -> ""; d -> Calendar.strftime(d, "%d-%m-%Y") end %>

<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :name_of_person_contacted) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :contact_no) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :address_pincode) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :relationship_with_borrowers) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :verified_vintage) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :verification_status) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :tpc_reference) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :verification_comments) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :visit_by) %>
<%= case get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :visit_on) do nil -> ""; d -> Calendar.strftime(d, "%d-%m-%Y") end %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :visit_at) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :verification_by) %>
<%= case get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Office" end), 1), :verification_on) do nil -> ""; d -> Calendar.strftime(d, "%d-%m-%Y") end %>

<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :name_of_person_contacted) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :contact_no) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :address_pincode) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :relationship_with_borrowers) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :verified_vintage) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :verification_status) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :tpc_reference) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :verification_comments) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :visit_by) %>
<%= case get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :visit_on) do nil -> ""; d -> Calendar.strftime(d, "%d-%m-%Y") end %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :visit_at) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :verification_by) %>
<%= case get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :verification_on) do nil -> ""; d -> Calendar.strftime(d, "%d-%m-%Y") end %>


<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :name_of_person_contacted) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :contact_no) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :address_pincode) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :relationship_with_borrowers) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :verified_vintage) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :verification_status) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :tpc_reference) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :verification_comments) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :visit_by) %>
<%= case get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :visit_on) do nil -> ""; d -> Calendar.strftime(d, "%d-%m-%Y") end %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :visit_at) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :verification_by) %>
<%= case get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :place_of_verification) == "Residence" end), 0), :verification_on) do nil -> ""; d -> Calendar.strftime(d, "%d-%m-%Y") end %>



<%= if (val = get(applicant(@borrowers, "Co-Applicant", 0), :profile_segment)) && String.starts_with?(to_string(val), "Self Employed"), do: "Yes", else: "No" %>


<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :relationship_with_borrowers) in ["Neighbour", "Friend"] end), 0), :name_of_person_contacted) %>

<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :relationship_with_borrowers) in ["Neighbour", "Friend"] end), 0), :relationship_with_borrowers) %>

<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :relationship_with_borrowers) in ["Neighbour", "Friend"] end), 0), :verification_comments) %>

<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :relationship_with_borrowers) in ["Neighbour", "Friend"] end), 0), :name_of_person_contacted) %>






<%= String.slice(applicant(@borrowers, "Applicant", 0) |> business_info() |> Map.get(:sole_proprietorship_office_address, []) |> List.first() |> get(:address), 0, 40) %>
<%= String.slice(applicant(@borrowers, "Applicant", 0) |> business_info() |> Map.get(:sole_proprietorship_office_address, []) |> List.first() |> get(:address), 40, 40) %>

<%= case get(List.first(Map.get(business_info(applicant(@borrowers, "Applicant", 0)) || %{}, :sole_proprietorship_office_address) || []), :address) do nil -> ""; val -> String.slice(val, 0, 40) end %>
<%= case get(List.first(Map.get(business_info(applicant(@borrowers, "Applicant", 0)) || %{}, :sole_proprietorship_office_address) || []), :address) do nil -> ""; val -> String.slice(val, 40, 40) end %>
<%= get(List.first(Map.get(business_info(applicant(@borrowers, "Applicant", 0)) || %{}, :sole_proprietorship_office_address) || []) || %{}, :pincode) %>
<%= get(List.first(Map.get(business_info(applicant(@borrowers, "Applicant", 0)) || %{}, :sole_proprietorship_office_address) || []) || %{}, :city) %>
<%= get(List.first(Map.get(business_info(applicant(@borrowers, "Applicant", 0)) || %{}, :sole_proprietorship_office_address) || []) || %{}, :district) %>
<%= get(List.first(Map.get(business_info(applicant(@borrowers, "Applicant", 0)) || %{}, :sole_proprietorship_office_address) || []) || %{}, :state) %>



<%= case get(List.first(Map.get(business_info(applicant(@borrowers, "Co-Applicant", 0)) || %{}, :sole_proprietorship_office_address) || []), :address) do nil -> ""; val -> String.slice(val, 0, 40) end %>
<%= case get(List.first(Map.get(business_info(applicant(@borrowers, "Co-Applicant", 0)) || %{}, :sole_proprietorship_office_address) || []), :address) do nil -> ""; val -> String.slice(val, 40, 40) end %>
<%= get(List.first(Map.get(business_info(applicant(@borrowers, "Co-Applicant", 0)) || %{}, :sole_proprietorship_office_address) || []) || %{}, :pincode) %>
<%= get(List.first(Map.get(business_info(applicant(@borrowers, "Co-Applicant", 0)) || %{}, :sole_proprietorship_office_address) || []) || %{}, :city) %>
<%= get(List.first(Map.get(business_info(applicant(@borrowers, "Co-Applicant", 0)) || %{}, :sole_proprietorship_office_address) || []) || %{}, :district) %>
<%= get(List.first(Map.get(business_info(applicant(@borrowers, "Co-Applicant", 0)) || %{}, :sole_proprietorship_office_address) || []) || %{}, :state) %>



<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :relationship_with_borrowers) in ["Neighbour", "Friend"] end), 0), :name_of_person_contacted) %>

<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :relationship_with_borrowers) in ["Neighbour", "Friend"] end), 0), :contact_no) %>



<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :relationship_with_borrowers) in ["Neighbour", "Friend"] end), 0), :verified_vintage) %>

<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :relationship_with_borrowers) in ["Neighbour", "Friend"] end), 0), :verification_status) %>

<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :relationship_with_borrowers) in ["Neighbour", "Friend"] end), 1), :relationship_with_borrowers) %>
<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :relationship_with_borrowers) in ["Neighbour", "Friend"] end), 1), :contact_no) %>



<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :relationship_with_borrowers) in ["Neighbour", "Friend"] end), 1), :verified_vintage) %>

<%= get(Enum.at(Enum.filter(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_verification_details, []), fn x -> Map.get(x, :relationship_with_borrowers) in ["Neighbour", "Friend"] end), 1), :verification_status) %>

<%= case {get(applicant(@borrowers, "Applicant", 0), :gender), get(applicant(@borrowers, "Applicant", 0), :marital_status)} do {"Male", _} -> "Mr"; {"Female", "Married"} -> "Mrs"; {"Female", _} -> "Miss"; _ -> "" end %>

<%= case {get(applicant(@borrowers, "Co-Applicant", 0), :gender), get(applicant(@borrowers, "Applicant", 0), :marital_status)} do {"Male", _} -> "Mr"; {"Female", "Married"} -> "Mrs"; {"Female", _} -> "Miss"; _ -> "" end %>


<%= get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_employment_info, []), 0), :employer_name) %>
<%= get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_employment_info, []), 0), :total_experience) %>
<%= get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_employment_info, []), 0), :current_experience) %>
<%= get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_employment_info, []), 0), :designation) %>

<%= get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_other_income_and_expenses, []), 0), :net_monthly_income) %>
<%= get(get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_other_income_and_expenses, []), 0), :sole_proprietorship_business_expenses), :total_business_expenses) %>


<%= get(Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_employment_info, []), 0), :employment_type) %>
<%= get(Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_employment_info, []), 0), :employer_name) %>
<%= get(Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_employment_info, []), 0), :employment_category) %>
<%= get(Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_employment_info, []), 0), :designation) %>
<%= get(Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_employment_info, []), 0), :current_experience) %>
<%= get(Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_employment_info, []), 0), :total_experience) %>


<%= get(Map.get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_other_income_and_expenses, []), 0)[:sole_proprietorship_business_expenses] || %{}, :total_business_expenses) %>

<%= get(Map.get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_other_income_and_expenses, []), 0)[:sole_proprietorship_business_expenses] || %{}), :total_business_expenses)) %>

<%= get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_other_income_and_expenses, []), 0), :net_monthly_income) %>

<%= get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_other_income_and_expenses, []), 0), :net_monthly_income) %>

<%= get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_other_income_and_expenses, []), 0), :net_monthly_income) %>


<%= get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_salary, []), 0), :net_salary) %>
<%= get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_salary, []), 0), :net_salary) %>


<%= (get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_salary, []), 0), :net_salary) || 0) * 12 %>

<%= get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_salary, []), 0), :gross_fixed_salary) %>

<%= (get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_salary, []), 0), :gross_fixed_salary) || 0) * 12 %>

<%= get(get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_other_income_and_expenses, []), 0)[:sole_proprietorship_personal_expenses] || %{}, :total_personal_expense)) %>



<%= get(Enum.at(Map.get(@application, :property_info, []), 0), :property_type) %>
<%= get(Enum.at(Map.get(@application, :property_info, []), 0), :legal_ownership_title_document) %>
<%= get(Enum.at(Map.get(@application, :property_info, []), 0), :agreement_value) %>
<%= get(Enum.at(Map.get(@application, :property_info, []), 0), :property_seller_name) %>
<%= get(Enum.at(Map.get(@application, :property_info, []), 0), :property_age) %>
<%= get(Enum.at(Map.get(@application, :property_info, []), 0), :residual_age) %>
<%= get(Enum.at(Map.get(@application, :property_info, []), 0), :final_collateral_value) %>

<%= if months = applicant(@borrowers, "Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay), do: if(div(months, 12) >= 10, do: "10+ Years", else: "#{div(months, 12)}-#{div(months, 12) + 1} Years") %>
<%= if months = applicant(@borrowers, "Co-Applicant", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay), do: if(div(months, 12) >= 10, do: "10+ Years", else: "#{div(months, 12)}-#{div(months, 12) + 1} Years") %>

<%= if dob = applicant(@borrowers, "Co-Applicant", 0) |> get(:dob), do: Calendar.strftime(dob, "%d/%m/%Y") %>
<%= if years = applicant(@borrowers, "Co-Applicant", 0) |> business_info() |> get(:years_in_business), do: if(years >= 10, do: "10+ Years", else: "#{years}-#{years + 1} Years") %>

<%= get(get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_family_info) || %{}, :accomodation_type) %>

<%= get(get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_family_info) || %{}, :accomodation_type) %>

<%= case get(Map.get(@application, :sanction_details, %{}), :tenure_type) do "Days" -> "Daily"; "Months" -> "Monthly"; _ -> "" end %>


<%= case Date.from_iso8601((Map.get(@application, :sanction_details, %{}) |> udf() |> get("Repayment Starts From**")) || "") do {:ok, d} -> Calendar.strftime(d, "%d"); _ -> "" end %>


<%= case get(Enum.at(Map.get(@application, :disbursal_details, []), 0), :multiple_disbursals) do true -> "Multiple Tranche"; _ -> "Single Tranche" end %>


<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "Sector**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "Industry**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "Sub Industry**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "Nature of Business/Occupation**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "Risk Profile**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "Per day Sale**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "PSL Type**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "No. of Working Days (Month)") %>

<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "Risk Profile**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "Sector**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "Industry**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "Sub Industry**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "Nature of Business/Occupation**") %>

<%= if get(applicant(@borrowers, "Co-Applicant", 0), :name) == get(Enum.at(Map.get(@application, :property_info, []), 0), :property_seller_name), do: "Yes", else: "No" %>

<%= case get((Enum.at(Map.get(@application, :property_info, []), 0) |> udf()), "Property Address*") do nil -> ""; addr -> String.slice(addr, 0, 40) end %>

<%= get(Enum.at(Map.get(@application, :property_info, []), 0) |> udf(), "property Address*") %>
<%= get(Enum.at(Map.get(@application, :property_info, []), 0) |> udf(), "Pincode*") %>
<%= get(Enum.at(Map.get(@application, :property_info, []), 0) |> udf(), "City*") %>
<%= get(Enum.at(Map.get(@application, :property_info, []), 0) |> udf(), "District*") %>
<%= get(Enum.at(Map.get(@application, :property_info, []), 0) |> udf(), "State*") %>

<%= get(Enum.at(Map.get(@application, :property_info, []), 0), :agreement_value) %>
<%= get(Enum.at(Map.get(@application, :property_info, []), 0) |> udf(), "Carpet Area*") %>
<%= get(Enum.at(Map.get(@application, :property_info, []), 0) |> udf(), "Lat Long*") %>

<%= case get(Enum.at(Map.get(@application, :property_info, []), 0), :legal_status) do nil -> "Not Available"; _ -> "Available" end %>

<%= if (get(Enum.at(Map.get(@application, :property_info, []), 0), :documents) || []) != [], do: "Yes", else: "No" %>




<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_employment_info, []), 0) |> udf()), "No of Years Of Employer Existence") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_employment_info, []), 0) |> udf()), "No of Employer Branches") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_employment_info, []), 0) |> udf()), "No of Employees") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 0), :sole_proprietorship_employment_info, []), 0) |> udf()), "Employee Posting Location") %>



<%= get(applicant(@borrowers, "Applicant", 0) || %{}, :spouse_name) %>
<%= get(applicant(@borrowers, "Applicant", 0) || %{}, :father_name) %>
<%= get(applicant(@borrowers, "Applicant", 0) || %{}, :mother_name) %>


<%= get(applicant(@borrowers, "Co-Applicant", 0) || %{}, :spouse_name) %>
<%= get(applicant(@borrowers, "Co-Applicant", 0) || %{}, :father_name) %>
<%= get(applicant(@borrowers, "Co-Applicant", 0) || %{}, :mother_name) %>


<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 1), :sole_proprietorships, []), 0) |> udf()), "Distance from Branch") %>
<%= Enum.join(get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 1), :sole_proprietorships, []), 0) |> udf()), "Asset Seen at Residence") || [], ", ") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 1), :sole_proprietorships, []), 0) |> udf()), "Residential Type**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 1), :sole_proprietorships, []), 0) |> udf()), "Locality Type**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorships, []), 0) |> udf()), "Standard of Living") %>


<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 1), :sole_proprietorships, []), 0) |> udf()), "Distance from Branch") %>
<%= Enum.join(get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 1), :sole_proprietorships, []), 0) |> udf()), "Asset Seen at Residence") || [], ", ") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 1), :sole_proprietorships, []), 0) |> udf()), "Residential Type**") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 1), :sole_proprietorships, []), 0) |> udf()), "Locality Type**") %>

<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 2), :sole_proprietorship_verification_details, []), 0) |> udf()), "Address Traceability") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 2), :sole_proprietorship_verification_details, []), 0) |> udf()), "Is Address Correct") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 2), :sole_proprietorship_verification_details, []), 0) |> udf()), "House Entry") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 2), :sole_proprietorship_verification_details, []), 0) |> udf()), "Customer Behaviour") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Co-Applicant", 2), :sole_proprietorship_verification_details, []), 0) |> udf()), "Market Feedback") %>

<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), 0) |> udf()), "Address Traceability") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), 0) |> udf()), "Is Address Correct") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), 0) |> udf()), "House Entry") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), 0) |> udf()), "Customer Behaviour") %>
<%= get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_verification_details, []), 0) |> udf()), "Market Feedback") %>


<%= case get((Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_business_info, []), 0) |> udf()), "PSL Type**") do nil -> "No"; "" -> "No"; _ -> "Yes" end %>


<%= ((Map.get(Enum.find(Map.get(@application, :loan_application_fee, []) || [], fn x -> x.fee_type == "Processing" end) || %{}, :fee_amount) |> return_amount()) * 100 / 118) %>
<%= ((Map.get(Enum.find(Map.get(@application, :loan_application_fee, []) || [], fn x -> x.fee_type == "Insurance" end) || %{}, :fee_amount) |> return_amount()) * 100 / 118) %>

<%= (Map.get(@application, :loan_application_fee, []) || []) |> Enum.find(fn x -> x.fee_type == "Documentation & Client Visit Charges" end) |> get(:fee_amount) |>


<%= round((Map.get(Enum.find(Map.get(@application, :loan_application_fee, []) || [], fn x -> x.fee_type == "Processing" end) || %{}, :fee_amount) |> return_amount()) * 100 / 118) %>

<%= round((Map.get(Enum.find(Map.get(@application, :loan_application_fee, []) || [], fn x -> x.fee_type == "Documentation & Client Visit Charges" end) || %{}, :fee_amount) |> return_amount()) * 100 / 118) %>

<%= round((Map.get(Enum.find(Map.get(@application, :loan_application_fee, []) || [], fn x -> x.fee_type == "Insurance" end) || %{}, :fee_amount) |> return_amount()) * 100 / 118) %>


<%= round((Map.get(@application, :loan_application_fee, []) || []) |> then(&Enum.sum(Enum.map(["Processing", "Monitoring"], fn type -> return_amount(Map.get(Enum.find(&1, fn x -> x.fee_type == type end) || %{}, :fee_amount)) || 0 end))) * 100 / 118) %>

<%= (Map.get(@application, :loan_application_fee, []) || [])
|> then(&Enum.sum(Enum.map(["Processing", "Monitoring"], fn type ->
  return_amount(Map.get(Enum.find(&1, fn x -> x.fee_type == type end) || %{}, :fee_amount)) || 0
end)))
|> then(&(round(&1 * 100 / 118))) %>

<%= round((Map.get(@application, :loan_application_fee, []) || []) |> then(&(Enum.sum(Enum.map(["Processing", "Monitoring"], fn type -> return_amount(Map.get(Enum.find(&1, fn x -> x.fee_type == type end) || %{}, :fee_amount)) || 0 end))) * 100 / 118)) %>


<%= get("Incorporation Date*", udf(business_info(applicant(@borrowers, "Applicant", 0)))) | strftime: "%m/%d/%Y" %>

<%= get("Incorporation Date*", udf(business_info(applicant(@borrowers, "Applicant", 0)))) | date: "%m/%d/%Y" %>

<%= applicant(@borrowers, "Applicant", 0) |> business_info() |> get(:date_of_incorporation) |> format_date("MM/dd/yyyy") %>


<%= applicant(@borrowers, "Applicant", 0) |> business_info() |> udf() |> get("Incorporation Date*") |> then(&if is_binary(&1), do: Date.from_iso8601!(&1), else: &1) |> Calendar.strftime("%m/%d/%Y") %>


<%= Map.get(Enum.at(Map.get(@application, :sole_proprietorship_other_income_and_expenses, []), 0) || %{}, "income_source") %>

<%= Map.get(Enum.at(Map.get(@applicant, :sole_proprietorship_other_income_and_expenses, []), 0) || %{}, :income_source) %>

<%= get(Enum.at(Map.get(applicant(@borrowers, "Applicant", 0), :sole_proprietorship_other_income_and_expenses, []), 0), :income_source) %>


<%= applicant(@borrowers, "Co-Applicant", 0) |> get(:sole_proprietorship_credit_info) |> first() |> udf() |> get("Credit History Remarks*") %>

<%= round((get(Enum.find(get(credit_info(applicant(@borrowers, "Applicant", 0)), :sole_proprietorship_existing_loans) || [], fn x -> get(x, :loan_type) == "Personal Loan" end) || %{}, :loan_amount) |> return_amount()) * 0.02) %>
