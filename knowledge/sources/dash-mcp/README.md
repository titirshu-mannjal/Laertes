# Dash MCP documentation

These are 198 exact structured documentation responses retrieved through
`titu_codex_dash` at `https://dash.mannjal.com/mcp`. `CAPTURE.json` records the
retrieval time, exact tool arguments, and each document's SHA-256 hash.
No application records, logs, client configurations, or production changes
were requested during this export.

Use [the task-based source/citation map](../../SOURCE-MAP.md) to select the
smallest relevant documents and sections before opening these exports.

| Topic | Files |
| --- | --- |
| Start and tool discovery | `usage.json`, `families.json`, `catalog.json`, `tool-schemas.json` |
| UDC and RBAC | `spec-udc.json`, `format-udc.json`, `spec-role.json`, `format-role.json` |
| BRE/CAM/checks/summaries | `spec-action.json`, `format-action.json` |
| Events and scheduled work | `spec-event.json`, `format-event.json`, `spec-cron.json`, `format-cron.json` |
| Workflow design and implementation | `spec-workflow.json`, `format-workflow.json`, `workflow-overview.json` |
| Workflow source and DAG | `workflow-source.json`, `workflow-dag.json` |
| Workflow interactions and components | `workflow-interactions.json`, `workflow-components.json` |
| Workflow integrations and lifecycle | `workflow-integrations.json`, `workflow-lifecycle.json` |
| Workflow verification | `workflow-verification.json` |
| MetaFlows and FOS | `spec-meta_flow.json`, `format-meta_flow.json`, `spec-fos.json`, `format-fos.json` |
| Export templates | `spec-export_template.json`, `format-export_template.json` |
| Dashboards and action summaries | `spec-dashboard.json`, `dashboard-format.json`, `summary-visualizations.json` |
| Integration discovery and attachments | `integrations-overview.json`, `file-handling.json`, `provider-*.json` |
| Application testing | `application-testing.json` |

[The capability design guide](../../skills/mannjal-program-builder/references/dash-capability-design-guide.md)
connects these contracts to operator experiences. [INTEGRATIONS.md](INTEGRATIONS.md)
indexes all 142 captured module contracts. `dashboard-gallery.json` is the
Dash-owned synthetic gallery; `queryable-tables.json` records query schema, not
application data. `examples-*.json` contains 31 focused authoring examples
across the ten families (search results, not a claim to exhaust every example).

Provider indexes cover Allcloud, Decentro, Digitap, Equifax, Protean, Samfin,
Scoreme, Signzy, and TransUnion. All listed modules also have `api-*.json` snapshots. Before using
a specific API, read its saved contract and confirm the current one from
`describe_integration_authoring` with the returned provider and exact module.

These documents establish the captured deployment's documented contract, not
proof that a client program works or that another environment matches. Confirm
current syntax with live read-only MCP guidance when available, preserve
differences, and test the target program. Use `source-trust-policy.md` to judge
conflicts; do not silently overwrite client-specific evidence.

To refresh these documentation snapshots, ask either model to re-run the
read-only calls listed in `CAPTURE.json`, save the returned documents here,
and update hashes and retrieval metadata. Authentication stays in each app's
MCP configuration, outside this knowledge folder.
