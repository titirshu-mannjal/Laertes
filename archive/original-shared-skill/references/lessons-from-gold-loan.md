# Proven Lessons from the Gold Loan Co-Lending Build

Use this reference for gold loans, co-lending handoffs, deviation workflows,
consolidated review actions, and spreadsheet exports. It records lessons from
the completed Gold Loan program reviewed on 2026-09-23. Reuse the engineering
method; do not copy its business configuration into UBL, SBL, LAP, or another
gold-loan program without equivalent policy and runtime evidence.

## Evidence boundary

The completed program provides program-specific evidence for:

- five stages, including Application Creation;
- two lowercase roles, `originator` and `lender`;
- originator maker-only assignments through appraisal and sanction, followed
  by lender maker/checker assignments;
- lender approval of deviations raised by either role;
- a score-below-600 demo deviation and mixed non-failing BRE results;
- the exact Gold Loan policy, fields, tasks, templates, and thresholds.

Those facts are not platform defaults. The reusable evidence is the way the
artifacts are coupled, tested, and handed off.

## Read first, then change the contract

Before editing, inventory and read the policy, UDC, every RBAC, CAM workbook,
CAM extraction, mapping registry, BRE, events, templates, traceability, and
approved donor files. Record hashes for read-only donors. Resolve these
contracts before implementation:

| Contract | Must agree |
|---|---|
| Workflow | stage names, task stubs, action labels, actor assignments |
| Identity | role name, filename, UDC actor string, event assignee, permission map |
| Data | core path or UDF label, entity owner, cardinality, type, blank policy |
| Decision | BRE rule, status, persisted summary row, correction/deviation action |
| Template | deployed filename, permission, renderer assigns/helpers, output cells |
| Event | source event, scope marker, approval level, destination stage, assignee, dedupe key |

A rename or movement is incomplete until every consumer is updated and the
old token is absent where it must not remain. Comments, traceability rows, and
permissions are part of this check; stale documentation can falsely certify
an old filename or route.

## Separate capability from workflow responsibility

Global RBAC capability and task assignment answer different questions. A role
may have broad demo access while only another role is assigned a stage task.
Validate them independently:

1. Does each required role have the program-level actions it needs, including
   Create Application and exports when specified?
2. Does each task contain only the approved maker/checker assignments?
3. Can the assignee access the stage where a static or event-created task is
   placed?
4. Does the evaluated role count equal the program specification?

Do not create an extra role to satisfy a generic template. Do not replace
explicit role names with a generic key such as `role_access`. Preserve exact
case; role identifiers are cross-file keys.

## Design stages around ownership and handoff

Keep stage count and grouping driven by the approved operating model. Combine
forms when the same operator completes one business responsibility; separate
them when ownership, review, or timing changes. In a co-lending handoff, place
the receiving lender's first task in a stage the lender can actually access.

The Gold Loan arrangement demonstrated one useful decomposition rule:
initiator, approver, approval level, destination stage, and assignee are five
separate decisions. Never infer one from another.

## Build review actions with native renderer structures

For a consolidated read-only review:

- read persisted entities and associations, not display text from another
  action;
- normalize nil, map, list, atom-keyed, and string-keyed shapes locally;
- build native `table`, `tabs`, `multi`, and supported `text` structures;
- keep table headers and cells plain display values;
- filter empty fields before building rows;
- omit empty sections and show one explicit no-data state when all are empty;
- add a clear section heading above each group of forms or tables;
- test the rendered UI, not the source representation.

Raw strings beginning with words such as `table`, `text`, or concatenated
headers mean the renderer received the wrong shape. A syntactically valid AST
does not prove that the action will render.

## Make validation save behavior executable

A required-field list is useful only when its UDV is passed through every
save path: the primary `action_form`, `on_new`, and `on_edit` module assigns.
For each editable action, test an empty save, a partially filled save, a valid
new record, and a valid edit. This catches forms that display correctly but do
not save or silently bypass validation.

When a large UDC builds quoted AST, parse/evaluate the final generated source
in Dash after every structural edit. Delimiter counts and local scans did not
catch every missing `end` encountered during this build.

## Treat deviations as an end-to-end lifecycle

The reusable deviation model is:

    BRE signal -> persisted summary -> raise/track action -> deviation record
      -> created/updated event -> deduplicated approval task -> approver decision

Validate each edge explicitly.

- Show relevant persisted BRE rows and current deviation records before the
  editable Add Record form, so the initiator need not leave the action.
- Read the actual persisted summary shape. In the completed program it was
  `application.summary -> record.summary.all`; that path remains
  deployment-specific.
- Keep approval level (for example L1/L2/L3) separate from RBAC routing. A
  dropdown label does not create or identify a role.
- Stamp an explicit initiation scope only when the event needs to distinguish
  sources.
- Route the generated task to an accessible stage and the true approver, not
  automatically back to the initiator.
- Use a stable deviation ID in the task stub/dedupe key. Register and test all
  source events required by the lifecycle, commonly create and update.
- Skip task creation for malformed, unresolved, or already resolved records.

Test both originator-raised and lender-raised records, every approval-level
option, create/update events, repeated delivery, approval, denial, and a role
without access to the originator's stage.

## Keep BRE results actionable and demonstrable

