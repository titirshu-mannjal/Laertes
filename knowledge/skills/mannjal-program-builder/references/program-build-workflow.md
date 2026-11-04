# Program Build Workflow

This is the mandatory gated sequence for building a Mannjal/Dash lending
program. Do not reorder, skip, or silently combine stages.

## Evidence intake preflight

Before `Policy`, locate and register the strongest available evidence
sources. This is a preflight control and does not change the mandatory build
sequence.

When present, the agent must:

1. locate the authoritative core schema and record its repository/version
   scope;
2. build a core-field registry containing exact paths, labels, types, options,
   entities, relationships, and cardinality;
3. classify each candidate field as `CORE_EXISTING`,
   `CORE_RELABELLED`, `NEW_UDF`, `DERIVED_VALUE`,
   `DUPLICATE_OR_UNNECESSARY`, or `UNCERTAIN`;
4. locate any mapping reference and keep it separate from production truth;
5. build a mapping-reference registry containing source, target,
   transformation, helper, cardinality, and runtime evidence; and
6. stop with `BLOCKED` if a required authoritative schema is unavailable or
   if a required mapping/template source cannot be identified.

For the Odyssey evidence model, the controlled sources are
`/home/titirshu/Mannjal-Knowledge/sources/odyssey/master_schema.json` and
`references/mapping fields.ex` in this skill (an exact knowledge copy of
`/home/titirshu/Mannjal-Knowledge/sources/odyssey/mapping fields.ex`). The latter is a reference
library only and cannot authorize implementation.

## Mandatory traceability model

Create the traceability matrix before building configuration. Assign every
material requirement a stable ID in the form REQ-001, REQ-002, and so on. Do
not reuse an ID for a different requirement; when a requirement changes,
preserve its history and update its status.

### Material requirement

A requirement is material when changing it could change business outcome,
stored data, user-visible behavior, workflow, authorization, template output,
extraction, BRE result, validation, integration behavior, or release safety.
This includes a required field, label used as a UDF key, entity path, stage,
task, action, role permission, template location, conversion, threshold,
default, exception, or test assumption.

Technical implementation details are also material when they determine
accepted runtime shape, evaluation order, nil/list/map handling, helper use,
serialization, or Dash integration behavior.

### Required traceability record

Every matrix row must contain these non-blank fields. Use N/A with a reason
only when a field is genuinely not applicable.

| Field | Required meaning |
|---|---|
| Requirement ID | Stable REQ-nnn identifier |
| Policy/source | Policy, user confirmation, system evidence, or approved reference |
| Business meaning | What outcome or capability the requirement represents |
| Dash field/source | Exact source field, association, UDF, runtime input, or explicit N/A |
| UDC implementation | Exact UDC section, field, UDL, UDS, stage, or N/A |
| Stage | Exact verified stage key or N/A |
| Task | Exact verified task/action owner or N/A |
| RBAC relevance | Role, permission, scope, or explicit N/A |
| Template destination | Exact file/sheet/cell/placeholder or N/A |
| CAM source/path | Exact workbook source and target path or N/A |
| BRE usage | Rule ID, input, output, or explicit N/A |
| Data type | Runtime and business type, including unit where relevant |
| Transformation | Parsing, formatting, normalization, mapping, or none |
| Validation | Deterministic, runtime, or human acceptance check |
| Test case | Named fixture or regression/integration test |
| Status | PASS, FAIL, WARNING, BLOCKED, UNCERTAIN, PROGRAM SPECIFIC, or PROVISIONAL |
| Implementation basis | BUSINESS REQUIREMENT, VERIFIED TECHNICAL REQUIREMENT, or BOTH |
| Implementation evidence | Exact artifact location, code path, runtime result, or source |

The first sixteen fields satisfy the program requirement contract. The last
two fields enforce the anti-overengineering rule: every implementation must
state why it exists and what proves it.

### Implementation-basis rule

Every material implementation must trace to at least one of:

1. a confirmed business requirement, normally an REQ row backed by policy or
   explicit user confirmation; or
