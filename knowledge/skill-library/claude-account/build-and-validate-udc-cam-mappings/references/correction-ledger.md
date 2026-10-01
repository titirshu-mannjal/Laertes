# Correction and Mistake Ledger

This is the persistent negative-knowledge record. Read it before every task. Append entries only after the corrected behavior works in the actual system and the user explicitly confirms it.

Do not delete old entries. Mark them superseded and link the replacing entry when rules change.

## Entry schema

Use this exact structure for each confirmed correction:

```markdown
## CORR-YYYY-NNN — Short title

- Status: Active | Superseded
- Confirmed by: User
- Confirmation date: YYYY-MM-DD
- Scope: client / product / configuration version / entity / workflow
- Files and locations: exact file, sheet/cell, or UDC section
- Incorrect pattern: exact prior code, mapping, assumption, or behavior
- Failure symptom: upload/runtime/output effect
- Root cause: why the approach was wrong
- Approved correction: exact confirmed replacement
- Evidence: production result and user confirmation
- Prevention rule: check to apply before future work
- Regression test: old behavior must fail; corrected behavior must pass
- Supersedes / superseded by: correction ID or None
```

## Pending observations

Do not record suspicions or locally corrected drafts as confirmed ledger entries. Keep them in the task report under **Requires clarification**, **Invalid**, or **Provisionally validated** until production confirmation.

## Confirmed corrections

## CORR-2026-001 — Literal percent after an EEx expression is output formatting

- Status: Active
- Confirmed by: User through the production-correct Ardent reference set
- Confirmation date: 2026-08-10
- Scope: CAM EEx template rendering; apply only when the destination requires a visible percent suffix
- Files and locations: Approved `cam11.xlsx`, `CAM!C23` and `CAM!D23`
- Incorrect pattern: The diagnostic scanner treated `%` appearing after the closing `%>` delimiter as a suspicious trailing token
- Failure symptom: False-positive `trailing_percent_after_eex` findings on working mappings
- Root cause: Failure to distinguish the EEx closing delimiter from intended literal spreadsheet output text
- Approved correction: Accept `<%= expression %> %` and `<%= expression %>%` as valid template construction when the cell is intended to display a percentage; validate the expression and required output separately
- Evidence: The user designated the Ardent CAM/UDC pair as perfect; the approved CAM uses the pattern for ownership share display
- Prevention rule: Check delimiter balance only; do not flag a literal percent suffix by itself
- Regression test: Scanning the approved Ardent CAM must not emit `trailing_percent_after_eex`
- Supersedes / superseded by: None

## CORR-2026-002 — Guard nullable CAM collection mappings before selecting a record

- Status: Active
- Confirmed by: User
- Confirmation date: 2026-08-10
- Scope: Dash CAM export for the supplied sole-proprietorship UDC; collection-backed borrower sections only
- Files and locations: `UDV_udc - Copy1.exs`; `SoleProp_Export_Fields_Mapped.xlsx`; mappings for sole-proprietorship KYC, financial, bank-account, banking-analysis, GST, verification, credit-info, and existing-loan associations
- Incorrect pattern: Pipe a nullable association through a collection helper or call `List.first/2` / `first()` when the association can be `nil`
- Failure symptom: Export task terminates with `FunctionClauseError` at `List.first(nil, nil)`
- Root cause: Some UDC associations are `nil` at export time, and the collection helper evaluates before an outer blank fallback can run
- Approved correction: Read the exact UDC association, normalize it with `List.wrap/1`, then select with a guarded `case` and `Enum.at(list, 0) || %{}` before retrieving a scalar field
- Evidence: After replacing the unsafe collection access and removing internally unsafe helpers, the user confirmed that the CAM extracted successfully on 2026-08-10
- Prevention rule: Search every embedded EEx expression for direct or helper-mediated first-record access; require nil-safe normalization before record selection, and keep the final cell output scalar
- Regression test: Reject target expressions containing `List.first`, `|> first()`, or the known nullable collection helpers; accept exact-association access using `List.wrap` plus guarded `Enum.at`
- Supersedes / superseded by: None
