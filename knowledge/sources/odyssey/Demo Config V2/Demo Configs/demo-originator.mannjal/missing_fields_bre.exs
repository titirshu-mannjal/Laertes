
################################ DOCUMENT VALIDATION START #################################

# Extract application data
borrowers = Map.get(info.application, :borrowers, [])
companies = Map.get(info.application, :companies, [])
partnership_firms = Map.get(info.application, :partnership_firms, [])
sole_proprietorships = Map.get(info.application, :sole_proprietorships, [])
application = info.application || %{}

# Get co-applicants for conditional field checking
co_applicants = Enum.filter(sole_proprietorships || [], fn x ->
  Map.get(x || %{}, :applicant_type, "") == "Co-Applicant"
end) || []

# Utility function to check if a field value is filled
is_field_filled = fn value ->
  case value do
    nil -> false
    "" -> false
    val when is_binary(val) ->
      trimmed = String.trim(val)
      trimmed != "" and trimmed != "nil" and trimmed != "null"
    val when is_list(val) -> length(val) > 0
    val when is_map(val) -> map_size(val) > 0
    # Treat 0 and 0.0 as not filled (since return_amount returns 0 for missing values)
    val when is_number(val) -> val != 0 and val != 0.0
    _ -> true
  end
end

# Helper function to get field label from CSV row
get_field_label = fn row ->
  udf_label = Map.get(row, "udf_label", "") || Map.get(row, :udf_label, "")
  field = Map.get(row, "field", "") || Map.get(row, :field, "")
  section = Map.get(row, "section", "") || Map.get(row, :section, "")

  cond do
    udf_label != "" and udf_label != nil -> udf_label
    field != "" and field != nil -> field
    section != "" and section != nil -> section
    true -> "Unknown Field"
  end
end

# Helper function to get applicant by role and index (needed for get_applicant_name)
applicant = fn borrowers_list, role, index ->
  index_int = if is_float(index), do: trunc(index), else: index
  Enum.filter(borrowers_list || [], fn b ->
    applicant_type = Map.get(b || %{}, :applicant_type, "") || Map.get(b || %{}, "applicant_type", "")
    applicant_type == role
  end)
  |> Enum.at(index_int)
end

# Helper function to get applicant name by role and index
get_applicant_name = fn role, index, borrowers_list ->
  # Try borrowers first, then fall back to sole_proprietorships
  borrower = applicant.(borrowers_list, role, index) || applicant.(sole_proprietorships, role, index)
  if borrower do
    Map.get(borrower, :name, nil) || Map.get(borrower, "name", nil)
  else
    nil
  end
end

# Helper function to get field label with applicant name
get_field_label_with_applicant = fn field_meta, borrowers_list ->
  base_label = get_field_label.(field_meta)
  role = Map.get(field_meta, "role", "") || Map.get(field_meta, :role, "")
  index = Map.get(field_meta, "index", 0.0) || Map.get(field_meta, :index, 0.0)

  case role do
    "Applicant" ->
      name = get_applicant_name.(role, index, borrowers_list)
      if name && name != "" do
        "#{base_label} [Applicant: #{name}]"
      else
        base_label
      end
    "Co-Applicant" ->
      name = get_applicant_name.(role, index, borrowers_list)
      if name && name != "" do
        "#{base_label} [#{name}]"
      else
        base_label
      end
    _ ->
      base_label
  end
end

# Helper function to format section name
format_section_name = fn section_key ->
  section_str = if is_atom(section_key), do: Atom.to_string(section_key), else: to_string(section_key)

  # Map specific section names
  case section_str do
    "unknown" -> "Borrower Details"
    _ ->
      section_str
      |> String.replace("_", " ")
      |> String.split(" ")
      |> Enum.map(&String.capitalize/1)
      |> Enum.join(" ")
  end
end

# Helper function to get document display name
get_document_display_name = fn filename ->
  filename
  |> String.replace(" (1).xlsm", "")
  |> String.replace(" (1)", "")
  |> String.replace(".docx", "")
  |> String.replace(".xlsx", "")
  |> String.replace(".xlsm", "")
  |> String.trim()
end

# Helper functions for placeholder evaluation (similar to BRE patterns)
# These functions need to be available in the evaluation context
return_amount = fn x ->
  case x do
    nil -> 0
    %{amount: val} when is_number(val) -> val/100
    %{amount: val} when is_nil(val) -> 0
    _ -> 0
  end
end

udf = fn data ->
  Map.get(data || %{}, :udfd, %{}) || Map.get(data || %{}, "udfd", %{}) || %{}
end

get = fn data, key ->
  atom_key = if is_atom(key), do: key, else: String.to_existing_atom(key)
  string_key = if is_binary(key), do: key, else: Atom.to_string(key)
  Map.get(data, atom_key, nil) || Map.get(data, string_key, nil) || Map.get(data, key, nil)
end

first = fn list ->
  case list do
    list when is_list(list) -> List.first(list) || %{}
    _ -> %{}
  end
end

business_info = fn sp ->
  business_info_list = Map.get(sp || %{}, :sole_proprietorship_business_info, []) ||
                       Map.get(sp || %{}, "sole_proprietorship_business_info", []) || []
  List.first(business_info_list) || %{}
end

financial_info = fn sp ->
  financial_info_list = Map.get(sp || %{}, :sole_proprietorship_financial_info, []) ||
                        Map.get(sp || %{}, "sole_proprietorship_financial_info", []) || []
  case financial_info_list do
    list when is_list(list) -> List.first(list) || %{}
    %{} = info -> info
    _ -> %{}
  end
end

credit_info = fn sp ->
  credit_info_list = Map.get(sp || %{}, :sole_proprietorship_credit_info, []) ||
                     Map.get(sp || %{}, "sole_proprietorship_credit_info", []) || []
  List.first(credit_info_list) || %{}
end

bank_account = fn financial_info_map ->
  bank_accounts = Map.get(financial_info_map || %{}, :sole_proprietorship_bank_accounts, []) ||
                  Map.get(financial_info_map || %{}, "sole_proprietorship_bank_accounts", []) || []
  List.first(bank_accounts) || %{}
end

banking_analysis = fn bank_account_map ->
  analyses = Map.get(bank_account_map || %{}, :sole_proprietorship_banking_analysis, []) ||
             Map.get(bank_account_map || %{}, "sole_proprietorship_banking_analysis", []) || []
  List.first(analyses) || %{}
end

gst = fn financial_info_map ->
  gst_list = Map.get(financial_info_map || %{}, :sole_proprietorship_gst, []) ||
             Map.get(financial_info_map || %{}, "sole_proprietorship_gst", []) || []
  case gst_list do
    list when is_list(list) -> List.first(list) || %{}
    %{} = gst -> gst
    _ -> %{}
  end
end

gst_returns = fn gst_map ->
  returns = Map.get(gst_map || %{}, :sole_proprietorship_gst_returns, []) ||
            Map.get(gst_map || %{}, "sole_proprietorship_gst_returns", []) || []
  List.first(returns) || %{}
end

gst_analysis = fn gst_return_map ->
  Map.get(gst_return_map || %{}, :sole_proprietorship_gst_analysis, %{}) ||
  Map.get(gst_return_map || %{}, "sole_proprietorship_gst_analysis", %{}) || %{}
end

itr_and_financials = fn financial_info_map ->
  itr_list = Map.get(financial_info_map || %{}, :sole_proprietorship_itr_and_financials, []) ||
             Map.get(financial_info_map || %{}, "sole_proprietorship_itr_and_financials", []) || []
  List.first(itr_list) || %{}
end

