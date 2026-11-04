# BRE Standard

This file defines BRE/action-specific evidence and checks. Apply
[source-trust-policy.md](source-trust-policy.md) for general source authority.

## Verified structure

Dash MCP describes action source as evaluated and stored for later execution
with application context. The source commonly rebinds info and returns the
runtime-expected action result. Production actions contain local helpers,
application/entity reads, calculations, and structured check/summary data.

The separation that matters is:

    runtime-safe data access and formatting
      + program policy and decision logic
      + Dash-supported action/summary output

Only the first part is a candidate for technical reuse. The latter two require
program evidence and policy traceability.

## Reusable patterns

1. Atom/string map reads — APPROVED SHARED PATTERN (ER-006). A local
   defensive read may support decoded maps and structs when both key forms are
   actually possible. It does not prove write or persistence behavior.
2. Nil/map/list normalization — PROVISIONAL (ER-007). Normalize optional
   associations immediately before enumeration, with an explicit cardinality
   contract. Preserve evidence of malformed values rather than silently
   converting every value to an empty list.
3. Structured summary composition — PROVISIONAL (ER-015, ER-020). Keep
   criterion name, input display, score/result, and remarks in a stable
   structure only when the target renderer or action test supports that shape.
4. Deferred application-context execution — APPROVED SYSTEM BEHAVIOR
   (ER-020). Do not assume source evaluation runs the business action; test
   source evaluation and later execution separately.

## Safe examples

The following is a local defensive pattern, based on production and Devel
usage. It is safe only for map-like inputs and known equivalent key forms:

    get_map_value = fn map, key, default ->
      if is_map(map) do
        string_key = if is_atom(key), do: Atom.to_string(key), else: key
        Map.get(map, key) || Map.get(map, string_key) || default
      else
        default
      end
    end

The following is a safe test matrix, not a policy default:

    nil -> verify documented fallback
    %{} -> verify documented fallback
    [] -> verify no-record behavior
    [%{}] -> verify singleton behavior
    [%{}, %{}] -> verify every record is handled

Do not put thresholds or eligibility decisions into this helper.

## Program/client-specific components

Keep these strictly policy-scoped:

- score weights, thresholds, bands, multipliers, and formulas;
- lender eligibility, KYC requirements, deviation rules, decline reasons,
  statuses, labels, next steps, and approval decisions;
- the exact entity, UDF label, association, and applicant-selection rule;
- money units, date basis, age calculation, boolean interpretation, and
  missing-value treatment where policy depends on them;
- action/check/summary names and any renderer-specific fields.

An action that selects the first applicant or divides a money amount by 100 is
not a shared rule without target evidence.

## Common mistakes

- Calling Map.get or Enum functions on nil or an unexpected shape.
- Assuming atom and string keys are always interchangeable.
- Treating nil, empty list, singleton map, and multiple records as equivalent.
- Converting missing values to zero and accidentally awarding or denying score.
- Comparing dates without defining Date versus ISO string behavior.
- Treating money structs, cents, and display amounts as the same unit.
- Hiding policy thresholds in reusable technical helpers.
- Assuming a source evaluation result proves the later action renderer contract.

## Required validation

Evaluate and execute the action in Dash or the available test environment.
Validate:

- supported input and output/action shape;
- nil, empty map, empty list, singleton, and multiple-record behavior;
- atom and string keys, missing UDF values, dates, amounts, and booleans;
- malformed values and error handling;
- every policy rule against the requirement traceability matrix;
- score/decision boundary cases, not only normal cases;
- summary/check rendering and stage/action integration.

Run validate_bre.py and cross_file_validate.py. Record any untested renderer
or execution behavior as PROVISIONAL or UNCERTAIN.

## Forbidden assumptions

Do not invent action return shapes, summary fields, helpers, map keys, entity
paths, UDF labels, enums, execution timing, renderer behavior, or policy
values. Do not convert one client's scoring configuration into a shared BRE
standard.

## Evidence sources

- Evidence register analysis/evidence_register.md: ER-006, ER-007, ER-014,
  ER-015, ER-020, ER-021.
- Production sources: config/evfinserv/evfinserve -3w-Battery/actions/bre.exs,
  config/capsafe/capsafe_samfin_bc_program/action/bre.exs,
  config/radian/radian_ownbook/action/bre_scoring_config.exs,
  config/supply_chain/UDV_udc.exs, and
  Demo Configs/demo-lender.mannjal/Originator - 3 [UBL]/bre.exs.
- Development corroboration:
  Demo Configs/Devel.mannjal/BRE Ownbook/action/bre_scoring_config.exs.
- Runtime corroboration: Dash MCP explain_low_code_spec family action.

