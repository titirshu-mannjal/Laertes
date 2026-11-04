---
name: mannjal-program-builder
description: Design, build, review, validate, and test Mannjal Dash lending programs and user-centered automations. Use automatically for Gold, LAP, SBL, UBL and any other product, including ideas, workflow design and implementation. Use for program workflows, UDC, RBAC, CAM, BRE, events, queries, dashboards, exports, integrations, MetaFlows, traceability, and Dash testing. Combine platform capabilities creatively while verifying the exact target runtime and preserving lender decision authority.
---

# Mannjal Program Builder

Design, build, or review a traceable Mannjal/Dash lending program. Produce
only the requested specification, configuration, validation, and integration
results. Use the program-required role count. Do not use the UDC builder
skill. Do not modify production configuration without explicit authorization.

## Shared knowledge and protected organization repository

Both Claude Code and Codex load this same folder through their personal skill
links. Start with `/home/titirshu/Mannjal-Knowledge/INDEX.md` and
`sources/README.md` there. Use the read-only `sources/odyssey-live` link for
current source inspection, the refreshed `sources/odyssey` copy for recorded
schema/mapping and offline work, `sources/system-capabilities` for capability
originals, and `sources/dash-mcp/README.md` for pulled documentation. Use [SOURCE-MAP.md](../../SOURCE-MAP.md) to select the minimum relevant
documents and sections. Cite the actual source path and heading/JSON key for
capability and implementation claims; record target runtime proof separately. Check provenance and target runtime;
source/docs alone do not prove a live configuration works.

The organization repository `/home/titirshu/odyssey-v2` is protected. Never edit,
create, delete, rename, change permissions, run modifying Git commands, or
change remote organization code through tools. Never attempt to bypass its
protection or request writable access. Work only in the selected program
folder and shared knowledge. Record missing evidence rather than changing
organization source. Protected launches automatically refresh the source backup;
`mannjal-work refresh` also copies evidence into knowledge; they never write back to Odyssey.

## Establish scope and inputs

First identify whether the task is to explore ideas, design, build, review,
validate, test, or release a program. Limit implementation to the requested
scope and its stable prerequisites. For an implementation or release, require:

- policy and product/business requirements;
- client/program constraints and template/output requirements;
- relevant approved production references;
- repository access when source inspection is required;
- Dash MCP/test access when runtime verification is required.

Missing required policy, evidence, approval, or runtime access blocks the
affected implementation or release gate. It does not block useful design
ideas: label unverified mechanisms as proposals with a concrete proof step.

Use `/home/titirshu/Mannjal-Knowledge/sources/odyssey/master_schema.json` as the current authoritative
Odyssey core-schema reference. Check it before adding, relabelling, mapping,
or removing core fields in UDC, UDL, CAM extraction, BRE, or templates. Do not
assume a field is custom merely because it is absent from the ACPL UDF map;
trace inherited Dash layouts separately.

## Design around the operator's next decision

For design and workflow requests, read
[dash-capability-design-guide.md](references/dash-capability-design-guide.md).
Use its MCP-backed capability map and experience patterns to find worthwhile
combinations, then verify exact target contracts and UI behavior.

Before fixing stages and tasks in the program specification, trace the real
journey for each actor: what starts their work, which facts they need, what
they decide or correct, where they currently navigate, and what another actor
needs at handoff. Seek the largest avoidable delay, repeated entry, lost
context, or manual follow-up. Propose a small set of useful combinations of
existing platform capabilities, including at least one broader workflow idea
when the user asks for ambitious design. A good action puts the relevant
evidence, exception, next step, and permitted control together at the moment
of work. A broader design can join field intake, events, parallel review,
queries, SLA follow-up, exports, dashboards, and cross-instance handoff.

Read [platform-capability-playbook.md](references/platform-capability-playbook.md)
for capability-led program design or when combining configurations. The
internal capability document supplies design possibilities, not proof that a
specific helper, integration, or route works in the target Dash instance.
For each selected idea, identify the actor, trigger, source data, persisted
result, permission boundary, failure/retry path, and observable end-to-end
test. Implement only ideas supported by the user's process and target runtime.

## Default to the user-friendly standard

The program owner wants every program to be user friendly and highly
automated: the system does the steps, the user sees everything needed at the
point of decision and makes the decision. Unless the program's policy says
otherwise, design with these defaults and prove each on the target runtime:

- an empty, system-driven first stage (`["Application Creation", []]`);
  MetaFlow-created records are born in their working stage and never moved by
  hand;