existing_loans = fn credit_info_map, index ->
  index_int = if is_float(index), do: trunc(index), else: index
  loans = Map.get(credit_info_map || %{}, :sole_proprietorship_existing_loans, []) ||
          Map.get(credit_info_map || %{}, "sole_proprietorship_existing_loans", []) || []
  Enum.at(loans, index_int) || %{}
end

kyc_info_list = fn sp ->
  Map.get(sp || %{}, :sole_proprietorship_kyc_info, []) ||
  Map.get(sp || %{}, "sole_proprietorship_kyc_info", []) || []
end

kyc_filter = fn kyc_list, doc_type ->
  Enum.filter(kyc_list || [], fn ki ->
    doc = Map.get(ki || %{}, :document_type, "") || Map.get(ki || %{}, "document_type", "")
    doc == doc_type
  end)
end

current_address = fn sp ->
  addr = Map.get(sp || %{}, :current_address, %{}) || Map.get(sp || %{}, "current_address", %{}) || %{}
  # Format address as string if it's a map
  if is_map(addr) and map_size(addr) > 0 do
    parts = [
      Map.get(addr, :address, "") || Map.get(addr, "address", ""),
      Map.get(addr, :city, "") || Map.get(addr, "city", ""),
      Map.get(addr, :district, "") || Map.get(addr, "district", ""),
      Map.get(addr, :state, "") || Map.get(addr, "state", ""),
      Map.get(addr, :pincode, "") || Map.get(addr, "pincode", "")
    ]
    |> Enum.filter(&(&1 != "" and &1 != nil))
    |> Enum.join(", ")
    if parts != "", do: parts, else: nil
  else
    addr
  end
end

flatten_address = fn address_map ->
  case address_map do
    %{} = addr when map_size(addr) > 0 ->
      parts = [
        Map.get(addr, :address, "") || Map.get(addr, "address", ""),
        Map.get(addr, :city, "") || Map.get(addr, "city", ""),
        Map.get(addr, :district, "") || Map.get(addr, "district", ""),
        Map.get(addr, :state, "") || Map.get(addr, "state", ""),
        Map.get(addr, :pincode, "") || Map.get(addr, "pincode", "")
      ]
      |> Enum.filter(&(&1 != "" and &1 != nil))
      |> Enum.join(", ")
      if parts != "", do: parts, else: nil
    _ -> nil
  end
end

# Safe placeholder evaluation function
evaluate_placeholder = fn placeholder_expr, field_metadata ->
  try do
    # Replace @borrowers and @application with actual variables
    expr = placeholder_expr
           |> String.replace("@borrowers", "borrowers")
           |> String.replace("@application", "application")

    # Create bindings for all helper functions and variables
    bindings = [
      borrowers: borrowers,
      companies: companies,
      partnership_firms: partnership_firms,
      sole_proprietorships: sole_proprietorships,
      application: application,
      return_amount: return_amount,
      udf: udf,
      get: get,
      first: first,
      applicant: applicant,
      business_info: business_info,
      financial_info: financial_info,
      credit_info: credit_info,
      bank_account: bank_account,
      banking_analysis: banking_analysis,
      gst: gst,
      gst_returns: gst_returns,
      gst_analysis: gst_analysis,
      itr_and_financials: itr_and_financials,
      existing_loans: existing_loans,
      kyc_info_list: kyc_info_list,
      kyc_filter: kyc_filter,
      current_address: current_address,
      flatten_address: flatten_address
    ]

    # Evaluate the expression
    {result, _} = Code.eval_string(expr, bindings)
    result
  rescue
    _ -> nil
  end
end

# Document field mappings structure
# NOTE: This contains field mappings for all 8 main documents from the CSV file.
# The placeholder expressions use @borrowers and @application which are replaced during evaluation.
# To regenerate this from the CSV, use the Python script provided in the implementation notes.

