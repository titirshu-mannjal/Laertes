# cKers L5 Electric Three-Wheeler Loan – Eligible Vehicle Cost and LTV BRE rules
# Eligible Vehicle Cost = Ex-showroom + Insurance + RTO + Battery +
#                         Accessories + Other Charges − Subsidy
# LTV = loan_amount / eligible_vehicle_cost.
# LTV Threshold: IF LTV > max_allowed → Reject.

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
# Float.round/2 requires a float; coerce number to float then round
round_f = fn n, d -> (n * 1.0) |> Float.round(d) end

# Converts money struct to amount value (paise → rupees)
return_amount = fn x ->
  case x do
    nil -> 0
    %{amount: val} when is_number(val) -> val / 100
    %{amount: val} when is_nil(val) -> 0
    _ -> 0
  end
end

# Parse numeric string (e.g. "500000" or "5,00,000") to float
parse_amount = fn v ->
  case v do
    nil -> 0.0
    "" -> 0.0
    n when is_number(n) -> n * 1.0
    s when is_binary(s) ->
      cleaned = String.replace(s, ~r/[,]/, "") |> String.trim()
      case Float.parse(cleaned) do
        {num, _} -> num
        :error -> 0.0
      end
    _ -> 0.0
  end
end

# Upload form for the Banking Overview action row.
sole_prop_bank_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)

        financial_info =
          (Map.get(sp, :sole_proprietorship_financial_info) ||
             Map.get(sp, "sole_proprietorship_financial_info") ||
             [])
          |> List.wrap()
          |> List.first()

        financial_info_id =
          financial_info && (Map.get(financial_info, :id) || Map.get(financial_info, "id"))

        bank_accounts =
          (financial_info &&
             (Map.get(financial_info, :sole_proprietorship_bank_accounts) ||
                Map.get(financial_info, "sole_proprietorship_bank_accounts"))) ||
            []
          |> List.wrap()

        table_form = [
          "table_form",
          %{
            title: "Bank Accounts",
            records: bank_accounts,
            row_id: &(Map.get(&1, :id) || Map.get(&1, "id") || System.unique_integer([:positive])),
            columns: [
              %{label: "Bank", render: &(Map.get(&1, :bank_name) || Map.get(&1, "bank_name") || "-")},
              %{label: "Account Number", render: &(Map.get(&1, :account_number) || Map.get(&1, "account_number") || "-")},
              %{label: "Type", render: &(Map.get(&1, :account_type) || Map.get(&1, "account_type") || "-")},
              %{label: "Repayment?", render: fn record -> if(Map.get(record, :repayment_account) || Map.get(record, "repayment_account"), do: "Yes", else: "No") end},
              AttachmentHelpers.column("sole_proprietorship_bank_accounts")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.FormComponent,
                inner_id: "bank-account-" <> tab_id,
                layout_key: "sole_proprietorship_bank_accounts",
                module_assigns: %{
                  sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                  sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                  sole_proprietorship_financial_info_id: financial_info_id
                }
              ],
              on_new: fn _ctx ->
                %{
                  action: :new,
                  module_assigns: %{
                    sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                    sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name"),
                    sole_proprietorship_financial_info_id: financial_info_id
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
                    sole_proprietorship_bank_account: record
                  }
                }
              end
            }
          }
        ]

        ["bank-accounts-" <> tab_id, ["text", Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"], ["multi", [table_form]]]
      end)

    [["sole-prop-bank", ["text", "Banking Information"], ["tabs", tabs]]]
  end
end

sole_prop_bank_info_encoded = sole_prop_bank_info_ast |> Macro.to_string() |> Base.encode64()

# Upload form for the Credit Analysis action row.
sole_prop_credit_info_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    tabs =
      sole_props
      |> Enum.map(fn sp ->
        sp_id = Map.get(sp, :id) || Map.get(sp, "id") || :new
        tab_id = to_string(sp_id)

        credit_infos =
          (Map.get(sp, :sole_proprietorship_credit_info) ||
             Map.get(sp, "sole_proprietorship_credit_info") ||
             [])
          |> List.wrap()

        table_form = [
          "table_form",
          %{
            title: "Credit Information",
            records: credit_infos,
            row_id: &(Map.get(&1, :id) || Map.get(&1, "id") || System.unique_integer([:positive])),
            columns: [
              %{label: "Bureau", render: &(Map.get(&1, :credit_bureau) || Map.get(&1, "credit_bureau") || "-")},
              %{label: "Score", render: &(Map.get(&1, :credit_score) || Map.get(&1, "credit_score") || "-")},
              %{label: "Consent", render: &(Map.get(&1, :consent_type) || Map.get(&1, "consent_type") || "-")},
              AttachmentHelpers.column("sole_proprietorship_credit_info")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.SoleProprietorship.CreditInfoLive.FormComponent,
                inner_id: "credit-info-" <> tab_id,
                layout_key: "sole_proprietorship_credit_info",
                module_assigns: %{
                  sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"),
                  sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name")
                }
              ],
              on_new: fn _ctx ->
                %{action: :new, module_assigns: %{sole_proprietorship_id: Map.get(sp, :id) || Map.get(sp, "id"), sole_proprietorship_name: Map.get(sp, :name) || Map.get(sp, "name")}}
              end,
              on_edit: fn record, _ctx ->
                %{action: :edit, module_assigns: %{credit_info: record}}
              end
            }
          }
        ]

        ["credit-info-" <> tab_id, ["text", Map.get(sp, :name) || Map.get(sp, "name") || "Sole Proprietor"], ["multi", [table_form]]]
      end)

    [["sole-prop-credit", ["text", "Credit Information"], ["tabs", tabs]]]
  end
