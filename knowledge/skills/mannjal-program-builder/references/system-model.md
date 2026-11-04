# System Model

At product level, UDC source derives UDF, UDS, UDL, and stages. UDF defines extra fields under entity keys. UDL defines field layout and labels. UDS is pass-through and has no closed grammar in the available Dash runtime evidence.

## Controlled core-schema model

If the repository provides an authoritative core schema, record each relevant
field as:

```text
path, field key, label, type, options, entity, relationship, cardinality,
schema source/version, runtime confirmation, classification
```

The current controlled Odyssey source is
`/home/titirshu/Mannjal-Knowledge/sources/odyssey/master_schema.json`. It is authoritative for the Odyssey repository
snapshot's available core fields and relationships, but it does not establish
global Dash behavior or business policy. A field must not be treated as a
relabelled core field unless meaning, type, entity, and cardinality all match.

Use these field classifications:

```text
CORE_EXISTING
CORE_RELABELLED
NEW_UDF
DERIVED_VALUE
DUPLICATE_OR_UNNECESSARY
UNCERTAIN
```

## Controlled mapping-reference model

The controlled Odyssey mapping reference is
[mapping fields.ex](mapping%20fields.ex), copied from
`/home/titirshu/Mannjal-Knowledge/sources/odyssey/mapping fields.ex`. It is evidence for candidate
mapping shapes only; it is not a valid action or an automatic system standard.

Record each mapping as:

```text
template location, source path/expression, target core field or UDF,
transformation/formatting, helper dependency, nil behavior,
empty-list behavior, multiple-record behavior, applicant/entity index,
runtime evidence, scope, status
```

Mapping references must be checked against the core schema, policy, exact
template version, and Dash runtime before implementation. Unknown paths,
unverified helpers, hardcoded values, and fixed indexes remain unresolved.

Dash MCP identifies current business associations as companies, partnership_firms, and sole_proprietorships. Treat borrowers and descendant schemas as legacy unless a trusted runtime or product reference requires them.

Actions execute later with application context. Roles are stage-keyed permission maps. Templates, CAM mappings, BRE rules, stages, and RBAC action names are coupled by exact strings and filenames.

Fields shown by a target module's `default_layout()` may be inherited runtime
layout entries rather than fields listed in this schema. Confirm their exact
core key before filtering or exposing them in a UDL.

The repository contains older and newer representations. Preserve the representation required by the target ingestion path and record disagreements.
