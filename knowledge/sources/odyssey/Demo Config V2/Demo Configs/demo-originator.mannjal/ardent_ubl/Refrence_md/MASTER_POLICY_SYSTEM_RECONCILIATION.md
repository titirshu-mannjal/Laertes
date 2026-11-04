# Ardent UBL — Master Policy-to-System Reconciliation

**Scope:** Full re-engineering pass across the three Ardent Capital policy notes (Retail/2L-100L, Kerala, DST), the Empowerment & Deviation Matrix (ACPL vs UBL), and the two live config files — `UBL_udc.exs` (channel-aware policy scaffold, `run_eligibility_bre_ast`) and `bre.exs` (the rendered production BRE, `prod_*` pipeline). Built by reading every page of all four source documents and the full text of both `.exs` files line-by-line — no section skipped, no threshold rounded.

**Status of this repo's other `Refrence_md/*.md` files:**

| File | Status |
|---|---|
| `ELIGIBILITY_ASSESSMENT_PROGRAM_REFERENCE.md` | **SUPERSEDED.** Documents the pre-`578d418` architecture: five disconnected preview calculators with no `variant_config`, no channel awareness, no deviation tiers, and a separate "actual BRE" assumption that no longer matches either file. Kept for git history only — do not use for current-state questions. |
| `UBL_ASSESSMENT_PROGRAM_CALCULATION_REFERENCE.md` | **SUPERSEDED**, same reason. |
| `UDC_FIELD_DICTIONARY.md` | **Still broadly useful** as a schema/path reference; several of its "GAP"/"VERIFY" items are now resolved in the current code (e.g. Sourcing Channel path) — see §7. |
| `FINANCIAL_CREDIT_FIELD_INVENTORY.md` | **Still valid** — pure master-schema field catalogue, unaffected by the BRE rebuild. |

This document is the current source of truth for "what does the system actually do today, against what the policy says it should do."

---

## 1. Three-engine architecture — what actually runs

Ardent/UBL does **not** have one BRE. It has three layers that must be understood separately:

```
Policy PDFs (Ardent Capital, human-authored)
   │
   ├─▶ UBL_udc.exs :: run_eligibility_bre_ast   ("Eligibility Check" task, S4)
   │      - Lives inside the UDC itself, encoded as a quoted AST, base64'd into
   │        run_eligibility_bre_encoded, opened as the "Eligibility Check" task.
   │      - Channel-aware: resolves policy_variant (:main | :dst | :kerala) from
   │        application.udfd["Sourcing Channel"] and branches a policy_config
   │        map (variant_config) of bands/FOIR/ABB-EMI/CIBIL/churn per channel.
   │      - Computes ALL FIVE programs (ITR/GTP/GRP/GST/BKP) every render as a
   │        read-only preview/comparison table, regardless of which one is
   │        selected. Tags each deviation with an :agm/:director/:md/:not_allowed
   │        authority via explicit tier_* resolvers.
   │      - Does NOT write back System Surrogate / FOIR % / Eligible Loan Amount
   │        / Band Migration Note. Nothing here is a system-of-record output.
   │
   └─▶ bre.exs :: prod_* pipeline               (rendered on the BRE screen)
          - Explicitly self-labelled in its own header comment: "PRODUCTION BRE
            — ACPL UBL 3-tier workbook engine (the ONLY rendered engine)."
          - Routes to one of three rulesets — "2L-100L", "DST", "Kerala" — via
            prod_formulas.route/3 (channel + Kerala-state flag + amount).
          - Evaluates ONE program only (loan_requirement.udfd["Assessment
            Program*"]) against a ~35-row catalogue of named BRE/ORE checks.
          - This is what a maker/checker actually sees and acts on; it writes
            the pass/fail check ("UBL — Eligibility") and drives the deviation
            workflow end-to-end (Raise → pre-sanction deviations form).
```

**Confirmed reconciliation direction (per prior session, 2026-08-06):** `UBL_udc.exs`'s `variant_config` (rebuilt in commit `578d418`) is the newer, deliberately policy-sourced parameter set. `bre.exs`'s `prod_thresholds` map is the older, workbook-derived engine that is being brought into alignment with `variant_config` field-by-field — not the reverse. Where this document finds `bre.exs` diverging from `variant_config` **and** from the policy PDFs, that is a `bre.exs` defect to fix. Where `bre.exs` implements something `variant_config` doesn't even attempt (day-wise ABB, DSCR/TOL-TNW math, the full deviation-matrix routing table, KYC/CPV/reference checks, sanction/disbursement checklist), that is `bre.exs` correctly being the more complete engine — the eligibility check's job there is only to preview, not to duplicate.

Practical implication for anyone testing this system: **selecting a program in the Eligibility Check tab and looking at its preview numbers is not the same as what the BRE screen will show.** The two engines read overlapping but not identical source fields, and — per §6 below — at least two formulas (GST assessed income, DST cash-sales capture field) actively disagree.

---

## 2. Policy source-of-truth, per channel

Three policy notes exist, one per `Sourcing Channel*` value (`application.udfd["Sourcing Channel"]`, options `["DST", "Retail(2-100L)", "Kerela"]` — note the option value is literally misspelled "Kerela").

### 2.1 Retail / "2L-100L" (`ACPL Policy Note — LA 2 Lakhs to 100 Lakhs, v1.1, 21-07-2026`)

| Item | Value |
|---|---|
| Loan band | ₹2L – ₹100L overall; per-program: ITR/GTP ₹2–100L, GST ₹2–75L, BKP/GRP-SEP ₹2–50L |
| Tenure | 6–36 months (BKP capped at 24 months) |
| ROI floor | 26% (rack rate) |
| Min turnover | Manufacturing/Trading/Services ₹100L+; SEP receipts ₹40L+ |
| Business vintage | <₹20L: 3 yrs min; >₹20L: 5 yrs min |
| Business stability | <₹20L: 2 yrs min; >₹20L: 3 yrs min |
| CIBIL | 650 or 0/-1 general; **680 for BKP** |
| CMR | ≤6 |
| Enquiries | ≤7 unsecured in last 3 months |
| Churn | ≥60% of turnover in bank account |
| Catchment | ≤50 km (≤₹50L loans) / ≤75 km (>₹50L) — **note: p.14 separately states a flat 100 km sales-zone radius; internal inconsistency in the source PDF, not yet reconciled with the 50/75 km catchment rule** |
| Age | Applicant 25–60 (entry–maturity); co-applicant 18–65 |
| Doc charge | ₹2,500 incl. tax |
| Processing fee | 3% + tax |
| Cash sales | 75% of last-6-months verified bills/ledger, considered additionally |
| High-risk-profile carve-in | CIBIL >740, zero bounces in 12 months, loan capped ₹25L |

