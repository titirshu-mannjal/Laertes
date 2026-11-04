# da_credit_head: DA Pool Loan (DA Program Map.html; Variant A of DA-Build-Plan.md s6). Upload under the exact role name "da_credit_head".
# PROVE (S0): read-only "read" entry, form-write candidate ["overview","write"], per-stage maps, omitted-key behaviour.

# Screening
stage_0 = %{
  "actions" => [
    "Screening",
    "Due Diligence",
    "Approved for Purchase"
  ],
  "summary" => ["read"],
  "application" => [
    "read",
    ["automated_checks", "read"],
    ["summary", "read"]
  ]
}

# Due Diligence
stage_1 = %{
  "actions" => [
    "Screening",
    "Due Diligence",
    "Approved for Purchase"
  ],
  "summary" => ["read"],
  "application" => [
    "read",
    ["automated_checks", "read"],
    ["summary", "read"]
  ]
}

# Approved for Purchase
stage_2 = %{
  "actions" => [
    "Screening",
    "Due Diligence",
    "Approved for Purchase"
  ],
  "summary" => ["read"],
  "application" => [
    "read",
    ["automated_checks", "read"],
    ["summary", "read"]
  ]
}

permissions = %{
  "Screening" => stage_0,
  "Due Diligence" => stage_1,
  "Approved for Purchase" => stage_2
}
