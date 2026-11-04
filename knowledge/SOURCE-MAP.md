# Task-based source and citation map

Read this small map after `INDEX.md` and the shared skill. Select rows by the
actual task, then read their first source and only the necessary section. Open
the deeper contract when its mechanism is selected or uncertain. The files in
`sources/dash-mcp` are captured documentation, not proof of target behavior.

## Context budget and citations

1. Start with the project requirements/STATUS, shared index and skill. Choose
   sources below; avoid reading every family, provider, example or source file.
2. For design, read the experience guide's user-job and inventory sections,
   then relevant patterns. For implementation, open the selected family spec,
   exact relevant JSON fields and scoped reference. Load format/examples only
   when syntax or a known failure needs clarification.
3. Search large files by entity, helper, module, field, event or section heading
   with `rg -n`. Inspect surrounding lines or extract the exact JSON subtree;
   do not dump an entire schema, gallery, source tree or integration archive.
4. Before implementation, expand the evidence enough to cover selected inputs,
   outputs, permissions, failures and lifecycle. Saving context must not omit a
   dependency or contradicting constraint. Fetch exact live guidance if stale
   or insufficient. Organization source remains read-only.
5. In the project's workflow/specification and implementation notes, cite the
   source actually read using a descriptive Markdown link. Include the exact
   section heading or JSON key/function beside it. Record knowledge commit,
   source snapshot/version and target environment in STATUS. Link runtime test
   evidence separately; a source citation is not a passed test.

Example, from a program folder on this machine:

```markdown
Parallel checks use stable IDs and explicit success eligibility.
[Dash DAG contract](/home/titirshu/Mannjal-Knowledge/sources/dash-mcp/workflow-dag.json)
— `execution`, `run_conditions`. Target runtime proof: pending.
```

Use links relative to `knowledge/` inside reusable knowledge documents. These
local absolute links are for local projects; exported/shared deliverables need
accessible repository links or included references. Citation labels below are
routing shorthand: keep the linked path and exact evidence location in output.

## Task → smallest useful sources