documents_map = %{
  "Application Form.docx" => [
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> udf() |> get(\"Business Remarks*\")", "section" => "business_info", "udf_label" => "Business Remarks*", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> get(:date_of_incorporation)", "section" => "business_info", "udf_label" => "", "field" => "date_of_incorporation", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> get(:nature_of_business)", "section" => "business_info", "udf_label" => "", "field" => "nature_of_business", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> get(:years_in_business)", "section" => "business_info", "udf_label" => "", "field" => "years_in_business", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> Map.get(:sole_proprietorship_office_address, []) |> List.first() |> flatten_address()", "section" => "derived", "udf_label" => "", "field" => "flatten_address()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> gst() |> gst_returns() |> gst_analysis() |> get(:turnover)", "section" => "derived", "udf_label" => "", "field" => "gst_analysis()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> gst() |> gst_returns() |> gst_analysis() |> get(:turnover)", "section" => "financial_info", "udf_label" => "", "field" => "turnover", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0)|> udf() |> get(\"Occupation**\")", "section" => "unknown", "udf_label" => "Occupation**", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:dob)", "section" => "unknown", "udf_label" => "", "field" => "dob", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:email)", "section" => "unknown", "udf_label" => "", "field" => "email", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:gender)", "section" => "unknown", "udf_label" => "", "field" => "gender", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:name)", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:email)", "section" => "unknown", "udf_label" => "", "field" => "email", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:name)", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:email)", "section" => "unknown", "udf_label" => "", "field" => "email", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:name)", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_amount, %{amount: 0}) |> return_amount()", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_amount", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_tenure)", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_tenure", "role" => "application", "index" => 0.0},
    %{"placeholder" => "Map.get(@application, :loan_requirement, %{}) |> Map.get(:end_use)", "section" => "loan_requirement", "udf_label" => "", "field" => "end_use", "role" => "application", "index" => 0.0}
  ],
  "DataTemplate_mudra v2.xlsx" => [
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info()  |> Map.get(:sole_proprietorship_office_address) |> first() |> get(:address)", "section" => "business_info", "udf_label" => "", "field" => "address", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> get(:business_name)", "section" => "business_info", "udf_label" => "", "field" => "business_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> business_info()  |> Map.get(:sole_proprietorship_office_address, []) |> List.first() |> get(:city))", "section" => "business_info", "udf_label" => "", "field" => "city", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> get(:date_of_incorporation) |> then(&if is_binary(&1), do: Date.from_iso8601!(&1), else: &1) |> Calendar.strftime(\"%m/%d/%Y\")", "section" => "business_info", "udf_label" => "", "field" => "date_of_incorporation", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> business_info()  |> Map.get(:sole_proprietorship_office_address, []) |> List.first() |> get(:district))", "section" => "business_info", "udf_label" => "", "field" => "district", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> business_info()  |> Map.get(:sole_proprietorship_office_address, []) |> List.first() |> get(:pincode))", "section" => "business_info", "udf_label" => "", "field" => "pincode", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info()  |> Map.get(:sole_proprietorship_office_address) |> first() |> get(:address)", "section" => "business_info", "udf_label" => "", "field" => "sole_proprietorship_office_address", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> business_info()  |> Map.get(:sole_proprietorship_office_address, []) |> List.first() |> get(:state))", "section" => "business_info", "udf_label" => "", "field" => "state", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> get(:years_in_business)", "section" => "business_info", "udf_label" => "", "field" => "years_in_business", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> gst() |> gst_returns() |> gst_analysis() |> get(:turnover) |> return_amount()", "section" => "derived", "udf_label" => "", "field" => "gst_analysis()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> gst() |> gst_returns() |> get(:return_period_from)", "section" => "financial_info", "udf_label" => "", "field" => "return_period_from", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> gst() |> gst_returns() |> get(:return_period_to)", "section" => "financial_info", "udf_label" => "", "field" => "return_period_to", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> gst() |> gst_returns() |> gst_analysis() |> get(:turnover) |> return_amount()", "section" => "financial_info", "udf_label" => "", "field" => "turnover", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0)|> udf() |> get(\"Occupation**\")", "section" => "unknown", "udf_label" => "Occupation**", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:city)", "section" => "unknown", "udf_label" => "", "field" => "city", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_bureau)", "section" => "unknown", "udf_label" => "", "field" => "credit_bureau", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score)", "section" => "unknown", "udf_label" => "", "field" => "credit_score", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:pincode)", "section" => "unknown", "udf_label" => "", "field" => "current_address", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "district", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:dob)", "section" => "unknown", "udf_label" => "", "field" => "dob", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> kyc_info_list() |> kyc_filter(\"PAN\") |> get(:document_uid)", "section" => "unknown", "udf_label" => "", "field" => "document_uid", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:email)", "section" => "unknown", "udf_label" => "", "field" => "email", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:father_name) |> then(&if(&1 == nil, do: \"\", else: &1)) |> String.split(\" \") |> List.first()", "section" => "unknown", "udf_label" => "", "field" => "father_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:gender)", "section" => "unknown", "udf_label" => "", "field" => "gender", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:marital_status)", "section" => "unknown", "udf_label" => "", "field" => "marital_status", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:name) |> then(&if(&1 == nil, do: \"\", else: &1)) |> String.split(\" \") |> List.first()", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:pincode)", "section" => "unknown", "udf_label" => "", "field" => "pincode", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:scored_score_date)", "section" => "unknown", "udf_label" => "", "field" => "scored_score_date", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_bureau)", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_credit_info", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:state)", "section" => "unknown", "udf_label" => "", "field" => "state", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0)|> udf() |> get(\"Occupation**\")", "section" => "unknown", "udf_label" => "Occupation**", "field" => "", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |>get(:current_address) |> get(:city)", "section" => "unknown", "udf_label" => "", "field" => "city", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_bureau)", "section" => "unknown", "udf_label" => "", "field" => "credit_bureau", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score)", "section" => "unknown", "udf_label" => "", "field" => "credit_score", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |>get(:current_address) |> get(:pincode)", "section" => "unknown", "udf_label" => "", "field" => "current_address", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |>get(:current_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "district", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:dob)", "section" => "unknown", "udf_label" => "", "field" => "dob", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> kyc_info_list() |> kyc_filter(\"Aadhar\") |> get(:document_uid)", "section" => "unknown", "udf_label" => "", "field" => "document_uid", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:email)", "section" => "unknown", "udf_label" => "", "field" => "email", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:father_name) |> then(&if(&1 == nil, do: \"\", else: &1)) |> String.split(\" \") |> List.first()", "section" => "unknown", "udf_label" => "", "field" => "father_name", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:gender)", "section" => "unknown", "udf_label" => "", "field" => "gender", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:marital_status)", "section" => "unknown", "udf_label" => "", "field" => "marital_status", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:name) |> then(&if(&1 == nil, do: \"\", else: &1)) |> String.split(\" \") |> List.first()", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |>get(:current_address) |> get(:pincode)", "section" => "unknown", "udf_label" => "", "field" => "pincode", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:scored_score_date)", "section" => "unknown", "udf_label" => "", "field" => "scored_score_date", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_bureau)", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_credit_info", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |>get(:current_address) |> get(:state)", "section" => "unknown", "udf_label" => "", "field" => "state", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1)|> udf() |> get(\"Occupation**\")", "section" => "unknown", "udf_label" => "Occupation**", "field" => "", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |>get(:current_address) |> get(:city)", "section" => "unknown", "udf_label" => "", "field" => "city", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_bureau)", "section" => "unknown", "udf_label" => "", "field" => "credit_bureau", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score)", "section" => "unknown", "udf_label" => "", "field" => "credit_score", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |>get(:current_address) |> get(:pincode)", "section" => "unknown", "udf_label" => "", "field" => "current_address", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |>get(:current_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "district", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:dob)", "section" => "unknown", "udf_label" => "", "field" => "dob", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> kyc_info_list() |> kyc_filter(\"Aadhar\") |> get(:document_uid)", "section" => "unknown", "udf_label" => "", "field" => "document_uid", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:email)", "section" => "unknown", "udf_label" => "", "field" => "email", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:father_name) |> then(&if(&1 == nil, do: \"\", else: &1)) |> String.split(\" \") |> List.first()", "section" => "unknown", "udf_label" => "", "field" => "father_name", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:gender)", "section" => "unknown", "udf_label" => "", "field" => "gender", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:marital_status)", "section" => "unknown", "udf_label" => "", "field" => "marital_status", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:name) |> then(&if(&1 == nil, do: \"\", else: &1)) |>  String.split(\" \") |> List.first()", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |>get(:current_address) |> get(:pincode)", "section" => "unknown", "udf_label" => "", "field" => "pincode", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:sole_proprietorship_credit_info) |> first() |> get(:scored_score_date)", "section" => "unknown", "udf_label" => "", "field" => "scored_score_date", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_bureau)", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_credit_info", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |>get(:current_address) |> get(:state)", "section" => "unknown", "udf_label" => "", "field" => "state", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_amount, %{amount: 0}) |> return_amount()", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_amount", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_interest)", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_interest", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_tenure)", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_tenure", "role" => "application", "index" => 0.0},
    %{"placeholder" => "Map.get(@application,  :id)", "section" => "root", "udf_label" => "", "field" => "id", "role" => "application", "index" => 0.0}
  ],
  "E-Nach_Template.xlsx" => [
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_holder_name)", "section" => "derived", "udf_label" => "", "field" => "bank_account()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_holder_name)", "section" => "financial_info", "udf_label" => "", "field" => "account_holder_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_number)", "section" => "financial_info", "udf_label" => "", "field" => "account_number", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_type)", "section" => "financial_info", "udf_label" => "", "field" => "account_type", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:ifsc_code)", "section" => "financial_info", "udf_label" => "", "field" => "ifsc_code", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:email)", "section" => "unknown", "udf_label" => "", "field" => "email", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_amount, %{amount: 0}) |> return_amount()", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_amount", "role" => "application", "index" => 0.0},
    %{"placeholder" => "Map.get(@application,  :id)", "section" => "root", "udf_label" => "", "field" => "id", "role" => "application", "index" => 0.0}
  ],
  "Insurance_Template.xlsx" => [
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:city)", "section" => "unknown", "udf_label" => "", "field" => "city", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:city)", "section" => "unknown", "udf_label" => "", "field" => "current_address", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "if dob = applicant(@borrowers, \"Applicant\", 0) |> get(:dob), do: Calendar.strftime(dob, \"%d/%m/%Y\")", "section" => "unknown", "udf_label" => "", "field" => "dob", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> kyc_info_list() |> kyc_filter(\"Aadhar\") |> get(:document_uid)", "section" => "unknown", "udf_label" => "", "field" => "document_uid", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:gender)", "section" => "unknown", "udf_label" => "", "field" => "gender", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:name)", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:pincode)", "section" => "unknown", "udf_label" => "", "field" => "pincode", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:state)", "section" => "unknown", "udf_label" => "", "field" => "state", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "if dob = applicant(@borrowers, \"Co-Applicant\", 0) |> get(:dob), do: Calendar.strftime(dob, \"%d/%m/%Y\")", "section" => "unknown", "udf_label" => "", "field" => "dob", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> kyc_info_list() |> kyc_filter(\"Aadhar\") |> get(:document_uid)", "section" => "unknown", "udf_label" => "", "field" => "document_uid", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:gender)", "section" => "unknown", "udf_label" => "", "field" => "gender", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:name)", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:relationship_with_applicant)", "section" => "unknown", "udf_label" => "", "field" => "relationship_with_applicant", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_amount, %{amount: 0}) |> return_amount()", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_amount", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :sanction_details, %{}) || %{}) |> Map.get(:tenure)", "section" => "sanction_details", "udf_label" => "", "field" => "tenure", "role" => "application", "index" => 0.0}
  ],
  "LSA v2.xlsx" => [
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> udf() |> get(\"NACH UMRN*\")", "section" => "derived", "udf_label" => "", "field" => "bank_account()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_number)", "section" => "financial_info", "udf_label" => "", "field" => "account_number", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:bank_name)", "section" => "financial_info", "udf_label" => "", "field" => "bank_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> udf() |> get(\"Bank IFSC Code*\")", "section" => "unknown", "udf_label" => "Bank IFSC Code*", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> udf() |> get(\"NACH UMRN*\")", "section" => "unknown", "udf_label" => "NACH UMRN*", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:city)", "section" => "unknown", "udf_label" => "", "field" => "city", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:city)", "section" => "unknown", "udf_label" => "", "field" => "current_address", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> kyc_info_list() |> kyc_filter(\"PAN\") |> get(:document_uid)", "section" => "unknown", "udf_label" => "", "field" => "document_uid", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_amount, %{amount: 0}) |> return_amount()", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_amount", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_interest)", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_interest", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_tenure)", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_tenure", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get(\"Credit Manager Code & Mail ID\")", "section" => "sanction_details", "udf_label" => "Credit Manager Code & Mail ID", "field" => "", "role" => "application", "index" => 0.0},
    %{"placeholder" => "with {:ok, d} <- Date.from_iso8601((Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get(\"LSA Date*\") || \"\"), do: Calendar.strftime(d, \"%d/%m/%Y\"), else: (_ -> \"\")", "section" => "sanction_details", "udf_label" => "LSA Date*", "field" => "", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get(\"LSA Ref No*\")", "section" => "sanction_details", "udf_label" => "LSA Ref No*", "field" => "", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get(\"Sanction Reference No*\")", "section" => "sanction_details", "udf_label" => "Sanction Reference No*", "field" => "", "role" => "application", "index" => 0.0}
  ],
  "LSA_Migration_Template_mudra V2.xlsx" => [
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> get(:business_name)", "section" => "business_info", "udf_label" => "", "field" => "business_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> udf() |> get(\"NACH UMRN*\")", "section" => "derived", "udf_label" => "", "field" => "bank_account()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_holder_name)", "section" => "financial_info", "udf_label" => "", "field" => "account_holder_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_number)", "section" => "financial_info", "udf_label" => "", "field" => "account_number", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:bank_name)", "section" => "financial_info", "udf_label" => "", "field" => "bank_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:branch_name)", "section" => "financial_info", "udf_label" => "", "field" => "branch_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:ifsc_code)", "section" => "financial_info", "udf_label" => "", "field" => "ifsc_code", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> udf() |> get(\"NACH UMRN*\")", "section" => "unknown", "udf_label" => "NACH UMRN*", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_amount, %{amount: 0}) |> return_amount()", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_amount", "role" => "application", "index" => 0.0},
    %{"placeholder" => "Map.get(@application, :id)", "section" => "root", "udf_label" => "", "field" => "id", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get(\"LSA Ref No*\")", "section" => "sanction_details", "udf_label" => "LSA Ref No*", "field" => "", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get(\"Sanction Reference No*\")", "section" => "sanction_details", "udf_label" => "Sanction Reference No*", "field" => "", "role" => "application", "index" => 0.0}
  ],
  "Lender CAM (1).xlsm" => [
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> udf() |> get(\"Income Comments\")", "section" => "business_info", "udf_label" => "Income Comments", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> udf() |> get(\"Type of Structure\")", "section" => "business_info", "udf_label" => "Type of Structure", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> get(:business_name)", "section" => "business_info", "udf_label" => "", "field" => "business_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:bank_name)", "section" => "derived", "udf_label" => "", "field" => "bank_account()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_age)", "section" => "financial_info", "udf_label" => "", "field" => "account_age", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_holder_name)", "section" => "financial_info", "udf_label" => "", "field" => "account_holder_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_number)", "section" => "financial_info", "udf_label" => "", "field" => "account_number", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_type)", "section" => "financial_info", "udf_label" => "", "field" => "account_type", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:average_bank_balance)", "section" => "financial_info", "udf_label" => "", "field" => "average_bank_balance", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:bank_name)", "section" => "financial_info", "udf_label" => "", "field" => "bank_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> itr_and_financials() |> get(:finance_type)", "section" => "financial_info", "udf_label" => "", "field" => "finance_type", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:last_transaction_date)", "section" => "financial_info", "udf_label" => "", "field" => "last_transaction_date", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:sole_proprietorship_hygiene_check) |> get(:no_of_emi_bounces)", "section" => "financial_info", "udf_label" => "", "field" => "no_of_emi_bounces", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:sole_proprietorship_hygiene_check) |> get(:no_of_iw_cheque_returns)", "section" => "financial_info", "udf_label" => "", "field" => "no_of_iw_cheque_returns", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:sole_proprietorship_hygiene_check) |> get(:no_of_emi_bounces)", "section" => "financial_info", "udf_label" => "", "field" => "sole_proprietorship_hygiene_check", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:statement_from)", "section" => "financial_info", "udf_label" => "", "field" => "statement_from", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:statement_to)", "section" => "financial_info", "udf_label" => "", "field" => "statement_to", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> udf() |> get(\"Average Bank Credit\")", "section" => "unknown", "udf_label" => "Average Bank Credit", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "case get(Enum.at(get(get(applicant(@borrowers, \"Applicant\", 0), :sole_proprietorship_financial_info) || %{}, :sole_proprietorship_other_income_and_expenses) || [], 0) || %{}, :sole_proprietorship_personal_expenses) do nil -> \"\"; personal_expenses -> (Map.from_struct(personal_expenses) |> udf() |> get(\"Chit fund\")) || \"\" end", "section" => "unknown", "udf_label" => "Chit fund", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> credit_info() |> udf() |> get(\"Credit History Remarks\")", "section" => "unknown", "udf_label" => "Credit History Remarks", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "case get(Enum.at(get(get(applicant(@borrowers, \"Applicant\", 0), :sole_proprietorship_financial_info) || %{}, :sole_proprietorship_other_income_and_expenses) || [], 0) || %{}, :sole_proprietorship_personal_expenses) do nil -> \"\"; personal_expenses -> (Map.from_struct(personal_expenses) |> udf() |> get(\"Electricity\")) || \"\" end", "section" => "unknown", "udf_label" => "Electricity", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "case get(Enum.at(get(get(applicant(@borrowers, \"Applicant\", 0), :sole_proprietorship_financial_info) || %{}, :sole_proprietorship_other_income_and_expenses) || [], 0) || %{}, :sole_proprietorship_personal_expenses) do nil -> \"\"; personal_expenses -> (Map.from_struct(personal_expenses) |> udf() |> get(\"Groceries\")) || \"\" end", "section" => "unknown", "udf_label" => "Groceries", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "if \"Alcohol\" in (applicant(@borrowers, \"Applicant\", 0) |> udf() |> get(\"Habits of earning members impacting health & finances\") || []), do: \"Yes\", else: \"No\"", "section" => "unknown", "udf_label" => "Habits of earning members impacting health & finances", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "case get(Enum.at(get(get(applicant(@borrowers, \"Applicant\", 0), :sole_proprietorship_financial_info) || %{}, :sole_proprietorship_other_income_and_expenses) || [], 0) || %{}, :sole_proprietorship_personal_expenses) do nil -> \"\"; personal_expenses -> (Map.from_struct(personal_expenses) |> udf() |> get(\"Health Insurance\")) || \"\" end", "section" => "unknown", "udf_label" => "Health Insurance", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "case get(Enum.at(get(get(applicant(@borrowers, \"Applicant\", 0), :sole_proprietorship_financial_info) || %{}, :sole_proprietorship_other_income_and_expenses) || [], 0) || %{}, :sole_proprietorship_personal_expenses) do nil -> \"\"; personal_expenses -> (Map.from_struct(personal_expenses) |> udf() |> get(\"Life Insurance\")) || \"\" end", "section" => "unknown", "udf_label" => "Life Insurance", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> udf() |> get(\"Lifestyle Category\")", "section" => "unknown", "udf_label" => "Lifestyle Category", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> udf() |> get(\"Locality Type\")", "section" => "unknown", "udf_label" => "Locality Type", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "Enum.at(get(applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() || %{}, :sole_proprietorship_banking_analysis_breakdowns) || [], 0) |> case do nil -> \"\"; breakdown -> (Map.from_struct(breakdown) |> udf() |> get(\"Month\")) || \"\" end", "section" => "unknown", "udf_label" => "Month", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0)|> udf() |> get(\"Occupation\")", "section" => "unknown", "udf_label" => "Occupation", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> udf() |> get(\"Personal & Family Info\")", "section" => "unknown", "udf_label" => "Personal & Family Info", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> udf() |> get(\"Type of Structure\")", "section" => "unknown", "udf_label" => "Type of Structure", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "case get(Enum.at(get(get(applicant(@borrowers, \"Applicant\", 0), :sole_proprietorship_financial_info) || %{}, :sole_proprietorship_other_income_and_expenses) || [], 0) || %{}, :sole_proprietorship_personal_expenses) do nil -> \"\"; personal_expenses -> (Map.from_struct(personal_expenses) |> udf() |> get(\"Vehicle Insurance\")) || \"\" end", "section" => "unknown", "udf_label" => "Vehicle Insurance", "field" => "", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> Map.get(:sole_proprietorship_dependent_info, []) |> List.first() || %{}) |> Map.get(:age_in_years)", "section" => "unknown", "udf_label" => "", "field" => "age_in_years", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score)", "section" => "unknown", "udf_label" => "", "field" => "credit_score", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:state)", "section" => "unknown", "udf_label" => "", "field" => "current_address", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "district", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:dob)", "section" => "unknown", "udf_label" => "", "field" => "dob", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:email)", "section" => "unknown", "udf_label" => "", "field" => "email", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:gender)", "section" => "unknown", "udf_label" => "", "field" => "gender", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> Map.get(:sole_proprietorship_dependent_info, []) |> List.first() || %{}) |> Map.get(:is_earning)", "section" => "unknown", "udf_label" => "", "field" => "is_earning", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> Map.get(:sole_proprietorship_dependent_info, []) |> List.first() || %{}) |> Map.get(:is_student)", "section" => "unknown", "udf_label" => "", "field" => "is_student", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:justification_for_overdue_or_dpd)", "section" => "unknown", "udf_label" => "", "field" => "justification_for_overdue_or_dpd", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:lender_name)", "section" => "unknown", "udf_label" => "", "field" => "lender_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:loan_amount) |> case do nil -> \"\"; 0 -> \"\"; amount -> return_amount(amount) end)", "section" => "unknown", "udf_label" => "", "field" => "loan_amount", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:loan_start_date)", "section" => "unknown", "udf_label" => "", "field" => "loan_start_date", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:loan_type)", "section" => "unknown", "udf_label" => "", "field" => "loan_type", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:marital_status)", "section" => "unknown", "udf_label" => "", "field" => "marital_status", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> Map.get(:sole_proprietorship_dependent_info, []) |> List.first() || %{}) |> Map.get(:martial_status)", "section" => "unknown", "udf_label" => "", "field" => "martial_status", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:monthly_obligations) |> case do nil -> \"\"; 0 -> \"\"; amount -> return_amount(amount) end)", "section" => "unknown", "udf_label" => "", "field" => "monthly_obligations", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:months_to_maturity)", "section" => "unknown", "udf_label" => "", "field" => "months_to_maturity", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:name)", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "if applicant(@borrowers, \"Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:obligated_for_foir) == true, do: \"Yes\", else: \"No\"", "section" => "unknown", "udf_label" => "", "field" => "obligated_for_foir", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> Map.get(:sole_proprietorship_dependent_info, []) |> List.first() || %{}) |> Map.get(:occupation)", "section" => "unknown", "udf_label" => "", "field" => "occupation", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> credit_info() |> existing_loans(1) |> get(:outstanding_amount) |> case do nil -> \"\"; 0 -> \"\"; amount -> return_amount(amount) end)", "section" => "unknown", "udf_label" => "", "field" => "outstanding_amount", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:overdue)", "section" => "unknown", "udf_label" => "", "field" => "overdue", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay)", "section" => "unknown", "udf_label" => "", "field" => "period_of_stay", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:permanent_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "permanent_address", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:pincode)", "section" => "unknown", "udf_label" => "", "field" => "pincode", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:relationship_with_applicant)", "section" => "unknown", "udf_label" => "", "field" => "relationship_with_applicant", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Applicant\", 0) |> Map.get(:sole_proprietorship_dependent_info, []) |> List.first() || %{}) |> Map.get(:relationship_with_borrower)", "section" => "unknown", "udf_label" => "", "field" => "relationship_with_borrower", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "Enum.at(get(applicant(@borrowers, \"Applicant\", 0), :sole_proprietorship_financial_info) |> get(:sole_proprietorship_bank_accounts) || [], 0) |> case do nil -> \"\"; bank_account -> Enum.at(get(bank_account, :sole_proprietorship_banking_analysis) || [], 0) |> case do nil -> \"\"; analysis -> Enum.at(get(analysis, :sole_proprietorship_banking_analysis_breakdowns) || [], 0) |> case do nil -> \"\"; breakdown -> get(get(breakdown, :sole_proprietorship_banking_analysis_breakdown_credit) || %{}, :business_credits) |> return_amount() end end end", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_bank_accounts", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score)", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_credit_info", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay)", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_family_info", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "Enum.at(get(applicant(@borrowers, \"Applicant\", 0), :sole_proprietorship_financial_info) |> get(:sole_proprietorship_itr_and_financials) || [], 0) |> case do nil -> \"\"; entry -> Enum.at(Enum.filter(get(entry, :sole_proprietorship_assets) || [], fn asset -> get(asset, :field_1) == \"Immovable Properties\" end), 0) |> case do nil -> \"\"; asset -> get(asset, :name) || \"\" end end", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_itr_and_financials", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:state)", "section" => "unknown", "udf_label" => "", "field" => "state", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> business_info() |> udf() |> get(\"Locality Type\")", "section" => "business_info", "udf_label" => "Locality Type", "field" => "", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> business_info() |> udf() |> get(\"Type of Structure\")", "section" => "business_info", "udf_label" => "Type of Structure", "field" => "", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> get(:bank_name)", "section" => "derived", "udf_label" => "", "field" => "bank_account()", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_age)", "section" => "financial_info", "udf_label" => "", "field" => "account_age", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_holder_name)", "section" => "financial_info", "udf_label" => "", "field" => "account_holder_name", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_number)", "section" => "financial_info", "udf_label" => "", "field" => "account_number", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_type)", "section" => "financial_info", "udf_label" => "", "field" => "account_type", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:average_bank_balance)", "section" => "financial_info", "udf_label" => "", "field" => "average_bank_balance", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> get(:bank_name)", "section" => "financial_info", "udf_label" => "", "field" => "bank_name", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:last_transaction_date)", "section" => "financial_info", "udf_label" => "", "field" => "last_transaction_date", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:sole_proprietorship_hygiene_check) |> get(:no_of_emi_bounces)", "section" => "financial_info", "udf_label" => "", "field" => "no_of_emi_bounces", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:sole_proprietorship_hygiene_check) |> get(:no_of_iw_cheque_returns)", "section" => "financial_info", "udf_label" => "", "field" => "no_of_iw_cheque_returns", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:sole_proprietorship_hygiene_check) |> get(:no_of_emi_bounces)", "section" => "financial_info", "udf_label" => "", "field" => "sole_proprietorship_hygiene_check", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:statement_from)", "section" => "financial_info", "udf_label" => "", "field" => "statement_from", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> get(:statement_to)", "section" => "financial_info", "udf_label" => "", "field" => "statement_to", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> financial_info() |> bank_account() |> banking_analysis() |> udf() |> get(\"Average Bank Credit\")", "section" => "unknown", "udf_label" => "Average Bank Credit", "field" => "", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> udf() |> get(\"Locality Type\")", "section" => "unknown", "udf_label" => "Locality Type", "field" => "", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> udf() |> get(\"Occupation\")", "section" => "unknown", "udf_label" => "Occupation", "field" => "", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> udf() |> get(\"Type of Structure\")", "section" => "unknown", "udf_label" => "Type of Structure", "field" => "", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score)", "section" => "unknown", "udf_label" => "", "field" => "credit_score", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |>get(:current_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "current_address", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |>get(:current_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "district", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:dob)", "section" => "unknown", "udf_label" => "", "field" => "dob", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:email)", "section" => "unknown", "udf_label" => "", "field" => "email", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:gender)", "section" => "unknown", "udf_label" => "", "field" => "gender", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:justification_for_overdue_or_dpd)", "section" => "unknown", "udf_label" => "", "field" => "justification_for_overdue_or_dpd", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:lender_name)", "section" => "unknown", "udf_label" => "", "field" => "lender_name", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Co-Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:loan_amount) |> case do nil -> \"\"; 0 -> \"\"; amount -> return_amount(amount) end)", "section" => "unknown", "udf_label" => "", "field" => "loan_amount", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:loan_start_date)", "section" => "unknown", "udf_label" => "", "field" => "loan_start_date", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:loan_type)", "section" => "unknown", "udf_label" => "", "field" => "loan_type", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:marital_status)", "section" => "unknown", "udf_label" => "", "field" => "marital_status", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Co-Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:monthly_obligations) |> case do nil -> \"\"; 0 -> \"\"; amount -> return_amount(amount) end)", "section" => "unknown", "udf_label" => "", "field" => "monthly_obligations", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:months_to_maturity)", "section" => "unknown", "udf_label" => "", "field" => "months_to_maturity", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:name)", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "if applicant(@borrowers, \"Co-Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:obligated_for_foir) == true, do: \"Yes\", else: \"No\"", "section" => "unknown", "udf_label" => "", "field" => "obligated_for_foir", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "(applicant(@borrowers, \"Co-Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:outstanding_amount) |> case do nil -> \"\"; 0 -> \"\"; amount -> return_amount(amount) end)", "section" => "unknown", "udf_label" => "", "field" => "outstanding_amount", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> credit_info() |> existing_loans(0) |> get(:overdue)", "section" => "unknown", "udf_label" => "", "field" => "overdue", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay)", "section" => "unknown", "udf_label" => "", "field" => "period_of_stay", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |>get(:permanent_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "permanent_address", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |>get(:current_address) |> get(:pincode)", "section" => "unknown", "udf_label" => "", "field" => "pincode", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:relationship_with_applicant)", "section" => "unknown", "udf_label" => "", "field" => "relationship_with_applicant", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score)", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_credit_info", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay)", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_family_info", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> business_info() |> udf() |> get(\"Locality Type\")", "section" => "business_info", "udf_label" => "Locality Type", "field" => "", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> business_info() |> udf() |> get(\"Type of Structure\")", "section" => "business_info", "udf_label" => "Type of Structure", "field" => "", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> get(:bank_name)", "section" => "derived", "udf_label" => "", "field" => "bank_account()", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> get(:account_age)", "section" => "financial_info", "udf_label" => "", "field" => "account_age", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> get(:account_holder_name)", "section" => "financial_info", "udf_label" => "", "field" => "account_holder_name", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> get(:account_number)", "section" => "financial_info", "udf_label" => "", "field" => "account_number", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> get(:account_type)", "section" => "financial_info", "udf_label" => "", "field" => "account_type", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> banking_analysis() |> get(:average_bank_balance)", "section" => "financial_info", "udf_label" => "", "field" => "average_bank_balance", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> get(:bank_name)", "section" => "financial_info", "udf_label" => "", "field" => "bank_name", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> banking_analysis() |> get(:last_transaction_date)", "section" => "financial_info", "udf_label" => "", "field" => "last_transaction_date", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> banking_analysis() |> get(:sole_proprietorship_hygiene_check) |> get(:no_of_emi_bounces)", "section" => "financial_info", "udf_label" => "", "field" => "no_of_emi_bounces", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> banking_analysis() |> get(:sole_proprietorship_hygiene_check) |> get(:no_of_iw_cheque_returns)", "section" => "financial_info", "udf_label" => "", "field" => "no_of_iw_cheque_returns", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> banking_analysis() |> get(:sole_proprietorship_hygiene_check) |> get(:no_of_emi_bounces)", "section" => "financial_info", "udf_label" => "", "field" => "sole_proprietorship_hygiene_check", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> banking_analysis() |> get(:statement_from)", "section" => "financial_info", "udf_label" => "", "field" => "statement_from", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> banking_analysis() |> get(:statement_to)", "section" => "financial_info", "udf_label" => "", "field" => "statement_to", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> financial_info() |> bank_account() |> banking_analysis() |> udf() |> get(\"Average Bank Credit\")", "section" => "unknown", "udf_label" => "Average Bank Credit", "field" => "", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> udf() |> get(\"Locality Type\")", "section" => "unknown", "udf_label" => "Locality Type", "field" => "", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> udf() |> get(\"Occupation\")", "section" => "unknown", "udf_label" => "Occupation", "field" => "", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> udf() |> get(\"Type of Structure\")", "section" => "unknown", "udf_label" => "Type of Structure", "field" => "", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score)", "section" => "unknown", "udf_label" => "", "field" => "credit_score", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |>get(:current_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "current_address", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |>get(:current_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "district", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:dob)", "section" => "unknown", "udf_label" => "", "field" => "dob", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:email)", "section" => "unknown", "udf_label" => "", "field" => "email", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:gender)", "section" => "unknown", "udf_label" => "", "field" => "gender", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> credit_info() |> existing_loans(0) |> get(:justification_for_overdue_or_dpd)", "section" => "unknown", "udf_label" => "", "field" => "justification_for_overdue_or_dpd", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> credit_info() |> existing_loans(0) |> get(:lender_name)", "section" => "unknown", "udf_label" => "", "field" => "lender_name", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "(applicant(@borrowers, \"Co-Applicant\", 1) |> credit_info() |> existing_loans(0) |> get(:loan_amount) |> case do nil -> \"\"; 0 -> \"\"; amount -> return_amount(amount) end)", "section" => "unknown", "udf_label" => "", "field" => "loan_amount", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> credit_info() |> existing_loans(0) |> get(:loan_start_date)", "section" => "unknown", "udf_label" => "", "field" => "loan_start_date", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> credit_info() |> existing_loans(0) |> get(:loan_type)", "section" => "unknown", "udf_label" => "", "field" => "loan_type", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:marital_status)", "section" => "unknown", "udf_label" => "", "field" => "marital_status", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "(applicant(@borrowers, \"Co-Applicant\", 1) |> credit_info() |> existing_loans(0) |> get(:monthly_obligations) |> case do nil -> \"\"; 0 -> \"\"; amount -> return_amount(amount) end)", "section" => "unknown", "udf_label" => "", "field" => "monthly_obligations", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> credit_info() |> existing_loans(0) |> get(:months_to_maturity)", "section" => "unknown", "udf_label" => "", "field" => "months_to_maturity", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:name)", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "if applicant(@borrowers, \"Co-Applicant\", 1) |> credit_info() |> existing_loans(0) |> get(:obligated_for_foir) == true, do: \"Yes\", else: \"No\"", "section" => "unknown", "udf_label" => "", "field" => "obligated_for_foir", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "(applicant(@borrowers, \"Co-Applicant\", 1) |> credit_info() |> existing_loans(0) |> get(:outstanding_amount) |> case do nil -> \"\"; 0 -> \"\"; amount -> return_amount(amount) end)", "section" => "unknown", "udf_label" => "", "field" => "outstanding_amount", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> credit_info() |> existing_loans(0) |> get(:overdue)", "section" => "unknown", "udf_label" => "", "field" => "overdue", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay)", "section" => "unknown", "udf_label" => "", "field" => "period_of_stay", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |>get(:permanent_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "permanent_address", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |>get(:current_address) |> get(:pincode)", "section" => "unknown", "udf_label" => "", "field" => "pincode", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:relationship_with_applicant)", "section" => "unknown", "udf_label" => "", "field" => "relationship_with_applicant", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score)", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_credit_info", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 1) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay)", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_family_info", "role" => "Co-Applicant", "index" => 1.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> business_info() |> udf() |> get(\"Locality Type\")", "section" => "business_info", "udf_label" => "Locality Type", "field" => "", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> business_info() |> udf() |> get(\"Type of Structure\")", "section" => "business_info", "udf_label" => "Type of Structure", "field" => "", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> udf() |> get(\"Locality Type\")", "section" => "unknown", "udf_label" => "Locality Type", "field" => "", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> udf() |> get(\"Occupation\")", "section" => "unknown", "udf_label" => "Occupation", "field" => "", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> udf() |> get(\"Type of Structure\")", "section" => "unknown", "udf_label" => "Type of Structure", "field" => "", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score)", "section" => "unknown", "udf_label" => "", "field" => "credit_score", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |>get(:current_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "current_address", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |>get(:current_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "district", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> get(:dob)", "section" => "unknown", "udf_label" => "", "field" => "dob", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> get(:gender)", "section" => "unknown", "udf_label" => "", "field" => "gender", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> credit_info() |> existing_loans(0) |> get(:justification_for_overdue_or_dpd)", "section" => "unknown", "udf_label" => "", "field" => "justification_for_overdue_or_dpd", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> credit_info() |> existing_loans(0) |> get(:lender_name)", "section" => "unknown", "udf_label" => "", "field" => "lender_name", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "(applicant(@borrowers, \"Co-Applicant\", 2) |> credit_info() |> existing_loans(0) |> get(:loan_amount) |> case do nil -> \"\"; 0 -> \"\"; amount -> return_amount(amount) end)", "section" => "unknown", "udf_label" => "", "field" => "loan_amount", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> credit_info() |> existing_loans(0) |> get(:loan_start_date)", "section" => "unknown", "udf_label" => "", "field" => "loan_start_date", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> credit_info() |> existing_loans(0) |> get(:loan_type)", "section" => "unknown", "udf_label" => "", "field" => "loan_type", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> get(:marital_status)", "section" => "unknown", "udf_label" => "", "field" => "marital_status", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "(applicant(@borrowers, \"Co-Applicant\", 2) |> credit_info() |> existing_loans(0) |> get(:monthly_obligations) |> case do nil -> \"\"; 0 -> \"\"; amount -> return_amount(amount) end)", "section" => "unknown", "udf_label" => "", "field" => "monthly_obligations", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> credit_info() |> existing_loans(0) |> get(:months_to_maturity)", "section" => "unknown", "udf_label" => "", "field" => "months_to_maturity", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> get(:name)", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "if applicant(@borrowers, \"Co-Applicant\", 2) |> credit_info() |> existing_loans(0) |> get(:obligated_for_foir) == true, do: \"Yes\", else: \"No\"", "section" => "unknown", "udf_label" => "", "field" => "obligated_for_foir", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "(applicant(@borrowers, \"Co-Applicant\", 2) |> credit_info() |> existing_loans(0) |> get(:outstanding_amount) |> case do nil -> \"\"; 0 -> \"\"; amount -> return_amount(amount) end)", "section" => "unknown", "udf_label" => "", "field" => "outstanding_amount", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> credit_info() |> existing_loans(0) |> get(:overdue)", "section" => "unknown", "udf_label" => "", "field" => "overdue", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay)", "section" => "unknown", "udf_label" => "", "field" => "period_of_stay", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |>get(:permanent_address) |> get(:district)", "section" => "unknown", "udf_label" => "", "field" => "permanent_address", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |>get(:current_address) |> get(:pincode)", "section" => "unknown", "udf_label" => "", "field" => "pincode", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> get(:relationship_with_applicant)", "section" => "unknown", "udf_label" => "", "field" => "relationship_with_applicant", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> get(:sole_proprietorship_credit_info) |> first() |> get(:credit_score)", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_credit_info", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 2) |> get(:sole_proprietorship_family_info) |> get(:period_of_stay)", "section" => "unknown", "udf_label" => "", "field" => "sole_proprietorship_family_info", "role" => "Co-Applicant", "index" => 2.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> udf() |> get(\"Product\")", "section" => "loan_requirement", "udf_label" => "Product", "field" => "", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_amount, %{amount: 0}) |> return_amount()", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_amount", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_interest)", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_interest", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_tenure)", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_tenure", "role" => "application", "index" => 0.0},
    %{"placeholder" => "Map.get(@application, :loan_requirement, %{}) |> Map.get(:end_use)", "section" => "loan_requirement", "udf_label" => "", "field" => "end_use", "role" => "application", "index" => 0.0}
  ],
  "Loan Docs.docx" => [
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> get(:business_name)", "section" => "business_info", "udf_label" => "", "field" => "business_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_number)", "section" => "derived", "udf_label" => "", "field" => "bank_account()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> business_info() |> Map.get(:sole_proprietorship_office_address, []) |> List.first() |> flatten_address()", "section" => "derived", "udf_label" => "", "field" => "flatten_address()", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_holder_name)", "section" => "financial_info", "udf_label" => "", "field" => "account_holder_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:account_number)", "section" => "financial_info", "udf_label" => "", "field" => "account_number", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:bank_name)", "section" => "financial_info", "udf_label" => "", "field" => "bank_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:branch_name)", "section" => "financial_info", "udf_label" => "", "field" => "branch_name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> bank_account() |> get(:ifsc_code)", "section" => "financial_info", "udf_label" => "", "field" => "ifsc_code", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> financial_info() |> Map.get(:sole_proprietorship_bank_accounts) |> Enum.find(& &1.repayment_account) |> then(&\"\#{&1.account_type} with \#{&1.bank_name} (A/C No. \#{&1.account_number})\")", "section" => "financial_info", "udf_label" => "", "field" => "sole_proprietorship_bank_accounts", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:city)", "section" => "unknown", "udf_label" => "", "field" => "city", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:city)", "section" => "unknown", "udf_label" => "", "field" => "current_address", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:email)", "section" => "unknown", "udf_label" => "", "field" => "email", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:mobile_number)", "section" => "unknown", "udf_label" => "", "field" => "mobile_number", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |> get(:name)", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Applicant\", 0) |>get(:current_address) |> get(:state)", "section" => "unknown", "udf_label" => "", "field" => "state", "role" => "Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> current_address()", "section" => "derived", "udf_label" => "", "field" => "current_address()", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "applicant(@borrowers, \"Co-Applicant\", 0) |> get(:name)", "section" => "unknown", "udf_label" => "", "field" => "name", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "@borrowers |> Enum.find(fn b -> Map.get(b.udfd, \"Nominee**\") == \"true\" end) |> then(fn b -> if b, do: b.relationship_with_applicant, else: applicant(@borrowers, \"Co-Applicant\", 0) |> get(:relationship_with_applicant) end)", "section" => "unknown", "udf_label" => "", "field" => "relationship_with_applicant", "role" => "Co-Applicant", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :disbursal_details, []) || []) |> List.first() |> Map.get(:deductions) |> return_amount()", "section" => "disbursal_details", "udf_label" => "", "field" => "deductions", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :disbursal_details, []) || []) |> List.first() |> Map.get(:disbursal_amount) |> return_amount()", "section" => "disbursal_details", "udf_label" => "", "field" => "disbursal_amount", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> udf() |> get(\"Loan Amount in Words*\")", "section" => "loan_requirement", "udf_label" => "Loan Amount in Words*", "field" => "", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> udf() |> get(\"SAMFIN ARN Date\")", "section" => "loan_requirement", "udf_label" => "SAMFIN ARN Date", "field" => "", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:affordable_emi)", "section" => "loan_requirement", "udf_label" => "", "field" => "affordable_emi", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_amount, %{amount: 0}) |> return_amount()", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_amount", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_interest)", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_interest", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :loan_requirement, %{}) || %{}) |> Map.get(:applied_loan_tenure)", "section" => "loan_requirement", "udf_label" => "", "field" => "applied_loan_tenure", "role" => "application", "index" => 0.0},
    %{"placeholder" => "Map.get(@application,  :id)", "section" => "root", "udf_label" => "", "field" => "id", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get(\"PG stamp Ref. No*\")", "section" => "sanction_details", "udf_label" => "PG stamp Ref. No*", "field" => "", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get(\"Stamp Paper Ref. No*\")", "section" => "sanction_details", "udf_label" => "Stamp Paper Ref. No*", "field" => "", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get(\"Total Amount to be paid by Borrower*\")", "section" => "sanction_details", "udf_label" => "Total Amount to be paid by Borrower*", "field" => "", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :sanction_details, %{}) || %{}) |> udf() |> get(\"Total Interest Amount*\")", "section" => "sanction_details", "udf_label" => "Total Interest Amount*", "field" => "", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :sanction_details, %{}) || %{}) |> Map.get(:annualized_percentage_rate)", "section" => "sanction_details", "udf_label" => "", "field" => "annualized_percentage_rate", "role" => "application", "index" => 0.0},
    %{"placeholder" => "(Map.get(@application, :sanction_details, %{}) || %{}) |> Map.get(:tenure)", "section" => "sanction_details", "udf_label" => "", "field" => "tenure", "role" => "application", "index" => 0.0},
    %{"placeholder" => "@borrowers |> Enum.find(fn b -> Map.get(b.udfd, \"Nominee**\") == \"true\" end) |> then(fn b -> if b, do: b.relationship_with_applicant, else: applicant(@borrowers, \"Co-Applicant\", 0) |> get(:relationship_with_applicant) end)", "section" => "udfd", "udf_label" => "Nominee**", "field" => "", "role" => "borrower_any", "index" => 0.0}
  ]
}

