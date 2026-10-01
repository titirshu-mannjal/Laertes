# Integration-Test Fixture Strategy

Use this strategy for Dash integration and regression tests. It defines
reusable coverage categories, not program policy or expected business values.
Derive every expected value, rejection, threshold, label, and decision from
the target program's policy and traceability matrix.

## Execution protocol

For each fixture:

1. Load/test the configuration in the test or sandbox environment.
2. Create a controlled test application.
3. Populate only the fixture data defined for the case.
4. Test the applicable stages, tasks, and actions.
5. Run BRE and CAM extraction where applicable.
6. Inspect stored values, rendered output, authorization, decisions, and
   workflow transitions.
7. Compare expected versus actual results.
8. Preserve exact inputs, outputs, environment details, and failures as a
   regression case.

Prefer independent fixtures. Do not allow one fixture's mutated application
state to determine another fixture's result.

## Required fixture categories

Create one named fixture for each applicable category. Use `ITF-001`-style
stable IDs and link each case to requirement IDs, stage/task/action, CAM/BRE
rule IDs, and the expected validation status.

| Category | Required coverage | Expected result source |
|---|---|---|
| Normal valid application | Complete valid input | Policy-approved acceptance and output |
| Application expected to reject | Policy-defined rejection input | Policy rejection reason/status |
| Missing mandatory field | Remove one mandatory field at a time | Policy validation/rejection |
| Missing optional field | Omit one optional field | Policy-defined default, blank, or continuation |
| Nil values | Send applicable nullable values as nil/missing | Verified runtime nil behavior and policy |
| Empty list | Provide an empty collection | Policy/cardinality behavior |
| One-record list | Provide one record | Correct extraction, storage, and decision |
| Multiple-record list | Provide several records | All-record aggregation and order behavior |
| Multiple applicants | Provide the supported applicant count | Applicant-specific paths and aggregation |
| Multiple entities | Provide each applicable entity shape | Entity routing and association behavior |
| Unusual text | Unicode, long, whitespace, and boundary text | Policy limits and safe storage/rendering |
| Newline | Embedded newline in relevant text fields | Preserved or normalized output per contract |
| Quotation marks | Single and double quotes in relevant text | Correct escaping and round-trip output |
| Boolean values | True, false, and applicable missing/null cases | Verified type and rule behavior |
| Dates | Valid, boundary, and missing/null dates | Policy format, timezone, and date rule |
| Decimal values | Valid precision, zero, and applicable negatives | Policy units, precision, and formatting |
| Threshold minus one | Value immediately below each threshold | Policy decision below boundary |
| Exact threshold | Value exactly at each threshold | Policy decision at boundary |
| Threshold plus one | Value immediately above each threshold | Policy decision above boundary |
| Dynamic event routing | Every initiating role, level/route option, create/update event, and repeated delivery | Correct stage, assignee, payload, and one deduplicated task |
| Template export | Representative, sparse, and maximum-cardinality applications | Successful render/download plus exact mapped and calculated output values |
| Combined operator workflow, when configured | Trigger, task/action context, persisted result, notification, retry, handoff and audit | The intended actor can complete the next decision without missing context or unauthorized access |

If a category does not apply, record `N/A` with a policy or schema reason.
Never replace a missing expected value with a guessed default.

## Fixture design rules

- Keep the base valid application minimal but complete.
- Change one relevant dimension per negative or boundary fixture unless the
  policy explicitly defines a compound case.
- Use policy units and precision for amounts and decimals.
- Test both allowed and denied RBAC behavior for each required role where
  authorization is in scope.
- Verify zero, one, and multiple records whenever a list or association is
  used; do not assume `List.first` semantics.
- For applicants and entities, use exact verified paths and counts. Do not
  invent unsupported associations.
- Compare CAM values and BRE inputs/outputs semantically, not only upload or
  execution success.
- For exports, inspect the generated file rather than the uploaded source
  template. Reopen it and compare sentinel values across every section,
  including masked values, calculations, blanks, and repeated-record limits.
- For event-created tasks, verify initiator, approval level, destination stage,
  assignee, create/update behavior, resolution behavior, and deduplication as
  independent assertions.
- For a combined experience, test the whole user journey as well as each
  component: the right person sees current evidence and the next permitted
  action, a failed step can be corrected or retried, and the completed result
  reaches the next owner once.

## Evidence record

Store at least:

`fixture_id`, `requirement_ids`, `program/client`, `environment`, `artifact
version`, `input summary`, `expected result`, `actual result`, `stage/task/action`,
`CAM/BRE references`, `authorization result`, `status`, and exact failure
details.

Use `PASS`, `FAIL`, `WARNING`, `BLOCKED`, or `UNCERTAIN` for each case. A
successful upload or action invocation is not semantic proof. Preserve failed
fixtures and their observed output unchanged when converting them into
regression tests.
