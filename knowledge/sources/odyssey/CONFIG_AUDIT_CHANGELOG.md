# Configuration Audit Change Log

Branch: `audit-cleanuup`

This ledger records the audit actionables implemented locally. Line references
are post-change line numbers. The commit hunks are the authoritative
line-by-line ledger; no Dash upload, deployment, push, or merge is implied.

## 2026-09-01 — Remove lender configuration family

Commit: pending

| Path | Change | Why |
| --- | --- | --- |
| `Demo Config V2/Demo Configs/demo-lender.mannjal/` | Deleted the complete directory: 74 tracked files and approximately 129,524 tracked lines, including lender UDCs, actions, RBAC, dashboards, templates, and copied program configurations. | Explicit user instruction to delete the entire `demo-lender.mannjal` folder. This is a repository-only deletion; no Dash records or external environments were changed. |

Intentionally untouched by this deletion: every path outside
`Demo Config V2/Demo Configs/demo-lender.mannjal/`, including the
`demo-originator.mannjal` configuration family, audit remediation commits,
Excel files outside the deleted folder, and the connected Dash environment.

The deletion is recoverable from Git history until the branch history is
rewritten or the commit is removed; it has not been pushed or merged.

## Audit findings versus changelog status

This matrix is the reconciliation between the findings in the tracked audit
report [`ODYSSEY_V2_CONFIG_AUDIT.md.pdf`](ODYSSEY_V2_CONFIG_AUDIT.md.pdf) and
the changes recorded below.

| Audit finding | Changelog status | Evidence / boundary |
| --- | --- | --- |
| Sarvam credential committed in B SBL workflow | **Partially addressed** | Literal removed from source and runtime lookup added in `0b9a58d`; revocation/rotation and reachable Git-history purge were not performed. |
| Decentro credential bundle committed in onboarding workflow | **Partially addressed** | Literal removed from source and managed-secret lookup added; provider rotation and reachable Git-history purge were not performed. |
| DigiLocker public quick tunnel, token in URL, and insecure callback behavior | **Verified** | Public fallback removed, HTTPS `PHX_HOST` required, and bearer-style token path construction removed in `0b9a58d`; an actual DigiLocker callback was verified to reach the intended HTTPS endpoint. |
| Raw UPI, bank, IFSC, identity, request/response, and e-sign data logged, persisted, or rendered | **Partially addressed** | Debug output was reduced in `16f510d`; five FOS bank-account tables now mask account numbers in `932d05b`. Persistence was intentionally not changed, and other rendered payloads remain pending. |
| Customer-shaped `cam.xlsx` fixture | **Intentionally untouched** | Excel workbooks were explicitly excluded; no workbook or workbook-derived persisted data was changed. |
| Malformed C WC task tuples | **Addressed locally** | The originator C WC `capture_activation_details**` task was missing its description, shifting the group and later fields; the tuple was restored to the supported nine-item shape. The deleted lender-side tuple was not repaired because its configuration was intentionally deleted. |
| Flat action fields in legacy UDCs | **Closed by scope removal** | A rescan of the 12 live UDC files found no remaining flat action fields. The previously identified candidates were in the deleted `Lender - 3 [UBL]`, `Lender - 4 [SBL]`, `Lender [A] Co-lending Program`, and `Lender [C] BC Program` configuration folders; no action tuples were restructured. |
| Event sources with incorrect return contracts or conflicting origin | **Addressed locally** | Updated all ten audited event sources so task-creation results are deliberately ignored and `info` is the final expression; aligned both Ardent task configurations to `task_origin: :events`. |
| OPS checklist inversion | **Untouched / pending** | No checklist logic was changed. |
| Gold-loan LTV result discarded by block-local rebinding | **Addressed locally** | Rebound the complete bullet conditional to outer `info`; the explicit non-bullet branch returns unchanged `info`. |
| Stage-handler stale stages, swallowed errors, or plaintext links | **Untouched / pending** | No stage movement implementation was changed. |
| 812 `IO.inspect` AST nodes across 68 files | **Addressed locally** | The remaining 46 active AST-level calls in 14 files were removed. A repository-wide AST rescan now reports zero active `IO.inspect` calls; commented/textual references in excluded candidate configurations were not treated as executable calls. |
| Hard-coded signer identities and e-sign routing | **Intentionally untouched** | The explicitly excluded signer/placeholder candidate configurations were not edited. |
| Legacy dashboard TODOs, IDs, or stale routing | **Addressed locally** | Migrated the two executable originator task dashboards to portable JSON. Pending Tasks now scopes its queries to shared FOS/B SBL and reads actual task stages; Task Load also reads actual task stages without a shared hard-coded sequence. |
| Supply Chain task order `0` / `45` | **Intentionally retained / not a defect** | This is an event-oriented UDC file. The non-contiguous order is intentional so newly originating tasks can be accommodated without renumbering existing event-driven tasks. No task order was changed. |
| Office external links and personal metadata | **Intentionally untouched / pending** | Per user instruction, the P2.1 Office changes were reverted. Excel and Office files remain unchanged, including the two HSBC external-link workbooks and author metadata. |
| Stale archive | **Partially addressed** | The specifically approved stale ZIP was deleted; no workbook regeneration or broader archive rebuild was performed. |
| RBAC malformed permission nesting | **Addressed locally** | Corrected the malformed child-permission shape in 50 live tracked RBAC files, including six remaining `partnership_firm_gst_analysis` entries. The deleted lender-side RBAC files were not repaired because their configuration family was intentionally deleted. |
| RBAC stale stage names | **Addressed locally** | Reconciled the approved stale EV, HSBC MSME, Micro Term Loan, Supply Chain checker, Ardent UBL L1/L2/L3, and Devel BRE maker stage keys with their owning UDCs. `Create Application` and other action permissions were preserved as actions; maker/checker parity was not changed. |
| RBAC maker/checker separation | **Intentionally untouched** | Per user instruction, these are demo configurations and the current maker/checker overlap is acceptable for this scope. No role permissions or separation behavior was changed. |
| Runtime behavior proof in connected Dash | **Not performed** | Local syntax checks only; nothing was uploaded, deployed, or runtime-verified by these commits. |

