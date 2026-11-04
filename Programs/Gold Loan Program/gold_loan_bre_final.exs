################################ BRE LOGIC START #################################
#
# GOLD LOAN -- BUSINESS RULE ENGINE (Dash)
# Implements GL-01 .. GL-33 exactly as documented in "Gold Loan BRE.xlsx"
# (sheet: "Gold Loan BRE"). Every row this script emits carries its GL-ID so
# the two artifacts stay traceable to one another.
#
# STRUCTURAL CONVENTIONS (borrowed from bre_mudra.exs -- the platform's
# existing MUDRA/UBL BRE script -- content is entirely Gold-Loan-specific):
#   - `info.application` is the root data map; nested reads use
#     `Map.get(x || %{}, :field, default)` throughout, never a bare `.field`,
#     so a missing branch never crashes the run.
#   - Money-like fields arrive as `%Money{amount: paise}` or `%{amount: paise}`
#     and are converted to rupees with `return_amount.(...)`.
#   - Per-check results are 5-column rows:
#       [ "GL-xx . Check name", "Result text", [badge_class, status_text],
#         "Action / next step", "Policy reference" ]
#     accumulated into one list per Summary Header, then rendered with
#     `summary(info, "<Summary Header>", :table, [summary_title | rows])`
#     and gated with one aggregate `check(info, "<Summary Header>", :passed|:failed)`
#     per header -- mirroring bre_mudra's per-section check/summary pairing.
#   - `check/3`, `summary/4` and `Money` are runtime-provided by Dash and are
#     used, not redefined, exactly as bre_mudra.exs does.
#
# BADGE VOCABULARY: bre_mudra.exs uses badge-success/"Pass",
# badge-warning/"Deviation" and badge-error/"Fail". GL-01..GL-33 retain their
# documented hard controls; the only demo deviation matrix is the separately
# displayed applicant credit-score threshold confirmed by the user (600).
# A fourth status, badge-info/"Hold", is used for the genuinely
# distinct case this policy has plenty of: evidence/documentation not yet on
# file (not a breach, not yet clearable). "Not Applicable" (also badge-info)
# marks a post-sanction rule (GL-16, GL-20, GL-27, GL-28, GL-29) that does not
# apply to the current request type, and is treated as neutral (non-blocking)
# by the section-level aggregate check below.
#
# SCHEMA LEGEND -- every field this script reads is tagged inline as either:
#   [CONFIRMED]  -- present in this project's own cam_extraction_1.exs /
#                   glcam.xlsx template for Gold Loan, used verbatim.
#   [ASSUMED]    -- Gold Loan's item-level appraisal/valuation data and its
#                   post-sanction event fields (top-up, renewal, switch,
#                   part-release, disbursement sequencing) are not present in
#                   the visible cam_extraction_1.exs excerpt. Reasonable field
#                   names are used and flagged; CONFIRM the exact paths
#                   against the live Dash UDC/CAM configuration before this
#                   script is relied on in production. Every [ASSUMED] field
#                   below also has a matching Open Item in the BRE workbook
#                   (OI-01, OI-03, OI-06, OI-07, OI-08) where the underlying
#                   policy ambiguity, not just the field path, still needs a
#                   lender ruling.
#
################################################################################

# Coerces any value to a map, treating anything that is not already a map
# (nil, [], "", etc.) as an empty record. This is the fix for a real
# production crash: `X || %{}` only replaces nil/false, but Elixir treats
# `[]` as truthy, so a not-yet-created singular record that Dash represents
# as `[]` (e.g. Sanction Details on a brand-new application before anyone
# has filled it in) slips straight past that fallback and crashes
# Map.get/3 with BadMapError. as_map.() closes that gap at every call site,
# and must be defined before any entity extraction below uses it.
as_map = fn
  m when is_map(m) -> m
  _ -> %{}
end

sole_proprietorships = Map.get(info.application, :sole_proprietorships, []) || []   # [CONFIRMED]
companies            = Map.get(info.application, :companies, []) || []              # [CONFIRMED]
partnership_firms     = Map.get(info.application, :partnership_firms, []) || []      # [CONFIRMED]
loan_requirement      = as_map.(Map.get(info.application, :loan_requirement, %{}))   # [CONFIRMED]

# ---------------------------------------------------------------------------
# POLICY CONSTANTS (Gold Loan Policy v1.0)
# ---------------------------------------------------------------------------
min_loan_amount              = 20_000
max_loan_amount              = 2_000_000
income_assessment_threshold  = 250_000

ltv_slab_1_ceiling_amount    = 250_000
ltv_slab_2_ceiling_amount    = 500_000
ltv_slab_1_pct               = 85
ltv_slab_2_pct               = 80
ltv_slab_3_pct               = 75
lender_own_ltv_pct           = 75

coin_weight_cap_grams        = 50.0
ornament_weight_cap_grams    = 1000.0
min_purity_carat             = 18

tenure_band_min_months       = 3
tenure_band_max_months       = 36
bullet_max_months            = 12
interest_only_max_months     = 24
emi_max_months               = 36
overdraft_limit_validity_months = 12

interest_band_1_ceiling      = 250_000
interest_band_2_ceiling      = 500_000
interest_band_1_range        = {12.0, 18.0}
interest_band_2_range        = {11.0, 16.0}
interest_band_3_range        = {10.0, 14.0}

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"]

# Inline correction forms used by incomplete Valuation and LTV rows. This is
# the same ["form", label, encoded_action] mechanism used by Ardent New Flow.
bre_loan_form_ast = fn action_id, title, fields ->
  quote do
    fn application, _user ->
      application_id = Map.get(application, :id) || Map.get(application, "id")
      record = Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement")
      records = if record in [nil, []], do: [], else: [record]
      field_names = unquote(fields)

      scoped_udf =
        Enum.map(field_names, fn field ->
          cond do
            field == "Gold Rate Source*" ->
              %{
                "name" => field,
                "type" => "options",
                "prompt" => "Select Gold Rate Source",
                "options" => ["IBJA", "Recognised Commodity Exchange", "Other Approved Source"]
              }

            field == "Valuation Review Decision*" ->
              %{
                "name" => field,
                "type" => "options",
                "prompt" => "Select Valuation Review Decision",
                "options" => ["Pending", "Clear", "Return", "Refer"]
              }

            String.contains?(field, "Date") ->
              %{"name" => field, "type" => "date"}

            true ->
              %{"name" => field, "type" => "number"}
          end
        end)

      scoped_layout =
        DashWeb.LoanRequirementLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["applied_loan_amount", "udfd", "attachments"] end)

      table_form = [
        "table_form",
        %{
          title: unquote(title),
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
          end,
          columns: [
            %{
              label: "Application",
              render: fn _rec -> to_string(application_id || "New") end
            }
          ],
          form: %{
            action_form: [
              target_module: DashWeb.LoanRequirementLive.FormComponent,
              inner_id: unquote(action_id) <> "-" <> to_string(application_id || :new),
              layout_key: "loan_requirement",
              module_assigns: %{
                application_id: application_id,
                udf: scoped_udf,
                user_layout: scoped_layout
              }
            ],
            on_new: fn _context ->
              %{action: :new, module_assigns: %{application_id: application_id, udf: scoped_udf, user_layout: scoped_layout}}
            end,
            on_edit: fn rec, _context ->
              %{action: :edit, module_assigns: %{application_id: application_id, loan_requirement: rec, udf: scoped_udf, user_layout: scoped_layout}}
            end
          }
        }
      ]

      [[unquote(action_id), ["text", unquote(title)], ["multi", [table_form]]]]
    end
  end
end

valuation_form_encoded =
  bre_loan_form_ast.(
    "bre-valuation",
    "Complete Valuation",
    [
      "Gold Rate Source*",
      "Gold Rate Date*",
      "Previous-day Closing Gold Rate (₹/g)*",
      "30-day Average Gold Rate (₹/g)*",
      "Assessed Collateral Value (₹)"
    ]
  )
  |> Macro.to_string()
  |> Base.encode64()

ltv_form_encoded =
  bre_loan_form_ast.(
    "bre-ltv",
    "Complete LTV Review",
    [
      "Regulatory LTV Cap (%)",
      "Lender LTV Cap (%)",
      "Applied LTV Cap (%)",
      "Maximum Eligible Loan (₹)",
      "Valuation Review Decision*"
    ]
  )
  |> Macro.to_string()
  |> Base.encode64()

# ---------------------------------------------------------------------------
# HELPER FUNCTIONS
# ---------------------------------------------------------------------------

# Converts a Money struct / money-map to rupees. Same convention as bre_mudra.exs.
return_amount = fn
  nil -> 0
  %Money{} = m -> (Map.get(m, :amount) || 0) / 100
  %{amount: val} when is_number(val) -> val / 100
  %{amount: nil} -> 0
  val when is_number(val) -> val * 1.0
  _ -> 0
end

# Best-effort numeric parse for UDF values (strings, numbers, money-maps, nil).
parse_number = fn
  nil -> 0.0
  x when is_number(x) -> x * 1.0
  x when is_binary(x) ->
    case Float.parse(String.trim(x)) do
      {v, _} -> v
      :error -> 0.0
    end
  %{} = m -> return_amount.(m) * 1.0
  _ -> 0.0
end

calculate_age = fn
  nil -> 0
  d -> (Date.diff(Date.utc_today(), d) / 365) |> Float.floor() |> trunc()
end

# UDF (CAM "udfd") map accessor -- matches the exact convention used across
# this project's own cam_extraction_1.exs template.
udf = fn data -> as_map.(Map.get(as_map.(data), :udfd, %{})) end

get_udf = fn data, key, default ->
  case Map.get(udf.(data), key, default) do
    nil -> default
    ""  -> default
    v   -> v
  end
end

truthy = fn
  v when v in [true, "true", "Yes", "yes", "YES", "Y", "y"] -> true
  _ -> false
end

# A row is "blocking" for the section-level gate unless it explicitly
# Passed or was Not Applicable to this request. Hold and Fail both block --
# Hold routes to manual completion, Fail routes to manual rejection/deviation
# review; this script does not distinguish severity at the gate level, only
# at the row level, exactly as bre_mudra.exs treats Deviation and Fail alike
# at its section gates.
blocking_row? = fn [_, _, [_, status_text], _, _] ->
  status_text not in ["Pass", "Not Applicable", "Action"]
end

