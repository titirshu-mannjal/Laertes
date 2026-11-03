# Validation Checklists

Use the relevant sections and record each check as Pass, Fail, Not tested, or Not applicable.

## UDC structure

- Parse the Elixir source without executing it when a parser is available.
- Check exact UDF/UDL names, option values, task/form/action references, and client scope.
- Check duplicate or conflicting definitions and stale references.
- Check encoded AST producers and consumers where applicable.
- Check entity and constitution routing, permissions, required fields, fallbacks, and validation messages.
- Check that every source required by CAM is captured or calculated.

## CAM mappings

- Inventory every embedded EEx expression by sheet and cell.
- Check balanced EEx delimiters and parse inner Elixir where safely possible.
- Check exact atoms, strings, labels, associations, helpers, list indexes, and branch arrows.
- Check nil, empty-list, absent-UDF, wrong-type, and multiple-record behavior.
- Check applicant/co-applicant ordering and entity-specific branches.
- Check amount, percentage, boolean, identifier, and date representations.
- Distinguish literal text, EEx output, and Excel formulas.

## UDC-to-CAM reconciliation

- Match each CAM destination to a business definition.
- Locate the exact UDC capture/calculation and runtime path.
- Reconcile labels character-for-character, including spaces, punctuation, capitalization, and asterisks.
- Confirm client, product, program, entity, and version applicability.
- Trace reused values to every downstream destination.

## Excel dependencies

- Inspect workbook sheets, formulas, named ranges, validations, tables, hidden support areas, and lookup data.
- Trace direct and indirect precedents/dependents for changed cells.
- Check shifted ranges, broken references, off-by-one errors, and unintended circularity.
- Test formula behavior after template values are evaluated.
- Do not classify cached `#REF!`, `#VALUE!`, `#NAME?`, or `#DIV/0!` values as defects until their cause is established.

## Adversarial cases

- Missing application association or entity.
- Empty and multiple associated records.
- Wrong constitution or unexpected option value.
- Missing UDF key and nearly identical UDF labels.
- Applicant indexes beyond available borrowers.
- Zero, negative, blank, text-formatted, and unusually large numbers.
- Dates represented as Date, DateTime, ISO strings, Excel serials, or blanks.
- A syntactically accepted mapping that returns the wrong semantic value.
- A valid local change that breaks a different sheet or workflow.
- A pattern that conflicts with a confirmed ledger entry.

## Release gate

1. Draft created.
2. Local syntax and structural checks passed.
3. Cross-file reconciliation passed.
4. Adversarial cases passed or were explicitly marked not tested.
5. Targeted diff reviewed.
6. File uploaded successfully.
7. Runtime result matched expected dashboard and CAM values.
8. User explicitly confirmed correct behavior.

Only step 8 permits **Production validated** status.
