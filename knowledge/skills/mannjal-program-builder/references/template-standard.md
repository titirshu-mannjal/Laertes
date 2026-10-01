# Template Standard

This file defines template-specific evidence and checks. Apply
[source-trust-policy.md](source-trust-policy.md) for source authority rules.
CAM behavior belongs in [cam-standard.md](cam-standard.md); this file covers
the artifact contract and ownership.

## Verified structure

Repository programs keep templates inside a program/client area or an export
template directory. The usable contract is the exact artifact plus the
configuration that references it:

    template file
      -> exact filename and extension
      -> sheets/placeholders/coordinates
      -> CAM or export action
      -> output and permission mapping

The repository contains spreadsheet and document artifacts, including CAM,
application, loan-document, LSA, insurance, and e-Nach files. Similar names
occur across different clients, so names alone do not prove compatibility.

## Reusable patterns

1. Template manifest — APPROVED TECHNICAL PRACTICE. Record exact path or
   deployment filename, extension, owner, purpose, version, required fields,
   sheet/placeholder inventory, referencing action, and export permission.
2. Template/action co-validation — PROVISIONAL (ER-013, ER-020). Validate the
   artifact and its CAM/export action as one contract; a valid workbook or
   document by itself does not prove action compatibility.
3. Explicit required-field mapping — APPROVED TRACEABILITY PRACTICE. Every
   required output must map to one verified template location and one
   requirement or source field. Unmapped cells remain unresolved.
4. Renderer-first export proof — APPROVED VALIDATION PRACTICE. ZIP/XML
   integrity, office-suite reopen, placeholder scans, and successful upload
   prove only structural acceptance. An export is functionally validated only
   after the real Dash action renders it from representative application data,
   the generated file downloads and reopens, and its values match the mapping
   manifest.

These are documentation and validation patterns. They do not make a
client-specific artifact reusable.

## Safe example

Use a manifest like this before wiring an action:

    | Field | Evidence-backed value |
    |---|---|
    | Exact file | config/<verified-program>/<verified-template> |
    | Format | verified .xlsx, .xlsm, or .docx |
    | Owner | named client/program owner |
    | Consumer | verified CAM/export action |
    | Required mappings | explicit field-to-sheet/cell or placeholder list |
    | Permission | exact verified export permission |

The angle-bracket values are mandatory evidence slots, not values to guess.
For example, Lender CAM.xlsx and Lender CAM.xlsm are separate artifacts in the
repository; extension and path must remain exact.

## Program/client-specific components

Keep these isolated to the target artifact:

- filename, path, extension, workbook version, sheet names, cell coordinates,
  row ranges, named ranges, placeholders, and formatting;
- required fields, labels, document clauses, output filenames, and ownership;
- CAM extraction mappings, export destinations, permission names, and stage;
- client branding, lender wording, legal text, thresholds, and policy labels.

Do not substitute an application form, CAM, or loan document merely because its
filename is similar.

## Common mistakes

- Renaming or changing an extension without updating the action reference.
- Reusing coordinates from a workbook with a similar name.
- Adding a required field to configuration without adding its template mapping.
- Treating a blank cell, missing placeholder, or hidden sheet as equivalent to
  an intentionally empty value.
- Validating a document visually but not validating its data mappings.
- Calling an XLSX fixed because the package opens, expressions look valid, or
  Dash accepts the upload without exercising the export/download path.
- Rewriting target-proven cell expressions or OOXML storage mechanically and
  assuming syntactic equivalence means renderer equivalence.
- Shipping a template from a demo or development directory as production
  evidence.

## Required validation

For every referenced template:

- confirm the exact file exists at the expected deployment path;
- inspect workbook sheets, dimensions, coordinates, named ranges, or document
  placeholders;
- compare required fields with UDC, CAM, BRE, and export mappings;
- inventory every dynamic cell with its source path, helper/assign,
  transformation, cardinality rule, and blank policy;
- verify missing, blank, malformed, and multiple-record behavior where the
  template consumes data;
- execute the actual Dash export with a fresh representative application;
- download and reopen the generated artifact, then compare sentinel values in
  every mapped section and calculation with the manifest;
- repeat with missing optional values and maximum supported repeated records;
- verify owner, version, output filename, and export permission;
- run validate_cam.py, cross_file_validate.py, and applicable document or
  spreadsheet checks.

Record template drift as a release blocker when the action still points to an
old structure.

If the target render/download path is unavailable, report the export gate as
`BLOCKED` or `UNCERTAIN`. Never upgrade structural validation or upload
acceptance to functional or production validation.

## Forbidden assumptions

Do not invent filenames, sheets, coordinates, placeholders, extensions,
permission names, export behavior, or document semantics. Do not infer
compatibility from a matching filename, a copied workbook, or a visually
similar client template.

## Evidence sources

- Production inventory from README.md and repository paths under
  config/*/export_template*, config/*/export_templates*, and
  Demo Configs/*/template* or templates*.
- CAM coupling evidence register analysis/evidence_register.md: ER-013 and
  ER-020; template-specific limitations are also recorded in
  references/cam-standard.md.
- Representative production artifacts:
  config/capsafe/capsafe_samfin_bc_program/export_template/Application Form.docx,
  config/pratam/pratam_choice_bc_program/export_templates/CAM..xlsx,
  config/evfinserv/EV-ISF/export_templates/CAM.xlsx, and
  config/radian/radian_bc_program/export_templates/Home_ville_CAM.xlsx.
- Representative client/demo artifacts:
  Demo Configs/demo-lender.mannjal/B SBL/template/Lender CAM.xlsm and
  Demo Configs/demo-originator.mannjal/Lender [C] BC Program/templates/Lender CAM.xlsx.
