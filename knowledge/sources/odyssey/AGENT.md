# Odyssey agent instructions

Odyssey stores reviewed Dash low-code configuration and document templates for
multiple deployments and loan programs. Work narrowly inside the requested
deployment and program. Inspect nearby files before changing structure or
authoring source; existing directories are not completely uniform.

## Repository and Dash environment are different things

- Files in this repository are reviewable source artifacts. Editing a file does
  not upload it to Dash.
- Dash MCP reads and changes the connected Dash environment, its database, and
  its encrypted object store. The configured MCP connection determines which
  environment is affected.
- Never claim that configuration was uploaded, deployed, executed, or verified
  after changing only an Odyssey file.
- Do not upload a local file unless the user explicitly requests the Dash
  environment change and the target environment, product, and record are known.
- Do not draft or edit configuration directly in production. Production receives
  a manually reviewed final file through the approved release process.
- Never store API tokens, decrypted attachments, credentials, customer data, or
  MCP responses containing secrets in this repository.

## Odyssey layout

The common layout is:

```text
config/<deployment>/<program>/
├── actions/                 stage or task action source
├── events/                  product event source
├── dashboards/              dashboard definitions
├── export_templates/        binary document templates
├── rbac/                    role permission source
├── udc.exs                  product UDC source
└── fos.ex or fos.exs        delivered FOS content
```

Actual historical paths vary. Preserve the owning deployment/program layout and
file extension unless the requested change includes a migration.

Cron jobs and MetaFlows are environment-scoped Dash records. Keep them in the
existing deployment-level `cron/` or `meta-flows/` directory when present; do
not place them under a product merely to match the product-scoped tree above.

## Repository skills

Skills live under `.agents/skills`. Use `ponytail` and `dash-config-repo` for
minimal, maintainable changes, plus the narrow authoring skill that owns the
request:

- `dash-udc-authoring` for UDF, UDL, UDS, stages, and product UDC;
- `dash-task-authoring` for task tuples inside UDC;
- `dash-render-component-authoring` for shared task, summary, workflow, and FOS render payloads;
- `dash-metaflow-authoring` for MetaFlow inputs, roles, handlers, and workflows;
- `dash-action-authoring` for stage/task action source;
- `dash-summary-action-authoring` for checks, summaries, and summary charts;
- `dash-rbac-authoring` for product role permission maps;
- `dash-event-authoring` for named product event source;
- `dash-workflow-authoring` for product workflow DAGs;
- `dash-cron-authoring` for environment UTC schedules and cron source;
- `dash-fos-authoring` for environment FOS bindings, actions, and forms; and
- `dash-dashboard-authoring` for portable dashboard definitions.

Do not load unrelated family skills or combine their configuration shapes.

## Dash MCP connection

Dash exposes a stateless Streamable HTTP MCP endpoint at `POST /mcp`. The Dash
instance must have `ENABLE_MCP_API=true`, and clients authenticate with
`Authorization: Bearer <api-token>`. Keep the token in the client's secret or
environment-variable configuration, never in Odyssey.

The public MCP surface intentionally contains only three facade tools:

1. `dash_tool_catalog` lists authorized concrete tools by category.
2. `dash_tool_search` finds concrete tools for an outcome. Set
   `include_schema=true` after selecting a result.
3. `dash_tool_call` invokes the selected concrete tool with arguments matching
   its returned schema.

Do not guess hidden tool names or argument shapes. The connected server's
catalog, search result, and input schema override this file, examples, old Dash
records, and nearby Odyssey files when they disagree.

Example discovery sequence:

```json
{"query":"update product action summary","include_schema":true}
```

Then invoke through `dash_tool_call`:

```json
{
  "name":"get_action",
  "arguments":{"id":"<action UUID>"}
}
```

## Required authoring sequence

For every configuration task:

1. Call `dash_tool_catalog`.
2. Call `get_low_code_usage_instructions` with the user's outcome.
3. Call `search_low_code_examples` with the same outcome.
4. Call `explain_low_code_spec` for the inferred family.
5. Call `describe_configuration_format` for non-dashboard configuration, or
   `describe_dashboard_format` for dashboards.
