# Ardent UBL — Assessment Program Calculation Reference

## Purpose

This document describes the current **Eligibility Check** implementation in:

- `Demo Configs/demo-originator.mannjal/ardent_ubl/UBL_udc.exs`
- Task: `run_eligibility_bre`
- Workflow label: **Eligibility Check**
- Main calculation AST: approximately lines `15691–16843`
- Task registration: approximately line `17475`

It covers:

1. Entity and Constitution behavior.
2. Forms, sections, fields, and storage paths used by the calculators.
3. Shared calculations.
4. ITR, GTP, GRP-SEP, GST, and BKP program logic.
5. Derived values and output rows.
6. Deviation and hard-fail behavior.
7. Assessment Program selection and Disbursement Preview.
8. Current implementation limitations and mismatches.

> **Important:** These calculations are render-time previews. They recompute when the Eligibility Check task is opened and do not overwrite BRE-authored outcome fields such as System Surrogate, FOIR %, Eligible EMI, or Eligible Loan Amount.

---

## Contents

1. [High-level calculation flow](#1-high-level-calculation-flow)
2. [Constitution and entity behavior](#2-constitution-and-entity-behavior)
3. [Critical entity-scoping behavior](#3-critical-entity-scoping-behavior)
4. [Forms, sections, and fields](#4-forms-sections-and-fields)
5. [Shared normalization and formulas](#5-shared-normalization-and-formulas)
6. [Shared bureau logic](#6-shared-bureau-logic)
7. [Shared existing-EMI logic](#7-shared-existing-emi-logic)
8. [Assessment Program: ITR](#8-assessment-program-itr)
9. [Assessment Program: GTP](#9-assessment-program-gtp)
10. [Assessment Program: GRP-SEP](#10-assessment-program-grp-sep)
11. [Assessment Program: GST](#11-assessment-program-gst)
12. [Assessment Program: BKP](#12-assessment-program-bkp)
13. [Verdict and deviation logic](#13-verdict-and-deviation-logic)
14. [Comparison table outputs](#14-comparison-table-outputs)
15. [Assessment Program selection](#15-assessment-program-selection)
16. [Disbursement Preview](#16-disbursement-preview)
17. [Known implementation gaps](#17-known-implementation-gaps)
18. [Quick line reference](#18-quick-line-reference)

---

## 1. High-level calculation flow

```text
Application
├── application.udfd["Constitution"]
├── loan_requirement
│   ├── applied_loan_amount
│   ├── applied_loan_interest
│   ├── applied_loan_tenure (months)
│   └── udfd
│       ├── Assessment Program*
│       └── GTP Turnover Basis
├── sole_proprietorships
├── partnership_firms
├── companies
├── loan_application_fee
└── related financial, banking, GST, bureau, and existing-loan records
        │
        ▼
Normalize maps, lists, numbers, and Money values
        │
        ▼
Resolve Constitution and entity data sources
        │
        ▼
Build shared financial / banking / GST / bureau values
        │
        ▼
Run all five calculators
├── ITR
├── GTP
├── GRP
├── GST
└── BKP
        │
        ▼
Build comparison table
        │
        ▼
Mark Assessment Program* selection
        │
        ▼
Build selected-program Disbursement Preview
```

All five programs are calculated on every render. `Assessment Program*` determines:

- Which column is marked **Selected for BRE?**
- Which program is used by the Disbursement Preview.
- Which program is expected to run in the post-selection BRE flow.

---

## 2. Constitution and entity behavior

The application-level field is:

```elixir
application.udfd["Constitution"]
```

### 2.1 Constitution-to-form mapping

| Constitution selection | System forms opened | Sole-proprietorship form label | Coarse calculation type |
|---|---|---|---|
| `Proprietorship` | Sole Prop only | Individual/Sole Prop | Sole Proprietorship |
| `Self Employed professional` | Sole Prop only | Individual/Sole Prop | Sole Proprietorship |
| `Partnerships` | Sole Prop + Partnership | Authorized Signatory | Partnership |
| `Limited liability partnerships` | Sole Prop + Partnership | Authorized Signatory | Partnership |
| `One person companies` | Sole Prop + Company | Authorized Signatory | Company |
| `Private limited companies` | Sole Prop + Company | Authorized Signatory | Company |
| `Public limited companies` | Sole Prop + Company | Authorized Signatory | Company |
| Unset / unknown | All three | Individual/Sole Prop | Entity-list fallback |

### 2.2 Are there separate formulas for each entity type?

No.

The ITR, GTP, GRP, GST, and BKP formula branches are shared across:

- Sole Proprietorship
- Partnership Firm
- Company

Entity type changes:

1. Association names used to find data.
2. Which record becomes `first_entity`.
3. Bureau rule: CIBIL versus CMR.
4. Which capture forms are available.

---

## 3. Critical entity-scoping behavior

### 3.1 Entity order

The calculator builds:

```elixir
entities =
  sole_proprietorships ++
  partnership_firms ++
  companies
```

It then selects:

```elixir
first_entity = List.first(entities)
```

Therefore, a Sole Proprietorship record always has priority over Partnership and Company records.

### 3.2 Primary-only data

The following data is read only from `first_entity`:

- Business Info UDFs.
- Financial Info.
- ITR & Financials rows.
- Profit and Loss.
- Balance Sheet.
- ITR details.

This has an important effect:

| Application type | Typical first entity | Likely primary calculation source |
|---|---|---|
| Proprietorship / SEP | Sole proprietor applicant | Sole proprietor |
| Partnership / LLP | Authorized Signatory Sole Prop | Authorized Signatory, not Partnership Firm |
| Company | Authorized Signatory Sole Prop | Authorized Signatory, not Company |

For Partnership and Company applications, business and financial information stored on the actual Partnership/Company sibling record may be ignored.

### 3.3 Nest fallback order

On `first_entity`, Business Info is searched in this order:

```text
sole_proprietorship_business_info
→ partnership_firm_business_info
→ company_business_info
```

Financial Info is searched in this order:

```text
sole_proprietorship_financial_info
→ company_financial_info
→ partnership_firm_financial_info
```

The Business Info and Financial Info fallback orders are therefore different.

### 3.4 Aggregated data

The following inputs aggregate across all records in `entities`:

- Banking analyses.
- Business credits.
- Average Bank Balance.
- Cheque returns.
- Bank account ages.
- GST analyses.
- Existing loans and monthly obligations.
- Credit scores.
- CMR ranks.

---

## 4. Forms, sections, and fields

### 4.1 Shared field map

| Task / area | Form or section | Fields consumed | Programs |
|---|---|---|---|
| Loan Requirement | Loan Requirement | Requested Loan Amount, ROI, Tenure (months) | All |
| Eligibility Check → Programs | Select Assessment Program* / GTP Turnover Basis | Assessment Program*, GTP Turnover Basis | Selection, GTP |
| Credit Assessment → Business Information | Business Info | Assessed Annual Turnover, Industry Classification, Industry Margin %, margin sources, USLs, PAT/TNW flags, Business Growth | ITR, GTP, GST, churn |
| Financials & Income | ITR & Financials | Financial Year, ITR Filing Date, House Property, Income from Other Sources | ITR, GTP, GRP, GST, BKP |
| Financials & Income | Profit and Loss | Total Revenue, PAT, Interest, Depreciation, Director Remuneration | ITR, GRP, GST, BKP |
| Financials & Income | Balance Sheet | Tangible Net Worth, Total Equity, Total Liabilities, Total Debt | ITR |
| Banking Analysis | Analysis / Credits / Hygiene / Bank Accounts | Business Credits, ABB, cheque returns, transaction counts, account age | All |
| Credit Info | Bureau + Existing Loans | Credit Score, CMR Rank, Monthly Obligations, Obligated for FOIR | All |
| GST Returns | GST Turnover / GST Analysis | GST Turnover 12M, Gross Sales, Cash Sales Validated | GRP, GST |
| Fees | Loan Application Fee | Processing fee, Insurance, Documentation Charge, PF GST % | Disbursement Preview |

### 4.2 Loan Requirement

#### Core fields

| UI purpose | Core field |
|---|---|
| Requested Loan Amount | `loan_requirement.applied_loan_amount` |
| ROI | `loan_requirement.applied_loan_interest` |
| Tenure (months) | `loan_requirement.applied_loan_tenure` |

#### Eligibility Programs UDFs

| Field | Storage | Options |
|---|---|---|
| Assessment Program* | `loan_requirement.udfd["Assessment Program*"]` | ITR, GTP, BKP, GRP-SEP, GST |
| GTP Turnover Basis | `loan_requirement.udfd["GTP Turnover Basis"]` | Banking credit, ITR |

`GTP Turnover Basis` defaults to `Banking credit` in the calculation when unset.

### 4.3 Business Info

The following UDFs are defined on all three business-info families:

- `sole_proprietorship_business_info.udfd`
- `partnership_firm_business_info.udfd`
- `company_business_info.udfd`

| Exact field name | Used by |
|---|---|
| Assessed Annual Turnover | ITR deviation, GTP turnover fallback, churn denominator |
| Industry Classification | GTP/GST margin lookup |
| Industry Margin % | GTP/GST manual or fallback margin |
| USL from promoters | ITR leverage |
| USL to promoters | ITR leverage |
| Positive PAT last 2 years | ITR/GST deviation |
| Positive TNW last 2 years | ITR deviation |
| GTP Margin Source | GTP |
| GST Margin Source | GST |
| Business Growth | GST |

### 4.4 ITR & Financials / Profit and Loss / Balance Sheet

For each available ITR & Financials row, the calculator derives:

| Derived key | Source |
|---|---|
| Financial year | `financial_year` |
| Total revenue | P&L `total_revenue` |
| PAT | P&L `profit_after_tax` |
| Cash profit | P&L `cash_profit` |
| EBITDA | Debits `ebidta` or `ebitda` |
| Interest | Debits `interest_expense` |
| Depreciation / amortisation | Debits `depreciation_and_amortisation` or US spelling |
| Director remuneration | Debits `director_remuneration` |
| Total debt | Balance Sheet `total_debt` |
| Total liabilities | Balance Sheet `total_liabilities` |
| TNW | Balance Sheet UDF `Tangible Net Worth`, fallback `total_equity` |
| ITR filing date | ITR `itr_filing_date` |
| House Property | ITR `house_property` |
| Other Income | ITR `income_from_other_sources` |

Rows are sorted by:

```elixir
to_string(financial_year)
```

in descending order.

- First row = latest financial year.
- Second row = previous financial year.

This is string sorting, not explicit financial-year parsing.

### 4.5 Banking

| Derived value | Source |
|---|---|
| Banking Business Credits | Sum of nested `business_credits` across all banking analyses |
| Net credit count display | Sum of `total_credits - contra_credits` |
| ABB | Mean of `average_bank_balance` across all banking analyses |
| Inward returns | Sum of `no_of_iw_cheque_returns` |
| Outward returns | Sum of `no_of_ow_cheque_returns` |
| Maximum account age | Maximum `account_age` across all bank accounts |
| Raw credit transaction count | Sum of `no_of_credit_transactions` |

### 4.6 GST

GST analyses are collected from all entities.

| Derived value | Source |
|---|---|
| GST Turnover 12M | UDF `GST Turnover 12M`, fallback core `gross_sales` |
| Cash Sales Validated | UDF `Cash Sales Validated` |

Both values are summed across collected GST analyses.

### 4.7 Credit Info and Existing Loans

| Value | Source |
|---|---|
| CIBIL | `credit_info.credit_score` |
| CMR | `credit_info.udfd["CMR Rank (1-10)"]` |
| Existing EMI | `existing_loans.monthly_obligations` |
| Include in FOIR | `existing_loans.obligated_for_foir` |

---

## 5. Shared normalization and formulas

### 5.1 Number conversion

UDF strings:

- Commas are removed.
- `Float.parse` is used.
- Invalid or empty values become `nil`.

### 5.2 Money conversion

Core Money values are treated as paise:

```text
Rupees = Money.amount ÷ 100
```

Plain UDF numbers are already treated as rupees.

### 5.3 Tenure normalization

```text
Tenure Months = applied_loan_tenure (captured in months)
```

### 5.4 EMI

```text
r = ROI ÷ 12 ÷ 100
n = tenure in months
P = loan amount

EMI = P × r × (1 + r)^n
      ───────────────────
          (1 + r)^n − 1
```

The function returns `nil` if:

- Amount is missing or non-positive.
- ROI is missing or non-positive.
- Tenure is missing or non-positive.

### 5.5 Eligible loan amount using PV

```text
r = ROI ÷ 12 ÷ 100
n = tenure in months
PMT = monthly net disposable or eligible EMI

Eligible Amount = PMT × ((1 + r)^n − 1)
                  ──────────────────────
                      r × (1 + r)^n
```

The function returns `nil` for missing or non-positive inputs.

### 5.6 Churn

For ITR, GTP, GRP, and GST:

```text
Turnover denominator =
  Assessed Annual Turnover
  fallback Latest FY Total Revenue

Churn % =
  Banking Business Credits
  ──────────────────────── × 100
  Turnover denominator
```

For BKP:

```text
BKP Churn % =
  Latest FY Total Revenue
  ─────────────────────── × 100
  Banking Business Credits
```

### 5.7 Industry margin

The system first resolves:

```text
Industry Classification
→ eligibility_industry_margin_pct_by_label lookup
```

If lookup fails, it falls back to `Industry Margin %`.

#### Considered margin by source

| Source | Current logic |
|---|---|
| Manual | Manual `Industry Margin %` |
| Financial | Manual margin, fallback industry margin |
| Industry or default | Industry margin, fallback manual margin |

> Financial margin is not calculated from P&L in the current implementation.

---

## 6. Shared bureau logic

### 6.1 Sole Proprietorship and SEP

```text
Selected score = minimum CIBIL across all Credit Info records
Pass = selected score ≥ 680
```

### 6.2 Partnership and LLP

```text
Selected score = minimum CIBIL across all Credit Info records
Pass = selected score ≥ 680
```

The code contains a TODO to confirm whether Partnership should use the same rule as Sole Proprietorship.

### 6.3 Company

```text
Selected rank = maximum CMR Rank across all Credit Info records
Pass = selected rank ≤ 7
```

### 6.4 Missing bureau data

Missing required CIBIL or CMR values cause the bureau gate to fail.

Bureau failure is treated as a hard fail by the preview verdict engine.

---

## 7. Shared existing-EMI logic

The calculator collects all existing loans across all entities.

```text
flagged_loans =
  loans where obligated_for_foir is truthy
```

Truth-like values include:

- `true`
- `"true"`
- `"True"`
- `"Yes"`
- `"yes"`
- `1`
- `"1"`

Selection rule:

```text
If at least one loan is flagged:
  Sum monthly obligations from flagged loans only
Else:
  Sum monthly obligations from all loans
```

```text
Existing EMI =
  Σ monthly_obligations
```

---

## 8. Assessment Program: ITR

### 8.1 Program summary

| Item | Value |
|---|---|
| Stored Assessment Program* | `ITR` |
| Loan band | ₹10L–₹50L |
| Primary model | DSCR / gate model |
| Bureau | Sole/Partnership CIBIL ≥ 680; Company CMR ≤ 7 |
| Eligible preview | Requested amount echoed unchanged |

### 8.2 Forms and fields

#### Loan Requirement

- Requested Loan Amount.
- ROI.
- Tenure (months).

#### Business Info

- Assessed Annual Turnover.
- USL from promoters.
- USL to promoters.
- Positive PAT last 2 years.
- Positive TNW last 2 years.

#### Profit and Loss / Debits

- Latest and previous Total Revenue.
- PAT.
- Interest Expense.
- Depreciation & Amortisation.
- Director Remuneration.

#### Balance Sheet

- Tangible Net Worth.
- Total Equity fallback.
- Total Liabilities.
- Total Debt fallback.

#### Banking

- Business Credits.
- Inward cheque returns.
- Outward cheque returns.

#### Credit / Bureau

- Existing monthly obligations.
- Obligated for FOIR.
- Credit Score or CMR Rank.

### 8.3 Formulas

#### Profit for DSCR

```text
Profit for DSCR =
  PAT
  + Depreciation & Amortisation
  + Interest Expense
  + 60% × Director Remuneration
```

Missing components default to zero.

#### Proposed EMI

```text
Proposed EMI = PMT(requested amount, ROI, tenure)
```

#### DSCR denominator

```text
Annual Existing Obligation = Existing EMI × 12
Annual Proposed Obligation = Proposed EMI × 12

DSCR denominator =
  Annual Existing Obligation
  + Annual Proposed Obligation
```

#### DSCR

```text
DSCR =
  Profit for DSCR
  ───────────────
  DSCR denominator
```

DSCR is `nil` if the denominator is zero.

#### Revenue growth

```text
Revenue Growth % =
  (Latest Revenue ÷ Previous Revenue − 1) × 100
```

#### Adjusted net worth

```text
Adjusted Net Worth =
  TNW
  + USL from promoters
  − USL to promoters
```

#### Leverage

```text
TOL =
  Total Liabilities
  fallback Total Debt

Leverage =
  TOL
  ──────────────────
  Adjusted Net Worth
```

#### Churn

```text
Churn % =
  Banking Business Credits
  ───────────────────────── × 100
  Assessed Turnover
  fallback Latest Revenue
```

### 8.4 Eligible amount

Current code:

```text
If requested amount exists:
  Eligible preview = requested amount
```

All DSCR branches return the requested amount:

- DSCR ≥ 1.00.
- DSCR ≥ 0.90.
- DSCR below 0.90.
- DSCR missing.

DSCR therefore does not reduce or block the ITR eligible preview.

### 8.5 Deviations

| Condition | Result |
|---|---|
| Assessed turnover < ₹3 Cr | Managing Director deviation |
| DSCR < 1.00 | Managing Director deviation |
| Revenue growth < 10% | Managing Director deviation |
| Leverage ≥ 4.0 | Hard fail |
| Churn < 80% | Managing Director deviation |
| Inward returns > 5 | Managing Director deviation |
| Outward returns > 10 | Managing Director deviation |
| Positive PAT last 2 years = No | Managing Director deviation |
| Positive TNW last 2 years = No | Managing Director deviation |
| Amount outside ₹10L–₹50L | Managing Director deviation |
| Bureau gate failure | Hard fail |

### 8.6 Derived outputs

- Profit for DSCR.
- DSCR (post-disbursement).
- Revenue growth YoY %.
- TNW.
- TOL/(TNW + USL − USL to promoters).
- Churn %.
- Inward / Outward returns.
- Proposed EMI.
- Eligible Amount Preview.
- Deviations.
- Verdict.

---

## 9. Assessment Program: GTP

### 9.1 Program summary

| Item | Value |
|---|---|
| Stored Assessment Program* | `GTP` |
| Loan band | ₹10L–₹50L |
| Primary model | FOIR + PV |
| Secondary coverage | ABB/EMI |
| Default turnover basis | Banking credit |

### 9.2 Forms and fields

#### Eligibility Programs

- Assessment Program*.
- GTP Turnover Basis.

#### Loan Requirement

- Requested Loan Amount.
- ROI.
- Tenure (months).

#### Business Info

- Assessed Annual Turnover.
- Industry Classification.
- Industry Margin %.
- GTP Margin Source.

#### ITR

- Latest Total Revenue.
- House Property.
- Income from Other Sources.

#### Banking

- Business Credits.
- Average Bank Balance.

#### Credit / Bureau

- Existing monthly obligations.
- Credit Score or CMR Rank.

### 9.3 Turnover considered

```text
If GTP Turnover Basis = ITR:
  Turnover Considered =
    Assessed Annual Turnover
    fallback Latest FY Revenue

Else:
  Turnover Considered =
    Banking Business Credits
    fallback Assessed Annual Turnover
```

> The current implementation does not take the higher of audited turnover and banking credits. It uses the selected basis.

### 9.4 Formulas

#### Margin

```text
Margin % = considered_margin(GTP Margin Source)
```

Missing margin becomes zero.

#### Business income

```text
Business Income =
  Turnover Considered × Margin %
```

#### Annual disposable income

```text
Annual Disposable =
  Business Income
  + House Property
  + Other Income
```

#### Fixed FOIR

```text
If amount ≤ ₹30L:
  Fixed FOIR = 65%
Else:
  Fixed FOIR = 60%
```

#### Monthly net disposable

```text
Net Disposable per Month =
  Annual Disposable × Fixed FOIR ÷ 12
  − Existing EMI
```

#### Eligible amount

```text
Eligible Amount Preview =
  PV(ROI, tenure, Net Disposable per Month)
```

#### Actual FOIR

```text
Actual FOIR % =
  Existing EMI + Proposed EMI
  ─────────────────────────── × 100
      Annual Disposable ÷ 12
```

#### ABB/EMI

```text
ABB/EMI =
  Average Bank Balance
  ────────────────────
  Proposed EMI
```

#### Required ABB/EMI

```text
If amount ≤ ₹20L:
  Required ABB/EMI = 1.3
Else:
  Required ABB/EMI = 1.5
```

#### Churn

```text
Churn % =
  Banking Business Credits
  ───────────────────────── × 100
  Assessed Turnover
  fallback Latest Revenue
```

### 9.5 Deviations

| Condition | Result |
|---|---|
| Assessed turnover < ₹3 Cr | Managing Director deviation |
| Actual FOIR > Fixed FOIR | Managing Director deviation |
| ABB/EMI below required multiple | Managing Director deviation |
| Churn < 80% | Managing Director deviation |
| Amount outside ₹10L–₹50L | Managing Director deviation |
| Bureau gate failure | Hard fail |

### 9.6 Derived outputs

- Turnover Basis.
- Turnover Considered.
- Margin Source / %.
- Business Income.
- Annual Disposable.
- Fixed FOIR.
- Actual FOIR.
- Net Disposable per Month.
- Eligible Amount Preview.
- EMI.
- ABB.
- ABB/EMI.
- Required ABB/EMI.
- Churn.
- Deviations.
- Verdict.

---

## 10. Assessment Program: GRP-SEP

### 10.1 Program summary

| Item | Value |
|---|---|
| Calculator name | `GRP` |
| Stored Assessment Program* | `GRP-SEP` |
| Loan band | ₹10L–₹20L |
| Primary model | FOIR on receipts |
| Secondary coverage | ABB/EMI |

The calculator accepts selection matches for either `GRP` or `GRP-SEP`, but the UI option stores `GRP-SEP`.

### 10.2 Forms and fields

#### Loan Requirement

- Requested Loan Amount.
- ROI.
- Tenure (months).

#### P&L and ITR

- Latest Total Revenue.
- Latest PAT.
- Income from Other Sources.
- Latest ITR Filing Date.
- Previous ITR Filing Date.

#### GST Analysis

- Cash Sales Validated.

#### Banking

- Business Credits.
- Average Bank Balance.

#### Credit / Bureau

- Existing monthly obligations.
- Credit Score or CMR Rank.

### 10.3 Formulas

#### Receipts considered

```text
Receipts Considered =
  Latest FY Total Revenue
  + Cash Sales Validated
```

Missing values default to zero.

#### Annual disposable

```text
Annual Disposable =
  Receipts Considered
  + Other Income
```

House Property is not added in GRP.

#### Fixed FOIR

```text
If amount ≤ ₹15L:
  Fixed FOIR = 65%
Else:
  Fixed FOIR = 60%
```

#### Monthly net disposable

```text
Net Disposable per Month =
  Annual Disposable × Fixed FOIR ÷ 12
  − Existing EMI
```

#### Eligible amount

```text
Eligible Amount Preview =
  PV(ROI, tenure, Net Disposable per Month)
```

The eligible amount is not clamped to the program band.

#### Actual FOIR

```text
Actual FOIR % =
  Existing EMI + Proposed EMI
  ─────────────────────────── × 100
      Annual Disposable ÷ 12
```

#### ABB/EMI

```text
ABB/EMI =
  Average Bank Balance ÷ Proposed EMI
```

Required ABB/EMI is fixed at `1.5`.

#### Churn

```text
Churn % =
  Banking Business Credits
  ───────────────────────── × 100
  Assessed Turnover
  fallback Latest Revenue
```

### 10.4 Deviations

| Condition | Result |
|---|---|
| Receipts < ₹80L | Managing Director deviation |
| PAT < ₹2.5L | Managing Director deviation, only when PAT exists |
| Actual FOIR > Fixed FOIR | Managing Director deviation |
| ABB/EMI < 1.5 | Managing Director deviation |
| Churn < 50% | Managing Director deviation |
| Amount outside ₹10L–₹20L | Managing Director deviation |
| Bureau gate failure | Hard fail |

### 10.5 Derived outputs

- Receipts Considered.
- Fixed FOIR.
- Actual FOIR.
- Net Disposable per Month.
- Eligible Amount Preview.
- EMI.
- ABB/EMI.
- Required ABB/EMI.
- Churn.
- Latest / Previous ITR Filing Date.
- Deviations.
- Verdict.

---

## 11. Assessment Program: GST

### 11.1 Program summary

| Item | Value |
|---|---|
| Stored Assessment Program* | `GST` |
| Loan band | ₹10L–₹25L |
| Primary model | GST turnover × margin, capped by ITR PAT |
| Coverage | FOIR + PV |

### 11.2 Forms and fields

#### Loan Requirement

- Requested Loan Amount.
- ROI.
- Tenure (months).

#### Business Info

- Industry Classification.
- Industry Margin %.
- GST Margin Source.
- Business Growth.
- Positive PAT last 2 years.
- Assessed Annual Turnover for churn denominator.

#### GST Analysis

- GST Turnover 12M.
- Gross Sales fallback.

#### P&L and ITR

- Latest PAT.
- House Property.
- Income from Other Sources.

#### Banking

- Business Credits.

#### Credit / Bureau

- Existing monthly obligations.
- Credit Score or CMR Rank.

### 11.3 Formulas

#### GST turnover

```text
For each GST analysis:
  Turnover =
    GST Turnover 12M UDF
    fallback Gross Sales

GST Turnover 12M =
  Sum of all collected turnover values
```

#### Maximum assessed income

```text
Maximum Assessed Income =
  GST Turnover 12M × Considered Margin %
```

#### ITR cap

```text
If PAT exists:
  Capped Assessed Income =
    min(Maximum Assessed Income, PAT × 150%)
Else:
  Capped Assessed Income =
    Maximum Assessed Income
```

#### Annual disposable

```text
Annual Disposable =
  Capped Assessed Income
  + House Property
  + Other Income
```

#### Fixed FOIR

```text
If amount ≤ ₹20L:
  Fixed FOIR = 65%
Else:
  Fixed FOIR = 60%
```

#### Monthly net disposable

```text
Net Disposable per Month =
  Annual Disposable × Fixed FOIR ÷ 12
  − Existing EMI
```

#### Eligible amount

```text
Eligible Amount Preview =
  PV(ROI, tenure, Net Disposable per Month)
```

#### Actual FOIR

```text
Actual FOIR % =
  Existing EMI + Proposed EMI
  ─────────────────────────── × 100
      Annual Disposable ÷ 12
```

#### Churn

```text
Churn % =
  Banking Business Credits
  ───────────────────────── × 100
  Assessed Turnover
  fallback Latest Revenue
```

### 11.4 Deviations

| Condition | Result |
|---|---|
| GST Turnover 12M < ₹3 Cr | Managing Director deviation |
| Actual FOIR > Fixed FOIR | Managing Director deviation |
| Churn < 90% | Managing Director deviation |
| Business Growth = Negative | Managing Director deviation |
| Positive PAT last 2 years = No | Managing Director deviation |
| Amount outside ₹10L–₹25L | Managing Director deviation |
| Bureau gate failure | Hard fail |

### 11.5 Derived outputs

- GST Turnover 12M.
- Margin Source / %.
- Maximum Assessed Income.
- Capped Assessed Income.
- Fixed FOIR.
- Actual FOIR.
- Net Disposable per Month.
- Eligible Amount Preview.
- EMI.
- Churn.
- Business Growth.
- Deviations.
- Verdict.

---

## 12. Assessment Program: BKP

### 12.1 Program summary

| Item | Value |
|---|---|
| Stored Assessment Program* | `BKP` |
| Loan band | ₹10L–₹20L |
| Primary model | ABB/EMI |
| Eligible EMI | ABB ÷ required multiple |
| Eligible amount | PV of Eligible EMI |

### 12.2 Forms and fields

#### Loan Requirement

- Requested Loan Amount.
- ROI.
- Tenure (months).

#### ITR & Financials

- Latest Total Revenue.

#### Banking Analysis

- Average Bank Balance.
- Business Credits.
- Total Credits.
- Contra Credits.
- Number of Credit Transactions.

#### Bank Accounts

- Account Age.

#### Credit / Bureau

- Credit Score or CMR Rank.

### 12.3 Formulas

#### Proposed EMI

```text
Proposed EMI =
  PMT(requested amount, ROI, tenure)
```

#### Required ABB/EMI

```text
If amount ≤ ₹10L:
  Required ABB/EMI = 1.2

Else if amount ≤ ₹15L:
  Required ABB/EMI = 1.5

Else:
  Required ABB/EMI = 2.0
```

#### Actual ABB/EMI

```text
Actual ABB/EMI =
  Average Bank Balance
  ────────────────────
  Proposed EMI
```

#### Eligible EMI

```text
Eligible EMI =
  Average Bank Balance
  ────────────────────
  Required ABB/EMI
```

#### Eligible amount

```text
Eligible Amount Preview =
  PV(ROI, tenure, Eligible EMI)
```

#### BKP churn

```text
BKP Churn % =
  Latest FY Total Revenue
  ─────────────────────── × 100
  Banking Business Credits
```

#### Account vintage

```text
Account Vintage =
  Maximum account_age across all entity bank accounts
```

#### Credit transaction values

Displayed in comparison:

```text
Net Credit Count =
  Σ(total_credits − contra_credits)
```

Used by the `< 15` deviation:

```text
Raw Credit Transaction Count =
  Σ(no_of_credit_transactions)
```

These are different values.

### 12.4 Deviations

| Condition | Result |
|---|---|
| ITR Revenue ÷ Banking Credits < 50% | Managing Director deviation |
| Maximum account age < 24 months | Managing Director deviation |
| Raw credit transaction count < 15 | Managing Director deviation |
| Actual ABB/EMI below required multiple | Managing Director deviation |
| Amount outside ₹10L–₹20L | Managing Director deviation |
| Bureau gate failure | Hard fail |

### 12.5 Derived outputs

- ABB.
- Banking Business Credits.
- Net Credit Count display.
- Account Vintage.
- Required ABB/EMI.
- Actual ABB/EMI.
- Eligible EMI.
- Eligible Amount Preview.
- Proposed EMI.
- ITR Revenue ÷ Banking Credits.
- Deviations.
- Verdict.

---

## 13. Verdict and deviation logic

All deviations created by these preview calculators carry:

```text
Authority = Managing Director
```

### 13.1 Hard-fail detection

The result is considered a hard fail if any deviation message contains:

- `Bureau gate fail`
- `≥ 4.0` — currently generated by the ITR leverage rule.

### 13.2 Verdict

```text
If deviations are empty and eligible amount exists:
  Verdict = Pass

Else if a hard-fail deviation exists:
  Verdict = Fail

Else if deviations exist:
  Verdict = Pass-with-dev

Else:
  Verdict = Fail
```

### 13.3 Missing-data behavior

Most threshold checks only run when their derived value exists.

Examples:

- Missing revenue growth does not create a revenue-growth deviation.
- Missing churn does not create a churn deviation.
- Missing ABB/EMI does not create an ABB/EMI deviation.
- Missing PAT does not create the GRP PAT deviation.

Missing bureau data is an important exception because it causes the bureau gate to fail.

---

## 14. Comparison table outputs

The Eligibility Check displays one table:

```text
Eligibility Comparison (all programs — same row labels)
```

Columns:

- Field
- ITR
- GTP
- GRP
- GST
- BKP

Shared row catalog:

1. Min band.
2. Max band.
3. Requested amount.
4. Eligible amount (preview).
5. ROI %.
6. Tenure (months).
7. EMI.
8. FOIR / Coverage.
9. Bureau.
10. Existing EMI (monthly).
11. Profit for DSCR.
12. DSCR (post-disbursement).
13. Revenue Growth YoY %.
14. TNW.
15. TOL/(TNW+USL−USLto).
16. Turnover Basis.
17. Turnover Considered.
18. Receipts Considered.
19. GST Turnover 12M.
20. Margin Source / %.
21. Business Income.
22. Maximum Assessed (capped 150% ITR).
23. Annual Disposable.
24. Fixed FOIR %.
25. Actual FOIR %.
26. Net Disposable (monthly).
27. ABB.
28. ABB/EMI.
29. Required ABB/EMI.
30. Actual ABB/EMI.
31. Eligible EMI.
32. Banking Credit Amount.
33. Credit Transaction Count.
34. Account Vintage.
35. Churn %.
36. ITR Turnover ÷ Banking %.
37. Inward / Outward Returns.
38. ITR Filing Latest / Previous.
39. Business Growth.
40. Verdict.
41. Selected for BRE?
42. Deviations.

Rows not used by a particular program display `—`.

---

## 15. Assessment Program selection

The editable table is:

```text
Select Assessment Program* / GTP Turnover Basis
```

### 15.1 Program options

- ITR
- GTP
- BKP
- GRP-SEP
- GST

### 15.2 Selected matching

For ITR, GTP, GST, and BKP:

```text
Selected =
  Assessment Program* equals program name
```

For GRP:

```text
Selected =
  Assessment Program* equals "GRP-SEP"
  or equals "GRP"
```

### 15.3 Default selected result

If no program is selected:

```elixir
Enum.find(results, & &1.selected) || List.first(results)
```

Because ITR is the first result, the Disbursement Preview defaults to ITR when `Assessment Program*` is unset or does not match.

---

## 16. Disbursement Preview

The Disbursement Preview uses the selected program result.

### 16.1 Selected values

```text
Loan Amount =
  Selected Proposed Amount
  fallback Selected Eligible Amount
```

In practice, Proposed Amount is the shared Requested Loan Amount for all programs.

```text
Loan EMI =
  Selected Program EMI
  fallback EMI calculated from Loan Amount
```

### 16.2 Fee sources

Fees come from `loan_application_fee`.

| Item | Logic |
|---|---|
| Insurance | Fee whose type contains `Insurance`; default 0 |
| Documentation Charge | Fee whose type contains `Documentation` or `Document`; default ₹2,500 |
| Processing Fee Amount | Stored processing amount |
| Processing Fee fallback | Loan Amount × Processing Fee % |
| PF GST % | UDF `PF GST %`; default 18% |

### 16.3 Formulas

```text
PF GST Amount =
  Processing Fee Amount × PF GST %
```

```text
Total Processing Fees =
  Processing Fee Amount + PF GST Amount
```

```text
Net Disbursement =
  Loan Amount
  − Insurance
  − Documentation Charge
  − Total Processing Fees
```

```text
Total Repayment (P+I) =
  Loan EMI × Tenure Months
```

```text
Total Repayment (Overall) =
  Total Repayment (P+I)
  + Processing Fee Amount
  + Documentation Charge
  + Insurance
```

These totals are calculated at render time and are not automatically persisted.

---

## 17. Known implementation gaps

### 17.1 `first_entity` can use Authorized Signatory data

Partnership and Company applications normally include a Sole Prop record representing the Authorized Signatory.

Because Sole Props appear first in the `entities` list:

- Business Info may come from the Authorized Signatory.
- ITR/P&L/Balance Sheet may come from the Authorized Signatory.
- Partnership/Company financial records may be ignored.

### 17.2 ITR eligible amount ignores DSCR

ITR always echoes the requested amount as the eligible preview, regardless of:

- DSCR below 1.00.
- DSCR below 0.90.
- Missing DSCR.

### 17.3 GTP banner and formula disagree

The Financial Information banner says GTP uses:

```text
Higher of audited financials and banking credits
```

The calculator instead uses the selected `GTP Turnover Basis`.

It does not calculate:

```elixir
max(audited_turnover, banking_credit)
```

### 17.4 Financial margin is not implemented

When Margin Source is `Financial`, the code does not derive margin from P&L.

It falls back to:

```text
Manual margin
fallback Industry margin
```

### 17.5 BKP banner is discarded

The code builds a BKP banner:

```text
Asset creation + owned premises mandatory (BKP)
```

It is then discarded using:

```elixir
_ = program_banners
```

The BKP calculator does not enforce asset creation or owned premises.

### 17.6 BKP credit transaction display and gate differ

The comparison table displays:

```text
total_credits − contra_credits
```

The `< 15` gate uses:

```text
no_of_credit_transactions
```

### 17.7 Partnership bureau rule is provisional

Partnership currently uses:

```text
Minimum CIBIL ≥ 680
```

The source contains a TODO to confirm this rule.

### 17.8 Missing values frequently produce no deviation

Threshold checks generally skip when the derived value is `nil`.

This can produce a cleaner verdict despite incomplete financial or banking data.

### 17.9 Eligible previews are not band-clamped

GTP, GRP, GST, and BKP PV calculations can produce an eligible amount outside the program band.

The band is checked only against the requested amount and creates a deviation. The calculated eligible amount is not clamped.

### 17.10 Preview does not persist BRE outcomes

The calculator does not write:

- System Surrogate.
- FOIR %.
- Eligible EMI.
- Eligible Loan Amount.
- Band Migration Note.

Those remain BRE/system outputs.

---

## 18. Quick line reference

Line numbers are approximate and can shift as `UBL_udc.exs` changes.

| Topic | Approximate lines |
|---|---|
| Eligibility Check AST | 15691–16843 |
| Entity list / first entity / Business Info | 15765–15779 |
| Constitution mapping | 15781–15795 |
| Industry margin lookup | 15801–15826 |
| ITR/P&L/Balance Sheet extraction | 15828–15895 |
| Banking aggregation | 15897–16009 |
| Existing EMI | 16011–16041 |
| Bureau gate | 16043–16090 |
| GST aggregation | 16092–16136 |
| ROI / Tenure / EMI / PV | 16138–16181 |
| Fixed FOIR / churn / bands | 16183–16225 |
| Requested amount / shared UDF inputs | 16227–16239 |
| ITR calculator | 16251–16312 |
| GTP calculator | 16314–16373 |
| GRP calculator | 16375–16412 |
| GST calculator | 16414–16463 |
| BKP calculator | 16465–16505 |
| Verdict | 16511–16522 |
| Program result model | 16528–16543 |
| Comparison rows | 16551–16650 |
| Assessment Program form | 16652–16747 |
| Disbursement Preview | 16749–16812 |
| Tabs and final render | 16817–16843 |
| Workflow task registration | Around 17475 |
| Business Info UDF definitions | Around 17557–17635 |
| Credit Info UDF definitions | Around 17887–17915 |
| Fee UDF definitions | Around 18010 |
| Balance Sheet UDF definitions | Around 18113–18131 |
| GST Analysis UDF definitions | Around 18135–18153 |

---

## Final summary

The current UDC implementation contains one shared five-program preview engine:

| Program | Primary model | Band |
|---|---|---|
| ITR | DSCR and financial gates; eligible preview echoes request | ₹10L–₹50L |
| GTP | Turnover × margin → FOIR → PV, plus ABB/EMI | ₹10L–₹50L |
| GRP-SEP | Revenue + validated cash receipts → FOIR → PV, plus ABB/EMI | ₹10L–₹20L |
| GST | GST turnover × margin, capped at 150% PAT → FOIR → PV | ₹10L–₹25L |
| BKP | ABB/required multiple → Eligible EMI → PV | ₹10L–₹20L |

The formulas are shared across entity types. The principal entity-specific differences are:

1. Association paths.
2. Sole-proprietorship-first record selection.
3. CIBIL versus CMR bureau gates.
4. Which entity forms are available under the selected Constitution.

Before using these previews as final credit decisions, the `first_entity` behavior, missing-data handling, ITR eligible-amount behavior, GTP turnover basis, Financial margin source, and BKP gates should be confirmed against the intended Ardent policy.