2. a verified technical/system requirement, backed by Dash runtime evidence,
   system documentation, or an APPROVED SHARED PATTERN with matching
   prerequisites.

Use BOTH when a technical mechanism implements a business requirement. Do not
use PROGRAM SPECIFIC as a substitute for evidence; it describes scope, not
authority.

An implementation with no basis, no evidence, or only theoretical similarity
is suspicious. Mark it UNCERTAIN or BLOCKED, remove it, or obtain evidence.
Do not keep unexplained fields, helpers, abstractions, defaults, validation,
formatting, permissions, stages, or tests merely because they may be useful.

### Orphan implementation review

During every build and review, inspect the output for material elements that
do not appear in the matrix. Treat these as orphan implementations:

- a field, UDF label, entity path, association, stage, task, action, role,
  permission, template location, helper, conversion, default, threshold, or
  exception with no REQ reference;
- a technical abstraction with no verified system requirement;
- a test that asserts behavior not required by policy or the system contract;
- a copied production pattern whose prerequisites and source evidence are not
  recorded.

Orphan implementations fail the traceability gate. Removing an orphan is the
default correction; add a requirement only when the requirement is real and
evidence-backed. This is the Skill's anti-overengineering control.

### Traceability gate

The matrix is PASS only when every material requirement has a row, every row
has a valid source and basis, every required artifact/test field is populated
or justified as N/A, and every material implementation can be mapped back to
one or more rows. A row marked UNCERTAIN or PROVISIONAL cannot authorize a
downstream implementation.

## Mandatory sequence

Policy
→ Program specification
→ Requirement traceability
→ UDC
→ UDC validation
→ Dash UDC test
→ RBAC
→ RBAC validation
→ Template output definition
→ CAM mapping registry
→ CAM extraction
→ CAM validation
→ BRE rule registry
→ BRE implementation
→ BRE tests
→ Cross-file validation
→ Adversarial review
→ Dash integration test
→ Regression suite
→ Release status

The agent may research downstream concerns early, but may not build or
validate a downstream component from an unstable upstream definition. A
downstream draft is not an approved artifact and must not be used as evidence
for its upstream input.

## Gate states

Use these states for every stage:

- PASS: required inputs are stable, checks succeeded, and the output is
  traceable.
- WARNING: a non-required issue is documented; it must not affect the next
  stage's contract.
- UNCERTAIN: behavior or evidence is unresolved; do not use it as a stable
  input.
- BLOCKED: a required input, test, approval, or runtime result is missing.
- FAIL: a required check found an error.

Proceed only when the current stage is PASS. A WARNING may proceed only when
the warning is explicitly shown to be outside the next stage's contract.
UNCERTAIN, BLOCKED, and FAIL stop the sequence. If an upstream artifact
changes, invalidate and rerun every dependent stage.

## Stage gates

### 1. Policy

Produce a policy ledger containing every business rule, threshold, eligibility
condition, default, exception, label, decision, and required output.

Do not proceed to Program specification until:

- each required policy item has an authoritative source or user confirmation;
- client/program-specific decisions are separated from technical patterns;
- conflicts are recorded rather than reconciled by inference;
- missing policy is marked unresolved and its effect is known.

Read [source-trust-policy.md](source-trust-policy.md) before classifying
evidence.

### 2. Program specification

Convert the stable policy into a program specification covering product,
client, entities, paths, UDFs, stages, tasks, actions, roles, templates,
outputs, cardinality, formatting, and constraints.

For a new or redesigned program, map each actor's next decision and handoff.
Use [platform-capability-playbook.md](platform-capability-playbook.md) to
consider a few higher-impact combinations of program configuration, events,
workflows, dashboards, exports, and integration where they solve a real user
problem. Record the trigger, source data, owner, result, access boundary,
failure path, and end-to-end proof for each selected idea. A documented
platform capability is a candidate until its target runtime and program
prerequisites are verified. Do not add unrequested capabilities to a focused
maintenance change.

Do not proceed to Requirement traceability until:

- the policy ledger is PASS;
- every required entity and association is source-backed;
- stages, tasks, and action responsibilities are named without invented Dash
  behavior;
- selected workflow improvements have a named user problem, owner, measurable
  outcome, and target-runtime proof plan;
- nil, empty-list, multiple-record, date, amount, and boolean requirements
  are explicit;
- unresolved items are isolated and do not define downstream interfaces.

### 3. Requirement traceability

Create the mandatory matrix above. Each requirement must identify its source,
business meaning, Dash field/source, UDC/stage/task, RBAC relevance, template
destination, CAM path, BRE usage, type, transformation, validation, test,
status, implementation basis, and implementation evidence.

Do not proceed to UDC until:

- every mandatory requirement maps to an artifact and acceptance check;
- every proposed reuse points to an approved pattern and prerequisites;
- every program/client-specific rule is identified as such;
- no required row is unsupported, unowned, or mapped only by similarity;
- no material implementation is orphaned or has an unexplained basis.

### 4. UDC

Build the UDC from the stable specification and traceability matrix. Define
only evidenced UDF, UDL, UDS, stages, tasks, and action references. Use
[udc-standard.md](udc-standard.md) and
[approved-patterns.md](approved-patterns.md).

Do not proceed to UDC validation until:

- all required UDC sections and bindings are present;
- every field, type, option, layout path, entity, and stage is traceable;
- every core path has been checked against the controlled core-schema registry;
- every relabelled core field has matching meaning, type, entity, and
  cardinality evidence;
- every new UDF has a requirement or verified technical basis;
- no placeholder, guessed helper, legacy association, or invented enum
  remains in the implementation;
- downstream references are recorded but do not conceal an unstable UDC.

### 5. UDC validation

Run deterministic UDC validation and inspect the evaluated source structure.
Check syntax, top-level sections, UDF descriptors, UDL field shapes, stage
keys, duplicate section merges, and required entity paths.

Do not proceed to Dash UDC test until:

- the validator passes;
- all required warnings are resolved or explicitly shown non-blocking;
- the evaluated output is captured;
- no required field or stage is marked UNCERTAIN.

Static validation cannot prove Dash semantics, so it is necessary but not
sufficient.

### 6. Dash UDC test

Use the available Dash MCP/test environment to ingest or evaluate the UDC and
record the exact result. Verify derived UDF, UDS, UDL, and stages, including
the target entity and runtime stage/task representation.

Do not proceed to RBAC until:

- the Dash UDC test passes for the target product/runtime;
- the exact stage set is confirmed;
- required forms/layouts and UDF types are accepted;
- any runtime discrepancy is resolved, not merely noted;
- the test evidence is saved with environment and version context.

If Dash testing is unavailable, mark the gate BLOCKED. Do not build RBAC
against an untested stage set; a user-approved waiver may permit research only,
not release.

### 7. RBAC

Build the required role files from the stable stage set and program
specification. Create exactly the number of RBAC files required by that
program, with explicit responsibilities; do not add a generic role to satisfy
a donor template. Use
[rbac-standard.md](rbac-standard.md).

Do not proceed to RBAC validation until:

- each role has a documented owner and responsibility;
- every stage key exactly matches the tested UDC stage key;
- action, summary, export, task, application, entity, and child scopes are
  traceable;
- no permission name, inheritance rule, or entity path was invented;
- role separation and least-privilege intent are documented.

### 8. RBAC validation

Run deterministic RBAC and cross-reference checks on the role sources. Check
role count, source evaluation, exact stage keys, permissions, entity paths,
export permissions, and documented responsibilities.

Do not proceed to Template output definition until:

- every required role evaluates successfully and no extra role is present;
- static checks pass;
- every required action/export permission has a verified owner;
- no required authorization behavior is UNCERTAIN;
- negative authorization cases are defined for the later integration test.

Static role evaluation does not prove authorization behavior; record that
runtime test separately.

### 9. Template output definition

Define every required output artifact before writing extraction mappings:
exact filename, extension, owner, purpose, version, output permission,
consumer, required fields, and format.

