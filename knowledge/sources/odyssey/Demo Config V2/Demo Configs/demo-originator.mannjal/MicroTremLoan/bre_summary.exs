
################################ BRE LOGIC START #################################

# Since protocol implementation isn't working in this context,
# we'll ensure no ApplicationAttachment structs exist in the data that gets JSON encoded
# Apply comprehensive cleanup RIGHT AT THE BEGINNING to prevent any JSON encoding issues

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
loan_purpose_list = ["Inventory purchase", "Working capital for business", "Small capex for business expansion", "Loan consolidation for all micro finance loans for single obligation"]
bkyc_list = ["Udhyam"]

# Util functions - TODO - move to code base
# Converts money struct to amount value
return_amount = fn x ->
  case x do
    nil -> 0
    %{amount: val} when is_number(val) -> val/100
    %{amount: val} when is_nil(val) -> 0
    _ -> 0
  end
end

# Loan amount converted from money struct
loan_amount = Map.get((info.application || %{}).loan_requirement || %{}, :applied_loan_amount, %{amount: 0}) |> return_amount.()

# Date difference from today
date_diff_today = fn
  x ->
    if x == nil, do: 0, else: Date.diff(Date.utc_today(), x)
end

# Date difference between 2 dates
date_diff = fn
  x, y ->
    if x == nil or y == nil, do: 0, else: Date.diff(y, x)
end

# Calculate Age from birthday
calculate_age = fn
  x ->
    if x == nil, do: 0, else: ((Date.diff(Date.utc_today(), x)) / 365) |> floor
end

to_bool = fn
  x -> if x not in ["false", nil], do: true, else: false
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

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"]

imtl_summary_title_with_deviation =
  summary_title ++ ["Deviation decision", "Deviation comments"]

# Core BRE/Action labels for deviation dropdowns (FA + CA + Demographics / Loan Requirement / Banking /
# Business & References CAM first columns + capture row). Keep in sync with CAM summary row keys and with udc.exs.
mtl_deviation_bre_action_options_core = [
  "FA — FOIR — Total income considered (monthly)",
  "FA — FOIR — Fixed EMI obligations (monthly)",
  "FA — FOIR — EMI for proposed loan (monthly)",
  "FA — FOIR — FOIR %",
  "FA — Leverage — Unsecured POS",
  "FA — Leverage — Applied loan amount",
  "FA — Leverage — Total unsecured exposure",
  "FA — Leverage — Gross assessed annual turnover",
  "FA — Leverage — Unsecured leverage %",
  "FA — Cash flow — Total income (FOIR basis)",
  "FA — Cash flow — Fixed EMI obligations",
  "FA — Cash flow — EMI for proposed loan",
  "FA — Cash flow — Personal expenses",
  "FA — Cash flow — Net cash flow",
  "CA — Bureau availability — Applicant",
  "CA — Bureau availability — Co-applicant",
  "CA — Credit score — Applicant",
  "CA — Credit score — Co-Applicant",
  "CA — Credit overdue — Aggregate (active loans)",
  "CA — Existing obligations captured — Active loans",
  "CA — Unsecured exposure — From active unsecured loans",
  # Demographics (DEMOGRAPHICS summary)
  "Gender & Co-Applicant",
  "Resi Ownership",
  "Identity & Address Proof",
  "Age Validation",
  # Loan requirement (LOAN REQUIREMENT ASSESSMENT table)
  "Loan Amount",
  "Tenure",
  "Interest Rate",
  "Loan Purpose",
  # Banking (BANKING-OVERALL)
  "Bank Account Verification",
  "Transaction Activity",
  "EMI/Chq Bounce Check 1",
  "EMI/Chq Bounce Check 2",
  "Average Banking Credits (ABC)",
  "Average Banking Balance (ABB)",
  # Business & References (BUSINESS AND REFERENCES summary; references share this table when present)
  "Loan Purpose Verification",
  "Income Documentation",
  "BKYC",
  "Business Premises",
  "Business Vintage",
  "Record deviations (Micro Term Loan)"
]

# Strip trailing " (…)" so Credit score rows match dropdown "CA — Credit score — Applicant" etc. if needed.
mtl_deviation_bre_action_normalize = fn label ->
  label |> to_string() |> String.replace(~r/\s*\([^)]*\)\s*$/, "") |> String.trim()
end

# disbursal_details.udfd: Deviation Related to, Deviation Status, Deviation Comments (from handling flow).
mtl_deviation_handling_by_action = fn application ->
  raw = Map.get(application, :disbursal_details) || Map.get(application, "disbursal_details") || []

  list =
    case raw do
      nil -> []
      l when is_list(l) -> l
      %{} = m -> [m]
      _ -> []
    end

  Enum.reduce(list, %{}, fn dd, acc ->
    udfd = Map.get(dd, :udfd) || Map.get(dd, "udfd") || %{}
    related = Map.get(udfd, "Deviation Related to") || Map.get(udfd, :deviation_related_to)
    status = Map.get(udfd, "Deviation Status") || Map.get(udfd, :deviation_status)
    comments = Map.get(udfd, "Deviation Comments") || Map.get(udfd, :deviation_comments)

    if related in [nil, ""],
      do: acc,
      else: Map.put(acc, related |> to_string() |> String.trim(), %{status: status, comments: comments})
  end)
end

mtl_deviation_merge_rows = fn rows, application ->
  by_action = mtl_deviation_handling_by_action.(application)

  fmt = fn
    nil -> "—"
    "" -> "—"
    v -> v |> to_string() |> String.trim()
  end

  find_handling = fn bre_key ->
    bk = bre_key |> to_string() |> String.trim()

    cond do
      Map.has_key?(by_action, bk) ->
        Map.get(by_action, bk)

      true ->
        bn = mtl_deviation_bre_action_normalize.(bk)

        prefixed =
          Enum.find_value(by_action, fn {k, v} ->
            ks = k |> to_string() |> String.trim()
            if ks != "" and String.starts_with?(bk, ks), do: v, else: nil
          end)

        if prefixed != nil do
          prefixed
        else
          Enum.find_value(by_action, fn {k, v} ->
            kn = mtl_deviation_bre_action_normalize.(k)

            if kn != "" and kn == bn do
              v
            else
              if String.starts_with?(bk, k <> " (") or String.starts_with?(bk, k), do: v, else: nil
            end
          end)
        end
    end
  end

  Enum.map(rows, fn row ->
    key = List.first(row)
    base = Enum.take(row, 5)

    case find_handling.(key) do
      nil -> base ++ ["—", "—"]
      %{status: st, comments: cm} -> base ++ [fmt.(st), fmt.(cm)]
    end
  end)
end

# Define download export type
application_attachment_export = :file_download
download_text = "Download Attachments"

# Initialize files variable as an empty map
files = %{}

# Loop through all application attachments and merge their attachment maps
files = Enum.reduce(info.application.attachments || %{}, files, fn {key, attachment_item}, acc ->
  # Get the attachment map from each attachment item
  # The attachment data is directly in the attachment_item, not in a nested :attachment field
  attachment_data = %{
    Map.get(attachment_item, "s3_path", key) => attachment_item
  }

  # Merge the attachment data into the accumulated files map
  Map.merge(acc, attachment_data)
end)

# DEMOGRAPHICS FILES - Extract all KYC-related documents
demographics_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  # Extract all files from sole_proprietorship_kyc_info attachments
  Enum.reduce(sp.sole_proprietorship_kyc_info || [], acc, fn kyc_info, acc2 ->
    if kyc_info.attachments && is_map(kyc_info.attachments) do
      # Merge the attachments map into the accumulated files map
      Map.merge(acc2, kyc_info.attachments)
    else
      acc2
    end
  end)
end)

# BANKING & INCOME SUMMARY files (atom + string keys — same pattern as demographics / rest of BRE)
merge_bank_attachment_map = fn record, acc ->
  att = Map.get(record, :attachments) || Map.get(record, "attachments")
  if att && is_map(att), do: Map.merge(acc, att), else: acc
end

banking_income_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  financial_info =
    Map.get(sp, :sole_proprietorship_financial_info) ||
      Map.get(sp, "sole_proprietorship_financial_info") || %{}

  bank_accounts =
    Map.get(financial_info, :sole_proprietorship_bank_accounts) ||
      Map.get(financial_info, "sole_proprietorship_bank_accounts") || []

  itr_financials =
    Map.get(financial_info, :sole_proprietorship_itr_and_financials) ||
      Map.get(financial_info, "sole_proprietorship_itr_and_financials") || []

  salaries =
    Map.get(financial_info, :sole_proprietorship_salary) ||
      Map.get(financial_info, "sole_proprietorship_salary") || []

  other_income_expenses =
    Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
      Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") || []

  banking_files = acc

  # sole_proprietorship_bank_accounts -> attachments
  banking_files = Enum.reduce(bank_accounts, banking_files, merge_bank_attachment_map)

  # sole_proprietorship_banking_analysis -> attachments (nested under bank_accounts)
  banking_files =
    Enum.reduce(bank_accounts, banking_files, fn bank_account, acc2 ->
      analyses =
        Map.get(bank_account, :sole_proprietorship_banking_analysis) ||
          Map.get(bank_account, "sole_proprietorship_banking_analysis") || []

      Enum.reduce(analyses, acc2, merge_bank_attachment_map)
    end)

  banking_files = Enum.reduce(itr_financials, banking_files, merge_bank_attachment_map)
  banking_files = Enum.reduce(salaries, banking_files, merge_bank_attachment_map)
  banking_files = Enum.reduce(other_income_expenses, banking_files, merge_bank_attachment_map)

  banking_files
end)

# BUSINESS AND REFERENCES files (atom + string keys; reuse merge_bank_attachment_map)
business_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  business_info_list =
    Map.get(sp, :sole_proprietorship_business_info) ||
      Map.get(sp, "sole_proprietorship_business_info") || []

  verification_list =
    Map.get(sp, :sole_proprietorship_verification_details) ||
      Map.get(sp, "sole_proprietorship_verification_details") || []

  business_files_acc = Enum.reduce(business_info_list, acc, merge_bank_attachment_map)
  Enum.reduce(verification_list, business_files_acc, merge_bank_attachment_map)
end)

# CREDIT BUREAU files - Extract all credit-related documents
credit_bureau_files = Enum.reduce(sole_proprietorships || [], %{}, fn sp, acc ->
  # Extract from sole_proprietorship_credit_info -> attachments
  Enum.reduce(sp.sole_proprietorship_credit_info || [], acc, fn credit_info, acc2 ->
    if credit_info.attachments && is_map(credit_info.attachments) do
      Map.merge(acc2, credit_info.attachments)
    else
      acc2
    end
  end)
end)

# Include application.attachments in each section zip (nested maps merged on top)
demographics_files = Map.merge(files, demographics_files)
banking_income_files = Map.merge(files, banking_income_files)
business_files = Map.merge(files, business_files)

sp_demographics = []
sp_banking = []
sp_business = []
net_income = 0
obligations = 0

sp_applicant_list = Enum.filter(sole_proprietorships || [], fn sp ->
  Map.get(sp || %{}, :applicant_type, "") == "Applicant"
end) || []

# Define immediate family relationships
immediate_family = ["Parent", "Child", "Spouse", "Sibling", "Mother", "Father", "Son", "Daughter", "Wife", "Husband", "Brother", "Sister"]

# Gender and Co-Applicant Relationship Check (executed once, not per sole_proprietorship)
# Get all co-applicants
co_applicants = Enum.filter(sole_proprietorships || [], fn x ->
  Map.get(x || %{}, :applicant_type, "") == "Co-Applicant"
end)

# Check for female applicant/co-applicant
has_female = Enum.any?(sole_proprietorships || [], fn x ->
  Map.get(x || %{}, :gender, "") == "Female"
end)

# Check co-applicant relationships
valid_relationship = Enum.any?(co_applicants, fn co_app ->
  Map.get(co_app || %{}, :relationship_with_applicant, "") in immediate_family
end)

gender_coapplicant_result = cond do
  # All conditions met
  length(co_applicants) > 0 and has_female and valid_relationship ->
    [["Gender & Co-Applicant",
      "All Requirements Met",
      ["badge-success", "Pass"],
      "Female applicant and valid co-applicant relationship verified",
      "Co-Applicant Required Section"]]

  # No co-applicant
  length(co_applicants) == 0 ->
    [["Gender & Co-Applicant",
      "Missing Co-Applicant",
      ["badge-warning", "Deviation"],
      "Co-applicant is mandatory",
      "Co-Applicant Required Section"]]

  # No female applicant/co-applicant
  not has_female ->
    [["Gender & Co-Applicant",
      "No Female Applicant",
      ["badge-warning", "Deviation"],
      "At least one female applicant/co-applicant required",
      "Co-Applicant Required Section"]]

  # Invalid relationship
  not valid_relationship ->
    [["Gender & Co-Applicant",
      "Invalid Co-Applicant Relationship",
      ["badge-warning", "Deviation"],
      "Co-applicant must be an immediate family member",
      "Co-Applicant Required Section"]]

  # Catch all other cases
  true ->
    [["Gender & Co-Applicant",
      "Requirements Not Met",
      ["badge-warning", "Deviation"],
      "Check female applicant and co-applicant relationship requirements",
      "Co-Applicant Required Section"]]
end

sp_demographics = sp_demographics ++ gender_coapplicant_result

# Residential Ownership Check
sp_demographics = Enum.reduce(sp_applicant_list || [], sp_demographics, fn sp, acc ->
  # Get family info and KYC detailsFbre
  family_info = Map.get(sp || %{}, :sole_proprietorship_family_info, %{})
  kyc_info = Map.get(sp || %{}, :sole_proprietorship_kyc_info, []) || []

  # Check for ownership proof documents
  has_ownership_proof = Enum.any?(kyc_info, fn ki ->
    doc_type = Map.get(ki || %{}, :document_type, "")
    verification_status = Map.get(ki || %{}, :verification_status, "")

    # Check if document is ownership proof and verified
    doc_type in ["Electricity Bill", "Water Bill", "Gas Bill", "Property Tax Receipt", "telephone bill", "certificate from governing body"] &&
    verification_status == "Yes"
  end)

  sp_name = Map.get(sp || %{}, :name) || "Unknown"
  if has_ownership_proof do
    acc ++ [["Resi Ownership",
            "Ownership Proof Verified - " <> sp_name,
            ["badge-success", "Pass"],
            "Residence ownership proof verified",
            "Negative/Caution Profiles Section & Business & Reference Section"]]
  else
    acc ++ [["Resi Ownership",
            "Missing Ownership Proof - " <> sp_name,
            ["badge-warning", "Deviation"],
            "ownership proof not available/verified",
            "Negative/Caution Profiles Section & Business & Reference Section"]]
  end
end)

# Banking rules
loan_requirement = Map.get(info.application || %{}, :loan_requirement, %{}) || %{}

# ========== FOIR CALCULATION - COMPREHENSIVE LOGIC ==========
# Helper function to round numbers (handles both integers and floats)
round_value = fn value, decimals ->
  case value do
    nil -> 0.0
    val when is_integer(val) -> val * 1.0 |> Float.round(decimals)
    val when is_float(val) -> Float.round(val, decimals)
    val when is_number(val) -> val * 1.0 |> Float.round(decimals)
    _ -> 0.0
  end
end

# Helper to extract amount from various formats (converts to rupees)
# This is more comprehensive than return_amount - handles Money structs, nil, etc.
extract_amount_rupees = fn value ->
  case value do
    nil -> 0
    %Money{} = money -> div(money.amount, 100)
    %{amount: val} when is_number(val) -> val/100
    %{amount: val} when is_nil(val) -> 0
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