## 2026-09-01 — Actionable 1: contain credentials and public callback exposure

Commit: `0b9a58d Harden credentials and remove stale archive`

| File | Lines changed | Why |
| --- | ---: | --- |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Sarvam Workflow/cam_pdf_extraction_workflow.exs` | 83, 91–92, 277–285, 321–324 | Removed the embedded Sarvam credential; load `SARVAM_API_CONFIG/DEFAULT` at runtime and fail closed when the managed key is missing or blank. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Workflow Refernces/onboarding_journey_workflow_inline_api.exs` | 12–23, 133, 343, 352–359 | Removed the embedded Decentro VerifyPay bundle and temporary fallback; require `DECENTRO_VERIFY_PAY_CONFIG/DEFAULT` and an HTTPS base URL. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Workflow Refernces/digilocker_onboarding_workflow_inline_api.exs` | 932–942, 944 | Removed the public trycloudflare fallback and stopped placing a bearer token in the callback URL path; require an explicit HTTPS `PHX_HOST` and use the registration id as the callback path identifier. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender [A] Co-lending Program.zip` | deleted | Removed the stale archive containing duplicated configuration material after verifying it was a valid ZIP. |

Validation: all three edited workflow sources passed `Code.string_to_quoted!`; `git diff --check` passed.

## 2026-09-01 — Actionable 2, approved scope: remove sensitive debug inspection

Commit: `16f510d Redact debug inspection output`

The active `IO.inspect(...)` calls were removed or reduced to their original
value expression when the value was part of a pipeline. This preserves the
calculation/rendering value while preventing UPI, banking, credit, identity,
document, e-sign, application, and provider-shaped data from being printed.
String-only progress markers were also removed. The 42 files below contain all
changes in this commit; every changed hunk is an `IO.inspect` removal or the
corresponding pipeline identity replacement.

### Changed files