Do not proceed to CAM mapping registry until:

- each required template exists or is explicitly supplied for creation;
- the exact workbook sheets, document placeholders, or output locations are
  inventoried;
- output owners, permissions, and stage are traceable;
- no template is selected by filename similarity alone;
- template version and deployment path are fixed for the target.

Use [template-standard.md](template-standard.md).

### 10. CAM mapping registry

Create a mapping registry from the stable template definition and UDC/entity
paths. Record source sheet/cell or row range, target entity/field, conversion,
blank policy, cardinality, and evidence for every mapping.

Do not proceed to CAM extraction until:

- every required template output has one explicit mapping or an intentional
  documented blank;
- every coordinate, sheet, field, UDF label, and entity path is verified;
- every mapping is checked against the controlled core-schema and
  mapping-reference registries;
- exact UDF labels, including case and suffixes, match the target UDC;
- schema path mismatches, hardcoded client values, fixed indexes, and
  unverified helpers are marked `PROGRAM SPECIFIC` or `UNCERTAIN`;
- date, amount, percentage, boolean, enum, and quote/newline conversions are
  specified;
- zero, one, and multiple-row behavior is defined;
- no helper or output association is assumed from another client.

### 11. CAM extraction

Implement the CAM action only from the completed mapping registry. Keep
template-specific coordinates and conversions local to the target program.
Use [cam-standard.md](cam-standard.md).

Do not proceed to CAM validation until:

- the action source parses and evaluates;
- every mapping registry entry is implemented or explicitly excluded;
- the exact template filename and extraction attachment are wired;
- the action does not silently use a first applicant or fixed row without
  specification support;
- the rendered output is available for fixture testing.

### 12. CAM validation

Run deterministic CAM checks and fixture extraction. Validate source syntax,
template existence, rendered JSON/document structure, exact coordinates,
conversion behavior, empty cells, malformed values, and row cardinality.

Do not proceed to BRE rule registry until:

- the target template is read successfully;
- extracted values match sentinel fixture values;
- sentinel values prove that referenced workbook cells populate the intended
  target fields, not merely that the upload succeeds;
- zero, one, and multiple-record cases pass;
- missing, blank, quoted, date, amount, boolean, and malformed inputs have
  documented results;
- every CAM output field required by policy is traceable.

Successful upload alone is not CAM validation; semantic value comparison is
required.

### 13. BRE rule registry

Translate the stable policy and validated CAM/application inputs into a BRE
rule registry. Record rule ID, input path, type/unit, formula, threshold,
decision, missing-data behavior, source, and test boundary.

Do not proceed to BRE implementation until:

- every rule is policy-backed;
- thresholds, labels, statuses, next steps, and defaults are confirmed;
- input paths and units match the tested UDC/CAM outputs;
- nil, empty, malformed, and multiple-record semantics are explicit;
- conflicts and exceptions are resolved or intentionally blocked.

### 14. BRE implementation

Implement the action only from the stable BRE rule registry. Keep technical
data access separate from policy decisions. Use
[bre-standard.md](bre-standard.md) and
[known-failures.md](known-failures.md).

Do not proceed to BRE tests until:

- every registry rule has one implementation location;
- no threshold, score weight, label, or entity path was invented;
- map, list, UDF, date, amount, and boolean access matches the input contract;
- action execution and output shape are supported by target runtime evidence;
- missing data does not silently become an unapproved business result.

### 15. BRE tests

Run unit-like and action-level tests against the BRE implementation. Include
normal values and decision boundaries.

Do not proceed to Cross-file validation until:

- every rule registry row has a passing test;
- nil, empty map/list, singleton, multiple-record, string/atom key, date,
  amount, boolean, malformed, and missing-UDF cases are covered;
- pass, deviation, reject, warning, and no-data outcomes match policy;
- summary/check/action output is verified in the target renderer or marked
  blocked;
- no test depends on an invented Dash behavior.

### 16. Cross-file validation