# Industry Margin Mapping - Based on cam.csv
industry_margins = %{
  # Unclassified categories
  "Unclassified manufacturing" => %{urban: 20, rural: 25},
  "Unclassified Wholesale trade" => %{urban: 10, rural: 15},
  "Unclassified Retail trade" => %{urban: 20, rural: 25},
  "Unclassified B2B Services" => %{urban: 15, rural: 20},
  "Unclassified B2C Services" => %{urban: 25, rural: 30},
  "Unclassified Transportation and logistics [ small veh owners]" => %{urban: 25, rural: 30},

  # Agriculture
  "Agriculture unclassified" => %{urban: 25, rural: 30},  # CSV has 2500%/3000% - using 25/30
  "Agriculture organic farming" => %{urban: 25, rural: 30},  # CSV has 2500%/3000% - using 25/30
  "Agriculture horticulture and floriculture" => %{urban: 30, rural: 35},
  "Agriculture Green house farming" => %{urban: 40, rural: 45},

  # Dairy farming
  "Dairy farming unclassified" => %{urban: 20, rural: 25},
  "Dairy farming milk production" => %{urban: 20, rural: 25},
  "Dairy farming dairy products" => %{urban: 25, rural: 30},
  "Dairy farming cattle rearing" => %{urban: 15, rural: 20},

  # Poultry farming
  "Poultry farming unclassified" => %{urban: 10, rural: 15},
  "Poultry farming egg production" => %{urban: 10, rural: 15},
  "Poultry farming boiler chicken farming" => %{urban: 10, rural: 20},
  "Poultry farming hatcheries" => %{urban: 15, rural: 20},

  # Fisheries and Aquaculture
  "Fisheries and Aqua culture unclassified" => %{urban: 20, rural: 25},
  "Fisheries and Aqua culture fish farming" => %{urban: 20, rural: 25},
  "Fisheries and Aqua culture shrimp farming" => %{urban: 25, rural: 30},

  # Animal husbandry
  "Animal husbandry unclassified" => %{urban: 15, rural: 20},
  "Animal husbandry goat" => %{urban: 15, rural: 20},
  "Animal husbandry sheep" => %{urban: 15, rural: 20},
  "Animal husbandry pig" => %{urban: 20, rural: 25},

  # Bee keeping
  "Bee keeping unclassified" => %{urban: 25, rural: 30},
  "Bee keeping apiary management" => %{urban: 20, rural: 25},
  "Bee keeping honey processing" => %{urban: 30, rural: 35},
  "Bee keeping bee wax products" => %{urban: 25, rural: 30},
  "Bee keeping bee wax processing" => %{urban: 25, rural: 30},  # Alias for backward compatibility

  # Food processing
  "Food processing unclassified" => %{urban: 25, rural: 30},
  "Food processing bakery products" => %{urban: 30, rural: 35},
  "Food processing pickle and sauce" => %{urban: 25, rural: 30},
  "Food processing pickle making" => %{urban: 25, rural: 30},  # Alias
  "Food processing spice grinding" => %{urban: 35, rural: 40},
  "Food processing flour mill" => %{urban: 20, rural: 25},
  "Food processing flour milling" => %{urban: 20, rural: 25},  # Alias
  "Food processing wafers, namkins" => %{urban: 30, rural: 35},
  "Food processing snack making" => %{urban: 30, rural: 35},  # Alias
  "Food processing oil extraction" => %{urban: 25, rural: 30},  # Keep for backward compatibility
  "Food processing rice milling" => %{urban: 20, rural: 25},  # Keep for backward compatibility
  "Food processing dal milling" => %{urban: 20, rural: 25},  # Keep for backward compatibility
  "Food processing confectionery" => %{urban: 30, rural: 35},  # Keep for backward compatibility

  # Retail and trade
  "retail and trade unclassified" => %{urban: 15, rural: 20},
  "Retail and trade unclassified" => %{urban: 15, rural: 20},  # Capitalized variant
  "retail and trade stationery shops" => %{urban: 15, rural: 20},
  "Retail and trade stationery" => %{urban: 15, rural: 20},  # Alias
  "retail and trade medical stores" => %{urban: 20, rural: 25},
  "retail and trade grocerry store" => %{urban: 10, rural: 15},
  "Retail and trade grocery" => %{urban: 10, rural: 15},  # Alias
  "retail and trade agri supply stores" => %{urban: 15, rural: 20},
  "retail and trade mobile and accessories shops" => %{urban: 20, rural: 25},
  "Retail and trade mobile phones" => %{urban: 20, rural: 25},  # Alias
  "retail and trade automobile sub-dealers" => %{urban: 15, rural: 20},
  "retail and trade Fruits and vegetables" => %{urban: 35, rural: 40},
  "Retail and trade fruits and vegetables" => %{urban: 35, rural: 40},  # Alias
  "Retail and trade kirana store" => %{urban: 10, rural: 15},  # Keep for backward compatibility
  "Retail and trade general store" => %{urban: 10, rural: 15},  # Keep for backward compatibility
  "Retail and trade garments" => %{urban: 30, rural: 35},  # Keep for backward compatibility
  "Retail and trade footwear" => %{urban: 30, rural: 35},  # Keep for backward compatibility
  "Retail and trade electronics" => %{urban: 15, rural: 20},  # Keep for backward compatibility
  "Retail and trade hardware" => %{urban: 20, rural: 25},  # Keep for backward compatibility
  "Retail and trade building materials" => %{urban: 15, rural: 20},  # Keep for backward compatibility
  "Retail and trade fertilizers" => %{urban: 15, rural: 20},  # Keep for backward compatibility
  "Retail and trade seeds" => %{urban: 20, rural: 25},  # Keep for backward compatibility
  "Retail and trade pesticides" => %{urban: 20, rural: 25},  # Keep for backward compatibility

  # Wholesale trade
  "wholesale trade unclassified" => %{urban: 10, rural: 15},
  "Wholesale trade unclassified" => %{urban: 10, rural: 15},  # Capitalized variant
  "wholesale trade agri inputs and equipments" => %{urban: 10, rural: 15},
  "wholesale trade agri output" => %{urban: 0, rural: 0},  # CSV has #VALUE! - using 0
  "Wholesale trade agri output" => %{urban: 7, rural: 10},  # Keep original for backward compatibility
  "Wholesale trade building materials" => %{urban: 10, rural: 15},  # Keep for backward compatibility
  "Wholesale trade textiles" => %{urban: 10, rural: 15},  # Keep for backward compatibility
  "Wholesale trade electronics" => %{urban: 10, rural: 15},  # Keep for backward compatibility
  "Wholesale trade FMCG" => %{urban: 10, rural: 15},  # Keep for backward compatibility

  # Handloom and Textile (note: CSV has "Handloon" typo)
  "Handloon and Textile unclassified" => %{urban: 25, rural: 30},
  "Handloom and Textile unclassified" => %{urban: 25, rural: 30},  # Corrected spelling
  "Handloon and Textile weaving" => %{urban: 30, rural: 35},
  "Handloom and Textile weaving" => %{urban: 30, rural: 35},  # Corrected spelling
  "Handloon and Textile kniting" => %{urban: 25, rural: 30},
  "Handloom and Textile knitting" => %{urban: 25, rural: 30},  # Corrected spelling
  "Handloon and Textile dyeing and printing" => %{urban: 30, rural: 35},
  "Handloom and Textile dyeing and printing" => %{urban: 30, rural: 35},  # Corrected spelling
  "Handloom and Textile spinning" => %{urban: 20, rural: 25},  # Keep for backward compatibility

  # Tailoring and garment making
  "Tailoring and garment making unclassified" => %{urban: 25, rural: 30},
  "Tailoring and garment making custom tailoring" => %{urban: 20, rural: 25},
  "Tailoring and garment making ready made garment production" => %{urban: 25, rural: 30},
  "Tailoring and garment making embroidery services" => %{urban: 30, rural: 35},
  "Tailoring and garment making stitching services" => %{urban: 30, rural: 35},  # Keep for backward compatibility
  "Tailoring and garment making alteration services" => %{urban: 30, rural: 35},  # Keep for backward compatibility

  # Water management and Irrigation
  "Water management and Irrigation unclassified" => %{urban: 20, rural: 25},
  "Water management and Irrigation tube well drilling" => %{urban: 20, rural: 25},
  "Water management and Irrigation drip irrigation" => %{urban: 20, rural: 25},
  "Water management and Irrigation water harvesting solutions" => %{urban: 20, rural: 25},
  "Water management and Irrigation borewell services" => %{urban: 20, rural: 25},  # Keep for backward compatibility
  "Water management and Irrigation pump repair" => %{urban: 20, rural: 25},  # Keep for backward compatibility

  # Construction and building materials
  "construction and building materials unclassified" => %{urban: 15, rural: 20},
  "Construction and building materials unclassified" => %{urban: 15, rural: 20},  # Capitalized variant
  "construction and building materials brick making" => %{urban: 20, rural: 25},
  "construction and building materials sand and gravel supply" => %{urban: 15, rural: 20},
  "construction and building materials small-scale construction services" => %{urban: 15, rural: 20},
  "construction and building materials interior decoration" => %{urban: 25, rural: 30},
  "Construction and building materials interior decoration" => %{urban: 25, rural: 30},  # Capitalized variant
  "construction and building materials real estate brokerage" => %{urban: 15, rural: 20},
  "Construction and building materials painting" => %{urban: 25, rural: 30},  # Keep for backward compatibility
  "Construction and building materials plumbing" => %{urban: 25, rural: 30},  # Keep for backward compatibility
  "Construction and building materials electrical work" => %{urban: 25, rural: 30},  # Keep for backward compatibility
  "Construction and building materials carpentry" => %{urban: 25, rural: 30},  # Keep for backward compatibility
  "Construction and building materials masonry" => %{urban: 20, rural: 25},  # Keep for backward compatibility

  # Cottage industries
  "cottage industries unclassified" => %{urban: 20, rural: 25},
  "Cottage industries unclassified" => %{urban: 20, rural: 25},  # Capitalized variant
  "cottage industries soap" => %{urban: 25, rural: 30},
  "cottage industries candle" => %{urban: 30, rural: 35},
  "cottage industries packaging material" => %{urban: 20, rural: 25},
  "cottage industries basket weaving" => %{urban: 30, rural: 35},
  "Cottage industries basket weaving" => %{urban: 30, rural: 35},  # Capitalized variant
  "cottage industries mat making" => %{urban: 25, rural: 30},
  "Cottage industries mat weaving" => %{urban: 25, rural: 30},  # Alias
  "cottage industries toy making" => %{urban: 25, rural: 30},
  "Cottage industries rope making" => %{urban: 25, rural: 30},  # Keep for backward compatibility

  # Renewable energy
  "renewable energy unclassified" => %{urban: 20, rural: 25},
  "Renewable energy unclassified" => %{urban: 20, rural: 25},  # Capitalized variant
  "renewable energy biogas production" => %{urban: 25, rural: 30},
  "Renewable energy biogas production" => %{urban: 25, rural: 30},  # Capitalized variant
  "renewable energy solar energy" => %{urban: 20, rural: 25},
  "Renewable energy solar panel installation" => %{urban: 20, rural: 25},  # Alias
  "renewable energy wind energy" => %{urban: 20, rural: 25},

  # Mechanized services
  "Mechanized services unclassified" => %{urban: 20, rural: 25},
  "Mechanized services vehicle repair workshops" => %{urban: 20, rural: 25},
  "Mechanized services vehicle repair" => %{urban: 20, rural: 25},  # Alias
  "Mechanized services auto parts stores" => %{urban: 15, rural: 20},
  "Mechanized services car washing services" => %{urban: 20, rural: 25},
  "Mechanized services tractor and farm equipment rental" => %{urban: 20, rural: 25},
  "Mechanized services small machinery repair" => %{urban: 20, rural: 25},
  "Mechanized services welding and fabrication" => %{urban: 25, rural: 30},
  "Mechanized services lathe work" => %{urban: 25, rural: 30},  # Keep for backward compatibility
  "Mechanized services drilling" => %{urban: 25, rural: 30},  # Keep for backward compatibility
  "Mechanized services tractor repair" => %{urban: 20, rural: 25},  # Keep for backward compatibility
  "Mechanized services pump repair" => %{urban: 20, rural: 25},  # Keep for backward compatibility

  # Handicrafts
  "Handicrafts unclassified" => %{urban: 30, rural: 35},
  "Handicrafts Pottery and ceramics" => %{urban: 35, rural: 40},
  "Handicrafts bamboo and cane products" => %{urban: 30, rural: 35},
  "Handicrafts wood, metal, glass carving" => %{urban: 25, rural: 30},
  "Handicrafts wood carving" => %{urban: 25, rural: 30},  # Alias
  "Handicrafts metal work" => %{urban: 25, rural: 30},  # Alias
  "Handicrafts stone carving" => %{urban: 25, rural: 30},  # Alias

  # Herbal and medicinal plants
  "Herbal and medicinal plants unclassified" => %{urban: 30, rural: 35},
  "Herbal and medicinal plants cultivation of herbs" => %{urban: 25, rural: 30},
  "Herbal and medicinal plants manufacturing of herbs" => %{urban: 30, rural: 35},
  "Herbal and medicinal plants essential oil extraction" => %{urban: 30, rural: 35},
  "Herbal and medicinal plants processing" => %{urban: 25, rural: 30},  # Keep for backward compatibility

  # Educational services
  "Educational services unclassified" => %{urban: 25, rural: 30},
  "Educational services Coaching Centers" => %{urban: 30, rural: 35},
  "Educational services skill development training" => %{urban: 25, rural: 30},
  "Educational services literacy programs" => %{urban: 20, rural: 25},
  "Educational services computer training" => %{urban: 25, rural: 30},
  "Educational services tuition classes" => %{urban: 30, rural: 35},  # Keep for backward compatibility

  # Tourism
  "tourism unclassified" => %{urban: 15, rural: 20},
  "Tourism unclassified" => %{urban: 15, rural: 20},  # Capitalized variant
  "tourism homestays" => %{urban: 20, rural: 25},
  "Tourism homestays" => %{urban: 20, rural: 25},  # Capitalized variant
  "tourism guide tours" => %{urban: 15, rural: 20},
  "Tourism tour guides" => %{urban: 15, rural: 20},  # Alias
  "tourism travel agencies" => %{urban: 10, rural: 15},
  "tourism local eateries" => %{urban: 25, rural: 30},
  "Tourism local eateries" => %{urban: 25, rural: 30}  # Capitalized variant
}

# Helper function to get industry margin based on nature of business and locality
# Matches udc.exs logic: check for rural first, then urban, default to urban if neither found
get_industry_margin = fn business_name, locality ->
  # Normalize business name: trim and try case-insensitive lookup
  business_name_normalized = (business_name || "") |> String.trim()

  # Try exact match first, then case-insensitive match
  margins = case Map.get(industry_margins, business_name_normalized) do
    nil ->
      # Try case-insensitive lookup
      found_key = Enum.find(Map.keys(industry_margins), fn key ->
        String.downcase(String.trim(key)) == String.downcase(business_name_normalized)
      end)
      if found_key, do: Map.get(industry_margins, found_key), else: %{urban: 20, rural: 25}
    found -> found
  end

  locality_str = (locality || "") |> String.trim()
  locality_lower = String.downcase(locality_str)

  is_rural = String.contains?(locality_lower, "rural")
  is_urban = String.contains?(locality_lower, "urban")

  # Match udc.exs logic: check rural first, then urban, default to urban
  cond do
    is_rural -> Map.get(margins, :rural, 25)
    is_urban -> Map.get(margins, :urban, 20)
    true -> Map.get(margins, :urban, 20)  # Default to urban if neither found
  end
end

# Determine UBL tier from Product UDF in loan_requirement
loan_requirement_udf = udf.(loan_requirement)
product = Map.get(loan_requirement_udf, "Product", "") || Map.get(loan_requirement_udf, "product", "") || ""
is_ubl1 = String.upcase(product) == "UBL1"
is_ubl2 = String.upcase(product) == "UBL2"

# Calculate Banking Credit Assessment Income Summary from raw data
# Returns list of {business_name, avg_business_credits, operating_expenses, net_income_before_factoring}
calculate_banking_credit_summaries = fn sp ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, []) || []
  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []

  # Get all banking analyses from all bank accounts
  Enum.flat_map(bank_accounts, fn bank_account ->
    analyses = Map.get(bank_account || %{}, :sole_proprietorship_banking_analysis, []) || []

    Enum.map(analyses, fn analysis ->
      analysis_id = Map.get(analysis, :id) || Map.get(analysis, "id") || ""
      label = Map.get(analysis, :label) || Map.get(analysis, "label") || "Banking Analysis"

      # Get breakdown records for this analysis - IT'S PLURAL: breakdowns (with 's')
      breakdown_records = case Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                              Map.get(analysis, :sole_proprietorship_banking_analysis_breakdown) ||
                              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdown") do
        nil -> []
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end

      # Calculate average business credits from breakdown records (convert to rupees)
      {total_business_credits_rupees, record_count} = Enum.reduce(breakdown_records, {0, 0}, fn record, {acc_total, acc_count} ->
        credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                 Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") || %{}

        business_credits_value = Map.get(credit, :business_credits) || Map.get(credit, "business_credits")
        business_credits_rupees = extract_amount_rupees.(business_credits_value)

        case business_credits_rupees do
          0 -> {acc_total, acc_count}
          amount -> {acc_total + amount, acc_count + 1}
        end
      end)

      average_business_credits_rupees =
        case record_count do
          0 -> 0
          count -> total_business_credits_rupees / count
        end

      # Calculate operating expenses from other income records (sum of all monthly expense amounts)
      # Monthly expense amounts are in the sole_proprietorship_business_expenses association
      total_operating_expenses_rupees = Enum.reduce(other_income_entries, 0, fn record, acc ->
        business_expenses = Map.get(record, :sole_proprietorship_business_expenses) ||
                           Map.get(record, "sole_proprietorship_business_expenses") || %{}

        expense1_value = Map.get(business_expenses, :monthly_expense_amount_1) ||
                         Map.get(business_expenses, "monthly_expense_amount_1")
        expense2_value = Map.get(business_expenses, :monthly_expense_amount_2) ||
                         Map.get(business_expenses, "monthly_expense_amount_2")
        expense3_value = Map.get(business_expenses, :monthly_expense_amount_3) ||
                         Map.get(business_expenses, "monthly_expense_amount_3")

        expense1 = extract_amount_rupees.(expense1_value)
        expense2 = extract_amount_rupees.(expense2_value)
        expense3 = extract_amount_rupees.(expense3_value)

        acc + expense1 + expense2 + expense3
      end)

      # Calculate Net Monthly Income (before factoring) = Average Business Credits - Operating Expenses
      net_income_before_factoring_rupees = average_business_credits_rupees - total_operating_expenses_rupees

      # Only return a summary if we have valid data (at least some business credits)
      if record_count > 0 and average_business_credits_rupees > 0 do
        {
          label,
          average_business_credits_rupees,
          total_operating_expenses_rupees,
          net_income_before_factoring_rupees
        }
      else
        nil
      end
    end)
    |> Enum.filter(&(&1 != nil))
  end)
  |> List.flatten()
end

# Calculate PD Income Assessment Income Summary from raw data
# Returns list of {business_name, total_net_revenue, operating_expenses, net_income_before_factoring}
calculate_pd_income_summaries = fn sp ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  itr_financials = Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []

  Enum.map(itr_financials, fn itr_entry ->
    # Get income sources from this ITR entry
    income_sources = Map.get(itr_entry, :sole_proprietorship_income_sources, []) || []

    # Calculate Total Net Revenue = sum of (Per month Sale * Sale Price) for all income sources (in rupees)
    total_net_revenue_rupees = Enum.reduce(income_sources, 0, fn record, acc ->
      udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
      per_month_sale = Map.get(udfd, "Per month Sale*") ||
                       Map.get(udfd, "Per month Sale") ||
                       Map.get(record, :value_1) ||
                       Map.get(record, "Per month Sale")
      sale_price = Map.get(udfd, "Sale Price*") ||
                   Map.get(udfd, "Sale Price") ||
                   Map.get(record, :field_2) ||
                   Map.get(record, "Sale Price")

      per_month_rupees = extract_amount_rupees.(per_month_sale)
      sale_price_rupees = extract_amount_rupees.(sale_price)

      case {per_month_rupees, sale_price_rupees} do
        {0, _} -> acc
        {_, 0} -> acc
        {per_month, sale} when per_month > 0 and sale > 0 ->
          acc + (per_month * sale)
        _ -> acc
      end
    end)

    # Calculate total Operating Expenses from all income source records (in rupees)
    total_operating_expenses_rupees = Enum.reduce(income_sources, 0, fn record, acc ->
      operating_expenses_value = Map.get(record, :operating_expenses) || Map.get(record, "operating_expenses")
      expense_amount_rupees = extract_amount_rupees.(operating_expenses_value)
      acc + expense_amount_rupees
    end)

    # Calculate Net Monthly Income (before factoring) = Total Net Revenue - Operating Expenses
    net_income_before_factoring_rupees = total_net_revenue_rupees - total_operating_expenses_rupees

    business_name = "Business #{length(itr_financials)}"

    {
      business_name,
      total_net_revenue_rupees,
      total_operating_expenses_rupees,
      net_income_before_factoring_rupees
    }
  end)
end

# Calculate Other Income & Expenses Income Summary from raw data
# Returns list of {business_name, avg_revenue, operating_expenses, net_income_before_factoring}
calculate_other_income_summaries = fn sp ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []

  Enum.map(other_income_entries, fn record ->
    udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
    business_name = Map.get(udfd, "Business Name*") ||
                    Map.get(udfd, "Business Name") ||
                    Map.get(record, :business_name) ||
                    Map.get(record, "business_name") ||
                    "Business"

    # Get Month 1, 2, 3 Revenue
    month1_revenue = Map.get(udfd, "Month 1 Revenue*") || Map.get(udfd, "Month 1 Revenue") ||
                     Map.get(record, :month_1_revenue) || Map.get(record, "month_1_revenue")
    month2_revenue = Map.get(udfd, "Month 2 Revenue*") || Map.get(udfd, "Month 2 Revenue") ||
                     Map.get(record, :month_2_revenue) || Map.get(record, "month_2_revenue")
    month3_revenue = Map.get(udfd, "Month 3 Revenue*") || Map.get(udfd, "Month 3 Revenue") ||
                     Map.get(record, :month_3_revenue) || Map.get(record, "month_3_revenue")

    amount1 = extract_amount_rupees.(month1_revenue)
    amount2 = extract_amount_rupees.(month2_revenue)
    amount3 = extract_amount_rupees.(month3_revenue)

    # Calculate Average Net Monthly Revenue
    revenue_count = [amount1, amount2, amount3] |> Enum.filter(fn x -> x > 0 end) |> length()
    avg_revenue = case revenue_count do
      0 -> 0
      count -> div(amount1 + amount2 + amount3, count)
    end

    # Calculate Operating Expenses
    # Monthly expense amounts are in the sole_proprietorship_business_expenses association
    business_expenses = Map.get(record, :sole_proprietorship_business_expenses) ||
                       Map.get(record, "sole_proprietorship_business_expenses") || %{}

    expense1_value = Map.get(business_expenses, :monthly_expense_amount_1) ||
                     Map.get(business_expenses, "monthly_expense_amount_1")
    expense2_value = Map.get(business_expenses, :monthly_expense_amount_2) ||
                     Map.get(business_expenses, "monthly_expense_amount_2")
    expense3_value = Map.get(business_expenses, :monthly_expense_amount_3) ||
                     Map.get(business_expenses, "monthly_expense_amount_3")

    expense1 = extract_amount_rupees.(expense1_value)
    expense2 = extract_amount_rupees.(expense2_value)
    expense3 = extract_amount_rupees.(expense3_value)
    operating_expenses = expense1 + expense2 + expense3

    # Net Monthly Income (before factoring) = Average Net Monthly Revenue - Operating Expenses
    net_income_before_factoring = avg_revenue - operating_expenses

    # Only return a summary if we have valid data (at least some revenue)
    if avg_revenue > 0 do
      {business_name, avg_revenue, operating_expenses, net_income_before_factoring}
    else
      nil
    end
  end)
  |> Enum.filter(&(&1 != nil))
end
# ROI and Tenure checks removed from BANKING-OVERALL (handled elsewhere if needed)
sp_banking = sp_banking

sp_banking

# Business rules
# Checks if the loan purpose is one of the allowed list

end_use = Map.get(loan_requirement || %{}, :end_use, nil)
sp_business = if (loan_requirement not in [%{}, nil] and end_use != nil and end_use not in loan_purpose_list) do
  sp_business ++ [["Loan Purpose Verification", "Non-Permissible Loan Purpose", ["badge-warning", "Deviation"], "Loan Purpose is not specified/Loan Can't be granted for the requested purpose", "Loan Purpose Section"]]
else
  sp_business ++ [["Loan Purpose Verification", "Loan Purpose Verified", ["badge-success", "Pass"], "None", "Loan Purpose Section"]]
end