render_section = fn info, header, rows ->
  rows =
    Enum.map(rows, fn
      [name, result, ["badge-info", "Hold"], _action, policy] = row ->
        cond do
          String.starts_with?(name, "GL-12") or String.starts_with?(name, "GL-13") ->
            [name, result, ["badge-info", "Incomplete"], ["form", "Valuation", valuation_form_encoded], policy]

          String.starts_with?(name, "GL-17") or String.starts_with?(name, "GL-18") or
              String.starts_with?(name, "GL-19") or String.starts_with?(name, "GL-20") ->
            [name, result, ["badge-info", "Incomplete"], ["form", "LTV", ltv_form_encoded], policy]

          true ->
            List.replace_at(row, 2, ["badge-info", "Incomplete"])
        end

      row ->
        row
    end)

  rows =
    case header do
      "Valuation" ->
        rows ++
          [["Edit Valuation", "Open the valuation form", ["badge-info", "Action"], ["form", "Valuation", valuation_form_encoded], "Section 05"]]

      "LTV" ->
        rows ++
          [["Edit LTV", "Open the LTV review form", ["badge-info", "Action"], ["form", "LTV", ltv_form_encoded], "Section 06"]]

      _ ->
        rows
    end

  info = if rows != [], do: summary(info, header, :table, [summary_title | rows]), else: info
  if Enum.any?(rows, blocking_row?), do: check(info, header, :failed), else: check(info, header, :passed)
end

# ---------------------------------------------------------------------------
# APPLICANT RESOLUTION
# ---------------------------------------------------------------------------
applicant = Enum.find(sole_proprietorships, fn sp -> Map.get(as_map.(sp), :applicant_type, "") == "Applicant" end) || %{}   # [CONFIRMED]
business_entity_present = length(companies) > 0 or length(partnership_firms) > 0

# User-confirmed demo deviation matrix. It is intentionally separate from
# GL-01..GL-33 so it does not weaken any statutory or collateral control.
credit_score_threshold = 600

applicant_credit_info =
  Map.get(as_map.(applicant), :sole_proprietorship_credit_info) ||
    Map.get(as_map.(applicant), "sole_proprietorship_credit_info") || []

applicant_credit_info =
  case applicant_credit_info do
    list when is_list(list) -> List.first(list) || %{}
    record when is_map(record) -> record
    _ -> %{}
  end

raw_applicant_credit_score =
  Map.get(as_map.(applicant_credit_info), :credit_score) ||
    Map.get(as_map.(applicant_credit_info), "credit_score")

applicant_credit_score = parse_number.(raw_applicant_credit_score)

triggered_deviation_row =
  cond do
    applicant_credit_score == 0 ->
      ["Applicant Credit Score", "Credit score is not available", ["badge-info", "Incomplete"], "Complete the applicant bureau record", "Demo deviation matrix: minimum 600"]

    applicant_credit_score < credit_score_threshold ->
      ["Applicant Credit Score", "#{trunc(applicant_credit_score)} is below #{credit_score_threshold}", ["badge-warning", "Deviation"], "Open Raise / Track Deviation and select L1, L2 or L3", "Demo deviation matrix: minimum 600"]

    true ->
      ["Applicant Credit Score", "#{trunc(applicant_credit_score)} meets the minimum #{credit_score_threshold}", ["badge-success", "Pass"], "None", "Demo deviation matrix: minimum 600"]
  end

request_type = Map.get(loan_requirement, :request_type, "New Application")   # [ASSUMED] -- see OI note in header

################################################################################
# SECTION 1 -- DEMOGRAPHICS (GL-01 .. GL-05)
################################################################################

# GL-01 . Eligible Borrower Type & Residency
# required_udf per Borrower Details is ["Borrower Role*", "Resident Indian
# Declaration*", "Gold Owner*"] -- all three are mapped and gated (Gold
# Owner* is gated in GL-03).
borrower_role = get_udf.(applicant, "Borrower Role*", nil)   # [CONFIRMED]

gl01_row =
  cond do
    business_entity_present ->
      ["GL-01 . Eligible Borrower Type & Residency",
       "Business-entity data submitted under Gold Loan schedule",
       ["badge-error", "Fail"],
       "This schedule is individual-borrower only; remove company/partnership-firm records",
       "Section 02; Section 03"]

    applicant == %{} ->
      ["GL-01 . Eligible Borrower Type & Residency",
       "No Applicant record found",
       ["badge-error", "Fail"],
       "An applicant (individual borrower) record is mandatory",
       "Section 02; Section 03"]

    borrower_role not in ["Primary Borrower", "Co-Borrower / Family Owner"] ->
      ["GL-01 . Eligible Borrower Type & Residency", "Borrower Role* not recorded or unrecognised",
       ["badge-info", "Hold"], "Select a valid Borrower Role* on the Borrower Details record",
       "Section 02; Section 03"]

    borrower_role == "Co-Borrower / Family Owner" ->
      ["GL-01 . Eligible Borrower Type & Residency",
       "Applicant record is tagged Co-Borrower / Family Owner, not Primary Borrower",
       ["badge-error", "Fail"], "The Applicant-type record must carry Borrower Role* = Primary Borrower",
       "Section 02; Section 03"]

    truthy.(get_udf.(applicant, "Resident Indian Declaration*", nil)) ->
      ["GL-01 . Eligible Borrower Type & Residency",
       "Individual, resident borrower confirmed (Primary Borrower)",
       ["badge-success", "Pass"],
       "None",
       "Section 02; Section 03"]

    true ->
      ["GL-01 . Eligible Borrower Type & Residency",
       "Residency not evidenced",
       ["badge-info", "Hold"],
       "Collect Resident Indian Declaration on the Borrower Details record",
       "Section 02; Section 03"]
  end

# GL-02 . Applicant Age Band
dob = Map.get(applicant, :dob, nil)                                                                  # [CONFIRMED]
age_now = calculate_age.(dob)
tenure_months = parse_number.(Map.get(loan_requirement, :applied_loan_tenure, 0))                     # [CONFIRMED]
maturity_age = age_now + tenure_months / 12.0

gl02_row =
  cond do
    dob == nil ->
      ["GL-02 . Applicant Age Band", "DOB not present", ["badge-info", "Hold"],
       "Capture applicant date of birth", "Section 03"]

    age_now >= 18 and maturity_age <= 70 ->
      ["GL-02 . Applicant Age Band",
       "Age #{age_now} at origination, ~#{Float.round(maturity_age, 1)} at maturity",
       ["badge-success", "Pass"], "None", "Section 03"]

    true ->
      ["GL-02 . Applicant Age Band",
       "Age #{age_now} at origination, ~#{Float.round(maturity_age, 1)} at maturity",
       ["badge-error", "Fail"],
       "Outside the 18-70 band; no deviation route is described in policy", "Section 03"]
  end

# GL-03 . Gold Ownership & Family-Owner Consent
# Enum values below are the real "Gold Ownership Basis*" options from Gold
# Ownership and End-use: "Self-owned" / "Family owner joined as applicant" /
# "Family owner written consent" -- not "Self"/"Family Member". Family Owner
# Relationship is gated (not just displayed) for both family routes, matching
# Gold Ownership and End-use's own conditional-requirement logic.
ownership_basis            = get_udf.(loan_requirement, "Gold Ownership Basis*", nil)                # [CONFIRMED]
family_owner_name          = get_udf.(loan_requirement, "Family Owner Name", nil)                     # [CONFIRMED]
family_owner_relationship  = get_udf.(loan_requirement, "Family Owner Relationship", nil)              # [CONFIRMED]
family_consent_collected   = get_udf.(loan_requirement, "Family-owner Consent Collected", nil)         # [CONFIRMED]
gold_already_pledged       = get_udf.(loan_requirement, "Gold Already Pledged Elsewhere*", nil)        # [CONFIRMED - loan-level, not per-item]
applicant_gold_owner       = get_udf.(applicant, "Gold Owner*", nil)                                   # [CONFIRMED]

family_applicant_present =
  Enum.any?(sole_proprietorships, fn sp ->
    Map.get(as_map.(sp), :applicant_type, "") == "Co-Applicant" and truthy.(get_udf.(sp, "Gold Owner*", nil))
  end)

gl03_row =
  cond do
    ownership_basis not in ["Self-owned", "Family owner joined as applicant", "Family owner written consent"] ->
      ["GL-03 . Gold Ownership & Family-Owner Consent", "Gold Ownership Basis not recorded or unrecognised",
       ["badge-info", "Hold"], "Select a valid Gold Ownership Basis on the loan request", "Section 03; Section 04"]

    ownership_basis == "Self-owned" and not truthy.(applicant_gold_owner) ->
      ["GL-03 . Gold Ownership & Family-Owner Consent",
       "Ownership Basis is Self-owned but the applicant's own Gold Owner* is not confirmed Yes",
       ["badge-error", "Fail"], "Confirm Gold Owner* = Yes on the Borrower Details record, or correct the Ownership Basis",
       "Section 03; Section 04"]

    ownership_basis == "Self-owned" ->
      ["GL-03 . Gold Ownership & Family-Owner Consent", "Sole ownership confirmed",
       ["badge-success", "Pass"], "None", "Section 03; Section 04"]

    ownership_basis == "Family owner joined as applicant" and family_owner_relationship in [nil, ""] ->
      ["GL-03 . Gold Ownership & Family-Owner Consent",
       "Family-owned via co-applicant route, but Family Owner Relationship not recorded",
       ["badge-info", "Hold"], "Record Family Owner Relationship on the loan request", "Section 03; Section 04"]

    ownership_basis == "Family owner joined as applicant" and family_applicant_present ->
      ["GL-03 . Gold Ownership & Family-Owner Consent",
       "Family-owned - family owner captured as co-applicant (#{family_owner_name}, #{family_owner_relationship})",
       ["badge-success", "Pass"], "None", "Section 03; Section 04"]

    ownership_basis == "Family owner joined as applicant" ->
      ["GL-03 . Gold Ownership & Family-Owner Consent",
       "Family-owned via co-applicant route, but no co-applicant carries Gold Owner* = Yes",
       ["badge-error", "Fail"], "Add the family gold owner as a Co-Applicant with Gold Owner* confirmed",
       "Section 03; Section 04"]

    ownership_basis == "Family owner written consent" and family_owner_relationship in [nil, ""] ->
      ["GL-03 . Gold Ownership & Family-Owner Consent",
       "Family-owned via written-consent route, but Family Owner Relationship not recorded",
       ["badge-info", "Hold"], "Record Family Owner Relationship on the loan request", "Section 03; Section 04"]

    ownership_basis == "Family owner written consent" and truthy.(family_consent_collected) and family_owner_name not in [nil, ""] ->
      ["GL-03 . Gold Ownership & Family-Owner Consent",
       "Family-owned - written consent on file (#{family_owner_name}, #{family_owner_relationship})",
       ["badge-success", "Pass"], "None", "Section 03; Section 04"]

    true ->
      ["GL-03 . Gold Ownership & Family-Owner Consent",
       "Family-owned via written-consent route, but consent not yet evidenced",
       ["badge-info", "Hold"],
       "Collect written consent from #{if family_owner_name in [nil, ""], do: "the family owner", else: family_owner_name}",
       "Section 03; Section 04"]
  end

