# Eligibility Assessment Programs — Logic, Inputs, Rendering, and BRE Alignment

## Purpose

This document is the consolidated technical reference for the Eligibility Check implemented in:

- `UBL_udc.exs` — `run_eligibility_bre_ast`
- `bre.exs` — the actual BRE policy evaluation

It documents:

1. where each input is captured;
2. how values are normalized and aggregated;
3. the calculation used for ITR, GTP, GRP-SEP, GST, and BKP;
4. which values appear in the unified comparison table;
5. how the selected program and disbursement preview are rendered; and
6. where the UDC preview and actual BRE currently agree or differ.

> Important: the Eligibility Check in `UBL_udc.exs` is a render-time preview. It does not persist its calculated eligible amount, FOIR, DSCR, or verdict into BRE output fields. The actual BRE independently reads the application and evaluates `bre.exs`.

---

## 1. End-to-end execution model

### Eligibility Check preview

1. The stage opens the action encoded in `run_eligibility_bre_encoded`.
2. The decoded action receives the complete `application`.
3. Shared values are collected from Loan Requirement, Business Info, Financials, Banking, Credit Info, and GST.
4. `compute_program` runs five times:
   - ITR
   - GTP
   - GRP (mapped to stored selection `GRP-SEP`)
   - GST
   - BKP
5. Each result is normalized into the same comparison-table row set.
6. The Programs tab renders one matrix:

   `Field | ITR | GTP | GRP | GST | BKP`

7. The Disbursement Preview tab uses the selected program.

### Actual BRE

1. `bre.exs` reads `info.application`.
2. It reads `loan_requirement.udfd["Assessment Program*"]`.
3. It resolves a system surrogate using loan amount, sourcing channel, and state.
4. It evaluates loan structure, eligibility, bureau, verification, banking, program gates, KYC, and deviations.
5. It renders the BRE sections and final status.

The actual BRE does not currently reuse the five `compute_program` results from the UDC preview.

---

## 2. Common utility and value handling

### Atom/string key handling

The preview uses a `get2` helper, so both atom and string forms are accepted:

```elixir
Map.get(record, :field_name) || Map.get(record, "field_name")
```

### UDF handling

Custom fields are read from:

```elixir
record.udfd["Exact UDF Name"]
```

UDF names are case-sensitive and must match Band D exactly.

### Money normalization

Core Money/Ecto amounts are stored in paise and converted to rupees:

```text
rupees = money.amount / 100
```

Numeric UDF values are treated as already being in rupees.

### Missing values

- Missing display values render as `—`.
- Some calculations treat missing values as zero.
- A missing prerequisite can result in:
  - no calculated eligible amount;
  - a `Fail` preview verdict;
  - or a calculation using a zero fallback, depending on the program.

---

## 3. Entity selection and aggregation

The preview combines entities in this order:

1. sole proprietorships;
2. partnership firms;
3. companies.

It then sets:

```text
first_entity = first entity in the combined list
```

### Values read only from `first_entity`

- Business Info
- Financial Info
- latest and previous financial years
- P&L
- Balance Sheet
- ITR

### Values intended to aggregate across all entities

- Banking analyses
- Existing loans
- Credit information
- GST analyses
- Bank-account ages

### Important current limitation

The UDC preview currently looks for banking analyses directly under each entity. In the master schema and actual BRE, banking analyses are nested under:

```text
entity
  → financial_info
    → bank_accounts
      → banking_analysis
```

Therefore, preview banking values may render as `—` even when Banking Analysis data exists. The actual BRE follows the nested path.

---

## 4. Input source inventory

### 4.1 Loan Requirement

Resource: `application.loan_requirement`

