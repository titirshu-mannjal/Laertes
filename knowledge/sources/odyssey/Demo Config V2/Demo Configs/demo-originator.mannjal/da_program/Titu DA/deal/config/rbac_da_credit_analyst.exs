# da_credit_analyst: DA Deal (DA Program Map.html; Variant A of DA-Build-Plan.md s6). Upload under the exact role name "da_credit_analyst".
# PROVE (S0): read-only "read" entry, form-write candidate ["overview","write"], per-stage maps, omitted-key behaviour.

# Originator Evaluation
stage_0 = %{
  "actions" => [
    "Originator Evaluation",
    "Pool Intake",
    "Pool Review",
    "Final Cut",
    "Executed",
    "Create Application",
    "ASSIGN_TASK|Originator Evaluation|maker"
  ],
  "summary" => ["read"],
  "application" => [
    "read",
    ["automated_checks", "read"],
    ["summary", "read"],
    ["overview", "write"],
    ["tasks", "write", [["assessment", "write"]]]
  ]
}

# Pool Intake
stage_1 = %{
  "actions" => [
    "Originator Evaluation",
    "Pool Intake",
    "Pool Review",
    "Final Cut",
    "Executed",
    "Create Application"
  ],
  "summary" => ["read"],
  "application" => [
    "read",
    ["automated_checks", "read"],
    ["summary", "read"]
  ]
}

# Pool Review
stage_2 = %{
  "actions" => [
    "Originator Evaluation",
    "Pool Intake",
    "Pool Review",
    "Final Cut",
    "Executed",
    "Create Application",
    "ASSIGN_TASK|Pool Review|maker"
  ],
  "summary" => ["read"],
  "application" => [
    "read",
    ["automated_checks", "read"],
    ["summary", "read"],
    ["tasks", "write", [["assessment", "write"]]]
  ]
}

# Final Cut
stage_3 = %{
  "actions" => [
    "Originator Evaluation",
    "Pool Intake",
    "Pool Review",
    "Final Cut",
    "Executed",
    "Create Application"
  ],
  "summary" => ["read"],
  "application" => [
    "read",
    ["automated_checks", "read"],
    ["summary", "read"]
  ]
}

# Executed
stage_4 = %{
  "actions" => [
    "Originator Evaluation",
    "Pool Intake",
    "Pool Review",
    "Final Cut",
    "Executed",
    "Create Application"
  ],
  "summary" => ["read"],
  "application" => [
    "read",
    ["automated_checks", "read"],
    ["summary", "read"]
  ]
}

permissions = %{
  "Originator Evaluation" => stage_0,
  "Pool Intake" => stage_1,
  "Pool Review" => stage_2,
  "Final Cut" => stage_3,
  "Executed" => stage_4
}