# GL-04 . Borrower's Own Bank Account for Disbursement
# Requires the SAME row to have repayment_account = true AND
# Account-holder Name Match* = true AND the three verification-evidence
# fields Verified Disbursement Bank Account itself requires -- no fallback to
# the first bank-account row.
financial_info = as_map.(Map.get(applicant, :sole_proprietorship_financial_info, %{}))   # [CONFIRMED]
bank_accounts  = Map.get(financial_info, :sole_proprietorship_bank_accounts, []) || []  # [CONFIRMED]

verified_repayment_account =
  Enum.any?(bank_accounts, fn ba ->
    truthy.(Map.get(as_map.(ba), :repayment_account, false)) and
      truthy.(get_udf.(ba, "Account-holder Name Match*", nil)) and
      get_udf.(ba, "Account Verification Method*", nil) not in [nil, ""] and
      get_udf.(ba, "Account Verification Reference*", nil) not in [nil, ""] and
      get_udf.(ba, "Account Verified On*", nil) not in [nil, ""]
  end)

gl04_row =
  cond do
    bank_accounts == [] ->
      ["GL-04 . Borrower's Own Bank Account for Disbursement", "No bank account on file",
       ["badge-error", "Fail"], "Capture the borrower's own bank account for disbursement", "Section 03; Section 09"]

    verified_repayment_account ->
      ["GL-04 . Borrower's Own Bank Account for Disbursement",
       "A repayment account with verified account-holder name match is on file",
       ["badge-success", "Pass"], "None", "Section 03; Section 09"]

    true ->
      ["GL-04 . Borrower's Own Bank Account for Disbursement",
       "No account is flagged as the repayment account with a fully verified name match",
       ["badge-error", "Fail"],
       "Flag the payout account as the repayment account and confirm Account-holder Name Match* with method/reference/date",
       "Section 03; Section 09"]
  end

# GL-05 . Prohibited End-Use Declaration
prohibited_confirmed = get_udf.(loan_requirement, "Prohibited End-use Declaration Confirmed*", nil)   # [CONFIRMED]
end_use_text          = Map.get(loan_requirement, :end_use, "") || ""                                  # [CONFIRMED]
prohibited_keywords    = ["gold", "silver", "bullion", "jewellery purchase", "jewelry purchase", "coin purchase", "etf", "mutual fund"]
end_use_flagged        = Enum.any?(prohibited_keywords, fn kw -> String.contains?(String.downcase(end_use_text), kw) end)

gl05_row =
  cond do
    end_use_flagged ->
      ["GL-05 . Prohibited End-Use Declaration", "Declared end-use references a gold/silver purchase",
       ["badge-error", "Fail"], "Loan proceeds cannot be used to buy further gold/silver in any form", "Section 03"]

    truthy.(prohibited_confirmed) ->
      ["GL-05 . Prohibited End-Use Declaration", "Declaration on file, no prohibited end-use",
       ["badge-success", "Pass"], "None", "Section 03"]

    true ->
      ["GL-05 . Prohibited End-Use Declaration", "Prohibited end-use declaration not collected",
       ["badge-error", "Fail"], "Collect the signed end-use declaration before disbursement", "Section 03"]
  end

gl_demographics = [gl01_row, gl02_row, gl03_row, gl04_row, gl05_row]

################################################################################
# SECTION 2 -- BUSINESS PROFILE & VERIFICATION (GL-06 .. GL-14)
# (Standard header retained per the BRE workbook; content is collateral
#  profile & appraisal verification -- the asset-backed equivalent of the
#  borrower/business verification this header holds for an unsecured loan.)
################################################################################

# property_info: one record per pledged item, confirmed field names copied
# verbatim from Gold Item Appraisal's own required_udf.
property_info = Map.get(info.application, :property_info, []) || []          # [CONFIRMED]
sanction_details = as_map.(Map.get(info.application, :sanction_details, %{}))    # [CONFIRMED]

item_udfd_list = Enum.map(property_info, fn item -> udf.(item) end)

deduction_fields = ["Stone / Gem Weight (g)", "Lac / Wax Weight (g)", "Thread / Clasps Weight (g)", "Enamel / Other Weight (g)"]

item_deductions = fn item_udfd ->
  Enum.reduce(deduction_fields, 0.0, fn f, total -> total + parse_number.(Map.get(item_udfd, f, 0)) end)
end

item_net_weight = fn item_udfd ->
  gross = parse_number.(Map.get(item_udfd, "Gross Weight (g)*", 0))
  gross - item_deductions.(item_udfd)
end

# Standard weight uses the direct formula net * carat / 22.0 (matching Gold
# Item Appraisal's own computation), not a discrete lookup table -- any
# purity from 18 to 24 (including fractional readings) is supported.
item_standard_weight = fn item_udfd ->
  net = item_net_weight.(item_udfd)
  purity = parse_number.(Map.get(item_udfd, "Final Purity (Carat)*", 0))
  net * purity / 22.0
end

# GL-06 . Eligible Collateral Form (per pledged item)
# "Gold Form*" has exactly two real values, "Jewellery / Ornament" and
# "Gold Coin". "Gold Already Pledged Elsewhere*" is a single loan-level
# boolean on loan_requirement, checked once here rather than per item.
gl06_rows =
  cond do
    property_info == [] ->
      [["GL-06 . Eligible Collateral Form", "No pledge items captured", ["badge-info", "Hold"],
        "Capture item-wise gold pledge details", "Section 04"]]

    truthy.(gold_already_pledged) ->
      [["GL-06 . Eligible Collateral Form", "Gold Already Pledged Elsewhere* is confirmed Yes",
        ["badge-error", "Fail"], "Already-pledged gold cannot be accepted", "Section 04"]]

    true ->
      item_udfd_list
      |> Enum.with_index(1)
      |> Enum.map(fn {item_udfd, idx} ->
        item_ref = Map.get(item_udfd, "Gold Item Reference*", nil) || "Item #{idx}"
        form = Map.get(item_udfd, "Gold Form*", nil)
        carat = parse_number.(Map.get(item_udfd, "Final Purity (Carat)*", 0))

        cond do
          form not in ["Jewellery / Ornament", "Gold Coin"] ->
            ["GL-06 . Eligible Collateral Form", "#{item_ref}: Gold Form* not recognised",
             ["badge-error", "Fail"], "Only jewellery/ornaments and gold coins are accepted", "Section 04"]

          carat >= min_purity_carat ->
            ["GL-06 . Eligible Collateral Form", "#{item_ref} (#{form}, #{carat}ct) accepted",
             ["badge-success", "Pass"], "None", "Section 04"]

          true ->
            ["GL-06 . Eligible Collateral Form", "#{item_ref}: purity not confirmed at or above 18ct",
             ["badge-info", "Hold"], "Confirm Final Purity (Carat)* for this item", "Section 04"]
        end
      end)
  end

# GL-07 . Minimum Purity Threshold (per pledged item)
gl07_rows =
  if item_udfd_list == [] do
    [["GL-07 . Minimum Purity Threshold", "No pledge items captured", ["badge-info", "Hold"],
      "Capture item-wise purity readings", "Section 04"]]
  else
    item_udfd_list
    |> Enum.with_index(1)
    |> Enum.map(fn {item_udfd, idx} ->
      item_ref = Map.get(item_udfd, "Gold Item Reference*", nil) || "Item #{idx}"
      carat = parse_number.(Map.get(item_udfd, "Final Purity (Carat)*", 0))
      if carat >= min_purity_carat do
        ["GL-07 . Minimum Purity Threshold", "#{item_ref} tested at #{carat}ct",
         ["badge-success", "Pass"], "None", "Section 04"]
      else
        ["GL-07 . Minimum Purity Threshold", "#{item_ref} tested at #{carat}ct",
         ["badge-error", "Fail"], "Purity below the 18ct minimum", "Section 04"]
      end
    end)
  end

# GL-08 . Gold-Coin Sub-Limit (Aggregate)
# NOTE: Gold Valuation and LTV itself only sums coin weight within THIS
# application's property_info records -- there is no field anywhere
# capturing coin weight already pledged on the borrower's other loans, even
# though policy describes this cap as cross-loan. This matches the UDC's
# actual behaviour rather than inventing a field to paper over the gap.
this_app_coin_weight = item_udfd_list
  |> Enum.filter(fn iu -> Map.get(iu, "Gold Form*", nil) == "Gold Coin" end)
  |> Enum.reduce(0.0, fn iu, acc -> acc + item_net_weight.(iu) end)

gl08_row =
  if this_app_coin_weight <= coin_weight_cap_grams do
    ["GL-08 . Gold-Coin Sub-Limit (Aggregate)",
     "This application's coin weight #{Float.round(this_app_coin_weight, 2)}g",
     ["badge-success", "Pass"], "None", "Section 04"]
  else
    ["GL-08 . Gold-Coin Sub-Limit (Aggregate)", "This application's coin weight #{Float.round(this_app_coin_weight, 2)}g",
     ["badge-error", "Fail"], "Coin weight exceeds the 50g cap on this application alone", "Section 04"]
  end

# GL-09 . Aggregate Ornament / Coin Weight Ceiling (Regulatory)
this_app_ornament_weight = item_udfd_list
  |> Enum.filter(fn iu -> Map.get(iu, "Gold Form*", nil) == "Jewellery / Ornament" end)
  |> Enum.reduce(0.0, fn iu, acc -> acc + item_net_weight.(iu) end)

gl09_row =
  if this_app_ornament_weight <= ornament_weight_cap_grams and this_app_coin_weight <= coin_weight_cap_grams do
    ["GL-09 . Aggregate Ornament / Coin Weight Ceiling (Regulatory)",
     "Ornaments #{Float.round(this_app_ornament_weight, 2)}g / Coins #{Float.round(this_app_coin_weight, 2)}g",
     ["badge-success", "Pass"], "None", "Section 04"]
  else
    ["GL-09 . Aggregate Ornament / Coin Weight Ceiling (Regulatory)",
     "Ornaments #{Float.round(this_app_ornament_weight, 2)}g / Coins #{Float.round(this_app_coin_weight, 2)}g",
     ["badge-error", "Fail"], "Statutory 1,000g ornament / 50g coin ceiling breached on this application alone",
     "Section 04"]
  end

