# Dash capability and operator experience guide

Read this at the start of program/workflow design or experience improvements.
Use it with `platform-capability-playbook.md`, the product's requirements and
`../../../sources/dash-mcp/README.md`. Applies to Gold, LAP, SBL, UBL and other
products; product-specific policy, approvals and data stay in the project.

This guide synthesizes captured Dash MCP contracts. Its experience patterns are
design proposals, not claims that a target program already implements them.
Exact contracts, examples and constraints remain in the linked JSON documents.
The knowledge folder provides persistent cross-model context; it does not alter
a model's trained weights or guarantee it has read every file in advance.

## 1. Start with the user's job

Describe each actual actor's first task, evidence needed, next decision,
permitted action and next owner. Include customers, field staff, operations,
reviewers, specialists and approvers only when relevant. Ask where they repeat
entry, hunt for evidence, wait without a reason, switch screens, lose a query's
context or cannot recover from a failure. Observe the current journey when
available; do not assume more charts or automation improves it.

For each proposed improvement record:

| User pain | Trigger and owner | Evidence and next action | Dash mechanism | Failure/recovery | Proof and benefit |
| --- | --- | --- | --- | --- | --- |
| Concrete observable problem | Exact initiating condition and responsible actor | What appears together; what the actor can do | Contract-linked configuration surfaces | Missing data, rejection, retries and ownership | Target test plus fewer steps, less re-entry or shorter wait |

Offer two or three coherent designs when asked for ambitious work: an immediate
in-context improvement, a composed workflow improvement and a broader operating
model if warranted. Recommend based on effort, uncertainty and user benefit.
A capability may be considered and rejected; do not activate everything.

## 2. Capability inventory and boundaries

| Surface | Documented mechanism | User benefit and limit | Contract |
| --- | --- | --- | --- |
| Intake and forms | UDF definitions, UDL layouts/associations/options, ordered stages and tasks | A focused form and clear next task; schema names and supported types must match. UDS is pass-through with no active consumer/closed grammar. | [UDC spec](../../../sources/dash-mcp/spec-udc.json), [format](../../../sources/dash-mcp/format-udc.json) |
| Role access | Complete stage-keyed application/summary/action permission map | Each actor sees and performs the relevant work; permission strings belong to their owning UI/context, not one universal enum. | [Role spec](../../../sources/dash-mcp/spec-role.json), [format](../../../sources/dash-mcp/format-role.json) |
| Checks and insights | Stage/task calculations, passed/failed/warning checks, table/list/visualization summaries, movement | Put readiness, reasons and evidence at the decision point. Upload stores source; it does not execute the business behavior. | [Action spec](../../../sources/dash-mcp/spec-action.json), [format](../../../sources/dash-mcp/format-action.json) |
| Event-driven work | Exact emitted event names, create/update item context, event-origin tasks | Work appears after the real trigger, without searching; verify event wiring and deduplication. | [Event spec](../../../sources/dash-mcp/spec-event.json), [examples](../../../sources/dash-mcp/examples-event.json) |
| Product workflow | Encoded DAG configuration, eligibility, durable messages, waiting forms, attachments, run controls | Coordinate parallel work and waiting steps; dependencies and persisted IDs require explicit design. | [Overview](../../../sources/dash-mcp/workflow-overview.json), all eight `workflow-*.json` topics |
| Scheduled work | UTC cron with attached Elixir scripts | Follow up on time-based needs; timezone, ownership, duplicate effects and late execution matter. | [Cron spec](../../../sources/dash-mcp/spec-cron.json), [format](../../../sources/dash-mcp/format-cron.json) |
| Environment automation | MetaFlow inputs, run roles, handlers and executable workflow_config | Form/file/API intake and reusable operations; execution_steps is JSON-safe passthrough, not an executor schema. | [MetaFlow spec](../../../sources/dash-mcp/spec-meta_flow.json), [examples](../../../sources/dash-mcp/examples-meta_flow.json) |
| Field configuration | One environment-delivered FOS configuration file | Candidate field experience; FOS content is delivered configuration, not server-executed Elixir. Confirm device/runtime support. | [FOS format](../../../sources/dash-mcp/format-fos.json) |
| Documents | Product export template files and attachment utilities | Give the next actor a prepared evidence pack; actually download, render and compare output. | [Export format](../../../sources/dash-mcp/format-export_template.json), [file handling](../../../sources/dash-mcp/file-handling.json) |
| Operations dashboard | Portable JSON queries, cards, filters and visualizations with viewer variables | An actionable workload view; viewer-scoped filters are not a substitute for proven authorization. | [Dashboard format](../../../sources/dash-mcp/dashboard-format.json), [query schema](../../../sources/dash-mcp/queryable-tables.json) |
| External services | 142 module contracts across nine providers | Less re-entry and integrated evidence; do not infer undocumented payloads, enablement or outcome. | [All modules](../../../sources/dash-mcp/INTEGRATIONS.md), [discovery](../../../sources/dash-mcp/integrations-overview.json) |