6. Search for the exact read and write operations with `include_schema=true`.
7. Read the current record before changing it. Retain `id` and `updated_at`.
8. Inspect the local Odyssey file and the current Dash record; do not assume
   either one is automatically newer or authoritative without user direction.
9. Make the smallest requested local change.
10. If an MCP write was explicitly requested, call it once with its exact schema.
11. Read the result again without repeating the mutation.
12. Exercise the relevant runtime behavior where a safe tool exists and report
    source validation, runtime verification, and blockers separately.

When search returns several possible families, resolve the ambiguity instead of
choosing a materially different configuration type.

## Configuration ownership

- Product-scoped: UDC and its derived UDF/UDS/UDL/stages, actions, events,
  roles, workflows, and document-export templates.
- Environment-scoped: cron, FOS, MetaFlows, dashboards, and recent logs.
- Application-scoped runtime data: applications, business entities, tasks,
  checks, summaries, event runs, and workflow runs. These are not authored
  configuration files.

Use `product_id` at MCP boundaries for product configuration. Do not expose or
depend on an internal `application_requirements_id`.

## Supported configuration families

The current authoring families are:

- `udc`: product fields, UDF, UDS, UDL, ordered stages, and stage tasks;
- `action`: stage/task calculations, checks, summaries, extraction requests,
  and application-stage movement;
- `event`: behavior triggered by an exact product event name;
- `role`: complete stage-keyed product permission maps;
- `workflow`: product-scoped encoded workflow configuration;
- `cron`: environment UTC schedules and attached Elixir source;
- `fos`: environment-delivered source stored as `file_content` and evaluated by
  the FOS consumer rather than during MCP ingestion;
- `meta_flow`: environment inputs, roles, handlers, and workflow automation;
- `export_template`: product document-template attachments;
- `dashboard`: portable dashboard JSON with queries, cards, filters, and
  visualizations.

Use exact Elixir bindings, return values, syntax shapes, and supported values
from `explain_low_code_spec`; do not infer a grammar from filenames.

## Read, write, and delete safety

- Treat list, get, describe, search, preview, catalog, validation, execution,
  and log operations as reads unless their returned schema says otherwise.
- Create without `id` or `expected_updated_at` unless the schema requires them.
- Update with the latest `id` and `expected_updated_at` from the matching read.
- On a stale result, read again and compare changes. Do not retry blindly.
- Delete only when explicitly requested. Resolve the exact record with a read
  first and pass the current optimistic-lock timestamp when required.
- When `source_files` is supplied, it replaces the complete stored attachment
  set. Omit it during an update to retain existing files.
- Binary document-export templates use base64 and the content type required by
  the selected tool schema.
- Never independently write derived UDF, UDS, UDL, or stage values. Replace UDC
  through `put_udc_source`.

### UDC

Read `get_udc_config` first. `put_udc_source` evaluates the source with `udf`,
`uds`, `udl`, and `stages` bindings, stores the source, replaces the derived
values together, and manages the attachment. Evaluation is not complete
semantic or business-runtime verification.

### Actions, events, cron, FOS, and export templates

These are stored for later behavior. A successful write does not prove that an
action, event, cron attachment, delivered FOS file, or document selector works
with real application data.

### Roles, workflows, and MetaFlows

Their required derived structures are evaluated or normalized during ingestion,
but later authorization and business execution still need relevant runtime
verification.

## Action-summary visualizations

Action summaries support a fixed set of 24 helpers. Call
`describe_summary_visualizations` for current purposes, exact input columns,
copyable examples, failure modes, and verification guidance.

The helpers are:

- headline/goal: `metric`, `trend_metric`, `meter`, `gauge`;
- basic/compact: `bar_chart`, `line_chart`, `area_chart`, `pie_chart`,
  `sparkline_chart`, `donut_chart`, `horizontal_bar_chart`;
- multi-series: `grouped_bar_chart`, `stacked_bar_chart`,
  `normalized_bar_chart`;