| Input | Storage | Used for |
|---|---|---|
| Requested Loan Amount | `applied_loan_amount` | Shared requested amount for all programs |
| ROI | `applied_loan_interest` | EMI and present-value calculations |
| Tenure | `applied_loan_tenure` | EMI and present-value calculations |
| Assessment Program* | `udfd` | Selects ITR/GTP/BKP/GRP-SEP/GST for BRE |
| GTP Turnover Basis | `udfd` | Chooses Banking credit or ITR basis for GTP |
| Borrowing Constitution* | `udfd` | Constitution fallback |

All five preview programs use the same Requested Loan Amount, ROI, and Tenure.

### 4.2 Business Info

Resources:

- `sole_proprietorship_business_info`
- `partnership_firm_business_info`
- `company_business_info`

| Input | Storage | Used by |
|---|---|---|
| Constitution* | `udfd` | Bureau display/gate |
| Assessed Annual Turnover | `udfd` | ITR, GTP, churn |
| Industry Classification | `udfd` | Margin lookup |
| Industry Margin % | `udfd` | Margin fallback |
| GTP Margin Source | `udfd` | GTP margin selection |
| GST Margin Source | `udfd` | GST margin selection |
| USL from promoters | `udfd` | ITR leverage |
| USL to promoters | `udfd` | ITR leverage |
| Positive PAT last 2 years | `udfd` | ITR and GST deviation |
| Positive TNW last 2 years | `udfd` | ITR deviation |
| Business Growth | `udfd` | GST deviation |

### Industry margin resolution

The preview first tries:

```text
Industry Classification
  → eligibility_industry_margin_pct_by_label
  → configured margin %
```

If no classification margin is found, it uses `Industry Margin %`.

Margin source handling:

| Source option | Current preview behavior |
|---|---|
| Industry | Classification margin, then manual margin |
| Manual | Manual `Industry Margin %` |
| Financial | Currently manual margin, then industry margin |

`Financial` does not yet derive margin from P&L.

### 4.3 ITR and Financials

The preview reads `*_itr_and_financials`, sorts records by `financial_year` descending, and defines:

- `latest_fy` — first record after sorting;
- `prev_fy` — second record.

| Internal value | Source |
|---|---|
| Total revenue | P&L `total_revenue` |
| PAT | P&L `profit_after_tax` |
| Cash profit | P&L `cash_profit` |
| EBITDA/EBIDTA | P&L debits |
| Interest | P&L debits `interest_expense` |
| Depreciation + amortisation | P&L debits native field |
| Director remuneration | P&L debits `director_remuneration` |
| Total debt | Balance Sheet `total_debt` |
| Total liabilities | Balance Sheet `total_liabilities` |
| TNW | Balance Sheet UDF `Tangible Net Worth`, then `total_equity` |
| ITR filing date | ITR `itr_filing_date` |
| House-property income | ITR `house_property` |
| Other income | ITR `income_from_other_sources` |

### Current financial-data caveats

1. Financials are taken only from `first_entity`.
2. Financial years are sorted as strings, not parsed into a canonical year.
3. P&L CAM input fields may not persist native derived totals such as `total_revenue`, `profit_after_tax`, or `cash_profit`; if those totals are not saved elsewhere, preview values may be missing.
4. Depreciation UDF values added for some constitutions are not included in the preview’s `dep_amort` read; it currently reads only native depreciation/amortisation fields.
5. Sole-proprietor salary UDF is not used as the `director_rem` component in ITR DSCR.

### 4.4 Banking

The preview attempts to derive:

| Internal value | Current preview source/formula |
|---|---|
| Banking credit amount | Sum of `business_credits` |
| Net credit transaction count | Sum of `total_credits - contra_credits` |
| Credit transactions | Sum of `no_of_credit_transactions` |
| ABB | Arithmetic mean of all `average_bank_balance` values |
| I/W returns | Sum of `no_of_iw_cheque_returns` |
| O/W returns | Sum of `no_of_ow_cheque_returns` |
| Account vintage | Maximum `account_age` |

The actual BRE uses nested Financial Info → Bank Accounts → Banking Analysis records.

