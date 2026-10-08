# Capability check: can Dash do what this build asks?

Read: `Mannjal-Knowledge/sources/system-capabilities/` (Mannjal Platform Tech Stack & Key Capabilities, 31 Aug 2026, sections 2.1-2.15, 3, 4) and `sources/dash-mcp/` (spec-udc, spec-role, spec-action, spec-event, spec-meta_flow, workflow-source, workflow-dag, dashboard-format, usage, application-testing, queryable-tables, file-handling).
Verdicts: **DOCUMENTED** (a capability or contract states it), **PRECEDENT** (a production config does it), **PROVE** (nothing here shows it; needs a spike on a Dash instance), **GAP** (not built or not possible with what is captured). A capability statement is not proof that this configuration works.

| # | What the build relies on | Evidence | Verdict |
|---|---|---|---|
| 1 | Two products, stages, tasks with owners, maker-checker | Doc 2.1, 2.5; spec-udc | DOCUMENTED. Same user cannot approve own task: doc 2.5 states it; test in S1 |
| 2 | Role maps per stage, task assignment grants | doc 2.4; spec-role (`ASSIGN_TASK`) | DOCUMENTED. Different map per stage, read-only entries and form-write entries: no production precedent, **PROVE (S0)** |
| 3 | BRE actions on a stage, checks and summary tables | doc 2.3; spec-action; application-testing (actions run on stage entry, rerun on data change) | DOCUMENTED. Reading entities or tasks inside an action, and `check(..., failure_reason:, next_step:)`: **PROVE (S2)** |
| 4 | Save-time validation (UTR required) | doc 2.3a; Muthoot payment form | PRECEDENT; UDV behaviour PROVE (P-13) |
| 5 | Bulk creation of applications with documents in one run | doc 2.10 (MetaFlows: zip of documents for multiple borrowers creates each application) | DOCUMENTED; CSV extractor and zip/uploader calls have PRECEDENT; two file inputs in one form **PROVE** |
| 6 | Large document ZIP | doc 2.1 (tested to 200 MB per file); usage (HTTP limit 200 MB) | DOCUMENTED; confirm in P-04 |
| 7 | MetaFlow changing an existing application (status, udfd, attachments) and reading tasks | No MetaFlow-level contract. Workflow precedent only (Sarvam) | **PROVE (S4)**. The program map flags the same risk |
| 8 | Approval tasks created by a MetaFlow for an exact list | Events create tasks (doc 2.6; Ardent event). A MetaFlow doing it: none | **PROVE (S4b)**. A native alternative exists: an event that creates the task |
| 9 | Files attached to a Deal from a MetaFlow (LMS CSV) | file-handling (`upload_content_attachment`) | DOCUMENTED; **PROVE (S5)**. Export templates work on one application only, so a pool-level CSV cannot use them |
| 10 | Dashboards | doc 2.7; dashboard-format | DOCUMENTED. Filters, variables and table cards: entry shapes are not in the captured docs, **GAP** until read from the live MCP |
| 11 | Queries between analyst and originator | doc 2.5; `queries write` precedent | DOCUMENTED; originator closing a query **PROVE (S6)** |
| 12 | Originator users inside the lender's instance, scoped by branch | doc 2.4 and 4 describe a separate portal per originator and lender with sharing under program logic | **Differs from the capability model.** Branch scoping is PROVE (P-11). Decide: originator in the lender instance, or in its own instance with synced data |
| 13 | Audit of MetaFlow runs, exports, task decisions | doc 2.12 | DOCUMENTED |
| 14 | Reminders, SLA escalation, scheduled reports | doc 2.5, 2.7 | DOCUMENTED, **not configured** here |
| 15 | DA Originator product (data capture, Halo, base validation OA1) | doc 2.15 (Halo), 2.11 | Possible in principle; **not built**: forms F1-F10 and rules R01-R22 are not specified |

Conclusion: nothing the build asks for is documented as impossible. Rows 2, 3, 5 (two inputs), 7, 8, 9, 11 and 12 are unproven and decide whether MF1, MF2 and the roles work as written; rows 10 and 15 are open gaps.

## Second pass: the `sources/dash-mcp` folder (8 Oct 2026)
Read: `catalog.json` (15 categories of MCP tools), `families.json`, `spec-*`, `format-*`, `examples-*`, `workflow-*`, `summary-visualizations.json`, `file-handling.json`, `application-testing.json`, `usage.json`, `queryable-tables.json`, `INTEGRATIONS.md` (142 integration modules).

**Backed by this folder**
- `func_check` / `func_summary` and `summary/4` (spec-action); the 24 summary helpers including `funnel_chart`, `metric`, `bar_chart` (summary-visualizations).
- `ensure_event_task_from_config/3` and event dispatch (spec-event); `upload_content_attachment/3` takes (binary content, client_name, optional content_type), the order MF2 uses (file-handling).
- UDC, role, MetaFlow and DAG contracts; dashboard format and limits; queryable tables.
- MCP tools to write UDC, roles, actions, events, MetaFlows, workflows, cron, FOS and export templates, and to test applications: create/update application and entities, move stages, trigger and retry events, start workflows, list checks and summaries, run MetaFlows and read their run debug.

**Used by the build but not documented in this folder** (they rest on production precedent in Odyssey, or on the Odyssey authoring skill): `table/3`, `section/4`, the `reference_check` helper (defined inside the B SBL file), `Dash.Applications.list_applications/1`, `get_application!/1`, `get_current_stage/1`, `Dash.Repo.get_by` / `update`, `AssignmentManager.create_task_from_config/4`, `CSVExtractor`, `ZipPackage`, `MaterializedFileUploader`. None is contradicted; none is contract-backed.

**No MCP tool exists for:** creating products, users, user-role bindings, branch access, dashboard access or MetaFlow role bindings (admin UI only, as the plan says). The test tools cannot create queries or messages, so query behaviour is tested in the UI.

**Available but not used (candidates)**
- `describe_dashboard_format` (live): the filter, variable and table-card shapes this folder's copy lacks.
- Native events: create the approval tasks from an event instead of from a MetaFlow (the S4b alternative).
- Product workflows (DAG with form, message and scheduled waits): a place for the per-loan due-diligence flow and the move of loans into it.
- Cron: SLA reminders and unresolved-query digests.
- Action summary charts: the screening funnel as `funnel_chart` and totals as `metric`.
- Integrations: bureau pulls (CRIF, CIBIL via TransUnion, Equifax), bank-account validation, GST, Udyam, eNACH. They need the client's credentials and consent; the Loan DD Pack says buyers pull bureau on every borrower.
- Export templates (XLSX) per application.