Validate the complete artifact set as one program. Check exact stage keys,
UDC-to-RBAC references, action references, template paths, CAM outputs,
BRE inputs, entity paths, UDF labels, export permissions, and traceability.

Do not proceed to Adversarial review until:

- deterministic validators pass;
- every cross-file reference resolves;
- no required artifact is missing;
- no traceability row is stale after implementation changes;
- no material implementation is orphaned from the matrix;
- all discrepancies are resolved or explicitly block release.

Run validate_udc.py, validate_rbac.py, validate_cam.py, validate_bre.py,
validate_traceability.py, and cross_file_validate.py as applicable.

### 17. Adversarial review

Challenge the program as if trying to break it. Review source trust, client
isolation, stage drift, wrong entity/label, map/list/nil shape changes,
multiple applicants, malformed EEx/JSON, helper availability, template drift,
wrong units, and permissive RBAC.

Do not proceed to Dash integration test until:

- every adversarial finding is fixed, narrowed, or explicitly accepted as a
  non-blocking warning;
- no required behavior relies on an unsupported assumption;
- all known-failure regression cases are represented in the test plan;
- the reviewer can reproduce the evidence for each approved reuse.

### 18. Dash integration test

Treat Dash MCP as a verification tool, not a source for unsupported business
decisions. Prefer the test/sandbox environment. Never make a production-
changing operation without explicit authorization.

Use [integration-test-fixtures.md](integration-test-fixtures.md) to cover the
normal, rejection, missing-data, cardinality, applicant/entity, text,
formatting, and threshold cases.

Test the assembled program by loading/testing the configuration, creating a
controlled test application, populating fixture data, testing stages and
tasks/actions, running BRE, running CAM extraction, inspecting outputs, and
comparing expected versus actual results. Preserve exact inputs, outputs,
environment details, and failure details for regression tests. Verify actual
execution, authorization, rendering, extraction, and workflow transitions.
For a combined workflow, follow the same case from trigger through persisted
data, task or notification, recipient view, decision or correction, retry,
handoff, and audit trail. Compare the user's actual navigation and re-entry
against the intended improvement.

Do not proceed to Regression suite until:

- UDC ingestion and runtime forms pass;
- each RBAC role has representative allow/deny results;
- CAM output values and template exports pass;
- BRE execution, summary/check rendering, and stage/action behavior pass;
- runtime versions, fixtures, and exact failures are recorded.

If the environment is unavailable, mark BLOCKED. Do not call an unexecuted
integration test PASS.

### 19. Regression suite

Run the complete regression suite against the final assembled artifacts using
[integration-test-fixtures.md](integration-test-fixtures.md). Preserve exact
failure details and retain program-specific expected values from policy.
Include all known failures and all client/program-specific boundaries.

Do not proceed to Release status until:

- all required regression tests pass;
- no upstream artifact changed after the last test;
- known-failure cases are covered;
- deterministic validation and Dash integration evidence are attached;
- remaining warnings are non-blocking, owned, and outside the release
  contract.

### 20. Release status

Publish the release status only after every mandatory gate is evaluated.
Record artifact versions or hashes, evidence sources, validator results,
Dash environment/test results, regression results, warnings, unresolved
items, owner, and approval.

Release may be marked PASS only when:

- every mandatory stage is PASS;
- no required requirement, mapping, permission, field, stage, template, or
  runtime behavior is UNCERTAIN or BLOCKED;
- production-specific rules are isolated and approved;
- the exact released artifact set is identified.

Otherwise mark the release BLOCKED, FAIL, WARNING, or UNCERTAIN according to
[release-statuses.md](release-statuses.md). Never convert an unavailable test
or unresolved assumption into PASS.

## Change propagation rule

Treat the program as a dependency chain:

    policy -> specification -> traceability -> UDC/stages
      -> RBAC/templates/CAM/BRE -> cross-file checks
      -> adversarial review -> integration -> regression -> release

When a stage changes, identify all downstream consumers, invalidate their
previous PASS status, and rerun from the earliest affected gate. Do not patch a
downstream symptom while leaving the upstream contract unstable.