### 4.5 Existing obligations

Resources:

- `sole_proprietorship_existing_loans`
- `partnership_firm_existing_loans`
- `company_existing_loans`

Preview behavior:

1. Find loans where `obligated_for_foir` is true.
2. If at least one loan is flagged, sum only flagged loans.
3. If none is flagged, sum all loans.
4. Sum `monthly_obligations`.

This produces `existing_emi`.

### 4.6 Bureau

| Value | Source |
|---|---|
| CIBIL | Native `credit_score` |
| CMR | Credit Info UDF `CMR Rank (1-10)` |

Preview gate:

| Constitution | Gate |
|---|---|
| Sole Proprietorship | Minimum CIBIL across records ≥ 680 |
| Partnership | Minimum CIBIL across records ≥ 680 |
| Company | Maximum CMR across records ≤ 7 |

Partnership’s use of the Sole Proprietor CIBIL rule is marked for policy confirmation.

### 4.7 GST

Resource path:

```text
entity
  → *_gst
    → *_gst_returns
      → *_gst_analysis
```

| Internal value | Source |
|---|---|
| GST turnover 12M | UDF `GST Turnover 12M`; fallback `gross_sales` |
| Cash sales validated | UDF `Cash Sales Validated` |

The fallback reads `gross_sales`, which is the company field. Sole Proprietorship and Partnership use `turnover`; their UDF therefore needs to be populated for the current preview to find GST turnover reliably.

---

## 5. Shared formulas

### 5.1 EMI

```text
monthly_rate = ROI / 12 / 100

EMI =
  principal × monthly_rate × (1 + monthly_rate)^tenure
  ----------------------------------------------------
             (1 + monthly_rate)^tenure - 1
```

Calculation returns no value when:

- amount is missing or ≤ 0;
- ROI is missing or ≤ 0; or
- tenure is missing or ≤ 0.

### 5.2 Eligible principal from monthly repayment capacity

```text
Eligible Principal =
  monthly_capacity × ((1 + monthly_rate)^tenure - 1)
  --------------------------------------------------
       monthly_rate × (1 + monthly_rate)^tenure
```

Used by GTP, GRP, GST, and BKP.

### 5.3 Fixed FOIR

| Program | Amount threshold | Fixed FOIR |
|---|---:|---:|
| GTP | ≤ ₹30 lakh | 65% |
| GTP | > ₹30 lakh | 60% |
| GRP | ≤ ₹15 lakh | 65% |
| GRP | > ₹15 lakh | 60% |
| GST | ≤ ₹20 lakh | 65% |
| GST | > ₹20 lakh | 60% |

### 5.4 Preview loan bands

| Program | Minimum | Maximum |
|---|---:|---:|
| ITR | ₹10 lakh | ₹50 lakh |
| GTP | ₹10 lakh | ₹50 lakh |
| GRP-SEP | ₹10 lakh | ₹20 lakh |
| GST | ₹10 lakh | ₹25 lakh |
| BKP | ₹10 lakh | ₹20 lakh |

Going outside a band creates a deviation; it does not cap the preview eligible amount.

### 5.5 Churn

For ITR/GTP/GRP/GST:

```text
churn % =
  banking_credit_amount
  --------------------- × 100
  assessed turnover OR latest P&L revenue
```

For BKP:

```text
churn % =
  latest P&L revenue
  ------------------ × 100
  banking_credit_amount
```

Current preview uses `business_credits` for `banking_credit_amount`. The actual BRE uses `total_credits - contra_credits`.

---

## 6. ITR assessment program

### Purpose

ITR is implemented as a DSCR/gate-based preview.

### Inputs

- Requested amount, ROI, tenure
- Latest PAT
- Latest depreciation/amortisation
- Latest interest expense
- Latest director remuneration
- Existing EMI
- Latest and previous total revenue
- Latest TNW
- Latest total liabilities or total debt
- USL from/to promoters
- Assessed turnover
- Banking credits
- I/W and O/W cheque returns
- Positive PAT and TNW flags
- Bureau

