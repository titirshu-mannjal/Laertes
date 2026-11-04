# Originator role (DA Pool Loan)
# Copied from odyssey-v2 "Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/rbac/admin_role.exs" and edited for DA.

originator_role = %{
  "actions" => [
    "Application Creation",
    "Loan Review"
  ],

  "summary" => ["read"],

  "application" => [
    ["queries", "write"]
  ]
}

# Stage-based permissions mapping - all stages map to originator_role
permissions = %{
  "Application Creation" => originator_role,
  "Loan Review" => originator_role
}