- distribution/cross-tab: `histogram_chart`, `boxplot_chart`, `heatmap_chart`;
- flow/change: `funnel_chart`, `waterfall_chart`;
- targets/ranges: `target_chart`, `bullet_chart`, `range_chart`;
- dated events: `timeline_chart`, `milestone_chart`.

Use `summary(info, title, :visualization, helper(...))`. Tabular helpers take a
header row followed by rows matching the documented column order. Normalize
`nil` and optional collections first. Keep exact decisions, statuses,
thresholds, and exceptions in checks, text, lists, or tables.

Do not pass dashboard `visualization_config`, field configuration, card layout,
or coordinates into action-summary helpers. The 91-type dashboard catalog is
dashboard-only.

`put_action` stores source without executing it. Exercise the owning stage or
task action with representative application data, then read summaries and logs.

## Dashboards

Dashboards use portable JSON with `format: "dash_dashboard"` and `version: 1`.
Call `describe_dashboard_format` for the current schema, chart catalog, field
requirements, capabilities, data policies, filters, variables, and limits.

The current format supports query, text, link, and heading cards; text, number,
date, date-range, and select filters; and 91 chart types. Do not copy chart
settings from stale saved dashboards.

Use this sequence:

1. `list_queryable_tables`
2. `describe_dashboard_format`
3. optionally `recommend_visualization`
4. `validate_dashboard`
5. `execute_dashboard_definition` on the unsaved definition
6. `create_dashboard` or `update_dashboard`
7. `get_dashboard` and `execute_dashboard` on the saved record
8. `get_dashboard_preview`
9. `export_dashboard` when a portable artifact is requested

Use `get_dashboard_visualization_gallery` for a synthetic, dashboard-only
definition containing every current chart type. Confirm its expected,
configured, missing, and extra counts, then validate and execute it before reuse.

Dates and datetimes returned by queries must be native/ISO temporal values, not
display-formatted month strings. Cards are densely packed in definition order.
Only `layout.w` and `layout.h` define initial size; `x` and `y` are accepted for
compatibility but ignored. Browser resizing is temporary and is not persisted.

## Application runtime and testing operations

Call `get_application_testing_instructions` before application operations and
search for the exact operation schema. These tools invoke the existing Dash
application callbacks; they do not provide arbitrary database writes or bypass
authorization.

- Application data: `list_applications`, `get_application`,
  `create_application`, `update_application`, `create_application_entity`,
  `update_application_entity`.
- Stage movement: `move_application_to_previous_stage`,
  `move_application_to_next_stage`.
- Configured results: `rerun_application_checks_and_summaries`,
  `list_application_checks`, `list_application_summaries`.
- Tasks: `list_application_tasks`, `get_application_task`,
  `update_application_task_assignments`, `perform_application_task_action`.
- Events: `trigger_application_event`, `list_application_event_runs`,
  `get_application_event_run`, `retry_application_event`.
- Workflows: `list_application_workflow_runs`,
  `get_application_workflow_run`, `start_application_workflow`,
  `continue_application_workflow`, `control_application_workflow`.

Use an existing actor user. Supply the role id or role name used by the browser
operation. Use different existing users for maker and checker operations. For
entity writes, pass every ancestor id/display assign needed by the component in
`parent_ids`, and configured UDF values in `udf_data`. Read records after every
mutation. Use task actions instead of writing task status directly.

Do not create or mutate borrowers, borrower descendants, queries, query
messages, application messages, or cleanup records through application testing
tools. Do not invent an application UDV validation path when the existing form
does not assign one.

To verify a configured summary, upload the reviewed action only when explicitly
authorized, move a suitable test application into the owning stage, read
`list_application_summaries`, change representative data if required, call
`rerun_application_checks_and_summaries`, and poll summaries/checks for updated
timestamps and expected values.

## Current concrete tool inventory

Always refresh this with `dash_tool_catalog`. The current categories and tools
are listed here so agents understand the feasible operations without treating
the list as a substitute for discovery.

- Configuration guidance: `describe_configuration_format`,
  `describe_summary_visualizations`, `explain_low_code_spec`,
  `get_low_code_usage_instructions`, `search_low_code_examples`.
