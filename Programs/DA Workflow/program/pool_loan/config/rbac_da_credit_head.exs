# Credit head role (DA Pool Loan) - view only
# Copied from odyssey-v2 "Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/rbac/admin_role.exs" and edited for DA.

credit_head_role = %{
  "actions" => [
    "Application Creation",
    "Loan Review"
  ],

  "summary" => ["read"],

  "application" => []
}

# Stage-based permissions mapping - all stages map to credit_head_role
permissions = %{
  "Application Creation" => credit_head_role,
  "Loan Review" => credit_head_role
}