# NOTE: The above documents_map includes complete field mappings for all 8 documents from the CSV file.
# All documents have been populated with their respective field mappings.

# Format missing fields by section
format_missing_fields_by_section = fn missing_fields_list, borrowers_list ->
  clean_text = fn txt ->
    txt
    |> to_string()
    |> String.replace("_", " ")
    |> String.replace(~r/[\*\_\(\)]/, "")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  grouped = Enum.group_by(missing_fields_list, fn field_meta ->
    Map.get(field_meta, "section", "unknown") || Map.get(field_meta, :section, "unknown")
  end)

  # Preserve section order as encountered in missing_fields_list
  section_order =
    Enum.reduce(missing_fields_list, [], fn field_meta, acc ->
      section = Map.get(field_meta, "section", "unknown") || Map.get(field_meta, :section, "unknown")
      if Enum.member?(acc, section), do: acc, else: acc ++ [section]
    end)

  section_blocks =
    Enum.map(section_order, fn section_key ->
      fields = Map.get(grouped, section_key, [])
      section_name = format_section_name.(section_key) |> clean_text.()

      field_line =
        fields
        |> Enum.map(fn field_meta ->
          get_field_label_with_applicant.(field_meta, borrowers_list) |> clean_text.()
        end)
        |> Enum.join(", ")

      "• " <> section_name <> ": " <> field_line
    end)

  actions_text =
    section_blocks
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n")

  action_forms_text =
    section_order
    |> Enum.map(fn section_key ->
      section_name = format_section_name.(section_key) |> clean_text.()
      "• " <> section_name
    end)
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n")

  {actions_text, action_forms_text}