Save-time validation, query/message flows, cross-instance copying, AI extraction,
notifications and ledger/archive behavior also appear in the broader capability
playbook and source. Do not assume an MCP authoring tool or exact UI hook exists
for each: inspect the owning source/runtime. In particular the captured
application-testing API excludes creating queries/messages and borrower records.
An unavailable testing route does not imply the browser has no such feature.

## 3. Intake that reduces effort

Prefer existing core fields before adding UDFs. Group inputs by the operator's
real task, choose understandable labels and expose optional sections only when
the actual renderer supports that interaction. Preserve populated values on
correction. Distinguish required evidence from useful supplementary documents.
Use mapped/provider-derived values as reviewable suggestions when appropriate;
show their source and unresolved discrepancies before consequential decisions.

UDC contracts: tasks accept exactly 8, 9 or 10 ordered values; maker is required,
checker optional, only the first two assignment entries are read. Mandatory
task stubs end in `**`. Dependencies reference same-stage task stubs; ingestion
does not reject missing stubs. Do not treat accepted source as a complete
semantic validator. UDF and UDL types differ. `map` renders no input; unknown
primitive types can fall back to text; UDL field names must exist in the form.
Application list columns/filters have an allowlist; current_stage is added but
has no filter. Check these before promising arbitrary list customizations.
Use companies, partnership_firms and sole_proprietorships rather than legacy
borrower layouts. See [UDC contract](../../../sources/dash-mcp/spec-udc.json).

## 4. Decision views that are useful and visually clear

At a review point show: readiness, the few important facts, checks with plain
reasons, missing evidence, unresolved exceptions, owner and permitted next
step. Keep source documents and corrected values close to the relevant check.
For a failure, state what happened, what is affected and what the user can do.
A provider outage, incomplete data and a lender policy failure are different
states; do not collapse all three into a red 'failed' decision.

Dash has two distinct visualization contracts:

- Action summaries offer 24 fixed helpers. Use metrics for one headline,
  bar/range charts for comparisons, trends for change, waterfalls for a numeric
  bridge, timelines for dated activity and milestones for readiness. Helpers
  infer fields from header rows; never pass dashboard x/y/card configuration.
  Normalize nil/empty collections and supply numeric measures and valid dates.
  [All helpers and input shapes](../../../sources/dash-mcp/summary-visualizations.json).
- Dashboards offer 91 chart types plus query/text/link/heading cards, filters,
  viewer variables and data policies. Choose according to the user's question,
  not novelty. A backlog view often needs an exact table, age distribution and
  clear links more than a complex network plot. Some types sample, aggregate,
  truncate or reject excess data; make the actual representation clear.
  [Full chart contracts](../../../sources/dash-mcp/dashboard-format.json),
  [synthetic gallery](../../../sources/dash-mcp/dashboard-gallery.json).

Keep exact thresholds, decisions and exceptions in text/tables alongside
charts. Use labels, units, time basis and explanatory empty states. Never
communicate status only by color. Confirm readability, long labels, number
formats and interaction on the actual target UI and device. Do not claim a
visual or navigation feature is configurable until its renderer supports it.
Dashboard snapshot limits are 50 filters, 100 queries, 100 cards, 25 table
rows per page, 5,000,000 package bytes and 100,000 statement bytes; they are
specific dashboard limits, not universal Dash platform capacity claims.

## 5. Workflow execution and recovery