# Loan Requirement Assessment Summary Section
sp_loan_requirement = []
sp_loan_requirement = if loan_requirement not in [%{}, nil] do
  applied_loan_tenure = Map.get(loan_requirement, :applied_loan_tenure, nil)
  applied_loan_interest = Map.get(loan_requirement, :applied_loan_interest, nil)
  end_use_value = Map.get(loan_requirement, :end_use, nil)

  # 1. Loan Amount Assessment
  loan_amount_status = cond do
    loan_amount == nil or loan_amount <= 0 ->
      ["badge-error", "Failed"]
    # UBL1: ₹50,000 to ₹125,000
    loan_amount >= 50_000 and loan_amount <= 125_000 ->
      ["badge-success", "Pass"]
    # UBL2: ₹126,000 to ₹500,000
    loan_amount >= 126_000 and loan_amount <= 500_000 ->
      ["badge-success", "Pass"]
    # Below UBL1 minimum
    loan_amount < 50_000 ->
      ["badge-warning", "Deviation"]
    # Above UBL2 maximum
    loan_amount > 500_000 ->
      ["badge-warning", "Deviation"]
    true ->
      ["badge-error", "Failed"]
  end

  loan_amount_action = cond do
    loan_amount == nil or loan_amount <= 0 ->
      "Loan amount must be specified"
    # UBL1: ₹50,000 to ₹125,000
    loan_amount >= 50_000 and loan_amount <= 125_000 ->
      "None"
    # UBL2: ₹126,000 to ₹500,000
    loan_amount >= 126_000 and loan_amount <= 500_000 ->
      "None"
    # Below UBL1 minimum
    loan_amount < 50_000 ->
      "Loan amount below UBL1 minimum threshold (₹50,000)"
    # Above UBL2 maximum
    loan_amount > 500_000 ->
      "Loan amount exceeds UBL2 maximum threshold (₹500,000)"
    true ->
      "Loan amount assessment error"
  end

  sp_loan_requirement = sp_loan_requirement ++ [["Loan Amount",
    "₹#{if loan_amount != nil, do: trunc(loan_amount) |> Integer.to_string() |> String.replace(~r/(\d)(?=(\d{3})+(?!\d))/, "\\1,"), else: "0"}",
    loan_amount_status,
    loan_amount_action,
    "Loan Amount Guidelines Section"]]

  # 2. Tenure Assessment
  tenure_status = cond do
    applied_loan_tenure == nil ->
      ["badge-error", "Failed"]
    # UBL1: 12 to 24 months
    loan_amount >= 50_000 and loan_amount <= 125_000 and applied_loan_tenure in 12..24 ->
      ["badge-success", "Pass"]
    # UBL2: 12 to 36 months
    loan_amount >= 126_000 and loan_amount <= 500_000 and applied_loan_tenure in 12..36 ->
      ["badge-success", "Pass"]
    # UBL1 with tenure too short
    loan_amount >= 50_000 and loan_amount <= 125_000 and applied_loan_tenure < 12 ->
      ["badge-error", "Failed"]
    # UBL1 with tenure too long
    loan_amount >= 50_000 and loan_amount <= 125_000 and applied_loan_tenure > 24 ->
      ["badge-error", "Failed"]
    # UBL2 with tenure too short
    loan_amount >= 126_000 and loan_amount <= 500_000 and applied_loan_tenure < 12 ->
      ["badge-error", "Failed"]
    # UBL2 with tenure too long
    loan_amount >= 126_000 and loan_amount <= 500_000 and applied_loan_tenure > 36 ->
      ["badge-error", "Failed"]
    # Loan amount outside UBL ranges
    loan_amount < 50_000 or loan_amount > 500_000 ->
      ["badge-warning", "Deviation"]
    true ->
      ["badge-warning", "Deviation"]
  end

  tenure_action = cond do
    applied_loan_tenure == nil ->
      "Tenure not specified"
    # UBL1: 12 to 24 months
    loan_amount >= 50_000 and loan_amount <= 125_000 and applied_loan_tenure in 12..24 ->
      "None"
    # UBL2: 12 to 36 months
    loan_amount >= 126_000 and loan_amount <= 500_000 and applied_loan_tenure in 12..36 ->
      "None"
    # UBL1 with tenure too short
    loan_amount >= 50_000 and loan_amount <= 125_000 and applied_loan_tenure < 12 ->
      "UBL1 minimum tenure is 12 months"
    # UBL1 with tenure too long
    loan_amount >= 50_000 and loan_amount <= 125_000 and applied_loan_tenure > 24 ->
      "UBL1 maximum tenure is 24 months"
    # UBL2 with tenure too short
    loan_amount >= 126_000 and loan_amount <= 500_000 and applied_loan_tenure < 12 ->
      "UBL2 minimum tenure is 12 months"
    # UBL2 with tenure too long
    loan_amount >= 126_000 and loan_amount <= 500_000 and applied_loan_tenure > 36 ->
      "UBL2 maximum tenure is 36 months"
    # Loan amount outside UBL ranges
    loan_amount < 50_000 ->
      "Loan amount below UBL1 minimum - tenure assessment not applicable"
    loan_amount > 500_000 ->
      "Loan amount above UBL2 maximum - tenure assessment not applicable"
    true ->
      "Tenure not within UBL policy ranges"
  end

  sp_loan_requirement = sp_loan_requirement ++ [["Tenure",
    "#{if applied_loan_tenure != nil, do: applied_loan_tenure, else: "Not Specified"} months",
    tenure_status,
    tenure_action,
    "Loan Tenure Guidelines Section"]]

  # 3. Interest Rate Assessment
  interest_status = cond do
    applied_loan_interest == nil ->
      ["badge-error", "Failed"]
    # UBL1: 26% to 28%
    loan_amount >= 50_000 and loan_amount <= 125_000 and applied_loan_interest >= 26.0 and applied_loan_interest <= 28.0 ->
      ["badge-success", "Pass"]
    # UBL2: 24% to 28%
    loan_amount >= 126_000 and loan_amount <= 500_000 and applied_loan_interest >= 24.0 and applied_loan_interest <= 28.0 ->
      ["badge-success", "Pass"]
    true ->
      ["badge-warning", "Deviation"]
  end

  interest_action = cond do
    applied_loan_interest == nil ->
      "Interest rate not specified"
    # UBL1: 26% to 28%
    loan_amount >= 50_000 and loan_amount <= 125_000 and applied_loan_interest >= 26.0 and applied_loan_interest <= 28.0 ->
      "None"
    # UBL2: 24% to 28%
    loan_amount >= 126_000 and loan_amount <= 500_000 and applied_loan_interest >= 24.0 and applied_loan_interest <= 28.0 ->
      "None"
    loan_amount >= 50_000 and loan_amount <= 125_000 ->
      "UBL1 interest rate should be 26-28%"
    loan_amount >= 126_000 and loan_amount <= 500_000 ->
      "UBL2 interest rate should be 24-28%"
    true ->
      "Interest rate not within UBL policy ranges"
  end

  sp_loan_requirement = sp_loan_requirement ++ [["Interest Rate",
    "#{if applied_loan_interest != nil, do: applied_loan_interest, else: "Not Specified"}%",
    interest_status,
    interest_action,
    "Pricing Policy Section"]]

  # 4. Loan Purpose Assessment
  purpose_status = if end_use_value != nil and end_use_value in loan_purpose_list,
    do: ["badge-success", "Pass"],
    else: ["badge-warning", "Deviation"]

  purpose_action = if end_use_value != nil and end_use_value in loan_purpose_list,
    do: "None",
    else: "Loan purpose must be from approved list"

  sp_loan_requirement = sp_loan_requirement ++ [["Loan Purpose",
    end_use_value || "Not Specified",
    purpose_status,
    purpose_action,
    "Loan Purpose Section"]]

  sp_loan_requirement
else
  # No loan requirement data available
  [["Loan Amount", "Not Specified", ["badge-error", "Failed"], "Loan requirement data missing", "Loan Amount Guidelines Section"],
   ["Tenure", "Not Specified", ["badge-error", "Failed"], "Loan requirement data missing", "Loan Tenure Guidelines Section"],
   ["Interest Rate", "Not Specified", ["badge-error", "Failed"], "Loan requirement data missing", "Pricing Policy Section"],
   ["Loan Purpose", "Not Specified", ["badge-error", "Failed"], "Loan requirement data missing", "Loan Purpose Section"]]
end

# Checks if there are atleast 2 verification details for the sole propreitorship
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sole_proprietorship, b ->
  # Get financial info
  financial_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_financial_info, %{}) || %{}

  # Check for income documents
  has_itr = length(Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []) > 0
  has_salary = length(Map.get(financial_info, :sole_proprietorship_salary, []) || []) > 0
  has_other_income = length(Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []) > 0

  has_income_docs = has_itr or has_salary or has_other_income
  sp_name = Map.get(sole_proprietorship || %{}, :name) || "Unknown"

  cond do
    # Pass if income docs available
    has_income_docs ->
      b ++ [["Income Documentation",
             sp_name <> " - Income Documents Verified",
             ["badge-success", "Pass"],
             "None",
             "Income Documents Section"]]

    # Deviation allowed for small loans
    loan_amount <= 99_000 ->
      b ++ [["Income Documentation",
             sp_name <> " - Income Documents Missing",
             ["badge-warning", "Deviation"],
             "Income documents not available for UBL-1",
             "Income Documents Section"]]

    # Fail for larger loans without docs
    true ->
      b ++ [["Income Documentation",
             sp_name <> " - Income Documents Missing",
             ["badge-warning", "Deviation"],
             "Income documentation mandatory for loan amount > 99,000",
             "Income Documents Section"]]
  end
end)

# Checks if kyc info entries exists for sole proprietorships and if there are no failed KYC checks
sp_demographics = Enum.reduce(sole_proprietorships || [], sp_demographics, fn sp, acc ->
  kyc_info = Map.get(sp || %{}, :sole_proprietorship_kyc_info, []) || []
  sp_name = Map.get(sp || %{}, :name) || "Unknown"

  # Check for verified PAN
  has_pan = Enum.any?(kyc_info, fn x ->
    Map.get(x || %{}, :document_type, "") == "PAN" and
    Map.get(x || %{}, :verification_status, "") == "Yes"
  end)

  # Check for verified Aadhaar
  has_aadhaar = Enum.any?(kyc_info, fn x ->
    Map.get(x || %{}, :document_type, "") in ["Aadhaar", "Aadhar"] and
    Map.get(x || %{}, :verification_status, "") == "Yes"
  end)

  # Check for verified Form 60
  has_form60 = Enum.any?(kyc_info, fn x ->
    Map.get(x || %{}, :document_type, "") == "Form 60" and
    Map.get(x || %{}, :verification_status, "") == "Yes"
  end)

  # Check for verified Voter ID
  has_voter_id = Enum.any?(kyc_info, fn x ->
    Map.get(x || %{}, :document_type, "") in ["Voter ID", "Voter Id", "VoterID"] and
    Map.get(x || %{}, :verification_status, "") == "Yes"
  end)

  # Check if address is present in borrower info
  current_address = Map.get(sp || %{}, :current_address, "")
  permanent_address = Map.get(sp || %{}, :permanent_address, "")
  address_line_1 = Map.get(sp || %{}, :address_line_1, "")
  address = Map.get(sp || %{}, :address, "")

  has_address = current_address not in [nil, ""] or
                permanent_address not in [nil, ""] or
                address_line_1 not in [nil, ""] or
                address not in [nil, ""]

  # Validate KYC documents
  # Valid if: (PAN + Aadhaar) OR (Form 60 + Voter ID + Aadhaar) AND Address is present
  valid_kyc = ((has_pan and has_aadhaar) or (has_form60 and has_voter_id and has_aadhaar)) and has_address

  # Determine appropriate message
  {status, message, action} = cond do
    valid_kyc ->
      {["badge-success", "Pass"], sp_name <> " - ID & Address Proof Verified", "None"}

    not has_address ->
      {["badge-warning", "Deviation"], sp_name <> " - Address Missing", "Address information required in borrower info"}

    true ->
      {["badge-warning", "Deviation"], sp_name <> " - Missing or Incorrect Proof", "Required: (PAN + Aadhaar) OR (Form 60 + Voter ID + Aadhaar) + Address"}
  end

  acc = acc ++ [["Identity & Address Proof", message, status, action, "KYC Policy Section"]]
  # Checks if any of the sole proprietorship is obligated for foir
  credit_info = Map.get(sp || %{}, :sole_proprietorship_credit_info, []) || []
  ach = Enum.any?(credit_info, fn ci ->
    existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) || []
    Enum.any?(existing_loans, fn vl ->
      Map.get(vl || %{}, :obligated_for_foir, false)
    end)
  end)
  # Checks if dpb for all sole proprietorships are present
  dob = Map.get(sp || %{}, :dob, nil)
  applicant_type = Map.get(sp || %{}, :applicant_type, "")
  acc = if dob != nil do
    if ach do
      cond do
        # Checks the age verification of different type of applicant if they are obligated for foir
        applicant_type == "Applicant" and calculate_age.(dob) in 21..60 -> acc ++ [["Age Validation", "Age Verified(Income Considered)", ["badge-success", "Pass"], "None", "Age Validation Section"]]
        applicant_type in ["Co-Applicant", "Guarantor"] and calculate_age.(dob) in 18..70 -> acc ++ [["Age Validation", "Age Verified(Income Considered)", ["badge-success", "Pass"], "None", "Age Validation Section"]]
        true -> acc ++ [["Age Validation", "Age Not Within Required Range", ["badge-warning", "Deviation"], "Applicant: 21-60 years; Co-Applicant/Guarantor: 18-70 years", "Age Validation Section"]]
      end
    else
        # Checks the age verification of different type of applicant if they are not obligated for foir
      cond do
        applicant_type == "Applicant" and calculate_age.(dob) in 21..60 -> acc ++ [["Age Validation", "Age Verified(Income Not Considered)", ["badge-success", "Pass"], "None", "Age Validation Section"]]
        applicant_type in ["Co-Applicant", "Guarantor"] and calculate_age.(dob) in 18..70 -> acc ++ [["Age Validation", "Age Verified(Income Not Considered)", ["badge-success", "Pass"], "None", "Age Validation Section"]]
        true -> acc ++ [["Age Validation", "Age Not Within Required Range", ["badge-warning", "Deviation"], "Applicant: 21-60 years; Co-Applicant/Guarantor: 18-70 years", "Age Validation Section"]]
      end
    end
  else
    acc ++ [["Age Validation", "Age Data Not Present", ["badge-warning", "Deviation"], "Please provide age data", "Age Validation Section"]]
  end

end)

"WORKS - 2"

sp_applicant = Enum.find(sole_proprietorships || [], fn sp ->
  Map.get(sp || %{}, :applicant_type, "") == "Applicant"
end) || %{}
# Checks if an applicant is present and if they have the kyc docs in the bkyc list and they are verified
sp_business = if sp_applicant not in [nil, %{}] do
  kyc_info = Map.get(sp_applicant, :sole_proprietorship_kyc_info, []) || []
  if Enum.any?(kyc_info, fn ki ->
    Map.get(ki || %{}, :document_type, "") in bkyc_list and Map.get(ki || %{}, :verification_status, "") == "Yes"
  end),
    do: sp_business ++ [["BKYC", "Business KYC Verified", ["badge-success", "Pass"], "None", "KYC Policy Section"]],
    else: sp_business ++ [["BKYC", "Missing Business KYC Documents", ["badge-warning", "Deviation"], "Udhyam Required for Business KYC", "KYC Policy Section"]]
else
  sp_business ++ [["BKYC", "Missing Business KYC Documents", ["badge-warning", "Deviation"], "Udhyam Required for Business KYC", "KYC Policy Section"]]
end

# Checks if any business checks fail and adds it to checks section
info = if Enum.any?(sp_business, fn [_,_,x,_, _] -> x in [["badge-warning", "Deviation"], ["badge-warning", "Deviation"]] end),
  do: check(info, "BUSINESS AND REFERENCES", :failed),
  else: check(info, "BUSINESS AND REFERENCES", :passed)

"WORKS - 3"


# NET INCOME CALCULATIONS
net_income = 0
net_income = Enum.reduce(sole_proprietorships || [], net_income, fn sole_proprietorship, income ->
  financial_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_financial_info, %{}) || %{}
  itr_financials = Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []

  # Get business income from P&L
  income_pnl = List.first(itr_financials)
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:sole_proprietorship_debits, %{})
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:ebidta, %{amount: 0}) || %{amount: 0}

  income_pnl = return_amount.(income_pnl)

  # Get other income
  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []
  other_income = Enum.reduce(other_income_entries, 0, fn ie, oi ->
    net_monthly_income = Map.get(ie || %{}, :net_monthly_income, %{amount: 0}) || %{amount: 0}
    oi + return_amount.(net_monthly_income)
  end)

  # Get salary income
  salary_entries = Map.get(financial_info, :sole_proprietorship_salary, []) || []
  salary = Enum.reduce(salary_entries, 0, fn salary, s ->
    net_salary = Map.get(salary || %{}, :net_salary, %{amount: 0}) || %{amount: 0}
    s + return_amount.(net_salary)
  end)

  # Add all income sources
  income + ((income_pnl/12) + salary + other_income)
end)

net_monthly_business_income = 0
net_monthly_business_income = Enum.reduce(sole_proprietorships || [], net_monthly_business_income, fn sole_proprietorship, income ->
  financial_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_financial_info, %{}) || %{}
  itr_financials = Map.get(financial_info, :sole_proprietorship_itr_and_financials, []) || []

  # Get business income from P&L
  income_pnl = List.first(itr_financials)
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:sole_proprietorship_debits, %{})
               |> then(fn x -> if(x == nil, do: %{}, else: x) end)
               |> Map.get(:ebidta, %{amount: 0}) || %{amount: 0}

  income_pnl = return_amount.(income_pnl)

  # Get other income
  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []
  other_income = Enum.reduce(other_income_entries, 0, fn ie, oi ->
    net_monthly_income = Map.get(ie || %{}, :net_monthly_income, %{amount: 0}) || %{amount: 0}
    oi + return_amount.(net_monthly_income)
  end)

  # Add all income sources
  income + ((income_pnl/12) + other_income)
end)


total_outstanding = Enum.reduce(sole_proprietorships || [], 0, fn sole_proprietorship, obligation ->
  credit_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_credit_info, []) || []
  ob = Enum.reduce(credit_info, 0, fn ci, sum ->
    existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) || []
    valid_loans = Enum.filter(existing_loans, fn vl ->
      Map.get(vl || %{}, :obligated_for_foir, false) and Map.get(vl || %{}, :loan_type, "") == "Unsecured"
    end)
    sum_obliged = Enum.reduce(valid_loans, 0, fn vl, s ->
      outstanding_amount = Map.get(vl || %{}, :outstanding_amount, %{amount: 0}) || %{amount: 0}
      s = s + return_amount.(outstanding_amount)
    end)
    sum = sum + sum_obliged
  end)
  obligation = obligation + ob
end)

# Net Cash Flow Calculation - Commented out
# net_cash_flow = 0
# net_cash_flow = Enum.reduce(sole_proprietorships || [], net_cash_flow, fn sole_proprietorship, cash_flow ->
#   # Get business income from P&L
#   turnover = (sole_proprietorship.sole_proprietorship_financial_info.sole_proprietorship_gst || %{})
#                |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#                |> Map.get(:sole_proprietorship_gst_returns, [])
#                |> List.first()
#                |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#                |> Map.get(:sole_proprietorship_gst_analysis, %{})
#                |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#                |> Map.get(:turnover) || %{amount: 0}
#
#   turnover = return_amount.(turnover)
#
#   expenses = Enum.reduce(sole_proprietorship.sole_proprietorship_financial_info.sole_proprietorship_other_income_and_expenses || [], 0, fn ie, oi ->
#     oi + (return_amount.(ie.sole_proprietorship_business_expenses.total_business_expenses || %{amount: 0}) * 12) + (return_amount.(ie.sole_proprietorship_personal_expenses.total_personal_expense || %{amount: 0}) * 12)
#   end)
#
#   # Get other income
#
#   # Get salary income
#   cash_flow + (turnover - expenses)
# end)

# Set net_cash_flow to 0 since calculation is commented out
net_cash_flow = 0

# House Expenses Calculation - Commented out
# house_expenses = 0
# house_expenses = Enum.reduce(sole_proprietorships || [], house_expenses, fn sole_proprietorship, cash_flow ->
#   # Get salary income
#   expenses = Enum.reduce(sole_proprietorship.sole_proprietorship_financial_info.sole_proprietorship_other_income_and_expenses || [], 0, fn ie, oi ->
#     oi + return_amount.(ie.sole_proprietorship_personal_expenses.total_personal_expense || %{amount: 0})
#   end)
#   cash_flow + expenses
# end)

# Set house_expenses to 0 since calculation is commented out
house_expenses = 0

"WORKS - 4"
# OBLIGATIONS

obligations = Enum.reduce(sole_proprietorships || [], 0, fn sole_proprietorship, obligation ->
  credit_info = Map.get(sole_proprietorship || %{}, :sole_proprietorship_credit_info, []) || []
  ob = Enum.reduce(credit_info, 0, fn ci, sum ->
    existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) || []
    valid_loans = Enum.filter(existing_loans, fn vl ->
      Map.get(vl || %{}, :obligated_for_foir, false)
    end)
    sum_obliged = Enum.reduce(valid_loans, 0, fn vl, s ->
      monthly_obligations = Map.get(vl || %{}, :monthly_obligations, %{amount: 0}) || %{amount: 0}
      s = s + return_amount.(monthly_obligations)
    end)
    sum = sum + sum_obliged
  end)
  obligation = obligation + ob
end)

"WORKS - 5"
monthly_emi = if loan_requirement not in [%{}, nil] do
  applied_loan_interest = Map.get(loan_requirement, :applied_loan_interest, nil)
  applied_loan_tenure = Map.get(loan_requirement, :applied_loan_tenure, nil)
  if loan_amount != nil and loan_amount != 0 and applied_loan_interest != nil and applied_loan_interest != 0 and applied_loan_tenure != nil and applied_loan_tenure != 0,
    do: calculate_emi.(loan_amount, applied_loan_interest, applied_loan_tenure),
    else: 0
else
  0
end

"WORKS - 6"

# ========== COMPREHENSIVE FOIR CALCULATION (UDC-aligned, paise math) ==========
# Money parsing helpers (paise/rupees)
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

