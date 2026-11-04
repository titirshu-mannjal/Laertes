# Source Trust Policy

This policy controls what a future agent may treat as fact while building,
reviewing, validating, or testing a Mannjal/Dash lending program.

The default rule is conservative: existing code is evidence, not automatically
a standard. A pattern may be reused only within the scope supported by its
evidence and prerequisites. Never fill an evidence gap with a plausible Dash
behavior.

## Authority hierarchy

Use the highest applicable level. A lower level may corroborate a higher level,
but cannot silently expand its scope.

1. **Production validated and explicitly approved**

   A behavior that has succeeded in the relevant production path and has been
   explicitly confirmed or approved by the responsible user or team. This is
   the strongest evidence for the same runtime, entity shape, and purpose.
   User-confirmed successful production behavior outranks theoretical
   similarity to another implementation.

2. **Approved shared system pattern**

   A technical pattern recorded as approved in the evidence register, with
   independent supporting sources, known prerequisites, and defined safe and
   unsafe scope. Approval covers the mechanism, not the business values carried
   by that mechanism.

3. **System-documented behavior**

   Behavior documented by Dash runtime inspection, Dash MCP output, official
   system documentation, or a reproducible test. This can establish a runtime
   contract, syntax, evaluation order, or accepted shape. It does not establish
   a client policy, lender rule, threshold, label, or workflow decision.

4. **Multiple consistent production examples**

   The same technical behavior appearing in independent production files,
   preferably across clients or programs and with the same input/output
   contract. Repetition is strong corroboration, not proof that every context
   supports the pattern.

5. **Structurally relevant production reference**

   A production file with a similar entity, stage, task, template, or data
   shape. Use it to locate possible conventions and questions to verify. Do
   not copy its business rules or assume its helpers, paths, associations, or
   stages apply elsewhere.

6. **Program/client-specific example**

   A rule or implementation tied to a named program, client, product, lender,
   entity, or deployment. Keep it isolated unless independent evidence proves
   that the underlying behavior is shared.

7. **Newly derived provisional behavior**

   An inference made from code shape, partial documentation, or a combination
   of sources that has not been confirmed in the target runtime. It may guide
   a test or a draft, but must be labeled PROVISIONAL and must not be released
   as an established system rule.

8. **Unsupported assumption**

   A behavior with no direct evidence, or a conclusion that requires inventing
   a missing detail. Do not implement it. Record it as UNCERTAIN, request
   evidence, or block the affected validation.

## Non-negotiable rules

- Never invent field paths, associations, helpers, enums, entities, UDF
  labels, stage names, task names, or Dash behavior.
- One client implementation never becomes a global rule merely because it is
  clean, repeated in one client, or structurally similar to the target.
- Program-specific rules never become shared rules without evidence that
  addresses the same technical contract in the broader scope.
- If evidence conflicts, report the conflict with both sources and the
  conditions under which each source applies. Do not average, merge, or choose
  the more convenient interpretation.
- If evidence is insufficient, mark the item unresolved. Do not hide the gap
  behind a default, a likely path, or a familiar-looking helper.
- Separate technical reuse from business reuse. A shared map lookup or
  formatting technique does not make a score threshold, label, stage, or
  eligibility rule shared.
- Treat demo, development, stale, commented-out, and legacy configurations as
  references unless their runtime status and applicability are verified.

## Controlled evidence models

### Core-schema evidence

When a repository supplies an authoritative core schema, register it before
designing UDC, UDF, UDL, CAM, BRE, or template paths. For the Odyssey audit,
the current controlled source is:

- `/home/titirshu/Mannjal-Knowledge/sources/odyssey/master_schema.json`

The schema is authoritative for the repository/version it belongs to when
recording core field keys, labels, types, options, entities, relationships,
and cardinality. It is not automatically a global Dash schema, a business
policy, or proof that a path is accepted by every deployed runtime.

For every field decision, record the exact path, key, label, type, options,
entity, relationship, cardinality, schema version/source, and runtime
confirmation. Classify the field as `CORE_EXISTING`, `CORE_RELABELLED`,
`NEW_UDF`, `DERIVED_VALUE`, `DUPLICATE_OR_UNNECESSARY`, or
`UNCERTAIN`.

If the schema conflicts with current Dash MCP/runtime evidence, preserve both
claims and scope them to their version or entity model. Do not silently choose
the more convenient path.

### Mapping-reference evidence

When a mapping reference is supplied, register it separately from production
truth. For the Odyssey audit, the controlled mapping reference is:

- [mapping fields.ex](mapping%20fields.ex), an exact local safety copy of
  `/home/titirshu/Mannjal-Knowledge/sources/odyssey/mapping fields.ex` (controlled knowledge copy)

