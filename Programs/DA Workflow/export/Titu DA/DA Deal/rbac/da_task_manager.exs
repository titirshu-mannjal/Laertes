# Task Manager role (DA Deal) - full access plus task assignment capability
# Copied from odyssey-v2 "Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/rbac/admin_role.exs" and edited for DA.

task_manager_role = %{
  "actions" => [
    "Application Creation",
    "Pool Intake",
    "Pool Review",
    "Final Cut",
    "Create Application",
    "audit_logs_download",
    "TASK_MANAGER"
  ],

  "summary" => ["read"],

  "application" => [
    ["overview", "write"],
    ["disbursal_details", "write"],
    ["queries", "write"],
    ["tasks", "write", [
      ["data_capture", "write"],
      ["processing", "write"],
      ["validation", "write"],
      ["documentation", "write"],
      ["assessment", "write"],
      ["verification", "write"],
      ["approval", "write"],
      ["generation", "write"],
      ["technical", "write"]
    ]]
  ]
}

# Stage-based permissions mapping - all stages map to task_manager_role
permissions = %{
  "Application Creation" => task_manager_role,
  "Pool Intake" => task_manager_role,
  "Pool Review" => task_manager_role,
  "Final Cut" => task_manager_role
}