- `Demo Config V2/Demo Configs/demo-lender.mannjal/A UBL/bre_summary.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/A UBL/ndc.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/B SBL/actions/bre.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator - 3 [UBL]/ndc.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator - 3 [UBL]/udc.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator - 4 [SBL]/Documents Generated-6.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator - 4 [SBL]/udc.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator [A] Co-lending Program/Documents Generated-6.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator [A] Co-lending Program/create_query.ex`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator [A] Co-lending Program/ndc.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator [A] Co-lending Program/query_notification.ex`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator [A] Co-lending Program/stage_movements.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator [A] Co-lending Program/udc.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator [A] Co-lending Program/update_query.ex`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator [B] BC Program/ndc.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/Originator [B] BC Program/udc.exs`
- `Demo Config V2/Demo Configs/demo-lender.mannjal/TASKS - Lender Eligibility Program/bre_summary.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/A UBL/bre_summary.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/actions/bre.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/C WC/action/bre_summary.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/FOS/bre_summary.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/HSBC - Mannjal/Lender Catch-all/lender_identification_summary.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/HSBC - Mannjal/MSME Onboarding/bre.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Housing Finance/bre_and_cam_extraction.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender - 3 [UBL]/ndc.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender - 3 [UBL]/udc.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender - 4 [SBL]/Documents Generated-6.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender - 4 [SBL]/udc.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender [A] Co-lending Program/create_query.ex`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender [A] Co-lending Program/ndc.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender [A] Co-lending Program/query_notification.ex`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender [A] Co-lending Program/stage_movements.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender [A] Co-lending Program/udc.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender [A] Co-lending Program/update_query.ex`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender [C] BC Program/ndc.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Lender [C] BC Program/udc.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/MicroTremLoan/bre_summary.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Muthoot HF/bre.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/Muthoot HF/bre1.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/TASKS - Lender Eligibility Program/bre_summary.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/corporate_banking/bre_summary.exs`
- `Demo Config V2/Demo Configs/demo-originator.mannjal/corporate_banking/ndc.exs`

Validation: 42 changed Elixir files passed quoted-syntax parsing; `git diff
--check` passed with CRLF-aware whitespace handling; no Excel files changed.

## 2026-09-01 — Repair malformed originator C WC task tuple

Commit: pending

| File | Lines changed | Why |
| --- | ---: | --- |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/C WC/udc.exs` | `17661` | Added the missing task description to `capture_activation_details**`, restoring the required `[order, stub, name, description, group, assignments, actions, dependencies, deadline]` structure. Also corrected the visible `actvation`/`disbursals` wording while preserving the task’s intended behavior. |

Validation: the edited source passed quoted-syntax parsing and the focused diff
was checked. No Dash upload or runtime execution was performed.

## 2026-09-01 — Repair B SBL BRE return contract

Commit: pending

| File | Lines changed | Why |
| --- | ---: | --- |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/actions/bre.exs` | `13009–13010` | Added an `else` branch returning `info` to the intentionally disabled APR-details block. Without it, the final `if false do` expression evaluated to `nil`, causing the BRE action to return the wrong runner value. |

Validation: the edited source passed quoted-syntax parsing and `git diff
--check`. No Dash upload or runtime execution was performed.

## 2026-09-01 — Document Supply Chain Finance task-order exception

No source change.

| File | Audit location | Reason recorded |
| --- | ---: | --- |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Supply Chain Finance/supply_chain_udc.exs` | `20697–20698` | The `0` and `45` task orders are intentional in this event-oriented file. The gap allows newly originating tasks to be accommodated without renumbering existing event-driven tasks. The audit finding is therefore retained as an explained exception, not corrected. |

## 2026-09-01 — Repair legacy dashboard IDs and Ardent stage routing

Commit: pending

| File | Lines changed | Why |
| --- | ---: | --- |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Dashboards/Originator Pending Tasks Dashboard.ex` | `6–10` | Removed the stale-ID TODO and replaced the two legacy product IDs with the current shared FOS and B SBL product IDs used by the live originator source files. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Dashboards/Originator Task Load Dashboard.ex` | `3–7` | Applied the same current product scope so task-load results do not query the retired product IDs. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/ardent_ubl/fos.exs` | `1308`, `1337–1355`, `1364` | Replaced copied A UBL stage gates with Ardent’s actual `Application Creation`, `Data Validation`, `Credit Decisioning`, and `Sanction Docs & Hand-off` stages. This prevents edit locking from depending on stages absent from the Ardent UDC. |

Validation: all three edited Elixir sources passed quoted-syntax parsing and
`git diff --check`. No dashboard migration, Dash upload, or runtime execution
was performed.

## 2026-09-01 — Rendered-only minimization: bank-account tables

Commit: `932d05b Mask account numbers in FOS tables`