Per-program numbers (ITR / GTP / BKP / GRP-SEP / GST) are in §5.

### 2.2 Kerala (`Policy Note — Kerala, 21072026`)

| Item | Value |
|---|---|
| Loan band | ₹5L – ₹100L (no ITR program offered — GTP/GRP-SEP/GST/BKP only) |
| Tenure | 6–36 months |
| ROI floor | 26% minimum |
| Min turnover | ₹400L+ (₹4 Cr) — an order of magnitude above Retail's ₹100L; this is a genuine, confirmed policy difference, not a config error |
| Business vintage / stability | Same bands as Retail (3/5 yrs vintage, 2/3 yrs stability) |
| CIBIL | 650 or 0/-1 (policy does not separately restate a BKP-specific 680 floor the way Retail does — **PARKED, defaulted to Retail's split**) |
| Enquiries | ≤7 unsecured in last 3 months |
| Churn | ≥60% (policy text — same figure as Retail, no Kerala-specific override found) |
| GST program | Banking turnover must be ≥80% of GST turnover; nil inward-cheque-return in last 3 months; latest FY cash profit must be positive |
| GRP-SEP program | Bank statement must reflect ≥50% of gross receipts |
| Catchment | ≤50 km (≤₹50L) / ≤75 km (>₹50L) — same tiering as Retail |

### 2.3 DST (`ACPL_UBL Policy Note_DST, v1.1, 21072026`)

| Item | Value |
|---|---|
| Programs offered | **Only GTP and BKP** — no ITR, GRP-SEP, or GST program exists in this policy at all |
| Loan band (overall) | ₹2L – ₹10L, vintage-gated: 1 yr vintage → ≤₹3L/12mo; 2 yrs → ≤₹5L/18mo; >2 yrs → ≤₹10L/24mo |
| Min turnover (6 months) | Manufacturing/Trading/Retail/Services ₹25L+; SEP receipts ₹10L+ |
| Business stability | 6–12 months (vs. Retail's 2–3 years — much lighter gate) |
| Catchment | ≤50 km (p.3) — **note: p.11 separately states 35 km sales-zone radius; same kind of internal PDF inconsistency as Retail's 50/75 vs 100 km** |
| CIBIL | 680 or 0/-1 (higher floor than Retail's general 650, same as Retail's BKP-only floor) |
| New-to-credit cap | ₹2L / 12 months max |
| No-live-loan cap | ₹5L max |
| CMR | ≤6 |
| Enquiries | **≤5 unsecured-business-loan enquiries in last 2 months, separately ≤3 personal-loan enquiries in last 2 months** — a materially different rule shape from Retail/Kerala's single combined "≤7 in 3 months," not just a different number |
| FOIR | **75% flat, +5% deviation allowed (i.e. hard ceiling 80%)** — no Director/MD-tier further relief in the DST policy text itself |
| ABB/EMI | 1.5× flat, no amount tiering |
| Churn | **No flat percentage floor stated anywhere in the DST policy.** Instead: "3 months to 3 months turnover should be in increased trend," and turnover eligibility tolerates up to a 10% YoY dip before requiring deviation. |
| Cash sales | Last-3-months ledger/bills verified, **considered value = (3-month average) × 2** — a doubling, not a haircut (illustration: totals 10,000/15,000/25,000 → average 16,667 → considered 33,333) |
| Doc charge | ₹3,000 incl. tax |
| Processing fee | 3% + tax, up to 1% deviation allowed |
| ROI | Rack rate 26–30%, target average maintained at 26% |
| TAT | Login to disbursement: 4 days |

---

## 3. Empowerment & Deviation Matrix — the authority ladder

Source: `Deviation matrix_ACPL_UBL_240726.xlsx`, sheet "Empowerment & Deviation Matrix - UBL" (single sheet, 35 numbered rows/sub-rows). This is the **single shared deviation-tier table both engines are supposed to route against** — `bre.exs` embeds it verbatim as `prod_matrix`; `UBL_udc.exs` embeds an equivalent set of hand-written `tier_*` resolver functions. Both are transcriptions of the same source; §6 flags where the two transcriptions disagree.

**Structure:** UBL has a 4-rung ladder (L1-Credit Manager, L1-AGM/Credit&Ops, L2-Director capped at loan ≤₹20L, L3-MD capped at loan ≤₹100L), plus an unlabeled top ceiling column that is "Not allowed" for every item except ROI. ACPL (the bank partner side) has a single tier ("Business Head") that allows almost nothing (30 of 35 rows "Not Allowed") — this asymmetry is itself the point of the matrix: UBL carries essentially all deviation-approval authority in this co-lending structure.

**Full authority table** (condensed; `Director`/`MD` columns are what both `.exs` files actually implement):

| # | Deviation | AGM (L1) | Director (L2, ≤₹20L) | MD (L3, ≤₹100L) |
|---|---|---|---|---|
| 1 | Min turnover/receipts shortfall | — | cash/other income to ₹5L | to ₹20L / to ₹100L (tiered by amount, all capped at turnover ≤₹80L) |
| 2a/2c | Entry / exit age | — | entry ≥23; exit +3y | entry ≥20; exit +5y |
| 3/4 | Business vintage (<₹20L / >₹20L) | to 1y | to 1y / to 2y | to 2y / to 3y |
| 5/6 | Business stability (<₹20L / >₹20L) | to 1y | to 1y / to 2y | to 1.5y / to 2.5y |
| 7 | Residence stability (rented) | Not allowed | to 1y | to 1y |
| 8 | Both premises rented | Not allowed | own property elsewhere (not vacant land) | same |
| 9a | Turnover/receipts drop YoY | Not allowed | to 10% | to 20% |
| 9b | Cash-profit degrowth | 10% | 20% | 30% |
| 10a/10b | ITR filing timeline / gap | — | to 3 months | to 3 months |
| 11 | Banking turnover 6m-to-6m dip | Not allowed | to 15% | to 25% |
| 12 | ABB/EMI shortfall (**N/A for BKP**) | Not allowed | to 0.5 | to 0.8 |
| 13 | Inward cheque returns | Not allowed | 3% or 15, whichever more | 5% or 20, whichever more |
| 14 | Outward cheque returns | Not allowed | 5% or 20 | 20% or 25 |
| 15 | ECS return trend | Not allowed | to 30% | to 30% |
| 16 | CPV/FI/verification adverse | positive re-verify | Allowed | Allowed |
| 17a | Consumer CIBIL below floor | Not allowed | −10 pts | −50 pts |
| 17c | Commercial CMR >6 | Not allowed | to 7 | to 8 |
| 17e | Peak DPD / overdue | CC/gold only, ≤30d | to 120d | to 180d |
| 17g | Enquiry velocity >7/3m | Not allowed | +3 | +5 |
| 17h | RTR bounces | Not allowed | 1/3m, 2/6m | 2/3m, 3/6m |
| 18 | FOIR breach (incl. BKP's 150%) | +5% | +15% | +25% |
| 19 | Sanction > computed eligibility | N/A | N/A | Allowed |
| 20 | Negative-list funding | Not allowed | ≤₹20L | ≤₹25L |
| 21 | High-risk-profile funding | Not allowed | CIBIL>740, 0 bounces/12m, ≤₹15L | same, ≤₹25L |
| 22 | Geo-limit breach | Not allowed | +5 km | +10 km |
| 23a | RCU fraud/negative | Not allowed | **Director+MD joint approval** | **Director+MD joint approval** |
| 24 | Deviation count per proposal | Not allowed | ≤3 | ≤4 |
| 30 | ROI below floor | Not allowed | to 20% | to 20% (top col: to 25%) |
| 31 | DSCR below floor | Not allowed | to 0.90 | to 0.80 |
| 32 | TOL/TNW ceiling (base <4) | Not allowed | to 6 | to 6 (identical to L2 — likely a matrix authoring duplication) |
| 35 | Anything not named above ("Out of Policy") | Not allowed | Allowed | Allowed |

---

## 4. Field-to-formula map — how each number is actually derived

This section is the "which fields feed which formula" answer, keyed to the **exact schema paths** both engines read (verified directly against the code, not inferred).

### 4.1 Universal identity/routing fields

| Concept | Exact path | Consumed by |
|---|---|---|
| Sourcing Channel | `application.udfd["Sourcing Channel"]` (values `"DST"` / `"Retail(2-100L)"` / `"Kerela"`) | Both engines' channel resolution |
| Constitution | `application.udfd["Constitution"]` | Entity routing (SP/PF/Company) in both engines |
| Assessment Program | `loan_requirement.udfd["Assessment Program*"]` | `bre.exs` program selection; UDC's per-program "Selected for BRE?" column |
| State (Kerala routing) | Constitution-branched office address `.state` (e.g. `sole_proprietorship_business_info.sole_proprietorship_office_address.state`) | `bre.exs`'s `prod_kerala?` flag — **note:** `bre.exs` computes Kerala-ness from *either* office-address state *or* Sourcing Channel = Kerela; `UBL_udc.exs` uses **only** Sourcing Channel (its own code comment explicitly says "do not infer the variant from office-address state or any other proxy") — this is a real divergence, see §6.4 |

### 4.2 Loan terms

| Concept | Path | Formula |
|---|---|---|
| Requested amount | `loan_requirement.applied_loan_amount` (paise → ÷100 = ₹) | Shared PMT/PV base |
| ROI | `loan_requirement.applied_loan_interest` | `r = ROI/12/100` |
| Tenure | `loan_requirement.applied_loan_tenure` (months, native — no separate "years" unit) | `n` in PMT/PV |
| EMI | — | `EMI = P·r·(1+r)ⁿ / ((1+r)ⁿ−1)` — **identical formula in both engines** |
| Eligible amount (PV) | — | `PV = PMT·((1+r)ⁿ−1) / (r·(1+r)ⁿ)` — **identical in both engines**, exact inverse of EMI |

### 4.3 Income / margin

| Concept | Path | Notes |
|---|---|---|
| Assessed Annual Turnover | `*_business_info.udfd["Assessed Annual Turnover"]` | UDC's turnover denominator; `bre.exs` instead uses audited P&L `total_revenue` directly (`prod_audited_turnover`) — **these are two different fields for what the policy calls "turnover," see §6.2** |
| Industry Classification → margin | `*_business_info.udfd["Industry Classification"]` → lookup table `eligibility_industry_margin_pct_by_label` (646 rows, embedded in `UBL_udc.exs`) | `bre.exs` re-derives the *same* lookup by regex-parsing `UBL_udc.exs`'s source at runtime (`prod_industry_margin_map`) — a working but fragile cross-file dependency; if the sibling file path changes or is unreadable, `bre.exs` silently falls back to `%{}` (empty map) and then to the manual `Industry Margin %` UDF only |
| Manual margin fallback | `*_business_info.udfd["Industry Margin %"]` | Used when Classification lookup misses, or when Margin Source = "Manual" |
| Margin Source | `*_business_info.udfd["GTP Margin Source"]` / `["GST Margin Source"]` | "Financial" source is a stated TODO in **both** engines — neither derives margin from P&L gross-profit ratio yet, both silently fall back to manual/industry margin |
| GST turnover | `*_gst_analysis.udfd["GST Turnover 12M"]`, fallback native `turnover` (SP/PF) or `gross_sales` (Company) | Summed across all GST-return rows |
| PAT | `*_profit_and_loss_account.profit_after_tax`, latest **Audited** `finance_type` row only, sorted by `financial_year` | `bre.exs` filters to `finance_type == "Audited"` explicitly; `UBL_udc.exs` does **not** filter by finance_type — it takes the first row after string-sorting by `financial_year` regardless of Audited/Unaudited/Projected. This means an Unaudited or Projected row dated later could win in the UDC preview while `bre.exs` correctly ignores it — **a real divergence, see §6.3.** |
| Depreciation & Amortisation | `*_debits.depreciation_and_amortisation` (UK spelling) or `depreciation_and_amortization` (US spelling, SP only) | Combined single figure in both — no separate amortisation-only field exists |
| Director/Promoter remuneration | SP: `*_debits.udfd["Salary to promoter"]`; PF/Company native: `director_remuneration` | Constitution-branched, both engines handle this split identically |
| Rental income | SP/PF: `*_credits.udfd["Rental Income"]`; Company native: `other_operating_revenue_income` | `bre.exs` additionally gates this on `*_credits.udfd["Rental Income Supported"]` (boolean) — **UDC has no equivalent supported-flag gate at all**, it adds rental income unconditionally via ITR `house_property` — different source field *and* different validation, see §6.5 |
| Existing EMI / obligations | `*_existing_loans.monthly_obligations`, filtered by `obligated_for_foir` (SP) / `obligate_for_foir` (borrowers/PF/Co) | Both engines: if any loan is flagged, sum only flagged; else sum all. `bre.exs` additionally excludes loans closing within 6 months (adding their EMI back into ABB instead) and excludes Credit Card/Gold Loan interest — **UDC implements the same 6-month/Credit-Card/Gold-Loan exclusions** (added in the same rebuild), so this one is actually aligned. |
| Sister-concern income/obligations | `*_business_info.udfd["sister_concerns"]` registry (or flat election fields `Declare Sister Concern` / `SC *`) | **Implemented identically** in both engines — same completeness gating (Business Proof + Banking + ITR all "Uploaded"), same "FOIR-always" rule (obligations count even if docs incomplete, income uplift only if complete) |

### 4.4 Banking

| Concept | Path | Notes |
|---|---|---|
| ABB | `*_banking_analysis.average_bank_balance` (monthly average across records) | `bre.exs` **additionally** supports a day-wise ABB from `*_banking_analysis_breakdowns.udfd["5th Balance" … "30th Balance"]`, averaging six intra-month balance points across the policy-required lookback window (12 months Retail/Kerala, 6 months DST), and only falls back to the coarser monthly-average field when day-wise data is absent (and even then, only for non-DST rulesets — DST has **no** fallback, it requires day-wise data or reports a gap). `UBL_udc.exs` has **no day-wise capability at all** — it always uses the coarse monthly average. This is the single biggest capability gap between the two engines. |
| Adjusted ABB | ABB + add-back of EMIs on loans maturing ≤6 months | `bre.exs` only; no equivalent adjustment in `UBL_udc.exs` |
| Banking credit amount (churn numerator) | `*_banking_credit.business_credits` | `UBL_udc.exs` uses this directly, summed across all banking-analysis records (its own code has a standing `TODO(BRE-phase): confirm churn numerator`). `bre.exs` instead **annualises the day-wise monthly breakdown credits** (`prod_annual_credits = annualise(sum(monthly business_credits), months_counted)`) — a materially different aggregation, not just a different field name. |
| Net credit txn count | `total_credits − contra_credits` | Both engines compute this identically where used |
| Cheque returns (I/W, O/W) | `*_hygiene_check.no_of_iw_cheque_returns` / `no_of_ow_cheque_returns` | `bre.exs` prefers the day-wise breakdown hygiene rows, falling back to the flat hygiene-check rows; `UBL_udc.exs` only ever reads the flat hygiene-check rows |
| Live Private Funding Accounts | `*_banking_analysis.udfd["Live Private Funding Accounts (count)"]` | Identical field, identical ≤4 cap, in both |
| Account vintage (BKP) | Max `*_bank_accounts.account_age` across all accounts | Identical in both |

---

## 5. Assessment programs — policy vs. UDC scaffold vs. production BRE

### 5.1 ITR

| | Policy (Retail) | `UBL_udc.exs` scaffold | `bre.exs` production |
|---|---|---|---|
| Offered under | Retail only (not Kerala, not DST) | All 5 programs computed for every channel (but DST's `programs_offered` list excludes ITR/GRP/GST, so the preview column simply doesn't render) | `prod_workbook_na["DST"]` and `["Kerala"]` both explicitly N/A three ITR rows |
| Cash accrual | PAT + Dep&Amort + Interest + 60%×promoter salary | Identical formula (`profit_dscr`) | Identical formula (`prod_cash_accrual`) |
| DSCR floor | 1.00, deviation to 0.90 (Director), **to 0.80 (MD)** | `tier_dscr`: 1.0 / 0.9→Director / 0.8→MD / else not_allowed — **correctly implements the 3-band matrix** | **Only 2 bands**: ≥1.0 pass, ≥0.90 deviation (routes to Director only), <0.90 **hard fail with no MD escape** — the 0.80–0.90 MD relief in matrix item 31 is not implemented. **Confirmed defect, see §6.1.** |
| TOL/TNW ceiling | <4.0 hard in the workbook tab; matrix item 32 permits deviation to 6.0 (Director *and* MD) | `tier_leverage`: <4.0 nil / ≤6.0→Director / >6.0→not_allowed — **implements the matrix's 6.0 relief** | **Hard fail at ≥4.0, no deviation route at all** — its own code comment flags this exact gap ("Residual: the workbook holds TOL/TNW <4 as a hard gate while matrix item 32 permits up to 6... Ardent to reconcile"). **Confirmed defect, see §6.1.** |
| Revenue growth | ≥10%, deviation on shortfall | `tier_revenue_growth`: ≥10% nil / ≥0%→Director / ≥−10%→MD | Same *policy fact* checked (`change >= -10`) but folded into the turnover-trend rule (item 9a) rather than a dedicated revenue-growth deviation — functionally similar outcome, different code path |
| Eligible amount | DSCR-gated capacity | **Echoes the requested amount unchanged in every branch** — DSCR only creates a deviation, never actually caps the number shown as "eligible" | Computes a real DSCR-based EMI cap (`dscr_emi_cap`) and PVs it into `prod_eligible_amount` — **this is the correct behaviour**; UDC's preview is knowingly cosmetic here |

### 5.2 GTP (Gross Turnover Program)

| | Policy | UDC scaffold | bre.exs production |
|---|---|---|---|
| Turnover basis | Higher of audited financials or 12-month banking credit | `max(financials_turnover, banking_credit_amount)` — **correct**, this was a fix landed in the same rebuild that removed the old maker-selectable "GTP Turnover Basis" toggle | `Enum.max([prod_audited_turnover, prod_annual_credits])` — **correct, same policy rule**, but reads `prod_audited_turnover` (Audited-only P&L revenue) vs. UDC's `assessed_annual_turnover` UDF fallback to *any* latest-FY revenue — different underlying fields feeding the same "higher-of" logic |
| Margin | Industry or actual gross margin | `considered_margin.(gtp_margin_source)` | Same lookup, re-derived via regex-parsing the sibling file (see §4.3) |
| FOIR | ≤50L→65%, >50L→60% | `variant_config.foir["GTP"]` = breakpoint ₹50L / 65% / 60% — **matches policy exactly** | `prod_foir_cap`: GTP/GST >50L→60% else 65% (Kerala flat 65%, DST flat 75%) — **matches** |
| ABB/EMI | ≤50L→1.2, >50L→1.5 | `variant_config.abb_emi["GTP"]` breakpoint ₹50L, 1.2/1.5 — matches | `prod_required_abb_emi`: GTP ≤50L→1.2 else 1.5 — matches |
| Cash sales (Retail/Kerala) | 75% of last-6-months verified bills | UDC: `cash_sales_validated * 0.75` — **but wired into the GST branch, not GTP** (see §6.6) | `bre.exs`: `0.75 * cash_sales / 6.0` **inside the GTP monthly-income formula itself** — different program placement for the same policy clause |
| Cash sales (DST) | 3-month average × 2 | UDC: reads `*_gst_analysis.udfd["Cash Sales Validated"]`, computes `value × (2/3)` — mathematically equivalent to "average×2" **only if** that UDF stores a raw 3-month *total* (an explicitly flagged, unconfirmed assumption) | `bre.exs`: reads **`*_other_income_and_expenses.udfd["Month 1/2/3 Revenue*"]`** (three separate monthly UDFs), takes their mean, ×2 — **a completely different source field from UDC's.** **Confirmed defect, see §6.2.** |
| Other income cap | ≤50% of total income | Both cap identically (`min(other_income_raw, biz_income)`, algebraically the 50%-of-total rule) | Same |

### 5.3 GRP-SEP (Gross Receipts Program, self-employed professionals)

| | Policy | UDC scaffold | bre.exs production |
|---|---|---|---|
| Eligible profession | CA/CMA/CFA/Architect/Doctor(various)/CS, practising | UDC: gates on `Is SEP (Self-Employed Professional)?` + `Profession` UDF against a hardcoded qualifying list — **this degree/profession gate is UDC-only; it is not present anywhere in `bre.exs`'s catalogue.** | `bre.exs` gates only on constitution (`SP` only, N/A for PF/Company) and on two profitable audited years + ₹2.5L minimum — **no profession/degree check at all.** This is a real coverage gap: a non-qualifying-profession SEP could pass `bre.exs`'s GRP-SEP row entirely. |
| Min income | ≥₹2.5L from ITR, 2 consecutive profitable years | UDC: `rev_l_grp < 250_000` deviation + PAT≤0 either-year deviation | `bre.exs`: `prod_grp_annual < 250_000` fail (hard) + `prod_profitable_years < 2` fail (hard) — **stricter than UDC**: policy shortfalls here are Director/MD-deviation-eligible under matrix item 35 ("Out of Policy"), but `bre.exs` renders them as unconditional `prod_fail` (no deviation route at all) |
| Receipt growth cap | Increase capped at +50% of prior year; dip tolerated to −10% | UDC: `min(rev_l_grp, rev_p_grp * 1.5)` — matches the +50% cap | `bre.exs`: `min(raw, prior_year_income * 1.5)` — same cap, same formula |
| FOIR | ≤25L→65%, >25L→60% | `variant_config.foir["GRP"]` matches | `prod_foir_cap`: GRP-SEP >25L→60% else 65% — matches |
| ABB/EMI | Flat 1.2 (Retail) | `variant_config.abb_emi["GRP"]` = flat 1.2 — matches | `prod_required_abb_emi` GRP-SEP = flat 1.2 — matches |

### 5.4 GST

**This is the program with the largest confirmed formula divergence between the two engines — see §6.3 for the full breakdown.** Summary:

| | Policy | UDC scaffold | bre.exs production |
|---|---|---|---|
| Base formula | `Assessed Income = Margin × GST-12M-Turnover + rental income` | `max_assessed = gst_to * margin/100`; **then capped** at `min(max_assessed, PAT × 150%)` when PAT exists; **plus** a 75%-of-cash-sales addback | `prod_gst_income = (gst_12m × margin/100 + supported_rent_annual + PAT) / 12` — PAT is **added**, not used as a cap; **no cash-sales term at all**; no 150% cap language anywhere (the code comment says so explicitly) |
| Kerala overlay | Banking ≥80% of GST turnover; nil I/W returns (3mo); cash-profit positive | UDC: only implements the ≥80% banking check and the cash-profit check; explicitly PARKED the nil-I/W-returns check (no 3-month-windowed field available) | `bre.exs`: implements **all three** — 80% banking gate, 3-month nil-inward-return gate (`prod_iw_last3`), and (separately, as a general ITR check) profitability — **`bre.exs` is more complete here** |
| Turnover floor | ₹3 Cr (per the two policy PDFs read) | `variant_config.min_turnover` = ₹1 Cr for Main, ₹4 Cr for Kerala | `prod_rs.turnover_floor` = ₹1 Cr for "2L-100L", ₹4 Cr for Kerala — **both engines agree with each other, but neither matches the ₹3 Cr figure the policy PDF text states** for the general/Retail channel; `bre.exs`'s own code comment flags this exact gap ("the v2 workbook sets the Core floor at ₹1 Cr, reversing the 15-Jul verbal ₹3 Cr — Ardent to confirm") |

### 5.5 BKP (Banking Program)

| | Policy | UDC scaffold | bre.exs production |
|---|---|---|---|
| Model | ABB/EMI capacity only, no income assessment | Both engines agree: no assessed-income figure for BKP | Same |
| ABB/EMI required | ≤10L→1.2, 10-15L→1.5, >15L→2.0 (Retail); flat 1.5 (DST); 1.2/1.5 tiered at ₹10L (Kerala) | Hardcoded inline in the BKP branch, matches Retail's tiering; **DST and Kerala use the same generic `variant_config.abb_emi` path as GTP/GRP** rather than a BKP-specific entry (`variant_config.abb_emi` has **no `"BKP"` key in any channel** — this is a standing gap already flagged in prior-session memory) | `prod_required_abb_emi`: DST flat 1.5; Kerala ≤10L→1.2 else 1.5; else (Retail) BKP-specific ≤10L→1.2/≤15L→1.5/>15L→2.0 — **`bre.exs` correctly branches BKP by channel; `UBL_udc.exs`'s `variant_config` structurally cannot express a BKP-specific ratio for DST/Kerala because the map has no BKP key** |
| Deviation eligibility | "No ABB/EMI deviation will be allowed" for BKP | `tier_abb_emi(actual, required, deviation_eligible?)` called with `false` for BKP → `:not_allowed` on shortfall — **correctly enforces the no-deviation rule** | Matrix item 12 is explicitly "N/A for ABB Program" and `bre.exs`'s generic ABB-to-EMI rule doesn't special-case BKP out of it — it will still attempt to route a BKP ABB/EMI shortfall through the matrix's Director/MD relief (item 12) rather than hard-failing it. **Confirmed defect — inverse of the ITR/TOL case: here `bre.exs` is wrong and `UBL_udc.exs` is right.** See §6.1. |
| FOIR ceiling | "Should not be breached more than 150%" | **Not evaluated at all** — UDC's own code comment says no formula exists for BKP's income denominator, so it declines to guess | `prod_foir_cap` = 150% for BKP, **but `prod_assessed_monthly_income` is `nil` for BKP** (the `case` that computes it has no BKP clause), so the FOIR rule's own first branch (`is_nil(...) and program == "BKP" -> pass`) auto-passes every time. **Both engines effectively no-op this check, for different literal reasons** — this is a genuine open product question (what is BKP's FOIR income base?), not just a code bug, and it is the same open question in both files. |
| Bank vintage / credit activity | ≥2 yrs (Retail/Kerala), ≥1 yr (DST); ≥5/quarter or ≥8/6mo or ≥15/yr transactions | `variant_config.bkp_min_vintage_months` (24/12/24) matches; the 3-window transaction-count check is explicitly PARKED in UDC (only an unwindowed lifetime count is checked against 15) | `bre.exs` implements the **full 3-window check** (`credits_q>=5 and credits_6m>=8 and credits_year>=15`) using the day-wise breakdown data — **`bre.exs` is materially more correct here** because it has the day-wise capability UDC lacks |

---

## 6. Findings — confirmed errors, gaps, and inconsistencies

Ranked by materiality (credit-decision impact first).

### 6.1 `bre.exs` does not implement two deviation-matrix relief bands that `UBL_udc.exs` already implements correctly

- **DSCR (ITR):** matrix item 31 allows Director relief to 0.90 *and* MD relief to 0.80. `bre.exs`'s `"Core ITR Programme - DSCR"` rule only has a Director-tier branch (`>= 0.90`) and then **hard-fails everything below 0.90** with no MD escape. `UBL_udc.exs`'s `tier_dscr` correctly has the third band. **Fix:** add the `>= 0.80 → MD` branch to `bre.exs`, mirroring `tier_dscr` at `UBL_udc.exs:16721-16729`.
- **TOL/TNW (ITR):** matrix item 32 allows both Director and MD relief to 6.0. `bre.exs`'s `"Core ITR Programme - TOL/TNW"` rule is a **hard gate at <4.0 with zero deviation route** — its own inline comment already flags this as an unresolved residual item. `UBL_udc.exs`'s `tier_leverage` correctly implements the 4.0→6.0 Director band. **Fix:** port `tier_leverage`'s logic into `bre.exs`.
- **BKP ABB/EMI (inverse case):** matrix item 12 is explicitly "N/A for ABB Program." `UBL_udc.exs`'s `tier_abb_emi` correctly passes `deviation_eligible? = false` for BKP, producing a hard `:not_allowed`. `bre.exs`'s generic `"ABB-to-EMI Ratio"` rule has no BKP carve-out and will route a BKP shortfall through the Director/MD relief ladder anyway. **Fix:** add a BKP-specific branch to this `bre.exs` rule that hard-fails instead of calling `prod_dev`.

These three are the highest-value fixes in this whole audit: they are pure logic corrections (the correct band boundaries are already written and tested in the sibling file), not open policy questions.

### 6.2 DST cash-sales uplift reads two different source fields in the two engines

`UBL_udc.exs` reads `*_gst_analysis.udfd["Cash Sales Validated"]` and computes `value × 2/3`. `bre.exs` reads three separate UDFs — `*_other_income_and_expenses.udfd["Month 1 Revenue*"]`, `["Month 2 Revenue*"]`, `["Month 3 Revenue*"]` — averages them, and multiplies by 2. Both are attempting to encode the same DST policy illustration (3-month average × 2), but a maker filling in one field will not affect the other engine's number. **This will produce two different DST cash-sales figures for the same application** depending on which screen is read. **Fix:** pick one capture surface (the per-month fields are more faithful to the policy's own worked example and don't depend on an unconfirmed assumption about what "Cash Sales Validated" stores) and make both engines read it.

### 6.3 GST program: PAT is a cap in policy/UDC but an addend in `bre.exs`, and the cash-sales addback is missing entirely from `bre.exs`

Policy and `UBL_udc.exs` agree: `Capped Income = min(Margin × GST-Turnover, PAT × 150%)`, plus a 75%-of-verified-cash-sales addback. `bre.exs`'s `gst_monthly_income` formula instead **adds** PAT directly into the income figure (`(gst_12m × margin + rent + PAT) / 12`) and has no cash-sales term at all — its own code comment states "No 150%-of-ITR cap is applied" as a deliberate, known simplification. This is not a rounding difference; for any borrower where `PAT × 150% < Margin × Turnover`, the two engines will produce categorically different assessed incomes (UDC caps down, `bre.exs` doesn't cap and additionally inflates by adding raw PAT on top). **This needs a product decision, then one formula, ported to both files.**

Also, `UBL_udc.exs`'s PAT source itself has a bug independent of the above: it does **not** filter `*_itr_and_financials` rows to `finance_type == "Audited"` before taking the "latest" row by string-sorted `financial_year` — `bre.exs` does filter to Audited-only. An Unaudited or Projected row with a later-sorting `financial_year` string would win in the UDC preview. **Fix:** add the same `finance_type == "Audited"` filter to `UBL_udc.exs`'s `itr_rows` construction (around `UBL_udc.exs:16142-16148`).

### 6.4 Kerala-channel detection disagrees between engines

`UBL_udc.exs`'s own code comment is explicit: *"do not infer the variant from office-address state or any other proxy"* — it resolves `policy_variant` **solely** from `Sourcing Channel`. `bre.exs`'s `prod_kerala?` is `true` if **either** the office-address state is "kerala" **or** the channel is Kerela — i.e. `bre.exs` *does* infer from state, exactly the thing UDC's comment says not to do. A Retail-channel application with a Kerala office address would route to the Kerala ruleset in `bre.exs` (different bands/turnover-floor/margin) but show the Retail preview in the Eligibility Check tab. **This is a live routing inconsistency, not a documentation nit — flag to Ardent for a single authoritative rule before it causes a real misrouted sanction.**

### 6.5 Rental income: different source field, different validation gate

`UBL_udc.exs` sources rental income from ITR's `house_property` field and adds it unconditionally (no supporting-document gate) inside `annual_disp` for GTP/GST. `bre.exs` sources it from `*_credits.udfd["Rental Income"]` (or Company's native `other_operating_revenue_income`) and **hard-fails** the whole "Other-Income Cap and Rental-Income Validation" BRE row if that amount is present but `*_credits.udfd["Rental Income Supported"]` is not true. Two different fields, two different behaviours (silent inclusion vs. a hard gate) for what the policy treats as one concept ("100% of rent income as validated"). **Fix:** decide one field and one validation rule; `bre.exs`'s supported-flag gate is closer to the policy's "as validated" language and should likely be the target both engines converge on.

