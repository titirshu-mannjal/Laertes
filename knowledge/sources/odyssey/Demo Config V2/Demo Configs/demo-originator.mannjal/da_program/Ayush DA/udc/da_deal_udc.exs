# deal_code is stored in the core lender_unique_id field for lookup and listing.
udf = %{
  "application" => [
    %{"name" => "originator_name", "type" => "text", "label" => "Deal / Originator name"},
    %{"name" => "assignee_name", "type" => "text", "label" => "Deal / Assignee name"},
    %{"name" => "asset_class", "type" => "text", "label" => "Deal / Asset class"},
    %{"name" => "pool_cutoff_date", "type" => "date", "label" => "Deal / Pool cut-off date"},
    %{"name" => "assignee_share", "type" => "number", "label" => "Deal / Assignee share"},
    %{"name" => "yield_to_assignee", "type" => "number", "label" => "Deal / Yield to assignee"},
    %{"name" => "ruleset_version", "type" => "text", "label" => "Deal / Ruleset version"},
    %{"name" => "originator_entity_type", "type" => "text", "label" => "Originator profile / Entity type"},
    %{"name" => "rbi_cor_held", "type" => "options", "options" => ["Y", "N"], "label" => "Originator profile / RBI CoR held"},
    %{"name" => "operations_started_year", "type" => "number", "label" => "Originator profile / Year operations started"},
    %{"name" => "years_in_operation", "type" => "number", "label" => "Originator profile / Years in operation"},
    %{"name" => "external_rating", "type" => "text", "label" => "Originator profile / External rating"},
    %{"name" => "states", "type" => "text", "label" => "Originator profile / States"},
    %{"name" => "branches", "type" => "number", "label" => "Originator profile / Branches"},
    %{"name" => "fy24_net_worth_cr", "type" => "number", "label" => "Originator financials / FY24 net worth (₹ Cr)"},
    %{"name" => "fy24_crar_pct", "type" => "number", "label" => "Originator financials / FY24 CRAR (%)"},
    %{"name" => "fy24_gnpa_pct", "type" => "number", "label" => "Originator financials / FY24 GNPA (%)"},
    %{"name" => "fy24_par30_pct", "type" => "number", "label" => "Originator financials / FY24 PAR30 (%)"},
    %{"name" => "fy24_collection_efficiency_pct", "type" => "number", "label" => "Originator financials / FY24 collection efficiency (%)"},
    %{"name" => "fy24_debt_equity", "type" => "number", "label" => "Originator financials / FY24 debt-equity"},
    %{"name" => "fy24_pat_cr", "type" => "number", "label" => "Originator financials / FY24 PAT (₹ Cr)"},
    %{"name" => "fy25_net_worth_cr", "type" => "number", "label" => "Originator financials / FY25 net worth (₹ Cr)"},
    %{"name" => "fy25_crar_pct", "type" => "number", "label" => "Originator financials / FY25 CRAR (%)"},
    %{"name" => "fy25_gnpa_pct", "type" => "number", "label" => "Originator financials / FY25 GNPA (%)"},
    %{"name" => "fy25_par30_pct", "type" => "number", "label" => "Originator financials / FY25 PAR30 (%)"},
    %{"name" => "fy25_collection_efficiency_pct", "type" => "number", "label" => "Originator financials / FY25 collection efficiency (%)"},
    %{"name" => "fy25_debt_equity", "type" => "number", "label" => "Originator financials / FY25 debt-equity"},
    %{"name" => "fy25_pat_cr", "type" => "number", "label" => "Originator financials / FY25 PAT (₹ Cr)"},
    %{"name" => "fy26_net_worth_cr", "type" => "number", "label" => "Originator financials / FY26 net worth (₹ Cr)"},
    %{"name" => "fy26_crar_pct", "type" => "number", "label" => "Originator financials / FY26 CRAR (%)"},
    %{"name" => "fy26_gnpa_pct", "type" => "number", "label" => "Originator financials / FY26 GNPA (%)"},
    %{"name" => "fy26_par30_pct", "type" => "number", "label" => "Originator financials / FY26 PAR30 (%)"},
    %{"name" => "fy26_collection_efficiency_pct", "type" => "number", "label" => "Originator financials / FY26 collection efficiency (%)"},
    %{"name" => "fy26_debt_equity", "type" => "number", "label" => "Originator financials / FY26 debt-equity"},
    %{"name" => "fy26_pat_cr", "type" => "number", "label" => "Originator financials / FY26 PAT (₹ Cr)"},
    %{"name" => "originator_decision", "type" => "options", "options" => ["Approve", "Approve with deviation", "Reject"], "label" => "Originator decision / Decision"},
    %{"name" => "originator_decision_notes", "type" => "textarea", "label" => "Originator decision / Notes"}
  ]
}

uds = %{}

udl = %{
  "application" => [["udfd", "DA Deal fields", "udf"]],
  "application_listing" => [["lender_unique_id", "Deal Code", "text"]]
}

stages = [
  ["Originator Evaluation", []],
  ["Pool Intake", []],
  ["Pool Review", []],
  ["Final Cut", []],
  ["Executed", []]
]
