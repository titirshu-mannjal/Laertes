# Approved Patterns

This register contains only patterns with enough evidence for shared technical
reuse. It is intentionally narrower than the evidence register. Apply
[source-trust-policy.md](source-trust-policy.md) before promoting a new
pattern. A pattern absent from this file is not approved.

The code shown below is pseudocode unless the referenced target names are
verified. It never supplies missing field paths, entities, helpers, enums, or
business rules.

## UDF

### AP-UDF-001 — UDC top-level section assignments

- Purpose: Expose the configuration sections consumed by the UDC loader.
- Approved code/pseudocode structure:

      uds = verified_uds
      stages = verified_stages
      udf = verified_udf_map
      udl = verified_udl_map

- Required runtime shape: An Elixir UDC source evaluator that evaluates these
  assignments and stores the derived UDS, stages, UDF, and UDL values.
- Preconditions: The target ingestion path expects these section names; every
  assigned value has been separately validated.
- Failure cases: Missing or misspelled bindings, evaluation failure, missing
  referenced modules, or assuming ingestion performs semantic validation.
- Source evidence: Evidence register ER-001 and ER-017; production
  config/default_program_templates_v2/default_secured/udc/default_udc.exs,
  config/default_program_templates_v2/default_unsecured/udc/default_udc.exs,
  config/samfin/mudra_samfin_bc_program/udc.exs, and Dash MCP
  explain_low_code_spec family udc.
- Scope: Product-level UDC structure only. Values, entities, stages, and
  business rules remain target-specific.

### AP-UDF-002 — Section-keyed UDF descriptor map

- Purpose: Define additional fields under the entity or form section that
  owns them.
- Approved code/pseudocode structure:

      udf = %{
        verified_section_key: [
          %{name: verified_field_name, type: verified_field_type}
        ]
      }

      # Add options only when the verified type requires them.
- Required runtime shape: A map keyed by a valid Dash section, whose value is
  a list of descriptors with runtime-supported name and type values.
- Preconditions: Exact section key, field name, type, option collection, and
  many setting are evidenced for the target entity.
- Failure cases: Unknown section or field, unsupported type, missing options
  for options fields, or treating labels as validation rules.
- Source evidence: Evidence register ER-002; production
  config/samfin/mudra_samfin_bc_program/udc.exs,
  config/samfin/epl_samfin_bc_program/udc.exs,
  config/kredit_venture/goldenfuture_kv_bc_program/udc.exs, and
  config/pratam/pratam_choice_bc_program/udc.exs; Dash MCP family udc.
- Scope: Technical UDF representation. Field meaning, labels, options,
  defaults, and validation are program/client-specific.

### AP-UDF-003 — Incremental UDF map composition

- Purpose: Combine independently defined, non-conflicting UDF section maps.
- Approved code/pseudocode structure:

      udf = %{}
      udf = Map.merge(udf, verified_section_one)
      udf = Map.merge(udf, verified_section_two)

- Required runtime shape: All merge operands are maps keyed by UDF section;
  later duplicate keys follow standard Map.merge/2 overwrite semantics.
- Preconditions: Section keys are unique or an intentional overwrite is
  explicitly reviewed.
- Failure cases: Nil/non-map operands, duplicate section keys replacing prior
  definitions, or merging fields from incompatible entities.
- Source evidence: Evidence register ER-003; production
  config/kredit_venture/goldenfuture_kv_bc_program/udc.exs,
  config/samfin/mudra_samfin_bc_program/udc.exs,
  Demo Configs/demo-lender.mannjal/Originator [A] Co-lending Program/udc.exs,
  and Demo Configs/demo-lender.mannjal/FOS/shikhar_base_udc.exs.
- Scope: Elixir map composition only; it does not approve the merged field
  definitions.

## UDL

### AP-UDL-001 — Derive a layout from the target default layout