### Profit available for DSCR

```text
Profit for DSCR =
  PAT
  + depreciation/amortisation
  + interest
  + 60% of director remuneration
```

### DSCR

```text
annual existing debt service = existing EMI × 12
annual proposed debt service = proposed EMI × 12

DSCR =
  Profit for DSCR
  -----------------------------------------
  annual existing + annual proposed service
```

### Revenue growth

```text
growth % = (latest revenue / previous revenue - 1) × 100
```

### Leverage

```text
leverage =
  total liabilities OR total debt
  --------------------------------
  TNW + USL from - USL to
```

### Current eligible amount behavior

The current conditional returns the Requested Loan Amount in every non-nil branch. Therefore:

```text
ITR preview eligible amount = requested amount
```

even when DSCR is below 0.90. DSCR only affects deviations/verdict; it does not calculate or reduce eligibility.

### ITR deviations

| Condition | Deviation |
|---|---|
| Assessed turnover < ₹3 crore | Turnover deviation |
| DSCR < 1.00 | DSCR deviation |
| Revenue growth < 10% | Growth deviation |
| Leverage ≥ 4.00 | Leverage deviation and preview hard fail |
| Churn < 80% | Churn deviation |
| I/W returns > 5 | Return deviation |
| O/W returns > 10 | Return deviation |
| Positive PAT last 2 years = No | PAT deviation |
| Positive TNW last 2 years = No | TNW deviation |
| Amount outside ₹10–50 lakh | Band deviation |
| Bureau gate fails | Bureau deviation and preview hard fail |

---

## 7. GTP assessment program

### Turnover basis

If `GTP Turnover Basis = ITR`:

```text
turnover considered =
  assessed annual turnover
  OR latest P&L revenue
```

Otherwise:

```text
turnover considered =
  banking credit amount
  OR assessed annual turnover
```

### Income and eligibility

```text
business income =
  turnover considered × margin % / 100

annual disposable =
  business income + house-property income + other income

monthly net disposable =
  annual disposable × fixed FOIR % / 100 / 12
  - existing EMI

eligible amount =
  present value of monthly net disposable
```

### Actual FOIR

```text
actual FOIR % =
  existing EMI + proposed EMI
  --------------------------- × 100
  annual disposable / 12
```

### ABB/EMI

```text
ABB/EMI = ABB / proposed EMI
```

Required multiple:

- 1.3 when amount ≤ ₹20 lakh;
- 1.5 when amount > ₹20 lakh.

### GTP deviations

| Condition | Deviation |
|---|---|
| Assessed turnover < ₹3 crore | Turnover deviation |
| Actual FOIR > fixed FOIR | FOIR deviation |
| ABB/EMI < required multiple | ABB deviation |
| Churn < 80% | Churn deviation |
| Amount outside ₹10–50 lakh | Band deviation |
| Bureau gate fails | Bureau deviation and preview hard fail |

---

## 8. GRP-SEP assessment program

The calculation key is `GRP`, while the saved Assessment Program value is `GRP-SEP`.

### Receipts

```text
receipts =
  latest P&L total revenue
  + cash sales validated
```

### Income and eligibility

```text
annual disposable =
  receipts + ITR other income

monthly net disposable =
  annual disposable × fixed FOIR % / 100 / 12
  - existing EMI

eligible amount =
  present value of monthly net disposable
```

### Actual FOIR

```text
actual FOIR % =
  existing EMI + proposed EMI
  --------------------------- × 100
  annual disposable / 12
```

### ABB/EMI

```text
ABB/EMI = ABB / proposed EMI
required multiple = 1.5
```

### GRP-SEP deviations