# Operating expenses helper (matches UDC)
extract_operating_expenses_rupees = fn other_income_records ->
  Enum.reduce(other_income_records, 0, fn record, acc ->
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

# Global average business credits in rupees (used for factoring)
compute_avg_business_credits_rupees = fn ->
  sp_applicant_list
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
    {total, count} -> total / count / 100
  end
end

avg_business_credits_rupees = compute_avg_business_credits_rupees.()

# Income calculations (paise)
compute_business_income_for_foir_paise = fn ->
  sp_applicant_list
  |> Enum.reduce(0, fn sp, acc ->
    business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
    get_business_info_by_idx = fn idx ->
      Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
    end
    get_industry_margin_for_idx = fn idx ->
      business_info = get_business_info_by_idx.(idx)
      business_info_udf = udf.(business_info)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      locality = Map.get(business_info_udf, "Locality Type")
      get_industry_margin.(nob, locality)
    end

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

      industry_margin = get_industry_margin_for_idx.(analysis_idx)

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
  sp_applicant_list
  |> Enum.reduce(0, fn sp, acc ->
    business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
    get_business_info_by_idx = fn idx ->
      Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
    end
    get_industry_margin_for_idx = fn idx ->
      business_info = get_business_info_by_idx.(idx)
      business_info_udf = udf.(business_info)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      locality = Map.get(business_info_udf, "Locality Type")
      get_industry_margin.(nob, locality)
    end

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

      average_net_monthly_revenue_rupees = div(amount1 + amount2 + amount3, 3)
      total_operating_expenses_rupees = extract_operating_expenses_rupees.([record])
      base_revenue_rupees = average_net_monthly_revenue_rupees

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

      industry_margin = get_industry_margin_for_idx.(record_idx)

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
  sp_applicant_list
  |> Enum.reduce(0, fn sp, acc ->
    business_info_list = Map.get(sp, :sole_proprietorship_business_info) || Map.get(sp, "sole_proprietorship_business_info") || []
    get_business_info_by_idx = fn idx ->
      Enum.at(business_info_list, idx) || List.first(business_info_list) || %{}
    end
    get_industry_margin_for_idx = fn idx ->
      business_info = get_business_info_by_idx.(idx)
      business_info_udf = udf.(business_info)
      nob = Map.get(business_info, :nature_of_business) || Map.get(business_info, "nature_of_business")
      locality = Map.get(business_info_udf, "Locality Type")
      get_industry_margin.(nob, locality)
    end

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

        per_month_sale_value = Map.get(record, :value_1) || Map.get(record, "value_1") || 0
        sale_price_value = Map.get(record, :field_2) || Map.get(record, "field_2") || 0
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

        industry_margin = get_industry_margin_for_idx.(itr_idx)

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
  sp_applicant_list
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
  (sole_proprietorships || [])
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
        obligated_for_foir = Map.get(loan, :obligated_for_foir) || Map.get(loan, "obligated_for_foir") || false

        if obligated_for_foir do
          acc3
        else
          monthly_obligations = Map.get(loan, :monthly_obligations) || Map.get(loan, "monthly_obligations")
          obligation_amount = parse_money_paise.(monthly_obligations) || 0
          acc3 + obligation_amount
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

applied_loan_amount_val = Map.get(loan_requirement, :applied_loan_amount) || Map.get(loan_requirement, "applied_loan_amount")
applied_loan_interest = Map.get(loan_requirement, :applied_loan_interest) || Map.get(loan_requirement, "applied_loan_interest")
applied_loan_tenure = Map.get(loan_requirement, :applied_loan_tenure) || Map.get(loan_requirement, "applied_loan_tenure")

prospective_emi_paise =
  case {applied_loan_amount_val, applied_loan_interest, applied_loan_tenure} do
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

# FOIR calculations (single-layer selection)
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
  is_ubl2 and is_number(foir_business) and is_number(foir_kachha) and foir_business > 50 and foir_kachha > 50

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
    value when is_number(value) -> :erlang.float_to_binary(value * 1.0, decimals: 2) <> "%"
    _ -> "Enter Data"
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

# Personal expenses (paise)
total_personal_expenses_paise =
  sp_applicant_list
  |> Enum.reduce(0, fn sp, total ->
    financial_info =
      case Map.get(sp, :sole_proprietorship_financial_info) do
        list when is_list(list) -> List.first(list) || %{}
        %{} = info -> info
        _ -> %{}
      end

    other_income_entries =
      Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
        Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
        []

    sp_personal_expenses = Enum.reduce(other_income_entries, 0, fn entry, sum ->
      personal_expenses =
        Map.get(entry, :sole_proprietorship_personal_expenses) ||
          Map.get(entry, "sole_proprietorship_personal_expenses") ||
          %{}

      personal_expenses_list =
        case personal_expenses do
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end

      Enum.reduce(personal_expenses_list, sum, fn pe_record, acc ->
        personal_expenses_udf =
          Map.get(pe_record, :udfd) ||
            Map.get(pe_record, "udfd") ||
            %{}

        house_rent = Map.get(pe_record, :house_rent_per_month) || Map.get(pe_record, "house_rent_per_month")
        children_education = Map.get(pe_record, :children_education_per_month) || Map.get(pe_record, "children_education_per_month")
        medical_cost = Map.get(pe_record, :medical_cost_per_month) || Map.get(pe_record, "medical_cost_per_month")
        other_personal_expense = Map.get(pe_record, :other_personal_expense_per_month) || Map.get(pe_record, "other_personal_expense_per_month")

        core_expenses_paise =
          [house_rent, children_education, medical_cost, other_personal_expense]
          |> Enum.reduce(0, fn value, field_acc ->
            if value != nil do
              amount_rupees = parse_money_rupees.(value)
              field_acc + trunc(amount_rupees * 100)
            else
              field_acc
            end
          end)

        udf_field_names = ["Life Insurance", "Health Insurance", "Vehicle Insurance", "Chit fund", "Electricity", "Groceries"]

        udf_expenses_paise =
          udf_field_names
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

free_cash_flows_paise = total_income_considered_paise - existing_emi_paise - prospective_emi_paise - total_personal_expenses_paise

# Unsecured POS (paise)
unsecured_loan_types =
  [
    "Personal Loan",
    "Business Loan",
    "Credit Card",
    "BNPL",
    "Cash Credit",
    "Overdraft",
    "Mudra Loan",
    "JLG / MFI loan",
    "Consumer Durable loan",
    "Other Unsecured Term loan",
    "Other unsecured loan"
  ]
  |> Enum.map(fn t -> t |> String.downcase() |> String.trim() end)

unsecured_pos_paise =
  sole_proprietorships
  |> Enum.reduce(0, fn sp, total ->
    credit_infos =
      Map.get(sp, :sole_proprietorship_credit_info) ||
        Map.get(sp, "sole_proprietorship_credit_info") ||
        []
      |> case do
        list when is_list(list) -> list
        %{} = info -> [info]
        _ -> []
      end

    sp_unsecured = Enum.reduce(credit_infos, 0, fn ci, sum ->
      existing_loans =
        Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) ||
          Map.get(ci || %{}, "sole_proprietorship_existing_loans", []) ||
          []
          |> case do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end

      loans_unsecured = Enum.reduce(existing_loans, 0, fn loan, unsecured_sum ->
        loan_type_raw = Map.get(loan || %{}, :loan_type, "") || Map.get(loan || %{}, "loan_type", "") || ""
        loan_type = loan_type_raw |> to_string() |> String.downcase() |> String.trim()
        outstanding_amount_value = Map.get(loan || %{}, :outstanding_amount, %{amount: 0}) || Map.get(loan || %{}, "outstanding_amount", %{amount: 0}) || %{amount: 0}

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

# Turnover inputs driven by FOIR selection
pd_allowed_for_turnover =
  case product do
    "UBL2" -> is_number(foir_business) and is_number(foir_kachha) and foir_business > 50 and foir_kachha > 50
    _ -> true
  end

turnover_assessment_options =
  [{:banking_credit, business_income_for_foir_paise}, {:other_income, kachha_income_for_foir_paise}] ++
    (if pd_allowed_for_turnover, do: [{:pd_income, pd_income_for_foir_paise}], else: [])
  |> Enum.filter(fn {_k, v} -> is_number(v) and v > 0 end)

{overall_source_type_for_turnover, _} =
  case turnover_assessment_options do
    [] -> {:banking_credit, business_income_for_foir_paise}
    options -> Enum.max_by(options, fn {_k, v} -> v end)
  end

monthly_base_revenue_rupees =
  case overall_source_type_for_turnover do
    :other_income ->
      sp_applicant_list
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
      sp_applicant_list
      |> Enum.reduce(0, fn sp, acc ->
        financial_info =
          Map.get(sp, :sole_proprietorship_financial_info) ||
            Map.get(sp, "sole_proprietorship_financial_info") ||
            %{}

        bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts) || Map.get(financial_info, "sole_proprietorship_bank_accounts") || []

        bank_accounts
        |> Enum.reduce(acc, fn account, acc2 ->
          analyses = Map.get(account, :sole_proprietorship_banking_analysis) || Map.get(account, "sole_proprietorship_banking_analysis") || []

          analyses
          |> Enum.reduce(acc2, fn analysis, acc3 ->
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

            {total_credits, count} =
              breakdowns
              |> Enum.reduce({0, 0}, fn record, {total_acc, count_acc} ->
                credit =
                  Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                    Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") ||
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
                  nil -> {total_acc, count_acc}
                  amount -> {total_acc + amount, count_acc + 1}
                end
              end)

            avg_credits_rupees =
              case count do
                0 -> 0
                c -> (total_credits / 100) / c
              end

            acc3 + avg_credits_rupees
          end)
        end)
      end)

    :pd_income ->
      sp_applicant_list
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
        |> Enum.reduce(acc, fn itr, acc2 ->
          income_sources =
            case Map.get(itr, :sole_proprietorship_income_sources) || Map.get(itr, "sole_proprietorship_income_sources") do
              nil -> []
              list when is_list(list) -> list
              %{} = record -> [record]
              _ -> []
            end

          total_revenue_rupees =
            income_sources
            |> Enum.reduce(0, fn record, revenue_acc ->
              udfd = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
              per_month_sale = Map.get(record, :value_1) || Map.get(record, "value_1") || 0
              sale_price = Map.get(record, :field_2) || Map.get(record, "field_2") || 0

              per_month_rupees = parse_udf_number.(per_month_sale)
              sale_price_rupees = parse_udf_number.(sale_price)
              operating_expense_value =
                Map.get(udfd, "Operating Expense") ||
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

# Annual salary (rupees)
total_salary_annual_rupees =
  sp_applicant_list
  |> Enum.reduce(0, fn sp, total ->
    financial_info =
      case Map.get(sp, :sole_proprietorship_financial_info) do
        list when is_list(list) -> List.first(list) || %{}
        %{} = info -> info
        _ -> %{}
      end

    salary_entries = Map.get(financial_info, :sole_proprietorship_salary) || Map.get(financial_info, "sole_proprietorship_salary") || []

    sp_salary = Enum.reduce(salary_entries, 0, fn salary_record, sum ->
      net_salary_value = Map.get(salary_record, :net_salary) ||
        Map.get(salary_record, "net_salary")
      net_salary_rupees = parse_money_rupees.(net_salary_value)
      sum + net_salary_rupees
    end)

    total + sp_salary
  end)

# Gross assessed annual turnover (rupees)
gross_assessed_annual_turnover_rupees = (monthly_base_revenue_rupees * 12) + (total_salary_annual_rupees * 12)

applied_loan_amount_rupees = parse_money_rupees.(applied_loan_amount_val)
total_unsecured_exposure_rupees = (unsecured_pos_paise / 100) + applied_loan_amount_rupees

unsecured_leverage_percentage =
  if gross_assessed_annual_turnover_rupees > 0 do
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
  if selected_assessment != :none and is_number(selected_foir) do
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

foir_unavailable_message =
  if selected_assessment == :none do
    ["FOIR not available – no valid assessment option"]
  else
    []
  end

show_foir_table_global = length(foir_table_rows_global) > 0

# Preserve BRE UI sections with updated calculations
# IMTL Financial Analysis (Credit Approval): thresholds + five-type status model
max_foir_percent = 60
max_unsecured_leverage_percent = 25

fa_badge_pass = ["badge-success", "Pass"]
fa_badge_deviation = ["badge-warning", "Deviation"]
fa_badge_action_required = ["badge-info", "Action Required"]
# Mannjal summary UI only styles badge-success / badge-warning / badge-info / badge-error.
# badge-neutral and badge-secondary stringify as "badge-neutralNot Assessed" etc. in Status cells.
fa_badge_not_assessed = ["badge-info", "Not Assessed"]
fa_badge_info = ["badge-info", "Info"]

# FOIR / leverage / cash-flow detail tables use the same 5-column shape as BRE summaries so Status
# cells render badge-info (blue) and other badges correctly; 2-col Key/Value cells stringify badges.

imtl_fa_policy_foir = "FOIR policy — max " <> to_string(max_foir_percent) <> "% (selected income path)"
imtl_fa_policy_lev = "Unsecured leverage — max " <> to_string(max_unsecured_leverage_percent) <> "% of GAT"
imtl_fa_policy_cf = "Cash flow — income less obligations, EMI, personal expenses"
imtl_fa_none = "None"

selected_income_for_foir_rupees = total_income_considered_paise / 100
total_existing_loan_emi_rupees = existing_emi_paise / 100
monthly_emi_rupees = prospective_emi_paise / 100
total_personal_expenses_rupees = total_personal_expenses_paise / 100
foir_percentage_value = selected_foir || 0

imtl_foir_path_valid = selected_assessment != :none
imtl_foir_income_positive = total_income_considered_paise > 0

imtl_foir_pct_for_rule =
  if imtl_foir_path_valid and imtl_foir_income_positive and is_number(selected_foir), do: selected_foir, else: nil

imtl_foir_status =
  cond do
    not imtl_foir_path_valid -> fa_badge_not_assessed
    not imtl_foir_income_positive -> fa_badge_action_required
    is_number(imtl_foir_pct_for_rule) and imtl_foir_pct_for_rule <= max_foir_percent -> fa_badge_pass
    is_number(imtl_foir_pct_for_rule) -> fa_badge_deviation
    true -> fa_badge_action_required
  end

foir_status = imtl_foir_status

imtl_foir_result_notice =
  cond do
    not imtl_foir_path_valid ->
      case foir_unavailable_message do
        [m | _] -> m
        _ -> "FOIR not available – no valid assessment option"
      end

    not imtl_foir_income_positive ->
      "Action required: FOIR income denominator is zero or missing"

    is_number(selected_foir) ->
      Float.to_string(round_value.(selected_foir, 2)) <> "%"

    true ->
      "—"
  end

# Backfill legacy summary variables with aggregates for downstream UI
business_breakdowns = [
  %{label: "Business Credits", net_income_before: nil, factoring: nil, net_income_after: nil, industry_margin: nil, income_for_foir: business_income_for_foir_paise / 100},
  %{label: "Kachha Bills", net_income_before: nil, factoring: nil, net_income_after: nil, industry_margin: nil, income_for_foir: kachha_income_for_foir_paise / 100},
  %{label: "PD Income", net_income_before: nil, factoring: nil, net_income_after: nil, industry_margin: nil, income_for_foir: pd_income_for_foir_paise / 100}
] |> Enum.filter(fn row -> is_number(row.income_for_foir) and row.income_for_foir > 0 end)

salary_breakdowns =
  if salary_income_paise > 0 do
    [%{label: "Salary", net_salary: salary_income_paise / 100, factoring: nil, income_for_foir: salary_income_paise / 100}]
  else
    []
  end

foir_totals = %{
  business_breakdowns: business_breakdowns,
  salary_breakdowns: salary_breakdowns,
  source_types: if(selected_assessment == :none, do: [], else: [selected_assessment]),
  total_income_for_foir: total_income_considered_paise / 100
}

# Create per-business breakdown table
business_table_rows = Enum.map(foir_totals.business_breakdowns || [], fn business ->
  [
    business.label,
    round_value.(business.net_income_before, 2),
    (if is_number(business.factoring), do: round_value.(business.factoring, 2), else: "—"),
    round_value.(business.net_income_after, 2),
    round_value.(business.industry_margin, 2),
    round_value.(business.income_for_foir, 2)
  ]
end)

# Create salary breakdown table
salary_table_rows = Enum.map(foir_totals.salary_breakdowns || [], fn salary ->
  [
    salary.label,
    round_value.(salary.net_salary, 2),
    round_value.(salary.factoring, 2),
    "—",  # No "after factoring" for salary (it's already factored)
    "—",  # No industry margin for salary
    round_value.(salary.income_for_foir, 2)
  ]
end)

# Combine business and salary rows
all_table_rows = business_table_rows ++ salary_table_rows

business_table = if length(all_table_rows) > 0 do
  [
    ["Source", "Net Monthly Income (Before Factoring)", "Factoring", "Net Monthly Income (After Factoring)", "Industry Margin (%)", "Income Considered for FOIR"] |
    all_table_rows
  ]
else
  [
    ["Source", "Net Monthly Income (Before Factoring)", "Factoring", "Net Monthly Income (After Factoring)", "Industry Margin (%)", "Income Considered for FOIR"],
    ["No income sources found", "—", "—", "—", "—", "—"]
  ]
end

# Create FOIR-related tables for grouping into Financial Analysis subsection
foir_calculation_table = table("FOIR CALCULATION - PER INCOME SOURCE", :table, business_table)

# Create FOIR table based on conditions (convert list format to table format)
foir_table = case {show_foir_table_global, foir_unavailable_message} do
  {true, _} ->
    foir_table_rows = [
      ["FOIR — Income assessment", Atom.to_string(selected_assessment), fa_badge_info, imtl_fa_none, imtl_fa_policy_foir],
      [
        "FOIR — Total income considered for FOIR (monthly)",
        to_string(round_value.(selected_income_for_foir_rupees, 2)),
        fa_badge_info,
        imtl_fa_none,
        imtl_fa_policy_foir
      ],
      [
        "FOIR — Fixed obligations for FOIR (monthly)",
        to_string(round_value.(total_existing_loan_emi_rupees, 2)),
        fa_badge_info,
        imtl_fa_none,
        imtl_fa_policy_foir
      ],
      ["FOIR — EMI for proposed loan (monthly)", to_string(round_value.(monthly_emi_rupees, 2)), fa_badge_info, imtl_fa_none, imtl_fa_policy_foir],
      [
        "FOIR — Sum of obligation and EMI (monthly)",
        to_string(round_value.(total_emi_paise / 100, 2)),
        fa_badge_info,
        imtl_fa_none,
        imtl_fa_policy_foir
      ],
      ["FOIR — FOIR % (overall)", imtl_foir_result_notice, imtl_foir_status, imtl_fa_none, imtl_fa_policy_foir]
    ]

    table("FOIR", :table, [summary_title | foir_table_rows])

  {false, [msg]} ->
    table("FOIR", :table, [summary_title | [["FOIR — Notice", msg, fa_badge_action_required, imtl_fa_none, imtl_fa_policy_foir]]])

  {false, []} ->
    table(
      "FOIR",
      :table,
      [summary_title | [["FOIR — Notice", "FOIR calculation data not available", fa_badge_action_required, imtl_fa_none, imtl_fa_policy_foir]]]
    )

  _ ->
    table(
      "FOIR",
      :table,
      [summary_title | [["FOIR — Notice", "FOIR calculation data not available", fa_badge_action_required, imtl_fa_none, imtl_fa_policy_foir]]]
    )
end

# Unsecured leverage summary (convert list format to table format)
imtl_turnover_valid = gross_assessed_annual_turnover_rupees > 0

imtl_leverage_status =
  cond do
    not imtl_turnover_valid -> fa_badge_not_assessed
    is_number(unsecured_leverage_percentage) and unsecured_leverage_percentage <= max_unsecured_leverage_percent ->
      fa_badge_pass

    is_number(unsecured_leverage_percentage) ->
      fa_badge_deviation

    true ->
      fa_badge_action_required
  end

unsecured_leverage_status = imtl_leverage_status

unsecured_leverage_pct_result =
  if imtl_turnover_valid do
    Float.to_string(round_value.(unsecured_leverage_percentage, 2)) <> "%"
  else
    "Not computable (turnover missing or zero)"
  end

unsecured_leverage_table_rows = [
  ["Leverage — Unsecured POS", to_string(round_value.(unsecured_pos_paise / 100, 2)), fa_badge_info, imtl_fa_none, imtl_fa_policy_lev],
  [
    "Leverage — Applied loan amount",
    to_string(round_value.(applied_loan_amount_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_lev
  ],
  [
    "Leverage — Total unsecured exposure",
    to_string(round_value.(total_unsecured_exposure_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_lev
  ],
  [
    "Leverage — Gross assessed annual turnover",
    to_string(round_value.(gross_assessed_annual_turnover_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_lev
  ],
  ["Leverage — Unsecured leverage % (overall)", unsecured_leverage_pct_result, imtl_leverage_status, imtl_fa_none, imtl_fa_policy_lev]
]

unsecured_leverage_table = table("UNSECURED LEVERAGE CALCULATION", :table, [summary_title | unsecured_leverage_table_rows])

# Free cash flow summary (convert list format to table format)
cash_flow = free_cash_flows_paise / 100

imtl_cash_flow_status =
  cond do
    not imtl_foir_path_valid -> fa_badge_not_assessed
    not imtl_foir_income_positive -> fa_badge_action_required
    cash_flow > 0 -> fa_badge_pass
    true -> fa_badge_deviation
  end

cash_flow_status = imtl_cash_flow_status

cash_flows_table_rows = [
  [
    "Cash flow — Total income (considered for FOIR)",
    to_string(round_value.(selected_income_for_foir_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_cf
  ],
  [
    "Cash flow — Fixed EMI obligations",
    to_string(round_value.(total_existing_loan_emi_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_cf
  ],
  ["Cash flow — EMI for proposed loan", to_string(round_value.(monthly_emi_rupees, 2)), fa_badge_info, imtl_fa_none, imtl_fa_policy_cf],
  [
    "Cash flow — Personal expenses",
    to_string(round_value.(total_personal_expenses_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_cf
  ],
  ["Cash flow — Net cash flow (overall)", to_string(round_value.(cash_flow, 2)), imtl_cash_flow_status, imtl_fa_none, imtl_fa_policy_cf]
]

cash_flows_table = table("CASH FLOWS", :table, [summary_title | cash_flows_table_rows])

# Note: financial_analysis_tables is bound after sole_prop_bank_info_encoded (IMTL BRE summary uses upload actions).

# Note: Financial Analysis section will be created AFTER individual summaries
# to prevent individual summaries from being nested inside it

# Checks alignment — IMTL Financial Analysis: all three rules must Pass
imtl_fa_core_pass? =
  imtl_foir_status == fa_badge_pass and imtl_leverage_status == fa_badge_pass and imtl_cash_flow_status == fa_badge_pass

info = if imtl_fa_core_pass?, do: check(info, "FOIR", :passed), else: check(info, "FOIR", :failed)

# Helper function to perform credit bureau checks
check_credit_bureau = fn(credit_info, person_type, is_ubl1, is_ubl2) ->
  credit_checks = []

  if credit_info not in [%{}, nil] do
    credit_bureau_raw = Map.get(credit_info, :credit_bureau, "") || ""
    credit_bureau = String.trim(credit_bureau_raw)
    credit_score_raw = Map.get(credit_info, :credit_score, nil)

    # Convert credit_score to integer if it's a string
    credit_score = case credit_score_raw do
      val when is_integer(val) -> val
      val when is_float(val) -> trunc(val)
      val when is_binary(val) ->
        case Integer.parse(val) do
          {int_val, _} -> int_val
          :error -> nil
        end
      _ -> credit_score_raw
    end

    credit_checks = case credit_bureau do
      "CIBIL" ->
        cond do
          credit_score != nil and credit_score in 650..900 ->
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "Credit Score Verified",
                             ["badge-success", "Pass"],
                             "Score meets minimum requirement of 650",
                             "Bureau Section"]]
          credit_score != nil and credit_score in 625..649 ->
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "Score In Deviation Range",
                             ["badge-warning", "Deviation"],
                             "Score within acceptable deviation range (625-649). Requires justification.",
                             "Bureau Section"]]
          credit_score == -1 ->
            # New to Credit logic: Co-Applicant always Pass, Applicant: UBL1 Pass, UBL2 Deviation
            {status, action} = cond do
              person_type == "Co-Applicant" ->
                {["badge-success", "Pass"], "None"}
              person_type == "Applicant" and is_ubl1 ->
                {["badge-success", "Pass"], "None"}
              person_type == "Applicant" and is_ubl2 ->
                {["badge-warning", "Deviation"], "No credit history. Additional assessment required."}
              true ->
                {["badge-warning", "Deviation"], "No credit history. Additional assessment required."}
            end
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "New to Credit",
                             status,
                             action,
                             "Bureau Section"]]
          true ->
            credit_checks ++ [["Credit Score(CIBIL) - #{person_type}",
                             "Score Below Minimum",
                             ["badge-warning", "Deviation"],
                             "Score below minimum acceptable range of 625",
                             "Bureau Section"]]
        end

      "Equifax" ->
        cond do
          credit_score != nil and credit_score in 650..900 ->
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "Credit Score Verified",
                             ["badge-success", "Pass"],
                             "Score meets minimum requirement of 650",
                             "Bureau Section"]]
          credit_score != nil and credit_score in 625..649 ->
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "Score In Deviation Range",
                             ["badge-warning", "Deviation"],
                             "Score within acceptable deviation range (625-649). Requires justification.",
                             "Bureau Section"]]
          credit_score == -1 ->
            # New to Credit logic: Co-Applicant always Pass, Applicant: UBL1 Pass, UBL2 Deviation
            {status, action} = cond do
              person_type == "Co-Applicant" ->
                {["badge-success", "Pass"], "None"}
              person_type == "Applicant" and is_ubl1 ->
                {["badge-success", "Pass"], "None"}
              person_type == "Applicant" and is_ubl2 ->
                {["badge-warning", "Deviation"], "No credit history. Additional assessment required."}
              true ->
                {["badge-warning", "Deviation"], "No credit history. Additional assessment required."}
            end
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "New to Credit",
                             status,
                             action,
                             "Bureau Section"]]
          true ->
            credit_checks ++ [["Credit Score(Equifax) - #{person_type}",
                             "Score Below Minimum",
                             ["badge-warning", "Deviation"],
                             "Score below minimum acceptable range of 625",
                             "Bureau Section"]]
        end

      "CRIF" ->
        cond do
          credit_score != nil and credit_score in 600..900 ->
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "Credit Score Verified",
                             ["badge-success", "Pass"],
                             "Score meets minimum requirement of 600",
                             "Bureau Section"]]
          credit_score != nil and credit_score in 575..599 ->
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "Score In Deviation Range",
                             ["badge-warning", "Deviation"],
                             "Score within acceptable deviation range (575-599). Requires justification.",
                             "Bureau Section"]]
          credit_score == -1 ->
            # New to Credit logic: Co-Applicant always Pass, Applicant: UBL1 Pass, UBL2 Deviation
            {status, action} = cond do
              person_type == "Co-Applicant" ->
                {["badge-success", "Pass"], "None"}
              person_type == "Applicant" and is_ubl1 ->
                {["badge-success", "Pass"], "None"}
              person_type == "Applicant" and is_ubl2 ->
                {["badge-warning", "Deviation"], "No credit history. Additional assessment required."}
              true ->
                {["badge-warning", "Deviation"], "No credit history. Additional assessment required."}
            end
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "New to Credit",
                             status,
                             action,
                             "Bureau Section"]]
          true ->
            credit_checks ++ [["Credit Score(CRIF) - #{person_type}",
                             "Score Below Minimum",
                             ["badge-warning", "Deviation"],
                             "Score below minimum acceptable range of 575",
                             "Bureau Section"]]
        end

      # Unsupported bureau
      _ ->
        credit_checks ++ [["Credit Score - #{person_type}",
                          "Unsupported Credit Bureau",
                          ["badge-warning", "Deviation"],
                          "Credit report required from CIBIL (650+), Equifax (650+), or CRIF (600+)",
                          "Bureau Section"]]
    end

    # Checks if there are existing loans
    existing_loans = Map.get(credit_info, :sole_proprietorship_existing_loans, []) || []
    credit_checks = if length(existing_loans) > 0 or (credit_score != nil and credit_score < 299) do
      # Checks if the overdue amount is not more than 5000
      och = Enum.filter(existing_loans, fn sp_existing_loan ->
        overdue = Map.get(sp_existing_loan || %{}, :overdue, %{amount: 0}) || %{amount: 0}
        last_report_date = Map.get(sp_existing_loan || %{}, :last_report_date, nil)
        return_amount.(overdue) > 5000 and date_diff_today.(last_report_date) < 365
      end)
      credit_checks = if length(och) > 0,
        do: credit_checks ++ [["Credit Overdue - #{person_type}", "Significant Overdue", ["badge-warning", "Deviation"], "Need Clearance Proof", "Bureau Section & Bureau Overdue Section"]],
        else: credit_checks ++ [["Credit Overdue - #{person_type}", "No Significant Overdue", ["badge-success", "Pass"], "None", "Bureau Section & Bureau Overdue Section"]]

      credit_checks
    else
      credit_checks = credit_checks ++ [["Credit Overdue - #{person_type}", "No Existing Loan Details Present", ["badge-success", "Pass"], "None", "Bureau Section & Bureau Overdue Section"]]
    end

    credit_checks
  else
    []
  end
end

# Create Sole Proprietorship AST for DEMOGRAPHICS
create_sole_prop_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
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

# Serialize the create sole prop AST
create_sole_prop_encoded = create_sole_prop_ast |> Macro.to_string() |> Base.encode64()

# Bank Info AST for BANKING-OVERALL
sole_prop_bank_info_ast = quote do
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

# Serialize the bank info AST
sole_prop_bank_info_encoded = sole_prop_bank_info_ast |> Macro.to_string() |> Base.encode64()

# Individual Micro Term Loan — deviation capture on disbursal_details (after bank encoder; before FA summary actions).
# Dropdown "Deviation Related to" uses mtl_deviation_bre_action_options_core (FA, CA, Demographics, Loan Requirement, Banking, Business & References).
mtl_deviation_layout_key = "micro_term_loan_deviation_disbursal"

mtl_deviation_field_names = [
  "Deviation Related to",
  "Deviation Description",
  "Level"
]

mtl_deviation_udf_defs = [
  %{
    "name" => "Deviation Related to",
    "type" => "options",
    "prompt" =>
      "Select the BRE/Action row (first column) from IMTL Financial / Credit Analysis, Demographics, Loan Requirement, Banking, or Business & References CAM tables. For Credit score lines that show a borrower name in CAM, pick the Applicant/Co-Applicant score option that matches the prefix and put the full CAM label in Deviation Description if needed.",
    "options" => mtl_deviation_bre_action_options_core
  },
  %{"name" => "Deviation Description", "type" => "text"},
  %{
    "name" => "Level",
    "type" => "options",
    "prompt" => "Select level",
    "options" => [
      "L1 – Branch / Sales Manager",
      "L2 – Region / Credit Manager",
      "L3 – Central / Credit Head"
    ]
  }
]

mtl_deviation_udf_map_static =
  Enum.map(mtl_deviation_udf_defs, fn %{"name" => name} = defn ->
    type =
      case Map.get(defn, "type") do
        "options" -> ["options", Map.get(defn, "options", [])]
        "boolean" -> "boolean"
        "date" -> "date"
        nil -> "text"
        other -> other
      end

    [name, name, type]
  end)

mtl_deviation_udl_static =
  DashWeb.DisbursalDetailsLive.Utils.default_layout()
  |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)
  |> Enum.map(fn
    ["udfd" = f, _l, ["map", _t]] ->
      [f, "Deviation (Micro Term Loan)", ["map", mtl_deviation_udf_map_static]]
    other ->
      other
  end)
  |> then(fn layout ->
    if Enum.any?(layout, fn [f | _] -> f == "udfd" end) do
      layout
    else
      [["udfd", "Deviation (Micro Term Loan)", ["map", mtl_deviation_udf_map_static]] | layout]
    end
  end)
  |> DashWeb.Utils.Layout.attachments_at_bottom()

mtl_deviation_raising_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

    disbursal_details =
      Map.get(application, :disbursal_details) ||
        Map.get(application, "disbursal_details")

    deviation_disbursal_udv = fn changeset ->
      udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

      Enum.reduce(
        unquote(Macro.escape(mtl_deviation_field_names)),
        changeset,
        fn field_name, acc ->
          case Map.fetch(udfd, field_name) do
            {:ok, value} when value in [nil, "", []] ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

            :error ->
              Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required")

            _ ->
              acc
          end
        end
      )
    end

    records =
      case disbursal_details do
        nil -> []
        list when is_list(list) -> list
        record when is_map(record) -> [record]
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

    udfd_val = fn rec, key ->
      udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
      format_text.(Map.get(udfd, key))
    end

    mtl_udf_defs = unquote(Macro.escape(mtl_deviation_udf_defs))
    mtl_deviation_layout = unquote(Macro.escape(mtl_deviation_udl_static))

    table_form =
      [
        "table_form",
        %{
          title: "Individual Micro Term Loan — Deviations",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{label: "Deviation (Related to)", render: fn rec -> udfd_val.(rec, "Deviation Related to") end},
            %{label: "Deviation (Description)", render: fn rec -> udfd_val.(rec, "Deviation Description") end},
            %{label: "Level", render: fn rec -> udfd_val.(rec, "Level") end},
            AttachmentHelpers.column("disbursal_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DisbursalDetailsLive.FormComponent,
              inner_id: "disbursal-details-mtl-deviation-bre-" <> to_string(application.id || :new),
              layout_key: unquote(Macro.escape(mtl_deviation_layout_key)),
              layout: mtl_deviation_layout,
              module_assigns: %{
                application_id: application.id,
                udv: deviation_disbursal_udv,
                udf: mtl_udf_defs,
                layout: mtl_deviation_layout
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id,
                  udv: deviation_disbursal_udv,
                  udf: mtl_udf_defs,
                  layout: mtl_deviation_layout
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  disbursal_details: rec,
                  udv: deviation_disbursal_udv,
                  udf: mtl_udf_defs,
                  layout: mtl_deviation_layout
                }
              }
            end
          }
        }
      ]

    content_items =
      [
        [
          "text",
          "Record Deviation",
          [class: "text-xs text-gray-500 pb-2"]
        ],
        table_form
      ]

    [
      [
        "disbursal-details-mtl-deviation",
        ["text", "Individual Micro Term Loan — Deviations"],
        [
          "multi",
          content_items
        ]
      ]
    ]
  end
end

mtl_deviation_raising_encoded =
  mtl_deviation_raising_ast |> Macro.to_string() |> Base.encode64()

mtl_deviation_bre_capture_rows = [
  [
    "Record deviations (Micro Term Loan)",
    "Open Record Deviation",
    ["badge-info", "Action"],
    ["form", "Upload", mtl_deviation_raising_encoded],
    "Deviation (disbursal_details)"
  ]
]

# IMTL — Financial Analysis BRE summary + section table list (requires banking / deviation encoders above).
imtl_fa_upload_banking = ["form", "Upload", sole_prop_bank_info_encoded]
imtl_fa_raise_deviation = ["form", "Upload", mtl_deviation_raising_encoded]

imtl_financial_analysis_bre_summary_rows = [
  [
    "FA — FOIR — Total income considered (monthly)",
    to_string(round_value.(selected_income_for_foir_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_foir
  ],
  [
    "FA — FOIR — Fixed EMI obligations (monthly)",
    to_string(round_value.(total_existing_loan_emi_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_foir
  ],
  [
    "FA — FOIR — EMI for proposed loan (monthly)",
    to_string(round_value.(monthly_emi_rupees, 2)),
    fa_badge_info,
    (if monthly_emi_rupees <= 0 and applied_loan_amount_rupees > 0, do: imtl_fa_upload_banking, else: imtl_fa_none),
    imtl_fa_policy_foir
  ],
  [
    "FA — FOIR — FOIR %",
    imtl_foir_result_notice,
    imtl_foir_status,
    (cond do
       imtl_foir_status == fa_badge_deviation -> imtl_fa_raise_deviation
       imtl_foir_status == fa_badge_action_required -> imtl_fa_upload_banking
       true -> imtl_fa_none
     end),
    imtl_fa_policy_foir
  ],
  [
    "FA — Leverage — Unsecured POS",
    to_string(round_value.(unsecured_pos_paise / 100, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_lev
  ],
  [
    "FA — Leverage — Applied loan amount",
    to_string(round_value.(applied_loan_amount_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_lev
  ],
  [
    "FA — Leverage — Total unsecured exposure",
    to_string(round_value.(total_unsecured_exposure_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_lev
  ],
  [
    "FA — Leverage — Gross assessed annual turnover",
    to_string(round_value.(gross_assessed_annual_turnover_rupees, 2)),
    fa_badge_info,
    (if not imtl_turnover_valid, do: imtl_fa_upload_banking, else: imtl_fa_none),
    imtl_fa_policy_lev
  ],
  [
    "FA — Leverage — Unsecured leverage %",
    (if imtl_turnover_valid do
       Float.to_string(round_value.(unsecured_leverage_percentage, 2)) <> "%"
     else
       "Not computable (turnover missing or zero)"
     end),
    imtl_leverage_status,
    (cond do
       imtl_leverage_status == fa_badge_deviation -> imtl_fa_raise_deviation
       imtl_leverage_status == fa_badge_not_assessed -> imtl_fa_upload_banking
       true -> imtl_fa_none
     end),
    imtl_fa_policy_lev
  ],
  [
    "FA — Cash flow — Total income (FOIR basis)",
    to_string(round_value.(selected_income_for_foir_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_cf
  ],
  [
    "FA — Cash flow — Fixed EMI obligations",
    to_string(round_value.(total_existing_loan_emi_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_cf
  ],
  [
    "FA — Cash flow — EMI for proposed loan",
    to_string(round_value.(monthly_emi_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_cf
  ],
  [
    "FA — Cash flow — Personal expenses",
    to_string(round_value.(total_personal_expenses_rupees, 2)),
    fa_badge_info,
    imtl_fa_none,
    imtl_fa_policy_cf
  ],
  [
    "FA — Cash flow — Net cash flow",
    to_string(round_value.(cash_flow, 2)),
    imtl_cash_flow_status,
    (cond do
       imtl_cash_flow_status == fa_badge_deviation -> imtl_fa_raise_deviation
       imtl_cash_flow_status == fa_badge_action_required -> imtl_fa_upload_banking
       true -> imtl_fa_none
     end),
    imtl_fa_policy_cf
  ]
]

imtl_financial_analysis_bre_summary_table =
  table(
    "IMTL — Financial Analysis Summary (Credit Approval)",
    :table,
    [
      imtl_summary_title_with_deviation
      | mtl_deviation_merge_rows.(imtl_financial_analysis_bre_summary_rows, info.application)
    ]
  )

financial_analysis_deviation_table =
  table(
    "BRE — Deviation capture (Micro Term Loan)",
    :table,
    [
      imtl_summary_title_with_deviation
      | mtl_deviation_merge_rows.(mtl_deviation_bre_capture_rows, info.application)
    ]
  )

financial_analysis_tables =
  [
    imtl_financial_analysis_bre_summary_table,
    foir_calculation_table,
    foir_table,
    unsecured_leverage_table,
    cash_flows_table,
    financial_analysis_deviation_table
  ]
  |> Enum.filter(&(!is_nil(&1)))

financial_analysis_tables

# Credit Info AST for form actions
sole_prop_credit_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils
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

# Serialize the credit info AST
sole_prop_credit_info_encoded = sole_prop_credit_info_ast |> Macro.to_string() |> Base.encode64()

# Full application export (same as B SBL bre.exs — DEMOGRAPHICS "Export Full Application" / Full Application Download)
full_application_export_ast = quote do
  fn application, user ->
    user_role = Dash.Roles.get_user_role!(user.id, application.product_id)
    role_info = Map.get(user_role || %{}, :role, %{})
    current_stage = Dash.Applications.get_current_stage(application)
    role_permissions = role_info |> Map.get(:permissions, %{})
    stage_permissions = role_permissions |> Map.get(current_stage, %{})
    act_permissions = stage_permissions |> Map.get("actions", [])
    has_full_export_permission = "Full Application Export" in act_permissions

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
    if has_full_export_permission do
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
    else
      [
        [
          "export_application",
          ["text", "Export Full Application"],
          ["text", "No permission to export full application" ]
        ]
      ]
    end
  end
end

full_application_export_encoded = full_application_export_ast |> Macro.to_string() |> Base.encode64()

# IMTL — Credit Analysis Summary (Stage 3 Credit Approval): bureau availability, score, overdue, obligations, unsecured exposure
imtl_ca_min_credit_score = 650
imtl_ca_max_overdue_amount_for_pass = 0
imtl_ca_allow_score_deviation = true
imtl_ca_allow_overdue_deviation = true
imtl_ca_coapplicant_bureau_required_if_present = true

imtl_ca_policy_bureau =
  "sole_proprietorships[].applicant_type, name; sole_proprietorship_credit_info[].credit_bureau, credit_score, credit_score_date. Co-applicant bureau required when co-applicant present (default)."

imtl_ca_policy_score =
  "sole_proprietorship_credit_info[].credit_bureau, credit_score, credit_score_date; applicant_type. min_credit_score=650; allow_score_deviation=true."

imtl_ca_policy_overdue =
  "existing_loans[].overdue, loan_status, loan_type, lender_name. max_overdue_amount_for_pass=0 (rupees); allow_overdue_deviation=true."

imtl_ca_policy_obligations =
  "existing_loans: loan_status, outstanding_amount, monthly_obligations, loan_type. Data completeness for active loans (not a deviation rule)."

imtl_ca_policy_unsecured =
  "existing_loans[].loan_type, loan_status, outstanding_amount (FOIR unsecured type list). Supporting metric for unsecured POS / count."

imtl_ca_upload_credit = ["form", "Upload", sole_prop_credit_info_encoded]
imtl_ca_raise_action = imtl_fa_raise_deviation

imtl_ca_credit_infos = fn sp ->
  case Map.get(sp, :sole_proprietorship_credit_info) || Map.get(sp, "sole_proprietorship_credit_info") do
    list when is_list(list) -> list
    %{} = info -> [info]
    _ -> []
  end
end

imtl_ca_first_ci = fn sp -> List.first(imtl_ca_credit_infos.(sp)) || %{} end

imtl_ca_bureau_trimmed = fn ci ->
  (Map.get(ci, :credit_bureau) || Map.get(ci, "credit_bureau") || "") |> to_string() |> String.trim()
end

imtl_ca_bureau_available_for_sp? = fn sp ->
  imtl_ca_bureau_trimmed.(imtl_ca_first_ci.(sp)) != ""
end

imtl_ca_parse_score = fn ci ->
  raw = Map.get(ci, :credit_score) || Map.get(ci, "credit_score")

  case raw do
    nil -> nil
    val when is_integer(val) -> val
    val when is_float(val) -> trunc(val)
    val when is_binary(val) ->
      case Integer.parse(String.trim(val)) do
        {int_val, _} -> int_val
        :error -> nil
      end
    _ -> nil
  end
end

imtl_ca_sp_name = fn sp ->
  Map.get(sp, :name) || Map.get(sp, "name") || "—"
end

imtl_ca_applicant_sp =
  Enum.find(sole_proprietorships || [], fn sp ->
    (Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")) == "Applicant"
  end)

imtl_ca_co_applicant_sps =
  Enum.filter(sole_proprietorships || [], fn sp ->
    (Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")) == "Co-Applicant"
  end)

imtl_ca_applicant_bureau_ok? =
  not is_nil(imtl_ca_applicant_sp) and imtl_ca_bureau_available_for_sp?.(imtl_ca_applicant_sp)

{imtl_ca_bureau_app_result, imtl_ca_bureau_app_status, imtl_ca_bureau_app_action} =
  if is_nil(imtl_ca_applicant_sp) do
    {"No applicant sole proprietorship on file", fa_badge_action_required, imtl_ca_upload_credit}
  else
    nm = imtl_ca_sp_name.(imtl_ca_applicant_sp)
    ok = imtl_ca_bureau_available_for_sp?.(imtl_ca_applicant_sp)
    res = "Applicant: #{nm}; bureau available: #{if ok, do: "Yes", else: "No"}"

    if ok,
      do: {res, fa_badge_pass, imtl_fa_none},
      else: {res, fa_badge_action_required, imtl_ca_upload_credit}
  end

{imtl_ca_bureau_co_result, imtl_ca_bureau_co_status, imtl_ca_bureau_co_action} =
  cond do
    length(imtl_ca_co_applicant_sps) == 0 ->
      {"No co-applicant on file; co-applicant bureau rule not triggered", fa_badge_pass, imtl_fa_none}

    not imtl_ca_coapplicant_bureau_required_if_present ->
      names = imtl_ca_co_applicant_sps |> Enum.map(imtl_ca_sp_name) |> Enum.join(", ")
      {"Co-applicant(s): #{names}; co-applicant bureau check disabled by policy", fa_badge_pass, imtl_fa_none}

    true ->
      bad = Enum.filter(imtl_ca_co_applicant_sps, fn sp -> not imtl_ca_bureau_available_for_sp?.(sp) end)
      names = imtl_ca_co_applicant_sps |> Enum.map(imtl_ca_sp_name) |> Enum.join(", ")

      if bad == [] do
        {"Co-applicant(s): #{names}; bureau available: Yes (all)", fa_badge_pass, imtl_fa_none}
      else
        missing_names = bad |> Enum.map(imtl_ca_sp_name) |> Enum.join(", ")
        {"Co-applicant(s): #{names}; bureau missing for: #{missing_names}", fa_badge_action_required, imtl_ca_upload_credit}
      end
  end

imtl_ca_bureau_rows = [
  [
    "CA — Bureau availability — Applicant",
    imtl_ca_bureau_app_result,
    imtl_ca_bureau_app_status,
    imtl_ca_bureau_app_action,
    imtl_ca_policy_bureau
  ],
  [
    "CA — Bureau availability — Co-applicant",
    imtl_ca_bureau_co_result,
    imtl_ca_bureau_co_status,
    imtl_ca_bureau_co_action,
    imtl_ca_policy_bureau
  ]
]

imtl_ca_score_subjects =
  ([] ++
     (if imtl_ca_applicant_sp, do: [{imtl_ca_applicant_sp, "Applicant"}], else: [])) ++
    Enum.map(imtl_ca_co_applicant_sps, &{&1, "Co-Applicant"})

imtl_ca_score_rows =
  Enum.map(imtl_ca_score_subjects, fn {sp, label} ->
    ci = imtl_ca_first_ci.(sp)
    bureau = imtl_ca_bureau_trimmed.(ci)
    score = imtl_ca_parse_score.(ci)
    nm = imtl_ca_sp_name.(sp)
    thr = imtl_ca_min_credit_score

    {res, st, act} =
      cond do
        bureau == "" and is_nil(score) ->
          {"Bureau: —; credit score: not captured (bureau missing)", fa_badge_action_required, imtl_ca_upload_credit}

        is_nil(score) ->
          br = if bureau == "", do: "—", else: bureau
          {"Bureau: #{br}; credit score: missing; threshold: #{thr}", fa_badge_action_required, imtl_ca_upload_credit}

        is_number(score) and score >= thr ->
          br2 = if bureau == "", do: "—", else: bureau
          {"Bureau: #{br2}; #{label} score #{score}; threshold #{thr}", fa_badge_pass, imtl_fa_none}

        is_number(score) and score < thr and imtl_ca_allow_score_deviation ->
          br3 = if bureau == "", do: "—", else: bureau
          {"Bureau: #{br3}; #{label} score #{score}; threshold #{thr} (below minimum)", fa_badge_deviation, imtl_ca_raise_action}

        is_number(score) and score < thr ->
          br4 = if bureau == "", do: "—", else: bureau
          {"Bureau: #{br4}; #{label} score #{score}; threshold #{thr} (below minimum; deviation disabled)", fa_badge_action_required,
           imtl_ca_upload_credit}

        true ->
          br5 = if bureau == "", do: "—", else: bureau
          {"Bureau: #{br5}; score not assessable", fa_badge_not_assessed, imtl_ca_upload_credit}
      end

    [
      "CA — Credit score — #{label} (#{nm})",
      res,
      st,
      act,
      imtl_ca_policy_score
    ]
  end)

imtl_ca_score_rows =
  if imtl_ca_score_rows == [] do
    [
      [
        "CA — Credit score — Applicant",
        "No applicant or co-applicant sole proprietorships on file",
        fa_badge_action_required,
        imtl_ca_upload_credit,
        imtl_ca_policy_score
      ]
    ]
  else
    imtl_ca_score_rows
  end

imtl_ca_existing_loans_from_ci = fn ci ->
  case Map.get(ci, :sole_proprietorship_existing_loans) || Map.get(ci, "sole_proprietorship_existing_loans") do
    list when is_list(list) -> list
    %{} = r -> [r]
    _ -> []
  end
end

imtl_ca_flat_loans =
  Enum.flat_map(sole_proprietorships || [], fn sp ->
    imtl_ca_credit_infos.(sp)
    |> Enum.flat_map(fn ci ->
      imtl_ca_existing_loans_from_ci.(ci)
      |> Enum.map(fn loan -> %{loan: loan, sp: sp, ci: ci} end)
    end)
  end)

imtl_ca_loan_active? = fn loan ->
  s =
    (Map.get(loan, :loan_status) || Map.get(loan, "loan_status") || "")
    |> to_string()
    |> String.downcase()
    |> String.trim()

  s == "" or
    s not in [
      "closed",
      "settled",
      "written off",
      "write-off",
      "written-off",
      "foreclosed",
      "closed (settled)",
      "declined",
      "rejected"
    ]
end

imtl_ca_active_loan_entries = Enum.filter(imtl_ca_flat_loans, fn %{loan: l} -> imtl_ca_loan_active?.(l) end)

imtl_ca_money_field_usable? = fn value ->
  cond do
    value == nil -> false
    match?(%Money{}, value) -> is_number(value.amount)
    is_map(value) ->
      a = Map.get(value, :amount) || Map.get(value, "amount")
      is_integer(a) or is_float(a)

    is_integer(value) or is_float(value) -> true
    is_binary(value) and String.trim(value) != "" -> true
    true -> false
  end
end

imtl_ca_overdue_raw_present? = fn loan ->
  Map.has_key?(loan, :overdue) or Map.has_key?(loan, "overdue")
end

imtl_ca_overdue_paise_or_missing = fn loan ->
  if imtl_ca_overdue_raw_present?.(loan) do
    od = Map.get(loan, :overdue) || Map.get(loan, "overdue")
    parse_money_paise.(od)
  else
    :missing
  end
end

imtl_ca_overdue_parts =
  Enum.map(imtl_ca_active_loan_entries, fn %{loan: l} -> imtl_ca_overdue_paise_or_missing.(l) end)

imtl_ca_overdue_any_missing? = Enum.any?(imtl_ca_overdue_parts, &(&1 == :missing))
imtl_ca_total_overdue_paise = imtl_ca_overdue_parts |> Enum.reject(&(&1 == :missing)) |> Enum.sum()

imtl_ca_overdue_lender_hits =
  imtl_ca_active_loan_entries
  |> Enum.filter(fn %{loan: l} ->
    case imtl_ca_overdue_paise_or_missing.(l) do
      :missing -> false
      paise when is_integer(paise) -> paise > 0
      _ -> false
    end
  end)
  |> Enum.map(fn %{loan: l} ->
    Map.get(l, :lender_name) || Map.get(l, "lender_name") || Map.get(l, :loan_type) || Map.get(l, "loan_type") || "—"
  end)
  |> Enum.uniq()

{imtl_ca_overdue_result, imtl_ca_overdue_status, imtl_ca_overdue_action} =
  cond do
    length(imtl_ca_active_loan_entries) == 0 ->
      {"No active loans — overdue amount treated as 0; significant overdue: No", fa_badge_pass, imtl_fa_none}

    not imtl_ca_applicant_bureau_ok? or imtl_ca_overdue_any_missing? ->
      {"Overdue / loan data incomplete (applicant bureau or per-loan overdue missing)", fa_badge_action_required,
       imtl_ca_upload_credit}

    imtl_ca_total_overdue_paise > trunc(imtl_ca_max_overdue_amount_for_pass * 100) and imtl_ca_allow_overdue_deviation ->
      lenders = Enum.join(imtl_ca_overdue_lender_hits, ", ")
      amt = round_value.(imtl_ca_total_overdue_paise / 100, 2)

      {"Significant overdue: Yes; total overdue ₹#{amt}; loans: #{lenders}", fa_badge_deviation, imtl_ca_raise_action}

    imtl_ca_total_overdue_paise > trunc(imtl_ca_max_overdue_amount_for_pass * 100) ->
      lenders = Enum.join(imtl_ca_overdue_lender_hits, ", ")
      amt = round_value.(imtl_ca_total_overdue_paise / 100, 2)

      {"Significant overdue: Yes; total overdue ₹#{amt}; loans: #{lenders}", fa_badge_action_required, imtl_ca_upload_credit}

    true ->
      amt0 = round_value.(imtl_ca_total_overdue_paise / 100, 2)
      {"Significant overdue: No; total overdue ₹#{amt0}", fa_badge_pass, imtl_fa_none}
  end

imtl_ca_obligation_incomplete_count =
  Enum.count(imtl_ca_active_loan_entries, fn %{loan: l} ->
    ou = Map.get(l, :outstanding_amount) || Map.get(l, "outstanding_amount")
    mo = Map.get(l, :monthly_obligations) || Map.get(l, "monthly_obligations")
    not (imtl_ca_money_field_usable?.(ou) and imtl_ca_money_field_usable?.(mo))
  end)

{imtl_ca_obligations_result, imtl_ca_obligations_status, imtl_ca_obligations_action} =
  cond do
    length(imtl_ca_active_loan_entries) == 0 ->
      {"Active loans: 0; obligation picture: N/A", fa_badge_pass, imtl_fa_none}

    imtl_ca_obligation_incomplete_count > 0 ->
      n = length(imtl_ca_active_loan_entries)

      {"Active loans: #{n}; outstanding/EMI incomplete on #{imtl_ca_obligation_incomplete_count} loan(s)", fa_badge_action_required,
       imtl_ca_upload_credit}

    true ->
      n = length(imtl_ca_active_loan_entries)
      {"Active loans: #{n}; outstanding and monthly obligations captured for all active loans", fa_badge_pass, imtl_fa_none}
  end

imtl_ca_unsecured_active_entries =
  Enum.filter(imtl_ca_active_loan_entries, fn %{loan: l} ->
    lt =
      (Map.get(l, :loan_type) || Map.get(l, "loan_type") || "")
      |> to_string()
      |> String.downcase()
      |> String.trim()

    lt in unsecured_loan_types
  end)

imtl_ca_unsecured_outstanding_missing? =
  Enum.any?(imtl_ca_unsecured_active_entries, fn %{loan: l} ->
    ou = Map.get(l, :outstanding_amount) || Map.get(l, "outstanding_amount")
    not imtl_ca_money_field_usable?.(ou)
  end)

{imtl_ca_unsecured_result, imtl_ca_unsecured_status, imtl_ca_unsecured_action} =
  cond do
    imtl_ca_unsecured_outstanding_missing? ->
      {"Existing unsecured POS / count cannot be completed (missing outstanding on active unsecured loan(s))", fa_badge_action_required,
       imtl_ca_upload_credit}

    length(imtl_ca_unsecured_active_entries) == 0 and unsecured_pos_paise == 0 ->
      {"Existing unsecured POS ₹0; active unsecured loans: 0", fa_badge_pass, imtl_fa_none}

    true ->
      pos_r = round_value.(unsecured_pos_paise / 100, 2)
      c = length(imtl_ca_unsecured_active_entries)
      {"Existing unsecured POS ₹#{pos_r}; active unsecured loans: #{c}", fa_badge_info, imtl_fa_none}
  end

imtl_ca_overdue_row = [
  "CA — Credit overdue — Aggregate (active loans)",
  imtl_ca_overdue_result,
  imtl_ca_overdue_status,
  imtl_ca_overdue_action,
  imtl_ca_policy_overdue
]

imtl_ca_obligations_row = [
  "CA — Existing obligations captured — Active loans",
  imtl_ca_obligations_result,
  imtl_ca_obligations_status,
  imtl_ca_obligations_action,
  imtl_ca_policy_obligations
]

imtl_ca_unsecured_row = [
  "CA — Unsecured exposure — From active unsecured loans",
  imtl_ca_unsecured_result,
  imtl_ca_unsecured_status,
  imtl_ca_unsecured_action,
  imtl_ca_policy_unsecured
]

imtl_credit_analysis_bre_summary_rows =
  imtl_ca_bureau_rows ++
    imtl_ca_score_rows ++ [imtl_ca_overdue_row, imtl_ca_obligations_row, imtl_ca_unsecured_row]

imtl_credit_analysis_bre_summary_table =
  table(
    "IMTL — Credit Analysis Summary (Credit Approval)",
    :table,
    [
      imtl_summary_title_with_deviation
      | mtl_deviation_merge_rows.(imtl_credit_analysis_bre_summary_rows, info.application)
    ]
  )

# Checks if the credit scores are present and within the range specific for the current program
# Collect credit bureau tables for grouping into Credit Analysis section
{info, credit_bureau_tables} = Enum.reduce(sole_proprietorships || [], {info, []}, fn sole_proprietorship, {i, acc_tables} ->
  credit_checks = []

  # Get applicant type
  applicant_type = Map.get(sole_proprietorship || %{}, :applicant_type, "")
  person_label = case applicant_type do
    "Applicant" -> "Applicant"
    "Co-Applicant" -> "Co-Applicant"
    _ -> "Unknown"
  end

  # Get credit info
  credit_info_list = Map.get(sole_proprietorship || %{}, :sole_proprietorship_credit_info, []) || []
  credit_info = List.first(credit_info_list) || %{}

  # Perform credit bureau checks
  credit_checks = check_credit_bureau.(credit_info, person_label, is_ubl1, is_ubl2)

  "LOOP -1"
  # Checks if any of the credit checks failed and show it in checks section
  sp_name = Map.get(sole_proprietorship || %{}, :name) || "Unknown"
  i = if Enum.any?(credit_checks || [], fn [_,_,x,_,_] -> x == ["badge-warning", "Deviation"] end) or length(credit_checks || []) == 0,
    do: check(i, "CREDIT BUREAU - " <> sp_name, :failed),
    else: check(i, "CREDIT BUREAU - " <> sp_name, :passed)

  "LOOP -2"
  credit_checks

  # Add action button row for credit info management
  # Format: [BRE/Action, Result, Status, Actions/Next Steps, Policy Reference]
  credit_checks_with_action = if credit_checks != nil and length(credit_checks) > 0 do
    credit_checks ++
      [
        ["Manage Credit Info", "Add/Edit Credit Information", ["badge-info", "Action"], ["form", "Upload", sole_prop_credit_info_encoded], "Credit Information Section"]
      ] ++ mtl_deviation_bre_capture_rows
  else
    [
      ["No credit information available", "—", ["badge-warning", "Deviation"], "Credit information not found", "Bureau Section"],
      ["Manage Credit Info", "Add/Edit Credit Information", ["badge-info", "Action"], ["form", "Upload", sole_prop_credit_info_encoded], "Credit Information Section"]
    ] ++ mtl_deviation_bre_capture_rows
  end

  # Create table for grouping into Credit Analysis section
  # Note: Download buttons are not supported on tables within sections
  # Only individual summaries (like DEMOGRAPHICS, BANKING-OVERALL, BUSINESS AND REFERENCES) support download buttons
  credit_table =
    table("CREDIT BUREAU - " <> sp_name, :table, [
      imtl_summary_title_with_deviation
      | mtl_deviation_merge_rows.(credit_checks_with_action, i.application)
    ])

  {i, acc_tables ++ [credit_table]}
end)

# Debug inspection
credit_bureau_tables
length(credit_bureau_tables)

# Note: Credit Analysis section will be created AFTER individual summaries
# to prevent individual summaries from being nested inside it

"LOOP -END"

sp_banking

unsecured_leverage = if net_income != 0 and net_income * 12 != 0 do
  (total_outstanding / (net_income * 12)) * 100
else
  0
end

# sp_income = if unsecured_leverage <= 25,
#   do: sp_income ++ [["Max Unsecured Leverage", "Maximum 25% of Assessed Gross Turnover (TO) allowed as unsecured leverage", ["badge-success", "Pass"], "None", "Unsecured Leverage"]],
#   else:  sp_income ++ [["Max Unsecured Leverage", "Maximum 25% of Assessed Gross Turnover (TO) allowed as unsecured leverage", ["badge-warning", "Deviation"], "Unsecured leverage to be max 25% of Gross Assessed Annual Turnover", "Unsecured Leverage"]]

# sp_income = if net_monthly_business_income >= 10_000,
#   do: sp_income ++ [["Net Monthly Income Validation", "Minimum monthly business income: ₹10,000.", ["badge-success", "Pass"], "None", "Income Restrictions Section"]],
#   else: sp_income ++ [["Net Monthly Income Validation", "Minimum monthly business income: ₹10,000.", ["badge-warning", "Deviation"], "Minimum Business Income to be ₹10,000/- per month from the primary business.", "Income Restrictions Section"]]

# Cash Flow Assessment - Commented out
# sp_income = if (net_cash_flow / 12) - monthly_emi >= 0,
#   do: sp_income ++ [["Cash Flow Assessment", "Cash flow analysis based on gross turnover, business expenses, and fixed/household obligations noted during PD.", ["badge-success", "Pass"], "None", "Income Assessment Section"]],
#   else: sp_income ++ [["Cash Flow Assessment", "Cash flow analysis based on gross turnover, business expenses, and fixed/household obligations noted during PD.", ["badge-warning", "Deviation"], "Deviation allowed up to 10% on standard industry margin with proper justification.", "Income Assessment Section"]]

# Keep heading only
# sp_income = sp_income ++ [["Cash Flow Assessment", "", "", "", "Income Assessment Section"]]

# sp_income = if (net_monthly_business_income - obligations - house_expenses - monthly_emi) > 0,
#   do: sp_income ++ [["Net Monthly Income", "Validate applicant's net monthly income post deductions.", ["badge-success", "Pass"], "None", "Free Cash Flow Section"]],
#   else: sp_income ++ [["Net Monthly Income", "Validate applicant's net monthly income post deductions.", ["badge-error", "Fail"], "No Deviation Allowed", "Free Cash Flow Section"]]

# # Net Cash Flow Check - Added to Income Assessment
# sp_income = Enum.reduce(sp_applicant_list || [], sp_income, fn sp, acc ->
#   # Get financial info with nil handling
#   financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})

#   # Get business income from P&L
#   pnl_info = List.first(financial_info.sole_proprietorship_itr_and_financials || [])
#              |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#              |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
#              |> then(fn x -> if(x == nil, do: %{}, else: x) end)

#   business_income = return_amount.(Map.get(pnl_info, :ebidta, %{amount: 0})) / 12

#   # Get salary income
#   salary_list = Map.get(financial_info || %{}, :sole_proprietorship_salary, [])
#   salary_details = if is_list(salary_list), do: List.first(salary_list), else: %{}
#   net_salary = case Map.get(salary_details || %{}, :net_salary) do
#     nil -> %{amount: 0}
#     val when is_map(val) -> val
#     _ -> %{amount: 0}
#   end
#   salary_income = return_amount.(net_salary)

#   # Get other income
#   other_income_list = Map.get(financial_info || %{}, :sole_proprietorship_other_income_and_expenses, [])
#   other_income = Enum.reduce(other_income_list || [], 0, fn income, sum ->
#     sum + return_amount.(Map.get(income || %{}, :net_monthly_income, %{amount: 0}))
#   end)

#   # Get monthly household expenses
#   family_info = Map.get(sp || %{}, :sole_proprietorship_family_info, %{})
#   monthly_household_expenses = return_amount.(Map.get(family_info || %{}, :monthly_household_expenses, %{amount: 0}))

#   # Calculate total monthly income and free cash flow
#   total_monthly_income = business_income + salary_income + other_income
#   total_obligations = obligations + monthly_emi
#   free_cash_flow = total_monthly_income - total_obligations - monthly_household_expenses

#   cond do
#     # No income data
#     total_monthly_income == 0 ->
#       acc ++ [["Net Cash Flow",
#               "Missing Income Data - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Income data not available",
#               "Free Cash Flow Section"]]

#     # High household expenses but manageable
#     monthly_household_expenses > 0.4 * total_monthly_income and free_cash_flow > 0.8 * monthly_emi ->
#       acc ++ [["Net Cash Flow",
#               "High Household Expenses - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Verify if abnormal household expenses of #{if monthly_household_expenses == 0, do: 0, else: Float.round(monthly_household_expenses, 2)} are hampering free cash flow",
#               "Free Cash Flow Section"]]

#     # Sufficient free cash flow
#     free_cash_flow > monthly_emi ->
#       acc ++ [["Net Cash Flow",
#               "Sufficient Cash Flow - " <> (sp.name || "Unknown"),
#               ["badge-success", "Pass"],
#               "Free cash flow of #{if free_cash_flow in [nil, 0.0], do: 0, else: Float.round(free_cash_flow, 2)} exceeds proposed obligation of #{if monthly_emi == 0.0, do: 0, else: Float.round(monthly_emi, 2)}",
#               "Free Cash Flow Section"]]

#     # Insufficient free cash flow
#     true ->
#       acc ++ [["Net Cash Flow",
#               "Insufficient Cash Flow - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Free cash flow of #{if free_cash_flow in [nil, 0.0], do: 0, else: Float.round(free_cash_flow, 2)} less than proposed obligation of #{if monthly_emi == 0.0, do: 0, else: Float.round(monthly_emi, 2)}",
#               "Free Cash Flow Section"]]
#   end
# end)

# # Industry Margin Check - Added to Income Assessment
# sp_income = Enum.reduce(sp_applicant_list || [], sp_income, fn sp, acc ->
#   # Get financial info and business info with nil handling
#   financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
#   business_info = List.first(sp.sole_proprietorship_business_info || []) || %{}

#   # Get monthly revenue and net income from P&L with nil handling
#   pnl_info = List.first(financial_info.sole_proprietorship_itr_and_financials || [])
#              |> then(fn x -> if(x == nil, do: %{}, else: x) end)
#              |> Map.get(:sole_proprietorship_profit_and_loss_account, %{})
#              |> then(fn x -> if(x == nil, do: %{}, else: x) end)

#   total_revenue = Map.get(pnl_info, :total_revenue, %{amount: 0})
#   monthly_revenue = if total_revenue == nil, do: 0, else: return_amount.(total_revenue) / 12

#   ebidta = Map.get(pnl_info, :ebidta, %{amount: 0})
#   net_monthly_income = if ebidta == nil, do: 0, else: return_amount.(ebidta) / 12

#   # Get industry margin with nil handling
#   industry_margin = case Map.get(business_info || %{}, :industry_margin) do
#     nil -> 0
#     margin when is_number(margin) -> margin
#     _ -> 0
#   end

#   # Calculate actual margin with nil/zero handling
#   actual_margin = cond do
#     monthly_revenue == nil or monthly_revenue == 0 -> 0
#     net_monthly_income == nil -> 0
#     true -> (net_monthly_income / monthly_revenue) * 100
#   end

#   margin_difference = actual_margin - industry_margin

#   cond do
#     # No revenue or income data
#     monthly_revenue == 0 or net_monthly_income == 0 ->
#       acc ++ [["Industry Margin",
#               "Missing Financial Data - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Revenue or income data not available",
#               "Income Assessment Section"]]

#     # Revenue below threshold - no check needed
#     monthly_revenue <= 150_000 ->
#       acc ++ [["Industry Margin",
#               "Low Revenue Business - " <> (sp.name || "Unknown"),
#               ["badge-success", "Pass"],
#               "Monthly revenue below 1.5L threshold",
#               "Income Assessment Section"]]

#     # Margin within industry standard
#     margin_difference <= 0 ->
#       acc ++ [["Industry Margin",
#               "Standard Margins - " <> (sp.name || "Unknown"),
#               ["badge-success", "Pass"],
#               "Business margins within industry standards",
#               "Income Assessment Section"]]

#     # Margin slightly higher than industry
#     margin_difference > 0 and margin_difference <= 10 ->
#       acc ++ [["Industry Margin",
#               "Higher Margins - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Business margins are #{Float.round(margin_difference, 2)}% higher than defined industry margins; justification with risk mitigants is required",
#               "Income Assessment Section"]]

#     # Margin significantly higher than industry
#     true ->
#       acc ++ [["Industry Margin",
#               "Excessive Margins - " <> (sp.name || "Unknown"),
#               ["badge-warning", "Deviation"],
#               "Business margins exceed industry standards by #{Float.round(margin_difference || 0.0, 2)}%",
#               "Income Assessment Section"]]
#   end
# end)

# Checks if the bank statements are available for 6 months for the sole propreitorships
sp_banking = Enum.reduce(sp_applicant_list || [], sp_banking, fn sp, spb ->
  financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{}) || %{}
  bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, []) || []
  sp_name = Map.get(sp || %{}, :name) || "Unknown"

  ba = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
    Enum.any?(banking_analysis, fn analysis ->
      statement_from = Map.get(analysis || %{}, :statement_from, nil)
      statement_to = Map.get(analysis || %{}, :statement_to, nil)
      (date_diff.(statement_from, statement_to) > 180 and loan_amount > 100_000) or (date_diff.(statement_from, statement_to) > 90 and loan_amount <= 100_000)
    end)
  end)

  bb = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
    Enum.any?(banking_analysis, fn analysis ->
      last_transaction_date = Map.get(analysis || %{}, :last_transaction_date, nil)
      if last_transaction_date, do: date_diff_today.(last_transaction_date) <=31, else: false
    end)
  end)

  # Check EMI/Cheque bounces in last 6 months
  bc = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
    Enum.any?(banking_analysis, fn analysis ->
      hygiene_check = Map.get(analysis || %{}, :sole_proprietorship_hygiene_check, %{}) || %{}

      # Get bounce counts for last 6 months
      l6m_emi_bounces = Map.get(hygiene_check, :no_of_emi_bounces, 0) || 0
      l6m_cheque_returns = Map.get(hygiene_check, :no_of_iw_cheque_returns, 0) || 0

      # Check if either bounce type exceeds 2 in last 6 months
      l6m_emi_bounces > 2 or l6m_cheque_returns > 2
    end)
  end)

  bc

  spb = if length(ba) > 0,
    do: spb ++ [["Bank Account Verification", "Bank Statement Period Verified - " <> sp_name, ["badge-success", "Pass"], "None", "Banking Norms Section"]],
    else: spb ++ [["Bank Account Verification", "Insufficient Bank Statement - " <> sp_name, ["badge-warning", "Deviation"], "Need Bank Statement for 6 Months", "Banking Norms Section"]]

  spb = if length(bb) > 0,
    do: spb ++ [["Transaction Activity", "Active Transaction Activity Verified - " <> sp_name, ["badge-success", "Pass"], "None", "Banking Norms Section"]],
    else: spb ++ [["Transaction Activity", "No Recent Transaction Activity - " <> sp_name, ["badge-warning", "Deviation"], "Deviation at L2/L3 if Justified", "Banking Norms Section"]]

  spb = if length(bc) == 0,
    do: spb ++ [["EMI/Chq Bounce Check 1",
                 "No Bounces in Past 6 Months - " <> sp_name,
                 ["badge-success", "Pass"],
                 "None",
                 "Banking Norms Section"]],
    else: spb ++ [["EMI/Chq Bounce Check 1",
                   "High Bounce Rate in Past 6 Months - " <> sp_name,
                   ["badge-warning", "Deviation"],
                   "EMI/Chq bounce >2 in last 6 months",
                   "Banking Norms Section"]]

  # Check EMI/Cheque bounces in last 1 month
  bd = Enum.filter(bank_accounts, fn ba ->
    banking_analysis = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, []) || []
    Enum.any?(banking_analysis, fn analysis ->
      hygiene_check = Map.get(analysis || %{}, :sole_proprietorship_hygiene_check, %{}) || %{}

      # Get bounce counts for last 1 month
      l1m_emi_bounces = Map.get(hygiene_check, :l1m_emi_bounces, 0) || 0
      l1m_cheque_returns = Map.get(hygiene_check, :l1m_cheque_returns, 0) || 0

      # Check if there are any bounces in last month
      l1m_emi_bounces > 0 or l1m_cheque_returns > 0
    end)
  end)

  spb = if length(bd) == 0,
    do: spb ++ [["EMI/Chq Bounce Check 2",
                 "No Bounces in Past 1 Month - " <> sp_name,
                 ["badge-success", "Pass"],
                 "None",
                 "Banking Norms Section"]],
    else: spb ++ [["EMI/Chq Bounce Check 2",
                   "Bounces Present in Past 1 Month - " <> sp_name,
                   ["badge-warning", "Deviation"],
                   "EMI/Chq bounce in last 1 month",
                   "Banking Norms Section"]]
end)

#ABB & ABC checks

# ... existing code ...

# Bank Balance and Credits Validation
sp_banking = Enum.reduce(sp_applicant_list || [], sp_banking, fn sp, acc ->
  # Get financial and banking info
  financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
  banking_info = Map.get(financial_info || %{}, :sole_proprietorship_bank_accounts, [])

  # Get loan amount and EMI from application-level loan_requirement (not from individual SP)
  # loan_requirement is already defined globally at line ~189
  loan_amount = return_amount.(Map.get(loan_requirement || %{}, :applied_loan_amount, %{amount: 0}))
  applied_loan_interest = Map.get(loan_requirement || %{}, :applied_loan_interest, 0)
  applied_loan_tenure = Map.get(loan_requirement || %{}, :applied_loan_tenure, 0)

  # Calculate EMI using formula: [P x R x (1+R)^N] / [(1+R)^N-1]
  monthly_emi = if loan_amount > 0 and applied_loan_interest > 0 and applied_loan_tenure > 0 do
    monthly_rate = applied_loan_interest / 12 / 100
    numerator = loan_amount * monthly_rate * :math.pow(1 + monthly_rate, applied_loan_tenure)
    denominator = :math.pow(1 + monthly_rate, applied_loan_tenure) - 1
    numerator / denominator
  else
    0
  end

  # Calculate required threshold for ABC only (ABB is checked separately)
  min_abc = if loan_amount > 300_000, do: monthly_emi * 2, else: 0.0

  # Calculate ABC across all bank accounts by summing credits from breakdown records and averaging
  {total_credits_sum, breakdown_count} = Enum.reduce(banking_info || [], {0, 0}, fn bank_account, {credits_acc, count_acc} ->
    analysis_list = Map.get(bank_account || %{}, :sole_proprietorship_banking_analysis, [])

    # Get credits from all breakdown records within this banking analysis
    Enum.reduce(analysis_list || [], {credits_acc, count_acc}, fn analysis, {inner_credits, inner_count} ->
      # Get breakdown records for this analysis
      breakdown_records = case Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
                              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
                              Map.get(analysis, :sole_proprietorship_banking_analysis_breakdown) ||
                              Map.get(analysis, "sole_proprietorship_banking_analysis_breakdown") do
        nil -> []
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end

      # Sum all credits from breakdown records
      {breakdown_credits, breakdown_records_count} = Enum.reduce(breakdown_records, {0, 0}, fn record, {acc_credits, acc_count} ->
        credit = Map.get(record, :sole_proprietorship_banking_analysis_breakdown_credit) ||
                 Map.get(record, "sole_proprietorship_banking_analysis_breakdown_credit") || %{}

        # Try multiple field names for credits
        credits_value = Map.get(credit, :total_credits) ||
                        Map.get(credit, "total_credits") ||
                        Map.get(credit, :business_credits) ||
                        Map.get(credit, "business_credits") ||
                        %{amount: 0}

        # Use return_amount to properly convert from paisa to rupees
        credits_amount = return_amount.(credits_value)

        if credits_amount > 0 do
          {acc_credits + credits_amount, acc_count + 1}
        else
          {acc_credits, acc_count}
        end
      end)

      {inner_credits + breakdown_credits, inner_count + breakdown_records_count}
    end)
  end)

  # Calculate average ABC
  total_abc = if breakdown_count > 0, do: total_credits_sum / breakdown_count, else: 0.0

  cond do
    # No loan amount or EMI specified
    loan_amount == 0 or monthly_emi == 0 ->
      missing_details = cond do
        loan_amount == 0 and monthly_emi == 0 -> "Both loan amount and EMI calculation params (applied_loan_interest, applied_loan_tenure) missing"
        loan_amount == 0 -> "Loan amount (applied_loan_amount) not specified"
        true -> "EMI cannot be calculated - need applied_loan_interest and applied_loan_tenure"
      end
      acc ++ [["Average Banking Credits (ABC)",
              "Missing Loan Details - " <> (sp.name || "Unknown"),
              ["badge-warning", "Deviation"],
              missing_details,
              "Banking Analysis Section"]]

    # No banking data available
    length(banking_info || []) == 0 ->
      acc ++ [["Average Banking Credits (ABC)",
              "Missing Banking Data - " <> (sp.name || "Unknown"),
              ["badge-warning", "Deviation"],
              "Bank account details not available",
              "Banking Analysis Section"]]

    # Loan <= 3L, no minimum requirements
    loan_amount <= 300_000 ->
      acc ++ [["Average Banking Credits (ABC)",
              "No Minimum Requirements - " <> (sp.name || "Unknown"),
              ["badge-success", "Pass"],
              "Loan amount ≤ ₹3L, no minimum ABC requirements",
              "Banking Analysis Section"]]

    # ABC below threshold
    total_abc < min_abc ->
      acc ++ [["Average Banking Credits (ABC)",
              "Low Average Credits - " <> (sp.name || "Unknown"),
              ["badge-warning", "Deviation"],
              "ABC (#{Float.round(total_abc, 2)}) below required #{Float.round(min_abc, 2)} (2x EMI)",
              "Banking Analysis Section"]]

    # ABC requirement met
    true ->
      acc ++ [["Average Banking Credits (ABC)",
              "Banking Credits Sufficient - " <> (sp.name || "Unknown"),
              ["badge-success", "Pass"],
              "ABC (#{Float.round(total_abc, 2)}) meets minimum requirement",
              "Banking Analysis Section"]]
  end
end)

# Enhanced ABB and ABC Checks - Separate Detailed Assessments
sp_banking = Enum.reduce(sp_applicant_list || [], sp_banking, fn sp, acc ->
  # Get financial and banking info
  financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
  banking_info = Map.get(financial_info || %{}, :sole_proprietorship_bank_accounts, [])

  # Get loan amount and EMI from application-level loan_requirement (not from individual SP)
  # loan_requirement is already defined globally at line ~189
  loan_amount = return_amount.(Map.get(loan_requirement || %{}, :applied_loan_amount, %{amount: 0}))
  applied_loan_interest = Map.get(loan_requirement || %{}, :applied_loan_interest, 0)
  applied_loan_tenure = Map.get(loan_requirement || %{}, :applied_loan_tenure, 0)

  # Calculate EMI using formula: [P x R x (1+R)^N] / [(1+R)^N-1]
  monthly_emi = if loan_amount > 0 and applied_loan_interest > 0 and applied_loan_tenure > 0 do
    monthly_rate = applied_loan_interest / 12 / 100
    numerator = loan_amount * monthly_rate * :math.pow(1 + monthly_rate, applied_loan_tenure)
    denominator = :math.pow(1 + monthly_rate, applied_loan_tenure) - 1
    numerator / denominator
  else
    0
  end

  # Calculate required threshold for ABB based on UBL Policy
  min_abb = if loan_amount > 300_000, do: monthly_emi * 0.5, else: 0

  # Calculate ABB across all bank accounts
  total_abb = Enum.reduce(banking_info || [], 0, fn bank_account, abb_acc ->
    analysis_list = Map.get(bank_account || %{}, :sole_proprietorship_banking_analysis, [])

    # Get ABB from banking analysis - using correct field names
    account_abb = Enum.reduce(analysis_list || [], 0, fn analysis, sum ->
      sum + return_amount.(Map.get(analysis || %{}, :average_bank_balance, %{amount: 0}))
    end)

    abb_acc + account_abb
  end)

  # Format amounts for display
  formatted_abb = trunc(total_abb) |> Integer.to_string() |> String.replace(~r/(\d)(?=(\d{3})+(?!\d))/, "\\1,")
  formatted_min_abb = trunc(min_abb) |> Integer.to_string() |> String.replace(~r/(\d)(?=(\d{3})+(?!\d))/, "\\1,")

  # ABB Assessment
  abb_status = cond do
    # No loan amount or EMI specified
    loan_amount == 0 or monthly_emi == 0 ->
      ["badge-warning", "Deviation"]
    # No banking data available
    length(banking_info || []) == 0 ->
      ["badge-warning", "Deviation"]
    # Loan <= 3L, no minimum requirements
    loan_amount <= 300_000 ->
      ["badge-success", "Pass"]
    # ABB meets requirement
    total_abb >= min_abb ->
      ["badge-success", "Pass"]
    # ABB below threshold
    true ->
      ["badge-warning", "Deviation"]
  end

  abb_action = cond do
    loan_amount == 0 or monthly_emi == 0 ->
      if loan_amount == 0 and monthly_emi == 0 do
        "Both loan amount and EMI calculation params (applied_loan_interest, applied_loan_tenure) missing"
      else
        if loan_amount == 0 do
          "Loan amount (applied_loan_amount) not specified"
        else
          "EMI cannot be calculated - need applied_loan_interest and applied_loan_tenure"
        end
      end
    length(banking_info || []) == 0 ->
      "Bank account details not available"
    loan_amount <= 300_000 ->
      "Loan amount ≤ ₹3L, no minimum ABB requirements"
    total_abb >= min_abb ->
      "None"
    true ->
      "ABB (₹#{formatted_abb}) below required ₹#{formatted_min_abb} (0.5x EMI)"
  end

  # Add ABB check to banking summary
  acc = acc ++ [["Average Banking Balance (ABB)",
    "₹#{formatted_abb}",
    abb_status,
    abb_action,
    "Banking Analysis Section"]]

  acc
end)

"SP BANKING DONE"

# Business Premises Check
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
  business_info_list = Map.get(sp || %{}, :sole_proprietorship_business_info, []) || []
  business_info = List.first(business_info_list) || %{}
  business_info_udf = Map.get(business_info || %{}, :udfd, %{}) || Map.get(business_info || %{}, "udfd", %{}) || %{}

  # Get "Type of Structure" from UDF
  type_of_structure = Map.get(business_info_udf, "Type of Structure", "") || ""
  nature_of_business = Map.get(business_info || %{}, :nature_of_business, "") || Map.get(business_info || %{}, "nature_of_business", "") || ""
  sp_name = Map.get(sp || %{}, :name) || "Unknown"

  cond do
    # Missing basic information
    type_of_structure in [nil, ""] or nature_of_business in [nil, ""] ->
      missing_fields = []
      missing_fields = if type_of_structure in [nil, ""], do: missing_fields ++ ["Type of Structure"], else: missing_fields
      missing_fields = if nature_of_business in [nil, ""], do: missing_fields ++ ["nature_of_business"], else: missing_fields
      missing_text = Enum.join(missing_fields, ", ")

      acc ++ [["Business Premises",
              "Missing Business Premises Info - " <> sp_name,
              ["badge-warning", "Deviation"],
              "Missing required fields: #{missing_text}",
              "Business Premise Section"]]

    # Check for tin shed/temporary structures
    type_of_structure in ["Shop - tin shed walls & ceilings", "Shop - Wodden structure", "Shop - Kachha structure", "Temporary set up", "Road side vendor"] ->
      if loan_amount != nil and loan_amount > 1_000_000 do
        acc ++ [["Business Premises",
                "Loan Amount Exceeds Structure Limit - " <> sp_name,
                ["badge-warning", "Deviation"],
                "Loan amount restricted to Rs. 10 lacs for tin shed/temporary structures",
                "Business Premise Section"]]
      else
        acc ++ [["Business Premises",
                "Structure Within Loan Limits - " <> sp_name,
                ["badge-success", "Pass"],
                "Business premises structure verified",
                "Business Premise Section"]]
      end

    # All checks passed
    true ->
      acc ++ [["Business Premises",
              "Business Structure Verified - " <> sp_name,
              ["badge-success", "Pass"],
              "Business premises structure verified",
              "Business Premise Section"]]
  end
end)

"SP BUSINESS DONE - 1"

# Business Vintage Check
sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
  # Get business info
  business_info_list = Map.get(sp || %{}, :sole_proprietorship_business_info, []) || []
  business_info = List.first(business_info_list) || %{}
  sp_name = Map.get(sp || %{}, :name) || "Unknown"

  # Get years in business
  years_in_business = Map.get(business_info || %{}, :years_in_business, 0) || 0

  cond do
    # Business has sufficient vintage (2+ years)
    years_in_business >= 2 ->
      acc ++ [["Business Vintage",
              "Business Vintage Verified - " <> sp_name,
              ["badge-success", "Pass"],
              "Business operating for #{years_in_business} years",
              "Business Vintage Section"]]

    # Business vintage less than 2 years
    years_in_business > 0 and years_in_business < 2 ->
      acc ++ [["Business Vintage",
              "Insufficient Business Vintage - " <> sp_name,
              ["badge-warning", "Deviation"],
              "Business vintage is #{years_in_business} years. Minimum 2 years required.",
              "Business Vintage Section"]]

    # No business vintage information
    true ->
      acc ++ [["Business Vintage",
              "Missing Business Vintage - " <> sp_name,
              ["badge-warning", "Deviation"],
              "Years in business not specified",
              "Business Vintage Section"]]
  end
end)

"SP BUSINESS DONE - 2"

# Add after the Cash Salary check, before FOIR calculations:

# Agricultural Income Stream Check
# sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
#  # Get business info and KYC details
#  business_info = List.first(sp.sole_proprietorship_business_info || [])
#  kyc_info = sp.sole_proprietorship_kyc_info || []

  # Check business activity and sector
#  business_activity = Map.get(business_info || %{}, :business_activity, "")
#  business_sector = Map.get(business_info || %{}, :business_sector, "")

  # Check for agricultural land proof
#  has_agri_land = Enum.any?(kyc_info, fn ki ->
#    doc_type = Map.get(ki || %{}, :document_type, "")
#    doc_type in ["Land Record", "Khasra", "7/12 Extract"] &&
#    Map.get(ki || %{}, :verification_status, "") == "Yes"
#  end)

  # Check if business is in agri/food supply chain

  #is_agri_business = String.contains?(String.downcase(business_activity || ""), "agri") ||
  #                  String.contains?(String.downcase(business_activity || ""), "food") ||
  #                  String.contains?(String.downcase(business_sector || ""), "agri") ||
  #                  String.contains?(String.downcase(business_sector || ""), "food")

 # cond do
    # Business is in agri/food supply chain
  #  is_agri_business ->
   #   acc ++ [["Agri Income Stream",
   #           "Valid Agri Business - " <> sp.name,
   #           ["badge-success", "Pass"],
   #           "Business in agricultural/food supply chain",
   #           ""]]

    # Has agricultural land proof
    #has_agri_land ->
    #  acc ++ [["Agri Income Stream",
    #          "Agri Land Verified - " <> sp.name,
    #          ["badge-success", "Pass"],
    #          "Agricultural land ownership verified",
    #          ""]]

    # No agri connection
    # true ->
    #  acc ++ [["Agri Income Stream",
    #          "Missing Agri Connection - " <> sp.name,
    #          ["badge-warning", "Deviation"],
    #          "Need alternate income stream from agriculture or agricultural land proof",
    #          ""]]
  #end
#end)

"SP BUSINESS DONE - 3"

# Cash Salary Check
# sp_business = Enum.reduce(sp_applicant_list || [], sp_business, fn sp, acc ->
#   # Get salary income from financial info, handling nil cases
#   financial_info = Map.get(sp || %{}, :sole_proprietorship_financial_info, %{})
#  salary_list = Map.get(financial_info || %{}, :sole_proprietorship_salary, [])
#  salary_details = if is_list(salary_list), do: List.first(salary_list), else: %{}

  # Safely get net salary with nil handling
#  net_salary = case Map.get(salary_details || %{}, :net_salary) do
#    nil -> %{amount: 0}
#    val when is_map(val) -> val
#    _ -> %{amount: 0}
#  end
#  salary_income = return_amount.(net_salary)

  # Safely get banking info with nil handling
#  banking_info = case Map.get(financial_info || %{}, :sole_proprietorship_bank_accounts) do
#    nil -> []
#    val when is_list(val) -> val
#    _ -> []
#  end

  # Check for salary credits in bank with nil handling
#  has_salary_credits = Enum.any?(banking_info, fn ba ->
#    analysis_list = Map.get(ba || %{}, :sole_proprietorship_banking_analysis, [])
#    analysis_list = if is_list(analysis_list), do: analysis_list, else: []

#    Enum.any?(analysis_list, fn analysis ->
#      Map.get(analysis || %{}, :salary_credits_available, false)
#    end)
#  end)

#  cond do
    # No salary income - no check required
#    salary_income == 0 ->
#      acc ++ [["Cash Salary",
#              "No Salary Income - " <> (sp.name || "Unknown"),
#              ["badge-success", "Pass"],
#              "No cash salary check required",
#              ""]]

    # Has salary income and bank credits
#    salary_income > 0 and has_salary_credits ->
#      acc ++ [["Cash Salary",
#              "Salary Credits Verified - " <> (sp.name || "Unknown"),
#              ["badge-success", "Pass"],
#              "Salary credits verified in bank statements",
#              ""]]

    # Cash salary within limit
#    salary_income > 0 and salary_income <= 15_000 ->
#      acc ++ [["Cash Salary",
#              "Cash Salary Within Limit - " <> (sp.name || "Unknown"),
#              ["badge-success", "Pass"],
#              "Cash salary within acceptable limit of 15k",
#              ""]]

    # Cash salary exceeds limit
#    true ->
#      acc ++ [["Cash Salary",
#              "High Cash Salary - " <> (sp.name || "Unknown"),
#              ["badge-warning", "Deviation"],
#              "Need to restrict cash salary to 15k",
#              ""]]
#  end
#end)

"SP BUSINESS DONE - 4"

"SP BUSINESS DONE - 5"

"WORKS -YY"

# Variables for backward compatibility (already calculated above)
selected_income_for_foir = total_income_considered_paise / 100
total_emi_obligations = total_emi_paise / 100
foir_percentage = selected_foir || 0
total_existing_loan_emi = existing_emi_paise / 100
total_personal_expenses = total_personal_expenses_paise / 100

# Create final summary table with totals
# Removed FOIR SUMMARY - TOTALS table as requested
# final_summary_table = [
#   ["Item", "Value"],
#   ["Total Income Considered for FOIR", round_value.(foir_totals.total_income_for_foir, 2)],
#   ["Total EMI Obligations", round_value.(total_emi_obligations, 2)],
#   ["FOIR", Float.to_string(round_value.(foir_percentage, 2)) <> "%"]
# ]

# info = summary(info, "FOIR SUMMARY - TOTALS", :table, final_summary_table)

# Determine primary income assessment type based on selected FOIR assessment
income_assessment_label = case selected_assessment do
  :business_credits -> "Business Credits"
  :kachha_bills -> "Average of L3M Kachha Bills"
  :pd_income -> "PD Based Assessment"
  :none ->
    # Fallback to most common source type if no FOIR selection
    if length(foir_totals.source_types) > 0 do
      source_type_counts = Enum.reduce(foir_totals.source_types, %{}, fn source_type, acc ->
        Map.update(acc, source_type, 1, &(&1 + 1))
      end)
      primary_source_type = source_type_counts
        |> Enum.max_by(fn {_, count} -> count end, fn -> {:pd_income, 0} end)
        |> elem(0)
      case primary_source_type do
        :pd_income -> "PD Based Assessment"
        :other_income -> "Average of L3M Kachha Bills"
        :banking_credit -> "Business Credits"
        _ -> "PD Based Assessment"
      end
    else
      "PD Based Assessment"
    end
  _ -> "PD Based Assessment"
end

# ========== UNSECURED LEVERAGE CALCULATION ==========
# Define unsecured loan types
unsecured_loan_types = [
  "Personal Loan",
  "Business Loan",
  "Credit Card",
  "BNPL",
  "Cash Credit",
  "Overdraft",
  "Mudra Loan",
  "JLG / MFI loan",
  "Consumer Durable loan",
  "Other Unsecured Term loan",
  "Other unsecured loan"
]

# Calculate Unsecured POS (Point of Sale/Outstanding)
# Sum of outstanding amounts of all active unsecured loans
unsecured_pos = Enum.reduce(sole_proprietorships || [], 0, fn sp, total ->
  credit_infos = Map.get(sp, :sole_proprietorship_credit_info, []) || []
  sp_unsecured = Enum.reduce(credit_infos, 0, fn ci, sum ->
    existing_loans = Map.get(ci || %{}, :sole_proprietorship_existing_loans, []) || []
    loans_unsecured = Enum.reduce(existing_loans, 0, fn loan, unsecured_sum ->
      loan_type = Map.get(loan || %{}, :loan_type, "") || Map.get(loan || %{}, "loan_type", "") || ""
      outstanding_amount_value = Map.get(loan || %{}, :outstanding_amount, %{amount: 0}) || Map.get(loan || %{}, "outstanding_amount", %{amount: 0}) || %{amount: 0}

      if loan_type in unsecured_loan_types do
        unsecured_sum + return_amount.(outstanding_amount_value)
      else
        unsecured_sum
      end
    end)
    sum + loans_unsecured
  end)
  total + sp_unsecured
end)

# Determine which source type was used for FOIR calculation (to calculate Gross Assessed Annual Turnover)
# Recalculate summaries for all SPs to determine overall source type
all_banking_summaries = Enum.flat_map(sp_applicant_list || [], fn sp ->
  calculate_banking_credit_summaries.(sp)
end)

all_pd_summaries = Enum.flat_map(sp_applicant_list || [], fn sp ->
  calculate_pd_income_summaries.(sp)
end)

all_other_income_summaries = Enum.flat_map(sp_applicant_list || [], fn sp ->
  calculate_other_income_summaries.(sp)
end)

# Determine overall source type (same logic as FOIR calculation)
# Calculate sums of net monthly income before factoring from ALL income summary entries
banking_net_income_sum_turnover = Enum.reduce(all_banking_summaries, 0, fn {_, _, _, net_income_before}, acc_sum ->
  acc_sum + net_income_before
end)

other_income_net_income_sum_turnover = Enum.reduce(all_other_income_summaries, 0, fn {_, _, _, net_income_before}, acc_sum ->
      acc_sum + net_income_before
    end)

pd_net_income_sum_turnover = Enum.reduce(all_pd_summaries, 0, fn {_, _, _, net_income_before}, acc_sum ->
      acc_sum + net_income_before
    end)

{overall_source_type, summaries_for_turnover} = cond do
  # UBL2: Only compare Banking Credit vs Other Income (Kachha Bills)
  is_ubl2 ->
    if banking_net_income_sum_turnover >= other_income_net_income_sum_turnover do
      {:banking_credit, all_banking_summaries}
    else
      {:other_income, all_other_income_summaries}
    end

  # UBL1 (or default): Compare all three sources and select maximum
  # Priority order for ties: PD Income > Kachha Bills > Business Credits
  true ->
    max_income_turnover = max(banking_net_income_sum_turnover, max(other_income_net_income_sum_turnover, pd_net_income_sum_turnover))

    cond do
      # Check in priority order: PD Income > Kachha Bills > Business Credits
      max_income_turnover == pd_net_income_sum_turnover and length(all_pd_summaries) > 0 ->
    {:pd_income, all_pd_summaries}
      max_income_turnover == other_income_net_income_sum_turnover and length(all_other_income_summaries) > 0 ->
        {:other_income, all_other_income_summaries}
      max_income_turnover == banking_net_income_sum_turnover and length(all_banking_summaries) > 0 ->
        {:banking_credit, all_banking_summaries}
      length(all_pd_summaries) > 0 ->
        {:pd_income, all_pd_summaries}
      length(all_other_income_summaries) > 0 ->
        {:other_income, all_other_income_summaries}
      length(all_banking_summaries) > 0 ->
        {:banking_credit, all_banking_summaries}
      true ->
        {:pd_income, []}
    end
end

# Calculate Gross Assessed Annual Turnover based on source type
# Structure: {business_name, avg_revenue_or_credits, operating_expenses, net_income_before}
monthly_base_revenue = case overall_source_type do
  :other_income ->
    # Sum of all average net monthly revenues from other income summaries
    Enum.reduce(summaries_for_turnover, 0, fn {_, avg_revenue, _, _}, acc ->
      acc + avg_revenue
    end)

  :banking_credit ->
    # Sum of all average business credits from banking summaries
    Enum.reduce(summaries_for_turnover, 0, fn {_, avg_credits, _, _}, acc ->
      acc + avg_credits
    end)

  :pd_income ->
    # Sum of all total net revenues from PD summaries
    Enum.reduce(summaries_for_turnover, 0, fn {_, total_revenue, _, _}, acc ->
      acc + total_revenue
    end)
end

# Calculate total salary income (annual)
total_salary_annual = Enum.reduce(sp_applicant_list || [], 0, fn sp, total ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  salary_entries = Map.get(financial_info, :sole_proprietorship_salary, []) || []
  sp_salary = Enum.reduce(salary_entries, 0, fn salary_record, sum ->
    net_salary_value = Map.get(salary_record, :net_salary) || Map.get(salary_record, "net_salary")
    net_salary_rupees = extract_amount_rupees.(net_salary_value)
    sum + net_salary_rupees
  end)
  total + sp_salary
end)

# Gross Assessed Annual Turnover = (monthly base revenue * 12) + (total salary * 12)
gross_assessed_annual_turnover = (monthly_base_revenue * 12) + (total_salary_annual * 12)

# Calculate Unsecured Leverage
# Numerator includes Unsecured POS + Applied Loan Amount
total_unsecured_exposure = unsecured_pos + (loan_amount || 0)

unsecured_leverage_percentage = if gross_assessed_annual_turnover > 0 do
  (total_unsecured_exposure / gross_assessed_annual_turnover) * 100
else
  0
end

# Determine status (should not exceed 25%)
unsecured_leverage_status = if unsecured_leverage_percentage <= 25 do
  ["badge-success", "Pass"]
else
  ["badge-warning", "Deviation"]
end

# Add check for Unsecured Leverage
info = if unsecured_leverage_percentage <= 25 do
  check(info, "UNSECURED_LEVERAGE", :passed)
else
  check(info, "UNSECURED_LEVERAGE", :failed)
end

# ========== CASH FLOWS CALCULATION ==========
# Calculate Total Personal Expenses
# Sum all fields (core and UDF) under personal expenses section in other income and expenses
total_personal_expenses = Enum.reduce(sp_applicant_list || [], 0, fn sp, total ->
  financial_info = case Map.get(sp, :sole_proprietorship_financial_info) do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end

  other_income_entries = Map.get(financial_info, :sole_proprietorship_other_income_and_expenses, []) || []

  sp_personal_expenses = Enum.reduce(other_income_entries, 0, fn entry, sum ->
    personal_expenses = Map.get(entry, :sole_proprietorship_personal_expenses) ||
                       Map.get(entry, "sole_proprietorship_personal_expenses") ||
                       %{}

    # Handle personal_expenses as list or single map
    personal_expenses_list = case personal_expenses do
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end

    # Sum expenses from all personal expenses records
    Enum.reduce(personal_expenses_list, sum, fn pe_record, acc ->
      # Get UDF fields from personal expenses record
      personal_expenses_udf = Map.get(pe_record, :udfd) ||
                             Map.get(pe_record, "udfd") ||
                             %{}

      # Extract specific core expense fields
      house_rent = Map.get(pe_record, :house_rent_per_month) || Map.get(pe_record, "house_rent_per_month")
      children_education = Map.get(pe_record, :children_education_per_month) || Map.get(pe_record, "children_education_per_month")
      medical_cost = Map.get(pe_record, :medical_cost_per_month) || Map.get(pe_record, "medical_cost_per_month")
      other_personal_expense = Map.get(pe_record, :other_personal_expense_per_month) || Map.get(pe_record, "other_personal_expense_per_month")

      core_expenses = [house_rent, children_education, medical_cost, other_personal_expense]
        |> Enum.reduce(0, fn value, field_acc ->
          if value != nil do
            field_acc + extract_amount_rupees.(value)
          else
            field_acc
          end
        end)

      # Extract specific UDF fields from personal expenses
      udf_field_names = ["Life Insurance", "Health Insurance", "Vehicle Insurance", "Chit fund", "Electricity", "Groceries"]
      udf_expenses = udf_field_names
        |> Enum.reduce(0, fn field_name, udf_acc ->
          field_value = Map.get(personal_expenses_udf, field_name)
          if field_value != nil and field_value != "" do
            amount = extract_amount_rupees.(field_value)
            udf_acc + amount
          else
            udf_acc
          end
        end)

      acc + core_expenses + udf_expenses
    end)
  end)

  total + sp_personal_expenses
end)

# Calculate Cash Flow
# Cash Flow = Selected Income (for FOIR) - Fixed EMI Obligations - EMI of proposed loan - Personal expenses
cash_flow = selected_income_for_foir - total_existing_loan_emi - monthly_emi - total_personal_expenses

# Determine status (cash flow should be positive)
cash_flow_status = if cash_flow > 0 do
  ["badge-success", "Pass"]
else
  ["badge-warning", "Deviation"]
end

# Add check for Cash Flow
info = if cash_flow > 0 do
  check(info, "CASH_FLOW", :passed)
else
  check(info, "CASH_FLOW", :failed)
end

"WORKS -XX"
# Checks if any of the banking check fails and adds it to checks sections
info = if Enum.any?(sp_banking || [], fn [_,_,x,_,_] -> x == ["badge-warning", "Deviation"] end) or length(sp_banking || []) == 0,
  do: check(info, "BANKING - OVERALL", :failed),
  else: check(info, "BANKING - OVERALL", :passed)

"WORKS -ZZ"

# Checks if any of the loan requirement assessment fails and adds it to checks sections
info = if Enum.any?(sp_loan_requirement || [], fn [_,_,x,_,_] -> x in [["badge-warning", "Deviation"], ["badge-error", "Failed"]] end) or length(sp_loan_requirement || []) == 0,
  do: check(info, "LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :failed),
  else: check(info, "LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :passed)

# Checks if the demographics checks are not nil and adds it to summary section
# Add action rows: sole prop form + full application export (aligned with B SBL bre.exs)
sp_demographics_with_action =
  if sp_demographics != nil and length(sp_demographics) > 0 do
    sp_demographics ++
      [
        ["Manage Applicants", "Add/Edit Sole Proprietorships", ["badge-info", "Action"], ["form", "Upload", create_sole_prop_encoded], "Demographics Section"],
        ["Export Full Application", "Templates & full application export", ["badge-info", "Action"], ["form", "Full Application Download", full_application_export_encoded], "Demographics Section"]
      ] ++ mtl_deviation_bre_capture_rows
  else
    [
      ["Manage Applicants", "Add/Edit Sole Proprietorships", ["badge-info", "Action"], ["form", "Upload", create_sole_prop_encoded], "Demographics Section"],
      ["Export Full Application", "Templates & full application export", ["badge-info", "Action"], ["form", "Full Application Download", full_application_export_encoded], "Demographics Section"]
    ] ++ mtl_deviation_bre_capture_rows
  end
info =
  summary(info, ["DEMOGRAPHICS", "", [application_attachment_export, "Download", [demographics_files]]], :table, [
    imtl_summary_title_with_deviation
    | mtl_deviation_merge_rows.(sp_demographics_with_action, info.application)
  ])

# Checks if the banking checks are not nil and adds it to summary section
# Add action button row for managing bank accounts
sp_banking_with_action = if sp_banking != nil and length(sp_banking) > 0 do
  sp_banking ++
    [["Manage Bank Accounts", "Add/Edit Bank Account Information", ["badge-info", "Action"], ["form", "Upload", sole_prop_bank_info_encoded], "Banking Section"]] ++
    mtl_deviation_bre_capture_rows
else
  [["Manage Bank Accounts", "Add/Edit Bank Account Information", ["badge-info", "Action"], ["form", "Upload", sole_prop_bank_info_encoded], "Banking Section"]] ++
    mtl_deviation_bre_capture_rows
end
info =
  summary(info, ["BANKING-OVERALL", "", [application_attachment_export, "Download", [banking_income_files]]], :table, [
    imtl_summary_title_with_deviation
    | mtl_deviation_merge_rows.(sp_banking_with_action, info.application)
  ])

# Checks if the business checks are not nil and adds it to summary section
info =
  if sp_business != nil,
    do:
      summary(
        info,
        ["BUSINESS AND REFERENCES", "", [application_attachment_export, "Download", [business_files]]],
        :table,
        [
          imtl_summary_title_with_deviation
          | mtl_deviation_merge_rows.(sp_business ++ mtl_deviation_bre_capture_rows, info.application)
        ]
      ),
    else: info

# Group all credit bureau tables into Credit Analysis section
# This is created AFTER individual summaries to prevent nesting
# Ensure we always have at least one table for navigation to work
credit_bureau_tables_final =
  case credit_bureau_tables do
    tables when is_list(tables) and length(tables) > 0 ->
      [imtl_credit_analysis_bre_summary_table | tables]

    _ ->
      [
        imtl_credit_analysis_bre_summary_table,
        table(
          "Credit Analysis",
          :table,
          [
            imtl_summary_title_with_deviation
            | mtl_deviation_merge_rows.(
                [["No credit information available", "—", ["badge-info", "N/A"], "Please add credit information", "Credit Bureau Section"]] ++
                  mtl_deviation_bre_capture_rows,
                info.application
              )
          ]
        )
      ]
  end
"Credit Analysis section created with #{length(credit_bureau_tables_final)} tables"
info = section(info, "Credit Analysis", :section, credit_bureau_tables_final)

# Apply the Financial Analysis section to info
# This is created AFTER individual summaries to prevent nesting
# Ensure we always have at least one table for navigation to work
financial_analysis_tables_final = if length(financial_analysis_tables) > 0 do
  financial_analysis_tables
else
  # Create a placeholder table if no tables exist (ensures section renders for navigation)
  [
    table(
      "Financial Analysis",
      :table,
      [summary_title | [["No financial analysis data available", "—", ["badge-info", "N/A"], "Please add financial information", "Financial Analysis Section"]] ++ mtl_deviation_bre_capture_rows]
    )
  ]
end
"Financial Analysis section created with #{length(financial_analysis_tables_final)} tables"
info = section(info, "Financial Analysis", :section, financial_analysis_tables_final)

# Convert LOAN REQUIREMENT ASSESSMENT to table for grouping into Loan Details section
loan_requirement_table = if sp_loan_requirement != nil do
  table("LOAN REQUIREMENT ASSESSMENT(For Data Validation)", :table, [
    imtl_summary_title_with_deviation
    | mtl_deviation_merge_rows.(sp_loan_requirement ++ mtl_deviation_bre_capture_rows, info.application)
  ])
else
  nil
end

loan_requirement_table

loan_details_mtl_deviation_table =
  table(
    "BRE — Deviation capture (Micro Term Loan)",
    :table,
    [
      imtl_summary_title_with_deviation
      | mtl_deviation_merge_rows.(mtl_deviation_bre_capture_rows, info.application)
    ]
  )

# Group LOAN REQUIREMENT ASSESSMENT into Loan Details section
loan_details_tables =
  [loan_requirement_table]
  |> Enum.filter(&(!is_nil(&1)))
  |> then(fn tables ->
    if loan_requirement_table == nil, do: tables ++ [loan_details_mtl_deviation_table], else: tables
  end)

# Debug inspection
loan_details_tables
length(loan_details_tables)

# Apply the Loan Details section to info
# Ensure we always have at least one table for navigation to work
loan_details_tables_final = if length(loan_details_tables) > 0 do
  loan_details_tables
else
  # Create a placeholder table if no tables exist (ensures section renders for navigation)
  [
    table(
      "Loan Details",
      :table,
      [
        imtl_summary_title_with_deviation
        | mtl_deviation_merge_rows.(
            [["No loan details available", "—", ["badge-info", "N/A"], "Please add loan requirement information", "Loan Details Section"]] ++
              mtl_deviation_bre_capture_rows,
            info.application
          )
      ]
    )
  ]
end
"Loan Details section created with #{length(loan_details_tables_final)} tables"
info = section(info, "Loan Details", :section, loan_details_tables_final)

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

info