| File | Lines changed | Why |
| --- | ---: | --- |
| `Demo Config V2/Demo Configs/gold_loans/fos_gold_loans.exs` | 64–72, 1962, 2041 | Added a local display helper and masked account numbers in both bank-account tables to `****` plus the last four digits. Form layouts remain unchanged. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/ardent_ubl/fos.exs` | 96–104, 7156, 7250 | Same rendered-table masking for this FOS variant; no save/persistence path changed. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/ardent_ubl/fos_v2.exs` | 92–100, 5734, 5828, 8737, 8873 | Same masking across all four rendered bank-account table cells in this FOS variant. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/FOS/fos.exs` | 64–72, 2712, 2794 | Same rendered-table masking; account-entry form definition remains untouched. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/fos.exs` | 64–72, 2690, 2772 | Same rendered-table masking; account-entry form definition remains untouched. |

This change is deliberately rendered-only: it changes values passed to FOS
`text` cells, not database writes, workflow state, application fields,
attachments, provider payloads, or any other persisted data. The five edited
FOS sources passed `Code.string_to_quoted!` and `git diff --check` passed.

### Intentionally untouched in this rendered-only change

- All persisted data: database records, application fields, UDF/UDS values,
  workflow state, workflow inputs/outputs, raw provider responses, audit
  records, and attachments.
- Extraction templates and any source that controls what is saved from a
  provider response or workbook.
- All Excel and Office files, including `cam.xlsx`, the HSBC input workbooks,
  and their metadata or external links.
- All signer-identity and placeholder candidate configurations, including
  their e-sign routing and remaining commented/textual `IO.inspect` references.
- All non-FOS UDC render columns, BRE/NDC summary tables, generated document
  templates, export payload definitions, and dashboard definitions.
- Dash environment records, credential revocation/rotation, and Git-history
  rewriting. These require separate authorization and/or external operations.

### Explicitly excluded from this actionable

- Excel workbooks were not edited.
- The 31 signer/placeholder candidate files were not edited, including their
  existing commented/textual `IO.inspect` references. Their 314 remaining textual occurrences require
  a separate review because the approved scope explicitly excluded those
  configurations.
- Hard-coded signer/placeholder remediation remains pending.

## Pending audit actionables

- Redaction/minimization of persisted UPI, bank, IFSC, identity,
  provider-response, and e-sign payloads (explicitly untouched).
- Remaining rendered UPI, IFSC, identity, provider-response, e-sign, phone,
  email, address, export, and generated-document payloads outside the five
  account-number FOS tables changed in `932d05b`.
- Replacement of customer-shaped workbook data with verified synthetic
  fixtures; Excel files are currently intentionally out of scope.
- Review or regeneration of the stale archive beyond the explicitly deleted
  ZIP.
- Signer/placeholder remediation, pending explicit approval to touch those
  candidate configurations.

## Exact line-level audit commands

Use these commands to inspect every old/new line hunk recorded by Git:

```sh
git show --format= --unified=0 0b9a58d
git show --format= --unified=0 16f510d
```

## 2026-09-01 — P1.8 remove remaining active IO.inspect calls

Commit: pending

The 46 remaining AST-level calls were removed. Standalone value dumps and
fixed progress markers were deleted; rendered `section(...)` expressions were
kept by removing only their `|> IO.inspect(...)` wrappers.