| Condition | Deviation |
|---|---|
| Receipts < ₹80 lakh | Receipts deviation |
| PAT < ₹2.5 lakh | PAT deviation |
| Actual FOIR > fixed FOIR | FOIR deviation |
| ABB/EMI < 1.5 | ABB deviation |
| Churn < 50% | Churn deviation |
| Amount outside ₹10–20 lakh | Band deviation |
| Bureau gate fails | Bureau deviation and preview hard fail |

The table also shows latest/previous ITR filing dates.

---

## 9. GST assessment program

### Assessed business income

```text
maximum assessed income =
  GST turnover 12M × margin % / 100
```

If PAT exists:

```text
capped business income =
  minimum(maximum assessed income, PAT × 1.5)
```

If PAT is missing, maximum assessed income is used without the PAT cap.

### Income and eligibility

```text
annual disposable =
  capped business income
  + house-property income
  + other income

monthly net disposable =
  annual disposable × fixed FOIR % / 100 / 12
  - existing EMI

eligible amount =
  present value of monthly net disposable
```

### Actual FOIR

```text
actual FOIR % =
  existing EMI + proposed EMI
  --------------------------- × 100
  annual disposable / 12
```

### GST deviations

| Condition | Deviation |
|---|---|
| GST turnover < ₹3 crore | Turnover deviation |
| Actual FOIR > fixed FOIR | FOIR deviation |
| Churn < 90% | Churn deviation |
| Business Growth = Negative | Growth deviation |
| Positive PAT last 2 years = No | PAT deviation |
| Amount outside ₹10–25 lakh | Band deviation |
| Bureau gate fails | Bureau deviation and preview hard fail |

---

## 10. BKP assessment program

BKP is an ABB/EMI-capacity model, not an income/FOIR model.

### Required ABB/EMI multiple

| Requested amount | Required multiple |
|---|---:|
| ≤ ₹10 lakh | 1.2 |
| > ₹10 lakh and ≤ ₹15 lakh | 1.5 |
| > ₹15 lakh | 2.0 |

### Eligibility

```text
actual ABB/EMI =
  ABB / proposed EMI

eligible EMI =
  ABB / required multiple

eligible amount =
  present value of eligible EMI
```

### BKP deviations

| Condition | Deviation |
|---|---|
| ITR revenue ÷ banking credit < 50% | Churn deviation |
| Maximum account age < 24 months | Vintage deviation |
| Credit transaction count < 15 | Transaction-count deviation |
| Actual ABB/EMI < required multiple | ABB deviation |
| Amount outside ₹10–20 lakh | Band deviation |
| Bureau gate fails | Bureau deviation and preview hard fail |

---

## 11. Preview verdict logic

After program calculations:

```text
Pass
  = no deviations and eligible amount exists

Fail
  = bureau-gate deviation
    OR ITR leverage message contains ≥ 4.0

Pass-with-dev
  = one or more deviations, but no preview hard fail

Fail
  = all remaining cases
```

All preview deviation messages currently route to `Managing Director`.

This is simplified UI behavior and is not the same as the actual BRE deviation matrix, which routes deviations by L1/L2/L3 policy.

---

## 12. Unified comparison-table row matrix

Legend:

- `Shared` — populated for every program;
- `Calculated` — program-specific calculation;
- `—` — rendered as not applicable/missing for that program.