| Citation label / task | Read first | Expand only when needed |
| --- | --- | --- |
| **UX — ideas, user journey, simpler/fancier workflow** | [Experience guide](skills/mannjal-program-builder/references/dash-capability-design-guide.md), §§1–2 and selected §7 pattern | [Capability playbook](skills/mannjal-program-builder/references/platform-capability-playbook.md); contracts for the chosen mechanisms. Read §4 for visual decisions; avoid all implementation contracts at idea stage. |
| **BUILD — specification, traceability, implementation phases** | [Program build workflow](skills/mannjal-program-builder/references/program-build-workflow.md) | [Validation checklist](skills/mannjal-program-builder/references/validation-checklist.md), [release statuses](skills/mannjal-program-builder/references/release-statuses.md), project requirements and STATUS. |
| **TRUST — conflicting/stale claims or unsupported mechanism** | [Source trust policy](skills/mannjal-program-builder/references/source-trust-policy.md) | [Source provenance](sources/odyssey/PROVENANCE.json), [Dash capture](sources/dash-mcp/CAPTURE.json), relevant source and target read-only guidance. |
| **DISCOVERY — which configuration/tool solves the outcome** | [Family summaries](sources/dash-mcp/families.json), `summaries` | [Usage](sources/dash-mcp/usage.json), `family_selection`, `minimal_input_workflow`, `ingestion_truth`; [catalog](sources/dash-mcp/catalog.json) then live search for the selected tool's exact schema. |
| **FIELDS — core/custom fields, nested entities, storage/mapping paths** | [Entity/path model](skills/mannjal-program-builder/references/entity-and-path-model.md) | Search the exact entity/field in [schema](sources/odyssey/master_schema.json); inspect only that entity and required associations. [Mapping candidates](sources/odyssey/mapping%20fields.ex) are candidates requiring target verification. |
| **UDC — intake fields, forms, stages, tasks, assignments** | [UDC spec](sources/dash-mcp/spec-udc.json), `syntax` and relevant `possible_values`; [UDC standard](skills/mannjal-program-builder/references/udc-standard.md) | [UDC format](sources/dash-mcp/format-udc.json); [UDC examples](sources/dash-mcp/examples-udc.json), selected `results` item. For less typing/readiness see experience guide §3. |
| **RBAC — who sees/edits/approves which work** | [Role spec](sources/dash-mcp/spec-role.json), `syntax`; [RBAC standard](skills/mannjal-program-builder/references/rbac-standard.md) | [Role format](sources/dash-mcp/format-role.json), [role examples](sources/dash-mcp/examples-role.json), owning UI/source and allowed/forbidden-actor tests. |
| **CAM — extraction, reconciliation, underwriting workbook** | [CAM standard](skills/mannjal-program-builder/references/cam-standard.md) and project template | Exact schema entities/mapping fields, [action contract](sources/dash-mcp/spec-action.json), [template standard](skills/mannjal-program-builder/references/template-standard.md). Load integration evidence only if extraction uses it. |
| **BRE — policy rules, checks, calculations, stage readiness** | [BRE standard](skills/mannjal-program-builder/references/bre-standard.md); [action spec](sources/dash-mcp/spec-action.json), `bindings`, `syntax.check`, `syntax.movement` | [Action format](sources/dash-mcp/format-action.json), selected [action example](sources/dash-mcp/examples-action.json). Client policy and decision authority come from project evidence. |
| **SUMMARY — clear application/task review view** | [Action spec](sources/dash-mcp/spec-action.json), summary-related `syntax`; experience guide §4 | [Summary visualization catalog](sources/dash-mcp/summary-visualizations.json), `selection` then exactly the chosen helper in `visualizations`, its input shape and failures. These are 24 action helpers, not the dashboard catalog. |
| **EVENT — automatically create/reconcile work after changes** | [Event spec](sources/dash-mcp/spec-event.json), `syntax`, `possible_values` | [Event format](sources/dash-mcp/format-event.json), [event examples](sources/dash-mcp/examples-event.json); inspect exact emitting caller read-only and test duplicates/corrections. |
| **WORKFLOW — select product orchestration and source shape** | [Workflow overview](sources/dash-mcp/workflow-overview.json), `topic_selection`; [workflow source](sources/dash-mcp/workflow-source.json), `callbacks`, `rules` | [Workflow spec](sources/dash-mcp/spec-workflow.json), [format](sources/dash-mcp/format-workflow.json), selected [examples](sources/dash-mcp/examples-workflow.json). Choose the topic rows below instead of all eight topics. |
| **DAG — parallel work, dependencies, eligibility, idempotency** | [DAG contract](sources/dash-mcp/workflow-dag.json), `execution`, `run_conditions`, `returns` | Workflow source's callback shapes; selected workflow example. Failed dependencies satisfy depends_on: explicit success eligibility matters. |
| **WAIT — human forms, messages, scheduled continuation** | [Workflow interactions](sources/dash-mcp/workflow-interactions.json), selected `form_wait`, `message_wait` or `scheduled_wakeup` | [Workflow components](sources/dash-mcp/workflow-components.json), `form_save_relay`, `authorization`, component assigns. Inspect host source when embedding/control is needed. |
| **RUN — start, inspect, pause, resume, cancel and recovery** | [Workflow lifecycle](sources/dash-mcp/workflow-lifecycle.json), `identity`, `rules`, `statuses`, `tools` | [Workflow verification](sources/dash-mcp/workflow-verification.json), `runtime_sequence`; request exact live schemas for the selected operation. |
| **INTEGRATION — KYC/KYB/bureau/banking/e-sign/service calls** | Search [integration index](sources/dash-mcp/INTEGRATIONS.md) for the desired provider/module | Open exactly its linked `api-*.json`, selected function's inputs/outputs/typespec. Read [workflow integrations](sources/dash-mcp/workflow-integrations.json) only when used in workflows. Null documentation remains a gap. |
| **FILES — evidence upload/download, attachment metadata** | [File handling](sources/dash-mcp/file-handling.json), exact selected `functions` item and `attachment_metadata` | Workflow `attachments`/return-delta contract or chosen provider file API. Confirm token lifetime/access and cleanup; don't load every provider. |
| **BULK — environment form/file/API automation and repair queue** | [MetaFlow spec](sources/dash-mcp/spec-meta_flow.json), `syntax`, `possible_values` | [MetaFlow format](sources/dash-mcp/format-meta_flow.json), selected [examples](sources/dash-mcp/examples-meta_flow.json), selected workflow topics and target run-debug schema. `execution_steps` alone does not execute steps. |
| **TIME — reminders, periodic checks, follow-up work** | [Cron spec](sources/dash-mcp/spec-cron.json), `syntax`, UTC schedule | [Cron format](sources/dash-mcp/format-cron.json), [cron example](sources/dash-mcp/examples-cron.json), exact source helpers and tests for timezone/duplicates. |
| **FOS — field-facing environment configuration** | [FOS spec](sources/dash-mcp/spec-fos.json), [FOS format](sources/dash-mcp/format-fos.json) | Selected [FOS example](sources/dash-mcp/examples-fos.json), owning device/runtime source. FOS content is not server-executed Elixir. |
| **EXPORT — lender documents, templates, handoff packs** | [Export spec](sources/dash-mcp/spec-export_template.json), [template standard](skills/mannjal-program-builder/references/template-standard.md) | [Export format](sources/dash-mcp/format-export_template.json), selected [example](sources/dash-mcp/examples-export_template.json), exact mapping evidence and output render/reopen tests. |
| **DASHBOARD — workload/portfolio view, queries and filters** | [Dashboard format](sources/dash-mcp/dashboard-format.json), selected `card_types`, `query_keys`, `filter_types`, `viewer_variables`, `limits` | [Dashboard spec](sources/dash-mcp/spec-dashboard.json); search [query schema](sources/dash-mcp/queryable-tables.json) for required tables only. Then exact live query/authorization validation. |
| **CHART — choose a dashboard visualization** | Dashboard format's `chart_guidance` and the chosen `chart_catalog` entry | Extract the matching card/query from [synthetic gallery](sources/dash-mcp/dashboard-gallery.json) or [dashboard example](sources/dash-mcp/examples-dashboard.json). Do not load all 91 chart examples. |
| **TEST — verify a complete operator journey** | [Application testing](sources/dash-mcp/application-testing.json), `instructions`, `actor`, `excluded` | [Integration fixtures](skills/mannjal-program-builder/references/integration-test-fixtures.md), workflow verification if applicable; actual UI review for readability/navigation. API tests do not prove visual usability. |
| **LESSON — reuse a proven pattern or avoid a known failure** | Search [approved patterns](skills/mannjal-program-builder/references/approved-patterns.md) and [known failures](skills/mannjal-program-builder/references/known-failures.md) by mechanism | Relevant portions of [Gold lessons](skills/mannjal-program-builder/references/lessons-from-gold-loan.md), [ACPL lessons](skills/mannjal-program-builder/references/lessons-from-acpl.md) or [KV SBL lessons](skills/mannjal-program-builder/references/lessons-from-kv-sbl.md) or [DA lessons](skills/mannjal-program-builder/references/lessons-from-da-program.md) (bulk MetaFlow intake, born-in-stage records, decision cockpits, grouped parent previews). Preserve client/product scope; don't import their policy. |

## Coverage of the 198 Dash documents

The task table routes all groups without listing 142 APIs in this small file:
44 base documentation responses; 142 exact API contracts through INTEGRATIONS;
ten family example-search responses; one synthetic gallery; one query schema.
Each of those 198 responses has its exact call, arguments and hash recorded in
CAPTURE. The catalog/tool-schema files are supporting discovery exports.
Search only the needed provider index if INTEGRATIONS does not resolve the
question. Capture metadata is for provenance checks; it is not a required
context load for every task. Broader source/capability evidence can be inspected
when an idea exceeds these documented contracts; this map does not declare
undocumented features impossible or documented features target-verified.

## Example of a focused, creative design

For 'make the LAP reviewer journey easier', start with UX and the project's real
review tasks. If the chosen concept is parallel legal/valuation review with a
single readiness view, load DAG + RBAC + SUMMARY; add WAIT only for a waiting
form and EVENT only for the selected trigger. Cite those contracts and specify
what the reviewer sees, can act on, and sees when a specialist rejects or times
out. Load an integration API only if this design actually uses it. Then prove
the chosen journey in the target environment.
