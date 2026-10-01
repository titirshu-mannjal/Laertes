# CAM Standard

This file defines CAM extraction-specific evidence and checks. Apply
[source-trust-policy.md](source-trust-policy.md) for source authority.

## Verified structure

CAM extraction is template-coupled. Production actions commonly:

1. receive info;
2. set or identify an extraction file;
3. build an EEx-style string template;
4. read workbook cells through runtime helpers such as @cell. and
   @cell_date.;
5. emit a structured application/entity payload for extraction.

Observed payloads contain nested entities and lists, including repeated
applicants, financial records, bank accounts, and analysis records. The
cardinality and exact output path must be defined per target template.

## Reusable patterns

1. EEx-style cell mapping — PROVISIONAL (ER-013). Reuse the idea of keeping
   workbook reads inside the template only when the Dash environment confirms
   the helper names and return types.
2. Explicit extraction manifest — APPROVED TECHNICAL PRACTICE. Before writing
   code, record template file, sheet, cell or row range, output path,
   conversion, and empty-value policy. The repository supports this
   traceability practice even when helper behavior remains provisional.
3. Collection normalization before emission — PROVISIONAL (ER-007).
   Normalize nil, singleton maps, and lists only when the target association
   permits those cardinalities; do not hide malformed input.
4. Defensive display formatting — UNCERTAIN for global reuse (ER-014). Test
   any fallback string, number, date, or money conversion in the target
   extraction/export path before approving it.

## Safe example

This is a reference-only example from a development configuration. The file
name, sheet name, coordinates, and output fields are not reusable:

    info = %{info | extract_file: "input.xlsx"}

    template = ~S"""
    {
      "loan_requirement": {
        "applied_loan_amount": "<%= @cell.("input:D28") %>"
      }
    }
    """

The safe reusable lesson is to keep the mapping explicit and traceable. Never
copy input:D28 or the output path without confirming the target workbook and
application schema.

## Program/client-specific components

Keep these tied to the named template and policy:

- workbook filename, extension, version, sheet names, coordinates, row ranges,
  hidden sheets, and named ranges;
- output entity paths, field names, UDF labels, and association cardinality;
- date, amount, percentage, boolean, enum, and blank-cell conversions;
- row filtering, duplicate handling, source precedence, and empty-value policy;
- the extraction stage, export permission, owner, and downstream consumer.

## Common mistakes

- Treating a similar workbook as equivalent without comparing sheets and
  coordinates.
- Producing malformed JSON because an EEx value contains quotes or unexpected
  types.
- Reading a date with a text helper or treating money units as plain numbers.
- Using List.first where multiple applicants or records are required.
- Dropping empty rows without a documented rule, or emitting empty rows as
  real entities.
- Assuming a helper exists because another deployment uses it.
- Testing only a populated happy path.

## Required validation

For each extraction manifest:

- verify the exact template file and every sheet/coordinate or row range;
- evaluate the action in Dash or the available test runtime;
- assert valid output structure against the target entity schema and UDF paths;
- test missing cells, blank cells, malformed numbers, dates, amounts, booleans,
  malformed rows, zero rows, one row, and multiple rows;
- compare extracted values against a fixture workbook and record conversions;
- verify output attachment, filename, stage, and permission behavior;
- run validate_cam.py and cross_file_validate.py.

A static EEx parse is necessary but cannot establish helper availability or
runtime conversion semantics.

## Forbidden assumptions

Do not invent cell coordinates, sheet names, helpers, entity paths, output
fields, row cardinality, conversion rules, attachment behavior, or a universal
empty-value policy. Do not infer template compatibility from filenames.

## Evidence sources

- Evidence register analysis/evidence_register.md: ER-007, ER-013, ER-014,
  ER-020.
- Production sources: config/pratam/pratam_choice_bc_program/actions/cam_extraction.exs,
  config/samfin/mudra_samfin_bc_program/actions/cam_extraction.exs,
  config/default_program_templates/stages/credit_appraisal_cam_extraction_1.exs,
  config/evfinserv/EV-ISF/actions/cam_extraction.exs, and
  Demo Configs/demo-originator.mannjal/Lender - 3 [UBL]/cam_extraction.exs.
- Development corroboration:
  Demo Configs/Devel.mannjal/BRE Ownbook/action/cam_extraction.exs.