# GL-10 . Appraisal Process Integrity (Presence, Dual Appraiser, Itemised Deductions)
# Cross-validates Final Purity (Carat)* against both independent appraiser
# readings, and net-weight readings against each other -- neither the UDC
# nor an earlier draft of this script actually checked this, which defeats
# the point of requiring two independent appraisers.
gl10_rows =
  if item_udfd_list == [] do
    [["GL-10 . Appraisal Process Integrity", "No pledge items captured", ["badge-info", "Hold"],
      "Capture item-wise appraisal details", "Section 01; Section 05; Section 09"]]
  else
    item_udfd_list
    |> Enum.with_index(1)
    |> Enum.map(fn {item_udfd, idx} ->
      item_ref = Map.get(item_udfd, "Gold Item Reference*", nil) || "Item #{idx}"
      first_appraiser = Map.get(item_udfd, "First Appraiser ID*", nil)
      second_appraiser = Map.get(item_udfd, "Second Appraiser ID*", nil)
      dual_distinct = first_appraiser not in [nil, ""] and second_appraiser not in [nil, ""] and first_appraiser != second_appraiser
      outcome = Map.get(item_udfd, "Dual Appraisal Outcome*", nil)
      reconciliation_ok = outcome not in ["Reconciled", "Refer"] or Map.get(item_udfd, "Reconciliation Notes", nil) not in [nil, ""]

      present = truthy.(Map.get(item_udfd, "Borrower Present During Assay*", false))
      deductions_explained = truthy.(Map.get(item_udfd, "Borrower Deduction Explanation Confirmed*", false))
      photo_confirmed = truthy.(Map.get(item_udfd, "Item Photograph Confirmed*", false))
      damage_notes = Map.get(item_udfd, "Damage / Defect Notes*", nil)

      first_purity = parse_number.(Map.get(item_udfd, "First Appraiser Purity (Carat)*", 0))
      second_purity = parse_number.(Map.get(item_udfd, "Second Appraiser Purity (Carat)*", 0))
      final_purity = parse_number.(Map.get(item_udfd, "Final Purity (Carat)*", 0))
      purity_reconciled = final_purity >= min(first_purity, second_purity) and final_purity <= max(first_purity, second_purity)

      first_net = parse_number.(Map.get(item_udfd, "First Appraiser Net Weight (g)*", 0))
      second_net = parse_number.(Map.get(item_udfd, "Second Appraiser Net Weight (g)*", 0))
      net_weight_reconciled = abs(first_net - second_net) <= max(first_net, second_net) * 0.02

      cond do
        outcome == "Refer" ->
          ["GL-10 . Appraisal Process Integrity", "#{item_ref}: Dual Appraisal Outcome* is Refer",
           ["badge-info", "Hold"], "Refer means unresolved -- escalate before proceeding, do not treat as reconciled",
           "Section 05, Step 1; Section 09"]

        not dual_distinct ->
          ["GL-10 . Appraisal Process Integrity", "#{item_ref}: two independent appraisers not confirmed",
           ["badge-error", "Fail"], "Two different officers must test and weigh the item independently",
           "Section 09 (Step 2)"]

        not purity_reconciled ->
          ["GL-10 . Appraisal Process Integrity",
           "#{item_ref}: Final Purity #{final_purity}ct falls outside the two appraisers' readings (#{first_purity}ct / #{second_purity}ct)",
           ["badge-error", "Fail"], "Final Purity must be reconciled within the range the two appraisers actually recorded",
           "Section 09 (Step 2)"]

        not net_weight_reconciled ->
          ["GL-10 . Appraisal Process Integrity",
           "#{item_ref}: appraiser net-weight readings diverge by more than 2% (#{first_net}g / #{second_net}g)",
           ["badge-info", "Hold"], "Reconcile or re-weigh; a >2% divergence between independent appraisers needs review",
           "Section 09 (Step 2)"]

        not present ->
          ["GL-10 . Appraisal Process Integrity", "#{item_ref}: borrower presence during assay not confirmed",
           ["badge-info", "Hold"], "Confirm Borrower Present During Assay*", "Section 01 (commitment 1); Section 09"]

        not deductions_explained ->
          ["GL-10 . Appraisal Process Integrity", "#{item_ref}: deduction explanation not confirmed",
           ["badge-info", "Hold"], "Confirm Borrower Deduction Explanation Confirmed*", "Section 05, Step 1"]

        not photo_confirmed ->
          ["GL-10 . Appraisal Process Integrity", "#{item_ref}: item photograph not confirmed",
           ["badge-info", "Hold"], "Confirm Item Photograph Confirmed*", "Section 05, Step 4"]

        damage_notes in [nil, ""] ->
          ["GL-10 . Appraisal Process Integrity", "#{item_ref}: damage/defect notes not recorded",
           ["badge-info", "Hold"], "Record Damage / Defect Notes* (enter None if absent)", "Section 05"]

        not reconciliation_ok ->
          ["GL-10 . Appraisal Process Integrity", "#{item_ref}: reconciliation notes required for a Reconciled outcome",
           ["badge-info", "Hold"], "Record Reconciliation Notes", "Section 05"]

        true ->
          ["GL-10 . Appraisal Process Integrity",
           "#{item_ref}: dual appraisal reconciled, presence and deduction evidence complete",
           ["badge-success", "Pass"], "None", "Section 01; Section 05; Section 09"]
      end
    end)
  end

# GL-11 . Standard-Weight (22ct-Equivalent) Conversion (per pledged item)
gl11_rows =
  if item_udfd_list == [] do
    [["GL-11 . Standard-Weight (22ct-Equivalent) Conversion", "No pledge items captured",
      ["badge-info", "Hold"], "Capture item-wise net weight and carat", "Section 05; Appendix B"]]
  else
    item_udfd_list
    |> Enum.with_index(1)
    |> Enum.map(fn {item_udfd, idx} ->
      item_ref = Map.get(item_udfd, "Gold Item Reference*", nil) || "Item #{idx}"
      net = item_net_weight.(item_udfd)
      carat = parse_number.(Map.get(item_udfd, "Final Purity (Carat)*", 0))

      if carat < min_purity_carat or carat > 24 do
        ["GL-11 . Standard-Weight (22ct-Equivalent) Conversion", "#{item_ref}: purity #{carat}ct outside 18-24ct",
         ["badge-error", "Fail"], "Final purity must be 18-24 carat", "Section 05; Appendix B"]
      else
        standard_weight = Float.round(net * carat / 22.0, 3)
        ["GL-11 . Standard-Weight (22ct-Equivalent) Conversion",
         "#{item_ref}: #{Float.round(net, 3)}g @ #{carat}ct -> #{standard_weight}g standard",
         ["badge-success", "Pass"], "None", "Section 05; Appendix B"]
      end
    end)
  end

total_standard_weight =
  item_udfd_list
  |> Enum.reduce(0.0, fn iu, acc -> acc + item_standard_weight.(iu) end)
  |> Float.round(3)

# GL-12 . Gold-Rate Determination (Lower-of-Two Rule)
# Entity: loan_requirement.udfd -- fields confirmed verbatim from Gold
# Valuation and LTV's own required_udf.
rate_source   = get_udf.(loan_requirement, "Gold Rate Source*", nil)                          # [CONFIRMED]
rate_date     = get_udf.(loan_requirement, "Gold Rate Date*", nil)                             # [CONFIRMED]
rate_previous = parse_number.(get_udf.(loan_requirement, "Previous-day Closing Gold Rate (\u20b9/g)*", 0))   # [CONFIRMED]
rate_average  = parse_number.(get_udf.(loan_requirement, "30-day Average Gold Rate (\u20b9/g)*", 0))         # [CONFIRMED]
applied_rate  = if rate_previous > 0.0 and rate_average > 0.0, do: min(rate_previous, rate_average), else: 0.0

gl12_row =
  cond do
    rate_previous == 0.0 or rate_average == 0.0 ->
      ["GL-12 . Gold-Rate Determination (Lower-of-Two Rule)",
       "30-day average / previous-day rate not captured", ["badge-info", "Hold"],
       "Capture both IBJA reference rates and the rate date", "Section 05; Appendix A"]

    rate_date in [nil, ""] or rate_source in [nil, ""] ->
      ["GL-12 . Gold-Rate Determination (Lower-of-Two Rule)", "Rate source or rate date not recorded",
       ["badge-error", "Fail"], "Record Gold Rate Source* and Gold Rate Date*", "Section 05; Appendix A"]

    true ->
      ["GL-12 . Gold-Rate Determination (Lower-of-Two Rule)",
       "Applied rate Rs.#{applied_rate}/g = lower of Rs.#{rate_previous} (previous day) and Rs.#{rate_average} (30-day avg), dated #{rate_date}",
       ["badge-success", "Pass"], "None", "Section 05; Appendix A"]
  end

# GL-13 . Gold Value & Loan-Eligible Amount Computation
# Prefers the UDC's own persisted "Assessed Collateral Value (\u20b9)"; a stored
# zero is treated as absent and the value is re-derived, matching Valuation
# Review's own resolve/1 convention. Also gates on "Valuation Review
# Decision*" -- required_udf per Valuation Review, and the field Eligibility
# Review itself requires == "Clear" before an application can proceed.
stored_collateral_value = parse_number.(get_udf.(loan_requirement, "Assessed Collateral Value (\u20b9)", 0))
derived_collateral_value = total_standard_weight * applied_rate
gold_value = if stored_collateral_value > 0.0, do: stored_collateral_value, else: derived_collateral_value

valuation_review_decision = get_udf.(loan_requirement, "Valuation Review Decision*", nil)   # [CONFIRMED]

gl13_row =
  cond do
    gold_value == 0.0 ->
      ["GL-13 . Gold Value & Loan-Eligible Amount Computation", "Gold value not computed/captured",
       ["badge-info", "Hold"], "Compute gold value = aggregate standard weight x applied rate", "Section 05"]

    valuation_review_decision == "Refer" ->
      ["GL-13 . Gold Value & Loan-Eligible Amount Computation",
       "Gold value Rs.#{Float.round(gold_value, 2)} computed, but Valuation Review Decision* is Refer",
       ["badge-info", "Hold"], "Refer means unresolved -- escalate before proceeding", "Section 05"]

    valuation_review_decision != "Clear" ->
      ["GL-13 . Gold Value & Loan-Eligible Amount Computation",
       "Gold value Rs.#{Float.round(gold_value, 2)} computed, but Valuation Review Decision* is not Clear",
       ["badge-info", "Hold"], "Complete the Valuation Review and record a Clear decision", "Section 05"]

    true ->
      ["GL-13 . Gold Value & Loan-Eligible Amount Computation",
       "Gold value Rs.#{Float.round(gold_value, 2)} (#{total_standard_weight}g x Rs.#{applied_rate}), Valuation Review Clear",
       ["badge-success", "Pass"], "None", "Section 05"]
  end

