# Proven Lessons from the KreditVenture SBL Build

Use this reference for secured-business-loan, LAP, or collateral-backed
program work. These are engineering and workflow lessons proven while fixing
the KreditVenture SBL configuration; do not copy its client-specific policy
values into another program.

## Start from the approved shape

- When the user supplies a working UDC or RBAC template, copy it into the
  target program area before editing. Preserve its structure and runtime
  approach; do not replace it with a shorter configuration or rebuild from
  scratch.
- Keep the supplied templates read-only. Confirm their hashes or timestamps
  after the work so accidental edits are detected.
- Reuse a proven reference only for technical shape. Re-verify every entity,
  field, label, option, stage, permission, and action against the target
  policy and UDC.

## Keep artifact boundaries explicit

- UDC owns runtime forms, UDF, UDL, UDV, stages, tasks, and their action
  wiring. Deviation matrices, CAM extraction, and BRE rules belong in their
  separate files unless the user explicitly places them in the UDC scope.
- Do not add workflow tasks merely to represent a separate CAM, deviation, or
  BRE artifact. Combine related capture work when it is the same operator
  responsibility and keep the stage/task set policy-driven.
- For a secured product, retain the collateral and security workflow required
  by policy, but remove unrelated template branches such as vehicle or
  unsecured-loan-only associations when the target program does not use them.

## Build every supported entity path

- If the policy and UDC support multiple borrower entity types, check each one
  through the complete capture path: entity, KYC/KYB, business, credit,
  banking, financial/income, and verification records as applicable.
- Do not validate only the sole-proprietor path while companies or partnership
  firms exist in the borrower form. A role or form that omits a supported
  entity's nested path is incomplete even when the top-level entity appears.

## UDC form and renderer invariants

- A required-looking label is not required validation. Wire UDV into the form
  callback and test that an empty submission cannot save and a valid submission
  can save.
- For read-only review tasks, use the proven table shape: table headers and
  cells must be plain strings. Do not put nested `["text", ...]` descriptors
  inside table rows; that leaks raw `table/text` tokens into the UI.
- Apply `class:` only to renderer contexts that support attributes, such as
  supported text or layout components. Do not attach `class:` directly to
  list/table structures; Phoenix.HTML.Safe rejects those keyword tuples and
  the LiveView can enter a refresh loop.
- A review action should render a real, descriptive read-only summary of the
  stored data. It should not open a duplicated editable form; corrections go
  through the platform's query/revision mechanism.

## Workflow and RBAC alignment

- Reuse exact stage strings byte-for-byte across UDC, action configuration,
  RBAC, and event files. Legacy template stage names are not interchangeable
  with current UDC names.
- For the usual maker/checker/admin separation, give the maker write access
  to capture stages and supported borrower data, the checker explicit nested
  read access to maker-provided data plus write access only to lender-owned
  approval/collateral/sanction/security/disbursement records, and the admin
  full program access. Verify this against the product specification.
- Do not assume a top-level read permission inherits to nested records. Encode
  and check nested paths explicitly.
- Audit UDC actor/assignment references against the actual role names before
  release. A correct RBAC file is not wired if every UDC task still points to
  an unrelated administrator role.

## Validation and Dash release discipline

- Run static UDC/RBAC validation and a delimiter/syntax check before upload.
  Static success is necessary, not proof of authorization or renderer safety.
- After a UDC upload, create a fresh controlled test application. Existing
  applications may retain action snapshots and continue executing the old
  function binary.
- Exercise every review action and representative form paths, including empty
  data, one record, multiple records, nil optional data, and all supported
  entity types. Inspect the rendered DOM/output and runtime logs, not only the
  upload response.
- For Dash role writes, list the current roles first. Update an existing role
  with its exact id and latest `expected_updated_at`; create only when no
  matching role exists. Read the role list back and confirm names, filenames,
  and timestamps.
- Report `SYSTEM ACCEPTED` only for an accepted upload. Do not call it
  production validated without authorized end-to-end evidence.

## Work efficiently without losing evidence

- Parallelize independent file reads and static checks, then perform writes
  sequentially where versioning or record identity matters.
- Maintain a compact policy/reference summary so unchanged policy documents
  do not need to be reread on every edit, but reopen the authoritative source
  when the summary or source policy changes.
- Keep an uncertainty ledger. If a role path, renderer shape, actor syntax,
  or policy interpretation is not evidenced, stop that branch or mark it
  uncertain instead of filling the gap with a plausible-looking default.
