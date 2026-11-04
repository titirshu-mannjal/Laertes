# Credit analyst role (DA Deal)
# Copied from odyssey-v2 "Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/rbac/admin_role.exs" and edited for DA.

credit_analyst_role = %{
  "actions" => [
    "Application Creation",
    "Pool Intake",
    "Pool Review",
    "Final Cut",
    "Create Application"
  ],

  "summary" => ["read"],

  "application" => [
    ["overview", "write"],
    ["tasks", "write", [
      ["assessment", "write"]
    ]]
  ]
}

# Stage-based permissions mapping - all stages map to credit_analyst_role
permissions = %{
  "Application Creation" => credit_analyst_role,
  "Pool Intake" => credit_analyst_role,
  "Pool Review" => credit_analyst_role,
  "Final Cut" => credit_analyst_role
}