| File | Audit lines removed | Why |
| --- | ---: | --- |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/TASKS - Lender Eligibility Program/lender_summary.exs` | `1024, 1174, 1186, 1219, 1242, 1279, 1298, 1307, 1314, 1628, 1716, 1727, 1735, 1737, 1754, 1783, 2066, 2069, 2088, 2091, 2449, 2452` | Removed banking, document, financial, e-sign, and progress dumps; preserved the three rendered section calls as their final expressions. |
| `Demo Config V2/Demo Configs/Devel.mannjal/BRE Ownbook/udc.exs` | `5988, 6400` | Removed custom e-sign and KFS e-sign debug output. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/A UBL/udc.exs` | `12275, 12683` | Removed custom e-sign and KFS e-sign debug output. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/udc.exs` | `12362, 12770` | Removed custom e-sign and KFS e-sign debug output. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/BRE Ownbook/udc.exs` | `5988, 6400` | Removed custom e-sign and KFS e-sign debug output. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/EV vehicle/ckers_udc.exs` | `11721, 12129` | Removed custom e-sign and KFS e-sign debug output. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/FOS/udc.exs` | `10917, 11325` | Removed custom e-sign and KFS e-sign debug output. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Housing Finance/UDV_udc.exs` | `12355, 12765` | Removed custom e-sign and KFS e-sign debug output. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/MicroTremLoan/udc.exs` | `11698, 12106` | Removed custom e-sign and KFS e-sign debug output. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Muthoot HF/udc.exs` | `13205, 13615` | Removed custom e-sign and KFS e-sign debug output. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/TASKS - Lender Eligibility Program/udc.exs` | `10859, 11267` | Removed custom e-sign and KFS e-sign debug output. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/gold_loans/udc.exs` | `12104, 12512` | Removed custom e-sign and KFS e-sign debug output. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/HSBC - Mannjal/MSME Onboarding/udc.exs` | `2046` | Removed company e-sign debug output. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/corporate_banking/company_udc.exs` | `2108` | Removed company e-sign debug output. |

Validation: repository-wide Elixir AST scan reports
`ACTIVE_IO_INSPECT_TOTAL=0`; all edited sources parsed successfully and
`git diff --check` passed. No logger replacement was needed because no removed
call was required operational logging.

## 2026-09-01 — P2.1 Office external links and personal metadata

Status: Intentionally untouched / pending per user instruction.

The attempted P2.1 changes were discarded. All 31 Office containers were
restored to their pre-P2.1 repository state. No workbook cells, formulas,
document text, external-link parts, or author metadata were retained from that
attempt.

## 2026-09-01 — P2.2 correct audit report reference and statuses

Commit: pending

| File | Change | Why |
| --- | --- | --- |
| `ODYSSEY_V2_CONFIG_AUDIT.md.pdf` | Added the supplied audit report to the repository. | Makes the changelog’s audit source reference tracked and reviewable on the branch. |
| `CONFIG_AUDIT_CHANGELOG.md` | Updated the audit reference and statuses for P1.8 and P2.1; retained explicit deferred, accepted-exception, and out-of-scope boundaries. | Keeps the audit findings reconciled with the actual reduced cleanup scope and distinguishes local fixes from runtime or operational follow-up. |

No Dash upload, deployment, credential rotation, Git-history rewrite, or
connected-runtime verification was performed by these changes.

## 2026-09-01 — Fix six remaining malformed RBAC child permissions

Commit: pending

| File | Lines changed | Why |
| --- | ---: | --- |
| `Demo Config V2/Demo Configs/Devel.mannjal/BRE Ownbook/rbacs/admin_role.exs` | `171` | Wrapped the `partnership_firm_gst_analysis` child permission in the required nested child-list structure. |
| `Demo Config V2/Demo Configs/Devel.mannjal/BRE Ownbook/rbacs/maker_role.exs` | `178` | Wrapped the `partnership_firm_gst_analysis` child permission in the required nested child-list structure. |
| `Demo Config V2/Demo Configs/Devel.mannjal/BRE Ownbook/rbacs/task_manager_role.exs` | `165` | Wrapped the `partnership_firm_gst_analysis` child permission in the required nested child-list structure. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/gold_loans/rbac/checker_role.exs` | `161` | Wrapped the `partnership_firm_gst_analysis` child permission in the required nested child-list structure. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/gold_loans/rbac/maker_role.exs` | `161` | Wrapped the `partnership_firm_gst_analysis` child permission in the required nested child-list structure. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/gold_loans/rbac/task_manager_role.exs` | `162` | Wrapped the `partnership_firm_gst_analysis` child permission in the required nested child-list structure. |

Validation: all six RBAC sources passed `Code.string_to_quoted/2` and
`git diff --check`. No Dash upload, deployment, or runtime authorization test
was performed.

## 2026-09-01 — P1.5 reconcile RBAC stage keys with owning UDCs

Status: Fixed locally; commit pending

