# Credit head role (DA Deal)
# Copied from odyssey-v2 "Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/rbac/admin_role.exs" and edited for DA.

credit_head_role = %{
  "actions" => [
    "Application Creation",
    "Pool Intake",
    "Pool Review",
    "Final Cut"
  ],

  "summary" => ["read"],

  "application" => [
    ["tasks", "write", [
      ["assessment", "write"],
      ["documentation", "write"]
    ]]
  ]
}

# Stage-based permissions mapping - all stages map to credit_head_role
permissions = %{
  "Application Creation" => credit_head_role,
  "Pool Intake" => credit_head_role,
  "Pool Review" => credit_head_role,
  "Final Cut" => credit_head_role
}