- one MetaFlow run does the whole intake (validate, screen, create, attach,
  generate Insights, refresh the parent, move the parent on a clean run);
- decision tasks carry an Ardent-style cockpit: summary table, terms checklist
  with green/amber/red badges and reasons, documents, then the prefilled but
  editable decision; downstream steps require the reviewer's task completion;
- parents show their children grouped by outcome with reasons, and each row
  links to the child record;
- role files use the B SBL layout (see rbac-standard.md).

Read [lessons-from-da-program.md](references/lessons-from-da-program.md) for
the composition, the Dash runtime facts behind it (closure crash, born-in-stage
creation, `Runner.run`, one script per stage, task-action snapshots) and the
debugging habits that made it reliable.

## Treat configuration size correctly

Treat UDC line count as neutral evidence. A large UDC may be structurally
necessary when it contains complete UDF/UDF options, UDL transformations,
UDV validation, nested entity layouts, stages, tasks, encoded actions, and
client/program-specific workflow wiring. Do not shorten, split, or reject a
configuration merely because it is large. Judge it by section completeness,
schema compatibility, traceability, duplicate safety, deterministic
validation, and runtime results. Simplify only when evidence shows
duplication, dead or unreachable configuration, orphan implementation,
unsupported behavior, or a runtime-supported composition boundary.

## Control evidence

Read [source-trust-policy.md](references/source-trust-policy.md) before using
repository or runtime evidence. Classify each material rule, field, path,
label, stage, permission, mapping, helper, and formatting decision as:

- `SHARED SYSTEM PATTERN`;
- `PROGRAM OR CLIENT SPECIFIC`; or
- `UNCERTAIN`.

Use only `APPROVED SHARED PATTERN` entries from
[approved-patterns.md](references/approved-patterns.md) as reusable technical
patterns, and re-check their prerequisites. Treat one client example as
client-specific unless independent evidence promotes it. Record conflicts;
never invent Dash behavior, paths, helpers, enums, entities, labels, or
defaults. Read [known-failures.md](references/known-failures.md) before
reusing fragile code.

For implementation lessons proven during the ACPL build, read
[lessons-from-acpl.md](references/lessons-from-acpl.md). Reuse its engineering
checks, but do not generalize its ACPL business choices to another program
without equivalent policy or runtime evidence.

For secured-business-loan, LAP, or collateral-backed work, also read
[lessons-from-kv-sbl.md](references/lessons-from-kv-sbl.md). It records the
template-first workflow, UDC artifact boundaries, multi-entity coverage,
read-only review-table renderer constraints, required-field wiring checks,
maker/checker/admin separation, and fresh-application regression discipline
proven during the KreditVenture SBL build. Keep its workflow lessons reusable;
do not copy KreditVenture-specific policy values into another client program.

For gold loans, co-lending handoffs, multi-initiator deviation workflows,
read-only consolidated reviews, or XLSX lender exports, also read
[lessons-from-gold-loan.md](references/lessons-from-gold-loan.md). Reuse its
cross-file and runtime-validation lessons. Treat its role names, role count,
stage design, thresholds, fields, and routing decisions as program-specific.

For bulk intake, parent/child (pool, batch, deal) programs, MetaFlow-driven
automation or decision-cockpit task actions, also read
[lessons-from-da-program.md](references/lessons-from-da-program.md). Reuse its
experience patterns and runtime facts (PROVISIONAL: re-prove on the target);
do not copy DA rule IDs, thresholds, stages or roles.

## Load references progressively

For a complete build or release, read [system-model.md](references/system-model.md)
and [program-build-workflow.md](references/program-build-workflow.md). For
design or scoped maintenance, read only the relevant references:

- UDC, UDF/UDL/UDV/UDS, stages, tasks: [udc-standard.md](references/udc-standard.md)
  and [approved-patterns.md](references/approved-patterns.md)
- RBAC: [rbac-standard.md](references/rbac-standard.md)
- CAM and workbook mappings: [cam-standard.md](references/cam-standard.md)
- BRE/actions: [bre-standard.md](references/bre-standard.md)
- templates: [template-standard.md](references/template-standard.md); before
  mapping one, consult [mapping fields.ex](references/mapping%20fields.ex) as
  a candidate-expression catalogue, then verify each candidate against the
  exact schema, template, and target renderer
- entities, applicants, and paths: [entity-and-path-model.md](references/entity-and-path-model.md)
- integration and regression fixtures: [integration-test-fixtures.md](references/integration-test-fixtures.md)
- validation and release: [validation-checklist.md](references/validation-checklist.md)
  and [release-statuses.md](references/release-statuses.md)

