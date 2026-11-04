borrowers = Map.get(info.application, :borrowers, [])
companies = Map.get(info.application, :companies, [])
partnership_firms = Map.get(info.application, :partnership_firms, [])
sole_proprietorships = Map.get(info.application, :sole_proprietorships, [])

# Not used for EV Finserv
cm_average_bank_balance = 100_000
pf_average_bank_balance = 100_000
sp_average_bank_balance = 100_000
sales_threshold = 10_000
credit_score = 725
avg_monthly_credits = 10
avg_monthly_debits = 5
account_balance_threshold = 50_000

# Applicable values
loan_amount_limiter = 160_000
bkyc_list = ["GST", "Udhyam", "Shop & Establishment"]

# Util functions - TODO - move to code base
# Converts money struct to amount value
return_amount = fn x ->
  %{amount: val} = x
  val/100
end

# Loan amount converted from money struct
loan_amount = Map.get(info.application.loan_requirement || %{}, :applied_loan_amount, %{amount: 0}) |> return_amount.()
loan_requirement = info.application.loan_requirement || %{}

property_info =
  case Map.get(info.application, :property_info) || Map.get(info.application, "property_info") do
    [first | _] -> first
    %{} = rec -> rec
    _ -> %{}
  end

# Date difference from today
date_diff_today = fn
  nil -> 0
  x -> Date.diff(Date.utc_today(), x)
end

# Date difference between 2 dates
date_diff = fn
  nil, nil -> 0
  x, y -> Date.diff(y, x)
end

# Calculate Age from birthday
calculate_age = fn
  nil -> 0
  x -> ((Date.diff(Date.utc_today(), x)) / 365) |> floor
end

# Calculate interest rate using loan amount, annual interest rate and tenure in months
calculate_emi = fn
  amount, annual_interest_rate, tenure_in_months ->
    monthly_interest_rate = annual_interest_rate / (12 * 100)
    numerator = amount * monthly_interest_rate * :math.pow(1 + monthly_interest_rate, tenure_in_months)
    denominator = :math.pow(1 + monthly_interest_rate, tenure_in_months) - 1
    emi = numerator / denominator
    emi
end

udf = fn
  data ->
    Map.get(data || %{}, :udfd, %{}) || %{}
end

# Validator function to check if a param in the udf map is nil or empty
validate_udf_params = fn udf, param, val ->
  value = Map.get(udf, param, nil)
  if value not in [nil, ""] and value == val, do: true, else: false
end