A DAG is not a list executed in source order: all eligible steps can start
concurrently. Every dependency must name a stable defined ID. A failed
predecessor satisfies depends_on; use eligibility when successful completion
is required. Configuration runs on every executor pass. Keep step/workflow IDs
stable and protect external effects with idempotency and persisted state.
Use the current DAG executor, not its compatibility wrapper for new source.
[Exact DAG rules](../../../sources/dash-mcp/workflow-dag.json).

Waiting forms receive workflow inputs, results, current user, saved item and
context; execution callbacks receive inputs, results, message and context.
Persist only JSON-safe string-keyed state; pass record IDs and reload current
records on execution. A continuation message must identify its exact step_id.
Scheduled wakeups require the message to be persisted before returning wait.
Return attachment metadata as a separate delta, never binary files or secrets
in ordinary results. [Source](../../../sources/dash-mcp/workflow-source.json),
[interactions](../../../sources/dash-mcp/workflow-interactions.json).

UI components display/control runs; they do not execute the DAG. WorkflowComponent
can resolve/create a logical run and expose Start/Pause/Resume/Cancel. A concrete
run can use DagExecutorComponent for DAG/waiting form state. The host must
provide actual authorization: component defaults allow actions. The form-save
relay is essential; otherwise the record can save without resuming the waiting
step. This can look successful to the user while silently stalling the journey.
[Component contract](../../../sources/dash-mcp/workflow-components.json).

Show not_started/in_progress/waiting/paused/failed/completed/cancelled in useful
language. Identify what a waiting state is waiting for and who owns it. run_stub
is a logical caller key, not a database uniqueness guarantee. Pending messages
remain durable while paused. Test pause, resume, cancel, duplicates and stale
callbacks, and preserve the audit trail on controlled recovery.
[Lifecycle](../../../sources/dash-mcp/workflow-lifecycle.json).

## 6. Integration evidence and documents

Providers captured: Allcloud, Decentro, Digitap, Equifax, Protean, Samfin,
Scoreme, Signzy and TransUnion. The complete module/function index is
[INTEGRATIONS.md](../../../sources/dash-mcp/INTEGRATIONS.md). Read a selected
module's actual inputs/results/typespec, error behavior and credential mapping
before proposing a particular invocation. null/undocumented details remain
unresolved. A module name is a discovery lead, not a complete provider contract.
Confirm configuration, consent, cost/side effects and target credentials without
copying secret values into shared knowledge or project artifacts.

Design around async delivery where supported: explicit pending status, owner,
correlation identifiers, safe retry, callback deduplication and review of
mismatches. Retain permissible provenance and changed values; do not silently
turn a provider response or model extraction into lender approval.
File utilities can download, encrypt, upload and produce attachment metadata;
tokenized access URLs are not permanent public links. Metadata belongs in the
attachment delta. DocumentConverter's captured function list is empty: inspect
source/runtime before assuming an available conversion call.
[Files and attachment contracts](../../../sources/dash-mcp/file-handling.json).

## 7. Experience patterns to evaluate creatively

These are compositional proposals. Select only those that solve the program's
observed problem and verify each mechanism in its target environment.

| Pattern | What the user experiences | Candidate composition | Essential proof |
| --- | --- | --- | --- |
| Guided readiness | 'These three items remain; this one is mine' with evidence and permitted correction | UDC tasks + action checks/summaries + roles | Missing/completed/corrected evidence updates and forbidden edits denied |
| Parallel specialist review | Credit/legal/valuation work begins together when prerequisites pass | DAG eligibility + role-scoped tasks + consolidated summary | Failed dependencies do not advance, right owners and current evidence |
| Exception resolution desk | Rule, evidence, reason, selected approver and decision together | BRE signal + deviation record + event task + role + summary | Raise/approve/reject/correct/retry without duplicate or unowned work |
| Context-preserving rework | Exact correction request with old/new values and return to reviewer | Supported query path + event/workflow wait + review summary | Real query wiring, correct return owner, history retained |
| Async verification station | Clear pending state, returned evidence beside form and controlled retry | Provider API + waiting workflow + attachments + human review | Timeout/duplicate callback/mismatch/rejection leave understandable state |
| Prepared handoff | A focused export pack with readiness and missing items before transfer | Export template + summaries + files + access control | Open/render output, accurate fields, intended recipient and denied export |
| Bulk repair queue | Valid records finish; bad records show specific correction and selective retry | MetaFlow inputs/workflow + independent results + dashboard | Mixed outcomes, no duplicates on retry, accurate file-to-case mapping |
| Workload command view | What needs attention, why, age, owner and a useful next destination | Viewer-scoped queries + table/metrics/age visualization + links | Scope on both query and destination, freshness and empty states |
| Post-disbursal watchlist | Follow-up appears only when a genuine condition is due | Record events + UTC cron + owner task + dashboard | Timezone, late execution, duplicates and closure tested |
| Controlled lender routing | Candidate lender fit and a preview of allowed submission data | Target eligibility + supported copy route + lender-specific workflow | Receiving scope, separate lender decisions, allowed payload and audit |