- Purpose: Adjust an existing Dash layout without rebuilding unrelated fields.
- Approved code/pseudocode structure:

      layout =
        verified_target_layout_module.default_layout()
        |> Enum.map(fn
          [verified_field, old_label, type] ->
            [verified_field, verified_new_label, type]
          entry ->
            entry
        end)

- Required runtime shape: The target module exposes default_layout/0 and
  returns entries compatible with [field_name, label, type].
- Preconditions: Target module, section key, field names, and transformation
  are verified; unmatched entries are preserved.
- Failure cases: Missing module/function, changed layout shape, unknown field,
  or applying a layout from another entity.
- Source evidence: Evidence register ER-004; production
  config/pratam/pratam_choice_bc_program/udc.exs,
  config/kredit_venture/goldenfuture_kv_bc_program/udc.exs,
  config/evfinserv/EV-ISF/udc.exs, and
  Demo Configs/demo-lender.mannjal/FOS/shikhar_base_udc.exs; Dash MCP family
  udc.
- Scope: Reuse the transformation technique, not the target layout,
  labels, entity, or helper module.

## UDV

No approved shared UDV pattern is registered. Evidence register ER-010 is
PROVISIONAL because callback invocation timing, form lifecycle, and error
presentation were not established across production targets. Use a validated
target-specific UDV only after runtime testing.

## UDS

No approved shared UDS pattern is registered. Empty UDS assignments recur, but
ER-016 is PROVISIONAL and does not establish that the assignment is mandatory
or define non-empty UDS behavior. Do not generalize an empty compatibility
assignment.

## Stages, tasks, and actions

### AP-WORKFLOW-001 — Exact stage string cross-reference

- Purpose: Keep workflow stage keys aligned across UDC, actions, RBAC, and
  event configuration.
- Approved code/pseudocode structure:

      verified_stage = "exact_source_backed_stage"
      # Reuse the same string without case, whitespace, or spelling changes.
      stages = verified_stage_definitions
      actions[verified_stage] = verified_actions
      permissions[verified_stage] = verified_permissions

- Required runtime shape: The Dash runtime compares stage strings exactly and
  all consuming configurations use the same key.
- Preconditions: The stage set is agreed in the program specification and
  verified in the target ingestion path.
- Failure cases: Mismatched stage strings, missing action or permission key,
  unsupported legacy/runtime representation, or assuming stage validation
  occurs during UDC ingestion.
- Source evidence: Evidence register ER-018; Dash MCP family udc;
  config/samfin/epl_samfin_bc_program/events/stage_movements.exs,
  config/default_program_templates_v2/default_secured/rbac/admin_rbac.exs,
  and Demo Configs/Devel.mannjal/BRE Ownbook/rbacs/admin_role.exs.
- Scope: Exact key consistency only. Stage names, task order, actions,
  notifications, and business workflow remain program-specific.

No approved shared task or action execution shape is registered. ER-020 is
PROVISIONAL for the deferred action contract, and repository UDC stage
representations conflict with the runtime syntax described by MCP. Resolve the
target ingestion and renderer before reuse.

## RBAC

No approved shared RBAC pattern is registered. The nested permission tree
(ER-011) and evaluated role map (ER-019) remain PROVISIONAL because omission,
inheritance, permission ownership, and authorization semantics are not
verified globally. Reuse only a tested, target-specific role structure.

## CAM

No approved shared CAM extraction pattern is registered. EEx-style cell
mapping and cell helpers (ER-013) are PROVISIONAL because helper availability,
conversion behavior, template coupling, and output cardinality remain
deployment-specific. Do not promote a workbook mapping from one client.

## BRE

No approved shared BRE/action pattern is registered. Structured summaries and
deferred action execution (ER-015 and ER-020) are PROVISIONAL, while Devel
defensive access evidence (ER-021) is limited to corroboration. Keep all
decision logic target-specific until the runtime contract is tested.

## Safe Map access

### AP-MAP-001 — Defensive atom/string map read