end

sole_prop_credit_info_encoded = sole_prop_credit_info_ast |> Macro.to_string() |> Base.encode64()

# Upload form for the Demographics action row.
create_sole_prop_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers

    sole_props = Map.get(application, :sole_proprietorships, []) || []

    table_form = [
      "table_form",
      %{
        title: "Sole Proprietorships",
        records: sole_props,
        row_id: fn record ->
          Map.get(record, :id) || Map.get(record, "id") ||
            Map.get(record, :uuid) || Map.get(record, "uuid") ||
            to_string(System.unique_integer([:positive]))
        end,
        columns: [
          %{label: "Name (Applicant Type)", render: fn record ->
            name = Map.get(record, :name) || Map.get(record, "name") || "-"
            applicant_type = Map.get(record, :applicant_type) || Map.get(record, "applicant_type")
            if applicant_type in [nil, ""], do: name, else: "#{name} (#{applicant_type})"
          end},
          %{label: "Mobile", render: &(Map.get(&1, :mobile_number) || Map.get(&1, "mobile_number") || "-")},
          %{label: "Gender", render: &(Map.get(&1, :gender) || Map.get(&1, "gender") || "-")},
          %{label: "Relationship", render: &(Map.get(&1, :relationship_with_applicant) || Map.get(&1, "relationship_with_applicant") || "-")},
          AttachmentHelpers.column("sole_proprietorships")
        ],
        form: %{
          action_form: [
            target_module: DashWeb.SoleProprietorship.SoleProprietorshipLive.FormComponent,
            inner_id: "sole-proprietorship-" <> to_string(Map.get(application, :id) || Map.get(application, "id") || :new),
            layout_key: "sole_proprietorships",
            module_assigns: %{application_id: Map.get(application, :id) || Map.get(application, "id")}
          ],
          on_new: fn _ctx ->
            %{action: :new, module_assigns: %{application_id: Map.get(application, :id) || Map.get(application, "id")}}
          end,
          on_edit: fn record, _ctx ->
            %{action: :edit, module_assigns: %{application_id: Map.get(application, :id) || Map.get(application, "id"), sole_proprietorship: record}}
          end
        }
      }
    ]

    [["create-sp", ["text", "Manage Applicants"], ["multi", [table_form]]]]
  end
end

create_sole_prop_encoded = create_sole_prop_ast |> Macro.to_string() |> Base.encode64()
summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"]

# ---------------------------------------------------------------------------
# Inputs
# ---------------------------------------------------------------------------
# Loan amount comes from loan_requirement; approved vehicle-price inputs come from vehicle_info.
application = info.application || %{}
sole_props = (Map.get(application, :sole_proprietorships) || Map.get(application, "sole_proprietorships") || []) |> List.wrap()