- Product UDC: `list_udc_configs`, `get_udc_config`, `put_udc_source`.
- Product actions: `list_actions`, `get_action`, `put_action`, `delete_action`.
- Product events: `list_events`, `get_event`, `put_event`, `delete_event`.
- Product roles: `list_roles`, `get_role`, `put_role`, `delete_role`.
- Product workflows: `list_workflows`, `get_workflow`, `put_workflow`,
  `delete_workflow`.
- Product export templates: `get_product_export_templates`,
  `put_product_export_templates`.
- Cron: `list_crons`, `get_cron`, `put_cron`, `delete_cron`.
- FOS: `list_fos_configs`, `get_fos_config`, `put_fos_config`,
  `delete_fos_config`.
- MetaFlows: `list_meta_flows`, `get_meta_flow`, `put_meta_flow`,
  `delete_meta_flow`.
- Dashboards: `list_dashboards`, `get_dashboard`, `describe_dashboard_format`,
  `list_queryable_tables`, `recommend_visualization`,
  `get_dashboard_visualization_gallery`, `validate_dashboard`,
  `execute_dashboard_definition`, `create_dashboard`, `update_dashboard`,
  `execute_dashboard`, `get_dashboard_preview`, `export_dashboard`,
  `import_dashboard`, `delete_dashboard`.
- Diagnostics: `get_recent_logs`.
- Application/testing: `get_application_testing_instructions`,
  `list_applications`, `get_application`, `create_application`,
  `update_application`, `create_application_entity`,
  `update_application_entity`, `move_application_to_previous_stage`,
  `move_application_to_next_stage`, `rerun_application_checks_and_summaries`,
  `list_application_checks`, `list_application_summaries`,
  `list_application_tasks`, `get_application_task`,
  `update_application_task_assignments`, `perform_application_task_action`,
  `trigger_application_event`, `list_application_event_runs`,
  `get_application_event_run`, `retry_application_event`,
  `list_application_workflow_runs`, `get_application_workflow_run`,
  `start_application_workflow`, `continue_application_workflow`,
  `control_application_workflow`.

## Diagnostics

Use `get_recent_logs` only after reproducing a runtime problem. Set
`low_code_only=true` for authored configuration and narrow results with the
relevant `config_type`, product, application, execution, operation, workflow,
MetaFlow, cron, event, time, severity, module, function, or message filters.

Supported low-code configuration types include `udc_upload`, `role`,
`stage_action`, `task_action`, `event`, `cron`, `workflow`, `meta_flow`, and
`document_export`.

Logs are a bounded in-memory buffer for the current Dash process. They disappear
on restart and are not a historical audit store. Absence of an entry does not
prove that an older failure never occurred. Do not retrieve or expose unrelated
application logs or payloads.

## Limits and verification truth

- Dash MCP currently accepts HTTP request bodies up to 200 MB, but the client,
  ingress, WAF, proxy, or load balancer may impose a lower limit.
- MCP ingestion has no internal source-size, evaluation-time, or arbitrary
  multi-file-count limit. Single-source formats still require one file.
- Current dashboard limits are 5 MB per package, 100 KB per SQL statement, 100
  queries, 100 cards, and 50 filters. Chart-specific preview policies come from
  `describe_dashboard_format` and must not be guessed.
- A successful MCP write proves only the selected operation completed. It does
  not prove later business behavior with real application data.
- Source inspection, ingestion, dashboard validation, dashboard execution,
  application runtime checks, browser inspection, and log inspection are
  separate evidence. Report exactly which were completed.

## Final safety rules

- Read before write; verify after write without repeating the mutation.
- Preserve unrelated Odyssey files and local changes.
- Never blanket-stage secret-bearing or unrelated files.
- Do not fabricate IDs, timestamps, users, roles, products, stage names, event
  names, task stubs, fields, dashboard tables, or MCP tools.
- Do not log tokens, attachments, full application payloads, or customer data.
- Stop and ask for direction when the environment, product, record, actor, or
  destructive target is materially ambiguous.