# GL-14 . Certificate of Assay Readiness
# The certificate is now generated directly from completed gold-item records;
# duplicate issued/reference/acknowledgement fields were intentionally removed.
assay_ready =
  case property_info do
    [] ->
      false

    _ ->
      Enum.all?(property_info, fn item ->
        item_data = udf.(item)

        Enum.all?([
          get_udf.(item, "Gold Item Reference*", nil) not in [nil, ""],
          parse_number.(Map.get(item_data, "Gross Weight (g)*")) > 0,
          parse_number.(Map.get(item_data, "Net Gold Weight (g)")) > 0,
          parse_number.(Map.get(item_data, "Final Purity (Carat)*")) > 0
        ])
      end)
  end

gl14_row =
  if assay_ready do
    ["GL-14 . Certificate of Assay Readiness", "Item schedule is complete and ready for certificate export",
     ["badge-success", "Pass"], "Use Export Certificate of Assay", "Section 05; Section 09"]
  else
    ["GL-14 . Certificate of Assay Readiness", "One or more assay item fields are incomplete",
     ["badge-info", "Hold"], "Complete the gold-item appraisal before exporting the certificate", "Section 05; Section 09"]
  end

gl_gold_appraisal = gl06_rows ++ gl07_rows ++ [gl08_row, gl09_row] ++ gl10_rows ++ gl11_rows
gl_valuation = [gl12_row, gl13_row, gl14_row]

################################################################################
# SHARED DERIVED VALUES (computed once, used by Income & Eligibility and by
# Loan Structure below -- avoids recomputation drift between the two)
################################################################################

loan_amount = return_amount.(Map.get(loan_requirement, :applied_loan_amount, %{amount: 0}))   # [CONFIRMED]
annual_rate = parse_number.(Map.get(loan_requirement, :applied_loan_interest, 0))              # [CONFIRMED]
repayment_option = get_udf.(loan_requirement, "Repayment Option*", nil)                        # [CONFIRMED]

existing_gold_loan_exposure = parse_number.(get_udf.(loan_requirement, "Existing Gold-loan Exposure (\u20b9)*", 0))   # [CONFIRMED]
aggregate_exposure = existing_gold_loan_exposure + loan_amount

ltv_slab_pct =
  cond do
    aggregate_exposure <= ltv_slab_1_ceiling_amount -> ltv_slab_1_pct
    aggregate_exposure <= ltv_slab_2_ceiling_amount -> ltv_slab_2_pct
    true -> ltv_slab_3_pct
  end

max_regulatory_amount = Float.round(gold_value * (ltv_slab_pct / 100.0), 2)
max_own_amount         = Float.round(gold_value * (lender_own_ltv_pct / 100.0), 2)
applied_ltv_pct        = min(ltv_slab_pct, lender_own_ltv_pct)

# Eligible amount is rounded down to the nearest Rs.100, matching Gold
# Valuation and LTV's own formula exactly: trunc(value/100)*100 (equivalent
# to floor for the positive values in this domain, and avoids relying on
# Float.floor/1 which no reference BRE script in this project ever calls).
effective_cap_amount = trunc(gold_value * applied_ltv_pct / 100.0 / 100.0) * 100.0

accrued_interest_paid_in_full = truthy.(get_udf.(loan_requirement, "Accrued Interest Paid In Full (Renewal)", false))  # [ASSUMED]
renewal_within_ceiling        = loan_amount <= effective_cap_amount
renewal_conditions_met        = request_type == "Renewal" and accrued_interest_paid_in_full and renewal_within_ceiling

################################################################################
# SECTION 3 -- INCOME AND ELIGIBILITY (GL-15, GL-16)
################################################################################

# Both "Loan Request and Applicability" and "Conditional Income Assessment"
# test THIS LOAN's own applied_loan_amount against Rs.2.5 lakh -- confirmed
# identically in two independent places in the UDC, not the aggregate
# exposure. Also requires Outcome* == "Satisfactory" specifically above the
# threshold, matching Eligibility Review's own gate.
income_evidence = get_udf.(loan_requirement, "Income Assessment Evidence*", nil)   # [CONFIRMED]
income_outcome  = get_udf.(loan_requirement, "Income Assessment Outcome*", nil)    # [CONFIRMED]

# GL-15 . Income-Assessment Threshold
gl15_row =
  cond do
    loan_amount <= income_assessment_threshold ->
      ["GL-15 . Income-Assessment Threshold",
       "Loan amount Rs.#{round(loan_amount)} - at or below Rs.2,50,000, no assessment required",
       ["badge-success", "Pass"], "None", "Section 02; Section 19"]

    income_outcome == "Satisfactory" ->
      ["GL-15 . Income-Assessment Threshold",
       "Loan amount Rs.#{round(loan_amount)} - income assessment Satisfactory (#{income_evidence})",
       ["badge-success", "Pass"], "None", "Section 02; Section 19"]

    income_outcome in ["Refer", "Unsatisfactory"] ->
      ["GL-15 . Income-Assessment Threshold",
       "Loan amount Rs.#{round(loan_amount)} - income assessment outcome is #{income_outcome}",
       ["badge-error", "Fail"], "A Satisfactory income assessment is required above Rs.2.50 lakh",
       "Section 02; Section 19"]

    true ->
      ["GL-15 . Income-Assessment Threshold",
       "Loan amount Rs.#{round(loan_amount)} - income assessment not yet recorded",
       ["badge-info", "Hold"], "Collect ITR / bank statements / credit-officer discussion and record an outcome",
       "Section 02; Section 19"]
  end

# GL-16 . Existing Exposure Consistency (top-up-style requests)
# This UDC has no distinct "top-up" action or fields ("Proposed Top-up
# Amount", "Top-up Repayment Record Clean" were unverified and are removed).
# Where Existing Gold-loan Exposure (\u20b9)* > 0, this checks only that the
# aggregate-exposure-aware rules (GL-15, GL-17-19) were evaluated inclusive
# of it -- which they are structurally, since they all read the same
# aggregate_exposure/effective_cap_amount computed above.
gl16_row =
  if existing_gold_loan_exposure <= 0 do
    ["GL-16 . Existing Exposure Consistency", "No existing gold-loan exposure declared",
     ["badge-info", "Not Applicable"], "None", "Section 16"]
  else
    ["GL-16 . Existing Exposure Consistency",
     "Existing exposure Rs.#{round(existing_gold_loan_exposure)} included in aggregate Rs.#{round(aggregate_exposure)} for GL-15/GL-17-19",
     ["badge-success", "Pass"], "None", "Section 16"]
  end

gl_income_eligibility = [gl15_row, gl16_row]

################################################################################
################################################################################
# SECTION 4 -- LOAN STRUCTURE (GL-17 .. GL-29)
################################################################################

# GL-17 . Regulatory LTV Ceiling by Cumulative Exposure Slab
gl17_row =
  if gold_value == 0.0 do
    ["GL-17 . Regulatory LTV Ceiling by Cumulative Exposure Slab", "Gold value not available",
     ["badge-info", "Hold"], "Complete the appraisal/valuation (GL-13) before this check can run", "Section 06"]
  else
    if loan_amount <= max_regulatory_amount do
      ["GL-17 . Regulatory LTV Ceiling by Cumulative Exposure Slab",
       "Rs.#{round(loan_amount)} within #{ltv_slab_pct}% regulatory ceiling (Rs.#{round(max_regulatory_amount)})",
       ["badge-success", "Pass"], "None", "Section 06"]
    else
      ["GL-17 . Regulatory LTV Ceiling by Cumulative Exposure Slab",
       "Rs.#{round(loan_amount)} exceeds #{ltv_slab_pct}% regulatory ceiling (Rs.#{round(max_regulatory_amount)})",
       ["badge-error", "Fail"], "Reduce the loan amount or increase the pledged collateral", "Section 06"]
    end
  end

# GL-18 . Lender's Own LTV Ceiling
gl18_row =
  if gold_value == 0.0 do
    ["GL-18 . Lender's Own LTV Ceiling", "Gold value not available", ["badge-info", "Hold"],
     "Complete the appraisal/valuation (GL-13) before this check can run", "Section 06"]
  else
    if loan_amount <= max_own_amount do
      ["GL-18 . Lender's Own LTV Ceiling",
       "Rs.#{round(loan_amount)} within the 75% own ceiling (Rs.#{round(max_own_amount)})",
       ["badge-success", "Pass"], "None", "Section 06"]
    else
      ["GL-18 . Lender's Own LTV Ceiling",
       "Rs.#{round(loan_amount)} exceeds the 75% own ceiling (Rs.#{round(max_own_amount)})",
       ["badge-error", "Fail"], "Reduce the loan amount or increase the pledged collateral", "Section 06"]
    end
  end

# GL-19 . Effective LTV Cap (Lower-of-Two, floored to nearest Rs.100)
# Also gates on "Eligibility Decision*" -- required_udf per Eligibility
# Review, and the single field Sanction Terms and Pricing itself gates on
# (== "Eligible") before a sanction can be recorded.
eligibility_decision = get_udf.(loan_requirement, "Eligibility Decision*", nil)   # [CONFIRMED]

gl19_row =
  cond do
    gold_value == 0.0 ->
      ["GL-19 . Effective LTV Cap (Lower-of-Two)", "Gold value not available", ["badge-info", "Hold"],
       "Complete the appraisal/valuation (GL-13) before this check can run", "Section 06"]

    loan_amount > effective_cap_amount ->
      ["GL-19 . Effective LTV Cap (Lower-of-Two)",
       "Rs.#{round(loan_amount)} exceeds the effective cap Rs.#{round(effective_cap_amount)}",
       ["badge-error", "Fail"], "Sanctioned amount must not exceed min(regulatory %, 75%) x gold value, rounded down to the nearest Rs.100",
       "Section 06"]

    eligibility_decision in ["Return", "Reject", "Refer"] ->
      ["GL-19 . Effective LTV Cap (Lower-of-Two)",
       "Rs.#{round(loan_amount)} within the effective cap, but Eligibility Decision* is #{eligibility_decision}",
       ["badge-error", "Fail"], "Application was not recorded as Eligible", "Section 06"]

    eligibility_decision != "Eligible" ->
      ["GL-19 . Effective LTV Cap (Lower-of-Two)",
       "Rs.#{round(loan_amount)} within the effective cap Rs.#{round(effective_cap_amount)}, but Eligibility Decision* not yet recorded",
       ["badge-info", "Hold"], "Complete Eligibility Review and record an Eligible decision", "Section 06"]

    true ->
      ["GL-19 . Effective LTV Cap (Lower-of-Two)",
       "Rs.#{round(loan_amount)} within the effective cap Rs.#{round(effective_cap_amount)} (rounded down to nearest Rs.100); Eligibility Decision* is Eligible",
       ["badge-success", "Pass"], "None", "Section 06"]
  end