# ---------------------------------------------------------------------------
# Demographics checks
# ---------------------------------------------------------------------------
immediate_family = ["Parent", "Child", "Spouse", "Sibling", "Mother", "Father", "Son", "Daughter", "Wife", "Husband", "Brother", "Sister"]
applicants = Enum.filter(sole_props, fn sp -> (Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")) == "Applicant" end)
co_applicants = Enum.filter(sole_props, fn sp -> (Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type")) == "Co-Applicant" end)
has_female = Enum.any?(sole_props, fn sp -> (Map.get(sp, :gender) || Map.get(sp, "gender")) == "Female" end)
valid_relationship = Enum.any?(co_applicants, fn sp ->
  (Map.get(sp, :relationship_with_applicant) || Map.get(sp, "relationship_with_applicant")) in immediate_family
end)

gender_coapplicant_row =
  cond do
    co_applicants != [] and has_female and valid_relationship ->
      ["Gender & Co-Applicant", "All Requirements Met", ["badge-success", "Pass"], "Female applicant and valid co-applicant relationship verified", "Co-Applicant Required Section"]
    co_applicants == [] ->
      ["Gender & Co-Applicant", "Missing Co-Applicant", ["badge-warning", "Deviation"], "Co-applicant is mandatory", "Co-Applicant Required Section"]
    not has_female ->
      ["Gender & Co-Applicant", "No Female Applicant", ["badge-warning", "Deviation"], "At least one female applicant/co-applicant required", "Co-Applicant Required Section"]
    true ->
      ["Gender & Co-Applicant", "Invalid Co-Applicant Relationship", ["badge-warning", "Deviation"], "Co-applicant must be an immediate family member", "Co-Applicant Required Section"]
  end

age_in_years = fn dob ->
  case dob do
    %Date{} = date -> trunc(Date.diff(Date.utc_today(), date) / 365.25)
    value when is_binary(value) ->
      case Date.from_iso8601(value) do
        {:ok, date} -> trunc(Date.diff(Date.utc_today(), date) / 365.25)
        _ -> nil
      end
    _ -> nil
  end
end

demographics_rows =
  sole_props
  |> Enum.reduce([gender_coapplicant_row], fn sp, rows ->
    name = Map.get(sp, :name) || Map.get(sp, "name") || "Applicant"
    applicant_type = Map.get(sp, :applicant_type) || Map.get(sp, "applicant_type") || ""
    kyc_records = (Map.get(sp, :sole_proprietorship_kyc_info) || Map.get(sp, "sole_proprietorship_kyc_info") || []) |> List.wrap()

    verified_document? = fn document_types ->
      Enum.any?(kyc_records, fn record ->
        (Map.get(record, :document_type) || Map.get(record, "document_type")) in document_types and
          (Map.get(record, :verification_status) || Map.get(record, "verification_status")) == "Yes"
      end)
    end

    ownership_verified = verified_document?.(["Electricity Bill", "Water Bill", "Gas Bill", "Property Tax Receipt", "telephone bill", "certificate from governing body"])
    pan_verified = verified_document?.(["PAN"])
    aadhaar_verified = verified_document?.(["Aadhaar", "Aadhar"])
    form60_verified = verified_document?.(["Form 60"])
    voter_id_verified = verified_document?.(["Voter ID", "Voter Id", "VoterID"])
    driving_license_verified = verified_document?.(["Driving License", "Driving Licence"])
    has_address = Enum.any?([:current_address, :permanent_address, :address_line_1, :address], fn key ->
      Map.get(sp, key) not in [nil, ""] or Map.get(sp, Atom.to_string(key)) not in [nil, ""]
    end)
    identity_verified = has_address and ((pan_verified and aadhaar_verified) or (form60_verified and voter_id_verified and aadhaar_verified))
    dob = Map.get(sp, :dob) || Map.get(sp, "dob") || Map.get(sp, :date_of_birth) || Map.get(sp, "date_of_birth")
    age = age_in_years.(dob)
    age_valid = (applicant_type == "Applicant" and age in 21..60) or (applicant_type in ["Co-Applicant", "Guarantor"] and age in 18..70)

    rows ++ [
      ["Resi Ownership", if(ownership_verified, do: "Ownership Proof Verified - #{name}", else: "Missing Ownership Proof - #{name}"), if(ownership_verified, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(ownership_verified, do: "Residence ownership proof verified", else: "Capture a verified residence-ownership proof"), "Negative/Caution Profiles Section & Business & Reference Section"],
      ["Identity & Address Proof", if(identity_verified, do: "#{name} - ID & Address Proof Verified", else: "#{name} - Missing or Incorrect Proof"), if(identity_verified, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(identity_verified, do: "None", else: "Required: (PAN + Aadhaar) OR (Form 60 + Voter ID + Aadhaar) + Address"), "KYC Policy Section"],
      ["Driving License", if(driving_license_verified, do: "#{name} - Driving License Verified", else: "#{name} - Driving License Missing or Unverified"), if(driving_license_verified, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(driving_license_verified, do: "None", else: "Capture and verify a Driving License in KYC"), "KYC Policy Section"],
      ["Age Validation", if(age_valid, do: "Age Verified", else: if(is_nil(age), do: "Age Data Not Present", else: "Age Not Within Required Range")), if(age_valid, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]), if(age_valid, do: "None", else: "Applicant: 21-60 years; Co-Applicant/Guarantor: 18-70 years"), "Age Validation Section"]
    ]
  end)

demographics_rows =
  demographics_rows ++
    [["Manage Applicants", "Add/Edit Sole Proprietorships", ["badge-info", "Action"], ["form", "Upload", create_sole_prop_encoded], "Demographics Section"]]

info = summary(info, "DEMOGRAPHICS", :table, [summary_title | demographics_rows])

loan_requirement = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") || %{}
lr = case loan_requirement do
  nil -> %{}
  [] -> %{}
  [h | _] when is_map(h) -> h
  m when is_map(m) -> m
  _ -> %{}
end

loan_amount_rupees = (Map.get(lr, :applied_loan_amount) || Map.get(lr, "applied_loan_amount") || %{}) |> return_amount.()
vehicle_info = Map.get(application, :vehicle_info) || Map.get(application, "vehicle_info") || %{}
vehicle = if is_list(vehicle_info), do: List.first(vehicle_info) || %{}, else: vehicle_info
udfd = Map.get(vehicle, :udfd) || Map.get(vehicle, "udfd") || %{}

ex_showroom_price = parse_amount.(Map.get(udfd, "Ex-Showroom Price (₹)"))
insurance_premium = parse_amount.(Map.get(udfd, "Insurance Premium (₹)"))
rto_charges = parse_amount.(Map.get(udfd, "RTO Charges (₹)"))
battery_cost = parse_amount.(Map.get(udfd, "Battery Cost (₹)"))
approved_accessories = parse_amount.(Map.get(udfd, "Approved Accessories (₹)"))
other_approved_charges = parse_amount.(Map.get(udfd, "Other Approved Charges (₹)"))
subsidy_amount = parse_amount.(Map.get(udfd, "Subsidy Amount (₹)"))

eligible_vehicle_cost =
  max(
    ex_showroom_price +
      insurance_premium +
      rto_charges +
      battery_cost +
      approved_accessories +
      other_approved_charges -
      subsidy_amount,
    0.0
  )

info = summary(info, "Eligible Vehicle Cost", :list, [
  %{key: "Formula", value: "Ex-showroom + Insurance + RTO + Battery + Accessories + Other Charges − Subsidy"},
  %{key: "Ex-showroom Price (₹)", value: round_f.(ex_showroom_price, 2)},
  %{key: "Insurance Premium (₹)", value: round_f.(insurance_premium, 2)},
  %{key: "RTO Charges (₹)", value: round_f.(rto_charges, 2)},
  %{key: "Battery Cost (₹)", value: round_f.(battery_cost, 2)},
  %{key: "Approved Accessories (₹)", value: round_f.(approved_accessories, 2)},
  %{key: "Other Approved Charges (₹)", value: round_f.(other_approved_charges, 2)},
  %{key: "Subsidy Amount (₹)", value: round_f.(subsidy_amount, 2)},
  %{key: "Eligible Vehicle Cost (₹)", value: round_f.(eligible_vehicle_cost, 2)}
])

info =
  if eligible_vehicle_cost > 0,
    do: check(info, "Eligible Vehicle Cost", :passed),
    else: check(info, "Eligible Vehicle Cost", :failed)

max_allowed_ltv = 0.85
ltv_ratio = if eligible_vehicle_cost in [0, 0.0], do: 0.0, else: loan_amount_rupees / eligible_vehicle_cost
ltv_pct = round_f.(ltv_ratio * 100, 2)

info = summary(info, "LTV Calculation", :list, [
  %{key: "Description", value: "System computes LTV using Eligible Vehicle Cost."},
  %{key: "Loan Amount (₹)", value: round_f.(loan_amount_rupees, 2)},
  %{key: "Eligible Vehicle Cost (₹)", value: round_f.(eligible_vehicle_cost, 2)},
  %{key: "Formula", value: "LTV = loan_amount / eligible_vehicle_cost"},
  %{key: "LTV (ratio)", value: round_f.(ltv_ratio, 4)},
  %{key: "LTV (%)", value: ltv_pct}
])

info = if eligible_vehicle_cost in [0, 0.0],
  do: check(info, "LTV Calculation", :failed),
  else: check(info, "LTV Calculation", :passed)

# ---------------------------------------------------------------------------
# Rule 2: LTV Threshold Check — IF LTV > max_allowed → Reject
# ---------------------------------------------------------------------------
ltv_within_limit = eligible_vehicle_cost not in [0, 0.0] and ltv_ratio <= max_allowed_ltv
ltv_threshold_status = if ltv_within_limit, do: "Pass", else: "Reject"

info = summary(info, "LTV Threshold Check", :list, [
  %{key: "Description", value: "System checks if LTV within program limits."},
  %{key: "LTV (%)", value: ltv_pct},
  %{key: "Max Allowed LTV (%)", value: round_f.(max_allowed_ltv * 100, 2)},
  %{key: "Rule", value: "IF LTV > max_allowed → Reject"},
  %{key: "Status", value: ltv_threshold_status},
  %{key: "Result", value: if(ltv_within_limit, do: "Within limit", else: "Reject")}
])

info = if ltv_within_limit,
  do: check(info, "LTV Threshold Check", :passed),
  else: check(info, "LTV Threshold Check", :failed)

info



# Two-Wheeler Loan – EMI Calculation BRE rule
# Stage: Credit & Income Assessment
# Task: EMI Calculation
# Maker: System | Checker: Bank
# Purpose: Compute EMI for proposed loan amount before FOIR calculation.
#
# Rule Name: EMI Calculation
# Rule Trigger Stage: Credit & Income Assessment (task: emi_calculation**)
#
# EMI Formula: EMI = P × r × (1+r)^n / ((1+r)^n − 1)
#   P = Loan Amount (Principal)
#   r = Monthly Interest Rate = (Annual Interest Rate / 12 / 100)
#   n = Loan Tenure in Months
#
# Output: Calculated EMI (rounded to 2 decimal places)

# ---------------------------------------------------------------------------
# Input Parameters (from loan_requirement)
# ---------------------------------------------------------------------------
# - applied_loan_amount  (P)  : Principal in rupees (Money struct or number)
# - applied_loan_interest     : Annual interest rate (e.g. 12 for 12%)
# - applied_loan_tenure       : Tenure in months (n)

# ---------------------------------------------------------------------------
# Validation Rules
# ---------------------------------------------------------------------------
# 1. Loan amount (P) must be greater than zero.
# 2. Tenure (n) cannot be zero; must be positive integer.
# 3. Zero interest: when annual rate = 0, EMI = P / n (no compound factor).

# ---------------------------------------------------------------------------
# Error Handling Conditions
# ---------------------------------------------------------------------------
# - P <= 0           → Rule failed; do not compute EMI.
# - n <= 0 or nil    → Rule failed; do not compute EMI.
# - Invalid/nil rate → Treated as 0% (EMI = P/n).

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
round_f = fn n, d -> (n * 1.0) |> Float.round(d) end

# Money struct or map → rupees (paise / 100)
parse_money_rupees = fn x ->
  case x do
    nil -> 0.0
    %{amount: val} when is_number(val) -> val / 100
    %{"amount" => val} when is_number(val) -> val / 100
    n when is_number(n) -> n * 1.0
    _ -> 0.0
  end
end

# Parse interest (decimal or percentage e.g. 12 → 0.12 for formula)
parse_interest_annual = fn v ->
  case v do
    nil -> 0.0
    n when is_number(n) -> if n > 1, do: n / 100, else: n
    _ -> 0.0
  end
end

# Parse tenure months (integer)
parse_tenure_months = fn v ->
  case v do
    nil -> 0
    n when is_integer(n) -> max(0, n)
    n when is_number(n) -> max(0, trunc(n))
    _ -> 0
  end
end

# ---------------------------------------------------------------------------
# Inputs from application
# ---------------------------------------------------------------------------
loan_requirement = Map.get(info.application || %{}, :loan_requirement) || Map.get(info.application || %{}, "loan_requirement") || %{}
lr = case loan_requirement do
  nil -> %{}
  [] -> %{}
  [h | _] when is_map(h) -> h
  m when is_map(m) -> m
  _ -> %{}
end

p_raw = Map.get(lr, :applied_loan_amount) || Map.get(lr, "applied_loan_amount")
interest_raw = Map.get(lr, :applied_loan_interest) || Map.get(lr, "applied_loan_interest")
tenure_raw = Map.get(lr, :applied_loan_tenure) || Map.get(lr, "applied_loan_tenure")

p_rupees = parse_money_rupees.(p_raw)
annual_rate_decimal = parse_interest_annual.(interest_raw)
n_months = parse_tenure_months.(tenure_raw)

# Monthly rate: r = annual / 12
r = if n_months > 0, do: annual_rate_decimal / 12, else: 0.0

# ---------------------------------------------------------------------------
# Validation: Loan amount > 0, Tenure > 0
# ---------------------------------------------------------------------------
loan_amount_valid = p_rupees > 0
tenure_valid = n_months > 0
inputs_valid = loan_amount_valid and tenure_valid

# ---------------------------------------------------------------------------
# Calculation Logic (step-wise)
# ---------------------------------------------------------------------------
# Step 1: If inputs invalid, do not compute; set EMI to 0 and fail.
# Step 2: If r = 0 (zero interest), EMI = P / n.
# Step 3: Else EMI = P × r × (1+r)^n / ((1+r)^n − 1)
# Step 4: Round EMI to 2 decimal places.

{calculated_emi, formula_used} =
  if not inputs_valid do
    {0.0, "Invalid inputs: P and n must be > 0"}
  else
    if r == 0.0 or r < 1.0e-10 do
      emi = p_rupees / n_months
      {round_f.(emi, 2), "Zero interest: EMI = P / n"}
    else
      one_plus_r_n = :math.pow(1 + r, n_months)
      denominator = one_plus_r_n - 1
      if denominator <= 0 do
        {0.0, "Invalid denominator in EMI formula"}
      else
        emi = p_rupees * r * one_plus_r_n / denominator
        {round_f.(emi, 2), "EMI = P × r × (1+r)^n / ((1+r)^n − 1)"}
      end
    end
  end

# ---------------------------------------------------------------------------
# Output Mapping & Summary
# ---------------------------------------------------------------------------
info = summary(info, "EMI Calculation", :list, [
  %{key: "Loan Amount (P) (₹)", value: round_f.(p_rupees, 2)},
  %{key: "Annual Interest Rate (%)", value: round_f.(annual_rate_decimal * 100, 2)},
  %{key: "Tenure (months)", value: n_months},
  %{key: "Monthly Rate (r)", value: round_f.(r, 6)},
  %{key: "Calculated EMI (₹)", value: calculated_emi},
  %{key: "Validation: Loan Amount > 0", value: if(loan_amount_valid, do: "Yes", else: "No")},
  %{key: "Validation: Tenure > 0", value: if(tenure_valid, do: "Yes", else: "No")}
])

# Pass only when inputs are valid and EMI was computed
info = if inputs_valid and calculated_emi >= 0,
  do: check(info, "EMI Calculation", :passed),
  else: check(info, "EMI Calculation", :failed)

# ---------------------------------------------------------------------------
# FOIR Calculation BRE rule
# ---------------------------------------------------------------------------
# Formula: FOIR = (Existing EMI + Proposed EMI) / Selected Monthly Income × 100
# The highest valid banking, three-month-bills, or PD assessment is selected.

# Parse number from UDF / record (string, int, float, Money, map)
parse_udf_number = fn v ->
  case v do
    nil -> 0
    n when is_integer(n) -> n
    n when is_float(n) -> trunc(n)
    %{amount: a} when is_number(a) -> trunc(a / 100)
    %{"amount" => a} when is_number(a) -> trunc(a / 100)
    s when is_binary(s) ->
      case Float.parse(String.trim(s)) do
        {num, _} -> trunc(num)
        :error -> 0
      end
    _ -> 0
  end
end

# Operating expenses include the existing monthly-expense values and cKers EV UDFs.
extract_operating_expenses_rupees = fn records ->
  (records || []) |> List.wrap() |> Enum.reduce(0, fn record, acc ->
    udf = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
    e1 =
      Map.get(record, :monthly_expense_amount_1) ||
        Map.get(record, "monthly_expense_amount_1") ||
        Map.get(udf, "Monthly expense amount 1")

    e2 =
      Map.get(record, :monthly_expense_amount_2) ||
        Map.get(record, "monthly_expense_amount_2") ||
        Map.get(udf, "Monthly expense amount 2")

    e3 =
      Map.get(record, :monthly_expense_amount_3) ||
        Map.get(record, "monthly_expense_amount_3") ||
        Map.get(udf, "Monthly expense amount 3")

    expenses = [
      "Charging Cost",
      "Driver Cost",
      "Battery Subscription or Rental",
      "Maintenance Cost",
      "Parking Cost",
      "Permit Expense",
      "Insurance Allocation",
      "Other Operating Expenses"
    ]

    legacy_expenses =
      parse_udf_number.(e1) +
        parse_udf_number.(e2) +
        parse_udf_number.(e3)

    ev_expenses =
      Enum.reduce(expenses, 0, fn field, total ->
        total + parse_udf_number.(Map.get(udf, field))
      end)

    acc + legacy_expenses + ev_expenses
  end)
end

app = info.application || %{}
sole_props = (Map.get(app, :sole_proprietorships) || Map.get(app, "sole_proprietorships") || []) |> List.wrap()

# ----- Existing EMI (active loans, unless marked Not Obligated for FOIR) -----
existing_emi_rupees =
  sole_props
  |> Enum.flat_map(fn sp ->
    (Map.get(sp, :sole_proprietorship_credit_info) || Map.get(sp, "sole_proprietorship_credit_info") || []) |> List.wrap()
  end)
  |> Enum.flat_map(fn ci ->
    (Map.get(ci, :sole_proprietorship_existing_loans) || Map.get(ci, "sole_proprietorship_existing_loans") || []) |> List.wrap()
  end)
  |> Enum.reduce(0.0, fn loan, sum ->
    loan_status_value = Map.get(loan, :loan_status) || Map.get(loan, "loan_status") || ""
    loan_status = loan_status_value |> to_string() |> String.downcase()

    not_obligated_for_foir =
      Map.get(loan, :obligated_for_foir) ||
        Map.get(loan, "obligated_for_foir") ||
        false

    if loan_status == "active" and not not_obligated_for_foir do
      monthly = Map.get(loan, :monthly_obligations) || Map.get(loan, "monthly_obligations")
      sum + parse_money_rupees.(monthly)
    else
      sum
    end
  end)

# ----- Business Credit Assessment income (avg business credits − operating expenses, per analysis) -----
business_credit_income_rupees =
  sole_props
  |> Enum.flat_map(fn sp ->
    fin_infos = (Map.get(sp, :sole_proprietorship_financial_info) || Map.get(sp, "sole_proprietorship_financial_info") || []) |> List.wrap()
    Enum.flat_map(fin_infos, fn info ->
      other_records = (Map.get(info, :sole_proprietorship_other_income_and_expenses) || Map.get(info, "sole_proprietorship_other_income_and_expenses") || []) |> List.wrap()
      opex = extract_operating_expenses_rupees.(other_records)
      bank_accounts = (Map.get(info, :sole_proprietorship_bank_accounts) || Map.get(info, "sole_proprietorship_bank_accounts") || []) |> List.wrap()
      analyses = bank_accounts |> Enum.flat_map(fn acc -> (Map.get(acc, :sole_proprietorship_banking_analysis) || Map.get(acc, "sole_proprietorship_banking_analysis") || []) |> List.wrap() end)
      Enum.map(analyses, fn analysis -> {analysis, opex} end)
    end)
  end)
  |> Enum.reduce(0.0, fn {analysis, total_opex_rupees}, acc ->
    breakdowns = (Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) || Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") || []) |> List.wrap()
    {total_paise, count} = Enum.reduce(breakdowns, {0, 0}, fn rec, {s, c} ->
      credit = Map.get(rec, :sole_proprietorship_banking_analysis_breakdown_credit) || Map.get(rec, "sole_proprietorship_banking_analysis_breakdown_credit") || %{}
      amt = case Map.get(credit, :business_credits) || Map.get(credit, "business_credits") do
        %{amount: a} when is_number(a) -> a
        a when is_integer(a) -> a
        _ -> nil
      end
      if amt, do: {s + amt, c + 1}, else: {s, c}
    end)
    avg_paise = if count > 0, do: div(total_paise, count), else: 0
    base_revenue_rupees = avg_paise / 100
    net = max(base_revenue_rupees - total_opex_rupees, 0.0)
    acc + net
  end)

# ----- Banking assessment summary (bank account → analysis → breakdown → credit) -----
banking_accounts =
  sole_props
  |> Enum.flat_map(fn sp ->
    (Map.get(sp, :sole_proprietorship_financial_info) ||
       Map.get(sp, "sole_proprietorship_financial_info") ||
       [])
    |> List.wrap()
    |> Enum.flat_map(fn financial_info ->
      (Map.get(financial_info, :sole_proprietorship_bank_accounts) ||
         Map.get(financial_info, "sole_proprietorship_bank_accounts") ||
         [])
      |> List.wrap()
    end)
  end)

banking_analyses =
  banking_accounts
  |> Enum.flat_map(fn account ->
    (Map.get(account, :sole_proprietorship_banking_analysis) ||
       Map.get(account, "sole_proprietorship_banking_analysis") ||
       [])
    |> List.wrap()
  end)

banking_credit_values_rupees =
  banking_analyses
  |> Enum.flat_map(fn analysis ->
    (Map.get(analysis, :sole_proprietorship_banking_analysis_breakdowns) ||
       Map.get(analysis, "sole_proprietorship_banking_analysis_breakdowns") ||
       [])
    |> List.wrap()
  end)
  |> Enum.flat_map(fn breakdown ->
    credit =
      Map.get(breakdown, :sole_proprietorship_banking_analysis_breakdown_credit) ||
        Map.get(breakdown, "sole_proprietorship_banking_analysis_breakdown_credit") ||
        %{}

    case Map.get(credit, :business_credits) || Map.get(credit, "business_credits") do
      nil -> []
      value -> [parse_money_rupees.(value)]
    end
  end)
  |> Enum.filter(&(&1 > 0))

average_business_credits_rupees =
  case banking_credit_values_rupees do
    [] -> 0.0
    credits -> Enum.sum(credits) / length(credits)
  end

banking_operating_expenses_rupees =
  sole_props
  |> Enum.flat_map(fn sp ->
    (Map.get(sp, :sole_proprietorship_financial_info) ||
       Map.get(sp, "sole_proprietorship_financial_info") ||
       [])
    |> List.wrap()
    |> Enum.flat_map(fn financial_info ->
      (Map.get(financial_info, :sole_proprietorship_other_income_and_expenses) ||
         Map.get(financial_info, "sole_proprietorship_other_income_and_expenses") ||
         [])
      |> List.wrap()
    end)
  end)
  |> extract_operating_expenses_rupees.()

banking_rows = [
  [
    "Bank Account Verification",
    if(length(banking_accounts) > 0, do: "#{length(banking_accounts)} bank account(s) captured", else: "No bank account captured"),
    if(length(banking_accounts) > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
    if(length(banking_accounts) > 0, do: "None", else: "Capture bank-account information"),
    "Banking Section"
  ],
  [
    "Banking Analysis",
    "#{length(banking_analyses)} analysis record(s); #{length(banking_credit_values_rupees)} business-credit month(s) captured",
    if(length(banking_credit_values_rupees) > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
    if(length(banking_credit_values_rupees) > 0, do: "None", else: "Capture banking analysis and business credits"),
    "Banking Analysis Section"
  ],
  [
    "Average Business Credits",
    "₹#{round_f.(average_business_credits_rupees, 2)}",
    if(average_business_credits_rupees > 0, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
    "EV operating expenses: ₹#{round_f.(banking_operating_expenses_rupees, 2)}",
    "Banking Analysis Section"
  ],
  [
    "Manage Bank Accounts",
    "Add/Edit Bank Account Information",
    ["badge-info", "Action"],
    ["form", "Upload", sole_prop_bank_info_encoded],
    "Banking Section"
  ]
]

info = summary(info, "BANKING-OVERALL", :table, [summary_title | banking_rows])

# ----- Income and Expenses income (3‑month avg revenue − operating expenses per record) -----
income_and_expenses_income_rupees =
  sole_props
  |> Enum.flat_map(fn sp ->
    fin = Map.get(sp, :sole_proprietorship_financial_info) || Map.get(sp, "sole_proprietorship_financial_info")
    fin_list = case fin do
      nil -> []
      list when is_list(list) -> list
      %{} -> [fin]
      _ -> []
    end
    Enum.flat_map(fin_list, fn info ->
      (Map.get(info, :sole_proprietorship_other_income_and_expenses) || Map.get(info, "sole_proprietorship_other_income_and_expenses") || []) |> List.wrap()
    end)
  end)
  |> Enum.reduce(0.0, fn record, acc ->
    udf = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
    m1 = Map.get(udf, "Month 1 Revenue") || Map.get(record, :month_1_revenue) || Map.get(record, "month_1_revenue")
    m2 = Map.get(udf, "Month 2 Revenue") || Map.get(record, :month_2_revenue) || Map.get(record, "month_2_revenue")
    m3 = Map.get(udf, "Month 3 Revenue") || Map.get(record, :month_3_revenue) || Map.get(record, "month_3_revenue")
    avg_revenue = div(parse_udf_number.(m1) + parse_udf_number.(m2) + parse_udf_number.(m3), 3)
    opex = extract_operating_expenses_rupees.([record])
    net = max(avg_revenue - opex, 0.0)
    acc + net
  end)

# ----- PD income assessment (monthly sales units × sale price − operating expense) -----
pd_income_rupees =
  sole_props
  |> Enum.flat_map(fn sp ->
    financial_infos =
      (Map.get(sp, :sole_proprietorship_financial_info) ||
         Map.get(sp, "sole_proprietorship_financial_info") ||
         [])
      |> List.wrap()

    Enum.flat_map(financial_infos, fn financial_info ->
      itr_records =
        (Map.get(financial_info, :sole_proprietorship_itr_and_financials) ||
           Map.get(financial_info, "sole_proprietorship_itr_and_financials") ||
           [])
        |> List.wrap()

      Enum.flat_map(itr_records, fn itr ->
        (Map.get(itr, :sole_proprietorship_income_sources) ||
           Map.get(itr, "sole_proprietorship_income_sources") ||
           [])
        |> List.wrap()
      end)
    end)
  end)
  |> Enum.reduce(0.0, fn record, acc ->
    udf = Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
    monthly_units = parse_udf_number.(Map.get(record, :value_1) || Map.get(record, "value_1"))
    sale_price = parse_udf_number.(Map.get(record, :field_2) || Map.get(record, "field_2"))
    operating_expense =
      parse_udf_number.(
        Map.get(udf, "Operating Expense") ||
          Map.get(record, :operating_expenses) ||
          Map.get(record, "operating_expenses") ||
          Map.get(record, :value_3) ||
          Map.get(record, "value_3")
      )

    acc + max(monthly_units * sale_price - operating_expense, 0)
  end)

# ----- Credit assessment summary (bureau, score, and consent per borrower) -----
credit_assessments =
  sole_props
  |> Enum.flat_map(fn sp ->
    borrower_name = Map.get(sp, :name) || Map.get(sp, "name") || "Borrower"

    (Map.get(sp, :sole_proprietorship_credit_info) ||
       Map.get(sp, "sole_proprietorship_credit_info") ||
       [])
    |> List.wrap()
    |> Enum.map(fn credit_info ->
      bureau = Map.get(credit_info, :credit_bureau) || Map.get(credit_info, "credit_bureau") || "Not captured"
      score = Map.get(credit_info, :credit_score) || Map.get(credit_info, "credit_score") || "Not captured"
      consent = Map.get(credit_info, :consent_type) || Map.get(credit_info, "consent_type") || "Not captured"

      %{borrower_name: borrower_name, bureau: bureau, score: score, consent: consent}
    end)
  end)

credit_bureau_tables =
  case credit_assessments do
    [] ->
      [
        table("CREDIT BUREAU", :table, [
          summary_title,
          ["Credit Bureau", "No credit information captured", ["badge-warning", "Deviation"], "Capture bureau pull and consent", "Bureau Section"],
          ["Manage Credit Info", "Add/Edit Credit Information", ["badge-info", "Action"], ["form", "Upload", sole_prop_credit_info_encoded], "Credit Information Section"]
        ])
      ]

    assessments ->
      assessments
      |> Enum.map(fn assessment ->
        score_present = assessment.score != "Not captured"
        consent_present = assessment.consent != "Not captured"

        table("CREDIT BUREAU - #{assessment.borrower_name}", :table, [
          summary_title,
          [
            "Credit Score",
            "Bureau: #{assessment.bureau} | Score: #{assessment.score}",
            if(score_present, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
            if(score_present, do: "Score captured", else: "Capture credit score"),
            "Bureau Section"
          ],
          [
            "Credit Consent",
            assessment.consent,
            if(consent_present, do: ["badge-success", "Pass"], else: ["badge-warning", "Deviation"]),
            if(consent_present, do: "None", else: "Capture borrower consent"),
            "Credit Information Section"
          ],
          ["Manage Credit Info", "Add/Edit Credit Information", ["badge-info", "Action"], ["form", "Upload", sole_prop_credit_info_encoded], "Credit Information Section"]
        ])
      end)
  end

info = section(info, "Credit Analysis", :section, credit_bureau_tables)

income_assessments = [
  {:banking_business_credits, business_credit_income_rupees},
  {:three_month_bills, income_and_expenses_income_rupees},
  {:pd_income, pd_income_rupees}
]

{selected_income_source, net_monthly_income_rupees} =
  income_assessments
  |> Enum.filter(fn {_source, income} -> is_number(income) and income > 0 end)
  |> case do
    [] -> {:none, 0.0}
    assessments -> Enum.max_by(assessments, fn {_source, income} -> income end)
  end

# Total obligations (existing + proposed EMI)
proposed_emi_rupees = calculated_emi
total_obligations_rupees = existing_emi_rupees + proposed_emi_rupees

# FOIR % = Total Obligations / Net Monthly Income * 100
foir_pct = if net_monthly_income_rupees > 0 do
  (total_obligations_rupees / net_monthly_income_rupees) * 100
else
  nil
end
foir_pct_rounded = if is_number(foir_pct), do: round_f.(foir_pct, 2), else: nil

# Threshold (example: Pass <= 50%, Refer <= 55%, Fail above)
max_foir_pct = 50.0
refer_max_foir_pct = 55.0
foir_status = cond do
  net_monthly_income_rupees <= 0 -> "Reject"
  not is_number(foir_pct_rounded) -> "Reject"
  foir_pct_rounded <= max_foir_pct -> "Pass"
  foir_pct_rounded <= refer_max_foir_pct -> "Refer"
  true -> "Fail"
end

info = summary(info, "FOIR Calculation", :list, [
  %{key: "Existing EMI (₹)", value: round_f.(existing_emi_rupees, 2)},
  %{key: "Proposed EMI (₹)", value: round_f.(proposed_emi_rupees, 2)},
  %{key: "Total Obligations (₹)", value: round_f.(total_obligations_rupees, 2)},
  %{key: "Selected Income Source", value: selected_income_source},
  %{key: "Selected Monthly Income (₹)", value: round_f.(net_monthly_income_rupees, 2)},
  %{key: "FOIR (%)", value: if(is_number(foir_pct_rounded), do: foir_pct_rounded, else: "—")},
  %{key: "FOIR Status", value: foir_status},
  %{key: "Max FOIR Pass (%)", value: max_foir_pct},
  %{key: "Validation: Net Income > 0", value: if(net_monthly_income_rupees > 0, do: "Yes", else: "No")}
])

foir_ok = net_monthly_income_rupees > 0 and is_number(foir_pct_rounded) and foir_pct_rounded <= refer_max_foir_pct
info = if foir_ok, do: check(info, "FOIR Calculation", :passed), else: check(info, "FOIR Calculation", :failed)

info
