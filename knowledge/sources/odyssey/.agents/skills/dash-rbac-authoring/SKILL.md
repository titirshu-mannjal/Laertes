---
name: dash-rbac-authoring
description: Author, revise, inspect, upload, and diagnose Dash product role permission source and task-assignment permissions. Use for RBAC files, put_role, exact stage permission maps, maker/checker assignment actions, read-only roles, least-privilege review, or role drift across product stages. MetaFlow run roles belong to the MetaFlow skill instead.
---

# Dash RBAC Authoring

Read the root `AGENT.md` and use `$dash-config-repo` discipline.

Read [references/role-examples.exs](references/role-examples.exs) for read-only and maker/checker role maps. A role file returns one complete map, so select one example rather than combining both blindly.

## Establish the permission boundary

1. Call `explain_low_code_spec` with `family: "role"`.
2. Read the exact role using `get_role`.
3. Read the current UDC for exact stage names and task assignments.
4. Inspect nearby RBAC files only as examples; do not copy obsolete stage keys or broad permissions.
5. Confirm the user's required capabilities before broadening access.

Role source starts with `permissions = %{}` and must return the complete map:

```elixir
permissions = %{
  "Exact Stage" => %{
    "application" => ["read"],
    "summary" => ["read"],
    "actions" => []
  }
}
```

## Apply least privilege

- Use exact configured stage names.
- Include only application, summary, and action permissions required for the role's job.
- Task assignment actions use `ASSIGN_TASK|<stage name>|maker` or `ASSIGN_TASK|<stage name>|checker`.
- Treat a role update as complete replacement, not a patch.
- Do not assume a global permission enum; inspect the owning UI/context and current role.
- Do not use product roles for MetaFlow run permissions. Configure MetaFlow roles inside the MetaFlow source.
- Do not create role inheritance, wildcard syntax, permission macros, or a policy generator unless the runtime already supports them.

Prefer a small explicit map. Duplication across a few stage entries is safer than an abstraction that hides granted access.

## Upload and verify

Use `put_role` with the latest `expected_updated_at`, then read it back. Ingestion evaluates the permission map but does not prove authorization behavior.

Verify with existing non-production users and roles:

1. Confirm allowed stage/application/summary views.
2. Confirm prohibited direct routes remain prohibited.
3. Confirm maker/checker assignment controls match the intended role.
4. Use `get_recent_logs` with `config_type: "role"` only for evaluation failures.

Never weaken server-side authorization to make a UI control appear.