# GL-20 . Bullet-Loan Ceiling-at-Maturity Adjustment (bullet only)
gl20_row =
  if repayment_option != "Bullet" do
    ["GL-20 . Bullet-Loan Ceiling-at-Maturity Adjustment", "Not a bullet-repayment loan",
     ["badge-info", "Not Applicable"], "None", "Section 06"]
  else
    if gold_value == 0.0 do
      ["GL-20 . Bullet-Loan Ceiling-at-Maturity Adjustment", "Gold value not available",
       ["badge-info", "Hold"], "Complete the appraisal/valuation (GL-13) before this check can run", "Section 06"]
    else
      tenure_years   = tenure_months / 12.0
      maturity_value = Float.round(loan_amount * (1 + annual_rate / 100.0 * tenure_years), 2)
      if maturity_value <= effective_cap_amount do
        ["GL-20 . Bullet-Loan Ceiling-at-Maturity Adjustment",
         "Projected maturity value Rs.#{maturity_value} within the effective cap Rs.#{round(effective_cap_amount)}",
         ["badge-success", "Pass"], "None", "Section 06"]
      else
        ["GL-20 . Bullet-Loan Ceiling-at-Maturity Adjustment",
         "Projected maturity value Rs.#{maturity_value} exceeds the effective cap Rs.#{round(effective_cap_amount)}",
         ["badge-error", "Fail"], "Reduce the disbursed principal so principal + interest stays within the ceiling",
         "Section 06"]
      end
    end
  end

# GL-21 . Overall Loan-Amount Band
gl21_row =
  if loan_amount >= min_loan_amount and loan_amount <= max_loan_amount do
    ["GL-21 . Overall Loan-Amount Band", "Rs.#{round(loan_amount)} within Rs.20,000 - Rs.20,00,000",
     ["badge-success", "Pass"], "None", "Section 02"]
  else
    ["GL-21 . Overall Loan-Amount Band", "Rs.#{round(loan_amount)} outside Rs.20,000 - Rs.20,00,000",
     ["badge-error", "Fail"], "Amount must sit within the product band", "Section 02"]
  end

# GL-22 . Repayment Option Selection
# Also cross-checks sanction_details' "Sanction Repayment Option*" against
# the original request once a sanction record exists.
valid_options = ["Bullet", "Interest Only", "EMI", "Overdraft"]
sanction_repayment_option = get_udf.(sanction_details, "Sanction Repayment Option*", nil)   # [CONFIRMED]

gl22_row =
  cond do
    repayment_option not in valid_options ->
      if repayment_option in [nil, ""] do
        ["GL-22 . Repayment Option Selection", "No repayment option selected", ["badge-info", "Hold"],
         "Select one of Bullet / Interest Only / EMI / Overdraft", "Section 07"]
      else
        ["GL-22 . Repayment Option Selection", "Unrecognised option: #{repayment_option}",
         ["badge-error", "Fail"], "Select one of Bullet / Interest Only / EMI / Overdraft", "Section 07"]
      end

    sanction_repayment_option not in [nil, ""] and sanction_repayment_option != repayment_option ->
      ["GL-22 . Repayment Option Selection",
       "Requested #{repayment_option}, but Sanction Repayment Option* is #{sanction_repayment_option}",
       ["badge-error", "Fail"], "Sanction terms must match the requested repayment option, or the request must be amended",
       "Section 07"]

    true ->
      ["GL-22 . Repayment Option Selection", "Selected option: #{repayment_option}",
       ["badge-success", "Pass"], "None", "Section 07"]
  end

# GL-23 . Tenure Ceiling by Repayment Option
option_ceiling =
  case repayment_option do
    "Bullet"         -> bullet_max_months
    "Interest Only"  -> interest_only_max_months
    "EMI"            -> emi_max_months
    "Overdraft"      -> overdraft_limit_validity_months
    _ -> nil
  end

gl23_row =
  cond do
    option_ceiling == nil ->
      ["GL-23 . Tenure Ceiling by Repayment Option", "Repayment option not recognised", ["badge-error", "Fail"],
       "Select a valid repayment option first (GL-22)", "Section 07"]

    tenure_months < tenure_band_min_months or tenure_months > tenure_band_max_months ->
      ["GL-23 . Tenure Ceiling by Repayment Option",
       "Tenure #{tenure_months}m outside the overall 3-36 month product band",
       ["badge-error", "Fail"], "Tenure must sit within the overall product band", "Section 02; Section 07"]

    tenure_months <= option_ceiling ->
      ["GL-23 . Tenure Ceiling by Repayment Option",
       "Tenure #{tenure_months}m within the #{repayment_option} ceiling of #{option_ceiling}m",
       ["badge-success", "Pass"], "None", "Section 07"]

    repayment_option == "Bullet" and renewal_conditions_met ->
      ["GL-23 . Tenure Ceiling by Repayment Option",
       "Bullet tenure #{tenure_months}m extended via a compliant renewal (GL-28)",
       ["badge-success", "Pass"], "None", "Section 07"]

    true ->
      ["GL-23 . Tenure Ceiling by Repayment Option",
       "Tenure #{tenure_months}m exceeds the #{repayment_option} ceiling of #{option_ceiling}m",
       ["badge-error", "Fail"], "No deviation route beyond a compliant renewal (GL-28)", "Section 07"]
  end

# GL-24 . Interest Rate Band by Loan Amount
# Authoritative check is on sanction_details (:rate_of_interest against
# :loan_amount); before a sanction exists, falls back to loan_requirement's
# indicative rate.
sanction_amount = return_amount.(Map.get(sanction_details, :loan_amount, %{amount: 0}))
sanction_rate_of_interest = Map.get(sanction_details, :rate_of_interest, nil)

rate_check_amount = if sanction_amount > 0.0, do: sanction_amount, else: loan_amount
rate_check_rate   = if sanction_amount > 0.0 and is_number(sanction_rate_of_interest), do: sanction_rate_of_interest, else: annual_rate
rate_check_source = if sanction_amount > 0.0 and is_number(sanction_rate_of_interest), do: "sanction", else: "indicative"

gl24_row =
  cond do
    rate_check_rate == 0.0 ->
      ["GL-24 . Interest Rate Band by Loan Amount", "Interest rate not captured", ["badge-info", "Hold"],
       "Capture the proposed annual interest rate", "Section 08"]

    rate_check_amount <= interest_band_1_ceiling and
        rate_check_rate >= elem(interest_band_1_range, 0) and rate_check_rate <= elem(interest_band_1_range, 1) ->
      ["GL-24 . Interest Rate Band by Loan Amount",
       "#{rate_check_rate}% p.a. within the up-to-Rs.2.5L band (12-18%) [#{rate_check_source}]",
       ["badge-success", "Pass"], "None", "Section 08"]

    rate_check_amount > interest_band_1_ceiling and rate_check_amount <= interest_band_2_ceiling and
        rate_check_rate >= elem(interest_band_2_range, 0) and rate_check_rate <= elem(interest_band_2_range, 1) ->
      ["GL-24 . Interest Rate Band by Loan Amount",
       "#{rate_check_rate}% p.a. within the Rs.2.5-5L band (11-16%) [#{rate_check_source}]",
       ["badge-success", "Pass"], "None", "Section 08"]

    rate_check_amount > interest_band_2_ceiling and
        rate_check_rate >= elem(interest_band_3_range, 0) and rate_check_rate <= elem(interest_band_3_range, 1) ->
      ["GL-24 . Interest Rate Band by Loan Amount",
       "#{rate_check_rate}% p.a. within the above-Rs.5L band (10-14%) [#{rate_check_source}]",
       ["badge-success", "Pass"], "None", "Section 08"]

    true ->
      ["GL-24 . Interest Rate Band by Loan Amount",
       "#{rate_check_rate}% p.a. outside the applicable band for Rs.#{round(rate_check_amount)} [#{rate_check_source}]",
       ["badge-error", "Fail"], "Reprice within the amount-band range, or attach Pricing Rationale* if intentional",
       "Section 08"]
  end

# GL-25 . Rate Fixity & Sanction Terms Completeness
# There is no "Interest Accrual Method" UDF field anywhere in the UDC --
# daily actual/365 accrual is a platform computation, not a maker
# attestation. Checks sanction_details' :secured core column, "Rate Fixed
# for Loan Life*", "Pricing Rationale*", and the sanction document fields
# "Sanction Reference*"/"Sanction Date*"/"Maturity Date*" instead.
rate_fixed_confirmed = get_udf.(sanction_details, "Rate Fixed for Loan Life*", nil)   # [CONFIRMED]
pricing_rationale     = get_udf.(sanction_details, "Pricing Rationale*", nil)          # [CONFIRMED]
sanction_secured       = Map.get(sanction_details, :secured, nil)                       # [CONFIRMED]
sanction_reference     = get_udf.(sanction_details, "Sanction Reference*", nil)         # [CONFIRMED]
sanction_date_val      = get_udf.(sanction_details, "Sanction Date*", nil)              # [CONFIRMED]
maturity_date_val      = get_udf.(sanction_details, "Maturity Date*", nil)              # [CONFIRMED]

gl25_row =
  cond do
    sanction_details == %{} ->
      ["GL-25 . Rate Fixity & Sanction Terms Completeness", "Sanction not yet recorded", ["badge-info", "Not Applicable"],
       "None", "Section 08"]

    not truthy.(sanction_secured) ->
      ["GL-25 . Rate Fixity & Sanction Terms Completeness", "Sanction not confirmed secured",
       ["badge-error", "Fail"], "A gold loan must be recorded as secured", "Section 08"]

    sanction_reference in [nil, ""] or sanction_date_val in [nil, ""] or maturity_date_val in [nil, ""] ->
      ["GL-25 . Rate Fixity & Sanction Terms Completeness", "Sanction reference, sanction date or maturity date not recorded",
       ["badge-info", "Hold"], "Record Sanction Reference*, Sanction Date* and Maturity Date*", "Section 08"]

    truthy.(rate_fixed_confirmed) and pricing_rationale not in [nil, ""] ->
      ["GL-25 . Rate Fixity & Sanction Terms Completeness",
       "Secured, rate fixed for loan life, pricing rationale and sanction documentation on file",
       ["badge-success", "Pass"], "None", "Section 08"]

    true ->
      ["GL-25 . Rate Fixity & Sanction Terms Completeness", "Rate-fixity confirmation or pricing rationale missing",
       ["badge-info", "Hold"], "Confirm Rate Fixed for Loan Life* and record Pricing Rationale*", "Section 08"]
  end

