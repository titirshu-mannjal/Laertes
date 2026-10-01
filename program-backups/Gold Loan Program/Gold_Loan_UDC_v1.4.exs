# =============================================================================
# MANJIL TECHNOLOGIES DASH UDC — GOLD LOAN v1.4
# Policy version: 1.0 | Lifecycle: Application Creation through Release of Pledge
# Focused action layouts; computed UDF outputs are persisted by active UDV.
# originator performs maker/checker operations through sanction; lender performs
# maker/checker operations from eligibility through post-disbursal monitoring.
# =============================================================================

alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
alias DashWeb.Utils.Layout, as: LayoutUtils

gl_product = "Gold Loan"
gl_policy_version = "1.0"
gl_udc_release = "1.4"
gl_min_amount = 20_000
gl_max_amount = 2_000_000
gl_income_threshold = 250_000
gl_lender_ltv_cap = 75.0

gl_policy_registry = [
  %{
    id: "GL-P001",
    requirement: "Applicant is an individual resident Indian",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Eligibility",
    owner_entity: "application",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P002",
    requirement: "Applicant is at least 18 on the application date",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Eligibility",
    owner_entity: "sole_proprietorships",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P003",
    requirement: "Applicant is not older than 70 on the maturity date",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Eligibility",
    owner_entity: "sole_proprietorships",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P004",
    requirement: "Applicant has a bank account in the applicant's own name",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Eligibility",
    owner_entity: "disbursal_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P005",
    requirement: "Applicant supplies an OVD, PAN or Form 60, address proof and photograph",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "KYC",
    owner_entity: "sole_proprietorship_kyc_info",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P006",
    requirement: "Gold is owned by the borrower or supported by the permitted family-owner route",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Ownership",
    owner_entity: "application",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P007",
    requirement: "Loan proceeds are not used to buy gold or silver in any form",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Eligibility",
    owner_entity: "application",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P008",
    requirement: "Requested amount is at least INR 20,000",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Loan request",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P009",
    requirement: "Requested amount is not more than INR 20,00,000",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Loan request",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P010",
    requirement: "Income assessment is not required at or below INR 2,50,000",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Conditional assessment",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P011",
    requirement: "Income evidence is required above INR 2,50,000",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Conditional assessment",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P012",
    requirement: "Permitted income evidence is ITR, bank statements or credit-officer discussion",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Conditional assessment",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P013",
    requirement: "Bullet tenure is not more than 12 months",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Repayment",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P014",
    requirement: "Interest-only tenure is not more than 24 months",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Repayment",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P015",
    requirement: "EMI tenure is not more than 36 months",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Repayment",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P016",
    requirement: "Overdraft limit is valid for 12 months",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Repayment",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P017",
    requirement:
      "Repayment option may change only at renewal, not during this configured journey",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Repayment",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P018",
    requirement: "Only jewellery, ornaments and eligible gold coins are accepted",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Collateral",
    owner_entity: "property_info",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P019",
    requirement: "Bars, biscuits, bullion, ETFs, mutual funds and silver are rejected",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Collateral",
    owner_entity: "property_info",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P020",
    requirement: "Every accepted item is at least 18 carat",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Assay",
    owner_entity: "property_info",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P021",
    requirement: "Gold coins are capped at 50 grams across all lender gold loans",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Exposure",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P022",
    requirement: "Gold ornaments are capped at 1,000 grams across all lender gold loans",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Exposure",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P023",
    requirement: "The borrower is present during appraisal",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Assay",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P024",
    requirement: "Two independent officers test and weigh the collateral",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Assay",
    owner_entity: "property_info",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P025",
    requirement: "The second officer is independently identifiable",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Assay",
    owner_entity: "property_info",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P026",
    requirement: "Gross weight is recorded item by item",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Assay",
    owner_entity: "property_info",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P027",
    requirement: "Stones, gems, lac, wax, thread, clasps and enamel are deducted",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Assay",
    owner_entity: "property_info",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P028",
    requirement: "Net gold weight equals gross weight less all non-gold deductions",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Assay",
    owner_entity: "property_info",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P029",
    requirement: "Standard 22-carat weight equals net weight multiplied by carat divided by 22",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Valuation",
    owner_entity: "property_info",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P030",
    requirement: "Every item carries a photograph and damage notes",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Assay",
    owner_entity: "property_info",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P031",
    requirement: "Certificate of Assay is issued before the loan",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Documents",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P032",
    requirement:
      "Certificate contains purity, gross/net weight, deductions, damage, photograph and value",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Documents",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P033",
    requirement: "Applied gold rate is lower of previous close and 30-day average",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Valuation",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P034",
    requirement: "Gold rate source and rate date are retained",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Valuation",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P035",
    requirement: "Collateral value equals standard 22-carat weight multiplied by applied rate",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Valuation",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P036",
    requirement: "Regulatory LTV is 85 percent through INR 2,50,000 aggregate exposure",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "LTV",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P037",
    requirement: "Regulatory LTV is 80 percent from INR 2,50,001 through INR 5,00,000",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "LTV",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P038",
    requirement: "Regulatory LTV is 75 percent above INR 5,00,000",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "LTV",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P039",
    requirement: "Lender LTV is capped at 75 percent",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "LTV",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P040",
    requirement: "Applied LTV is lower of regulatory and lender caps",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "LTV",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P041",
    requirement: "Eligible amount is rounded down to the nearest INR 100",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "LTV",
    owner_entity: "loan_requirement",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P042",
    requirement: "Bullet principal and interest remain within maturity LTV",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "LTV",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P043",
    requirement: "Interest accrues daily on actual outstanding using actual/365",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Pricing",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P044",
    requirement: "Interest rate is fixed for the life of the loan",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Pricing",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P045",
    requirement: "Rate is 12 to 18 percent through INR 2,50,000",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Pricing",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P046",
    requirement: "Rate is 11 to 16 percent from INR 2,50,001 through INR 5,00,000",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Pricing",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P047",
    requirement: "Rate is 10 to 14 percent above INR 5,00,000",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Pricing",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P048",
    requirement: "Exact within-band rate requires an approved pricing rationale",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Pricing",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P049",
    requirement: "Processing charge is 0.50 percent plus GST",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Fees",
    owner_entity: "loan_application_fee",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P050",
    requirement: "Testing and valuation charge is INR 250 plus GST per packet",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Fees",
    owner_entity: "loan_application_fee",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P051",
    requirement: "Documentation charge is INR 250 plus GST",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Fees",
    owner_entity: "loan_application_fee",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P052",
    requirement: "Stamp duty is actual state charge",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Fees",
    owner_entity: "loan_application_fee",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P053",
    requirement: "No unlisted charge is collected",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Fees",
    owner_entity: "loan_application_fee",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P054",
    requirement: "KFS carries APR and charges before signature",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Documents",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P055",
    requirement: "Sanction letter, agreement and Certificate of Assay are issued or executed",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Documents",
    owner_entity: "sanction_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P056",
    requirement: "Packet is sealed tamper-evidently in the borrower's presence",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Custody",
    owner_entity: "disbursal_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P057",
    requirement: "Two officers sign the sealed packet",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Custody",
    owner_entity: "disbursal_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P058",
    requirement: "Seal number appears in the record",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Custody",
    owner_entity: "disbursal_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P059",
    requirement: "Packet is stored in the lender's own branch vault",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Custody",
    owner_entity: "disbursal_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P060",
    requirement: "Vault is under joint lock and lender staff control",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Custody",
    owner_entity: "disbursal_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P061",
    requirement: "Collateral is insured and never re-pledged",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Custody",
    owner_entity: "disbursal_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P062",
    requirement: "Funds do not move before documents and custody gates are complete",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Disbursement",
    owner_entity: "disbursal_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P063",
    requirement: "Disbursement is made only to the borrower's own bank account",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Disbursement",
    owner_entity: "disbursal_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P064",
    requirement: "Net disbursement equals sanction less permitted deductions",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Disbursement",
    owner_entity: "disbursal_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  },
  %{
    id: "GL-P065",
    requirement: "Transfer reference and authorization reference are retained",
    source_class: :policy,
    policy_version: "1.0",
    control_family: "Disbursement",
    owner_entity: "disbursal_details",
    missing_state: :block_and_return,
    failure_state: :block,
    override_state: :not_configured,
    audit_required: true
  }
]

# =============================================================================
# ACTION: Borrower Details
# Owner entity: sole_proprietorships; layout: sole_proprietorships; module: DashWeb.SoleProprietorship.SoleProprietorshipLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

borrower_profile_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = [:name, :dob, :mobile_number, :nationality, :applicant_type]
      required_udf = ["Borrower Role*", "Resident Indian Declaration*", "Gold Owner*"]

      scoped_udf = [
        Map.new([
          {"name", "Borrower Role*"},
          {"type", "options"},
          {"prompt", "Select Borrower Role"},
          {"options", ["Primary Borrower", "Co-Borrower / Family Owner"]}
        ]),
        Map.new([{"name", "Resident Indian Declaration*"}, {"type", "boolean"}]),
        Map.new([{"name", "Gold Owner*"}, {"type", "boolean"}]),
        Map.new([
          {"name", "Gold Owner Consent Route"},
          {"type", "options"},
          {"prompt", "Select Gold Owner Consent Route"},
          {"options", ["Not Applicable", "Joined as Applicant", "Written Consent with KYC"]}
        ])
      ]

      scoped_layout =
        DashWeb.SoleProprietorship.SoleProprietorshipLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] ->
          field in [
            "name",
            "applicant_type",
            "relationship_with_applicant",
            "dob",
            "gender",
            "marital_status",
            "father_name",
            "mother_name",
            "spouse_name",
            "mobile_number",
            "alternate_mobile_number",
            "email",
            "nationality",
            "current_address",
            "current_address_is_permanent_address",
            "permanent_address",
            "udfd",
            "attachments"
          ]
        end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        cs
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Borrower Details record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Borrower Details",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Name",
                render: fn rec ->
                  format_value.(Map.get(rec, :name) || Map.get(rec, "name"))
                end
              },
              %{
                label: "Role",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Borrower Role*"))
                end
              },
              %{
                label: "DOB",
                render: fn rec ->
                  format_value.(Map.get(rec, :dob) || Map.get(rec, "dob"))
                end
              },
              %{
                label: "Nationality",
                render: fn rec ->
                  format_value.(Map.get(rec, :nationality) || Map.get(rec, "nationality"))
                end
              },
              AttachmentHelpers.column("sole_proprietorships")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.SoleProprietorship.SoleProprietorshipLive.FormComponent,
                inner_id: "gl_borrower_details-" <> to_string(application_id || :new),
                layout_key: "sole_proprietorships",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_new: fn _context ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                }
              end,
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    sole_proprietorship: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_borrower_details",
          ["text", "Borrower Details"],
          [
            "multi",
            [
              [
                "text",
                "Add or edit the borrower and any family gold owner. Address and relationship details stay on the borrower record.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

borrower_profile_encoded = borrower_profile_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Gold Ownership and End-use
# Owner entity: loan_requirement; layout: loan_requirement; module: DashWeb.LoanRequirementLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

ownership_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        case Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") do
          nil -> []
          record -> [record]
        end

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []

      required_udf = [
        "Gold Ownership Basis*",
        "Gold Already Pledged Elsewhere*",
        "Prohibited End-use Declaration Confirmed*"
      ]

      scoped_udf = [
        Map.new([
          {"name", "Gold Ownership Basis*"},
          {"type", "options"},
          {"prompt", "Select Gold Ownership Basis"},
          {"options",
           ["Self-owned", "Family owner joined as applicant", "Family owner written consent"]}
        ]),
        Map.new([{"name", "Family Owner Name"}, {"type", "text"}]),
        Map.new([
          {"name", "Family Owner Relationship"},
          {"type", "options"},
          {"prompt", "Select Family Owner Relationship"},
          {"options",
           [
             "Spouse",
             "Father",
             "Mother",
             "Son",
             "Daughter",
             "Brother",
             "Sister",
             "Other Family Member"
           ]}
        ]),
        Map.new([{"name", "Family-owner Consent Collected"}, {"type", "boolean"}]),
        Map.new([{"name", "Gold Already Pledged Elsewhere*"}, {"type", "boolean"}]),
        Map.new([{"name", "Prohibited End-use Declaration Confirmed*"}, {"type", "boolean"}]),
        Map.new([{"name", "Preferred Communication Language"}, {"type", "text"}])
      ]

      scoped_layout =
        DashWeb.LoanRequirementLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        basis = Map.get(udfd, "Gold Ownership Basis*")
        family_fields = ["Family Owner Name", "Family Owner Relationship"]

        cs =
          if basis in ["Family owner joined as applicant", "Family owner written consent"],
            do:
              Enum.reduce(family_fields, cs, fn field, acc ->
                if Map.get(udfd, field) in [nil, ""],
                  do:
                    Ecto.Changeset.add_error(
                      acc,
                      :udfd,
                      "#{field} is required for family-owned gold"
                    ),
                  else: acc
              end),
            else: cs

        cs
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Gold Ownership and End-use record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Gold Ownership and End-use",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Ownership",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Gold Ownership Basis*"))
                end
              },
              %{
                label: "Already Pledged",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Gold Already Pledged Elsewhere*"))
                end
              },
              %{
                label: "End-use",
                render: fn rec ->
                  format_value.(
                    Map.get(record_udfd.(rec), "Prohibited End-use Declaration Confirmed*")
                  )
                end
              },
              AttachmentHelpers.column("loan_requirement")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.LoanRequirementLive.FormComponent,
                inner_id: "gl_ownership-" <> to_string(application_id || :new),
                layout_key: "loan_requirement",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    loan_requirement: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_ownership",
          ["text", "Gold Ownership and End-use"],
          [
            "multi",
            [
              [
                "text",
                "Record the ownership route and the prohibited end-use declaration once for this loan request.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

ownership_encoded = ownership_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: KYC Evidence
# Owner entity: sole_proprietorship_kyc_info; borrower-scoped tabs use the proven donor form contract.
# =============================================================================

kyc_ast =
  quote do
    fn application, _user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end

      borrowers =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      borrowers = if is_list(borrowers), do: borrowers, else: [borrowers]

      scoped_udf = [
        Map.new([
          {"name", "Proof Category*"},
          {"type", "options"},
          {"prompt", "Select Proof Category"},
          {"options", ["Identity", "Address", "PAN / Form 60", "Photograph"]}
        ]),
        Map.new([{"name", "Document Verified*"}, {"type", "boolean"}]),
        Map.new([{"name", "Document Legible*"}, {"type", "boolean"}]),
        Map.new([
          {"name", "Verification Method*"},
          {"type", "options"},
          {"prompt", "Select Verification Method"},
          {"options", ["Original Seen", "Digital Verification", "Certified Copy"]}
        ]),
        Map.new([{"name", "Verification Reference*"}, {"type", "text"}]),
        Map.new([{"name", "Verification Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.SoleProprietorship.KycInfoLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] ->
          field in [
            "document_type",
            "document_uid",
            "issued_by",
            "verification_status",
            "documents",
            "udfd",
            "attachments"
          ]
        end)

      action_udv = fn changeset ->
        cs =
          Ecto.Changeset.validate_required(changeset, [:document_type],
            message: "KYC document type is required"
          )

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(
            [
              "Proof Category*",
              "Document Verified*",
              "Document Legible*",
              "Verification Method*",
              "Verification Reference*"
            ],
            cs,
            fn field, acc ->
              if Map.get(udfd, field) in [nil, "", []],
                do: Ecto.Changeset.add_error(acc, :udfd, "#{field} is required"),
                else: acc
            end
          )

        cs
      end

      format = fn
        nil -> "—"
        "" -> "—"
        value when value in [true, "true", "True", "TRUE", 1, "1"] -> "Yes"
        value when value in [false, "false", "False", "FALSE", 0, "0"] -> "No"
        value -> to_string(value)
      end

      tabs =
        Enum.map(borrowers, fn borrower ->
          borrower_id = Map.get(borrower, :id) || Map.get(borrower, "id")
          borrower_name = Map.get(borrower, :name) || Map.get(borrower, "name") || "Borrower"

          applicant_type =
            Map.get(borrower, :applicant_type) || Map.get(borrower, "applicant_type") || ""

          records =
            Map.get(borrower, :sole_proprietorship_kyc_info) ||
              Map.get(borrower, "sole_proprietorship_kyc_info") || []

          records = if is_list(records), do: records, else: [records]

          table_form = [
            "table_form",
            %{
              title: "KYC Records",
              records: records,
              row_id: fn rec ->
                (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
              end,
              columns: [
                %{
                  label: "Document",
                  render: fn rec ->
                    format.(Map.get(rec, :document_type) || Map.get(rec, "document_type"))
                  end
                },
                %{
                  label: "Category",
                  render: fn rec ->
                    u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                    format.(Map.get(u, "Proof Category*"))
                  end
                },
                %{
                  label: "Verified",
                  render: fn rec ->
                    u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                    format.(Map.get(u, "Document Verified*"))
                  end
                },
                %{
                  label: "Reference",
                  render: fn rec ->
                    u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                    format.(Map.get(u, "Verification Reference*"))
                  end
                },
                AttachmentHelpers.column("sole_proprietorship_kyc_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.KycInfoLive.FormComponent,
                  inner_id: "gl-kyc-" <> to_string(borrower_id || :new),
                  layout_key: "sole_proprietorship_kyc_info",
                  module_assigns: %{
                    application_id: application_id,
                    sole_proprietorship_id: borrower_id,
                    sole_proprietorship_name: borrower_name,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                ],
                on_new: fn _context ->
                  %{
                    action: :new,
                    module_assigns: %{
                      application_id: application_id,
                      sole_proprietorship_id: borrower_id,
                      sole_proprietorship_name: borrower_name,
                      udf: scoped_udf,
                      user_layout: scoped_layout,
                      udv: action_udv
                    }
                  }
                end,
                on_edit: fn rec, _context ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      application_id: application_id,
                      sole_proprietorship_id: borrower_id,
                      sole_proprietorship_name: borrower_name,
                      kyc_info: rec,
                      udf: scoped_udf,
                      user_layout: scoped_layout,
                      udv: action_udv
                    }
                  }
                end
              }
            }
          ]

          [
            "gl-kyc-" <> to_string(borrower_id || :new),
            [
              "text",
              borrower_name <>
                if(applicant_type == "", do: "", else: " (" <> applicant_type <> ")")
            ],
            [
              "multi",
              [
                [
                  "text",
                  "Add one record for each required proof and upload its evidence.",
                  [class: "text-xs text-gray-500 pb-2"]
                ],
                table_form
              ]
            ]
          ]
        end)

      tabs =
        if tabs == [],
          do: [
            [
              "gl-kyc-empty",
              ["text", "No borrowers"],
              ["text", "Create the borrower before adding KYC evidence."]
            ]
          ],
          else: tabs

      [["gl_kyc", ["text", "KYC Evidence"], ["tabs", tabs]]]
    end
  end

kyc_encoded = kyc_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Verified Disbursement Bank Account
# Owner entity: sole_proprietorship_bank_accounts; borrower-scoped tabs use the proven donor form contract.
# =============================================================================

bank_ast =
  quote do
    fn application, _user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end

      borrowers =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      borrowers = if is_list(borrowers), do: borrowers, else: [borrowers]

      scoped_udf = [
        Map.new([{"name", "Account-holder Name Match*"}, {"type", "boolean"}]),
        Map.new([
          {"name", "Account Verification Method*"},
          {"type", "options"},
          {"prompt", "Select Account Verification Method"},
          {"options", ["Cancelled Cheque", "Passbook", "Bank Statement", "Penny Drop"]}
        ]),
        Map.new([{"name", "Account Verification Reference*"}, {"type", "text"}]),
        Map.new([{"name", "Account Verified On*"}, {"type", "date"}])
      ]

      scoped_layout =
        DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] ->
          field in [
            "account_holder_name",
            "account_number",
            "account_type",
            "bank_name",
            "ifsc_code",
            "branch_name",
            "repayment_account",
            "udfd",
            "attachments"
          ]
        end)

      action_udv = fn changeset ->
        cs =
          Ecto.Changeset.validate_required(
            changeset,
            [
              :account_holder_name,
              :account_number,
              :account_type,
              :bank_name,
              :ifsc_code,
              :repayment_account
            ],
            message: "This bank-account field is required"
          )

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(
            [
              "Account-holder Name Match*",
              "Account Verification Method*",
              "Account Verification Reference*",
              "Account Verified On*"
            ],
            cs,
            fn field, acc ->
              if Map.get(udfd, field) in [nil, "", []],
                do: Ecto.Changeset.add_error(acc, :udfd, "#{field} is required"),
                else: acc
            end
          )

        cs
      end

      format = fn
        nil -> "—"
        "" -> "—"
        value when value in [true, "true", "True", "TRUE", 1, "1"] -> "Yes"
        value when value in [false, "false", "False", "FALSE", 0, "0"] -> "No"
        value -> to_string(value)
      end

      tabs =
        Enum.map(borrowers, fn borrower ->
          borrower_id = Map.get(borrower, :id) || Map.get(borrower, "id")
          borrower_name = Map.get(borrower, :name) || Map.get(borrower, "name") || "Applicant"

          financial_raw =
            Map.get(borrower, :sole_proprietorship_financial_info) ||
              Map.get(borrower, "sole_proprietorship_financial_info")

          financial =
            case financial_raw do
              list when is_list(list) -> List.first(list)
              %{} = info -> info
              _ -> nil
            end

          financial_id =
            if financial, do: Map.get(financial, :id) || Map.get(financial, "id"), else: nil

          records =
            if financial,
              do:
                Map.get(financial, :sole_proprietorship_bank_accounts) ||
                  Map.get(financial, "sole_proprietorship_bank_accounts") || [],
              else: []

          records = if is_list(records), do: records, else: [records]

          content =
            if financial_id do
              table_form = [
                "table_form",
                %{
                  title: "Verified Payout Account",
                  records: records,
                  row_id: fn rec ->
                    (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec))
                    |> to_string()
                  end,
                  columns: [
                    %{
                      label: "Account Holder",
                      render: fn rec ->
                        format.(
                          Map.get(rec, :account_holder_name) ||
                            Map.get(rec, "account_holder_name")
                        )
                      end
                    },
                    %{
                      label: "Account Number",
                      render: fn rec ->
                        format.(Map.get(rec, :account_number) || Map.get(rec, "account_number"))
                      end
                    },
                    %{
                      label: "Bank",
                      render: fn rec ->
                        format.(Map.get(rec, :bank_name) || Map.get(rec, "bank_name"))
                      end
                    },
                    %{
                      label: "IFSC",
                      render: fn rec ->
                        format.(Map.get(rec, :ifsc_code) || Map.get(rec, "ifsc_code"))
                      end
                    },
                    %{
                      label: "Name Match",
                      render: fn rec ->
                        u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                        format.(Map.get(u, "Account-holder Name Match*"))
                      end
                    },
                    AttachmentHelpers.column("sole_proprietorship_bank_accounts")
                  ],
                  form: %{
                    action_form: [
                      target_module:
                        DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.FormComponent,
                      inner_id: "gl-bank-" <> to_string(borrower_id || :new),
                      layout_key: "sole_proprietorship_bank_accounts",
                      module_assigns: %{
                        application_id: application_id,
                        sole_proprietorship_id: borrower_id,
                        sole_proprietorship_name: borrower_name,
                        sole_proprietorship_financial_info_id: financial_id,
                        udf: scoped_udf,
                        user_layout: scoped_layout,
                        udv: action_udv
                      }
                    ],
                    on_new: fn _context ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: application_id,
                          sole_proprietorship_id: borrower_id,
                          sole_proprietorship_name: borrower_name,
                          sole_proprietorship_financial_info_id: financial_id,
                          udf: scoped_udf,
                          user_layout: scoped_layout,
                          udv: action_udv
                        }
                      }
                    end,
                    on_edit: fn rec, _context ->
                      %{
                        action: :edit,
                        module_assigns: %{
                          application_id: application_id,
                          sole_proprietorship_id: borrower_id,
                          sole_proprietorship_name: borrower_name,
                          sole_proprietorship_financial_info_id: financial_id,
                          sole_proprietorship_bank_account: rec,
                          udf: scoped_udf,
                          user_layout: scoped_layout,
                          udv: action_udv
                        }
                      }
                    end
                  }
                }
              ]

              [
                "multi",
                [
                  [
                    "text",
                    "Add the applicant-owned account that will receive disbursement and service repayment.",
                    [class: "text-xs text-gray-500 pb-2"]
                  ],
                  table_form
                ]
              ]
            else
              [
                "multi",
                [
                  ["badge-warning", "Borrower financial profile is not initialized"],
                  ["text", "Save the borrower record first, then reopen this action."]
                ]
              ]
            end

          ["gl-bank-" <> to_string(borrower_id || :new), ["text", borrower_name], content]
        end)

      tabs =
        if tabs == [],
          do: [
            [
              "gl-bank-empty",
              ["text", "No primary borrower"],
              ["text", "Create the primary borrower before adding the payout account."]
            ]
          ],
          else: tabs

      [["gl_bank", ["text", "Verified Disbursement Bank Account"], ["tabs", tabs]]]
    end
  end

bank_encoded = bank_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Borrower Bureau Pull & Report
# Uses the verified Odyssey sole-proprietorship credit-info form for both the
# applicant and co-applicant in one tabbed action.
# =============================================================================

bureau_ast =
  quote do
    fn application, _user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

      borrowers =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      borrowers = if is_list(borrowers), do: borrowers, else: [borrowers]

      tabs =
        Enum.map(borrowers, fn borrower ->
          borrower_id = Map.get(borrower, :id) || Map.get(borrower, "id")
          borrower_name = Map.get(borrower, :name) || Map.get(borrower, "name") || "Borrower"

          records =
            Map.get(borrower, :sole_proprietorship_credit_info) ||
              Map.get(borrower, "sole_proprietorship_credit_info") || []

          records = if is_list(records), do: records, else: [records]

          table_form = [
            "table_form",
            %{
              title: "Bureau Pull & Report",
              records: records,
              row_id: fn record ->
                (Map.get(record, :id) || Map.get(record, "id") || :erlang.phash2(record))
                |> to_string()
              end,
              columns: [
                %{
                  label: "Bureau",
                  render: fn record ->
                    Map.get(record, :credit_bureau) || Map.get(record, "credit_bureau") || "—"
                  end
                },
                %{
                  label: "Score",
                  render: fn record ->
                    Map.get(record, :credit_score) || Map.get(record, "credit_score") || "—"
                  end
                },
                %{
                  label: "Score Date",
                  render: fn record ->
                    Map.get(record, :scored_score_date) ||
                      Map.get(record, "scored_score_date") || "—"
                  end
                },
                AttachmentHelpers.column("sole_proprietorship_credit_info")
              ],
              form: %{
                action_form: [
                  target_module: DashWeb.SoleProprietorship.CreditInfoLive.FormComponent,
                  inner_id: "gl-bureau-" <> to_string(borrower_id || :new),
                  layout_key: "sole_proprietorship_credit_info",
                  module_assigns: %{
                    sole_proprietorship_id: borrower_id,
                    sole_proprietorship_name: borrower_name
                  }
                ],
                on_new: fn _context ->
                  %{
                    action: :new,
                    module_assigns: %{
                      sole_proprietorship_id: borrower_id,
                      sole_proprietorship_name: borrower_name
                    }
                  }
                end,
                on_edit: fn record, _context ->
                  %{
                    action: :edit,
                    module_assigns: %{
                      sole_proprietorship_id: borrower_id,
                      sole_proprietorship_name: borrower_name,
                      credit_info: record
                    }
                  }
                end
              }
            }
          ]

          [
            "gl-bureau-" <> to_string(borrower_id || :new),
            ["text", borrower_name],
            [
              "multi",
              [
                [
                  "text",
                  "Capture the bureau pull, score, consent evidence and report attachment.",
                  [class: "text-xs text-gray-500 pb-2"]
                ],
                table_form
              ]
            ]
          ]
        end)

      tabs =
        if tabs == [],
          do: [["gl-bureau-empty", ["text", "No borrowers"], ["text", "Create the borrowers first."]]],
          else: tabs

      [["gl_bureau", ["text", "Bureau Pull & Report"], ["tabs", tabs]]]
    end
  end

bureau_encoded = bureau_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Loan Request and Applicability
# Owner entity: loan_requirement; layout: loan_requirement; module: DashWeb.LoanRequirementLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

loan_request_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        case Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") do
          nil -> []
          record -> [record]
        end

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = [:applied_loan_amount, :applied_loan_tenure]
      required_udf = ["Repayment Option*", "Existing Gold-loan Exposure (₹)*"]

      scoped_udf = [
        Map.new([
          {"name", "Repayment Option*"},
          {"type", "options"},
          {"prompt", "Select Repayment Option"},
          {"options", ["Bullet", "Interest Only", "EMI", "Overdraft"]}
        ]),
        Map.new([{"name", "Existing Gold-loan Exposure (₹)*"}, {"type", "number"}]),
        Map.new([{"name", "Proposed Aggregate Gold-loan Exposure (₹)"}, {"type", "number"}]),
        Map.new([
          {"name", "Income Assessment Applicability"},
          {"type", "options"},
          {"prompt", "System-derived applicability"},
          {"options", ["Not Required — amount ≤ ₹2.50 lakh", "Required — amount > ₹2.50 lakh"]}
        ])
      ]

      scoped_layout =
        DashWeb.LoanRequirementLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] ->
          field in [
            "applied_loan_amount",
            "applied_loan_tenure",
            "applied_loan_interest",
            "affordable_emi",
            "udfd",
            "attachments"
          ]
        end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        amount = money_to_number.(Ecto.Changeset.get_field(cs, :applied_loan_amount))
        tenure = Ecto.Changeset.get_field(cs, :applied_loan_tenure)
        repayment = Map.get(udfd, "Repayment Option*")
        existing = number.(Map.get(udfd, "Existing Gold-loan Exposure (₹)*"))
        indicative_rate = Ecto.Changeset.get_field(cs, :applied_loan_interest)

        cs =
          if is_number(amount) and amount >= 20_000 and amount <= 2_000_000,
            do: cs,
            else:
              Ecto.Changeset.add_error(
                cs,
                :applied_loan_amount,
                "Amount must be ₹20,000–₹20,00,000"
              )

        cs =
          if is_number(existing) and existing >= 0,
            do: cs,
            else:
              Ecto.Changeset.add_error(
                cs,
                :udfd,
                "Existing gold-loan exposure must be zero or positive"
              )

        cs =
          if is_nil(indicative_rate) or
               (is_number(indicative_rate) and indicative_rate >= 0 and indicative_rate <= 100),
             do: cs,
             else:
               Ecto.Changeset.add_error(
                 cs,
                 :applied_loan_interest,
                 "Indicative interest rate must be between 0 and 100"
               )

        limit =
          case repayment do
            "Bullet" -> 12
            "Interest Only" -> 24
            "EMI" -> 36
            "Overdraft" -> 12
            _ -> nil
          end

        cs =
          if is_integer(tenure) and is_integer(limit) and tenure >= 3 and tenure <= limit,
            do: cs,
            else:
              Ecto.Changeset.add_error(
                cs,
                :applied_loan_tenure,
                "Tenure is outside the selected repayment option"
              )

        aggregate = if is_number(amount) and is_number(existing), do: amount + existing, else: nil

        updated =
          if is_number(amount) and amount > 250_000 do
            udfd |> Map.put("Income Assessment Applicability", "Required — amount > ₹2.50 lakh")
          else
            udfd
            |> Map.put("Income Assessment Applicability", "Not Required — amount ≤ ₹2.50 lakh")
            |> Map.put("Income Assessment Evidence*", "Not Required — amount ≤ ₹2.50 lakh")
            |> Map.put("Income Assessment Outcome*", "Not Required")
          end

        Ecto.Changeset.put_change(
          cs,
          :udfd,
          Map.put(updated, "Proposed Aggregate Gold-loan Exposure (₹)", aggregate)
        )
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Loan Request and Applicability record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Loan Request and Applicability",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Requested Amount",
                render: fn rec ->
                  format_value.(
                    Map.get(rec, :applied_loan_amount) || Map.get(rec, "applied_loan_amount")
                  )
                end
              },
              %{
                label: "Tenure",
                render: fn rec ->
                  format_value.(
                    Map.get(rec, :applied_loan_tenure) || Map.get(rec, "applied_loan_tenure")
                  )
                end
              },
              %{
                label: "Repayment",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Repayment Option*"))
                end
              },
              %{
                label: "Indicative Rate",
                render: fn rec ->
                  format_value.(
                    Map.get(rec, :applied_loan_interest) || Map.get(rec, "applied_loan_interest")
                  )
                end
              },
              %{
                label: "Existing Exposure",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Existing Gold-loan Exposure (₹)*"))
                end
              },
              %{
                label: "Aggregate Exposure",
                render: fn rec ->
                  format_value.(
                    Map.get(record_udfd.(rec), "Proposed Aggregate Gold-loan Exposure (₹)")
                  )
                end
              },
              %{
                label: "Income Rule",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Income Assessment Applicability"))
                end
              },
              AttachmentHelpers.column("loan_requirement")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.LoanRequirementLive.FormComponent,
                inner_id: "gl_loan_request-" <> to_string(application_id || :new),
                layout_key: "loan_requirement",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_new: fn _context ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                }
              end,
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    loan_requirement: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_loan_request",
          ["text", "Loan Request and Applicability"],
          [
            "multi",
            [
              [
                "text",
                "Capture the requested amount, tenure, repayment option, indicative affordability inputs and existing lender exposure.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

loan_request_encoded = loan_request_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Gold Item Appraisal
# Owner entity: property_info; layout: property_info; module: DashWeb.PropertyInfoLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

gold_items_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        Map.get(application, :property_info) || Map.get(application, "property_info") || []

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []

      required_udf = [
        "Gold Item Reference*",
        "Gold Form*",
        "Item Description*",
        "Quantity*",
        "Gross Weight (g)*",
        "First Appraiser ID*",
        "First Appraiser Purity (Carat)*",
        "First Appraiser Net Weight (g)*",
        "First Appraiser Method*",
        "Second Appraiser ID*",
        "Second Appraiser Purity (Carat)*",
        "Second Appraiser Net Weight (g)*",
        "Second Appraiser Method*",
        "Dual Appraisal Outcome*",
        "Final Purity (Carat)*",
        "Damage / Defect Notes*",
        "Borrower Deduction Explanation Confirmed*",
        "Borrower Present During Assay*",
        "Item Photograph Confirmed*"
      ]

      scoped_udf = [
        Map.new([{"name", "Gold Item Reference*"}, {"type", "text"}]),
        Map.new([
          {"name", "Gold Form*"},
          {"type", "options"},
          {"prompt", "Select Gold Form"},
          {"options", ["Jewellery / Ornament", "Gold Coin"]}
        ]),
        Map.new([{"name", "Item Description*"}, {"type", "text"}]),
        Map.new([
          {"name", "Hallmark Status"},
          {"type", "options"},
          {"prompt", "Select Hallmark Status"},
          {"options", ["Hallmarked", "Not Hallmarked"]}
        ]),
        Map.new([{"name", "Quantity*"}, {"type", "number"}]),
        Map.new([{"name", "Gross Weight (g)*"}, {"type", "number"}]),
        Map.new([{"name", "Stone / Gem Weight (g)"}, {"type", "number"}]),
        Map.new([{"name", "Lac / Wax Weight (g)"}, {"type", "number"}]),
        Map.new([{"name", "Thread / Clasps Weight (g)"}, {"type", "number"}]),
        Map.new([{"name", "Enamel / Other Weight (g)"}, {"type", "number"}]),
        Map.new([{"name", "First Appraiser ID*"}, {"type", "text"}]),
        Map.new([{"name", "First Appraiser Purity (Carat)*"}, {"type", "number"}]),
        Map.new([{"name", "First Appraiser Net Weight (g)*"}, {"type", "number"}]),
        Map.new([
          {"name", "First Appraiser Method*"},
          {"type", "options"},
          {"prompt", "Select First Appraiser Method"},
          {"options", ["Touchstone / Acid Test", "Karat Meter", "XRF", "Specific Gravity"]}
        ]),
        Map.new([{"name", "Second Appraiser ID*"}, {"type", "text"}]),
        Map.new([{"name", "Second Appraiser Purity (Carat)*"}, {"type", "number"}]),
        Map.new([{"name", "Second Appraiser Net Weight (g)*"}, {"type", "number"}]),
        Map.new([
          {"name", "Second Appraiser Method*"},
          {"type", "options"},
          {"prompt", "Select Second Appraiser Method"},
          {"options", ["Touchstone / Acid Test", "Karat Meter", "XRF", "Specific Gravity"]}
        ]),
        Map.new([
          {"name", "Dual Appraisal Outcome*"},
          {"type", "options"},
          {"prompt", "Select Dual Appraisal Outcome"},
          {"options", ["Matched", "Reconciled", "Refer"]}
        ]),
        Map.new([{"name", "Reconciliation Notes"}, {"type", "textarea"}]),
        Map.new([{"name", "Final Purity (Carat)*"}, {"type", "number"}]),
        Map.new([{"name", "Damage / Defect Notes*"}, {"type", "textarea"}]),
        Map.new([{"name", "Borrower Deduction Explanation Confirmed*"}, {"type", "boolean"}]),
        Map.new([{"name", "Borrower Present During Assay*"}, {"type", "boolean"}]),
        Map.new([{"name", "Item Photograph Confirmed*"}, {"type", "boolean"}])
      ]

      scoped_layout =
        DashWeb.PropertyInfoLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        gross = number.(Map.get(udfd, "Gross Weight (g)*"))

        components = [
          "Stone / Gem Weight (g)",
          "Lac / Wax Weight (g)",
          "Thread / Clasps Weight (g)",
          "Enamel / Other Weight (g)"
        ]

        deductions =
          Enum.reduce(components, 0.0, fn field, total ->
            total + (number.(Map.get(udfd, field)) || 0.0)
          end)

        net = if gross, do: gross - deductions, else: nil
        purity = number.(Map.get(udfd, "Final Purity (Carat)*"))
        standard = if net && purity, do: net * purity / 22.0, else: nil
        first = Map.get(udfd, "First Appraiser ID*")
        second = Map.get(udfd, "Second Appraiser ID*")

        cs =
          if Map.get(udfd, "Gold Form*") in ["Jewellery / Ornament", "Gold Coin"],
            do: cs,
            else:
              Ecto.Changeset.add_error(
                cs,
                :udfd,
                "Only eligible jewellery/ornaments or gold coins are accepted"
              )

        cs =
          if gross && gross > 0 && net && net > 0,
            do: cs,
            else:
              Ecto.Changeset.add_error(cs, :udfd, "Gross and net gold weight must be positive")

        cs =
          if (purity && purity >= 18) and purity <= 24,
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Final purity must be 18–24 carat")

        cs =
          if first not in [nil, ""] and second not in [nil, ""] and first != second,
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Two different appraisers are required")

        cs =
          if truthy?.(Map.get(udfd, "Borrower Present During Assay*")),
            do: cs,
            else:
              Ecto.Changeset.add_error(cs, :udfd, "Borrower presence during assay is required")

        cs =
          if truthy?.(Map.get(udfd, "Borrower Deduction Explanation Confirmed*")),
            do: cs,
            else:
              Ecto.Changeset.add_error(
                cs,
                :udfd,
                "Borrower deduction explanation must be confirmed"
              )

        cs =
          if truthy?.(Map.get(udfd, "Item Photograph Confirmed*")),
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Item photograph is required")

        cs =
          if Map.get(udfd, "Damage / Defect Notes*") in [nil, ""],
            do:
              Ecto.Changeset.add_error(
                cs,
                :udfd,
                "Damage/defect condition must be recorded; enter None if absent"
              ),
            else: cs

        cs =
          if Map.get(udfd, "Dual Appraisal Outcome*") in ["Reconciled", "Refer"] and
               Map.get(udfd, "Reconciliation Notes") in [nil, ""],
             do: Ecto.Changeset.add_error(cs, :udfd, "Reconciliation notes are required"),
             else: cs

        updated =
          udfd
          |> Map.put("Non-gold Deductions (g)", deductions)
          |> Map.put("Net Gold Weight (g)", net)
          |> Map.put("Standard 22K Weight (g)", standard)

        Ecto.Changeset.put_change(cs, :udfd, updated)
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Gold Item Appraisal record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Gold Item Appraisal",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Item",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Gold Item Reference*"))
                end
              },
              %{
                label: "Form",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Gold Form*"))
                end
              },
              %{
                label: "Gross",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Gross Weight (g)*"))
                end
              },
              %{
                label: "Net",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Net Gold Weight (g)"))
                end
              },
              %{
                label: "Purity",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Final Purity (Carat)*"))
                end
              },
              %{
                label: "22K",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Standard 22K Weight (g)"))
                end
              },
              AttachmentHelpers.column("property_info")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.PropertyInfoLive.FormComponent,
                inner_id: "gl_gold_items-" <> to_string(application_id || :new),
                layout_key: "property_info",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_new: fn _context ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                }
              end,
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    property_info: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_gold_items",
          ["text", "Gold Item Appraisal"],
          [
            "multi",
            [
              [
                "text",
                "Add one record per pledged item. Capture both appraisals, deductions, condition and photograph evidence.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

gold_items_encoded = gold_items_ast |> Macro.to_string() |> Base.encode64()


# Download-only assay certificate. The template is evaluated against the
# application and delivered as a PDF from the standard export component.
assay_export_ast =
  quote do
    fn application, _user ->
      template_name = "Gold_Loan_Assay_Certificate.docx"

      [
        [
          "gl_assay_certificate_export",
          ["text", "Export Certificate of Assay"],
          [
            "multi",
            [
              [
                "text",
                "Download the itemised appraisal and assay certificate after completing the gold-item schedule.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              [
                "live_component",
                %{
                  module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                  id: "gold-assay-export-#{application.id}",
                  button_text: "Export Certificate of Assay",
                  export_documents_config: [
                    "download_link",
                    [
                      [
                        "for_each",
                        [
                          {:jq,
                           "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"" <>
                             template_name <> "\")]"},
                          "template"
                        ],
                        [
                          [
                            "pipe",
                            [
                              ["export_template", {:jq, ".template"}],
                              ["convert_to_pdf", {:jq, ".output"}],
                              ["rename", {:jq, ".output"}, "Gold_Loan_Assay_Certificate.pdf"]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                }
              ]
            ]
          ]
        ]
      ]
    end
  end

assay_export_encoded = assay_export_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Gold Valuation and LTV
# Owner entity: loan_requirement; layout: loan_requirement; module: DashWeb.LoanRequirementLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

valuation_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        case Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") do
          nil -> []
          record -> [record]
        end

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []

      required_udf = [
        "Existing Gold-loan Exposure (₹)*",
        "Gold Rate Source*",
        "Gold Rate Date*",
        "Previous-day Closing Gold Rate (₹/g)*",
        "30-day Average Gold Rate (₹/g)*"
      ]

      scoped_udf = [
        Map.new([{"name", "Existing Gold-loan Exposure (₹)*"}, {"type", "number"}]),
        Map.new([
          {"name", "Gold Rate Source*"},
          {"type", "options"},
          {"prompt", "Select Gold Rate Source"},
          {"options", ["IBJA"]}
        ]),
        Map.new([{"name", "Gold Rate Date*"}, {"type", "date"}]),
        Map.new([{"name", "Previous-day Closing Gold Rate (₹/g)*"}, {"type", "number"}]),
        Map.new([{"name", "30-day Average Gold Rate (₹/g)*"}, {"type", "number"}])
      ]

      scoped_layout =
        DashWeb.LoanRequirementLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        requested = money_to_number.(Ecto.Changeset.get_field(cs, :applied_loan_amount))
        existing = number.(Map.get(udfd, "Existing Gold-loan Exposure (₹)*")) || 0.0
        previous = number.(Map.get(udfd, "Previous-day Closing Gold Rate (₹/g)*"))
        average = number.(Map.get(udfd, "30-day Average Gold Rate (₹/g)*"))

        items =
          Map.get(application, :property_info) || Map.get(application, "property_info") || []

        totals =
          Enum.reduce(items, %{ornament: 0.0, coin: 0.0, standard: 0.0}, fn item, acc ->
            item_udfd = Map.get(item, :udfd) || Map.get(item, "udfd") || %{}
            net = number.(Map.get(item_udfd, "Net Gold Weight (g)")) || 0.0
            std = number.(Map.get(item_udfd, "Standard 22K Weight (g)")) || 0.0

            case Map.get(item_udfd, "Gold Form*") do
              "Gold Coin" ->
                %{acc | coin: acc.coin + net, standard: acc.standard + std}

              "Jewellery / Ornament" ->
                %{acc | ornament: acc.ornament + net, standard: acc.standard + std}

              _ ->
                %{acc | standard: acc.standard + std}
            end
          end)

        exposure = if requested, do: existing + requested, else: nil

        regulatory =
          cond do
            exposure && exposure <= 250_000 -> 85.0
            exposure && exposure <= 500_000 -> 80.0
            exposure -> 75.0
            true -> nil
          end

        applied_rate = if previous && average, do: min(previous, average), else: nil
        lender = 75.0
        applied_ltv = if regulatory, do: min(regulatory, lender), else: nil
        collateral = if applied_rate, do: totals.standard * applied_rate, else: nil

        eligible =
          if collateral && applied_ltv,
            do: Float.floor(collateral * applied_ltv / 100.0 / 100.0) * 100.0,
            else: nil

        cs =
          if items != [],
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "At least one appraised item is required")

        cs =
          if totals.ornament <= 1_000.0,
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Aggregate ornament weight exceeds 1,000 g")

        cs =
          if totals.coin <= 50.0,
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Aggregate coin weight exceeds 50 g")

        cs =
          if previous && previous > 0 && average && average > 0,
            do: cs,
            else:
              Ecto.Changeset.add_error(cs, :udfd, "Both published rate inputs must be positive")

        updated =
          udfd
          |> Map.put("Proposed Aggregate Gold-loan Exposure (₹)", exposure)
          |> Map.put("Aggregate Ornament Weight (g)", totals.ornament)
          |> Map.put("Aggregate Coin Weight (g)", totals.coin)
          |> Map.put("Aggregate Standard 22K Weight (g)", totals.standard)
          |> Map.put("Applicable Lower Gold Rate (₹/g)", applied_rate)
          |> Map.put("Assessed Collateral Value (₹)", collateral)
          |> Map.put("Regulatory LTV Cap (%)", regulatory)
          |> Map.put("Lender LTV Cap (%)", lender)
          |> Map.put("Applied LTV Cap (%)", applied_ltv)
          |> Map.put("Maximum Eligible Loan (₹)", eligible)
          |> Map.put(
            "Requested Amount Within Eligibility",
            is_number(requested) and is_number(eligible) and requested <= eligible
          )

        Ecto.Changeset.put_change(cs, :udfd, updated)
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Gold Valuation and LTV record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Gold Valuation and LTV",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Rate",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Applicable Lower Gold Rate (₹/g)"))
                end
              },
              %{
                label: "22K Weight",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Aggregate Standard 22K Weight (g)"))
                end
              },
              %{
                label: "Collateral Value",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Assessed Collateral Value (₹)"))
                end
              },
              %{
                label: "Applied LTV",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Applied LTV Cap (%)"))
                end
              },
              %{
                label: "Eligible Amount",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Maximum Eligible Loan (₹)"))
                end
              },
              AttachmentHelpers.column("loan_requirement")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.LoanRequirementLive.FormComponent,
                inner_id: "gl_valuation-" <> to_string(application_id || :new),
                layout_key: "loan_requirement",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_new: fn _context ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                }
              end,
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    loan_requirement: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_valuation",
          ["text", "Gold Valuation and LTV"],
          [
            "multi",
            [
              [
                "text",
                "Enter the two published-rate inputs; the configuration derives standard weight, value, LTV and eligible amount.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

valuation_encoded = valuation_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Valuation Review
# Owner entity: loan_requirement; layout: loan_requirement; module: DashWeb.LoanRequirementLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

valuation_review_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        case Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") do
          nil -> []
          record -> [record]
        end

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []
      required_udf = ["Valuation Review Decision*"]

      scoped_udf = [
        Map.new([
          {"name", "Valuation Review Decision*"},
          {"type", "options"},
          {"prompt", "Select Valuation Review Decision"},
          {"options", ["Pending", "Clear", "Return", "Refer"]}
        ]),
        Map.new([{"name", "Valuation Review Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.LoanRequirementLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        required_values = [
          "Assessed Collateral Value (₹)",
          "Applied LTV Cap (%)",
          "Maximum Eligible Loan (₹)"
        ]

        cs =
          Enum.reduce(required_values, cs, fn field, acc ->
            if is_number(Map.get(udfd, field)),
              do: acc,
              else:
                Ecto.Changeset.add_error(acc, :udfd, "#{field} must be calculated before review")
          end)

        cs =
          if truthy?.(Map.get(udfd, "Requested Amount Within Eligibility")),
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Requested amount exceeds eligibility")

        decision = Map.get(udfd, "Valuation Review Decision*")

        cs =
          if decision in ["Clear", "Return", "Refer"],
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Valuation review decision is required")

        if decision in ["Return", "Refer"] and
             Map.get(udfd, "Valuation Review Notes") in [nil, ""],
           do: Ecto.Changeset.add_error(cs, :udfd, "Review notes are required for Return/Refer"),
           else: cs
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Valuation Review record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Valuation Review",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Collateral",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Assessed Collateral Value (₹)"))
                end
              },
              %{
                label: "LTV",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Applied LTV Cap (%)"))
                end
              },
              %{
                label: "Eligible",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Maximum Eligible Loan (₹)"))
                end
              },
              %{
                label: "Decision",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Valuation Review Decision*"))
                end
              },
              AttachmentHelpers.column("loan_requirement")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.LoanRequirementLive.FormComponent,
                inner_id: "gl_valuation_review-" <> to_string(application_id || :new),
                layout_key: "loan_requirement",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    loan_requirement: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_valuation_review",
          ["text", "Valuation Review"],
          [
            "multi",
            [
              [
                "text",
                "Independently review the derived valuation and record Clear, Return or Refer.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

valuation_review_encoded = valuation_review_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Conditional Income Assessment
# Owner entity: loan_requirement; layout: loan_requirement; module: DashWeb.LoanRequirementLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

income_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        case Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") do
          nil -> []
          record -> [record]
        end

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []
      required_udf = ["Income Assessment Evidence*", "Income Assessment Outcome*"]

      scoped_udf = [
        Map.new([
          {"name", "Income Assessment Evidence*"},
          {"type", "options"},
          {"prompt", "Select Income Assessment Evidence"},
          {"options",
           [
             "Not Required — amount ≤ ₹2.50 lakh",
             "ITR",
             "Bank Statements",
             "Credit Officer Business Discussion"
           ]}
        ]),
        Map.new([{"name", "Income Assessment Reference"}, {"type", "text"}]),
        Map.new([
          {"name", "Income Assessment Outcome*"},
          {"type", "options"},
          {"prompt", "Select Income Assessment Outcome"},
          {"options", ["Not Required", "Satisfactory", "Refer", "Unsatisfactory"]}
        ]),
        Map.new([{"name", "Income Assessment Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.LoanRequirementLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        amount = money_to_number.(Ecto.Changeset.get_field(cs, :applied_loan_amount))
        applicability = Map.get(udfd, "Income Assessment Applicability")
        evidence = Map.get(udfd, "Income Assessment Evidence*")
        outcome = Map.get(udfd, "Income Assessment Outcome*")

        cond do
          is_nil(amount) ->
            Ecto.Changeset.add_error(
              cs,
              :applied_loan_amount,
              "Amount is required before income applicability can be determined"
            )

          amount <= 250_000 and applicability != "Not Required — amount ≤ ₹2.50 lakh" ->
            Ecto.Changeset.add_error(
              cs,
              :udfd,
              "Applicability must be not required at or below INR 2.50 lakh"
            )

          amount <= 250_000 and evidence != "Not Required — amount ≤ ₹2.50 lakh" ->
            Ecto.Changeset.add_error(
              cs,
              :udfd,
              "Income assessment must be marked not required at or below INR 2.50 lakh"
            )

          amount <= 250_000 and outcome != "Not Required" ->
            Ecto.Changeset.add_error(
              cs,
              :udfd,
              "Outcome must be not required at or below INR 2.50 lakh"
            )

          amount > 250_000 and applicability != "Required — amount > ₹2.50 lakh" ->
            Ecto.Changeset.add_error(
              cs,
              :udfd,
              "Applicability must be required above INR 2.50 lakh"
            )

          amount > 250_000 and
              evidence not in ["ITR", "Bank Statements", "Credit Officer Business Discussion"] ->
            Ecto.Changeset.add_error(
              cs,
              :udfd,
              "Permitted income evidence is required above INR 2.50 lakh"
            )

          amount > 250_000 and outcome not in ["Satisfactory", "Refer", "Unsatisfactory"] ->
            Ecto.Changeset.add_error(cs, :udfd, "Income assessment outcome is required")

          true ->
            cs
        end
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Conditional Income Assessment record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Conditional Income Assessment",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Amount",
                render: fn rec ->
                  format_value.(
                    Map.get(rec, :applied_loan_amount) || Map.get(rec, "applied_loan_amount")
                  )
                end
              },
              %{
                label: "Applicability",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Income Assessment Applicability"))
                end
              },
              %{
                label: "Evidence",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Income Assessment Evidence*"))
                end
              },
              %{
                label: "Outcome",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Income Assessment Outcome*"))
                end
              },
              AttachmentHelpers.column("loan_requirement")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.LoanRequirementLive.FormComponent,
                inner_id: "gl_income-" <> to_string(application_id || :new),
                layout_key: "loan_requirement",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_new: fn _context ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                }
              end,
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    loan_requirement: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      requested_amount =
        case List.first(records) do
          nil ->
            nil

          record ->
            money_to_number.(
              Map.get(record, :applied_loan_amount) || Map.get(record, "applied_loan_amount")
            )
        end

      action_surface =
        if is_number(requested_amount) and requested_amount <= 250_000 do
          [
            "multi",
            [
              ["badge-success", "Income assessment not required"],
              [
                "text",
                "Requested amount is at or below ₹2.50 lakh. The policy does not require income evidence or an income-assessment decision."
              ],
              [
                "text",
                "The prior applicability action must retain the explicit Not Required values for audit."
              ],
              [
                "text",
                "If the requested amount later increases above ₹2.50 lakh, this action automatically exposes the assessment form."
              ]
            ]
          ]
        else
          table_form
        end

      guidance = [
        [
          "text",
          "Confirm the application and borrower context before changing data.",
          [class: "text-xs text-gray-600"]
        ],
        [
          "text",
          "Use the core record where it already carries the fact; do not create duplicate records.",
          [class: "text-xs text-gray-600"]
        ],
        [
          "text",
          "Attach evidence to the record that owns it and retain references for audit.",
          [class: "text-xs text-gray-600"]
        ],
        [
          "text",
          "A Return decision must contain a correction reason; a Reject/Refer decision must contain the policy reason.",
          [class: "text-xs text-gray-600"]
        ]
      ]

      [
        [
          "gl_income",
          ["text", "Conditional Income Assessment"],
          [
            "multi",
            [
              [
                "text",
                "At or below ₹2.50 lakh the assessment is system-marked Not Required; above it, record the permitted evidence and outcome.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

income_encoded = income_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Eligibility Review
# Owner entity: loan_requirement; layout: loan_requirement; module: DashWeb.LoanRequirementLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

eligibility_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        case Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") do
          nil -> []
          record -> [record]
        end

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []
      required_udf = ["Eligibility Decision*"]

      scoped_udf = [
        Map.new([
          {"name", "Eligibility Decision*"},
          {"type", "options"},
          {"prompt", "Select Eligibility Decision"},
          {"options", ["Pending", "Eligible", "Return", "Reject", "Refer"]}
        ]),
        Map.new([{"name", "Eligibility Decision Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.LoanRequirementLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        borrowers =
          Map.get(application, :sole_proprietorships) ||
            Map.get(application, "sole_proprietorships") || []

        primary =
          Enum.find(borrowers, fn borrower ->
            Map.get(borrower, :applicant_type) == "Applicant" or
              Map.get(borrower, "applicant_type") == "Applicant"
          end)

        loan =
          Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") ||
            %{}

        loan_udfd = Map.get(loan, :udfd) || Map.get(loan, "udfd") || %{}

        items =
          Map.get(application, :property_info) || Map.get(application, "property_info") || []

        kyc_rows =
          if primary,
            do:
              Map.get(primary, :sole_proprietorship_kyc_info) ||
                Map.get(primary, "sole_proprietorship_kyc_info") || [],
            else: []

        valid_kyc_rows =
          Enum.filter(kyc_rows, fn row ->
            row_udfd = Map.get(row, :udfd) || Map.get(row, "udfd") || %{}

            truthy?.(Map.get(row_udfd, "Document Verified*")) and
              truthy?.(Map.get(row_udfd, "Document Legible*"))
          end)

        categories =
          MapSet.new(
            Enum.map(valid_kyc_rows, fn row ->
              row_udfd = Map.get(row, :udfd) || Map.get(row, "udfd") || %{}
              Map.get(row_udfd, "Proof Category*")
            end)
          )

        financial =
          if primary,
            do:
              Map.get(primary, :sole_proprietorship_financial_info) ||
                Map.get(primary, "sole_proprietorship_financial_info") || %{},
            else: %{}

        bank_rows =
          Map.get(financial, :sole_proprietorship_bank_accounts) ||
            Map.get(financial, "sole_proprietorship_bank_accounts") || []

        verified_bank =
          Enum.any?(bank_rows, fn row ->
            row_udfd = Map.get(row, :udfd) || Map.get(row, "udfd") || %{}

            truthy?.(Map.get(row, :repayment_account) || Map.get(row, "repayment_account")) and
              truthy?.(Map.get(row_udfd, "Account-holder Name Match*"))
          end)

        cs =
          if primary,
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Primary borrower is required")

        primary_udfd =
          if primary, do: Map.get(primary, :udfd) || Map.get(primary, "udfd") || %{}, else: %{}

        cs =
          if truthy?.(Map.get(primary_udfd, "Resident Indian Declaration*")),
            do: cs,
            else:
              Ecto.Changeset.add_error(cs, :udfd, "Resident Indian eligibility is not confirmed")

        application_date =
          case Map.get(application, :inserted_at) || Map.get(application, "inserted_at") do
            %NaiveDateTime{} = ts -> NaiveDateTime.to_date(ts)
            %DateTime{} = ts -> DateTime.to_date(ts)
            %Date{} = date -> date
            _ -> Date.utc_today()
          end

        dob = if primary, do: Map.get(primary, :dob) || Map.get(primary, "dob"), else: nil

        requested_tenure =
          number.(Map.get(loan, :applied_loan_tenure) || Map.get(loan, "applied_loan_tenure"))

        add_months = fn date, months ->
          total_month = date.year * 12 + date.month - 1 + months
          year = div(total_month, 12)
          month = rem(total_month, 12) + 1
          last_day = Date.days_in_month(Date.new!(year, month, 1))
          Date.new!(year, month, min(date.day, last_day))
        end

        eighteenth_birthday = if match?(%Date{}, dob), do: add_months.(dob, 18 * 12), else: nil
        seventieth_birthday = if match?(%Date{}, dob), do: add_months.(dob, 70 * 12), else: nil

        projected_maturity =
          if is_number(requested_tenure),
            do: add_months.(application_date, trunc(requested_tenure)),
            else: nil

        cs =
          if eighteenth_birthday &&
               Date.compare(application_date, eighteenth_birthday) in [:eq, :gt],
             do: cs,
             else:
               Ecto.Changeset.add_error(
                 cs,
                 :udfd,
                 "Applicant must be at least 18 on the application date"
               )

        cs =
          if seventieth_birthday && projected_maturity &&
               Date.compare(projected_maturity, seventieth_birthday) in [:eq, :lt],
             do: cs,
             else:
               Ecto.Changeset.add_error(
                 cs,
                 :udfd,
                 "Applicant must not be older than 70 at projected maturity"
               )

        cs =
          if MapSet.subset?(
               MapSet.new(["Identity", "Address", "PAN / Form 60", "Photograph"]),
               categories
             ),
             do: cs,
             else: Ecto.Changeset.add_error(cs, :udfd, "KYC evidence categories are incomplete")

        cs =
          if verified_bank,
            do: cs,
            else:
              Ecto.Changeset.add_error(
                cs,
                :udfd,
                "A verified disbursement bank account is required"
              )

        cs =
          if items != [],
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Gold appraisal is incomplete")

        cs =
          if Map.get(loan_udfd, "Valuation Review Decision*") == "Clear",
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Valuation review clearance is required")

        amount =
          money_to_number.(
            Map.get(loan, :applied_loan_amount) || Map.get(loan, "applied_loan_amount")
          )

        cs =
          if is_number(amount) and amount > 250_000 and
               Map.get(loan_udfd, "Income Assessment Outcome*") != "Satisfactory",
             do:
               Ecto.Changeset.add_error(
                 cs,
                 :udfd,
                 "Satisfactory income assessment is required above ₹2.50 lakh"
               ),
             else: cs

        basis = Map.get(udfd, "Gold Ownership Basis*")
        family_consent = truthy?.(Map.get(udfd, "Family-owner Consent Collected"))

        family_applicant_present =
          Enum.any?(borrowers, fn borrower ->
            applicant_type =
              Map.get(borrower, :applicant_type) || Map.get(borrower, "applicant_type")

            borrower_udfd = Map.get(borrower, :udfd) || Map.get(borrower, "udfd") || %{}
            applicant_type == "Co-Applicant" and truthy?.(Map.get(borrower_udfd, "Gold Owner*"))
          end)

        cs =
          if basis == "Family owner written consent" and not family_consent,
            do: Ecto.Changeset.add_error(cs, :udfd, "Written family-owner consent is required"),
            else: cs

        cs =
          if basis == "Family owner joined as applicant" and not family_applicant_present,
            do:
              Ecto.Changeset.add_error(
                cs,
                :udfd,
                "Family gold owner must be captured as a co-applicant"
              ),
            else: cs

        ownership = basis
        decision = Map.get(udfd, "Eligibility Decision*")

        cs =
          if ownership in [
               "Self-owned",
               "Family owner joined as applicant",
               "Family owner written consent"
             ],
             do: cs,
             else: Ecto.Changeset.add_error(cs, :udfd, "Gold ownership route is incomplete")

        cs =
          if falsey?.(Map.get(udfd, "Gold Already Pledged Elsewhere*")),
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Already-pledged gold is not eligible")

        cs =
          if truthy?.(Map.get(udfd, "Prohibited End-use Declaration Confirmed*")),
            do: cs,
            else:
              Ecto.Changeset.add_error(cs, :udfd, "Prohibited end-use declaration is required")

        cs =
          if decision in ["Eligible", "Return", "Reject", "Refer"],
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Eligibility decision is required")

        if decision in ["Return", "Reject", "Refer"] and
             Map.get(udfd, "Eligibility Decision Notes") in [nil, ""],
           do: Ecto.Changeset.add_error(cs, :udfd, "Decision notes are required"),
           else: cs
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Eligibility Review record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Eligibility Review",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Applicant",
                render: fn rec ->
                  format_value.(
                    Map.get(rec, :primary_borrower) || Map.get(rec, "primary_borrower")
                  )
                end
              },
              %{
                label: "Decision",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Eligibility Decision*"))
                end
              },
              %{
                label: "Notes",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Eligibility Decision Notes"))
                end
              },
              AttachmentHelpers.column("loan_requirement")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.LoanRequirementLive.FormComponent,
                inner_id: "gl_eligibility-" <> to_string(application_id || :new),
                layout_key: "loan_requirement",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    loan_requirement: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_eligibility",
          ["text", "Eligibility Review"],
          [
            "multi",
            [
              [
                "text",
                "Review the borrower, KYC, ownership, bank, appraisal, valuation and conditional-income results before recording a decision.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

eligibility_encoded = eligibility_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Sanction Terms and Pricing
# Owner entity: sanction_details; layout: sanction_details; module: DashWeb.SanctionDetailsLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

sanction_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        case Map.get(application, :sanction_details) || Map.get(application, "sanction_details") do
          nil -> []
          record -> [record]
        end

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = [
        :loan_amount,
        :secured,
        :tenure_type,
        :tenure,
        :rate_of_interest,
        :annualized_percentage_rate
      ]

      required_udf = [
        "Sanction Repayment Option*",
        "Pricing Rationale*",
        "Rate Fixed for Loan Life*",
        "Sanction Reference*",
        "Sanction Date*",
        "Maturity Date*"
      ]

      scoped_udf = [
        Map.new([
          {"name", "Sanction Repayment Option*"},
          {"type", "options"},
          {"prompt", "Select Sanction Repayment Option"},
          {"options", ["Bullet", "Interest Only", "EMI", "Overdraft"]}
        ]),
        Map.new([{"name", "Pricing Rationale*"}, {"type", "textarea"}]),
        Map.new([{"name", "Rate Fixed for Loan Life*"}, {"type", "boolean"}]),
        Map.new([{"name", "Sanction Reference*"}, {"type", "text"}]),
        Map.new([{"name", "Sanction Date*"}, {"type", "date"}]),
        Map.new([{"name", "Maturity Date*"}, {"type", "date"}])
      ]

      scoped_layout =
        DashWeb.SanctionDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] ->
          field in [
            "loan_amount",
            "secured",
            "tenure_type",
            "tenure",
            "rate_of_interest",
            "annualized_percentage_rate",
            "udfd",
            "attachments"
          ]
        end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        amount = money_to_number.(Ecto.Changeset.get_field(cs, :loan_amount))
        rate = Ecto.Changeset.get_field(cs, :rate_of_interest)
        tenure = Ecto.Changeset.get_field(cs, :tenure)
        repayment = Map.get(udfd, "Sanction Repayment Option*")

        loan =
          Map.get(application, :loan_requirement) || Map.get(application, "loan_requirement") ||
            %{}

        loan_udfd = Map.get(loan, :udfd) || Map.get(loan, "udfd") || %{}
        eligible = number.(Map.get(loan_udfd, "Maximum Eligible Loan (₹)"))
        eligibility_udfd = loan_udfd

        {minimum, maximum} =
          cond do
            amount && amount <= 250_000 -> {12.0, 18.0}
            amount && amount <= 500_000 -> {11.0, 16.0}
            amount -> {10.0, 14.0}
            true -> {nil, nil}
          end

        limit =
          case repayment do
            "Bullet" -> 12
            "Interest Only" -> 24
            "EMI" -> 36
            "Overdraft" -> 12
            _ -> nil
          end

        cs =
          if amount && eligible && amount <= eligible,
            do: cs,
            else:
              Ecto.Changeset.add_error(
                cs,
                :loan_amount,
                "Sanction amount exceeds eligible amount"
              )

        cs =
          if Map.get(eligibility_udfd, "Eligibility Decision*") == "Eligible",
            do: cs,
            else:
              Ecto.Changeset.add_error(
                cs,
                :udfd,
                "Eligible application decision is required before sanction"
              )

        cs =
          if (rate && minimum && rate >= minimum) and rate <= maximum,
            do: cs,
            else:
              Ecto.Changeset.add_error(cs, :rate_of_interest, "Rate is outside the policy band")

        cs =
          if (tenure && limit && tenure >= 3) and tenure <= limit,
            do: cs,
            else:
              Ecto.Changeset.add_error(
                cs,
                :tenure,
                "Tenure is outside the repayment-option limit"
              )

        cs =
          if truthy?.(Ecto.Changeset.get_field(cs, :secured)),
            do: cs,
            else: Ecto.Changeset.add_error(cs, :secured, "Gold loan must be secured")

        cs =
          if truthy?.(Map.get(udfd, "Rate Fixed for Loan Life*")),
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Fixed-rate confirmation is required")

        sanction_date = Map.get(udfd, "Sanction Date*")
        maturity_date = Map.get(udfd, "Maturity Date*")

        primary =
          Enum.find(
            Map.get(application, :sole_proprietorships) ||
              Map.get(application, "sole_proprietorships") || [],
            fn borrower ->
              Map.get(borrower, :applicant_type) == "Applicant" or
                Map.get(borrower, "applicant_type") == "Applicant"
            end
          )

        dob = if primary, do: Map.get(primary, :dob) || Map.get(primary, "dob"), else: nil

        cs =
          if match?(%Date{}, dob) and match?(%Date{}, maturity_date) do
            maturity_age =
              maturity_date.year - dob.year -
                if({maturity_date.month, maturity_date.day} < {dob.month, dob.day},
                  do: 1,
                  else: 0
                )

            if maturity_age <= 70,
              do: cs,
              else:
                Ecto.Changeset.add_error(cs, :udfd, "Borrower must not exceed age 70 at maturity")
          else
            Ecto.Changeset.add_error(
              cs,
              :udfd,
              "DOB and maturity date are required for maturity-age validation"
            )
          end

        collateral = number.(Map.get(loan_udfd, "Assessed Collateral Value (₹)"))
        applied_ltv = number.(Map.get(loan_udfd, "Applied LTV Cap (%)"))

        days =
          if match?(%Date{}, sanction_date) and match?(%Date{}, maturity_date),
            do: Date.diff(maturity_date, sanction_date),
            else: nil

        obligation =
          if (repayment == "Bullet" and amount) && rate && days && days > 0,
            do: amount * (1.0 + rate / 100.0 * days / 365.0),
            else: nil

        principal_cap =
          if (repayment == "Bullet" and collateral) && applied_ltv && rate && days && days > 0,
            do:
              Float.floor(
                collateral * applied_ltv / 100.0 / (1.0 + rate / 100.0 * days / 365.0) / 100.0
              ) * 100.0,
            else: nil

        cs =
          if ((repayment == "Bullet" and obligation) && collateral && applied_ltv) and
               obligation > collateral * applied_ltv / 100.0 + 1.0,
             do:
               Ecto.Changeset.add_error(
                 cs,
                 :loan_amount,
                 "Bullet maturity obligation exceeds LTV ceiling"
               ),
             else: cs

        updated =
          udfd
          |> Map.put("Approved Eligible Amount (₹)", eligible)
          |> Map.put("Policy ROI Minimum (%)", minimum)
          |> Map.put("Policy ROI Maximum (%)", maximum)
          |> Map.put("Interest Calculation Basis", "Actual outstanding / actual days / 365")
          |> Map.put("Maturity LTV Obligation (₹)", obligation)
          |> Map.put("Bullet Principal Cap (₹)", principal_cap)

        Ecto.Changeset.put_change(cs, :udfd, updated)
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Sanction Terms and Pricing record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Sanction Terms and Pricing",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Amount",
                render: fn rec ->
                  format_value.(Map.get(rec, :loan_amount) || Map.get(rec, "loan_amount"))
                end
              },
              %{
                label: "Tenure",
                render: fn rec ->
                  format_value.(Map.get(rec, :tenure) || Map.get(rec, "tenure"))
                end
              },
              %{
                label: "Rate",
                render: fn rec ->
                  format_value.(
                    Map.get(rec, :rate_of_interest) || Map.get(rec, "rate_of_interest")
                  )
                end
              },
              %{
                label: "APR",
                render: fn rec ->
                  format_value.(
                    Map.get(rec, :annualized_percentage_rate) ||
                      Map.get(rec, "annualized_percentage_rate")
                  )
                end
              },
              %{
                label: "Reference",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Sanction Reference*"))
                end
              },
              AttachmentHelpers.column("sanction_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.SanctionDetailsLive.FormComponent,
                inner_id: "gl_sanction-" <> to_string(application_id || :new),
                layout_key: "sanction_details",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_new: fn _context ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                }
              end,
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    sanction_details: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_sanction",
          ["text", "Sanction Terms and Pricing"],
          [
            "multi",
            [
              [
                "text",
                "Capture final terms after eligibility clearance; policy rate bands and maturity LTV are validated on save.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

sanction_encoded = sanction_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Sanction Approval
# Owner entity: sanction_details; layout: sanction_details; module: DashWeb.SanctionDetailsLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

sanction_review_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        case Map.get(application, :sanction_details) || Map.get(application, "sanction_details") do
          nil -> []
          record -> [record]
        end

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []
      required_udf = ["Sanction Approval Decision*"]

      scoped_udf = [
        Map.new([
          {"name", "Sanction Approval Decision*"},
          {"type", "options"},
          {"prompt", "Select Sanction Approval Decision"},
          {"options", ["Pending", "Approve", "Return", "Reject", "Refer"]}
        ]),
        Map.new([{"name", "Sanction Approval Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.SanctionDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        decision = Map.get(udfd, "Sanction Approval Decision*")

        cs =
          if decision in ["Approve", "Return", "Reject", "Refer"],
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Sanction approval decision is required")

        if decision in ["Return", "Reject", "Refer"] and
             Map.get(udfd, "Sanction Approval Notes") in [nil, ""],
           do: Ecto.Changeset.add_error(cs, :udfd, "Approval notes are required"),
           else: cs
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Sanction Approval record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Sanction Approval",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Amount",
                render: fn rec ->
                  format_value.(Map.get(rec, :loan_amount) || Map.get(rec, "loan_amount"))
                end
              },
              %{
                label: "Rate",
                render: fn rec ->
                  format_value.(
                    Map.get(rec, :rate_of_interest) || Map.get(rec, "rate_of_interest")
                  )
                end
              },
              %{
                label: "Eligible",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Approved Eligible Amount (₹)"))
                end
              },
              %{
                label: "Decision",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Sanction Approval Decision*"))
                end
              },
              AttachmentHelpers.column("sanction_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.SanctionDetailsLive.FormComponent,
                inner_id: "gl_sanction_review-" <> to_string(application_id || :new),
                layout_key: "sanction_details",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    sanction_details: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_sanction_review",
          ["text", "Sanction Approval"],
          [
            "multi",
            [
              [
                "text",
                "Independently approve or return the captured sanction terms.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

sanction_review_encoded = sanction_review_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Permitted Charges
# Owner entity: loan_application_fee; layout: loan_application_fee; module: DashWeb.LoanApplicationFeeLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

charges_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        Map.get(application, :loan_application_fee) ||
          Map.get(application, "loan_application_fee") || []

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = [:fee_type, :payment_method]
      required_udf = ["Charge Calculation Reference*", "Charge Review Decision*"]

      scoped_udf = [
        Map.new([{"name", "GST Rate Applied (%)"}, {"type", "number"}]),
        Map.new([{"name", "Packet Count"}, {"type", "number"}]),
        Map.new([{"name", "Stamp Duty Actual (₹)"}, {"type", "number"}]),
        Map.new([{"name", "Charge Calculation Reference*"}, {"type", "text"}]),
        Map.new([
          {"name", "Charge Review Decision*"},
          {"type", "options"},
          {"prompt", "Select Charge Review Decision"},
          {"options", ["Pending", "Clear", "Return"]}
        ]),
        Map.new([{"name", "Charge Review Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.LoanApplicationFeeLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] ->
          field in ["fee_type", "payment_method", "udfd", "attachments"]
        end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        head = Ecto.Changeset.get_field(cs, :fee_type)
        packet_count = number.(Map.get(udfd, "Packet Count"))
        gst_rate = number.(Map.get(udfd, "GST Rate Applied (%)"))

        sanction =
          Map.get(application, :sanction_details) || Map.get(application, "sanction_details") ||
            %{}

        sanctioned =
          money_to_number.(Map.get(sanction, :loan_amount) || Map.get(sanction, "loan_amount"))

        sanction_udfd = Map.get(sanction, :udfd) || Map.get(sanction, "udfd") || %{}
        stamp_duty = number.(Map.get(udfd, "Stamp Duty Actual (₹)"))

        base_fee =
          case head do
            "Processing" when is_number(sanctioned) ->
              sanctioned * 0.005

            "Legal and Technical" when is_number(packet_count) and packet_count > 0 ->
              250.0 * packet_count

            "Document" ->
              250.0

            "Stamp Duty" when is_number(stamp_duty) and stamp_duty >= 0 ->
              stamp_duty

            _ ->
              nil
          end

        gst =
          if (head != "Stamp Duty" and base_fee) && gst_rate && gst_rate >= 0,
            do: base_fee * gst_rate / 100.0,
            else: 0.0

        net = if base_fee, do: base_fee + gst, else: nil

        cs =
          if head in ["Processing", "Legal and Technical", "Document", "Stamp Duty"],
            do: cs,
            else:
              Ecto.Changeset.add_error(
                cs,
                :fee_type,
                "Only policy-listed pre-disbursement charges are allowed"
              )

        cs =
          if Map.get(sanction_udfd, "Sanction Approval Decision*") == "Approve",
            do: cs,
            else:
              Ecto.Changeset.add_error(cs, :udfd, "Approved sanction is required before charges")

        cs =
          if head == "Legal and Technical" and not (is_number(packet_count) and packet_count > 0),
            do: Ecto.Changeset.add_error(cs, :udfd, "Positive packet count is required"),
            else: cs

        cs =
          if head != "Stamp Duty" and not (is_number(gst_rate) and gst_rate >= 0),
            do:
              Ecto.Changeset.add_error(
                cs,
                :udfd,
                "Current GST rate is required; no rate is hard-coded"
              ),
            else: cs

        cs =
          if Map.get(udfd, "Charge Calculation Reference*") in [nil, ""],
            do:
              Ecto.Changeset.add_error(
                cs,
                :udfd,
                "Charge calculation/statutory reference is required"
              ),
            else: cs

        cs =
          if Map.get(udfd, "Charge Review Decision*") == "Clear",
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Charge review must be clear")

        cs =
          Ecto.Changeset.put_change(
            cs,
            :fee_amount,
            if(base_fee, do: %Money{amount: round(base_fee * 100), currency: :INR}, else: nil)
          )

        cs =
          Ecto.Changeset.put_change(
            cs,
            :net_fees,
            if(net, do: %Money{amount: round(net * 100), currency: :INR}, else: nil)
          )

        Ecto.Changeset.put_change(cs, :udfd, Map.put(udfd, "GST Amount (₹)", gst))
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Permitted Charges record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Permitted Charges",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Charge",
                render: fn rec ->
                  format_value.(Map.get(rec, :fee_type) || Map.get(rec, "fee_type"))
                end
              },
              %{
                label: "Base",
                render: fn rec ->
                  format_value.(Map.get(rec, :fee_amount) || Map.get(rec, "fee_amount"))
                end
              },
              %{
                label: "GST",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "GST Amount (₹)"))
                end
              },
              %{
                label: "Net",
                render: fn rec ->
                  format_value.(Map.get(rec, :net_fees) || Map.get(rec, "net_fees"))
                end
              },
              %{
                label: "Review",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Charge Review Decision*"))
                end
              },
              AttachmentHelpers.column("loan_application_fee")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.LoanApplicationFeeLive.FormComponent,
                inner_id: "gl_charges-" <> to_string(application_id || :new),
                layout_key: "loan_application_fee",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_new: fn _context ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                }
              end,
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    loan_application_fee: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_charges",
          ["text", "Permitted Charges"],
          [
            "multi",
            [
              [
                "text",
                "Add only policy-listed charges. Base amount, GST and net charge are derived where the policy supplies a formula.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

charges_encoded = charges_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Key Fact Statement
# Owner entity: sanction_details; layout: sanction_details; module: DashWeb.SanctionDetailsLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

kfs_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        case Map.get(application, :sanction_details) || Map.get(application, "sanction_details") do
          nil -> []
          record -> [record]
        end

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = [:annualized_percentage_rate]

      required_udf = [
        "KFS Generated*",
        "KFS Reference*",
        "KFS Delivered Before Signature*",
        "KFS Acknowledged*"
      ]

      scoped_udf = [
        Map.new([{"name", "KFS Generated*"}, {"type", "boolean"}]),
        Map.new([{"name", "KFS Reference*"}, {"type", "text"}]),
        Map.new([{"name", "KFS Delivered Before Signature*"}, {"type", "boolean"}]),
        Map.new([{"name", "KFS Acknowledged*"}, {"type", "boolean"}])
      ]

      scoped_layout =
        DashWeb.SanctionDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] ->
          field in ["annualized_percentage_rate", "udfd", "attachments"]
        end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        required_true = ["KFS Generated*", "KFS Delivered Before Signature*", "KFS Acknowledged*"]

        cs =
          Enum.reduce(required_true, cs, fn field, acc ->
            if truthy?.(Map.get(udfd, field)),
              do: acc,
              else: Ecto.Changeset.add_error(acc, :udfd, "#{field} must be confirmed")
          end)

        if Map.get(udfd, "KFS Reference*") in [nil, ""],
          do: Ecto.Changeset.add_error(cs, :udfd, "KFS reference is required"),
          else: cs
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Key Fact Statement record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Key Fact Statement",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "APR",
                render: fn rec ->
                  format_value.(
                    Map.get(rec, :annualized_percentage_rate) ||
                      Map.get(rec, "annualized_percentage_rate")
                  )
                end
              },
              %{
                label: "Reference",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "KFS Reference*"))
                end
              },
              %{
                label: "Before Signature",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "KFS Delivered Before Signature*"))
                end
              },
              AttachmentHelpers.column("sanction_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.SanctionDetailsLive.FormComponent,
                inner_id: "gl_kfs-" <> to_string(application_id || :new),
                layout_key: "sanction_details",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_new: fn _context ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                }
              end,
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    sanction_details: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_kfs",
          ["text", "Key Fact Statement"],
          [
            "multi",
            [
              [
                "text",
                "Record KFS generation, delivery before signature and borrower acknowledgement.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

kfs_encoded = kfs_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Execute Loan Documents
# Owner entity: sanction_details; layout: sanction_details; module: DashWeb.SanctionDetailsLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

documents_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        case Map.get(application, :sanction_details) || Map.get(application, "sanction_details") do
          nil -> []
          record -> [record]
        end

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []

      required_udf = [
        "Sanction Letter Issued*",
        "Sanction Letter Reference*",
        "Loan Agreement Signed*",
        "Loan Agreement Reference*",
        "Borrower Can Read Documents*",
        "Terms Explained in Preferred Language*"
      ]

      scoped_udf = [
        Map.new([{"name", "Sanction Letter Issued*"}, {"type", "boolean"}]),
        Map.new([{"name", "Sanction Letter Reference*"}, {"type", "text"}]),
        Map.new([{"name", "Loan Agreement Signed*"}, {"type", "boolean"}]),
        Map.new([{"name", "Loan Agreement Reference*"}, {"type", "text"}]),
        Map.new([{"name", "Borrower Can Read Documents*"}, {"type", "boolean"}]),
        Map.new([{"name", "Terms Explained in Preferred Language*"}, {"type", "boolean"}]),
        Map.new([{"name", "Independent Witness Name"}, {"type", "text"}]),
        Map.new([{"name", "Independent Witness ID / Reference"}, {"type", "text"}]),
        Map.new([{"name", "Witness Not Lender Employee Confirmed"}, {"type", "boolean"}])
      ]

      scoped_layout =
        DashWeb.SanctionDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        confirmations = [
          "Sanction Letter Issued*",
          "Loan Agreement Signed*",
          "Terms Explained in Preferred Language*"
        ]

        cs =
          Enum.reduce(confirmations, cs, fn field, acc ->
            if truthy?.(Map.get(udfd, field)),
              do: acc,
              else: Ecto.Changeset.add_error(acc, :udfd, "#{field} must be confirmed")
          end)

        cs =
          Enum.reduce(["Sanction Letter Reference*", "Loan Agreement Reference*"], cs, fn field,
                                                                                          acc ->
            if Map.get(udfd, field) in [nil, ""],
              do: Ecto.Changeset.add_error(acc, :udfd, "#{field} is required"),
              else: acc
          end)

        if falsey?.(Map.get(udfd, "Borrower Can Read Documents*")) do
          cs =
            Enum.reduce(
              ["Independent Witness Name", "Independent Witness ID / Reference"],
              cs,
              fn field, acc ->
                if Map.get(udfd, field) in [nil, ""],
                  do: Ecto.Changeset.add_error(acc, :udfd, "#{field} is required"),
                  else: acc
              end
            )

          if truthy?.(Map.get(udfd, "Witness Not Lender Employee Confirmed")),
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Witness must be independent of the lender")
        else
          cs
        end
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Execute Loan Documents record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Execute Loan Documents",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Sanction Letter",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Sanction Letter Reference*"))
                end
              },
              %{
                label: "Agreement",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Loan Agreement Reference*"))
                end
              },
              %{
                label: "Language",
                render: fn rec ->
                  format_value.(
                    Map.get(record_udfd.(rec), "Terms Explained in Preferred Language*")
                  )
                end
              },
              %{
                label: "Witness",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Independent Witness Name"))
                end
              },
              AttachmentHelpers.column("sanction_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.SanctionDetailsLive.FormComponent,
                inner_id: "gl_documents-" <> to_string(application_id || :new),
                layout_key: "sanction_details",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_new: fn _context ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                }
              end,
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    sanction_details: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_documents",
          ["text", "Execute Loan Documents"],
          [
            "multi",
            [
              [
                "text",
                "Record the sanction letter, agreement, language explanation and witness evidence where applicable.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

documents_encoded = documents_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Document Review
# Owner entity: sanction_details; layout: sanction_details; module: DashWeb.SanctionDetailsLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

document_review_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        case Map.get(application, :sanction_details) || Map.get(application, "sanction_details") do
          nil -> []
          record -> [record]
        end

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []
      required_udf = ["Document Review Decision*"]

      scoped_udf = [
        Map.new([
          {"name", "Document Review Decision*"},
          {"type", "options"},
          {"prompt", "Select Document Review Decision"},
          {"options", ["Pending", "Clear", "Return", "Reject"]}
        ]),
        Map.new([{"name", "Document Review Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.SanctionDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        required_true = [
          "KFS Generated*",
          "KFS Delivered Before Signature*",
          "Sanction Letter Issued*",
          "Loan Agreement Signed*"
        ]

        cs =
          Enum.reduce(required_true, cs, fn field, acc ->
            if truthy?.(Map.get(udfd, field)),
              do: acc,
              else: Ecto.Changeset.add_error(acc, :udfd, "#{field} must be complete")
          end)

        decision = Map.get(udfd, "Document Review Decision*")

        cs =
          if decision in ["Clear", "Return", "Reject"],
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Document review decision is required")

        if decision in ["Return", "Reject"] and
             Map.get(udfd, "Document Review Notes") in [nil, ""],
           do: Ecto.Changeset.add_error(cs, :udfd, "Document review notes are required"),
           else: cs
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Document Review record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Document Review",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "KFS",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "KFS Reference*"))
                end
              },
              %{
                label: "Assay Certificate",
                render: fn _rec -> "Available from gold-item schedule" end
              },
              %{
                label: "Agreement",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Loan Agreement Reference*"))
                end
              },
              %{
                label: "Decision",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Document Review Decision*"))
                end
              },
              AttachmentHelpers.column("sanction_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.SanctionDetailsLive.FormComponent,
                inner_id: "gl_document_review-" <> to_string(application_id || :new),
                layout_key: "sanction_details",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    sanction_details: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_document_review",
          ["text", "Document Review"],
          [
            "multi",
            [
              [
                "text",
                "Independently verify KFS ordering and document execution before custody.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

document_review_encoded = document_review_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Seal Gold Packet
# Owner entity: disbursal_details; layout: disbursal_details; module: DashWeb.DisbursalDetailsLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

packet_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        Map.get(application, :disbursal_details) || Map.get(application, "disbursal_details") ||
          []

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []

      required_udf = [
        "Packet Sealed in Borrower Presence*",
        "First Packet Sealing Officer ID*",
        "Second Packet Sealing Officer ID*",
        "Tamper-evident Seal Number*",
        "Sealed Packet Weight (g)*"
      ]

      scoped_udf = [
        Map.new([{"name", "Packet Sealed in Borrower Presence*"}, {"type", "boolean"}]),
        Map.new([{"name", "First Packet Sealing Officer ID*"}, {"type", "text"}]),
        Map.new([{"name", "Second Packet Sealing Officer ID*"}, {"type", "text"}]),
        Map.new([{"name", "Tamper-evident Seal Number*"}, {"type", "text"}]),
        Map.new([{"name", "Sealed Packet Weight (g)*"}, {"type", "number"}])
      ]

      scoped_layout =
        DashWeb.DisbursalDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        required_true = [
          "Packet Sealed in Borrower Presence*",
          "Dual Officer Signatures Confirmed"
        ]

        cs =
          Enum.reduce(required_true, cs, fn field, acc ->
            if truthy?.(Map.get(udfd, field)),
              do: acc,
              else: Ecto.Changeset.add_error(acc, :udfd, "#{field} must be confirmed")
          end)

        seal = Map.get(udfd, "Tamper-evident Seal Number*")
        weight = Map.get(udfd, "Sealed Packet Weight (g)*")
        first_officer = Map.get(udfd, "First Packet Sealing Officer ID*")
        second_officer = Map.get(udfd, "Second Packet Sealing Officer ID*")

        cs =
          if seal in [nil, ""],
            do: Ecto.Changeset.add_error(cs, :udfd, "Tamper-evident seal number is required"),
            else: cs

        cs =
          if first_officer in [nil, ""] or second_officer in [nil, ""],
            do:
              Ecto.Changeset.add_error(cs, :udfd, "Two packet-sealing officer IDs are required"),
            else: cs

        cs =
          if first_officer == second_officer and first_officer not in [nil, ""],
            do:
              Ecto.Changeset.add_error(
                cs,
                :udfd,
                "Packet-sealing officers must be different people"
              ),
            else: cs

        if number.(weight) && number.(weight) > 0,
          do: cs,
          else: Ecto.Changeset.add_error(cs, :udfd, "Sealed packet weight must be positive")
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Seal Gold Packet record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Seal Gold Packet",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Seal",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Tamper-evident Seal Number*"))
                end
              },
              %{
                label: "Weight",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Sealed Packet Weight (g)*"))
                end
              },
              %{
                label: "First Officer",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "First Packet Sealing Officer ID*"))
                end
              },
              %{
                label: "Second Officer",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Second Packet Sealing Officer ID*"))
                end
              },
              AttachmentHelpers.column("disbursal_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.DisbursalDetailsLive.FormComponent,
                inner_id: "gl_packet-" <> to_string(application_id || :new),
                layout_key: "disbursal_details",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_new: fn _context ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                }
              end,
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    disbursal_detail: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_packet",
          ["text", "Seal Gold Packet"],
          [
            "multi",
            [
              [
                "text",
                "Record sealing in the borrower’s presence, dual officers, seal number and packet weight.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

packet_encoded = packet_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Vault and Dual Custody
# Owner entity: disbursal_details; layout: disbursal_details; module: DashWeb.DisbursalDetailsLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

custody_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        Map.get(application, :disbursal_details) || Map.get(application, "disbursal_details") ||
          []

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []

      required_udf = [
        "First Custodian ID*",
        "Second Custodian ID*",
        "Packet Stored in Branch Vault*",
        "Vault Location / ID*",
        "Vault Entry Reference*",
        "Vault Entry Date*",
        "Joint Lock Confirmed*",
        "Lender Staff Custody Confirmed*",
        "Collateral Insurance Active*",
        "Insurance Policy Reference*",
        "No Re-pledge Confirmation*"
      ]

      scoped_udf = [
        Map.new([{"name", "First Custodian ID*"}, {"type", "text"}]),
        Map.new([{"name", "Second Custodian ID*"}, {"type", "text"}]),
        Map.new([{"name", "Packet Stored in Branch Vault*"}, {"type", "boolean"}]),
        Map.new([{"name", "Vault Location / ID*"}, {"type", "text"}]),
        Map.new([{"name", "Vault Entry Reference*"}, {"type", "text"}]),
        Map.new([{"name", "Vault Entry Date*"}, {"type", "date"}]),
        Map.new([{"name", "Joint Lock Confirmed*"}, {"type", "boolean"}]),
        Map.new([{"name", "Lender Staff Custody Confirmed*"}, {"type", "boolean"}]),
        Map.new([{"name", "Collateral Insurance Active*"}, {"type", "boolean"}]),
        Map.new([{"name", "Insurance Policy Reference*"}, {"type", "text"}]),
        Map.new([{"name", "No Re-pledge Confirmation*"}, {"type", "boolean"}])
      ]

      scoped_layout =
        DashWeb.DisbursalDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        first = Map.get(udfd, "First Custodian ID*")
        second = Map.get(udfd, "Second Custodian ID*")

        cs =
          if first in [nil, ""] or second in [nil, ""],
            do: Ecto.Changeset.add_error(cs, :udfd, "Two custodian IDs are required"),
            else: cs

        cs =
          if first == second and first not in [nil, ""],
            do: Ecto.Changeset.add_error(cs, :udfd, "Custodians must be different people"),
            else: cs

        required_true = [
          "Packet Stored in Branch Vault*",
          "Joint Lock Confirmed*",
          "Lender Staff Custody Confirmed*",
          "Collateral Insurance Active*",
          "No Re-pledge Confirmation*"
        ]

        cs =
          Enum.reduce(required_true, cs, fn field, acc ->
            if truthy?.(Map.get(udfd, field)),
              do: acc,
              else: Ecto.Changeset.add_error(acc, :udfd, "#{field} must be confirmed")
          end)

        Enum.reduce(
          ["Vault Location / ID*", "Vault Entry Reference*", "Insurance Policy Reference*"],
          cs,
          fn field, acc ->
            if Map.get(udfd, field) in [nil, ""],
              do: Ecto.Changeset.add_error(acc, :udfd, "#{field} is required"),
              else: acc
          end
        )
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Vault and Dual Custody record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Vault and Dual Custody",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "First Custodian",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "First Custodian ID*"))
                end
              },
              %{
                label: "Second Custodian",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Second Custodian ID*"))
                end
              },
              %{
                label: "Vault",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Vault Entry Reference*"))
                end
              },
              %{
                label: "Insurance",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Insurance Policy Reference*"))
                end
              },
              AttachmentHelpers.column("disbursal_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.DisbursalDetailsLive.FormComponent,
                inner_id: "gl_custody-" <> to_string(application_id || :new),
                layout_key: "disbursal_details",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_new: fn _context ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                }
              end,
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    disbursal_detail: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_custody",
          ["text", "Vault and Dual Custody"],
          [
            "multi",
            [
              [
                "text",
                "Record branch-vault lodgement, dual custody, insurance and no-repledge controls.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

custody_encoded = custody_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Custody Clearance
# Owner entity: disbursal_details; layout: disbursal_details; module: DashWeb.DisbursalDetailsLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

custody_review_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        Map.get(application, :disbursal_details) || Map.get(application, "disbursal_details") ||
          []

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []
      required_udf = ["Custody Review Decision*"]

      scoped_udf = [
        Map.new([
          {"name", "Custody Review Decision*"},
          {"type", "options"},
          {"prompt", "Select Custody Review Decision"},
          {"options", ["Pending", "Clear", "Return", "Reject"]}
        ]),
        Map.new([{"name", "Custody Review Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.DisbursalDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        required_true = [
          "Packet Sealed in Borrower Presence*",
          "Packet Stored in Branch Vault*",
          "Joint Lock Confirmed*",
          "Lender Staff Custody Confirmed*",
          "Collateral Insurance Active*",
          "No Re-pledge Confirmation*"
        ]

        cs =
          Enum.reduce(required_true, cs, fn field, acc ->
            if truthy?.(Map.get(udfd, field)),
              do: acc,
              else: Ecto.Changeset.add_error(acc, :udfd, "#{field} must be complete")
          end)

        sanction =
          Map.get(application, :sanction_details) || Map.get(application, "sanction_details") ||
            %{}

        sanction_udfd = Map.get(sanction, :udfd) || Map.get(sanction, "udfd") || %{}

        cs =
          if Map.get(sanction_udfd, "Document Review Decision*") == "Clear",
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Document clearance is required")

        decision = Map.get(udfd, "Custody Review Decision*")

        cs =
          if decision in ["Clear", "Return", "Reject"],
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Custody review decision is required")

        if decision in ["Return", "Reject"] and
             Map.get(udfd, "Custody Review Notes") in [nil, ""],
           do: Ecto.Changeset.add_error(cs, :udfd, "Custody review notes are required"),
           else: cs
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Custody Clearance record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Custody Clearance",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Seal",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Tamper-evident Seal Number*"))
                end
              },
              %{
                label: "Vault",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Vault Entry Reference*"))
                end
              },
              %{
                label: "Insurance",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Insurance Policy Reference*"))
                end
              },
              %{
                label: "Decision",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Custody Review Decision*"))
                end
              },
              AttachmentHelpers.column("disbursal_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.DisbursalDetailsLive.FormComponent,
                inner_id: "gl_custody_review-" <> to_string(application_id || :new),
                layout_key: "disbursal_details",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    disbursal_detail: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_custody_review",
          ["text", "Custody Clearance"],
          [
            "multi",
            [
              [
                "text",
                "Independently clear the custody record after document clearance.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

custody_review_encoded = custody_review_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Disbursement Authorization
# Owner entity: disbursal_details; layout: disbursal_details; module: DashWeb.DisbursalDetailsLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

disbursement_authorization_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        Map.get(application, :disbursal_details) || Map.get(application, "disbursal_details") ||
          []

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []

      required_udf = [
        "Verified Payout Account Match Confirmed*",
        "Bank Verification Reference*",
        "Disbursement Authorization Decision*",
        "Disbursement Authorization Reference*"
      ]

      scoped_udf = [
        Map.new([{"name", "Verified Payout Account Match Confirmed*"}, {"type", "boolean"}]),
        Map.new([{"name", "Bank Verification Reference*"}, {"type", "text"}]),
        Map.new([
          {"name", "Disbursement Authorization Decision*"},
          {"type", "options"},
          {"prompt", "Select Disbursement Authorization Decision"},
          {"options", ["Pending", "Authorize", "Return", "Reject"]}
        ]),
        Map.new([{"name", "Disbursement Authorization Reference*"}, {"type", "text"}]),
        Map.new([{"name", "Disbursement Authorization Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.DisbursalDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        sanction =
          Map.get(application, :sanction_details) || Map.get(application, "sanction_details") ||
            %{}

        sanction_udfd = Map.get(sanction, :udfd) || Map.get(sanction, "udfd") || %{}

        cs =
          if Map.get(sanction_udfd, "Sanction Approval Decision*") == "Approve",
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Sanction approval is required")

        cs =
          if Map.get(sanction_udfd, "Document Review Decision*") == "Clear",
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Document clearance is required")

        cs =
          if Map.get(udfd, "Custody Review Decision*") == "Clear",
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Custody clearance is required")

        cs =
          if truthy?.(Map.get(udfd, "Verified Payout Account Match Confirmed*")),
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Verified payout account must be confirmed")

        decision = Map.get(udfd, "Disbursement Authorization Decision*")

        cs =
          if decision in ["Authorize", "Return", "Reject"],
            do: cs,
            else:
              Ecto.Changeset.add_error(
                cs,
                :udfd,
                "Disbursement authorization decision is required"
              )

        if decision in ["Return", "Reject"] and
             Map.get(udfd, "Disbursement Authorization Notes") in [nil, ""],
           do: Ecto.Changeset.add_error(cs, :udfd, "Authorization notes are required"),
           else: cs
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Disbursement Authorization record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Disbursement Authorization",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Name Match",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Verified Payout Account Match Confirmed*"))
                end
              },
              %{
                label: "Bank Reference",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Bank Verification Reference*"))
                end
              },
              %{
                label: "Decision",
                render: fn rec ->
                  format_value.(
                    Map.get(record_udfd.(rec), "Disbursement Authorization Decision*")
                  )
                end
              },
              %{
                label: "Authorization",
                render: fn rec ->
                  format_value.(
                    Map.get(record_udfd.(rec), "Disbursement Authorization Reference*")
                  )
                end
              },
              AttachmentHelpers.column("disbursal_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.DisbursalDetailsLive.FormComponent,
                inner_id: "gl_disbursement_authorization-" <> to_string(application_id || :new),
                layout_key: "disbursal_details",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    disbursal_detail: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_disbursement_authorization",
          ["text", "Disbursement Authorization"],
          [
            "multi",
            [
              [
                "text",
                "Authorize only after sanction, documents, custody and verified payout checks are clear.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

disbursement_authorization_encoded =
  disbursement_authorization_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Record Funds Transfer
# Owner entity: disbursal_details; layout: disbursal_details; module: DashWeb.DisbursalDetailsLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

transfer_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        Map.get(application, :disbursal_details) || Map.get(application, "disbursal_details") ||
          []

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = [:deductions, :disbursal_date, :effective_loan_date]
      required_udf = ["Funds Transfer Reference*"]

      scoped_udf = [
        Map.new([{"name", "Funds Transfer Reference*"}, {"type", "text"}]),
        Map.new([{"name", "Transfer Recording Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.DisbursalDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] ->
          field in [
            "deductions",
            "disbursal_date",
            "effective_loan_date",
            "disbursal_bank_account",
            "udfd",
            "attachments"
          ]
        end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        sanction =
          Map.get(application, :sanction_details) || Map.get(application, "sanction_details") ||
            %{}

        sanctioned_amount =
          money_to_number.(Map.get(sanction, :loan_amount) || Map.get(sanction, "loan_amount"))

        deductions = money_to_number.(Ecto.Changeset.get_field(cs, :deductions)) || 0.0
        net_amount = if sanctioned_amount, do: sanctioned_amount - deductions, else: nil
        payout = Ecto.Changeset.get_field(cs, :disbursal_bank_account) || %{}

        payout_name =
          Map.get(payout, :beneficiary_account_name) ||
            Map.get(payout, "beneficiary_account_name")

        payout_account =
          Map.get(payout, :beneficiary_account_number) ||
            Map.get(payout, "beneficiary_account_number")

        payout_ifsc = Map.get(payout, :ifsc_code) || Map.get(payout, "ifsc_code")

        cs =
          if Map.get(udfd, "Disbursement Authorization Decision*") == "Authorize",
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Disbursement is not authorized")

        cs =
          if Map.get(udfd, "Funds Transfer Reference*") in [nil, ""],
            do: Ecto.Changeset.add_error(cs, :udfd, "Funds transfer reference is required"),
            else: cs

        cs =
          if truthy?.(Map.get(udfd, "Verified Payout Account Match Confirmed*")),
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Payout account name match is required")

        cs =
          if payout_name not in [nil, ""] and payout_account not in [nil, ""] and
               payout_ifsc not in [nil, ""],
             do: cs,
             else:
               Ecto.Changeset.add_error(
                 cs,
                 :disbursal_bank_account,
                 "Complete borrower payout account is required"
               )

        cs =
          if net_amount && net_amount > 0,
            do: cs,
            else:
              Ecto.Changeset.add_error(
                cs,
                :deductions,
                "Deductions cannot equal or exceed sanctioned amount"
              )

        cs = Ecto.Changeset.put_change(cs, :multiple_disbursals, false)

        Ecto.Changeset.put_change(
          cs,
          :disbursal_amount,
          if(net_amount, do: %Money{amount: round(net_amount * 100), currency: :INR}, else: nil)
        )
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Record Funds Transfer record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Record Funds Transfer",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Net Amount",
                render: fn rec ->
                  format_value.(
                    Map.get(rec, :disbursal_amount) || Map.get(rec, "disbursal_amount")
                  )
                end
              },
              %{
                label: "Deductions",
                render: fn rec ->
                  format_value.(Map.get(rec, :deductions) || Map.get(rec, "deductions"))
                end
              },
              %{
                label: "Date",
                render: fn rec ->
                  format_value.(Map.get(rec, :disbursal_date) || Map.get(rec, "disbursal_date"))
                end
              },
              %{
                label: "Authorization",
                render: fn rec ->
                  format_value.(
                    Map.get(record_udfd.(rec), "Disbursement Authorization Reference*")
                  )
                end
              },
              %{
                label: "Transfer",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Funds Transfer Reference*"))
                end
              },
              AttachmentHelpers.column("disbursal_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.DisbursalDetailsLive.FormComponent,
                inner_id: "gl_transfer-" <> to_string(application_id || :new),
                layout_key: "disbursal_details",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_new: fn _context ->
                %{
                  action: :new,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    udv: action_udv
                  }
                }
              end,
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    disbursal_detail: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_transfer",
          ["text", "Record Funds Transfer"],
          [
            "multi",
            [
              [
                "text",
                "Record the actual borrower-account transfer reference and date after checker authorization.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

transfer_encoded = transfer_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Confirm Release of Pledge
# Owner entity: disbursal_details; layout: disbursal_details; module: DashWeb.DisbursalDetailsLive.FormComponent
# This action is deliberately explicit: routing, formatting, empty-state,
# validation, controls, new/edit assigns and attachments are reviewable here.
# =============================================================================

release_ast =
  quote do
    fn application, user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
      alias DashWeb.Utils.Layout, as: LayoutUtils

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end
      current_user_id = Map.get(user || %{}, :id) || Map.get(user || %{}, "id")

      borrower_records =
        Map.get(application, :sole_proprietorships) ||
          Map.get(application, "sole_proprietorships") || []

      parent_borrower =
        Enum.find(borrower_records, fn borrower ->
          Map.get(borrower, :applicant_type) == "Applicant" or
            Map.get(borrower, "applicant_type") == "Applicant"
        end) || List.first(borrower_records) || %{}

      parent_borrower_id = Map.get(parent_borrower, :id) || Map.get(parent_borrower, "id")
      parent_borrower_name = Map.get(parent_borrower, :name) || Map.get(parent_borrower, "name")

      parent_financial_info =
        Map.get(parent_borrower, :sole_proprietorship_financial_info) ||
          Map.get(parent_borrower, "sole_proprietorship_financial_info") || %{}

      parent_financial_info_id =
        Map.get(parent_financial_info, :id) || Map.get(parent_financial_info, "id")

      records =
        Map.get(application, :disbursal_details) || Map.get(application, "disbursal_details") ||
          []

      records =
        cond do
          is_list(records) -> records
          is_nil(records) -> []
          true -> [records]
        end

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn value ->
        case value do
          nil -> "—"
          "" -> "—"
          true -> "Yes"
          false -> "No"
          %Date{} = date -> Date.to_iso8601(date)
          %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
          %Money{} = money -> Money.to_string(money)
          %{amount: amount} -> to_string(amount)
          %{"amount" => amount} -> to_string(amount)
          value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
          value when is_integer(value) -> Integer.to_string(value)
          value when is_binary(value) -> String.trim(value)
          value when is_list(value) -> Enum.join(value, ", ")
          value -> inspect(value)
        end
      end

      number = fn value ->
        cond do
          is_integer(value) ->
            value * 1.0

          is_float(value) ->
            value

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {number, _rest} -> number
              :error -> nil
            end

          true ->
            nil
        end
      end

      money_to_number = fn value ->
        case value do
          %Money{amount: amount} -> amount / 100.0
          %{amount: amount} when is_number(amount) -> amount / 100.0
          %{"amount" => amount} when is_number(amount) -> amount / 100.0
          amount when is_number(amount) -> amount * 1.0
          _ -> nil
        end
      end

      required_core = []

      required_udf = [
        "Pledge Release Completed*",
        "Pledge Released On*",
        "Pledge Release Reference*"
      ]

      scoped_udf = [
        Map.new([{"name", "Pledge Release Completed*"}, {"type", "boolean"}]),
        Map.new([{"name", "Pledge Released On*"}, {"type", "date"}]),
        Map.new([{"name", "Pledge Release Reference*"}, {"type", "text"}]),
        Map.new([{"name", "Borrower Receipt Acknowledged"}, {"type", "boolean"}]),
        Map.new([{"name", "Pledge Release Remarks"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.DisbursalDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        cs =
          if required_core == [] do
            changeset
          else
            Ecto.Changeset.validate_required(changeset, required_core,
              message: "This field is required"
            )
          end

        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, cs, fn field, acc ->
            case Map.get(udfd, field) do
              nil -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              "" -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              [] -> Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")
              _ -> acc
            end
          end)

        disbursals =
          Map.get(application, :disbursal_details) || Map.get(application, "disbursal_details") ||
            []

        latest =
          Enum.max_by(
            disbursals,
            fn record ->
              Map.get(record, :disbursal_date) || Map.get(record, "disbursal_date") ||
                ~D[0001-01-01]
            end,
            Date,
            fn -> nil end
          )

        disbursal_date =
          if latest,
            do: Map.get(latest, :disbursal_date) || Map.get(latest, "disbursal_date"),
            else: nil

        release_date = Map.get(udfd, "Pledge Released On*")

        cs =
          if truthy?.(Map.get(udfd, "Pledge Release Completed*")),
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Pledge release must be marked completed")

        cs =
          if match?(%Date{}, release_date),
            do: cs,
            else: Ecto.Changeset.add_error(cs, :udfd, "Pledge release date is required")

        cs =
          if match?(%Date{}, disbursal_date) and match?(%Date{}, release_date) and
               Date.compare(release_date, disbursal_date) != :lt,
             do: cs,
             else: Ecto.Changeset.add_error(cs, :udfd, "Release date cannot precede disbursement")

        if Map.get(udfd, "Pledge Release Reference*") in [nil, ""],
          do: Ecto.Changeset.add_error(cs, :udfd, "Pledge release reference is required"),
          else: cs
      end

      empty_state =
        if records == [] do
          [
            "multi",
            [
              ["badge-warning", "No Confirm Release of Pledge record exists yet"],
              [
                "text",
                "Use New only after confirming that the record has not already been captured under this application."
              ],
              [
                "text",
                "If a record should have been created upstream, return the task instead of creating an unrelated duplicate."
              ]
            ]
          ]
        else
          [
            "text",
            Integer.to_string(length(records)) <> " scoped record(s) available",
            [class: "text-xs text-gray-500"]
          ]
        end

      table_form =
        [
          "table_form",
          %{
            title: "Confirm Release of Pledge",
            records: records,
            row_id: fn rec ->
              (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
            end,
            columns: [
              %{
                label: "Application",
                render: fn rec ->
                  format_value.(
                    Map.get(rec, :lender_unique_id) || Map.get(rec, "lender_unique_id")
                  )
                end
              },
              %{
                label: "Released",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Pledge Release Completed*"))
                end
              },
              %{
                label: "Date",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Pledge Released On*"))
                end
              },
              %{
                label: "Reference",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Pledge Release Reference*"))
                end
              },
              %{
                label: "Receipt",
                render: fn rec ->
                  format_value.(Map.get(record_udfd.(rec), "Borrower Receipt Acknowledged"))
                end
              },
              AttachmentHelpers.column("disbursal_details")
            ],
            form: %{
              action_form: [
                target_module: DashWeb.DisbursalDetailsLive.FormComponent,
                inner_id: "gl_release-" <> to_string(application_id || :new),
                layout_key: "disbursal_details",
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              ],
              on_edit: fn rec, _context ->
                %{
                  action: :edit,
                  module_assigns: %{
                    application_id: application_id,
                    udf: scoped_udf,
                    user_layout: scoped_layout,
                    disbursal_details: rec,
                    udv: action_udv
                  }
                }
              end
            }
          }
        ]

      action_surface = table_form

      [
        [
          "gl_release",
          ["text", "Confirm Release of Pledge"],
          [
            "multi",
            [
              [
                "text",
                "After full settlement and physical return, record only the release date, reference and borrower acknowledgement.",
                [class: "text-xs text-gray-500 pb-2"]
              ],
              empty_state,
              action_surface
            ]
          ]
        ]
      ]
    end
  end

release_encoded = release_ast |> Macro.to_string() |> Base.encode64()

# WORKFLOW

# =============================================================================
# ACTION: PDD / OTC Tracking
# Owner entity: disbursal_details; uses the proven DisbursalDetails edit path.
# =============================================================================

pdd_tracking_ast =
  quote do
    fn application, _user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end

      records =
        Map.get(application, :disbursal_details) || Map.get(application, "disbursal_details") ||
          []

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn
        nil -> "—"
        "" -> "—"
        true -> "Yes"
        false -> "No"
        %Date{} = date -> Date.to_iso8601(date)
        value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
        value -> to_string(value)
      end

      number = fn value ->
        cond do
          is_number(value) ->
            value * 1.0

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {n, _} -> n
              :error -> nil
            end

          true ->
            nil
        end
      end

      required_udf = ["PDD Status*", "PDD Due Date*", "PDD Overdue Block Active*"]

      scoped_udf = [
        Map.new([
          {"name", "PDD Status*"},
          {"type", "options"},
          {"prompt", "Select PDD Status"},
          {"options",
           ["Pending", "Received", "Verified", "Overdue", "Waived by Authorized Credit"]}
        ]),
        Map.new([{"name", "PDD Due Date*"}, {"type", "date"}]),
        Map.new([{"name", "PDD Overdue Block Active*"}, {"type", "boolean"}]),
        Map.new([{"name", "PDD Evidence Reference"}, {"type", "text"}]),
        Map.new([{"name", "PDD Review Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.DisbursalDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, changeset, fn field, acc ->
            case Map.get(udfd, field) do
              value when value in [nil, "", []] ->
                Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")

              _ ->
                acc
            end
          end)

        status = Map.get(udfd, "PDD Status*")
        block = Map.get(udfd, "PDD Overdue Block Active*")
        reference = Map.get(udfd, "PDD Evidence Reference")

        cs =
          if status == "Overdue" and not truthy?.(block),
            do:
              Ecto.Changeset.add_error(cs, :udfd, "An overdue PDD must block top-up and renewal"),
            else: cs

        if status in ["Received", "Verified"] and reference in [nil, ""],
          do:
            Ecto.Changeset.add_error(
              cs,
              :udfd,
              "PDD evidence reference is required after receipt"
            ),
          else: cs
      end

      table_form = [
        "table_form",
        %{
          title: "PDD / OTC Tracking",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
          end,
          columns: [
            %{
              label: "PDD Status*",
              render: fn rec -> format_value.(Map.get(record_udfd.(rec), "PDD Status*")) end
            },
            %{
              label: "PDD Due Date*",
              render: fn rec -> format_value.(Map.get(record_udfd.(rec), "PDD Due Date*")) end
            },
            %{
              label: "PDD Overdue Block Active*",
              render: fn rec ->
                format_value.(Map.get(record_udfd.(rec), "PDD Overdue Block Active*"))
              end
            },
            %{
              label: "PDD Evidence Reference",
              render: fn rec ->
                format_value.(Map.get(record_udfd.(rec), "PDD Evidence Reference"))
              end
            },
            AttachmentHelpers.column("disbursal_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DisbursalDetailsLive.FormComponent,
              inner_id: "gl_pdd_tracking-" <> to_string(application_id || :new),
              layout_key: "disbursal_details",
              module_assigns: %{
                application_id: application_id,
                udf: scoped_udf,
                user_layout: scoped_layout,
                udv: action_udv
              }
            ],
            on_edit: fn rec, _context ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application_id,
                  disbursal_details: rec,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              }
            end
          }
        }
      ]

      [["gl_pdd_tracking", ["text", "PDD / OTC Tracking"], ["multi", [table_form]]]]
    end
  end

pdd_tracking_encoded = pdd_tracking_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: LTV Monitoring & Margin Call
# Owner entity: disbursal_details; uses the proven DisbursalDetails edit path.
# =============================================================================

ltv_monitoring_ast =
  quote do
    fn application, _user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end

      records =
        Map.get(application, :disbursal_details) || Map.get(application, "disbursal_details") ||
          []

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn
        nil -> "—"
        "" -> "—"
        true -> "Yes"
        false -> "No"
        %Date{} = date -> Date.to_iso8601(date)
        value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
        value -> to_string(value)
      end

      number = fn value ->
        cond do
          is_number(value) ->
            value * 1.0

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {n, _} -> n
              :error -> nil
            end

          true ->
            nil
        end
      end

      required_udf = [
        "MTM Date*",
        "Current Gold Rate (₹/g)*",
        "Current Collateral Value (₹)*",
        "Current Outstanding (₹)*",
        "Single-day Gold Move (%)*",
        "Margin Call Status*"
      ]

      scoped_udf = [
        Map.new([{"name", "MTM Date*"}, {"type", "date"}]),
        Map.new([{"name", "Current Gold Rate (₹/g)*"}, {"type", "number"}]),
        Map.new([{"name", "Current Collateral Value (₹)*"}, {"type", "number"}]),
        Map.new([{"name", "Current Outstanding (₹)*"}, {"type", "number"}]),
        Map.new([{"name", "Current LTV (%)*"}, {"type", "number"}]),
        Map.new([{"name", "Single-day Gold Move (%)*"}, {"type", "number"}]),
        Map.new([{"name", "Margin Call Required*"}, {"type", "boolean"}]),
        Map.new([{"name", "Margin Call Notice Date"}, {"type", "date"}]),
        Map.new([{"name", "Margin Cure Due Date"}, {"type", "date"}]),
        Map.new([
          {"name", "Margin Call Status*"},
          {"type", "options"},
          {"prompt", "Select Margin Call Status"},
          {"options", ["Not Required", "Notice Due", "Notice Issued", "Cured", "Escalated"]}
        ]),
        Map.new([{"name", "MTM Review Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.DisbursalDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, changeset, fn field, acc ->
            case Map.get(udfd, field) do
              value when value in [nil, "", []] ->
                Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")

              _ ->
                acc
            end
          end)

        value = number.(Map.get(udfd, "Current Collateral Value (₹)*"))
        outstanding = number.(Map.get(udfd, "Current Outstanding (₹)*"))

        ltv =
          if is_number(value) and value > 0 and is_number(outstanding),
            do: outstanding / value * 100.0,
            else: nil

        breach = is_number(ltv) and ltv > 75.0

        updated =
          udfd |> Map.put("Current LTV (%)*", ltv) |> Map.put("Margin Call Required*", breach)

        cs = Ecto.Changeset.put_change(cs, :udfd, updated)
        status = Map.get(updated, "Margin Call Status*")

        cs =
          if breach and status == "Not Required",
            do:
              Ecto.Changeset.add_error(cs, :udfd, "LTV above 75% requires a margin-call workflow"),
            else: cs

        cs =
          if breach and Map.get(updated, "Margin Call Notice Date") in [nil, ""],
            do:
              Ecto.Changeset.add_error(
                cs,
                :udfd,
                "Margin call notice date is required for a breach"
              ),
            else: cs

        if breach and Map.get(updated, "Margin Cure Due Date") in [nil, ""],
          do: Ecto.Changeset.add_error(cs, :udfd, "15-day margin cure due date is required"),
          else: cs
      end

      table_form = [
        "table_form",
        %{
          title: "LTV Monitoring & Margin Call",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
          end,
          columns: [
            %{
              label: "MTM Date*",
              render: fn rec -> format_value.(Map.get(record_udfd.(rec), "MTM Date*")) end
            },
            %{
              label: "Current Gold Rate (₹/g)*",
              render: fn rec ->
                format_value.(Map.get(record_udfd.(rec), "Current Gold Rate (₹/g)*"))
              end
            },
            %{
              label: "Current Collateral Value (₹)*",
              render: fn rec ->
                format_value.(Map.get(record_udfd.(rec), "Current Collateral Value (₹)*"))
              end
            },
            %{
              label: "Current Outstanding (₹)*",
              render: fn rec ->
                format_value.(Map.get(record_udfd.(rec), "Current Outstanding (₹)*"))
              end
            },
            AttachmentHelpers.column("disbursal_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DisbursalDetailsLive.FormComponent,
              inner_id: "gl_ltv_monitoring-" <> to_string(application_id || :new),
              layout_key: "disbursal_details",
              module_assigns: %{
                application_id: application_id,
                udf: scoped_udf,
                user_layout: scoped_layout,
                udv: action_udv
              }
            ],
            on_edit: fn rec, _context ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application_id,
                  disbursal_details: rec,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              }
            end
          }
        }
      ]

      [["gl_ltv_monitoring", ["text", "LTV Monitoring & Margin Call"], ["multi", [table_form]]]]
    end
  end

ltv_monitoring_encoded = ltv_monitoring_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Part Release & Re-Seal
# Owner entity: disbursal_details; uses the proven DisbursalDetails edit path.
# =============================================================================

part_release_ast =
  quote do
    fn application, _user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

      application_id = Map.get(application, :id) || Map.get(application, "id")
      truthy? = fn value -> value in [true, "true", "True", "TRUE", 1, "1"] end
      falsey? = fn value -> value in [false, "false", "False", "FALSE", 0, "0"] end

      records =
        Map.get(application, :disbursal_details) || Map.get(application, "disbursal_details") ||
          []

      record_udfd = fn record ->
        Map.get(record || %{}, :udfd) || Map.get(record || %{}, "udfd") || %{}
      end

      format_value = fn
        nil -> "—"
        "" -> "—"
        true -> "Yes"
        false -> "No"
        %Date{} = date -> Date.to_iso8601(date)
        value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
        value -> to_string(value)
      end

      number = fn value ->
        cond do
          is_number(value) ->
            value * 1.0

          is_binary(value) ->
            case Float.parse(String.replace(value, ",", "")) do
              {n, _} -> n
              :error -> nil
            end

          true ->
            nil
        end
      end

      required_udf = ["Part Release Requested*", "Part Release Decision*"]

      scoped_udf = [
        Map.new([{"name", "Part Release Requested*"}, {"type", "boolean"}]),
        Map.new([{"name", "Part Release Request Date"}, {"type", "date"}]),
        Map.new([{"name", "Items Requested for Release"}, {"type", "textarea"}]),
        Map.new([{"name", "Outstanding Before Part Release (₹)"}, {"type", "number"}]),
        Map.new([{"name", "Remaining Collateral Value (₹)"}, {"type", "number"}]),
        Map.new([{"name", "Post-release LTV (%)"}, {"type", "number"}]),
        Map.new([{"name", "Previous Seal Number"}, {"type", "text"}]),
        Map.new([{"name", "New Seal Number"}, {"type", "text"}]),
        Map.new([{"name", "Fresh Assay Certificate Reference"}, {"type", "text"}]),
        Map.new([{"name", "Borrower Present for Re-seal"}, {"type", "boolean"}]),
        Map.new([
          {"name", "Part Release Decision*"},
          {"type", "options"},
          {"prompt", "Select Part Release Decision"},
          {"options", ["Not Requested", "Pending", "Approved", "Returned", "Rejected"]}
        ]),
        Map.new([{"name", "Part Release Notes"}, {"type", "textarea"}])
      ]

      scoped_layout =
        DashWeb.DisbursalDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

        cs =
          Enum.reduce(required_udf, changeset, fn field, acc ->
            case Map.get(udfd, field) do
              value when value in [nil, "", []] ->
                Ecto.Changeset.add_error(acc, :udfd, "#{field} is required")

              _ ->
                acc
            end
          end)

        requested = truthy?.(Map.get(udfd, "Part Release Requested*"))
        outstanding = number.(Map.get(udfd, "Outstanding Before Part Release (₹)"))
        remaining = number.(Map.get(udfd, "Remaining Collateral Value (₹)"))

        ltv =
          if is_number(remaining) and remaining > 0 and is_number(outstanding),
            do: outstanding / remaining * 100.0,
            else: nil

        updated = Map.put(udfd, "Post-release LTV (%)", ltv)
        cs = Ecto.Changeset.put_change(cs, :udfd, updated)

        conditional = [
          "Part Release Request Date",
          "Items Requested for Release",
          "Outstanding Before Part Release (₹)",
          "Remaining Collateral Value (₹)",
          "Previous Seal Number",
          "New Seal Number",
          "Fresh Assay Certificate Reference",
          "Borrower Present for Re-seal"
        ]

        cs =
          if requested,
            do:
              Enum.reduce(conditional, cs, fn field, acc ->
                if Map.get(updated, field) in [nil, "", []],
                  do:
                    Ecto.Changeset.add_error(acc, :udfd, "#{field} is required for part release"),
                  else: acc
              end),
            else: cs

        cs =
          if requested and not truthy?.(Map.get(updated, "Borrower Present for Re-seal")),
            do:
              Ecto.Changeset.add_error(cs, :udfd, "Borrower presence is required for re-sealing"),
            else: cs

        if requested and (not is_number(ltv) or ltv > 75.0),
          do:
            Ecto.Changeset.add_error(
              cs,
              :udfd,
              "Remaining collateral must keep LTV at or below 75%"
            ),
          else: cs
      end

      table_form = [
        "table_form",
        %{
          title: "Part Release & Re-Seal",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
          end,
          columns: [
            %{
              label: "Part Release Requested*",
              render: fn rec ->
                format_value.(Map.get(record_udfd.(rec), "Part Release Requested*"))
              end
            },
            %{
              label: "Part Release Request Date",
              render: fn rec ->
                format_value.(Map.get(record_udfd.(rec), "Part Release Request Date"))
              end
            },
            %{
              label: "Items Requested for Release",
              render: fn rec ->
                format_value.(Map.get(record_udfd.(rec), "Items Requested for Release"))
              end
            },
            %{
              label: "Outstanding Before Part Release (₹)",
              render: fn rec ->
                format_value.(Map.get(record_udfd.(rec), "Outstanding Before Part Release (₹)"))
              end
            },
            AttachmentHelpers.column("disbursal_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DisbursalDetailsLive.FormComponent,
              inner_id: "gl_part_release-" <> to_string(application_id || :new),
              layout_key: "disbursal_details",
              module_assigns: %{
                application_id: application_id,
                udf: scoped_udf,
                user_layout: scoped_layout,
                udv: action_udv
              }
            ],
            on_edit: fn rec, _context ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application_id,
                  disbursal_details: rec,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              }
            end
          }
        }
      ]

      [["gl_part_release", ["text", "Part Release & Re-Seal"], ["multi", [table_form]]]]
    end
  end

part_release_encoded = part_release_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Raise / Track Deviation
# Saving a Gold Loan deviation triggers the DEVIATIONS_CREATED or
# DEVIATIONS_UPDATED automation. L1/L2/L3 are retained for demo visibility;
# the event routes every selected level by action scope to originator or lender.
# =============================================================================

deviation_entry_ast_for = fn scope, action_id, title, intro ->
  quote do
    fn application, _user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

      application_id = Map.get(application, :id) || Map.get(application, "id")

      get2 = fn
        map, atom_key, string_key when is_map(map) ->
          Map.get(map, atom_key) || Map.get(map, string_key)

        _value, _atom_key, _string_key ->
          nil
      end

      as_list = fn
        value when is_list(value) -> value
        value when is_map(value) -> [value]
        _ -> []
      end

      format_value = fn
        nil -> "—"
        value when is_binary(value) -> value
        value when is_boolean(value) -> if(value, do: "Yes", else: "No")
        value when is_list(value) -> Enum.map_join(value, ", ", &to_string/1)
        value -> to_string(value)
      end

      status_text = fn row ->
        case Enum.at(row, 2) do
          [_, label] -> format_value.(label)
          value -> format_value.(value)
        end
      end

      action_label = fn
        ["form", label | _] -> format_value.(label)
        ["button_link", label | _] -> format_value.(label)
        ["text", label | _] -> format_value.(label)
        value -> format_value.(value)
      end

      records =
        case Map.get(application, :deviations) || Map.get(application, "deviations") do
          list when is_list(list) -> list
          record when is_map(record) -> [record]
          _ -> []
        end

      summary_sections =
        application
        |> get2.(:summary, "summary")
        |> as_list.()
        |> Enum.flat_map(fn record ->
          payload = get2.(record, :summary, "summary") || %{}
          payload |> get2.(:all, "all") |> as_list.()
        end)

      deviation_signal_rows =
        summary_sections
        |> Enum.flat_map(fn section ->
          section_title = format_value.(get2.(section, :title, "title"))

          section
          |> get2.(:data, "data")
          |> as_list.()
          |> Enum.drop(1)
          |> Enum.filter(fn row ->
            status_text.(row) in ["Deviation", "Incomplete", "Fail", "Failed", "Hold"]
          end)
          |> Enum.map(fn row ->
            [
              section_title,
              format_value.(Enum.at(row, 0)),
              format_value.(Enum.at(row, 1)),
              status_text.(row),
              action_label.(Enum.at(row, 3)),
              format_value.(Enum.at(row, 4))
            ]
          end)
        end)
        |> Enum.uniq()

      deviation_signal_rows =
        if deviation_signal_rows == [],
          do: [["—", "No triggered deviations", "—", "Pass", "—", "—"]],
          else: deviation_signal_rows

      deviation_summary = [
        "table",
        [
          "BRE Summary",
          [
            ["Section", "BRE / Action", "Result", "Status", "Next Step", "Policy Reference"]
            | deviation_signal_rows
          ]
        ]
      ]

      current_deviation_rows =
        Enum.map(records, fn record ->
          [
            format_value.(get2.(record, :type, "type")),
            format_value.(get2.(record, :reason, "reason")),
            format_value.(get2.(record, :level, "level")),
            format_value.(get2.(record, :review_status, "review_status")),
            format_value.(get2.(record, :comments, "comments"))
          ]
        end)

      current_deviation_rows =
        if current_deviation_rows == [],
          do: [["No deviations raised", "—", "—", "—", "—"]],
          else: current_deviation_rows

      current_deviations = [
        "table",
        [
          "Current Deviations",
          [["Type", "Related To", "Approval Level", "Status", "Description"] | current_deviation_rows]
        ]
      ]

      level_options = [
        "L1 - Credit Manager",
        "L2 - Senior Credit Manager",
        "L3 - Credit Committee"
      ]

      deviation_udf_defs = [
        %{"name" => "type", "type" => "text"},
        %{"name" => "reason", "type" => "text"},
        %{"name" => "comments", "type" => "text"},
        %{
          "name" => "level",
          "type" => "options",
          "prompt" => "Select approval level",
          "options" => level_options
        }
      ]

      deviation_layout = [
        ["type", "Deviation Type", "text"],
        ["reason", "Deviation Related To", "text"],
        ["comments", "Deviation Description", "text"],
        ["level", "Approval Level", ["options", level_options]],
        ["attachments", "Supporting Documents", "files"]
      ]

      deviation_udv = fn changeset ->
        changeset =
          Enum.reduce([:type, :reason, :comments, :level], changeset, fn field, acc ->
            if Ecto.Changeset.get_field(acc, field) in [nil, "", []],
              do: Ecto.Changeset.add_error(acc, field, "#{field} is required"),
              else: acc
          end)

        udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}
        Ecto.Changeset.put_change(changeset, :udfd, Map.put(udfd, "scope", unquote(scope)))
      end

      field_value = fn record, key ->
        Map.get(record, key) || Map.get(record, Atom.to_string(key)) || "—"
      end

      table_form = [
        "table_form",
        %{
          title: "Gold Loan Deviations",
          records: records,
          row_id: fn record ->
            (Map.get(record, :id) || Map.get(record, "id") || :erlang.phash2(record))
            |> to_string()
          end,
          columns: [
            %{label: "Deviation Type", render: fn record -> field_value.(record, :type) end},
            %{label: "Related To", render: fn record -> field_value.(record, :reason) end},
            %{label: "Description", render: fn record -> field_value.(record, :comments) end},
            %{label: "Approval Level", render: fn record -> field_value.(record, :level) end},
            %{label: "Status", render: fn record -> field_value.(record, :review_status) end},
            AttachmentHelpers.column("deviations")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DeviationsLive.FormComponent,
              inner_id: unquote(action_id) <> "-" <> to_string(application_id || :new),
              layout_key: "deviations",
              layout: deviation_layout,
              module_assigns: %{
                application_id: application_id,
                udf: deviation_udf_defs,
                udv: deviation_udv
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application_id,
                  udf: deviation_udf_defs,
                  udv: deviation_udv
                }
              }
            end,
            on_edit: fn record, _context ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application_id,
                  deviations: record,
                  deviation: record,
                  udf: deviation_udf_defs,
                  udv: deviation_udv
                }
              }
            end
          }
        }
      ]

      [
        [
          unquote(action_id),
          ["text", unquote(title)],
          [
            "multi",
            [
              [
                "text",
                unquote(intro),
                [class: "text-sm text-gray-600 pb-3"]
              ],
              deviation_summary,
              current_deviations,
              table_form
            ]
          ]
        ]
      ]
    end
  end
end

deviation_entry_ast =
  deviation_entry_ast_for.(
    "gold_loan_lender",
    "gl_deviation_entry",
    "Raise / Track Deviation",
    "Review every BRE deviation signal and existing deviation below, then use Add Record to raise a deviation and select L1, L2 or L3."
  )

originator_deviation_entry_ast =
  deviation_entry_ast_for.(
    "gold_loan_originator",
    "gl_originator_deviation_entry",
    "Originator Deviation Approval",
    "Review every BRE deviation signal and existing deviation below, then use Add Record to raise the pre-sanction deviation and select L1, L2 or L3."
  )

deviation_entry_encoded = deviation_entry_ast |> Macro.to_string() |> Base.encode64()
originator_deviation_entry_encoded =
  originator_deviation_entry_ast |> Macro.to_string() |> Base.encode64()

# =============================================================================
# ACTION: Application Summary
# Read-only review of the information captured through sanction.
# =============================================================================

application_summary_ast =
  quote do
    fn application, _user ->
      present? = fn
        nil -> false
        "" -> false
        value when is_binary(value) -> String.trim(value) != ""
        value when is_list(value) -> value != []
        value when is_map(value) -> map_size(value) > 0
        _ -> true
      end

      format = fn
        %Money{} = money -> Money.to_string(money)
        %Date{} = date -> Date.to_iso8601(date)
        %NaiveDateTime{} = timestamp -> NaiveDateTime.to_iso8601(timestamp)
        %{amount: amount} when is_number(amount) -> to_string(amount)
        %{"amount" => amount} when is_number(amount) -> to_string(amount)
        true -> "Yes"
        false -> "No"
        value when is_float(value) -> :erlang.float_to_binary(value, decimals: 2)
        value when is_list(value) -> Enum.map_join(value, ", ", &to_string/1)
        value when is_binary(value) -> String.trim(value)
        value when is_map(value) -> inspect(value)
        value -> to_string(value)
      end

      as_list = fn
        value when is_list(value) -> Enum.filter(value, &is_map/1)
        value when is_map(value) -> [value]
        _ -> []
      end

      get = fn record, key ->
        record = if is_map(record), do: record, else: %{}

        case Map.fetch(record, key) do
          {:ok, value} -> value
          :error -> Map.get(record, Atom.to_string(key))
        end
      end

      record_udf = fn record ->
        record = if is_map(record), do: record, else: %{}
        Map.get(record, :udfd) || Map.get(record, "udfd") || %{}
      end

      field_table = fn title, fields ->
        rows =
          fields
          |> Enum.filter(fn [_label, value] -> present?.(value) end)
          |> Enum.map(fn [label, value] -> [label, format.(value)] end)

        if rows == [], do: nil, else: ["table", [title, [["Field", "Captured value"] | rows]]]
      end

      section_tab = fn id, label, tables ->
        tables = Enum.reject(tables, &is_nil/1)

        if tables == [] do
          nil
        else
          [
            id,
            ["text", label],
            [
              "multi",
              [
                [
                  "text",
                  label,
                  [class: "text-base font-semibold text-gray-800 pb-2 mb-3 border-b border-gray-200"]
                ]
                | tables
              ]
            ]
          ]
        end
      end

      borrowers =
        get.(application, :sole_proprietorships)
        |> as_list.()

      borrower_tables =
        borrowers
        |> Enum.with_index(1)
        |> Enum.map(fn {borrower, index} ->
          borrower_udf = record_udf.(borrower)
          name = get.(borrower, :name)
          role = Map.get(borrower_udf, "Borrower Role*") || get.(borrower, :applicant_type) || "Applicant"
          title = if present?.(name), do: "#{role} #{index} — #{name}", else: "#{role} #{index}"

          field_table.(
            title,
            [
              ["Name", name],
              ["Applicant Type", get.(borrower, :applicant_type)],
              ["Borrower Role", Map.get(borrower_udf, "Borrower Role*")],
              ["Relationship with Applicant", get.(borrower, :relationship_with_applicant)],
              ["Date of Birth", get.(borrower, :dob)],
              ["Gender", get.(borrower, :gender)],
              ["Marital Status", get.(borrower, :marital_status)],
              ["Mobile Number", get.(borrower, :mobile_number)],
              ["Alternate Mobile Number", get.(borrower, :alternate_mobile_number)],
              ["Email", get.(borrower, :email)],
              ["Nationality", get.(borrower, :nationality)],
              ["Resident Indian Declaration", Map.get(borrower_udf, "Resident Indian Declaration*")],
              ["Gold Owner", Map.get(borrower_udf, "Gold Owner*")],
              ["Gold Owner Consent Route", Map.get(borrower_udf, "Gold Owner Consent Route")]
            ]
          )
        end)

      kyc_tables =
        Enum.flat_map(borrowers, fn borrower ->
          borrower_name = get.(borrower, :name) || "Applicant"

          get.(borrower, :sole_proprietorship_kyc_info)
          |> as_list.()
          |> Enum.with_index(1)
          |> Enum.map(fn {record, index} ->
            udfd = record_udf.(record)

            field_table.("KYC — #{borrower_name} — Record #{index}", [
              ["Document Type", get.(record, :document_type)],
              ["Document Number", get.(record, :document_uid)],
              ["Verification Status", get.(record, :verification_status)],
              ["Proof Category", Map.get(udfd, "Proof Category*")],
              ["Document Verified", Map.get(udfd, "Document Verified*")],
              ["Document Legible", Map.get(udfd, "Document Legible*")],
              ["Verification Method", Map.get(udfd, "Verification Method*")],
              ["Verification Reference", Map.get(udfd, "Verification Reference*")],
              ["Verification Notes", Map.get(udfd, "Verification Notes")]
            ])
          end)
        end)

      loan = get.(application, :loan_requirement) || %{}

      loan_udfd = record_udf.(loan)

      loan_table =
        field_table.("Loan Requirement and Eligibility", [
          ["Requested Loan Amount", get.(loan, :applied_loan_amount)],
          ["Requested Tenure (Months)", get.(loan, :applied_loan_tenure)],
          ["Indicative Interest Rate (%)", get.(loan, :applied_loan_interest)],
          ["Affordable EMI", get.(loan, :affordable_emi)],
          ["End Use", get.(loan, :end_use)],
          ["Repayment Option", Map.get(loan_udfd, "Repayment Option*")],
          ["Gold Ownership Basis", Map.get(loan_udfd, "Gold Ownership Basis*")],
          ["Family Owner Name", Map.get(loan_udfd, "Family Owner Name")],
          ["Family Owner Relationship", Map.get(loan_udfd, "Family Owner Relationship")],
          ["Family-owner Consent Collected", Map.get(loan_udfd, "Family-owner Consent Collected")],
          ["Gold Already Pledged Elsewhere", Map.get(loan_udfd, "Gold Already Pledged Elsewhere*")],
          ["Prohibited End-use Declaration Confirmed", Map.get(loan_udfd, "Prohibited End-use Declaration Confirmed*")],
          ["Existing Gold-loan Exposure (₹)", Map.get(loan_udfd, "Existing Gold-loan Exposure (₹)*")],
          ["Proposed Aggregate Gold-loan Exposure (₹)", Map.get(loan_udfd, "Proposed Aggregate Gold-loan Exposure (₹)")],
          ["Income Assessment Applicability", Map.get(loan_udfd, "Income Assessment Applicability")],
          ["Income Assessment Evidence", Map.get(loan_udfd, "Income Assessment Evidence*")],
          ["Income Assessment Reference", Map.get(loan_udfd, "Income Assessment Reference")],
          ["Income Assessment Outcome", Map.get(loan_udfd, "Income Assessment Outcome*")],
          ["Eligibility Decision", Map.get(loan_udfd, "Eligibility Decision*")],
          ["Eligibility Decision Notes", Map.get(loan_udfd, "Eligibility Decision Notes")]
        ])

      bank_tables =
        Enum.flat_map(borrowers, fn borrower ->
          borrower_name = get.(borrower, :name) || "Applicant"

          get.(borrower, :sole_proprietorship_financial_info)
          |> as_list.()
          |> Enum.flat_map(fn financial ->
            get.(financial, :sole_proprietorship_bank_accounts) |> as_list.()
          end)
          |> Enum.with_index(1)
          |> Enum.map(fn {account, index} ->
            udfd = record_udf.(account)

            field_table.("Bank Account — #{borrower_name} — Record #{index}", [
              ["Account Holder Name", get.(account, :account_holder_name)],
              ["Account Number", get.(account, :account_number)],
              ["Account Type", get.(account, :account_type)],
              ["Bank Name", get.(account, :bank_name)],
              ["IFSC Code", get.(account, :ifsc_code)],
              ["Branch Name", get.(account, :branch_name)],
              ["Repayment Account", get.(account, :repayment_account)],
              ["Account-holder Name Match", Map.get(udfd, "Account-holder Name Match*")],
              ["Account Verification Method", Map.get(udfd, "Account Verification Method*")],
              ["Account Verification Reference", Map.get(udfd, "Account Verification Reference*")],
              ["Account Verified On", Map.get(udfd, "Account Verified On*")]
            ])
          end)
        end)

      bureau_tables =
        Enum.flat_map(borrowers, fn borrower ->
          borrower_name = get.(borrower, :name) || "Applicant"

          get.(borrower, :sole_proprietorship_credit_info)
          |> as_list.()
          |> Enum.with_index(1)
          |> Enum.map(fn {record, index} ->
            udfd = record_udf.(record)

            field_table.("Bureau Report — #{borrower_name} — Record #{index}", [
              ["Credit Bureau", get.(record, :credit_bureau)],
              ["Credit Score", get.(record, :credit_score)],
              ["Score Date", get.(record, :scored_score_date)],
              ["Consent to Share Credit Information", Map.get(udfd, "Consent to Share Credit Information*")],
              ["Bureau Report Reference", Map.get(udfd, "Bureau Report Reference*")],
              ["Bureau Review Status", Map.get(udfd, "Bureau Review Status*")]
            ])
          end)
        end)

      gold_items = get.(application, :property_info) |> as_list.()

      gold_tables =
        gold_items
        |> Enum.with_index(1)
        |> Enum.map(fn {item, index} ->
          udfd = record_udf.(item)
          reference = Map.get(udfd, "Gold Item Reference*")
          title = if present?.(reference), do: "Gold Item #{index} — #{reference}", else: "Gold Item #{index}"

          field_table.(title, [
            ["Gold Item Reference", reference],
            ["Gold Form", Map.get(udfd, "Gold Form*")],
            ["Item Description", Map.get(udfd, "Item Description*")],
            ["Hallmark Status", Map.get(udfd, "Hallmark Status")],
            ["Quantity", Map.get(udfd, "Quantity*")],
            ["Gross Weight (g)", Map.get(udfd, "Gross Weight (g)*")],
            ["Non-gold Deductions (g)", Map.get(udfd, "Non-gold Deductions (g)")],
            ["Net Gold Weight (g)", Map.get(udfd, "Net Gold Weight (g)")],
            ["First Appraiser ID", Map.get(udfd, "First Appraiser ID*")],
            ["First Appraiser Purity (Carat)", Map.get(udfd, "First Appraiser Purity (Carat)*")],
            ["Second Appraiser ID", Map.get(udfd, "Second Appraiser ID*")],
            ["Second Appraiser Purity (Carat)", Map.get(udfd, "Second Appraiser Purity (Carat)*")],
            ["Dual Appraisal Outcome", Map.get(udfd, "Dual Appraisal Outcome*")],
            ["Final Purity (Carat)", Map.get(udfd, "Final Purity (Carat)*")],
            ["Standard 22K Weight (g)", Map.get(udfd, "Standard 22K Weight (g)")],
            ["Damage / Defect Notes", Map.get(udfd, "Damage / Defect Notes*")],
            ["Borrower Present During Assay", Map.get(udfd, "Borrower Present During Assay*")],
            ["Item Photograph Confirmed", Map.get(udfd, "Item Photograph Confirmed*")]
          ])
        end)

      valuation_table =
        field_table.("Gold Valuation and LTV", [
          ["Aggregate Ornament Weight (g)", Map.get(loan_udfd, "Aggregate Ornament Weight (g)")],
          ["Aggregate Coin Weight (g)", Map.get(loan_udfd, "Aggregate Coin Weight (g)")],
          ["Aggregate Standard 22K Weight (g)", Map.get(loan_udfd, "Aggregate Standard 22K Weight (g)")],
          ["Gold Rate Source", Map.get(loan_udfd, "Gold Rate Source*")],
          ["Gold Rate Date", Map.get(loan_udfd, "Gold Rate Date*")],
          ["Previous-day Closing Gold Rate (₹/g)", Map.get(loan_udfd, "Previous-day Closing Gold Rate (₹/g)*")],
          ["30-day Average Gold Rate (₹/g)", Map.get(loan_udfd, "30-day Average Gold Rate (₹/g)*")],
          ["Applicable Lower Gold Rate (₹/g)", Map.get(loan_udfd, "Applicable Lower Gold Rate (₹/g)")],
          ["Assessed Collateral Value (₹)", Map.get(loan_udfd, "Assessed Collateral Value (₹)")],
          ["Regulatory LTV Cap (%)", Map.get(loan_udfd, "Regulatory LTV Cap (%)")],
          ["Lender LTV Cap (%)", Map.get(loan_udfd, "Lender LTV Cap (%)")],
          ["Applied LTV Cap (%)", Map.get(loan_udfd, "Applied LTV Cap (%)")],
          ["Maximum Eligible Loan (₹)", Map.get(loan_udfd, "Maximum Eligible Loan (₹)")],
          ["Requested Amount Within Eligibility", Map.get(loan_udfd, "Requested Amount Within Eligibility")],
          ["Valuation Review Decision", Map.get(loan_udfd, "Valuation Review Decision*")],
          ["Valuation Review Notes", Map.get(loan_udfd, "Valuation Review Notes")]
        ])

      sanction = get.(application, :sanction_details) |> as_list.() |> List.first() || %{}

      sanction_udfd = record_udf.(sanction)

      sanction_table =
        field_table.("Sanction Terms and Approval", [
          ["Sanction Amount", get.(sanction, :loan_amount)],
          ["Secured", get.(sanction, :secured)],
          ["Tenure Type", get.(sanction, :tenure_type)],
          ["Sanction Tenure", get.(sanction, :tenure)],
          ["Rate of Interest (%)", get.(sanction, :rate_of_interest)],
          ["Annualized Percentage Rate (%)", get.(sanction, :annualized_percentage_rate)],
          ["Sanction Repayment Option", Map.get(sanction_udfd, "Sanction Repayment Option*")],
          ["Approved Eligible Amount (₹)", Map.get(sanction_udfd, "Approved Eligible Amount (₹)")],
          ["Pricing Rationale", Map.get(sanction_udfd, "Pricing Rationale*")],
          ["Rate Fixed for Loan Life", Map.get(sanction_udfd, "Rate Fixed for Loan Life*")],
          ["Sanction Reference", Map.get(sanction_udfd, "Sanction Reference*")],
          ["Sanction Date", Map.get(sanction_udfd, "Sanction Date*")],
          ["Maturity Date", Map.get(sanction_udfd, "Maturity Date*")],
          ["Sanction Approval Decision", Map.get(sanction_udfd, "Sanction Approval Decision*")],
          ["Sanction Approval Notes", Map.get(sanction_udfd, "Sanction Approval Notes")],
          ["KFS Generated", Map.get(sanction_udfd, "KFS Generated*")],
          ["KFS Reference", Map.get(sanction_udfd, "KFS Reference*")],
          ["KFS Delivered Before Signature", Map.get(sanction_udfd, "KFS Delivered Before Signature*")],
          ["KFS Acknowledged", Map.get(sanction_udfd, "KFS Acknowledged*")]
        ])

      tabs =
        [
          section_tab.("borrower-kyc", "Borrowers and KYC", borrower_tables ++ kyc_tables),
          section_tab.("loan-due-diligence", "Loan, Bank and Bureau", [loan_table] ++ bank_tables ++ bureau_tables),
          section_tab.("gold-valuation", "Gold Appraisal and Valuation", gold_tables ++ [valuation_table]),
          section_tab.("sanction", "Sanction", [sanction_table])
        ]
        |> Enum.reject(&is_nil/1)

      content =
        if tabs == [] do
          ["text", "No captured application information is available for review."]
        else
          ["tabs", tabs]
        end

      [
        [
          "gl_application_summary",
          ["text", "Application Summary"],
          content
        ]
      ]
    end
  end

application_summary_encoded = application_summary_ast |> Macro.to_string() |> Base.encode64()

# The two recovery actions share the same proven disbursal-details form shape.
servicing_action_ast = fn action_id, title, status_field, status_options, date_field, reference_field ->
  quote do
    fn application, _user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

      application_id = Map.get(application, :id) || Map.get(application, "id")
      action_id = unquote(action_id)
      title = unquote(title)
      status_field = unquote(status_field)
      date_field = unquote(date_field)
      reference_field = unquote(reference_field)

      record =
        Map.get(application, :disbursal_details) ||
          Map.get(application, "disbursal_details")

      records =
        case record do
          nil -> []
          list when is_list(list) -> list
          rec -> [rec]
        end

      scoped_udf = [
        %{"name" => status_field, "type" => "options", "prompt" => "Select status", "options" => unquote(status_options)},
        %{"name" => date_field, "type" => "date"},
        %{"name" => reference_field, "type" => "text"},
        %{"name" => title <> " Notes", "type" => "textarea"}
      ]

      scoped_layout =
        DashWeb.DisbursalDetailsLive.Utils.default_layout()
        |> Enum.filter(fn [field | _] -> field in ["udfd", "attachments"] end)

      action_udv = fn changeset ->
        udfd = Ecto.Changeset.get_field(changeset, :udfd) || %{}

        Enum.reduce([status_field, date_field], changeset, fn field, acc ->
          if Map.get(udfd, field) in [nil, "", []],
            do: Ecto.Changeset.add_error(acc, :udfd, "#{field} is required"),
            else: acc
        end)
      end

      format = fn value -> if value in [nil, ""], do: "—", else: to_string(value) end

      table_form = [
        "table_form",
        %{
          title: title,
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || :erlang.phash2(rec)) |> to_string()
          end,
          columns: [
            %{
              label: "Status",
              render: fn rec ->
                data = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                format.(Map.get(data, status_field))
              end
            },
            %{
              label: "Date",
              render: fn rec ->
                data = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                format.(Map.get(data, date_field))
              end
            },
            %{
              label: "Reference",
              render: fn rec ->
                data = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                format.(Map.get(data, reference_field))
              end
            },
            AttachmentHelpers.column("disbursal_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DisbursalDetailsLive.FormComponent,
              inner_id: action_id <> "-" <> to_string(application_id || :new),
              layout_key: "disbursal_details",
              module_assigns: %{
                application_id: application_id,
                udf: scoped_udf,
                user_layout: scoped_layout,
                udv: action_udv
              }
            ],
            on_new: fn _context ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application_id,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              }
            end,
            on_edit: fn rec, _context ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application_id,
                  disbursal_details: rec,
                  udf: scoped_udf,
                  user_layout: scoped_layout,
                  udv: action_udv
                }
              }
            end
          }
        }
      ]

      [[action_id, ["text", title], ["multi", [["text", "Record and maintain the current #{title} position."], table_form]]]]
    end
  end
end

delinquency_encoded =
  servicing_action_ast.(
    "gl_delinquency",
    "Delinquency",
    "Delinquency Status*",
    ["Current", "SMA-0", "SMA-1", "SMA-2", "NPA", "Cured"],
    "Delinquency Review Date*",
    "Delinquency Notice Reference"
  )
  |> Macro.to_string()
  |> Base.encode64()

auction_encoded =
  servicing_action_ast.(
    "gl_auction",
    "Auction",
    "Auction Status*",
    ["Not Initiated", "Notice Issued", "Published", "Scheduled", "Completed", "Cancelled"],
    "Auction Event Date*",
    "Auction Notice / Sale Reference"
  )
  |> Macro.to_string()
  |> Base.encode64()


# Five-stage demo workflow confirmed by the product owner. Application
# Creation counts as stage one; eligibility remains a distinct
# post-sanction stage by placing sanction at the end of stage three.
stages = [
  ["Application Creation", []],
  [
    "Application & Due Diligence",
    [
      [
        0,
        "capture_borrower_and_loan**",
        "Borrower Details & Loan Requirement",
        "Capture applicant/co-applicant details, the requested facility, ownership and end-use declarations.",
        "data_capture",
        ["maker:role:originator"],
        [
          ["Borrower Details", borrower_profile_encoded],
          ["Loan Requirement", loan_request_encoded],
          ["Ownership & End-use", ownership_encoded]
        ],
        [],
        "1d"
      ],
      [
        1,
        "complete_kyc**",
        "KYC Verification",
        "Complete applicant and co-applicant KYC in one borrower-tabbed action.",
        "documentation",
        ["maker:role:originator"],
        [["KYC Verification", kyc_encoded]],
        [],
        "1d"
      ],
      [
        2,
        "verify_bank_and_bureau**",
        "Bank Details & Bureau Pull",
        "Verify bank details and capture applicant/co-applicant bureau pulls and reports.",
        "verification",
        ["maker:role:originator"],
        [
          ["Verified Disbursement Bank Account", bank_encoded],
          ["Bureau Pull & Report", bureau_encoded]
        ],
        [],
        "1d"
      ]
    ]
  ],
  [
    "Gold Appraisal, Valuation & Sanction",
    [
      [
        0,
        "assign_valuator_and_report**",
        "Valuator Assignment & Reporting",
        "Assign the valuators and capture their item-level appraisal, method, reconciliation and report evidence.",
        "assessment",
        ["maker:role:originator"],
        [["Valuator Assignment & Appraisal Report", gold_items_encoded]],
        [],
        "1d"
      ],
      [
        1,
        "export_assay_certificate**",
        "Certificate of Assay",
        "Export the completed itemised Certificate of Assay.",
        "documentation",
        ["maker:role:originator"],
        [["Export Certificate of Assay", assay_export_encoded]],
        [],
        "1d"
      ],
      [
        2,
        "complete_valuation_and_ltv**",
        "Valuation & LTV",
        "Complete collateral valuation and independently review the applicable LTV.",
        "validation",
        ["maker:role:originator"],
        [["Valuation", valuation_encoded], ["LTV Review", valuation_review_encoded]],
        [],
        "1d"
      ],
      [
        3,
        "sanction_application**",
        "Sanction",
        "Complete income assessment where applicable, sanction terms, approval and permitted charges.",
        "approval",
        ["maker:role:originator"],
        [
          ["Conditional Income Assessment", income_encoded],
          ["Sanction Terms", sanction_encoded],
          ["Sanction Approval", sanction_review_encoded],
          ["Permitted Charges", charges_encoded]
        ],
        [],
        "1d"
      ],
      [
        4,
        "originator_deviation_approval**",
        "Raise / Track Deviation",
        "Review BRE deviation signals and refer the required deviation at L1, L2 or L3 for lender approval.",
        "approval",
        ["maker:role:originator"],
        [["Raise / Track Deviation", originator_deviation_entry_encoded]],
        [],
        "1d"
      ]
    ]
  ],
  [
    "Eligibility & Disbursement",
    [
      [
        0,
        "review_sanctioned_application**",
        "Eligibility Review",
        "Review the consolidated sanctioned case and record the eligibility decision.",
        "assessment",
        ["maker:role:lender", "checker:role:lender"],
        [
          ["Consolidated Application Summary", application_summary_encoded],
          ["Eligibility Decision", eligibility_encoded],
          ["Raise / Track Deviation", deviation_entry_encoded]
        ],
        [],
        "1d"
      ],
      [
        1,
        "execute_documents_and_custody**",
        "Documentation & Custody",
        "Execute documents, seal the packet, lodge it in dual custody and clear the controls.",
        "documentation",
        ["maker:role:lender", "checker:role:lender"],
        [
          ["Execute Documents", documents_encoded],
          ["Document Review", document_review_encoded],
          ["Packet Sealing", packet_encoded],
          ["Vault & Dual Custody", custody_encoded],
          ["Custody Clearance", custody_review_encoded]
        ],
        [],
        "1d"
      ],
      [
        2,
        "authorize_and_record_disbursement**",
        "Disbursement",
        "Authorize the verified payout and record the completed funds transfer.",
        "processing",
        ["maker:role:lender", "checker:role:lender"],
        [
          ["Disbursement Authorization", disbursement_authorization_encoded],
          ["Record Funds Transfer", transfer_encoded]
        ],
        [],
        "1d"
      ]
    ]
  ],
  [
    "Post-Disbursal Monitoring",
    [
      [
        0,
        "monitor_and_recover**",
        "Monitoring & Recovery",
        "Monitor the live loan and maintain delinquency and auction events where applicable.",
        "assessment",
        ["maker:role:lender", "checker:role:lender"],
        [
          ["Delinquency", delinquency_encoded],
          ["Auction", auction_encoded],
          ["Monitoring", ltv_monitoring_encoded]
        ],
        [],
        "1d"
      ],
      [
        1,
        "close_loan_and_release_gold**",
        "Closure",
        "Record settlement, close the loan and release the pledged gold with acknowledgement.",
        "processing",
        ["maker:role:lender", "checker:role:lender"],
        [["Loan Closure & Gold Release", release_encoded]],
        [],
        "1d"
      ]
    ]
  ]
]

uds = %{}

# USER-DEFINED FIELDS
udf = %{
  "sole_proprietorships" => [
    %{
      "name" => "Borrower Role*",
      "type" => "options",
      "prompt" => "Select Borrower Role",
      "options" => ["Primary Borrower", "Co-Borrower / Family Owner"]
    },
    %{"name" => "Resident Indian Declaration*", "type" => "boolean"},
    %{"name" => "Gold Owner*", "type" => "boolean"},
    %{
      "name" => "Gold Owner Consent Route",
      "type" => "options",
      "prompt" => "Select Gold Owner Consent Route",
      "options" => ["Not Applicable", "Joined as Applicant", "Written Consent with KYC"]
    }
  ],
  "sole_proprietorship_kyc_info" => [
    %{
      "name" => "Proof Category*",
      "type" => "options",
      "prompt" => "Select Proof Category",
      "options" => ["Identity", "Address", "PAN / Form 60", "Photograph"]
    },
    %{"name" => "Document Verified*", "type" => "boolean"},
    %{"name" => "Document Legible*", "type" => "boolean"},
    %{
      "name" => "Verification Method*",
      "type" => "options",
      "prompt" => "Select Verification Method",
      "options" => ["Original Seen", "Digital Verification", "Certified Copy"]
    },
    %{"name" => "Verification Reference*", "type" => "text"},
    %{"name" => "Verification Notes", "type" => "textarea"}
  ],
  "sole_proprietorship_credit_info" => [
    %{"name" => "Consent to Share Credit Information*", "type" => "boolean"},
    %{"name" => "Bureau Report Reference*", "type" => "text"},
    %{
      "name" => "Bureau Review Status*",
      "type" => "options",
      "prompt" => "Select Bureau Review Status",
      "options" => ["Pending", "Clear", "Refer", "Reject"]
    }
  ],
  "sole_proprietorship_bank_accounts" => [
    %{"name" => "Account-holder Name Match*", "type" => "boolean"},
    %{
      "name" => "Account Verification Method*",
      "type" => "options",
      "prompt" => "Select Account Verification Method",
      "options" => ["Cancelled Cheque", "Passbook", "Bank Statement", "Penny Drop"]
    },
    %{"name" => "Account Verification Reference*", "type" => "text"},
    %{"name" => "Account Verified On*", "type" => "date"}
  ],
  "loan_requirement" => [
    %{
      "name" => "Gold Ownership Basis*",
      "type" => "options",
      "prompt" => "Select Gold Ownership Basis",
      "options" => [
        "Self-owned",
        "Family owner joined as applicant",
        "Family owner written consent"
      ]
    },
    %{"name" => "Family Owner Name", "type" => "text"},
    %{
      "name" => "Family Owner Relationship",
      "type" => "options",
      "prompt" => "Select Family Owner Relationship",
      "options" => [
        "Spouse",
        "Father",
        "Mother",
        "Son",
        "Daughter",
        "Brother",
        "Sister",
        "Other Family Member"
      ]
    },
    %{"name" => "Family-owner Consent Collected", "type" => "boolean"},
    %{"name" => "Gold Already Pledged Elsewhere*", "type" => "boolean"},
    %{"name" => "Prohibited End-use Declaration Confirmed*", "type" => "boolean"},
    %{"name" => "Preferred Communication Language", "type" => "text"},
    %{
      "name" => "Eligibility Decision*",
      "type" => "options",
      "prompt" => "Select Eligibility Decision",
      "options" => ["Pending", "Eligible", "Return", "Reject", "Refer"]
    },
    %{"name" => "Eligibility Decision Notes", "type" => "textarea"},
    %{
      "name" => "Repayment Option*",
      "type" => "options",
      "prompt" => "Select Repayment Option",
      "options" => ["Bullet", "Interest Only", "EMI", "Overdraft"]
    },
    %{
      "name" => "Income Assessment Applicability",
      "type" => "options",
      "prompt" => "Select Income Assessment Applicability",
      "options" => ["Not Required — amount ≤ ₹2.50 lakh", "Required — amount > ₹2.50 lakh"]
    },
    %{
      "name" => "Income Assessment Evidence*",
      "type" => "options",
      "prompt" => "Select Income Assessment Evidence",
      "options" => [
        "Not Required — amount ≤ ₹2.50 lakh",
        "ITR",
        "Bank Statements",
        "Credit Officer Business Discussion"
      ]
    },
    %{"name" => "Income Assessment Reference", "type" => "text"},
    %{
      "name" => "Income Assessment Outcome*",
      "type" => "options",
      "prompt" => "Select Income Assessment Outcome",
      "options" => ["Not Required", "Satisfactory", "Refer", "Unsatisfactory"]
    },
    %{"name" => "Income Assessment Notes", "type" => "textarea"},
    %{"name" => "Existing Gold-loan Exposure (₹)*", "type" => "number"},
    %{"name" => "Proposed Aggregate Gold-loan Exposure (₹)", "type" => "number"},
    %{"name" => "Aggregate Ornament Weight (g)", "type" => "number"},
    %{"name" => "Aggregate Coin Weight (g)", "type" => "number"},
    %{"name" => "Aggregate Standard 22K Weight (g)", "type" => "number"},
    %{
      "name" => "Gold Rate Source*",
      "type" => "options",
      "prompt" => "Select Gold Rate Source",
      "options" => ["IBJA"]
    },
    %{"name" => "Gold Rate Date*", "type" => "date"},
    %{"name" => "Previous-day Closing Gold Rate (₹/g)*", "type" => "number"},
    %{"name" => "30-day Average Gold Rate (₹/g)*", "type" => "number"},
    %{"name" => "Applicable Lower Gold Rate (₹/g)", "type" => "number"},
    %{"name" => "Assessed Collateral Value (₹)", "type" => "number"},
    %{"name" => "Regulatory LTV Cap (%)", "type" => "number"},
    %{"name" => "Lender LTV Cap (%)", "type" => "number"},
    %{"name" => "Applied LTV Cap (%)", "type" => "number"},
    %{"name" => "Maximum Eligible Loan (₹)", "type" => "number"},
    %{"name" => "Requested Amount Within Eligibility", "type" => "boolean"},
    %{
      "name" => "Valuation Review Decision*",
      "type" => "options",
      "prompt" => "Select Valuation Review Decision",
      "options" => ["Pending", "Clear", "Return", "Refer"]
    },
    %{"name" => "Valuation Review Notes", "type" => "textarea"}
  ],
  "property_info" => [
    %{"name" => "Gold Item Reference*", "type" => "text"},
    %{
      "name" => "Gold Form*",
      "type" => "options",
      "prompt" => "Select Gold Form",
      "options" => ["Jewellery / Ornament", "Gold Coin"]
    },
    %{"name" => "Item Description*", "type" => "text"},
    %{
      "name" => "Hallmark Status",
      "type" => "options",
      "prompt" => "Select Hallmark Status",
      "options" => ["Hallmarked", "Not Hallmarked"]
    },
    %{"name" => "Quantity*", "type" => "number"},
    %{"name" => "Gross Weight (g)*", "type" => "number"},
    %{"name" => "Stone / Gem Weight (g)", "type" => "number"},
    %{"name" => "Lac / Wax Weight (g)", "type" => "number"},
    %{"name" => "Thread / Clasps Weight (g)", "type" => "number"},
    %{"name" => "Enamel / Other Weight (g)", "type" => "number"},
    %{"name" => "Non-gold Deductions (g)", "type" => "number"},
    %{"name" => "Net Gold Weight (g)", "type" => "number"},
    %{"name" => "First Appraiser ID*", "type" => "text"},
    %{"name" => "First Appraiser Purity (Carat)*", "type" => "number"},
    %{"name" => "First Appraiser Net Weight (g)*", "type" => "number"},
    %{
      "name" => "First Appraiser Method*",
      "type" => "options",
      "prompt" => "Select First Appraiser Method",
      "options" => ["Touchstone / Acid Test", "Karat Meter", "XRF", "Specific Gravity"]
    },
    %{"name" => "Second Appraiser ID*", "type" => "text"},
    %{"name" => "Second Appraiser Purity (Carat)*", "type" => "number"},
    %{"name" => "Second Appraiser Net Weight (g)*", "type" => "number"},
    %{
      "name" => "Second Appraiser Method*",
      "type" => "options",
      "prompt" => "Select Second Appraiser Method",
      "options" => ["Touchstone / Acid Test", "Karat Meter", "XRF", "Specific Gravity"]
    },
    %{
      "name" => "Dual Appraisal Outcome*",
      "type" => "options",
      "prompt" => "Select Dual Appraisal Outcome",
      "options" => ["Matched", "Reconciled", "Refer"]
    },
    %{"name" => "Reconciliation Notes", "type" => "textarea"},
    %{"name" => "Final Purity (Carat)*", "type" => "number"},
    %{"name" => "Standard 22K Weight (g)", "type" => "number"},
    %{"name" => "Damage / Defect Notes*", "type" => "textarea"},
    %{"name" => "Borrower Deduction Explanation Confirmed*", "type" => "boolean"},
    %{"name" => "Borrower Present During Assay*", "type" => "boolean"},
    %{"name" => "Item Photograph Confirmed*", "type" => "boolean"}
  ],
  "sanction_details" => [
    %{
      "name" => "Sanction Repayment Option*",
      "type" => "options",
      "prompt" => "Select Sanction Repayment Option",
      "options" => ["Bullet", "Interest Only", "EMI", "Overdraft"]
    },
    %{"name" => "Approved Eligible Amount (₹)", "type" => "number"},
    %{"name" => "Policy ROI Minimum (%)", "type" => "number"},
    %{"name" => "Policy ROI Maximum (%)", "type" => "number"},
    %{"name" => "Pricing Rationale*", "type" => "textarea"},
    %{
      "name" => "Interest Calculation Basis",
      "type" => "options",
      "prompt" => "Select Interest Calculation Basis",
      "options" => ["Actual outstanding / actual days / 365"]
    },
    %{"name" => "Rate Fixed for Loan Life*", "type" => "boolean"},
    %{"name" => "Sanction Reference*", "type" => "text"},
    %{"name" => "Sanction Date*", "type" => "date"},
    %{"name" => "Maturity Date*", "type" => "date"},
    %{"name" => "Maturity LTV Obligation (₹)", "type" => "number"},
    %{"name" => "Bullet Principal Cap (₹)", "type" => "number"},
    %{
      "name" => "Sanction Approval Decision*",
      "type" => "options",
      "prompt" => "Select Sanction Approval Decision",
      "options" => ["Pending", "Approve", "Return", "Reject", "Refer"]
    },
    %{"name" => "Sanction Approval Notes", "type" => "textarea"},
    %{"name" => "KFS Generated*", "type" => "boolean"},
    %{"name" => "KFS Reference*", "type" => "text"},
    %{"name" => "KFS Delivered Before Signature*", "type" => "boolean"},
    %{"name" => "KFS Acknowledged*", "type" => "boolean"},
    %{"name" => "Sanction Letter Issued*", "type" => "boolean"},
    %{"name" => "Sanction Letter Reference*", "type" => "text"},
    %{"name" => "Loan Agreement Signed*", "type" => "boolean"},
    %{"name" => "Loan Agreement Reference*", "type" => "text"},
    %{"name" => "Borrower Can Read Documents*", "type" => "boolean"},
    %{"name" => "Terms Explained in Preferred Language*", "type" => "boolean"},
    %{"name" => "Independent Witness Name", "type" => "text"},
    %{"name" => "Independent Witness ID / Reference", "type" => "text"},
    %{"name" => "Witness Not Lender Employee Confirmed", "type" => "boolean"},
    %{
      "name" => "Document Review Decision*",
      "type" => "options",
      "prompt" => "Select Document Review Decision",
      "options" => ["Pending", "Clear", "Return", "Reject"]
    },
    %{"name" => "Document Review Notes", "type" => "textarea"}
  ],
  "loan_application_fee" => [
    %{"name" => "GST Rate Applied (%)", "type" => "number"},
    %{"name" => "GST Amount (₹)", "type" => "number"},
    %{"name" => "Packet Count", "type" => "number"},
    %{"name" => "Stamp Duty Actual (₹)", "type" => "number"},
    %{"name" => "Charge Calculation Reference*", "type" => "text"},
    %{
      "name" => "Charge Review Decision*",
      "type" => "options",
      "prompt" => "Select Charge Review Decision",
      "options" => ["Pending", "Clear", "Return"]
    },
    %{"name" => "Charge Review Notes", "type" => "textarea"}
  ],
  "disbursal_details" => [
    %{
      "name" => "Delinquency Status*",
      "type" => "options",
      "prompt" => "Select Delinquency Status",
      "options" => ["Current", "SMA-0", "SMA-1", "SMA-2", "NPA", "Cured"]
    },
    %{"name" => "Delinquency Review Date*", "type" => "date"},
    %{"name" => "Delinquency Notice Reference", "type" => "text"},
    %{"name" => "Delinquency Notes", "type" => "textarea"},
    %{
      "name" => "Auction Status*",
      "type" => "options",
      "prompt" => "Select Auction Status",
      "options" => ["Not Initiated", "Notice Issued", "Published", "Scheduled", "Completed", "Cancelled"]
    },
    %{"name" => "Auction Event Date*", "type" => "date"},
    %{"name" => "Auction Notice / Sale Reference", "type" => "text"},
    %{"name" => "Auction Notes", "type" => "textarea"},
    %{"name" => "Pledge Release Completed*", "type" => "boolean"},
    %{"name" => "Pledge Released On*", "type" => "date"},
    %{"name" => "Pledge Release Reference*", "type" => "text"},
    %{"name" => "Borrower Receipt Acknowledged", "type" => "boolean"},
    %{"name" => "Pledge Release Remarks", "type" => "textarea"},
    %{
      "name" => "PDD Status*",
      "type" => "options",
      "prompt" => "Select PDD Status",
      "options" => ["Pending", "Received", "Verified", "Overdue", "Waived by Authorized Credit"]
    },
    %{"name" => "PDD Due Date*", "type" => "date"},
    %{"name" => "PDD Overdue Block Active*", "type" => "boolean"},
    %{"name" => "PDD Evidence Reference", "type" => "text"},
    %{"name" => "PDD Review Notes", "type" => "textarea"},
    %{"name" => "MTM Date*", "type" => "date"},
    %{"name" => "Current Gold Rate (₹/g)*", "type" => "number"},
    %{"name" => "Current Collateral Value (₹)*", "type" => "number"},
    %{"name" => "Current Outstanding (₹)*", "type" => "number"},
    %{"name" => "Current LTV (%)*", "type" => "number"},
    %{"name" => "Single-day Gold Move (%)*", "type" => "number"},
    %{"name" => "Margin Call Required*", "type" => "boolean"},
    %{"name" => "Margin Call Notice Date", "type" => "date"},
    %{"name" => "Margin Cure Due Date", "type" => "date"},
    %{
      "name" => "Margin Call Status*",
      "type" => "options",
      "prompt" => "Select Margin Call Status",
      "options" => ["Not Required", "Notice Due", "Notice Issued", "Cured", "Escalated"]
    },
    %{"name" => "MTM Review Notes", "type" => "textarea"},
    %{"name" => "Part Release Requested*", "type" => "boolean"},
    %{"name" => "Part Release Request Date", "type" => "date"},
    %{"name" => "Items Requested for Release", "type" => "textarea"},
    %{"name" => "Outstanding Before Part Release (₹)", "type" => "number"},
    %{"name" => "Remaining Collateral Value (₹)", "type" => "number"},
    %{"name" => "Post-release LTV (%)", "type" => "number"},
    %{"name" => "Previous Seal Number", "type" => "text"},
    %{"name" => "New Seal Number", "type" => "text"},
    %{"name" => "Fresh Assay Certificate Reference", "type" => "text"},
    %{"name" => "Borrower Present for Re-seal", "type" => "boolean"},
    %{
      "name" => "Part Release Decision*",
      "type" => "options",
      "prompt" => "Select Part Release Decision",
      "options" => ["Not Requested", "Pending", "Approved", "Returned", "Rejected"]
    },
    %{"name" => "Part Release Notes", "type" => "textarea"},
    %{"name" => "Packet Sealed in Borrower Presence*", "type" => "boolean"},
    %{"name" => "First Packet Sealing Officer ID*", "type" => "text"},
    %{"name" => "Second Packet Sealing Officer ID*", "type" => "text"},
    %{"name" => "Tamper-evident Seal Number*", "type" => "text"},
    %{"name" => "Sealed Packet Weight (g)*", "type" => "number"},
    %{"name" => "First Custodian ID*", "type" => "text"},
    %{"name" => "Second Custodian ID*", "type" => "text"},
    %{"name" => "Packet Stored in Branch Vault*", "type" => "boolean"},
    %{"name" => "Vault Location / ID*", "type" => "text"},
    %{"name" => "Vault Entry Reference*", "type" => "text"},
    %{"name" => "Vault Entry Date*", "type" => "date"},
    %{"name" => "Joint Lock Confirmed*", "type" => "boolean"},
    %{"name" => "Lender Staff Custody Confirmed*", "type" => "boolean"},
    %{"name" => "Collateral Insurance Active*", "type" => "boolean"},
    %{"name" => "Insurance Policy Reference*", "type" => "text"},
    %{"name" => "No Re-pledge Confirmation*", "type" => "boolean"},
    %{
      "name" => "Custody Review Decision*",
      "type" => "options",
      "prompt" => "Select Custody Review Decision",
      "options" => ["Pending", "Clear", "Return", "Reject"]
    },
    %{"name" => "Custody Review Notes", "type" => "textarea"},
    %{"name" => "Verified Payout Account Match Confirmed*", "type" => "boolean"},
    %{"name" => "Bank Verification Reference*", "type" => "text"},
    %{
      "name" => "Disbursement Authorization Decision*",
      "type" => "options",
      "prompt" => "Select Disbursement Authorization Decision",
      "options" => ["Pending", "Authorize", "Return", "Reject"]
    },
    %{"name" => "Disbursement Authorization Reference*", "type" => "text"},
    %{"name" => "Disbursement Authorization Notes", "type" => "textarea"},
    %{"name" => "Funds Transfer Reference*", "type" => "text"},
    %{"name" => "Transfer Recording Notes", "type" => "textarea"}
  ]
}

# USER-DEFINED LAYOUTS

application_udl =
  DashWeb.ProductApplicationLive.Utils.default_layout()
  |> Enum.map(fn
    ["primary_borrower" = f, _, t] -> [f, "Applicant Name", t]
    ["primary_borrower_phone_number" = f, _, t] -> [f, "Applicant Mobile", t]
    ["branch_name" = f, _, t] -> [f, "Lending Branch / Vault Branch", t]
    x -> x
  end)
  |> Enum.filter(fn [f | _] ->
    f not in ["gpt_extract", "extraction_status", "copied_from", "assigned_to_id", "udfd"]
  end)
  |> LayoutUtils.attachments_at_bottom()

sole_proprietorship_udl =
  DashWeb.SoleProprietorship.SoleProprietorshipLive.Utils.default_layout()
  |> Enum.map(fn
    ["name" = f, _, t] ->
      [f, "Borrower / Family Gold Owner Name", t]

    ["dob" = f, _, t] ->
      [f, "Date of Birth", t]

    ["nationality" = f, _, _] ->
      [f, "Nationality", ["options", ["Indian"]]]

    ["applicant_type" = f, _, _] ->
      [f, "Applicant Type", ["options", ["Applicant", "Co-Applicant"]]]

    ["mobile_number" = f, _, t] ->
      [f, "Mobile Number", t]

    ["current_address" = f, l, ["assoc", fields]] ->
      [
        f,
        l,
        [
          "assoc",
          Enum.filter(fields, fn [key | _] ->
            key in ["address", "pincode", "city", "district", "state"]
          end)
        ]
      ]

    ["permanent_address" = f, l, ["assoc", fields]] ->
      [
        f,
        l,
        [
          "assoc",
          Enum.filter(fields, fn [key | _] ->
            key in ["address", "pincode", "city", "district", "state"]
          end)
        ]
      ]

    x ->
      x
  end)
  |> Enum.filter(fn [f | _] ->
    f in [
      "name",
      "applicant_type",
      "relationship_with_applicant",
      "dob",
      "gender",
      "marital_status",
      "father_name",
      "mother_name",
      "spouse_name",
      "mobile_number",
      "alternate_mobile_number",
      "email",
      "nationality",
      "current_address",
      "current_address_is_permanent_address",
      "permanent_address",
      "udfd",
      "attachments"
    ]
  end)
  |> LayoutUtils.attachments_at_bottom()

kyc_udl =
  DashWeb.SoleProprietorship.KycInfoLive.Utils.default_layout()
  |> Enum.map(fn
    ["document_type" = f, _, _] ->
      [
        f,
        "KYC Document",
        [
          "options",
          [
            "Aadhar",
            "Passport",
            "Driving License",
            "Voter ID",
            "PAN",
            "Form60",
            "Form 60",
            "Photo",
            "Bank Passbook",
            "Electricity Bill",
            "Ration Card"
          ]
        ]
      ]

    ["document_uid" = f, _, t] ->
      [f, "Document Number", t]

    x ->
      x
  end)
  |> Enum.filter(fn [f | _] ->
    f in [
      "document_type",
      "document_uid",
      "issued_by",
      "verification_status",
      "documents",
      "udfd",
      "attachments"
    ]
  end)
  |> LayoutUtils.attachments_at_bottom()

bank_udl =
  DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.Utils.default_layout()
  |> Enum.map(fn
    ["account_holder_name" = f, _, t] -> [f, "Borrower / Account-holder Name", t]
    ["account_number" = f, _, t] -> [f, "Account Number", t]
    ["bank_name" = f, _, t] -> [f, "Bank Name", t]
    ["ifsc_code" = f, _, t] -> [f, "IFSC", t]
    ["repayment_account" = f, _, t] -> [f, "Disbursement & Repayment Account", t]
    x -> x
  end)
  |> Enum.filter(fn [f | _] ->
    f in [
      "account_holder_name",
      "account_number",
      "account_type",
      "bank_name",
      "ifsc_code",
      "branch_name",
      "repayment_account",
      "udfd",
      "attachments"
    ]
  end)
  |> LayoutUtils.attachments_at_bottom()

loan_requirement_udl =
  DashWeb.LoanRequirementLive.Utils.default_layout()
  |> Enum.map(fn
    ["applied_loan_amount" = f, _, t] -> [f, "Requested Gold Loan Amount (₹)", t]
    ["applied_loan_tenure" = f, _, t] -> [f, "Requested Tenure (months)", t]
    ["applied_loan_interest" = f, _, t] -> [f, "Indicative Interest Rate (% p.a.)", t]
    ["affordable_emi" = f, _, t] -> [f, "Indicative Affordable Instalment (₹)", t]
    x -> x
  end)
  |> Enum.filter(fn [f | _] ->
    f in [
      "applied_loan_amount",
      "applied_loan_tenure",
      "applied_loan_interest",
      "affordable_emi",
      "udfd",
      "attachments"
    ]
  end)
  |> LayoutUtils.attachments_at_bottom()

property_info_udl =
  DashWeb.PropertyInfoLive.Utils.default_layout()
  |> Enum.filter(fn [f | _] -> f in ["udfd", "attachments"] end)
  |> Enum.map(fn
    ["attachments" = f, _, t] -> [f, "Item Photograph / Assay Evidence", t]
    x -> x
  end)
  |> LayoutUtils.attachments_at_bottom()

sanction_details_udl =
  DashWeb.SanctionDetailsLive.Utils.default_layout()
  |> Enum.map(fn
    ["loan_amount" = f, _, t] -> [f, "Sanctioned Amount (₹)", t]
    ["secured" = f, _, t] -> [f, "Secured by Gold Pledge", t]
    ["tenure" = f, _, t] -> [f, "Sanctioned Tenure", t]
    ["tenure_type" = f, _, _] -> [f, "Tenure Unit", ["options", ["Months"]]]
    ["rate_of_interest" = f, _, t] -> [f, "Fixed Rate of Interest (% p.a.)", t]
    ["annualized_percentage_rate" = f, _, t] -> [f, "APR (% p.a.)", t]
    x -> x
  end)
  |> Enum.filter(fn [f | _] ->
    f in [
      "loan_amount",
      "secured",
      "tenure",
      "tenure_type",
      "rate_of_interest",
      "annualized_percentage_rate",
      "installment",
      "last_installment",
      "approved_by",
      "approval_level",
      "udfd",
      "attachments"
    ]
  end)
  |> LayoutUtils.attachments_at_bottom()

fee_udl =
  DashWeb.LoanApplicationFeeLive.Utils.default_layout()
  |> Enum.map(fn
    ["fee_type" = f, _, _] ->
      [
        f,
        "Platform Fee Type",
        ["options", ["Processing", "Legal and Technical", "Document", "Stamp Duty"]]
      ]

    ["fee_amount" = f, _, t] ->
      [f, "Charge Amount", t]

    ["fee_loan_percentage" = f, _, t] ->
      [f, "Charge Percentage", t]

    ["net_fees" = f, _, t] ->
      [f, "Total Charge Including GST", t]

    x ->
      x
  end)
  |> Enum.filter(fn [f | _] -> f not in ["fee_waiver", "fee_waiver_percentage"] end)
  |> LayoutUtils.attachments_at_bottom()

disbursal_details_udl =
  DashWeb.DisbursalDetailsLive.Utils.default_layout()
  |> Enum.map(fn
    ["disbursal_amount" = f, _, t] ->
      [f, "Net Amount Credited (₹)", t]

    ["deductions" = f, _, t] ->
      [f, "Permitted Upfront Deductions (₹)", t]

    ["disbursal_date" = f, _, t] ->
      [f, "Funds Transfer Date", t]

    ["effective_loan_date" = f, _, t] ->
      [f, "Interest Accrual Start Date", t]

    ["disbursal_bank_account" = f, _, ["assoc", fields]] ->
      [
        f,
        "Borrower-owned Payout Account",
        [
          "assoc",
          Enum.map(fields, fn
            ["beneficiary_account_name" = a, _, t] ->
              [a, "Borrower / Account-holder Name", t]

            ["beneficiary_account_number" = a, _, t] ->
              [a, "Account Number", t]

            ["ifsc_code" = a, _, t] ->
              [a, "IFSC", t]

            ["beneficiary_bank_name" = a, _, t] ->
              [a, "Bank Name", t]

            ["transaction_type" = a, _, _] ->
              [a, "Transfer Mode", ["options", ["NEFT", "RTGS", "IMPS"]]]

            x ->
              x
          end)
        ]
      ]

    x ->
      x
  end)
  |> Enum.filter(fn [f | _] ->
    f not in ["multiple_disbursals", "pre_emi_interest", "pre_emi_interest_period"]
  end)
  |> LayoutUtils.attachments_at_bottom()

udl = %{
  "application" => application_udl,
  "sole_proprietorships" => sole_proprietorship_udl,
  "sole_proprietorship_kyc_info" => kyc_udl,
  "sole_proprietorship_bank_accounts" => bank_udl,
  "loan_requirement" => loan_requirement_udl,
  "property_info" => property_info_udl,
  "sanction_details" => sanction_details_udl,
  "loan_application_fee" => fee_udl,
  "disbursal_details" => disbursal_details_udl
}