| Comparison row | ITR | GTP | GRP | GST | BKP |
|---|---|---|---|---|---|
| Min band | Shared | Shared | Shared | Shared | Shared |
| Max band | Shared | Shared | Shared | Shared | Shared |
| Requested amount | Shared | Shared | Shared | Shared | Shared |
| Eligible amount (preview) | Requested amount | PV of net disposable | PV of net disposable | PV of net disposable | PV of eligible EMI |
| ROI % | Shared | Shared | Shared | Shared | Shared |
| Tenure (months) | Shared | Shared | Shared | Shared | Shared |
| EMI | Requested EMI | Requested/eligible EMI | Requested/eligible EMI | Requested/eligible EMI | Requested EMI |
| FOIR / Coverage | DSCR | Actual FOIR | Actual FOIR | Actual FOIR | ABB/EMI |
| Bureau | Shared | Shared | Shared | Shared | Shared |
| Existing EMI (mo) | Shared | Shared | Shared | Shared | Shared |
| Profit for DSCR | Calculated | — | — | — | — |
| DSCR (post-disb) | Calculated | — | — | — | — |
| Revenue growth YoY % | Calculated | — | — | — | — |
| TNW | Calculated | — | — | — | — |
| TOL/(TNW+USL−USLto) | Calculated | — | — | — | — |
| Turnover basis | — | Calculated | — | — | — |
| Turnover considered | — | Calculated | — | — | — |
| Receipts considered | — | — | Calculated | — | — |
| GST turnover 12M | — | — | — | Calculated | — |
| Margin source / % | — | Calculated | — | Calculated | — |
| Business income | — | Calculated | — | — | — |
| Max assessed (capped 150% ITR) | — | — | — | Calculated | — |
| Annual disposable | — | Calculated | — | — | — |
| Fixed FOIR % | — | Calculated | Calculated | Calculated | — |
| Actual FOIR % | — | Calculated | Calculated | Calculated | — |
| Net disposable (mo) | — | Calculated | Calculated | Calculated | — |
| ABB | — | Calculated | — | — | Calculated |
| ABB/EMI | — | Calculated | Calculated | — | — |
| Required ABB/EMI | — | Calculated | 1.5 | — | Calculated |
| Actual ABB/EMI | — | — | — | — | Calculated |
| Eligible EMI (ABB÷req) | — | — | — | — | Calculated |
| Banking credit amount | — | — | — | — | Calculated |
| Credit txn count (net) | — | — | — | — | Calculated |
| Account vintage (mo) | — | — | — | — | Calculated |
| Churn % | Calculated | Calculated | Calculated | Calculated | — |
| ITR t/o ÷ banking % | — | — | — | — | Calculated |
| I/W / O/W returns | Calculated | — | — | — | — |
| ITR filing L/P | — | — | Calculated | — | — |
| Business growth | — | — | — | Calculated | — |
| VERDICT | Shared | Shared | Shared | Shared | Shared |
| Selected for BRE? | Shared | Shared | Shared | Shared | Shared |
| Deviations | Shared | Shared | Shared | Shared | Shared |

### Calculated but not currently rendered in a dedicated row

- GRP computes `annual_disp`, but the `Annual disposable` row currently remains `—` for GRP.
- GST computes `annual_disp`, but the `Annual disposable` row currently remains `—` for GST.
- GST does not render an ABB/EMI row.

---

## 13. Rendering details

### Programs tab

The Programs tab contains:

1. current Assessment Program text;
2. a `table_form` for:
   - Assessment Program*;
   - GTP Turnover Basis;
3. the unified comparison table;
4. explanatory preview notes.

The selector saves back to `loan_requirement.udfd`.

### Comparison table construction

Each program initially returns:

```text
program
program_key
min_loan
max_loan
eligible_amount
proposed_amount
roi
tenure
emi
foir_or_coverage
verdict
deviations
selected
extra_rows
```

The renderer:

1. creates all standard row labels with `—`;
2. merges program-specific `extra_rows`;
3. merges shared/base metrics;
4. emits one table row per label and one column per program.

### Program selection

Stored values:

- ITR
- GTP
- BKP
- GRP-SEP
- GST

Internal preview mapping:

```text
GRP → GRP-SEP
```

### Disbursement Preview

The selected result is:

```text
selected program
OR ITR when no program is selected
```

Loan amount:

```text
selected requested amount
OR selected eligible amount
OR zero
```

Because all programs normally have a requested amount, the disbursement preview generally uses the Requested Loan Amount rather than the calculated eligible amount.

Fee formulas:

```text
processing fee =
  saved Processing fee amount
  OR loan amount × fee percentage

PF GST =
  processing fee × PF GST % / 100

total processing fees =
  processing fee + PF GST

net disbursement =
  loan amount
  - insurance
  - document charge
  - total processing fees

total repayment P+I =
  EMI × tenure

total repayment overall =
  repayment P+I
  + processing fee
  + document charge
  + insurance
```

Defaults:

- PF GST = 18% when missing;
- Document Charge = ₹2,500 when no matching fee record exists.

---

## 14. UDC preview versus actual BRE

### High-level alignment

| Area | UDC preview | Actual BRE | Alignment |
|---|---|---|---|
| Assessment Program source | Loan Requirement UDF | Same | Aligned |
| Amount/ROI/tenure | Loan Requirement native fields | Same | Aligned |
| Five separate program calculations | Yes | No | Not aligned |
| GRP-SEP handling | Internal GRP mapping | Accepted selection value | Partially aligned |
| Eligible amount persistence | No | Reads UDF `Eligible Loan Amount` | Not aligned |
| Bureau | Constitution-specific gate | Evaluates CIBIL and CMR rows | Not aligned |
| FOIR | Program-specific GTP/GRP/GST | One generic non-BKP FOIR formula | Not aligned |
| BKP | ABB/PV model | BKP switches FOIR to ABB/EMI display/gate | Partially aligned |
| Churn | Program-specific floors | 80% non-BKP, 50% BKP | ITR/GTP/BKP aligned; GRP/GST differ |
| Banking credits | `business_credits` | `total_credits - contra_credits` | Not aligned |
| ABB | Average across analyses | First positive ABB found | Not aligned |
| Existing EMI inclusion | Flagged-only if any; otherwise all | Includes true or nil; excludes false | Not aligned |
| Loan bands | Program-specific | Surrogate/band based on amount/channel/state | Not aligned |
| Deviation routing | Every message → MD | Deviation matrix L1/L2/L3 | Not aligned |
| Verdict | Pass/Pass-with-dev/Fail | Rule rows + hard fails/deviations/incomplete | Not aligned |

### 14.1 Actual BRE program behavior

The actual BRE recognizes:

- ITR
- GST
- GTP
- BKP
- GRP-SEP

However, the selected program only materially switches the main calculation when:

```text
program == BKP
```

For non-BKP programs, the actual BRE uses a common FOIR calculation:

```text
assessed annual income =
  min(
    assessed turnover × industry margin %,
    ITR business profit × 150%
  )

assessed monthly income =
  assessed annual income / 12

FOIR =
  proposed EMI + existing EMI
  ---------------------------
  assessed monthly income
```

The actual BRE therefore does not currently implement distinct ITR DSCR, GTP turnover-basis, GRP receipts, or GST-turnover calculations.

### 14.2 Eligible amount difference

UDC preview:

- calculates an ephemeral program eligible amount;
- does not save it.

Actual BRE:

```text
final amount =
  loan_requirement.udfd["Eligible Loan Amount"]
  OR applied loan amount
```

Consequences:

1. selecting a program does not transfer its preview eligible amount to the BRE;
2. if `Eligible Loan Amount` is empty, the BRE assesses the applied amount;
3. the preview and BRE can show different eligible amounts and outcomes.

### 14.3 Loan-band difference

Preview bands are assessment-program-specific.

BRE bands come from a system surrogate:

- Retail 3–5L
- Retail 5–10L
- Core >10L
- Kerala
- DST

The surrogate is resolved from:

- amount;
- Sourcing Channel*;
- state.

It is not resolved from Assessment Program*.

### 14.4 Bureau difference

Preview:

- Sole/Partnership uses CIBIL;
- Company uses CMR;
- missing the applicable metric creates a hard-fail deviation.

BRE:

- creates a CIBIL rule row;
- creates a Commercial CMR rule row;
- treats missing values as Incomplete;
- uses the active surrogate threshold.