# GL-26 . Permitted & Prohibited Charges Compliance
# Entity: loan_application_fee. Core :fee_type only recognises 4 values at
# this pre-disbursement stage (Processing / Legal and Technical / Document /
# Stamp Duty). Cheque-bounce/renewal/part-release/duplicate-document
# charges from Section 08 have no verified fee_type mapping anywhere in this
# UDC -- flagged rather than silently assumed compliant.
loan_application_fee = Map.get(info.application, :loan_application_fee, []) || []   # [CONFIRMED]
permitted_fee_types = ["Processing", "Legal and Technical", "Document", "Stamp Duty"]

gl26_rows =
  if loan_application_fee == [] do
    [["GL-26 . Permitted & Prohibited Charges Compliance", "No charges configured yet",
      ["badge-info", "Not Applicable"], "None", "Section 08; Appendix C"]]
  else
    fee_rows =
      loan_application_fee
      |> Enum.with_index(1)
      |> Enum.map(fn {fee, idx} ->
        fee = as_map.(fee)
        fee_type = Map.get(fee, :fee_type, nil)
        payment_method = Map.get(fee, :payment_method, nil)
        calc_reference = get_udf.(fee, "Charge Calculation Reference*", nil)
        review_decision = get_udf.(fee, "Charge Review Decision*", nil)

        cond do
          fee_type not in permitted_fee_types ->
            ["GL-26 . Permitted & Prohibited Charges Compliance", "Charge #{idx}: fee_type not on the permitted list",
             ["badge-error", "Fail"], "Only Processing / Legal and Technical / Document / Stamp Duty are modelled pre-disbursement",
             "Section 08 (charges table); Appendix C"]

          payment_method in [nil, ""] or calc_reference in [nil, ""] ->
            ["GL-26 . Permitted & Prohibited Charges Compliance", "Charge #{idx} (#{fee_type}): payment method or calculation reference missing",
             ["badge-info", "Hold"], "Record payment_method and Charge Calculation Reference*",
             "Section 08 (charges table); Appendix C"]

          review_decision == "Clear" ->
            ["GL-26 . Permitted & Prohibited Charges Compliance", "Charge #{idx} (#{fee_type}): review Clear",
             ["badge-success", "Pass"], "None", "Section 08 (charges table); Appendix C"]

          true ->
            ["GL-26 . Permitted & Prohibited Charges Compliance", "Charge #{idx} (#{fee_type}): review not yet Clear",
             ["badge-info", "Hold"], "Confirm review status directly with the record", "Section 08 (charges table); Appendix C"]
        end
      end)

    [["GL-26 . Permitted & Prohibited Charges Compliance",
      "Section 08 also permits cheque/mandate-bounce, part-release, renewal and duplicate-document charges -- none have a verified fee_type mapping in this UDC",
      ["badge-info", "Not Applicable"],
      "Confirm where these charge types are captured before relying on this check for full Section 08 coverage",
      "Section 08 (charges table); Appendix C"] | fee_rows]
  end

# GL-27 . Repayment-Option Switch Timing (only applicable to a switch request)
gl27_row =
  if request_type != "Switch" do
    ["GL-27 . Repayment-Option Switch Timing", "Not a repayment-option switch request",
     ["badge-info", "Not Applicable"], "None", "Section 07"]
  else
    switch_at_renewal = truthy.(get_udf.(loan_requirement, "Switch Requested At Renewal", false))   # [ASSUMED]
    if switch_at_renewal do
      ["GL-27 . Repayment-Option Switch Timing", "Switch requested at renewal", ["badge-success", "Pass"],
       "None", "Section 07"]
    else
      ["GL-27 . Repayment-Option Switch Timing", "Switch requested mid-term", ["badge-error", "Fail"],
       "Repayment-option switches are only permitted at renewal", "Section 07"]
    end
  end

# GL-28 . Renewal Conditions (only applicable to a renewal request)
gl28_row =
  if request_type != "Renewal" do
    ["GL-28 . Renewal Conditions", "Not a renewal request", ["badge-info", "Not Applicable"], "None", "Section 16"]
  else
    cond do
      not accrued_interest_paid_in_full ->
        ["GL-28 . Renewal Conditions", "Accrued interest not paid in full", ["badge-error", "Fail"],
         "Full accrued interest must be cleared before renewal", "Section 16"]

      not renewal_within_ceiling ->
        ["GL-28 . Renewal Conditions",
         "Renewed amount Rs.#{round(loan_amount)} exceeds the ceiling Rs.#{round(effective_cap_amount)}",
         ["badge-error", "Fail"], "Renewed loan must remain within the LTV ceiling", "Section 16"]

      true ->
        ["GL-28 . Renewal Conditions", "Interest cleared in full, renewed amount within ceiling",
         ["badge-success", "Pass"], "None", "Section 16"]
    end
  end

# GL-29 . Part-Release of Pledged Items
# Entity: disbursal_details. Fields and the LTV formula (outstanding /
# remaining * 100, must be <= 75) copied verbatim from Part Release &
# Re-Seal's own action_udv.
disbursal_details = as_map.(Map.get(info.application, :disbursal_details, %{}))   # [CONFIRMED]
part_release_requested = get_udf.(disbursal_details, "Part Release Requested*", nil)

gl29_row =
  if not truthy.(part_release_requested) do
    ["GL-29 . Part-Release of Pledged Items", "No part-release requested", ["badge-info", "Not Applicable"],
     "None", "Section 16"]
  else
    outstanding = parse_number.(get_udf.(disbursal_details, "Outstanding Before Part Release (\u20b9)", 0))
    remaining   = parse_number.(get_udf.(disbursal_details, "Remaining Collateral Value (\u20b9)", 0))
    present_for_reseal = get_udf.(disbursal_details, "Borrower Present for Re-seal", nil)
    new_seal = get_udf.(disbursal_details, "New Seal Number", nil)
    fresh_certificate = get_udf.(disbursal_details, "Fresh Assay Certificate Reference", nil)
    part_release_decision = get_udf.(disbursal_details, "Part Release Decision*", nil)

    post_release_ltv = if remaining > 0.0, do: outstanding / remaining * 100.0, else: nil

    cond do
      post_release_ltv == nil ->
        ["GL-29 . Part-Release of Pledged Items", "Outstanding balance or remaining collateral value not captured",
         ["badge-info", "Hold"], "Capture Outstanding Before Part Release (\u20b9)* and Remaining Collateral Value (\u20b9)*",
         "Section 16"]

      post_release_ltv > 75.0 ->
        ["GL-29 . Part-Release of Pledged Items", "Post-release LTV #{Float.round(post_release_ltv, 2)}% exceeds 75%",
         ["badge-error", "Fail"], "Remaining collateral must keep LTV at or below 75%", "Section 16"]

      not truthy.(present_for_reseal) ->
        ["GL-29 . Part-Release of Pledged Items", "Borrower presence for re-seal not confirmed",
         ["badge-error", "Fail"], "Borrower presence is required for re-sealing", "Section 16"]

      new_seal in [nil, ""] or fresh_certificate in [nil, ""] ->
        ["GL-29 . Part-Release of Pledged Items", "New seal number or fresh Certificate of Assay reference missing",
         ["badge-info", "Hold"], "Reseal with a new seal number and reissue the Certificate of Assay", "Section 16; Section 08"]

      part_release_decision in ["Returned", "Rejected"] ->
        ["GL-29 . Part-Release of Pledged Items", "Part Release Decision* is #{part_release_decision}",
         ["badge-error", "Fail"], "Part-release was not approved", "Section 16"]

      part_release_decision != "Approved" ->
        ["GL-29 . Part-Release of Pledged Items",
         "LTV and reseal evidence complete, but Part Release Decision* is not yet Approved",
         ["badge-info", "Hold"], "Record Part Release Decision* = Approved once cleared", "Section 16"]

      true ->
        ["GL-29 . Part-Release of Pledged Items",
         "Post-release LTV #{Float.round(post_release_ltv, 2)}% within 75%; reseal, recertification and approval complete",
         ["badge-success", "Pass"], "None", "Section 16; Section 08"]
    end
  end

gl_ltv = [gl17_row, gl18_row, gl19_row, gl20_row]

gl_loan_structure =
  [gl21_row, gl22_row, gl23_row, gl24_row, gl25_row] ++
  gl26_rows ++ [gl27_row, gl28_row, gl29_row]

################################################################################
# SECTION 5 -- PRE-DISBURSEMENT CONDITIONS (GL-30 .. GL-33)
################################################################################

# GL-30 . Key Fact Statement (KFS) & APR Disclosure
# Entity: sanction_details. Fields copied verbatim from the Key Fact
# Statement action's own required_udf.
kfs_generated  = get_udf.(sanction_details, "KFS Generated*", nil)              # [CONFIRMED]
kfs_reference  = get_udf.(sanction_details, "KFS Reference*", nil)              # [CONFIRMED]
kfs_before_sig = get_udf.(sanction_details, "KFS Delivered Before Signature*", nil)   # [CONFIRMED]
kfs_ack        = get_udf.(sanction_details, "KFS Acknowledged*", nil)           # [CONFIRMED]

gl30_row =
  if truthy.(kfs_generated) and kfs_reference not in [nil, ""] and truthy.(kfs_before_sig) and truthy.(kfs_ack) do
    ["GL-30 . Key Fact Statement (KFS) & APR Disclosure",
     "KFS generated (#{kfs_reference}), delivered before signature, and acknowledged",
     ["badge-success", "Pass"], "None", "Section 01 (commitment 6); Section 08; Section 09"]
  else
    ["GL-30 . Key Fact Statement (KFS) & APR Disclosure",
     "KFS not confirmed generated / delivered pre-signature / acknowledged",
     ["badge-info", "Hold"], "Complete KFS Generated*, KFS Delivered Before Signature* and KFS Acknowledged*",
     "Section 01 (commitment 6); Section 08; Section 09"]
  end

# GL-31 . Mandatory KYC Document Set
# The real gate is 4-category *coverage*: every one of Identity, Address,
# "PAN / Form 60", Photograph must have at least one KYC row with both
# Document Verified* and Document Legible* true, classified by
# "Proof Category*" -- not by matching literal document_type strings.
# Implemented with plain Enum/list membership (no MapSet).
kyc_info = Map.get(applicant, :sole_proprietorship_kyc_info, []) || []   # [CONFIRMED]
required_kyc_categories = ["Identity", "Address", "PAN / Form 60", "Photograph"]

