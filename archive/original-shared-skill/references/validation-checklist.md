# Validation Checklist

## Specification

- Policy, product requirements, client constraints, references, assumptions, and unknowns are listed.
- Every business rule has a source.

## Controlled evidence

- The authoritative core schema is located and its repository/version scope is recorded.
- Relevant fields have exact path, label, type, options, entity, relationship, and cardinality records.
- Each field is classified as CORE_EXISTING, CORE_RELABELLED, NEW_UDF, DERIVED_VALUE, DUPLICATE_OR_UNNECESSARY, or UNCERTAIN.
- Any mapping reference is explicitly marked as reference evidence rather than automatic truth.
- Every mapping records template location, source path, target, transformation, helper, cardinality, and runtime evidence.

## Traceability

- Every requirement maps to artifact, location, validator, regression test, or uncertainty.
- No generated field, stage, threshold, option, or export is untracked.

## Configuration

- UDC structure is valid.
- UDF and UDL paths match the target schema.
- Stages and tasks are internally consistent.
- The RBAC set contains exactly the roles required by the approved program
  specification—no missing, extra, renamed, or case-shifted roles—and covers
  the required stages and actions.
- CAM and BRE inputs match UDC paths.
- Templates and export names resolve.
- Core paths match the controlled schema or are explicitly justified as UDF, derived, or uncertain.
- UDF labels match exactly across UDC, UDV, CAM, BRE, and templates where those artifacts are coupled.
- No hardcoded client value, fixed applicant index, unknown helper, or schema-unknown path is untracked.

## Runtime

- Local scripts pass.
- Dash MCP/runtime inspection is recorded where available.
- Nil, empty-list, multi-record, map-key, date, amount, and boolean cases are tested.
- Integration failures are not hidden by local PASS results.
- Successful Dash upload/import is not treated as proof of correct extraction, BRE logic, RBAC behavior, or requirement completeness.
- Every configured event is triggered with representative create/update data;
  dynamic tasks appear in the intended accessible stage, use the intended
  assignee, and deduplicate correctly.
- Every export is rendered through its real Dash action, downloaded, reopened,
  and compared semantically with representative source data. OOXML validity,
  office-suite reopen, static mapping checks, and upload success are only
  structural evidence.