For platform-wide opportunity design, read the capability playbook linked
above. For a focused edit, read only the references needed by that edit.

## Enforce the gated build order

For a complete program build or release, follow this order exactly. Design
proposals and scoped maintenance work use only the relevant gates:

`Policy → Program specification → Requirement traceability → UDC → UDC validation → Dash UDC test → RBAC → RBAC validation → Template output definition → CAM mapping registry → CAM extraction → CAM validation → BRE rule registry → BRE implementation → BRE tests → Cross-file validation → Adversarial review → Dash integration test → Regression suite → Release status`

Do not build a downstream component from an unstable upstream definition.
Proceed only when the current gate is `PASS`; a documented non-contract
`WARNING` may proceed. `FAIL`, `BLOCKED`, and `UNCERTAIN` stop the sequence.
When an upstream artifact changes, rerun dependent gates.

## Enforce traceability

Create the requirement matrix before UDC. Assign every material requirement a
stable `REQ-nnn` ID and populate every required field defined in the workflow
reference. Trace every material implementation to a confirmed business
requirement or verified technical/system requirement. Treat unexplained
fields, helpers, defaults, validations, permissions, tests, and copied
patterns as orphan implementations: remove them, add evidence, or mark them
`UNCERTAIN`/`BLOCKED`.

## Run deterministic validation

Run the validators after their upstream gate and always run the cross-file
validator before integration testing:

```text
python3 scripts/validate_udc.py <udc.exs> --format both
python3 scripts/validate_rbac.py <rbac-dir> --expected-count <N> --format both
python3 scripts/validate_cam.py <cam.exs> --mapping <mapping.csv> --template-root <templates> --format both
python3 scripts/validate_bre.py <bre.exs> --udc <udc.exs> --format both
python3 scripts/validate_traceability.py <matrix.csv> --format both
python3 scripts/cross_file_validate.py <program-output> --expected-rbac-count <N> --format both
```

Treat validator errors and non-zero exits as confirmed failures. Treat
warnings as heuristics requiring review. These scripts check structure and
references; they do not prove policy correctness, authorization, extraction
accuracy, or Dash runtime semantics.

Set `<N>` from the approved program specification. The legacy
`--exact-three` flag is valid only when that specification requires exactly
three roles. Always fail on missing, extra, or misnamed roles.

## Use Dash MCP safely

Treat Dash MCP as a verification tool, not an authority for unsupported
business decisions. Use read/describe/search operations first, prefer
test/sandbox operations, and never make production-changing calls without
explicit authorization. After local validators pass, test the program by:

1. loading/testing the configuration;
2. creating a controlled test application and populating fixture data;
3. testing stages, tasks, and actions;
4. running BRE and CAM extraction;
5. triggering applicable events and dynamic tasks;
6. rendering and downloading every configured export;
7. inspecting persisted and downloaded outputs against expected values; and
8. preserving exact failures for regression tests.

Capture inputs, outputs, warnings, environment, and failures. If a required
runtime test cannot run, mark the gate `BLOCKED` or `UNCERTAIN`; do not infer
success.

Before declaring a component complete, perform a focused preflight: compare
source columns to actual workbook values, check exact sheet names, reject
`#REF!` sources, test required and empty submissions, inspect target types,
and confirm that the uploaded Dash record is the intended existing record.

## Adversarial review and release

Before integration testing, review for unsupported assumptions, client leakage,
stage/RBAC/name mismatches, orphan traceability, wrong entity or applicant
index, nil/map/list/cardinality failures, date/amount/boolean formatting,
template quoting/newlines, CAM source mismatches, and BRE inputs without
verified sources. Run regression cases for nil, empty lists, maps,
multiple-record entities, dates, amounts, booleans, and client-specific rules.

Track the release lifecycle exactly as:

`DRAFT → LOCALLY VALIDATED → PROVISIONALLY VALIDATED → SYSTEM ACCEPTED → PRODUCTION VALIDATED`

Keep this lifecycle separate from gate results (`PASS`, `FAIL`, `WARNING`,
`BLOCKED`, `UNCERTAIN`) and pattern scope (`PROGRAM SPECIFIC`, `PROVISIONAL`).
`SYSTEM ACCEPTED` means only that Dash accepted the upload/import. It does not
prove correct value mapping, BRE logic, RBAC behavior, or complete business
requirements. Advance to `PRODUCTION VALIDATED` only with authorized
production evidence confirming those claims. See
[release-statuses.md](references/release-statuses.md).
