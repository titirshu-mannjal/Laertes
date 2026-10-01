# UDC Standard

This file defines UDC-specific evidence and checks. Apply
[source-trust-policy.md](source-trust-policy.md) for authority and promotion
decisions; do not repeat its general hierarchy here.

## Verified structure

Dash MCP and repeated production files support a UDC source composed of
top-level values commonly named uds, stages, udf, and udl. Dash evaluates the
source and stores the derived values; ingestion does not prove complete
semantic validity.

- udf is a section-keyed map of field descriptors. The target section key and
  exact field name must be known. Supported types observed in Dash MCP include
  number, textarea, boolean, text, date, time, datetime, and options. An
  options field requires an options collection; many behavior is only evidenced
  for true or "true".
- udl is a section-keyed layout. The observed field entry shape is
  [field_name, label, type]; field names must resolve to existing Ecto form
  fields. Compound forms such as assoc, options, options-many, and udf are
  runtime-sensitive.
- stages is a cross-file key. Dash MCP requires exact stage strings to be
  reused by actions and permissions. Repository files also contain legacy
  todo/done maps, while MCP describes a runtime stage/task form. Verify the
  target ingestion path before choosing a representation.
- uds is present in many production UDCs, including empty assignments. Its
  open-ended/pass-through behavior is not a license to invent a schema.

## Reusable patterns

The following are reusable only with their stated prerequisites:

1. Top-level UDC assignments — APPROVED SHARED PATTERN (ER-001, ER-017).
   Expose the configuration sections expected by the loader. Reuse the
   section names only where the target Dash ingestion contract is the same.
2. Section-keyed UDF maps — APPROVED SHARED PATTERN (ER-002). Reuse the
   map/descriptor shape after verifying the target section, field type, option
   values, and entity.
3. Incremental Map.merge/2 composition — APPROVED SHARED PATTERN (ER-003).
   Merge maps only; check for duplicate section keys because later values
   overwrite earlier values.
4. Default-layout derivation — APPROVED SHARED PATTERN (ER-004). Start from
   the target entity's verified default layout and transform only entries that
   match the observed shape. A missing or changed module is a hard failure.
5. Nested assoc transformation — PROVISIONAL (ER-005). Use only after
   inspecting the target default layout and testing a repeated child record.
6. Exact stage keys across files — APPROVED SHARED PATTERN (ER-018). Maintain
   one verified stage string set and cross-check UDC, actions, RBAC, and event
   files.

## Safe examples

The following is a shape example, not a production configuration. Replace
every marked name with a source-backed value before use:

    # Schematic only: names and values require target evidence.
    udf = %{
      verified_section: [
        %{name: "verified_field", type: :text}
      ]
    }

    # Schematic only: merge maps, then check duplicate section keys.
    udf = Map.merge(base_udf, verified_section_udf)

    # Safe transformation principle: preserve unmatched layout entries.
    layout =
      verified_default_layout
      |> Enum.map(fn
        [verified_field, _label, type] ->
          [verified_field, verified_label_from_requirements, type]
        entry ->
          entry
      end)

Do not paste these placeholders into production. A concrete example is safe
only when its exact names, module, entity, and runtime result are cited.

## Program/client-specific components

Keep these out of shared patterns unless independently evidenced:

- UDF field names, labels, types, option values, defaults, requiredness, and
  validation thresholds;
- section keys and entity associations, especially legacy versus current
  associations;
- UDL ordering, visibility, labels, nested child layouts, attachment fields,
  and form modules;
- stage names, task labels, task order, todo/done policy, notifications, and
  workflow decisions;
- UDS content and any client-specific export or downstream mapping.

## Common mistakes

- Treating a label marker such as * as proof of required validation.
- Copying an association or helper from a structurally similar client.
- Using an unknown UDF type, or declaring options without options values.
- Assuming a map layout is an input form or that an unknown primitive has the
  desired renderer.
- Merging duplicate section keys and silently replacing fields.
- Mixing repository legacy stage syntax with runtime syntax without checking
  the ingestion path.
- Assuming UDC ingestion performs semantic validation.

## Required validation

Run static UDC validation and evaluate the source in the available Dash
environment. Then verify:

- all expected top-level sections are present and have the expected types;
- every UDF descriptor has an evidenced name/type, with valid options/many
  settings;
- every UDL field exists on the target form and every nested shape matches the
  target default layout;
- the exact stage set matches referenced actions, RBAC entries, and events;
- nil, empty sections, empty layouts, and repeated child records behave as
  intended;
- the evaluated output, not merely the source text, is captured in the report.

## Forbidden assumptions

Do not invent entity paths, Ecto fields, associations, UDF labels, option
enums, helpers, layout modules, stage/task names, or UDS semantics. Do not
promote a UDC shape from one client to a global standard without cross-client
evidence and runtime confirmation.

## Evidence sources

- Evidence register analysis/evidence_register.md: ER-001 through ER-005,
  ER-016 through ER-018.
- Production sources: config/default_program_templates_v2/default_secured/udc/default_udc.exs,
  config/default_program_templates_v2/default_unsecured/udc/default_udc.exs,
  config/samfin/mudra_samfin_bc_program/udc.exs,
  config/pratam/pratam_choice_bc_program/udc.exs,
  config/kredit_venture/goldenfuture_kv_bc_program/udc.exs,
  config/supply_chain/UDV_udc.exs, and
  Demo Configs/demo-lender.mannjal/FOS/shikhar_base_udc.exs.
- Runtime corroboration: Dash MCP explain_low_code_spec family udc.

