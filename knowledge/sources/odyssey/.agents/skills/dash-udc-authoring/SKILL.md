---
name: dash-udc-authoring
description: Author, revise, inspect, upload, and diagnose Dash product UDC source, including UDF fields, UDL layouts, UDS pass-through data, ordered stages, and business-entity forms. Use for udc.exs files, product fields or layouts, application listing configuration, stage definitions, and put_udc_source workflows.
---

# Dash UDC Authoring

Read the root `AGENT.md` and use `$dash-config-repo` discipline.

Read [references/minimal-udc.exs](references/minimal-udc.exs) for a complete synthetic UDC with fields, a rendered UDF section, ordered stages, and task dependencies. Replace its illustrative names with exact live product names.

## Discover the current contract

1. Call `get_low_code_usage_instructions` with the requested outcome.
2. Call `explain_low_code_spec` with `family: "udc"`.
3. Call `get_udc_config` for the exact product and retain `updated_at`.
4. Inspect the matching Odyssey-v2 UDC and nearby product conventions.
5. Use `$dash-task-authoring` when changing task entries.

## Author only the four bindings

Start with and rebind only what the UDC owns:

```elixir
udf = %{}
uds = %{}
udl = %{}
stages = []
```

- UDF fields require exact `name` and `type`; store values under that exact name.
- Supported UDF types come from the live spec. Do not invent field types or options.
- UDL field names must be existing Ecto form fields. Unknown names can fail because rendering uses existing atoms.
- Use current business associations: `companies`, `partnership_firms`, and `sole_proprietorships`. Do not author new borrower/descendant layouts.
- Treat UDS as pass-through. Do not invent a UDS grammar without a current consumer.
- Keep stage names ordered and exact; actions and permissions depend on those strings.
- Configure `application_listing` only with its current allowlisted fields and supported option filters.

## Keep it simple

Prefer literal maps and lists over helper modules or builders. Keep one authoritative field definition and one obvious layout entry. Do not duplicate UDF fields to obtain another visual grouping. Do not add speculative sections, association wrappers, or compatibility aliases.

## Upload and verify

Use `put_udc_source` with `product_id`, the complete reviewed source, filename, and current `expected_updated_at`. It evaluates and stores UDF, UDS, UDL, and stages together; never update derived values independently.

After upload:

1. Read `get_udc_config` again.
2. Confirm source attachment metadata and derived values.
3. Exercise affected forms, listing fields, stages, or tasks through the available application operations.
4. Use `get_recent_logs` with `config_type: "udc_upload"` only after reproducing an evaluation failure.

Successful ingestion is not complete semantic or runtime verification.