| File | Current lines changed | Why |
| --- | ---: | --- |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/EV vehicle/rbacs/checker_role.exs` | `10–12, 164–166` | Replaced `Credit & Income Assessment`, `Credit Decision`, and `Documentation & Mandates` with the UDC stages `Credit Assessment`, `Approval`, and `Documentation and Mandates`. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/HSBC - Mannjal/MSME Onboarding/rbacs/maker_role.exs` | `269–273` | Replaced seven legacy permission-map keys with the six current UDC stages while preserving the maker role’s permissions. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/HSBC - Mannjal/MSME Onboarding/rbacs/checker_role.exs` | `269–273` | Applied the same six current UDC stage keys to preserve intentional maker/checker parity. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/MicroTremLoan/rbac/checker_role.exs` | `9–12, 313–316` | Replaced legacy CAM/lender stage names with `Application Review`, `Credit Approval`, `Document Preparation`, and `Pre-Disbursal Validation`; retained `Create Application` as an action permission. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/MicroTremLoan/rbac/task_manager_role.exs` | `9–12, 311–314` | Applied the same current Micro Term Loan stages to the task-manager role. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Supply Chain Finance/rbacs/tm_checker.exs` | `9, 303–308` | Removed the inactive `Insurance Coverage` stage key from the checker action list and permission map. Maker stage keys were left unchanged. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/ardent_ubl/rbacs/l1_approver.exs` | `8, 12–13, 186` | Removed absent `Pre-Disbursal Compliance`, `Disbursal`, and `Deviation Management` keys; retained the five exact UBL UDC stages. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/ardent_ubl/rbacs/l2_approver.exs` | `8, 12–13, 186` | Applied the same exact five-stage UBL permission set. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/ardent_ubl/rbacs/l3_approver.exs` | `8, 12–13, 186` | Applied the same exact five-stage UBL permission set. |
| `Demo Config V2/Demo Configs/Devel.mannjal/BRE Ownbook/rbacs/maker_role.exs` | `10–11, 304–305` | Replaced unrelated legacy stage names with the UDC’s `Data Review and Approval` and `Business Rule Evaluation` stages, retaining `Application Creation`. |

P1.4’s six nested child-permission fixes remain recorded above; no further
P1.4 change was needed in this pass. Validation: all ten P1.5 RBAC sources
passed quoted-syntax parsing and `git diff --check`. The approved action
permission `Create Application` was retained and was not converted into a
stage key. Intentional maker/checker parity was preserved. No Dash upload,
deployment, or runtime authorization test was performed.

## 2026-09-01 — Refresh B SBL workflow references from Ardent UBL

Commit: pending

| B SBL path | Source / change | Why |
| --- | --- | --- |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Workflow Refernces/business_pan_verification_workflow.exs` | Replaced with `ardent_ubl/fos_workflows/business_pan_verification_workflow.exs` | Keep the B SBL workflow reference aligned with the newer maintained workflow configuration. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Workflow Refernces/gst_extraction_workflow.exs` | Replaced with `ardent_ubl/fos_workflows/gst_extraction_workflow.exs` | Adopt the newer workflow implementation and runtime integration bindings. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Workflow Refernces/gstr_ocr_workflow.exs` | Replaced with `ardent_ubl/fos_workflows/gstr_ocr_workflow.exs` | Adopt the newer entity-aware GSTR OCR workflow behavior. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Workflow Refernces/itr_ocr_pull_workflow.exs` | Replaced with `ardent_ubl/fos_workflows/itr_ocr_pull_workflow.exs` | Use the current ITR review, submission, and polling workflow configuration. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Workflow Refernces/kyc_verification_workflow.exs` | Replaced with `ardent_ubl/fos_workflows/kyc_verification_workflow.exs` | Align KYC workflow behavior and current runtime bindings. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Workflow Refernces/pan_kyc_id_link_status_workflow.exs` | Replaced with `ardent_ubl/fos_workflows/pan_kyc_id_link_status_workflow.exs` | Use the updated PAN/Aadhaar terminology and workflow configuration. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Workflow Refernces/phone_to_udyam_workflow.exs` | Replaced with `ardent_ubl/fos_workflows/phone_to_udyam_workflow.exs` | Adopt the newer entity-aware phone-to-Udyam workflow behavior. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Workflow Refernces/udyam_extraction_workflow.exs` | Replaced with `ardent_ubl/fos_workflows/udyam_extraction_workflow.exs` | Align Udyam extraction updates and current runtime integration bindings. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Workflow Refernces/digilocker_onboarding_workflow_inline_api.exs` | Deleted | Remove the inline API workflow; no corresponding replacement exists in `ardent_ubl/fos_workflows`. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/B SBL/Workflow Refernces/onboarding_journey_workflow_inline_api.exs` | Deleted | Remove the inline VerifyPay workflow; no corresponding replacement exists in `ardent_ubl/fos_workflows`. |

Intentionally untouched: `WORKFLOW_CONFIGS.md` and all unrelated B SBL files.
The eight replacement workflow sources passed `Code.string_to_quoted/2`. No
Dash upload, deployment, or runtime execution was performed.

## 2026-09-01 — P1.6 preserve the gold-loan bullet LTV check result

Commit: pending

| File | Current lines changed | Why |
| --- | ---: | --- |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/gold_loans/extraction/loan_summary.exs` | `1221–1228` | Rebound the complete bullet conditional to the outer `info` so the passed/failed LTV check reaches the subsequent summary. The explicit non-bullet branch returns unchanged `info`, preserving prior behavior for non-bullet loans. |

