# Proven Lessons from the ACPL Build

These are observed lessons from the ACPL/UBL implementation. Reuse the
engineering method generally; reuse business decisions only when the new
program provides equivalent evidence.

## Workflow and roles

- Keep the workflow crisp and policy-driven. For ACPL, application creation
  is its own first stage; CAM ingestion/data capture is separate; BRE is a
  separate Dash action, not a workflow review task.
- Do not add offline visit, reference, or manual-verification tasks to an
  online Dash workflow unless the new program explicitly requires them.
- Keep maker and checker roles present where needed. In the ACPL pattern,
  maker supplies data, while checker reviews and records decisions without
  editing maker-provided information; use query/decision actions for changes.
- Keep application creation minimal and do not duplicate fields supplied by
  CAM.

## UDC and forms

- Start from the supplied working UDC/template and edit it in a named copy.
  Do not rebuild a large UDC from scratch.
- Treat UDF labels as exact identifiers. Add `*` only to UDF labels required
  by the AST/form validation; remove it from optional UDFs. Preserve `**` on
  mandatory stage/task labels; it is separate from UDF notation.
- A validation declaration is not enough: confirm the UDV is wired into the
  form/action being saved. Test both empty and complete submissions.
- Use only fields supported by the target schema and workflow. Do not remove
  policy-required data merely to reduce task count.

## CAM extraction

- Map from actual workbook headers and values, including trailing spaces and
  capitalization in sheet names; never rely on assumed column positions.
- Prefer the working template's static references (`@cell.("Sheet:Cell")`).
  Dash may pre-read workbook references before EEx evaluation, so dynamic
  addresses can fail before rendering.
- Never map a source cell containing `#REF!`. For integer count fields use a
  total count cell, not an average that produces a decimal.
- Match source columns to target types explicitly. In the ACPL Liability
  Sheet, the verified existing-loan mapping was amount `I`, outstanding `J`,
  interest `K`, start date `L`, EMI `N`, status `P`, type `F`, subtype `E`.
  This is an example, not a universal column rule.
- Avoid speculative helpers, dynamic record generation, JSON wrappers, and
  empty placeholder records. Add a helper only when the supplied template or
  runtime requires it and test the rendered output.

## Validation and release

- Validate syntax, workbook references, missing sheets/cells, source `#REF!`
  values, numeric/date casts, stale client fields, and empty-record behavior.
- Review validator warnings; they are not automatic passes.
- Do not claim extraction is end-to-end validated without an attached
  workbook and a real Dash run. A successful upload proves only acceptance of
  the configuration.
- For Dash updates, update the existing record, retain `expected_updated_at`,
  and confirm the returned filename and upload size.
