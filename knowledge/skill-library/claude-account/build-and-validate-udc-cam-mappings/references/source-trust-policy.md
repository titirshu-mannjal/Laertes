# Source Trust Policy

## Trust levels

| Level | Definition | Permitted use |
|---|---|---|
| Production validated | Passed checks, worked correctly in the actual system, produced expected results, and received explicit user approval | May support future work within its recorded scope |
| Approved specification | Explicit company rule, schema, documentation, or instruction identified as authoritative by the user | May guide implementation; still validate its application |
| Approved master mapping | User-designated master mapping entry with confirmed meaning, source path, output type, prerequisites, and scope | May be selected only when the target requirement matches all recorded attributes |
| Provisionally trusted | Internally consistent artifact or prior result with supporting evidence but no final production confirmation | May inform a draft; must not establish a production rule |
| Untrusted | Existing or supplied artifact that is unverified or known to contain errors | Analyze, compare, and test only; never copy as truth |
| Unsupported | Assumption, generic convention, or recollection without task-specific evidence | Do not implement |

## Mandatory rules

1. Assign a trust level before using a source.
2. Treat uploaded files as untrusted by default unless the user explicitly assigns higher authority.
3. Treat the originally supplied `cam.xlsx` as untrusted because the user stated that it contains errors.
4. Validate useful-looking patterns inside an untrusted artifact independently before reuse.
5. Do not promote a pattern because a file merely uploads; successful upload proves only system acceptance.
6. Require correct runtime behavior, expected output, and explicit user confirmation for production validation.
7. Keep client-, product-, entity-, and version-specific rules scoped to those contexts.
8. Treat a user-designated correct UDC/CAM as authoritative for its recorded client and version after consistency checks; use it for other clients only as structural evidence unless cross-client applicability is separately confirmed.
9. Do not assume that a master mapping entry applies merely because its label resembles the target field.

## Source precedence

When sources agree, use the highest-trust and most specific source. When they conflict, do not silently select one. Record:

- both statements;
- source, version, and trust level;
- affected mapping or behavior;
- likely impact;
- the exact decision required from the user.

The latest instruction does not automatically supersede an older production-validated rule unless the user confirms the intended scope and replacement.

## Evidence standard

For an exact mapping, acceptable evidence identifies the destination, business meaning, source entity, source path, transformation, scope, and approval state. Similar wording or a plausible industry convention is not evidence.