This file is a mapping-pattern reference, not automatically valid EEx, a
complete CAM action, a template contract, or business truth. Every expression
must be rechecked for its template location, source path, target field/UDF,
transformation, helper availability, nil/list/multiple-record behavior,
applicant/entity index, and runtime evidence.

Malformed expressions, hardcoded client values, undocumented helpers, fixed
indexes, and schema-unknown paths remain `PROGRAM OR CLIENT SPECIFIC` or
`UNCERTAIN`; they must not be promoted into shared patterns.

## Evidence handling by artifact

### UDC

- Dash MCP or a validated runtime test may establish that a UDC evaluates or
  rebinds sections such as UDF, UDS, UDL, and stages. This supports the
  technical evaluation contract, not the target program's fields.
- Repeated UDF/UDL structure may support a shared representation pattern when
  the target entity, field type, form binding, and source data are compatible.
  Verify exact field names, types, options, associations, and entity paths.
- A UDF label, option list, default, validation, threshold, or field path found
  in one program remains PROGRAM SPECIFIC unless separately supported.
- An entity association that appears in an older or legacy file must not be
  authored for a new program without current runtime or production evidence.
- A UDL layout or helper is reusable only when its expected module, field
  binding, record shape, and nil/list behavior are verified. Similar markup is
  not sufficient.

### RBAC

- Dash documentation or runtime testing may establish the permission-map
  structure, exact key matching, and the point at which authorization is
  exercised.
- Repeated nested permission maps may support a shared technical shape.
  Exact stage keys, action names, entity scopes, role names, and allowed
  operations remain program/client-specific until proven otherwise.
- A requirement to emit exactly three RBAC files is a builder deliverable
  constraint; it is not evidence that Dash has a universal three-role model.
- Never infer an allowed action from a role name, a neighboring role, or a
  visually similar RBAC.

### CAM

- Multiple validated CAM actions may support shared conventions for EEx
  evaluation, defensive value formatting, nil normalization, or approved
  attachment/table helpers.
- A helper is reusable only if its definition or runtime availability is
  evidenced. Never invent a helper name from a template-looking expression.
- Workbook coordinates, sheet names, column labels, extraction mappings,
  borrower/entity paths, and output labels are tied to the relevant template
  and program unless independently verified.
- A CAM action that works for one record or entity does not prove support for
  multiple records or another entity. Test the target cardinality explicitly.

### BRE

- Repeated validated actions may support technical patterns for reading maps,
  normalizing nil or empty collections, producing structured summaries, or
  returning the runtime-expected action shape.
- A threshold, score weight, status, decline reason, eligibility rule,
  default, or lender decision is PROGRAM SPECIFIC unless the policy and
  independent evidence say otherwise.
- Do not infer map key types, enum values, association paths, or action
  execution timing from a single BRE file.
- Nil, empty-list, and multiple-record behavior must be observed or tested for
  each output that depends on collection cardinality.

## Classification and promotion

Use the following status values in the evidence register and validation
reports:

- **APPROVED SHARED PATTERN** — strong evidence supports reuse of the technical
  mechanism under documented prerequisites.
- **PROGRAM SPECIFIC** — valid for a named program/client/product or policy;
  reuse outside that scope is prohibited.
- **PROVISIONAL** — useful as a testable hypothesis, not a release assumption.
- **UNCERTAIN** — conflicting, missing, or unsupported evidence; resolve before
  relying on it.

Promote a pattern only when its sources support the same behavior, not merely
the same visual structure. Record the source files, exact locations, inputs,
outputs, runtime assumptions, nil/list/multiple-record behavior, entity scope,
limitations, and safe and unsafe uses. If a later production result disproves
the pattern, downgrade it and preserve the failure evidence.

## Conflict and insufficiency protocol

When sources disagree:

1. Preserve each claim, source, version or environment, and observed condition.
2. Determine whether the conflict is technical behavior, representation, or
   program policy.
3. Prefer the higher-authority source only when it directly governs the same
   contract and scope.
4. For a target-specific decision not settled by authority, ask for
   confirmation or mark it UNCERTAIN.
5. Add a regression test when the conflict can be reproduced.

Examples: a current Dash runtime result may settle whether a UDC shape is
accepted, while a production UDC still controls the client-specific fields; a
successful CAM action may prove a helper exists in that deployment, while a
different template still requires different coordinates; a BRE's output shape
may be shared while its approval threshold remains program-specific.

## Minimum evidence record

Every proposed reusable pattern must record:

- pattern ID and claim;
- classification and reusability status;
- source files and exact code locations;
- evidence level from the hierarchy;
- relevant code structure;
- required inputs and expected output;
- runtime, version, entity, and template assumptions;
- nil, empty-list, and multiple-record behavior;
- safe scope, unsafe scope, and known limitations;
- supporting files, contradictory files, and unresolved questions;
- the validation or production test that would promote, reject, or narrow it.

The agent must stop at the evidence boundary. A complete-looking program with
an invented detail is a failed build.
