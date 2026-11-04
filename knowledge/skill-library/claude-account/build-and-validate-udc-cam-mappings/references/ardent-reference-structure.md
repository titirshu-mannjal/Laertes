# Ardent Reference Structure

Deterministic structural baseline for the approved Ardent reference set, recomputed and reconciled 2026-08-11 against the exact hashes in [reference-source-index.md](reference-source-index.md).

This file records **structure**, not approval. Knowing that a mapping occupies `CAM!C23` is not evidence that the same mapping belongs in another client's CAM.

## Verified baseline

| Measure | Value |
|---|---|
| UDC lines | 21,559 |
| CAM worksheets | 18 |
| Cells containing `<%` by any route | 2,248 |
| — authored mapping cells (shared-string / inline-string) | 1,414 |
| — cached formula results echoing mapping text | 834 |
| Complete `<%= … %>` expressions (all routes) | 2,268 |
| Unique normalised expressions | 1,423 |
| Formula cells carrying formula text | 7,176 |
| Shared-formula slave pointers (excluded above) | 1,553 |
| Cached error values in the unevaluated template | 1,039 |
| Scanner `review_flags` | empty |

### Counting reconciliation — do not re-litigate

Two figures have previously invited false alarms:

- **2,248 vs 1,414.** The scanner counts every cell whose displayed value contains `<%`. Of those, 1,414 are authored mappings; the remaining 834 are cells whose *cached formula result* echoes mapping text pulled by reference (792 on `Banking`, 39 on `Result Set`, 3 on `Temp`). The 834 are not editable mappings. Editing them is a defect.
- **7,176 vs 8,729.** A raw count of `<f>` elements yields 8,729. Subtracting 1,553 shared-formula slave pointers gives the 7,176 formula cells the scanner reports. Both are correct measurements of different things.

Cached `#VALUE!`, `#DIV/0!`, `#REF!`, and `#NAME?` values in an unevaluated template are template-state observations. Establish a cause before calling any of them a defect.

## Where mappings live

Authored mappings exist on **four sheets only**:

| Sheet | Authored mapping cells | Formula cells | Role |
|---|---|---|---|
| `CAM` | 186 | 42 | Credit-memo face: loan, applicant, business, credit, fee, sanction |
| `Input ` | 75 | 155 | Calculation inputs — **the trailing space in the sheet name is significant** |
| `Banking` | 828 | 1,703 | Bank-statement blocks; 25 distinct parameterised templates |
| `Liability Sheet` | 325 | 31 | Existing-loan and obligation rows |

Every other sheet derives its values through Excel formulas: `Score Card` (75), `Result Set` (201), `ITR-Program` (38), `GTP-Program` (43), `GRP-Program` (44), `GST-Program` (42), `BKP-Program` (23), `Sheet1` (7), `Temp` (6,325), and the static `Deviation`, `Margin`, `Workings1`, `Workings2`, `Sheet2`.

Consequence for a from-scratch build: a new field either lands on one of those four sheets, or it needs a new destination cell **and** its own downstream formula chain. Adding a mapping to a formula-only sheet without tracing dependents is a defect.

## Banking sheet shape

The 828 `Banking` cells collapse to **25 distinct templates** once the leading `row_index = N` and `account_index = A` bindings are parameterised: eleven templates × 72 cells, two × 12 cells, and twelve single-cell variants. Blocks are laid out at 18-row intervals (label rows 21/39/57/75/93/111). Reconstruct an individual cell by substituting its own indexes into the template; never retype the body from memory.

## Client-identifying literals

These cells carry Ardent/`ACPL UBL` values as static text and must be re-decided for any other client:

| Location | Literal | Kind |
|---|---|---|
| `CAM!C3` | `Unsecured Business loan` | Product label |
| `CAM!C4` | `GRP Program` | Program label |
| `Score Card!X7:X16` | `ACPL X – Default Grade` through `ACPL I – Highest Safety` | Ten-band internal grade scale |
| `Liability Sheet!E81` | `No. of Loans Ardent capital taking over if any` | Lender-named field |
| `ITR-Program!B12` | `Total Exposure from Ardent` | Lender-named field |
| `Deviation!B5` | 100 km catchment radius policy | Client credit policy |
| `Temp!A8`, `Temp!A303` | `GRP Program` | Lookup feed for program selection |

Absence from this list is not permission. Compare field by field; do not perform client-name substitution and call it a build.

## Observed defect candidate — not ledgered

`Banking!L22`, `L58`, and `L76` hold **static borrower account numbers** (16, 16, and 12 digits, unmasked) and `Banking!L40` holds a partially masked one, each directly beside an `Account No.` label whose sibling cells are all EEx mappings. `Banking!L21`, `L39`, `L57`, `L75`, `L93`, `L111` hold static account types (`Current`, `Overdraft`, `Savings`, `Savings`, `Overdraft`, `Cash Credit`). Blocks 6–7 (`L94`, `L112`) are empty.

Effect if unaddressed: every CAM rendered from this template displays those literals for every borrower, and cloning the template propagates them.

Status: **Invalid — pending user confirmation.** No `correction-ledger.md` entry may be created until the user confirms intent and a corrected mapping is proven in Dash. Do not silently repair the cells in a delivered copy without saying so.

## Unresolved cross-file labels

Five quoted `get("…")` labels in the CAM are not found verbatim in the UDC text: `Borrowing Constitution*`, `Business Accessibility / Area`, `Institution Type`, `Stability (Months)`, `Tenure`. Six others resolve. Text absence is **not** a defect — core fields, nested structures, and helper indirection all produce it. Trace the runtime path before judging, and record the outcome here when it is established.