| One-run bulk intake | Upload once; children appear already screened, documented and in their working stage; the parent moves on when the run is clean | MetaFlow DAG + create_case born in stage 2 + `Runner.run` + parent move | 3-row then full run; no record ever visible in stage 1; dirty run leaves parent for correction |
| Decision cockpit task | Summary, terms checklist with coloured badges and reasons, documents, then the editable prefilled decision | Task action: `["table", ...]` blocks + `table_form` (Ardent review layout) | Renders on a newly created record; checklist equals the stored screening; completion gate downstream |
| Grouped parent preview with links | Approved / soft / hard groups with reasons; one click opens the child | Task action + Insights section reading children live + `button_link` | Counts and totals equal the children; link opens across products for a permitted role |

Proven compositions and runtime facts for these three patterns, with evidence,
are in [lessons-from-da-program.md](lessons-from-da-program.md).

A product lens changes the emphasis, not platform authority: Gold may prioritize
assay/collateral reconciliation; LAP legal/valuation dependencies; SBL business
and cash-flow evidence; UBL available underwriting evidence and exceptions.
These are prompts for discovering real requirements, never reusable thresholds
or proof that a particular product needs those steps.

## 8. Build and prove the complete journey

Use the latest usage instructions and focused family examples. Read current
configuration before an authorized write and preserve expected_updated_at where
required. Dash ingestion evaluates some families and merely stores others.
There is no generic post-write verification tool; dashboard has its own explicit
validator. Runtime business testing and visual review remain distinct from
successful ingestion. [Authoring workflow](../../../sources/dash-mcp/usage.json).

For each selected experience specify: source fields, trigger, actor permissions,
side effects, persisted outcome, next owner, failure handling, evidence and
acceptance test. Trace the actual happy path plus missing data, unauthorized
actor, rejection, correction, duplicate delivery, retry and asynchronous failure
where relevant. Use controlled target records, not production changes without
authorization. Testing APIs invoke browser LiveComponent logic but do not prove
visual usability. Use actual UI review for that. Existing actors and distinct
maker/checker users are required; do not write task status directly.
[Application testing](../../../sources/dash-mcp/application-testing.json),
[workflow verification](../../../sources/dash-mcp/workflow-verification.json).

After data changes rerun relevant actions and poll checks/summaries for updated
values/timestamps. Diagnose reproduced errors with correlated logs, without
exporting client logs into reusable knowledge. Record exact environment,
source version and observed result in the project's STATUS/traceability files.
Measure user effort: repeated fields, page hops, time to decision, unowned
exceptions, recovery steps and handoff mistakes. A program is not ready merely
because its configuration uploaded or a screenshot looks polished.

## 9. Completeness and refresh discipline

The capture contains all ten advertised family specs, all nine non-dashboard
formats, all eight workflow guidance topics, all nine provider indexes and
contracts for all 142 modules returned by those indexes, 24 summary helpers,
91 dashboard chart types, a gallery, query schema, file helpers and testing
guidance. It includes 31 focused search examples; search cannot prove the
absence of additional examples or undocumented capabilities.

The complete source backup and capability original supply additional evidence.
For a new idea, search the live MCP catalog, request exact schemas, inspect the
owning source read-only, and record remaining gaps. Do not assert 'everything
is known' where contracts are undocumented or deployment-specific. Refresh
captured docs when the deployment changes, then update this synthesis when a
change alters design possibilities or constraints. Keep facts linked to their
source, proposals labelled as proposals and target proof attached to delivered
features. Shared knowledge edits from either model are visible to the other on
its next read; STATUS carries project progress between sessions.