### 6.6 Cash-sales addback is wired to the wrong program in `UBL_udc.exs` for Retail/Kerala

The Retail/Kerala policy's 75%-of-verified-cash-sales clause appears under the **GTP** section of both policy PDFs read (it is a general cash-sales overlay, described once, applicable "across programs" per the ACPL note). `UBL_udc.exs` instead wires this 75% addback into its **GST** branch only (`cash_sales_component = cash_sales_validated * 0.75` inside the `"GST"` case), leaving GTP with no cash-sales addback for Retail/Kerala at all. `bre.exs` wires the same 75% term into **GTP**'s `gtp_monthly_income` formula, matching the policy's placement, and has no cash-sales term in GST. Net effect: for Retail/Kerala, `UBL_udc.exs` and `bre.exs` add the same policy clause to two *different* programs. **Fix:** move the 75% cash-sales term to GTP in `UBL_udc.exs` (or confirm with Ardent that GST-only was an intentional narrowing — nothing in the read policy text supports narrowing it to GST specifically).

### 6.7 GRP-SEP profession/degree gate exists only in `UBL_udc.exs`

The policy's relevant-degree list (CA/CMA/CFA/Architect/various medical/CS) is enforced in `UBL_udc.exs` via `Is SEP (Self-Employed Professional)?` + `Profession` UDFs. `bre.exs`'s GRP-SEP catalogue row never checks profession at all — only constitution (SP-only) and the income/profitability floors. A non-qualifying-profession sole proprietor with ≥₹2.5L ITR income and two profitable years would **pass `bre.exs`'s BRE row** despite failing the policy's degree gate. **Fix:** port the degree/profession check into `bre.exs`'s `"GRP-SEP Eligibility and Assessed Income"` clause.

