# Due-diligence reviewer role (DA Pool Loan)
# Copied from odyssey-v2 "Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/rbac/admin_role.exs" and edited for DA.

dd_reviewer_role = %{
  "actions" => [
    "Application Creation",
    "Loan Review"
  ],

  "summary" => ["read"],

  "application" => [
    ["overview", "write"],
    ["tasks", "write", [
      ["verification", "write"]
    ]]
  ]
}

# Stage-based permissions mapping - all stages map to dd_reviewer_role
permissions = %{
  "Application Creation" => dd_reviewer_role,
  "Loan Review" => dd_reviewer_role
}
