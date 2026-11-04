# Buyer operations role (DA Pool Loan) - view only
# Copied from odyssey-v2 "Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/rbac/admin_role.exs" and edited for DA.

buyer_ops_role = %{
  "actions" => [
    "Application Creation",
    "Loan Review"
  ],

  "summary" => ["read"],

  "application" => []
}

# Stage-based permissions mapping - all stages map to buyer_ops_role
permissions = %{
  "Application Creation" => buyer_ops_role,
  "Loan Review" => buyer_ops_role
}