### 6.8 GRP-SEP and general "Out of Policy" shortfalls are hard-failed in `bre.exs` instead of deviation-routed

Matrix item 35 ("Out of Policy Deviation") explicitly makes Director/MD able to approve anything not named in items 1-34 — and `UBL_udc.exs`'s `generic_out_of_policy_tier` (`:director`) is built exactly for this. Several `bre.exs` rules that have no dedicated matrix row (GRP-SEP income floor, GRP-SEP profitable-years floor, several others in §5) render as hard `prod_fail` with **no deviation route offered at all**, rather than using item 35's Director/MD relief the way `UBL_udc.exs` does uniformly. This understates what a Director/MD can actually approve per the matrix.

### 6.9 Structural gap already on record (prior session): `variant_config.abb_emi` has no `"BKP"` key in any channel

Confirmed still true after this full re-read. `UBL_udc.exs`'s BKP branch works around it with an inline hardcoded tier (matching Retail only); DST and Kerala BKP cases silently fall through to whatever the map's absence implies rather than an explicit BKP figure. `bre.exs` does not have this structural gap (it branches BKP by ruleset directly in code, not via a map lookup) — this is a `UBL_udc.exs`-side scaffold limitation, not a `bre.exs` defect.

### 6.10 DST churn floor — still an open, correctly-flagged decision (prior session, unresolved)