Validation: the source passed `Code.string_to_quoted/2` and `git diff --check`.
No Dash upload, deployment, persistence change, or runtime execution was
performed.

## 2026-09-01 — P1.3 repair event return contracts

Commit: pending

| File | Current lines changed | Why |
| --- | ---: | --- |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Supply Chain Finance/Events/invoice_raising.exs` | `169, 179` | Deliberately ignored the task-creation result and returned EventRunner `info` after the event branch. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Supply Chain Finance/Events/disbursal_details_created_repayment_task.exs` | `509, 519` | Deliberately ignored the task-creation result and returned EventRunner `info` after the event branch. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/HSBC - Mannjal/EXIM Lender - 1/invoice_raising.exs` | `169, 179` | Deliberately ignored the task-creation result and returned EventRunner `info` after the event branch. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/HSBC - Mannjal/EXIM Lender - 1/disbursal_details_created_repayment_task.exs` | `509, 519` | Deliberately ignored the task-creation result and returned EventRunner `info` after the event branch. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/HSBC - Mannjal/samfin_mudra_invoice_created_event (1).exs` | `168, 178` | Deliberately ignored the task-creation result and returned EventRunner `info` after the event branch. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/MicroTremLoan/micro_term_deviation_handling_event.exs` | `412, 421` | Deliberately ignored each event-created task result and returned EventRunner `info` after the outer event logic. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Muthoot HF/disbursal_details_pre_sanction_deviation_event.exs` | `563, 574` | Deliberately ignored each event-created task result and returned EventRunner `info` after the outer event logic. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Muthoot HF/property_ownership.exs` | `1529, 1540` | Deliberately ignored each event-created task result and returned EventRunner `info` after the property-event logic. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/ardent_ubl/events/deviations_handling_event.exs` | `400, 403, 414` | Aligned task metadata and forced origin to `:events`, ignored the task result, and returned EventRunner `info`. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/ardent_ubl/events/sister_concern_handling_event.exs` | `480, 483, 518` | Aligned task metadata and forced origin to `:events`, ignored the task result, and returned EventRunner `info` after all create/close branches. |

Validation: all ten event sources passed `Code.string_to_quoted/2`, each now
ends with `info`, and `git diff --check` passed. No event was uploaded,
triggered, retried, or runtime-verified.

## 2026-09-01 — P1.7 migrate legacy dashboard stage routing

Commit: pending

| File | Change | Why |
| --- | --- | --- |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Dashboards/Originator/05 Pending Tasks Dashboard.json` | Added the shared FOS/B SBL product scope to every query and removed dependence on a single cross-product stage sequence by reporting the stored active task stage. | Shared FOS has `Application Creation`, `CAM Creation`, and `Loan Eligibility`; B SBL has a different lifecycle. A product-scoped query cannot mislabel one product with the other product's stages. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Dashboards/Originator/06 Task Load Dashboard.json` | Added a portable replacement that groups active tasks by `tasks.stage_name` and maker status. | The dashboard now derives displayed stage labels from the owning product's task records instead of mapping absent legacy stages. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Dashboards/Originator Pending Tasks Dashboard.ex` | Deleted executable legacy source after migration. | Prevents the stale shared hard-coded route from remaining an executable dashboard definition. |
| `Demo Config V2/Demo Configs/demo-originator.mannjal/Dashboards/Originator Task Load Dashboard.ex` | Deleted executable legacy source after migration. | Prevents the stale stage-label mapping from remaining an executable dashboard definition. |

Validation: both portable JSON files passed `jq` parsing and Dash
`validate_dashboard` (`valid: true`). No dashboard was uploaded, created,
updated, or executed in the connected environment.
