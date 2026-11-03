# Intake maps loan amount, original tenure, ROI, EMI amount, branch, status, and
# lender_unique_id to their existing core application fields. They are not duplicated in udfd.
udf = %{
  "application" => [
    %{"name" => "deal_code", "type" => "text", "label" => "Identity / Deal code"},
    %{"name" => "originator_loan_id", "type" => "text", "label" => "Identity / Originator loan ID"},
    %{"name" => "state", "type" => "text", "label" => "Identity / State"},
    %{"name" => "district", "type" => "text", "label" => "Identity / District"},
    %{"name" => "pincode", "type" => "text", "label" => "Identity / Pincode"},
    %{"name" => "tape_version", "type" => "number", "label" => "Identity / Tape version"},
    %{"name" => "pool_cutoff_date", "type" => "date", "label" => "Identity / Pool cut-off date"},
    %{"name" => "agreement_date", "type" => "date", "label" => "Loan terms / Agreement date"},
    %{"name" => "disbursement_date", "type" => "date", "label" => "Loan terms / Disbursement date"},
    %{"name" => "first_emi_date", "type" => "date", "label" => "Loan terms / 1st EMI date"},
    %{"name" => "maturity_date", "type" => "date", "label" => "Loan terms / Maturity date"},
    %{"name" => "processing_fee", "type" => "text", "label" => "Loan terms / Processing fee"},
    %{"name" => "emi_frequency", "type" => "text", "label" => "Loan terms / EMI frequency"},
    %{"name" => "tenure_completed_months", "type" => "number", "label" => "Position at cut-off / Tenure completed (months)"},
    %{"name" => "tenure_remaining_months", "type" => "number", "label" => "Position at cut-off / Tenure remaining (months)"},
    %{"name" => "pos", "type" => "number", "label" => "Position at cut-off / POS"},
    %{"name" => "last_emi_paid_date", "type" => "date", "label" => "Position at cut-off / Last EMI paid date"},
    %{"name" => "last_collection_amount", "type" => "number", "label" => "Position at cut-off / Last collection amount"},
    %{"name" => "current_dpd", "type" => "number", "label" => "Position at cut-off / Current DPD"},
    %{"name" => "highest_dpd_lifetime", "type" => "number", "label" => "Position at cut-off / Highest DPD in loan life"},
    %{"name" => "restructured", "type" => "options", "options" => ["Y", "N"], "label" => "Flags / Restructured"},
    %{"name" => "asset_classification", "type" => "text", "label" => "Flags / Asset classification"},
    %{"name" => "kyc_status", "type" => "text", "label" => "Flags / KYC status"},
    %{"name" => "psl_eligible", "type" => "options", "options" => ["Y", "N"], "label" => "Flags / PSL eligible"},
    %{"name" => "fully_disbursed", "type" => "options", "options" => ["Y", "N"], "label" => "Flags / Fully disbursed"},
    %{"name" => "nature_of_business", "type" => "text", "label" => "Flags / Nature of business"},
    %{"name" => "rural_urban", "type" => "text", "label" => "Flags / Rural or urban"},
    %{"name" => "end_use", "type" => "text", "label" => "Flags / End use"},
    %{"name" => "collateral", "type" => "text", "label" => "Flags / Collateral"},
    %{"name" => "da_system_result", "type" => "options", "options" => ["ELIGIBLE", "REJECTED_HARD", "REJECTED_SOFT", "DATA_MISSING"], "label" => "Decision snapshot / System result"},
    %{"name" => "da_failed_rules", "type" => "text", "label" => "Decision snapshot / Failed rules"},
    %{"name" => "da_failed_text", "type" => "textarea", "label" => "Decision snapshot / Failure reasons"},
    %{"name" => "da_ruleset_version", "type" => "text", "label" => "Decision snapshot / Ruleset version"},
    %{"name" => "da_screened_at", "type" => "datetime", "label" => "Decision snapshot / Screened at"},
    %{"name" => "da_intake_run_id", "type" => "text", "label" => "Decision snapshot / Intake run ID"},
    %{"name" => "da_decision_source", "type" => "options", "options" => ["system", "bulk_override", "recut"], "label" => "Decision snapshot / Decision source"}
  ]
}

uds = %{}

udl = %{
  "application" => [["udfd", "DA Pool Loan fields", "udf"]],
  "application_listing" => [
    ["lender_unique_id", "Deal | Loan ID", "text"],
    ["branch_name", "Branch", "text"],
    ["status", "DA Decision", ["options", ["Selected", "Rejected", "Review", "Dropped", "Assigned"]]]
  ]
}

stages = [
  ["Screening", []],
  ["Buyer Review", []],
  ["Final Cut", []],
  ["Assigned", []]
]