Use one stable row shape for every rule. Preserve semantic distinctions among
Pass, Deviation, Incomplete/Hold, Fail, Not Applicable, and Action where the
target renderer supports them. Do not convert missing evidence into a pass or
a zero.

If a missing value can be completed in place, point the row to the exact
target form and verify that the control opens it. Separate business concepts
such as valuation and LTV when the user must review or correct them
independently.

Demo variability belongs in named fixture workbooks, not hidden production
logic. Change non-breach evidence to produce incomplete/hold rows when a demo
needs mixed outcomes. Keep a separate fixture for a real deviation boundary,
and verify that its signal appears in both the BRE summary and the deviation
action. Never weaken a hard policy rule merely to make a demo colorful.

## Map applicants and repeated records by contract

Applicant and co-applicant KYC, bureau, and banking records may share one
action while remaining distinct child records. Preserve applicant identity,
entity ownership, and child cardinality end to end. Do not use a list index as
identity unless the target helper explicitly selects by applicant type and
the index is within that filtered group.

For a bounded spreadsheet layout, document the visible capacity, such as N
applicant columns, M item rows, or K deviation rows. Make the limitation
visible in the template and test zero, one, maximum, and overflow cases.
Totals may cover all records even when detail rows show only a documented
subset.

## Validate XLSX exports in the renderer, not the ZIP container

The most important correction from this build is that all of these can pass
while the export is still broken:

- ZIP and XML integrity;
- a successful LibreOffice reopen;
- balanced EEx delimiters;
- static UDF-label comparison;
- successful template upload.

The failed predecessor passed those checks. The working lender workbook is a
different, full-lifecycle artifact: one `CAM` sheet, 233 rows, 600 cell-level
EEx expressions, explicit bounded sections, defensive association handling,
sensitive-value masking, derived totals, and an `N/A` fallback. Its exact
expressions are Gold Loan-specific; the reusable lesson is to preserve a
target-proven cell-expression style and validate every rendered cell.
Count mapped worksheet cells, not just distinct entries in
`xl/sharedStrings.xml`: this workbook has 600 dynamic cells but only 569
distinct EEx shared strings because some expressions are reused.

The workbook at `Gold Loan Program/Export/Gold_Loan_Lender_Export_Template.xlsx`
maps 17 sections, from application and both applicants through KYC, bureau,
banking, gold, sanction, custody, disbursement, monitoring, deviations, and
lender sign-off. This is an **output** template: its expressions read
`@application` and `@borrowers`; CAM **extraction** reads cells and writes
application data. Do not confuse those directions or copy `@cell` mappings
into the output workbook.

Useful patterns to verify in each target runtime: select applicant by role
before indexing; guard nil and unloaded associations; select fee/record by
meaning rather than position; use the latest nonblank value for repeatable
updates; mask sensitive identifiers; handle money stored as `%{amount: ...}`
separately from direct numerics; format dates and booleans by actual type;
and give bounded item/deviation tables an explicit overflow note. Each
dynamic cell has its own fallback, but `N/A` is a deliberate display policy,
not a universal default.

Before writing a new mapping, read [mapping fields.ex](mapping%20fields.ex)
for candidate paths and idioms, then check the authoritative schema, exact
UDC/UDF labels, template coordinates, assigns/helpers, cardinality, and
renderer. This reference is a scratch catalogue, not executable or
production-approved code: it contains a plural `:loan_requirements` path
where the controlled schema uses singular `loan_requirement`, inconsistent
co-applicant indices, duplicated snippets, and incomplete/malformed
expressions. The earlier failure was treating plausible expressions plus
structural workbook checks as proof; only a real render/download with
sentinel values establishes a working export.

Required export gate:

1. Verify the OOXML package and workbook layout.
2. Inventory every dynamic cell and map it to a source path, transformation,
   cardinality rule, and blank policy.
3. Confirm every assign/helper in the target Dash renderer.
4. Upload the exact deployment filename and verify the matching permission.
5. Use a fresh representative application to run the real export action.
6. Download the generated file, reopen it, and compare sentinel values in
   every section, including repeated records and calculations.
7. Repeat with missing optional data, nil/not-loaded associations, and maximum
   supported repeated records.

Until steps 5 and 6 pass, report only structural validation or system
acceptance. Do not say the template is fixed, functional, or production
validated. Do not rewrite OOXML internals or condense working expressions
merely to make the file smaller.

## Minimum secured/co-lending regression set

- exact stage names and task assignment partition;
- exact role count, lowercase identifiers, role parity/differences, and Create
  Application access;
- empty/valid saves for every editable action;
- read-only summary with sparse, complete, and multiple-record applications;
- CAM extraction for applicant and co-applicant identity and child records;
- BRE pass, incomplete/hold, deviation, and hard-fail boundaries;
- deviation visibility, initiation by every permitted role, event routing,
  dedupe, and lender/approver decision;
- assay/document export and XLSX export through the actual Dash download path;
- exact output values, dates, amounts, booleans, masked identifiers, and
  repeated-record limits;
- fresh application after configuration upload so stale action snapshots do
  not hide changes.

## Release language

Keep static evidence, Dash acceptance, and semantic runtime evidence separate.
User confirmation that a final artifact works is useful program evidence, but
future builds must reproduce the actual render/download test in their target
environment. Never promote the Gold Loan business choices to a shared pattern
solely because this program is complete.
