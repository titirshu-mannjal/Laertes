---
name: dash-action-authoring
description: Author, revise, inspect, upload, and diagnose Dash product stage or task action source for calculations, checks, summaries, extraction requests, and exact stage movement. Use for action .exs files, put_action, Dash.Automation.Runner bindings, stage checks, task actions, or application calculations; use the summary-action skill for summary-heavy work.
---

# Dash Action Authoring

Read the root `AGENT.md` and use `$dash-config-repo` discipline. Use `$dash-summary-action-authoring` for checks, summaries, or charts. Use `$dash-render-component-authoring` when an action intentionally returns or embeds a shared renderer payload.

Read [references/minimal-action.exs](references/minimal-action.exs) for a complete nil-safe check and table-summary action. Replace the illustrative UDF key with one returned by the current product UDC.

## Discover real inputs

1. Call `explain_low_code_spec` with `family: "action"`.
2. Read the current action with `get_action`.
3. Read the product UDC and affected application structure.
4. Trace existing variables and exact UDF keys; do not invent fields from business prose.
5. Search the exact `put_action` schema.

Action source receives `info = %Dash.Automation.Runner{}` and must rebind `info`.

## Author the shortest clear action

- Use direct transformations and existing Dash helpers.
- Keep calculations near the check or summary that consumes them.
- Normalize optional maps/lists before enumeration.
- Pattern-match or use explicit defaults for expected missing data.
- Use Decimal-aware operations for monetary values already represented as Decimal.
- Use `move_application_to_stage(info, exact_stage_name)` only with a configured stage.
- Keep extraction requests and side effects explicit.
- If several source files are allowed, do not depend on an undocumented attachment execution order.
- Do not create a private framework, runner wrapper, generic rules engine, or config DSL for one action.

Separate independent business decisions into readable blocks, but do not split every arithmetic expression into a named helper. Reuse a real existing helper before adding one.

## Upload and runtime proof

`put_action` stores source without executing stage behavior. After writing:

1. Read the action back and confirm its attachments.
2. Use a suitable non-production application and existing actor.
3. Move or rerun the owning stage action as appropriate.
4. Read `list_application_checks` and `list_application_summaries`.
5. Confirm expected values and updated timestamps.
6. Use `get_recent_logs` with `config_type: "stage_action"` or `"task_action"` after reproducing a failure.

Do not claim successful runtime behavior from ingestion alone.