`UBL_udc.exs`'s `variant_config.dst.churn_floor_pct = 60.0` is explicitly marked PARKED in its own comment ("DST policy pages provided do not state a churn-of-turnover requirement anywhere... confirm with Ardent whether DST carries this check at all"). Because this flat 60% floor lives in the *shared* churn-check code path used by every program including GTP, it **is** actually applied to DST's GTP program in the live UDC preview today. `bre.exs` for DST uses a fundamentally different mechanism — a latest-3M-vs-prior-3M trend/dip check with **no flat percentage floor at all** (`prod_thresholds["DST"].churn_floor = nil`), which matches the DST policy text's actual wording ("3 months to 3 months turnover should be in increased trend"). **This is the same open item from the prior session, now with full confirmation from the policy PDF that `bre.exs`'s trend-only approach is the policy-correct one and `UBL_udc.exs`'s flat 60% is the one that needs to change** (previously this was ambiguous; the DST PDF, now fully read, contains no percentage churn floor anywhere).

### 6.11 Enquiry-ceiling rule shape is wrong for DST in `UBL_udc.exs` (confirmed, not just "PARKED")

`UBL_udc.exs`'s `tier_enquiry` applies the Retail/Kerala rule (≤7 in 3 months, +3/+5 deviation) to **every** channel including DST — its own comment acknowledges this is a stand-in. The DST policy text is explicit and structurally different: **≤5 unsecured-business-loan enquiries** and **≤3 personal-loan enquiries**, each over a **2-month** window, not one combined 3-month count. `bre.exs`'s `prod_thresholds["DST"]` already has the right *scalar* (`enquiries: 5.0, enquiry_window: "2M"`) but only tracks one combined enquiry count too — it does not split by loan type (business vs personal) either, because `number_of_enquiries` is a single field in the schema with no loan-type dimension. **This is a genuine schema gap** (no field distinguishes business-loan enquiries from personal-loan enquiries) affecting both engines equally, not just a `UBL_udc.exs` shortcoming — flag to Ardent as a data-capture requirement, not purely a formula fix.

