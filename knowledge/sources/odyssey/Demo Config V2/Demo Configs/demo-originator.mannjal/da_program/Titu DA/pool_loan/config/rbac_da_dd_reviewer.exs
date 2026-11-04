# da_dd_reviewer: DA Pool Loan (DA Program Map.html; Variant A of DA-Build-Plan.md s6). Upload under the exact role name "da_dd_reviewer".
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
    "Approved for Purchase",
    "ASSIGN_TASK|Due Diligence|maker"
  ],
  "summary" => ["read"],
  "application" => [
    "read",
    ["automated_checks", "read"],
    ["summary", "read"],
    ["tasks", "write", [["verification", "write"]]]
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