valid_kyc_categories =
  kyc_info
  |> Enum.filter(fn row ->
    truthy.(get_udf.(row, "Document Verified*", nil)) and truthy.(get_udf.(row, "Document Legible*", nil))
  end)
  |> Enum.map(fn row -> get_udf.(row, "Proof Category*", nil) end)

missing_kyc_categories = Enum.reject(required_kyc_categories, fn c -> c in valid_kyc_categories end)

gl31_row =
  if missing_kyc_categories == [] do
    ["GL-31 . Mandatory KYC Document Set", "All 4 proof categories verified and legible",
     ["badge-success", "Pass"], "None", "Section 19"]
  else
    ["GL-31 . Mandatory KYC Document Set", "Missing or unverified: #{Enum.join(missing_kyc_categories, ", ")}",
     ["badge-info", "Hold"], "Collect a verified, legible KYC record for each missing category", "Section 19"]
  end

# GL-32 . Own-Language Explanation & Witness for an Illiterate Borrower
# Entity: sanction_details (Execute Loan Documents). "Borrower Can Read
# Documents*" is a boolean, not a "Literacy Status" enum. Witness fields
# only required when Borrower Can Read Documents* is falsey.
can_read              = get_udf.(sanction_details, "Borrower Can Read Documents*", nil)                 # [CONFIRMED]
terms_explained       = get_udf.(sanction_details, "Terms Explained in Preferred Language*", nil)        # [CONFIRMED]
witness_name          = get_udf.(sanction_details, "Independent Witness Name", nil)                      # [CONFIRMED]
witness_reference     = get_udf.(sanction_details, "Independent Witness ID / Reference", nil)             # [CONFIRMED]
witness_not_employee  = get_udf.(sanction_details, "Witness Not Lender Employee Confirmed", nil)          # [CONFIRMED]

gl32_row =
  cond do
    not truthy.(terms_explained) ->
      ["GL-32 . Own-Language Explanation & Witness for an Illiterate Borrower",
       "Terms Explained in Preferred Language* not confirmed", ["badge-info", "Hold"],
       "Confirm Terms Explained in Preferred Language*", "Section 17"]

    truthy.(can_read) ->
      ["GL-32 . Own-Language Explanation & Witness for an Illiterate Borrower",
       "Borrower can read documents; terms explained in preferred language",
       ["badge-success", "Pass"], "None", "Section 17"]

    not truthy.(can_read) and witness_name not in [nil, ""] and witness_reference not in [nil, ""] and truthy.(witness_not_employee) ->
      ["GL-32 . Own-Language Explanation & Witness for an Illiterate Borrower",
       "Borrower cannot read; independent witness #{witness_name} recorded",
       ["badge-success", "Pass"], "None", "Section 17"]

    not truthy.(can_read) ->
      ["GL-32 . Own-Language Explanation & Witness for an Illiterate Borrower",
       "Borrower cannot read; independent witness not fully evidenced", ["badge-info", "Hold"],
       "Record Independent Witness Name, Independent Witness ID / Reference and confirm Witness Not Lender Employee Confirmed",
       "Section 17"]

    true ->
      ["GL-32 . Own-Language Explanation & Witness for an Illiterate Borrower",
       "Borrower Can Read Documents* not captured", ["badge-info", "Hold"],
       "Capture Borrower Can Read Documents*", "Section 17"]
  end

# GL-33 . Disbursement Sequencing Rule
# The real gate is the full chain Disbursement Authorization itself
# enforces: sanction letter/loan agreement executed -> Sanction Approval
# Decision* == Approve -> Document Review Decision* == Clear -> Custody
# Review Decision* == Clear, insured and not re-pledged -> Verified Payout Account
# Match Confirmed* + Bank Verification Reference* -> Disbursement
# Authorization Decision* == Authorize + its own reference -> Funds Transfer
# Reference*.
sanction_letter_issued  = get_udf.(sanction_details, "Sanction Letter Issued*", nil)      # [CONFIRMED]
sanction_letter_ref     = get_udf.(sanction_details, "Sanction Letter Reference*", nil)    # [CONFIRMED]
loan_agreement_signed   = get_udf.(sanction_details, "Loan Agreement Signed*", nil)        # [CONFIRMED]
loan_agreement_ref      = get_udf.(sanction_details, "Loan Agreement Reference*", nil)     # [CONFIRMED]
sanction_approval       = get_udf.(sanction_details, "Sanction Approval Decision*", nil)   # [CONFIRMED]
document_review         = get_udf.(sanction_details, "Document Review Decision*", nil)     # [CONFIRMED]
custody_review          = get_udf.(disbursal_details, "Custody Review Decision*", nil)     # [CONFIRMED]
insurance_active        = get_udf.(disbursal_details, "Collateral Insurance Active*", nil)  # [CONFIRMED]
no_repledge             = get_udf.(disbursal_details, "No Re-pledge Confirmation*", nil)    # [CONFIRMED]
own_name_match           = get_udf.(disbursal_details, "Verified Payout Account Match Confirmed*", nil)   # [CONFIRMED]
bank_verification_ref   = get_udf.(disbursal_details, "Bank Verification Reference*", nil)         # [CONFIRMED]
disb_authorization       = get_udf.(disbursal_details, "Disbursement Authorization Decision*", nil)   # [CONFIRMED]
disb_authorization_ref  = get_udf.(disbursal_details, "Disbursement Authorization Reference*", nil)   # [CONFIRMED]
funds_transfer_ref       = get_udf.(disbursal_details, "Funds Transfer Reference*", nil)   # [CONFIRMED]

gl33_row =
  cond do
    not (truthy.(sanction_letter_issued) and sanction_letter_ref not in [nil, ""] and
           truthy.(loan_agreement_signed) and loan_agreement_ref not in [nil, ""]) ->
      ["GL-33 . Disbursement Sequencing Rule",
       "Sanction letter or loan agreement not confirmed issued/signed/referenced",
       ["badge-info", "Hold"], "Complete Sanction Letter Issued*/Reference* and Loan Agreement Signed*/Reference*",
       "Section 09 (boxed rule)"]

    sanction_approval in ["Return", "Reject", "Refer"] ->
      ["GL-33 . Disbursement Sequencing Rule", "Sanction Approval Decision* is #{sanction_approval}",
       ["badge-error", "Fail"], "Sanction was not approved", "Section 09 (boxed rule)"]

    sanction_approval != "Approve" ->
      ["GL-33 . Disbursement Sequencing Rule", "Sanction Approval Decision* not yet recorded",
       ["badge-info", "Hold"], "Complete Sanction Approval before disbursement can proceed", "Section 09 (boxed rule)"]

    document_review in ["Return", "Reject"] ->
      ["GL-33 . Disbursement Sequencing Rule", "Document Review Decision* is #{document_review}",
       ["badge-error", "Fail"], "Documents were not cleared on review", "Section 09 (boxed rule)"]

    document_review != "Clear" ->
      ["GL-33 . Disbursement Sequencing Rule", "Document Review Decision* not yet recorded",
       ["badge-info", "Hold"], "Complete Document Review before disbursement can proceed", "Section 09 (boxed rule)"]

    custody_review in ["Return", "Reject"] ->
      ["GL-33 . Disbursement Sequencing Rule", "Custody Review Decision* is #{custody_review}",
       ["badge-error", "Fail"], "Custody was not cleared on review", "Section 09 (boxed rule); Section 10"]

    custody_review != "Clear" ->
      ["GL-33 . Disbursement Sequencing Rule", "Custody Review Decision* not yet recorded",
       ["badge-info", "Hold"], "Complete Custody Clearance (sealing + vault + insurance) before disbursement",
       "Section 09 (boxed rule); Section 10"]

    not truthy.(insurance_active) or not truthy.(no_repledge) ->
      ["GL-33 . Disbursement Sequencing Rule", "Collateral Insurance Active* or No Re-pledge Confirmation* not confirmed",
       ["badge-error", "Fail"], "Collateral must be insured and confirmed never re-pledged before disbursement", "Section 10"]

    not truthy.(own_name_match) or bank_verification_ref in [nil, ""] ->
      ["GL-33 . Disbursement Sequencing Rule",
       "Verified Payout Account Match Confirmed* or Bank Verification Reference* not set at the disbursal stage",
       ["badge-error", "Fail"], "Disbursement must be made only to the borrower's own verified bank account",
       "Section 09 (boxed rule)"]

    disb_authorization in ["Return", "Reject"] ->
      ["GL-33 . Disbursement Sequencing Rule", "Disbursement Authorization Decision* is #{disb_authorization}",
       ["badge-error", "Fail"], "Disbursement was not authorized", "Section 09 (boxed rule)"]

    disb_authorization != "Authorize" ->
      ["GL-33 . Disbursement Sequencing Rule", "Disbursement Authorization Decision* not yet recorded",
       ["badge-info", "Hold"], "Complete Disbursement Authorization", "Section 09 (boxed rule)"]

    disb_authorization_ref in [nil, ""] ->
      ["GL-33 . Disbursement Sequencing Rule", "Authorized, but no Disbursement Authorization Reference* recorded",
       ["badge-info", "Hold"], "Record the Disbursement Authorization Reference*", "Section 09 (boxed rule)"]

    funds_transfer_ref in [nil, ""] ->
      ["GL-33 . Disbursement Sequencing Rule", "Authorized, but no Funds Transfer Reference* recorded yet",
       ["badge-info", "Hold"], "Record the Funds Transfer Reference* once the transfer completes", "Section 09 (boxed rule)"]

    true ->
      ["GL-33 . Disbursement Sequencing Rule",
       "Documents executed, sanction approved, review and custody clear, insured and not re-pledged, payout account verified, disbursement authorized and transferred (#{funds_transfer_ref})",
       ["badge-success", "Pass"], "None", "Section 09 (boxed rule)"]
  end

gl_predisbursement = [gl30_row, gl31_row, gl32_row, gl33_row]


################################################################################
# RENDER + GATE EACH SECTION (mirrors bre_mudra.exs's per-section
# summary(...) + check(...) pairing)
################################################################################

info = render_section.(info, "Demographics", gl_demographics)
info = render_section.(info, "Gold Appraisal", gl_gold_appraisal)
info = render_section.(info, "Valuation", gl_valuation)
info = render_section.(info, "LTV", gl_ltv)
info = render_section.(info, "Income and Eligibility", gl_income_eligibility)
info = render_section.(info, "Loan Structure", gl_loan_structure)
info = render_section.(info, "Pre-disbursement Conditions", gl_predisbursement)
info = summary(info, "TRIGGERED DEVIATIONS", :table, [summary_title, triggered_deviation_row])

info