### 6.12 Geo-catchment: the policy PDFs themselves are internally inconsistent

Both the Retail and DST policy PDFs state two different catchment radii in two different sections (Retail: 50/75 km by loan size vs. a flat 100 km "sales zone"; DST: 50 km catchment vs. a 35 km "sales zone"). Neither `.exs` file currently evaluates catchment via a state-aware/branch-distance rule at all — `bre.exs`'s `"Catchment / Geographic Radius"` row reads a single flat UDF `loan_requirement.udfd["Catchment Distance (km)"]` against `prod_catchment_limit` (50/75 km tier by amount, matching the *catchment* figure, not the *sales-zone* figure). This looks like the right choice already (catchment, not sales-zone, is the credit-eligibility concept) but should be explicitly confirmed with Ardent given the source PDFs' own internal inconsistency, so it doesn't get "corrected" to the wrong number later.

### 6.13 Turnover minimum for Retail/GST: policy text says ₹3 Cr, both engines say ₹1 Cr

Documented independently in both this audit's PDF extraction (§2.1/§5.4) and in `bre.exs`'s own inline comment. Both engines agree with each other (₹1 Cr) but disagree with the plain policy text (₹3 Cr) — this reads as a deliberate, already-approved workbook revision (`bre.exs`'s comment calls it "the v2 workbook... reversing the 15-Jul verbal ₹3 Cr") rather than a bug, but it is not yet confirmed in writing per that same comment. Carried forward as an open confirmation item, not a defect.

---

## 7. `UDC_FIELD_DICTIONARY.md` items now resolved by this read

Cross-checking that file's "VERIFY"/"GAP" list against the current code:

| Item | Prior status | Current resolution |
|---|---|---|
| `channel` path | "Candidate path is wrong... BRE still reads `loan_requirement.udfd[\"Sourcing Channel*\"]`" | **Resolved.** Both `UBL_udc.exs` and `bre.exs` now correctly read `application.udfd["Sourcing Channel"]`. |
| `tenure_months` | Candidate path wrong | **Resolved**, confirmed native `applied_loan_tenure`, used identically by both engines. |
| `end_use` | Candidate UDF wrong | **Resolved**, confirmed native `loan_requirement.end_use`, and `bre.exs` now has a full permitted-purpose list check against it. |
| `sister_concern` | Form-only capture, registry on `business_info.udfd` | **Resolved and fully wired** into FOIR/income in both engines with identical completeness gating. |
| `margin` / `margin_override` | "BRE currently reads only Industry Margin % (VERIFY)" | **Resolved** — both engines now consume the full Classification→lookup-table path with Manual as an explicit fallback/override lever, not just the manual UDF. |
| `dev_item`/`dev_tier`/etc. | Native `deviations.*` fields, candidate path wrong | **Resolved and operational** — `deviation_entry_ast` and `pre_sanction_deviation_raising_ast` in `bre.exs` both correctly target `deviations.type/level/comments/review_status`, and `bre.exs`'s `prod_dev` rows link directly to the pre-sanction deviation-raising form. |
| `aadhaar_link` | "NOT FOUND... no native/UDF status field" | **Still a gap** — `bre.exs`'s KYC check reads document presence + verification status only; there is still no explicit "PAN-Aadhaar Linked" status field anywhere. Unresolved. |
| `rent_supported` | "NOT FOUND" | **Resolved in `bre.exs` only** — `*_credits.udfd["Rental Income Supported"]` now exists and is enforced there (see §6.5). `UBL_udc.exs` still doesn't use it. |

---

## 8. Recommended punch list (priority order)

1. **Fix the two `bre.exs` deviation-band gaps** (§6.1: DSCR MD-tier, TOL/TNW deviation route) — pure logic ports from already-correct `UBL_udc.exs` code, no policy ambiguity, highest risk of an incorrectly hard-failed proposal today.
2. **Add the BKP no-deviation carve-out to `bre.exs`'s ABB-to-EMI rule** (§6.1) — currently *understates* risk by allowing a deviation the policy explicitly forbids.
3. **Resolve the DST cash-sales field split** (§6.2) — pick one capture UDF, update both engines.
4. **Resolve the GST assessed-income formula divergence** (§6.3) — product decision needed (cap-vs-add PAT, include/exclude cash-sales), then port to both.
5. **Fix `UBL_udc.exs`'s ITR-row Audited-only filter** (§6.3) — one-line fix, prevents Unaudited/Projected rows from silently winning "latest FY."
6. **Decide the Kerala-detection rule** (§6.4) — state-based, channel-based, or both — and make both engines agree.
7. **Unify rental-income source + validation gate** (§6.5).
8. **Move (or duplicate, if intentional) the 75% cash-sales addback into GTP in `UBL_udc.exs`** (§6.6), matching where the policy text and `bre.exs` both place it.
9. **Port the GRP-SEP profession/degree gate into `bre.exs`** (§6.7) — currently a real coverage hole, not just a preview/production mismatch.
10. **Confirm the DST churn mechanism with Ardent and retire `UBL_udc.exs`'s flat 60% DST floor** in favour of `bre.exs`'s trend-only approach (§6.10) — the DST policy PDF, now fully read, supports `bre.exs`'s approach.
11. **Add a `BKP` key to `variant_config.abb_emi` for all three channels** (§6.9) even though `UBL_udc.exs`'s hardcoded workaround currently masks the gap — it's still a latent scaffold defect.
12. **Escalate the enquiry-type-split schema gap to Ardent/product** (§6.11) — needs a new field (business-loan vs. personal-loan enquiry counts), not just a formula change.
13. **Get written confirmation of the ₹1 Cr vs ₹3 Cr Retail/GST turnover floor** (§6.13) and the catchment-vs-sales-zone radius figures (§6.12) — both engines already agree with each other on both; this is about closing the paper trail, not fixing code.
14. **Retire or clearly re-scope `ELIGIBILITY_ASSESSMENT_PROGRAM_REFERENCE.md` and `UBL_ASSESSMENT_PROGRAM_CALCULATION_REFERENCE.md`** — they describe an architecture that no longer exists and will actively mislead anyone who reads them without noticing this document.

---

## 9. Friction & Compliance Audit (Expert CRO Filter)

A conservative Tier-1 bank credit committee reviewing this system state for a co-lending OSP arrangement would raise:

- **Dual-engine divergence is a live audit-trail risk, not a cosmetic bug.** Items §6.2, §6.3, §6.4, §6.5, §6.6 mean the same application can show a different assessed income, a different eligible amount, or even a different *ruleset* depending on whether the maker is looking at the Eligibility Check preview or the BRE screen. For an OSP model — where Dash's job is to evaluate and record, while credit decision and funds stay with Ardent/partner — any daylight between what the platform previews and what it renders/records is a governance gap that will surface in an audit of decisioning consistency.
- **Two deviation-matrix relief bands are currently narrower in production than the approved matrix allows** (§6.1: DSCR MD-tier, TOL/TNW Director/MD-tier). This is the opposite of a control weakness — it's an over-conservative implementation — but it means proposals are being declined today that the bank partner's own approved matrix says a Director/MD may approve. Worth flagging as a customer-experience and portfolio-growth issue, not just a technical one.
- **One matrix item (BKP ABB/EMI, §6.1) is the reverse — under-enforced in production**, allowing a deviation the matrix explicitly disallows. This is the control-weakness direction and should be prioritized ahead of the over-conservative items above.
- **The enquiry-type split for DST (§6.11) cannot be evaluated with the current schema.** Until a business-loan/personal-loan enquiry-count distinction exists, DST's own written policy threshold is not actually being checked — the system is silently applying a different (single-count) rule than DST's policy states.
- **Two source PDFs contain internal numeric inconsistencies** (catchment/sales-zone radii, §6.12) that neither engine has been asked to reconcile — this should go back to Ardent for a single corrected policy figure before either "50/75/100 km" or "35/50 km" is locked into a compliance-facing document.

---

*This document analyzes internal system configuration and policy text only; no borrower, lender, or individual-level data was read or is referenced. No PII redaction was required for this pass.*
