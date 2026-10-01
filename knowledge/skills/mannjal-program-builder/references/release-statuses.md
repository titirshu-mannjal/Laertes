# Release Statuses

Lifecycle status is tracked separately from individual validation results:

```text
DRAFT
  ↓
LOCALLY VALIDATED
  ↓
PROVISIONALLY VALIDATED
  ↓
SYSTEM ACCEPTED
  ↓
PRODUCTION VALIDATED
```

- `DRAFT`: under construction or not yet locally checked.
- `LOCALLY VALIDATED`: deterministic validators pass; this is not runtime
  evidence.
- `PROVISIONALLY VALIDATED`: non-production tests or partial runtime evidence
  support the artifact, with limitations recorded.
- `SYSTEM ACCEPTED`: Dash accepted the file upload/import. This proves only
  acceptance of the submitted structure; it does not prove mapped values,
  BRE correctness, RBAC correctness, or complete business implementation.
- `PRODUCTION VALIDATED`: authorized production evidence confirms the mapped
  values, BRE behavior, RBAC behavior, and material business requirements.

`SYSTEM ACCEPTED` is never equivalent to `PRODUCTION VALIDATED`. Do not
advance to `PRODUCTION VALIDATED` from upload success alone.

- PASS: Evidence and deterministic checks support the result.
- FAIL: A required artifact, rule, reference, or validation is missing or invalid.
- WARNING: The result is usable but has a known non-blocking limitation or repository/runtime disagreement.
- BLOCKED: Required external access, source, or user decision is unavailable.
- UNCERTAIN: Behavior cannot safely be generalized from current evidence.

Pattern reusability statuses:

- APPROVED SHARED PATTERN: Strong support from Dash runtime evidence or multiple independent production references.
- PROGRAM SPECIFIC: Safe only for the named client/program.
- PROVISIONAL: Technically plausible but prerequisites or runtime behavior still need confirmation.
- UNCERTAIN: Do not reuse without new evidence.