end

# Initialize result accumulator
document_validation_results = []

# Process each document
document_validation_results = Enum.reduce(documents_map, document_validation_results, fn {doc_filename, fields}, acc ->
  doc_display_name = get_document_display_name.(doc_filename)

  # Skip documents with no fields defined
  if length(fields) == 0 do
    acc
  else
    # Collect missing fields for this document
    missing_fields = Enum.reduce(fields, [], fn field_meta, missing_acc ->
    role = Map.get(field_meta, "role", "") || Map.get(field_meta, :role, "")
    index = Map.get(field_meta, "index", 0.0) || Map.get(field_meta, :index, 0.0)
    placeholder_expr = Map.get(field_meta, "placeholder", "") || Map.get(field_meta, :placeholder, "")

    # Check if field is conditionally required (Co-Applicant fields)
    should_check = cond do
      # Co-Applicant fields - only check if co-applicant exists at that index
      role == "Co-Applicant" ->
        index_int = if is_float(index), do: trunc(index), else: index
        length(co_applicants) > index_int
      # Always check other fields
      true -> true
    end

    if should_check and placeholder_expr != "" do
      # Evaluate placeholder
      result = evaluate_placeholder.(placeholder_expr, field_meta)

      # Check if filled
      if not is_field_filled.(result) do
        missing_acc ++ [field_meta]
      else
        missing_acc
      end
    else
      missing_acc
    end
  end)

    # Generate result entry
    result_entry = if length(missing_fields) == 0 do
      [doc_display_name, "All Fields Filled - Ready for Download", ["badge-success", "Pass"], "None", "All Sections Complete"]
    else
      missing_count = length(missing_fields)
      # Use sole_proprietorships as the source for applicant data (borrowers might be empty)
      {actions_text, action_forms_text} = format_missing_fields_by_section.(missing_fields, sole_proprietorships)
      section_text =
        case action_forms_text do
          "" -> "Document Validation"
          txt -> txt
        end

      [doc_display_name, "Missing #{missing_count} Fields", ["badge-warning", "Deviation"], actions_text, section_text]
    end

    acc ++ [result_entry]
  end
end)

# Generate summary table
summary_title = ["Document", "Status", "Result", "Actions/Next Steps", "Section"]
info = summary(info, "DOCUMENT VALIDATION", :table, [summary_title | document_validation_results])

# Check if any document has missing fields (Deviation status)
has_deviations = Enum.any?(document_validation_results, fn [_, _, status, _, _] ->
  case status do
    ["badge-warning", "Deviation"] -> true
    _ -> false
  end
end)

# Mark the check as passed or failed
info = if has_deviations,
  do: check(info, "DOCUMENT VALIDATION", :failed),
  else: check(info, "DOCUMENT VALIDATION", :passed)

info