- Purpose: Read a known logical field from a map or struct that may arrive
  with atom or string keys.
- Approved code/pseudocode structure:

      string_key = Atom.to_string(verified_atom_key)
      Map.get(value, verified_atom_key) ||
        Map.get(value, string_key) ||
        verified_default

- Required runtime shape: value is a map or struct, and the two key forms
  represent the same field.
- Preconditions: The fallback behavior is valid for the field; false, zero,
  and empty-string values are not accidentally treated as missing.
- Failure cases: Non-map input, different meanings for atom and string keys,
  or use where false/zero must be preserved but the observed truthy fallback
  would discard it.
- Source evidence: Evidence register ER-006; production
  config/supply_chain/UDV_udc.exs,
  config/corporate_banking/company_udc.exs,
  Demo Configs/demo-lender.mannjal/FOS/shikhar_base_udc.exs, and
  config/evfinserv/evfinserve -3w-Battery/actions/bre.exs.
- Scope: Read-only defensive access. It does not approve persistence,
  normalization, field paths, or business defaults.

## Safe list access

No approved shared list-normalization pattern is registered. Nil/map/list
normalization is ER-007 PROVISIONAL because wrapping a singleton map as a list
can conceal malformed data or misstate association cardinality. Use an
entity-specific, tested normalizer.

## Safe UDF access

### AP-UDF-READ-001 — Exact-name UDF lookup after resolving udfd

- Purpose: Read a UDF value only when the exact configured field name and
  enclosing udfd map are known.
- Approved code/pseudocode structure:

      udfd =
        Map.get(record, :udfd) ||
          Map.get(record, "udfd") ||
          %{}

      value = Map.get(udfd, verified_exact_field_name)

- Required runtime shape: record is map-like; udfd is a map; the runtime stores
  the UDF value under the exact configured field name.
- Preconditions: The exact field name, record section, and valid fallback are
  evidenced. Use a stricter type check before Map.get when udfd can be
  malformed.
- Failure cases: Wrong UDF label, wrong record/entity, non-map udfd, atom/string
  mismatch on the UDF label, or treating a missing value as a policy default.
- Source evidence: Evidence register ER-002 and ER-006; Dash MCP family udc;
  production UDF reads in config/supply_chain/UDV_udc.exs and
  config/evfinserv/evfinserve -3w-Battery/actions/bre.exs.
- Scope: Read-only access to verified UDF storage. It does not approve labels,
  validation, conversion, or scoring decisions.

## Dates

No approved shared date parsing or formatting pattern is registered. ER-014 is
UNCERTAIN because date and money conventions conflict, and ER-021 is
PROVISIONAL. Verify Date, NaiveDateTime, ISO string, timezone, and display
requirements per field and target action.

## Numbers

No approved shared number or money conversion pattern is registered. Evidence
includes field-specific amount handling and conflicting unit conventions
(ER-014 and ER-021). Do not assume cents, paise, decimal amounts, or display
rounding are interchangeable.

## Booleans

No approved shared boolean formatting or interpretation pattern is registered.
Dash MCP confirms boolean as a UDF type and documents limited true/many
configuration forms, but that does not establish action input encoding or
client policy semantics. Verify the target field and runtime.

## Multiple applicants

No approved shared multi-applicant selection or aggregation pattern is
registered. ER-007 and ER-021 show target-specific list handling, selection,
and reduction. Do not use List.first, applicant_type matching, or aggregation
as a global rule.

## Entity-specific routing

No approved shared entity-routing pattern is registered. Section-keyed UDF
maps (AP-UDF-002) are reusable as a representation, but entity associations,
paths, parent IDs, child keys, and routing decisions remain program-specific.
Verify each target entity against the current schema and runtime.

## Maintenance rule

Add a pattern here only after recording the required structure, runtime shape,
preconditions, failure cases, scope, and independent source evidence in the
evidence register. If any of those are unresolved, keep the pattern out of
this file.