### 14.5 Banking-path difference

Preview currently attempts:

```text
entity → banking_analysis
```

BRE and schema use:

```text
entity
  → financial_info
    → bank_accounts
      → banking_analysis
```

This is the most likely reason for blank preview ABB, churn, returns, or transaction values despite captured banking data.

### 14.6 Churn difference

Preview:

- ITR 80%
- GTP 80%
- GRP 50%
- GST 90%
- BKP 50% inverse ratio

BRE:

- all non-BKP programs 80%;
- BKP 50% inverse ratio.

### 14.7 ABB/EMI difference

Preview:

- GTP: 1.3/1.5 by amount;
- GRP: 1.5;
- BKP: 1.2/1.5/2.0 by amount;
- compares actual ABB/EMI and raises a deviation.

BRE:

- threshold comes from the active surrogate;
- currently renders an interim Pass whenever ABB exists;
- does not actually compare `ABB / EMI` against the required multiple in the program-gate row.

---

## 15. Known risks and correction priorities

### Priority 1 — data-path correctness

1. Change preview banking traversal to Financial Info → Bank Accounts → Banking Analysis.
2. Use the same credit numerator as BRE (`total_credits - contra_credits`) or document why `business_credits` is required.
3. Read native `turnover` as the GST fallback for Sole Proprietorship and Partnership.
4. Confirm whether financial values should come from only the first entity or the borrower/selected business entity.

### Priority 2 — P&L derived-value availability

1. Confirm that `total_revenue`, `profit_after_tax`, `cash_profit`, and Balance Sheet totals are persisted.
2. If only CAM components are captured, derive those totals from their components in the Eligibility action.
3. Include Rental Income, Salary, and Depreciation UDF values in relevant calculations.

### Priority 3 — align preview and BRE

Choose one authoritative approach:

#### Option A — preview is authoritative

- extract shared calculation helpers;
- persist selected program eligible amount/FOIR/coverage;
- make BRE consume the same calculated result.

#### Option B — BRE is authoritative

- move all five program formulas into `bre.exs`;
- render the BRE-derived values in Eligibility Check;
- remove duplicate calculations from the UDC.

Maintaining two independent calculation engines risks inconsistent credit decisions.

### Priority 4 — policy confirmations

1. Partnership bureau rule: CIBIL only, CMR only, or both?
2. Exact numerator and period for churn.
3. Exact period for BKP credit-transaction count.
4. Financial-margin formula when Margin Source = Financial.
5. Whether GST income must always be capped by ITR income when ITR is missing.
6. Whether ITR eligibility should be calculated from DSCR capacity instead of echoing requested amount.
7. Whether all deviations should route to MD in preview or follow the BRE matrix.

---

## 16. Recommended source of truth

Until the preview and BRE are unified:

- treat the unified Eligibility table as an indicative comparison only;
- treat `bre.exs` as the decisioning and deviation-routing source of truth;
- do not use preview `Eligible amount` as a sanctioned amount;
- confirm BRE input completeness before relying on a Pass/Fail outcome.

---

## 17. Glossary

| Term | Meaning |
|---|---|
| ABB | Average Bank Balance |
| BKP | Banking Program |
| CIBIL | Consumer credit score |
| CMR | Commercial credit rank |
| DSCR | Debt Service Coverage Ratio |
| FOIR | Fixed Obligations to Income Ratio |
| GRP-SEP | Gross Receipts Program for self-employed professionals |
| GTP | Gross Turnover Program |
| GST | Goods and Services Tax turnover program |
| ITR | Income Tax Return assessment program |
| O/W | Outward cheque return |
| I/W | Inward cheque return |
| PAT | Profit After Tax |
| PV | Present value |
| TNW | Tangible Net Worth |
| TOL | Total Outside Liabilities |
| UDF | User-defined field stored under `udfd` |
| USL | Unsecured loan |
