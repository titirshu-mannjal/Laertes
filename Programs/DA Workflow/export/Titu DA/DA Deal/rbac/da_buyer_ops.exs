# Buyer operations role (DA Deal)
# Copied from odyssey-v2 "Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/rbac/admin_role.exs" and edited for DA.

buyer_ops_role = %{
  "actions" => [
    "Application Creation",
    "Pool Intake",
    "Pool Review",
    "Final Cut"
  ],

  "summary" => ["read"],

  "application" => [
    ["overview", "write"],
    ["disbursal_details", "write"],
    ["tasks", "write", [
      ["data_capture", "write"],
      ["documentation", "write"]
    ]]
  ]
}

# Stage-based permissions mapping - all stages map to buyer_ops_role
permissions = %{
  "Application Creation" => buyer_ops_role,
  "Pool Intake" => buyer_ops_role,
  "Pool Review" => buyer_ops_role,
  "Final Cut" => buyer_ops_role
}