sp_applicant =
  Enum.find(sole_proprietorships || [], fn sp ->
    (Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")) == "Applicant"
  end) || %{}

sp_kyc_info =
  Map.get(sp_applicant, :sole_proprietorship_kyc_info) ||
    Map.get(sp_applicant, "sole_proprietorship_kyc_info") ||
    []

IO.inspect(Map.get(info.application, :sanction_details) || Map.get(info.application, "sanction_details"), label: "SANCTIONED LOAN AMOUNT")

checklist_title = ["Document Name",  "Available/NA(Not Available)", "Document Link", "Comments"]
sanction_details = Map.get(info.application, :sanction_details) || Map.get(info.application, "sanction_details") || %{}
sanction_details_id = Map.get(sanction_details, :id) || Map.get(sanction_details, "id")

attachments =
  Map.get(sanction_details, :attachments) ||
    Map.get(sanction_details, "attachments") ||
    %{}

attachment_client_name = fn att ->
  case att do
    %{} = map ->
      Map.get(map, :client_name) || Map.get(map, "client_name") || ""

    _ ->
      ""
  end
end

name_contains_any? = fn name, terms ->
  name = if is_binary(name), do: name, else: to_string(name || "")

  Enum.any?(terms, fn term ->
    String.contains?(name, term)
  end)
end

credit_attachment =
  attachments
  |> Enum.filter(fn {_k, v} -> name_contains_any?.(attachment_client_name.(v), ["Credit", "credit", "CREDIT"]) end)
  |> Enum.into(%{})

ops_attachment =
  attachments
  |> Enum.filter(fn {_k, v} -> name_contains_any?.(attachment_client_name.(v), ["Ops", "ops", "OPS"]) end)
  |> Enum.into(%{})

legal_attachment =
  attachments
  |> Enum.filter(fn {_k, v} -> name_contains_any?.(attachment_client_name.(v), ["Legal", "legal", "LEGAL"]) end)
  |> Enum.into(%{})

aadhar_attachment =
  attachments
  |> Enum.filter(fn {_k, v} -> name_contains_any?.(attachment_client_name.(v), ["Adhar", "Aadhar", "aadhar"]) end)
  |> Enum.into(%{})

application_form =
  attachments
  |> Enum.filter(fn {_k, v} ->
    name_contains_any?.(attachment_client_name.(v), ["Application Form", "Application", "app"])
  end)
  |> Enum.into(%{})

bm_declaration =
  attachments
  |> Enum.filter(fn {_k, v} ->
    name_contains_any?.(attachment_client_name.(v), ["BM declaration", "BM Delcaration", "BM"])
  end)
  |> Enum.into(%{})

sa_udf = udf.(sanction_details)

credit_options = Map.get(sa_udf, "Credit Docs**", []) || []
ops_options = Map.get(sa_udf, "Ops Docs**", []) || []

# BRE helpers: section-wired document availability (Property section)
property_attachments = Map.get(property_info, :attachments) || Map.get(property_info, "attachments") || %{}
property_info_id = Map.get(property_info, :id) || Map.get(property_info, "id")

normalize_attachment_name = fn value ->
  case value do
    nil -> nil
    "" -> nil
    name when is_binary(name) -> name |> String.trim() |> String.downcase()
    name -> name |> to_string() |> String.trim() |> String.downcase()
  end
end

attachment_label = fn att ->
  case att do
    map when is_map(map) ->
      [
        Map.get(map, :client_name),
        Map.get(map, "client_name"),
        Map.get(map, :name),
        Map.get(map, "name"),
        Map.get(map, :filename),
        Map.get(map, "filename"),
        Map.get(map, :original_filename),
        Map.get(map, "original_filename")
      ]
      |> Enum.find(fn item -> item not in [nil, ""] end)

    name when is_binary(name) ->
      name

    _ ->
      nil
  end
end

name_matches_terms? = fn name, match_terms ->
  normalized_name = normalize_attachment_name.(name)

  if normalized_name in [nil, ""] do
    false
  else
    Enum.any?(match_terms, fn term ->
      normalized_term = normalize_attachment_name.(term)

      if normalized_term in [nil, ""] do
        false
      else
        String.contains?(normalized_name, normalized_term)
      end
    end)
  end
end

property_attachment_index =
  case property_attachments do
    at when is_map(at) ->
      Enum.reduce(at, %{}, fn {outer_key, outer_val}, acc ->
        acc =
          if is_map(outer_val) do
            label = attachment_label.(outer_val)

            if label not in [nil, ""] do
              Map.put(acc, outer_key, outer_val)
            else
              Enum.reduce(outer_val, acc, fn {inner_key, inner_val}, inner_acc ->
                if is_map(inner_val) do
                  inner_label = attachment_label.(inner_val)

                  if inner_label not in [nil, ""] do
                    Map.put(inner_acc, inner_key, inner_val)
                  else
                    inner_acc
                  end
                else
                  inner_acc
                end
              end)
            end
          else
            acc
          end

        acc
      end)

    _ ->
      %{}
  end

################# CREDIT DOCUMENTS #################
credit_list = []
credit_list = if "Application Form" in credit_options,
  do: credit_list ++ [["Application Form (Choice)", ["badge-error", "NA"], ["files", ["sanction_details", "attachments", sanction_details_id, "", application_form || %{}]], "Application Form Verified"]],
  else: credit_list ++ [["Application Form in .jpg format (Choice)", ["badge-error", "NA"], ["files", ["sanction_details", "attachments", sanction_details_id, "", credit_attachment || %{}]], "Application Form Missing"]]

  ############### FILL IN THE DETAILS #################

credit_list = if "Life Insurance" in credit_options,
  do: credit_list ++ [["HDFC Life Insurance form, Calsi & Consent letter", ["badge-info", "Available"], "Refer Credit docs zip file", "Insurance details verified"]],
  else: credit_list ++ [["HDFC Life Insurance form, Calsi & Consent letter", ["badge-info", "Available"], "NA", "Insurance documents Verified."]]

credit_list = if "Property Insurance" in credit_options,
  do: credit_list ++ [["Chola Property Insurance, Calsi", ["badge-info", "Available"], "Refer Credit docs zip file", "Property insurance validated"]],
  else: credit_list ++ [["Chola Property Insurance, Calsi", ["badge-error", "NA"], "NA", "Property insurance Missing."]]

credit_list = if "KYC Verification" in credit_options,
  do: credit_list ++ [["All KYC", ["badge-info", "Available"], "Refer Credit docs zip file", "KYC documents verified"]],
  else: credit_list ++ [["All KYC", ["badge-info", "Available"], "NA", "KYC complete"]]

credit_list = if "Aadhaar Masking" in credit_options,
  do: credit_list ++ [["Aadhaar Masking of Applicant and Co-applicant", ["badge-info", "Available"], "Refer Credit docs zip file", "Aadhaar masking validated"]],
  else: credit_list ++ [["Aadhaar Masking of Applicant and Co-applicant", ["badge-info", "Available"], "NA", "Aadhaar masking complete."]]

credit_list = if "Aadhaar Consent" in credit_options,
  do: credit_list ++ [["Aadhaar Consent letter", ["badge-info", "Available"], ["files", ["sanction_details", "attachments", sanction_details_id, "", aadhar_attachment || %{}]], "Aadhaar consent provided."]],
  else: credit_list ++ [["Aadhaar Consent letter", ["badge-info", "Available"], "NA", "Aadhaar consent Verified."]]

credit_list = if "Highmark" in credit_options,
  do: credit_list ++ [["Highmark of borrower and Co-borrower", ["badge-info", "Available"], "Refer Credit docs zip file", "Credit report verified"]],
  else: credit_list ++ [["Highmark of borrower and Co-borrower", ["badge-info", "Available"], "NA", "Highmark report Verified."]]

credit_list = if "BM PD Sheet + Self Declaration" in credit_options,
  do: credit_list ++ [["BM PD Sheet + Self Declaration (Choice)", ["badge-info", "Available"], ["files", ["sanction_details", "attachments", sanction_details_id, "", bm_declaration || %{}]], "BM PD Sheet + Self Declaration verified"]],
  else: credit_list ++ [["BM PD Sheet + Self Declaration (Choice)", ["badge-error", "NA"], "NA", "BM PD Sheet + Self Declaration missing."]]

credit_list = if "Credit PD Sheet" in credit_options,
  do: credit_list ++ [["Credit PD Sheet", ["badge-info", "Available"], "Refer Credit docs zip file", "Credit PD Sheet provided"]],
  else: credit_list ++ [["Credit PD Sheet", ["badge-info", "Available"], "NA", "Credit PD Sheet Verified."]]

credit_list = if "Reference Check" in credit_options,
  do: credit_list ++ [["Reference check & TVR", ["badge-info", "Available"], "Refer Credit docs zip file", "Reference check verified"]],
  else: credit_list ++ [["Reference check & TVR", ["badge-info", "Available"], "NA", "Reference check Verified."]]

credit_list = if "TVR Verification" in credit_options,
  do: credit_list ++ [["TVR signed by Credit Manager", ["badge-info", "Available"], "Refer Credit docs zip file", "TVR verified by Credit Manager"]],
  else: credit_list ++ [["TVR signed by Credit Manager", ["badge-error", "NA"], "NAe", "TVR not signed."]]

pan_present = Enum.any?(sp_kyc_info, fn ki -> Map.get(ki || %{}, :document_type, "") == "PAN" end)

credit_list = if pan_present do
  credit_list ++ [["FORM 60 for income earner", ["badge-info", "Available"], "Refer Credit docs zip file", "NOT APPLICABLE"]]
else
  credit_list = if "FORM 60" in credit_options,
    do: credit_list ++ [["FORM 60 for income earner", ["badge-info", "Available"], "Refer Credit docs zip file", "FORM 60 verified"]],
    else: credit_list ++ [["FORM 60 for income earner", ["badge-error", "NA"], "NA", "FORM 60 missing for income earner."]]
end

credit_list = if "Technical Report" in credit_options,
  do: credit_list ++ [["Signed Technical Report from the Valuator", ["badge-info", "Available"], "Refer Credit docs zip file", "Valuator's report verified"]],
  else: credit_list ++ [["Signed Technical Report from the Valuator", ["badge-info", "Available"], "NA", "Technical report Verified."]]

credit_list = if "Bank Passbook" in credit_options,
  do: credit_list ++ [["Updated Bank Passbook (Clear scan)r", ["badge-info", "Available"], "Refer Credit docs zip file", "Bank passbook verified"]],
  else: credit_list ++ [["Updated Bank Passbook (Clear scan)", ["badge-info", "Available"], "NA", "Clear scan verified"]]

credit_list = if "PMAY Kit" in credit_options,
  do: credit_list ++ [["PMAY kit (for Construction cases)", ["badge-info", "Available"], "Refer Credit docs zip file", "PMAY kit validated"]],
  else: credit_list ++ [["PMAY kit (for Construction cases)", ["badge-error", "NA"], "NA", "PMAY kit Missing for construction cases."]]

info = if Enum.any?(credit_list, fn [_,x,_,_] -> x == ["badge-info", "Available"] end) or length(credit_list || []) == 0,
  do: check(info, "CREDIT CHECKLIST", :failed),
  else: check(info, "CREDIT CHECKLIST", :passed)

info = summary(info, "Credit Documents Checklist", :table, [checklist_title | credit_list])
################# CREDIT DOCUMENTS #################


################# LEGAL DOCUMENTS #################
# Legal document rows are captured in Property Details UDC and rendered below.


################# OPS DOCUMENTS #################
ops_list = []
ops_list = if "PDC + NACH Status" in ops_options,
  do: ops_list ++ [["7 PDC and 3 NACH scan (favoring to Choice)*", ["badge-error", "NA"], "Refer Ops docs zip file", "PDC and NACH Scans Verified"]],
  else: ops_list ++ [["7 PDC and 3 NACH scan (favoring to Choice)*", ["badge-error", "NA"], "NA", "Scans Missing"]]

  ############### FILL IN THE DETAILS #################

ops_list = if "Sanction Letter" in ops_options,
  do: ops_list ++ [["Choice Sanction Letter @ duly signed by member*", ["badge-info", "Available"], ["files", ["sanction_details", "attachments", sanction_details_id, "", ops_attachment || %{}]], "Sanction letter verified"]],
  else: ops_list ++ [["Choice Sanction Letter @ duly signed by member*", ["badge-info", "Available"], "NA", "Sanction letter Verified"]]

ops_list = if "Sanction Condition" in ops_options,
  do: ops_list ++ [["Sanction condition as per Choice Sanction letter*", ["badge-info", "Available"], "Refer Ops docs zip file", "Sanction conditions verified"]],
  else: ops_list ++ [["Sanction condition as per Choice Sanction letter*", ["badge-info", "Available"], "NA", "Sanction conditions Verified"]]

ops_list = if "Loan Agreement" in ops_options,
  do: ops_list ++ [["Loan Agreement", ["badge-info", "Available"], "Refer Ops docs zip file", "Loan agreement verified"]],
  else: ops_list ++ [["Loan Agreement", ["badge-info", "Available"], "NA", "Loan agreement Verified"]]

ops_list = if "Stamp Paper" in ops_options,
  do: ops_list ++ [["Stamp paper & Stamp paper with sign of all applicant and coapplicant", ["badge-info", "Available"], "Refer Ops docs zip file", "Stamp papers signed"]],
  else: ops_list ++ [["Stamp paper & Stamp paper with sign of all applicant and coapplicant", ["badge-info", "Available"], "NA", "Stamp papers Verified"]]

ops_list = if "CSF, DPN, LCDPN, END USE Letter" in ops_options,
  do: ops_list ++ [["CSF, DPN, LCDPN, END USE Letter", ["badge-info", "Available"], "Refer Ops docs zip file", "CSF, DPN, LCDPN, END USE Letter verified"]],
  else: ops_list ++ [["CSF, DPN, LCDPN, END USE Letter", ["badge-error", "NA"], "NA", "CSF, DPN, LCDPN, END USE Letter are missing"]]

vernacular_present = Enum.any?(sp_kyc_info, fn ki -> Map.get(ki || %{}, :document_type, "") == "Vernacular Declaration" end)

ops_list = if vernacular_present do
  ops_list ++ [["Vernacular Declaration (If Applicable)", ["badge-info", "Available"], "Refer Ops docs zip file", "NOT APPLICABLE"]]
else
  ops_list = if "Vernacular Declaration" in ops_options,
    do: ops_list ++ [["Vernacular Declaration (If Applicable)", ["badge-info", "Available"], "Refer Ops docs zip file", "Declaration provided"]],
    else: ops_list ++ [["Vernacular Declaration (If Applicable)", ["badge-error", "NA"], "NA", "Not Applicable/Declaration missing"]]
end

affidavit_present = Enum.any?(sp_kyc_info, fn ki -> Map.get(ki || %{}, :document_type, "") in ["Dual Name Affidavit", "Dual DOB Affidavit", "Other Affidavit"] end)

ops_list = if affidavit_present do
  ops_list ++ [["Dual Name/DoB/signed Affidavit (If Applicable)", ["badge-info", "Available"], "Refer Ops docs zip file", "NOT APPLICABLE"]]
else
  ops_list = if "Dual Name/DoB/signed Affidavit" in ops_options,
    do: ops_list ++ [["Dual Name/DoB/signed Affidavit (If Applicable)", ["badge-info", "Available"], "Refer Ops docs zip file", "Affidavit verified"]],
    else: ops_list ++ [["Dual Name/DoB/signed Affidavit (If Applicable)", ["badge-info", "Available"], "NA", "Not Applicable/Affidavit verified"]]
end

ops_list = if "Disbursal Request Form" in ops_options,
  do: ops_list ++ [["LA @ Loan Disbursal Request form*", ["badge-info", "Available"], "Refer Ops docs zip file", "Disbursal request form verified"]],
  else: ops_list ++ [["LA @ Loan Disbursal Request form*", ["badge-error", "NA"], "NA", "Disbursal request form missing"]]

ops_list = if "BSV Format" in ops_options,
  do: ops_list ++ [["BSV Choice format", ["badge-info", "Available"], "Refer Ops docs zip file", "BSV format verified."]],
  else: ops_list ++ [["BSV Choice format", ["badge-info", "Available"], "NA", "BSV format verified"]]

ops_list = if "e_NACH Registration" in ops_options,
  do: ops_list ++ [["e_NACH registration screenshot digio portal", ["badge-info", "Available"], "Refer Ops docs zip file", "e_NACH registration verified"]],
  else: ops_list ++ [["e_NACH registration screenshot digio portal", ["badge-info", "Available"], "NA", "e_NACH registration verified"]]

ops_list = if "FI Report" in ops_options,
  do: ops_list ++ [["FI Report", ["badge-info", "Available"], "Refer Ops docs zip file", "FI Report verified"]],
  else: ops_list ++ [["FI Report", ["badge-info", "Available"], "NA", "FI Report verified"]]

ops_list = if "CAM Sheet" in ops_options,
  do: ops_list ++ [["System Generated CAM Sheet choice & Pratam", ["badge-info", "Available"], "Refer Ops docs zip file", "CAM sheet verified"]],
  else: ops_list ++ [["System Generated CAM Sheet choice & Pratam", ["badge-info", "Available"], "NA", "CAM sheet verified"]]

ops_list = if "Dedupe Report" in ops_options,
  do: ops_list ++ [["Dedupe Report", ["badge-info", "Available"], "Refer Ops docs zip file", "Dedupe Report verified"]],
  else: ops_list ++ [["Dedupe Report", ["badge-info", "Available"], "NA", "Dedupe Report verified"]]

ops_list = if "Crime Check" in ops_options,
  do: ops_list ++ [["Crime check report applicant & co-applicant", ["badge-info", "Available"], "Refer Ops docs zip file", "Crime check report verified"]],
  else: ops_list ++ [["Crime check report applicant & co-applicant", ["badge-info", "Available"], "NA", "Crime check report missing"]]

ops_list = if "Aadhaar & PAN Verification" in ops_options,
  do: ops_list ++ [["Aadhaar with masking & pan verification", ["badge-info", "Available"], "Refer Ops docs zip file", "Aadhaar and PAN verified"]],
  else: ops_list ++ [["Aadhaar with masking & pan verification", ["badge-error", "NA"], "NA", "Aadhaar and PAN verification missing"]]

ops_list = if "Agreement Photos" in ops_options,
  do: ops_list ++ [["Agreement sign photos", ["badge-error", "NA"], "Refer Ops docs zip file", "Agreement photos verified"]],
  else: ops_list ++ [["Agreement sign photos", ["badge-error", "NA"], "NA", "Agreement photos missing"]]

ops_list = if "Udyam MSME" in ops_options,
  do: ops_list ++ [["Udyam MSME", ["badge-info", "Available"], "Refer Ops docs zip file", "Udyam MSME verified"]],
  else: ops_list ++ [["Udyam MSME", ["badge-error", "NA"], "NA", "Udyam MSME missing"]]

ops_list = if "Approval Mail" in ops_options,
  do: ops_list ++ [["Approval Mails", ["badge-info", "Available"], "Refer Ops docs zip file", "Approval Mails verified"]],
  else: ops_list ++ [["Approval Mails", ["badge-info", "Available"], "NA", "Approval Mails verified"]]

info = if Enum.any?(ops_list, fn [_,x,_,_] -> x == ["badge-info", "Available"] end) or length(ops_list || []) == 0,
  do: check(info, "OPS CHECKLIST", :failed),
  else: check(info, "OPS CHECKLIST", :passed)

info = summary(info, "Operations Documents Checklist", :table, [checklist_title | ops_list])
################# OPS DOCUMENTS #################


################# FINAL APPROVAL DOCUMENTS #################
final_approval_title = ["Document Name - Final Approval", "Documents Category", "Verification Result", "As per our format"]

final_approval_list = [
  ["Sanction letter signed by U/W", "Disbursement Related", ["badge-success", "Positive"], "Ok"],
  ["CAM sheet with Underwriter signature", "Disbursement Related", ["badge-success", "Positive"], "Ok"],
  ["Disbursement Authorization by Credit", "Disbursement Related", ["badge-success", "Positive"], "Ok"],
  ["Disbursement Checklist", "Disbursement Related", ["badge-success", "Positive"], "Ok"],
  ["Approval mail attached", "Disbursement Related", ["badge-success", "Positive"], "Ok"],
  ["Schedule of Fees & charges signed with Name, Signature & Place", "Disbursement Related", ["badge-success", "Positive"], "Ok"],
  ["Title docs confirmation from Branch Ops", "Disbursement Related", ["badge-success", "Positive"], "Ok"],
  ["Disbursement Request letter from Customer availability", "Disbursement Related", ["badge-success", "Positive"], "Ok"],
  ["In case of Lap, Top-Up, construction - all title documents should be available", "Disbursement Related", ["badge-success", "Positive"], "Ok"],
  ["In case of Purchase case, Sale agreement and prior title documents should be in the hands of BOPS. Only PDD will be current sale deed", "Disbursement Related", ["badge-success", "Positive"], "Ok"],
  ["In case of Seller BT - Bankers letter, LOD, Balance loan amount should be available", "Disbursement Related", ["badge-success", "Positive"], "Not Applicable"],
  ["Vendor / seller KYC", "Disbursement Related", ["badge-success", "Positive"], "Ok"],
  ["Draft Sale Deed", "Disbursement Related", ["badge-success", "Positive"], "Ok"]
]

info = if Enum.any?(final_approval_list, fn [_,_,x,_] -> x != ["badge-success", "Positive"] end) or length(final_approval_list || []) == 0,
  do: check(info, "FINAL APPROVAL CHECKLIST", :failed),
  else: check(info, "FINAL APPROVAL CHECKLIST", :passed)

info = summary(info, "Final Approval Document", :table, [final_approval_title | final_approval_list])
################# FINAL APPROVAL DOCUMENTS #################

property_udfd = Map.get(property_info, :udfd) || Map.get(property_info, "udfd") || %{}

availability_badge = fn value ->
  normalized =
    case value do
      nil -> ""
      other -> to_string(other) |> String.trim()
    end

  case normalized do
    "Available" -> ["badge-success", "Available"]
    "Pending" -> ["badge-info", "Pending"]
    "N/A" -> ["badge-error", "N/A"]
    "NA" -> ["badge-error", "NA"]
    "Not Available" -> ["badge-error", "Not Available"]
    "Partial" -> ["badge-warning", "Partial"]
    other -> other
  end
end

legal_document_checklist_rows =
  1..16
  |> Enum.map(fn index ->
    document = Map.get(property_udfd, "document_#{index}", "")
    [
      document,
      Map.get(property_udfd, "original_required_#{index}", ""),
      availability_badge.(Map.get(property_udfd, "document_available_#{index}", "")),
      availability_badge.(Map.get(property_udfd, "original_available_#{index}", "")),
      Map.get(property_udfd, "time_of_submission_approved_#{index}", "")
    ]
  end)
  |> Enum.filter(fn [document | _] ->
    is_binary(document) and String.trim(document) != ""
  end)
  |> case do
    [] -> [["No document entered", "", "", "", ""]]
    rows -> rows
  end

legal_document_checklist_title = [
  "Document",
  "Original Required?",
  "Document Available?",
  "Original Available?",
  "Time of Submission approved"
]

info = summary(info, "Legal Documents Checklist", :table, [legal_document_checklist_title | legal_document_checklist_rows])
info
