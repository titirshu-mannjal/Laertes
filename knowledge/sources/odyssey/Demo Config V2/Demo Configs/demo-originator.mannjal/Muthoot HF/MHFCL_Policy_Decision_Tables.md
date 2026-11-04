# MHFCL — Credit & Technical Policy Decision Tables
**Source:** Credit Policy (Feb 2026) + Technical Policy (Aug 2024) + bre.exs + udc.exs  
**Purpose:** Data-driven reference for Credit / Ops / Finance decision-making at every BRE stage  
**BRE Status Legend:** 🟢 Pass · 🟡 Deviation · 🔴 Fail · ⚪ Missing/Incomplete Data

---

## TABLE 1 — Product Parameters at a Glance

| Parameter | Home Loan (HL) | Loan Against Property (LAP) |
|---|---|---|
| **Applicant Type** | Individuals only | Individuals only |
| **Min Loan Amount** | ₹3.00L (standard) · ₹2.00L (Self-Construction/Extension) · ₹0.75L (Home Improvement) | ₹3.00L |
| **Max Loan Amount** | ₹75.00L | ₹50.00L |
| **Tenure (min)** | 36 months (3 yrs) | 36 months (3 yrs) |
| **Tenure (max)** | 240 months (20 yrs) | 180 months (15 yrs) |
| **Max EMI Tenor** | 360 months (RPLR change scenario) | 360 months (RPLR change scenario) |
| **Sanction Validity** | 90 days (extendable) | 90 days (extendable) |
| **Property Type** | Residential | Residential / Residential-cum-Commercial |
| **Min Property Value** | — | ₹7.00L |
| **Portfolio Cap** | Base HL >₹25L ≤ 15% of outstanding | Base LAP >₹25L ≤ 10% of outstanding |
| **ROI** | Benchmark-linked (RPLR), risk-based spreads; pricing grid exception needs deviation | Same |
| **Co-Applicant** | Mandatory; all co-owners must be co-applicants | Mandatory |
| **Acceptable Co-App Relationships** | Father · Mother · Spouse · Son · Brother | Same |
| **Mortgage** | First charge; equitable mortgage; Original title deeds deposited | Same |
| **Presentation Cycle** | 5th / 10th of each month | Same |
| **ECS/NACH** | Mandatory | Mandatory |
| **Additional Cheques** | 6 banking cheques (EMI/Security PDC) | 6 banking cheques |
| **Cheque Bounce Charge** | ₹500 + GST | ₹500 + GST |
| **Prepayment (Floating HL individual)** | NIL from any source | Per slab (5% <12m, 3% >12m) |
| **Prepayment (Fixed / Business purpose)** | 5% if <12m; 3% if >12m | 5% if <12m; 3% if >12m |

### HL Sub-Products & Loan Amount Bands

| Sub-Product | Min Loan | Max Loan | Min Tenure | Max Tenure | Key Note |
|---|---|---|---|---|---|
| Builder Purchase Property | ₹3.00L | ₹75.00L | 36 m | 240 m | — |
| Resale Purchase Property | ₹3.00L | ₹75.00L | 36 m | 240 m | — |
| Self-Construction Property | ₹2.00L | ₹75.00L | 36 m | 240 m | Staged disbursement |
| Home Improvement Loan | ₹0.75L | ₹75.00L | 36 m | 240 m | Pre-sanction technical visit mandatory |
| Home Extension Loan | ₹2.00L | ₹75.00L | 36 m | 240 m | — |
| Plot + Construction | ₹3.00L | ₹75.00L | 36 m | 240 m | Construction must complete within 3 yrs of plot purchase (RBI) |
| Home Loan Balance Transfer (BT) | ₹3.00L | ₹75.00L | 36 m | 240 m | LTV capped: Self-emp 70%, Salaried 75% (excl. insurance) |

### LAP Sub-Products

| Sub-Product | Min Loan | Max Loan | Min Tenure | Max Tenure |
|---|---|---|---|---|
| Property Loan (Fresh LAP) | ₹3.00L | ₹50.00L | 36 m | 180 m |
| Balance Transfer (LAP BT) | ₹3.00L | ₹50.00L | 36 m | 180 m |
| Balance Transfer + Top-Up | ₹3.00L | ₹50.00L | 36 m | 180 m |
| Existing Top-Up (Internal HL) | ₹3.00L | ₹50.00L | 36 m | 180 m |
| Existing Top-Up (Internal LAP) | ₹3.00L | ₹50.00L | 36 m | 180 m |
| Top-Up for HL BT Customer | ₹3.00L | ₹50.00L | 36 m | 180 m |

---

## TABLE 2 — LTV Grid (Section 7.3)

### Home Loan LTV

| Loan Slab | Max LTV (incl. insurance) | Lower of |
|---|---|---|
| ≤ ₹30.00L | **90%** | Realizable Value |
| ₹30.00L – ₹75.00L | **80%** | Realizable Value |
| > ₹75.00L | **75%** | Realizable Value |
| HL BT – Self-Employed | **70%** (excl. insurance) | Realizable Value |
| HL BT – Salaried | **75%** (excl. insurance) | Realizable Value |

### LAP LTV

| Scenario | Max LTV |
|---|---|
| Standard LAP | **60%** (excl. insurance) |
| With Insurance add-on | Up to **70%** |

### Valuation Requirements

| Trigger | Requirement |
|---|---|
| All loans | 1 valuation (Internal BTM or empaneled valuer) |
| HL ≥ ₹20L · LAP ≥ ₹20L | **2 valuations** (BTM + independent empaneled valuer); lower of two considered |
| HL/LAP > ₹30L (credit policy) | **2 valuations** |
| Loan ≥ ₹50L (RBI) | Min 2 valuations, ≥1 independent |
| Loan ≥ ₹75L (RBI) | Minimum 2 independent valuations |
| Staff loan (any amount) | 2 valuations mandatory; vetted at HO |
| Initial purchase from State Housing Board | At company/Board discretion |
| Documented transaction value vs FMV | Lower of the two = LTV base |
| NPA accounts | Re-valuation annually |

> **LTV BRE logic (bre.exs):** LTV Check moved to `bre_property_verification.exs`. Valuation figure = `distress_value` or `market_value` from CAM cell references (cam:B437, cam:B434).

---

## TABLE 3 — Credit Eligibility Criteria (Section 6)

| Parameter | Salaried | Self-Employed |
|---|---|---|
| **Min Age (Application Date)** | 21 years | 21 years |
| **Max Age at Loan Maturity (Applicant)** | 60 yrs / Retirement (whichever lower); Pensioner: 65 yrs | 65 years |
| **Max Age at Loan Maturity (Co-Applicant — income considered)** | Same as applicant norms | Same as applicant norms |
| **Max Age at Loan Maturity (Co-Applicant — non-financial only)** | 75 years | 75 years |
| **Guarantor Age** | Same as co-applicant norms | Same as co-applicant norms |
| **Min Household Income** | ₹15,000 pm | ₹15,000 pm |
| **Cash Salary Cap** | ₹20,000 pm (above this, bank credit only) | N/A |
| **Employment/Business Stability** | Min 3 yrs total; 2 yrs current assignment | Min 5 yrs business; 2 yrs current locality |
| **Residence Stability** | 5 yrs same city; 3 yrs same location | Same |
| **Bureau Score (min)** | ≥ 600 | ≥ 600 |
| **Eligible Income Calculation** | Avg 3-month net salary + 50% consistent non-fixed (last 6m) | Assessed Net HH Income post PD |
| **PD Mandatory** | Yes (workplace/residence); Cash salaried: mandatory FI | Yes (business site) |
| **Residence Verification** | Mandatory (Credit Officer / FI / RCU) | Mandatory |
| **FOIR Applicable Loans** | Only loans with >6 EMI balance tenure | Same |

### Age BRE Decision Table (bre.exs logic)

| Role | Pass Range | Deviation Trigger | Fail |
|---|---|---|---|
| Applicant | 21–60 years (salaried) / 21–65 (SENP) | Outside range | Below 18 (no override) |
| Co-Applicant | 18–70 years | Outside range with deviation approval | — |
| Guarantor | 18–70 years | Outside range with deviation approval | — |

| Deviation | Min Authority | Notes |
|---|---|---|
| Age < min (applicant/co-app/guarantor) | L1A | Only if another applicant/co-app > 21 yrs; no approval <18 yrs |
| Age > max (applicant/co-app/guarantor) | L1A ≤5 yrs excess; L2A >5 yrs excess | EOT age up to 75 yrs |

---

## TABLE 4 — FOIR Calculation Norms (Section 7.1)

### FOIR Formula
```
FOIR = (Proposed EMI + Existing Obligations) / Monthly Income × 100
```

### FOIR Policy Ceilings

| Monthly Income Band | Standard Max FOIR | With Group Credit Life |
|---|---|---|
| ₹10,000 – ₹20,000 | **40%** | **45%** |
| ₹20,001 – ₹50,000 | **50%** | **55%** |
| > ₹50,000 | **55%** | **60%** |

### FOIR BRE Decision Table (bre.exs logic)

| Computed FOIR | Status | Action |
|---|---|---|
| No income data available | ⚪ Missing | Capture income source |
| ≤ policy ceiling for income band | 🟢 Pass | None |
| > policy ceiling by ≤5% | 🟡 Deviation | Approve at L1A |
| > policy ceiling by >5% | 🟡 Deviation | Approve at L2A |

### Income Source Priority (bre.exs — FOIR stream selection)

| Stream | Data Source | Factoring Method |
|---|---|---|
| **1. Business Credits** | Bank statement analysis (avg business credits) | × Industry Margin % |
| **2. Kachha Bills (Informal)** | 3-month avg revenue (Month 1/2/3 UDF) | × min(Net Margin × Factor, Industry Margin) · Factor = 1.0 if ABC/Revenue >0.75, else 0.75 |
| **3. PD / Field-Assessed Income** | Per-month sale × sale price (ITR financials) | × Industry Margin % |
| **4. Salary** | Net salary from salary records | 100% (no haircut) |

*System auto-selects the highest available stream; all three assessed and displayed in CAM.*

### Industry Margin Table (bre.exs — `industry_margins`)

| Nature of Business | Urban Margin | Rural Margin |
|---|---|---|
| Agri Cultivation | 75% | 75% |
| Dairy / Milk Production | 65% | 65% |
| Allied Agri Activities | 55% | 55% |
| Services / Job Works | 45% | 45% |
| Manufacturing | 30% | 30% |
| Retail Trade | 25% | 25% |
| Wholesale Trade | 15% | 15% |
| Salary / Rental / Pension / Interest | 100% | 100% |
| Unknown / Not Mapped | 20% (default) | 25% (default) |

---

## TABLE 5 — DIR Calculation Norms (Section 7.2)

### DIR Formula
```
DIR = (Approved EMI + Fixed Obligations + Household Expenses) / Monthly Income × 100
```

| Parameter | Value |
|---|---|
| Max DIR | **90%** |
| Scope | All SENP / informal segment applicants |

---

## TABLE 6 — EMI Calculation Formula

```
EMI = P × R × (1+R)^N / ((1+R)^N − 1)
where:
  P = Loan Amount (principal)
  R = Annual Interest Rate ÷ 12 ÷ 100  (monthly rate)
  N = Tenure in months
```

---

## TABLE 7 — Banking Assessment BRE (Section 7.4 + bre.exs)

### Bank Statement Coverage

| Loan Amount | Required Statement Period | Status if Missing |
|---|---|---|
| > ₹1,00,000 | **≥ 6 months** (statement_diff > 180 days) | ⚪ Missing |
| ≤ ₹1,00,000 | **≥ 3 months** (statement_diff > 90 days) | ⚪ Missing |

### Banking BRE Decision Table

| BRE Check | Pass Condition | Deviation Trigger | Notes |
|---|---|---|---|
| **Bank Account Verification** | Statement period meets coverage threshold | Statement period short | bre.exs line ~3389 |
| **Transaction Activity** | Last transaction ≤ 31 days ago | Last transaction > 31 days | L2/L3 justification needed |
| **EMI/Chq Bounce — L6M** | ≤ 2 bounces in last 6 months | > 2 bounces in L6M | bre.exs line ~3396 |
| **EMI/Chq Bounce — L1M** | 0 bounces in last 1 month | Any bounce in L1M | bre.exs line ~3423 |
| **Average Banking Credits (ABC)** | Loan ≤ ₹3L → no min; Loan > ₹3L → ABC ≥ 2× EMI | ABC < 2× EMI | bre.exs line ~3542 |
| **Average Bank Balance (ABB)** | Loan ≤ ₹3L → no min; Loan > ₹3L → ABB ≥ 0.5× EMI | ABB < 0.5× EMI | bre.exs line ~3582 |

### Surrogate Program: Banking Surrogate

| Criterion | Value | Deviation Authority |
|---|---|---|
| Target Segment | SEP / SENP | — |
| Loan Range (HL) | ₹10L – ₹75L | — |
| Loan Range (LAP) | ₹10L – ₹50L | — |
| LTV (HL) | 75% incl. insurance | — |
| LTV (LAP) | 60% incl. insurance | — |
| ITR Required | Not required ≤ ₹20L; Mandatory > ₹20L | — |
| Primary Bank Vintage | **≥ 24 months** | L1 |
| Max Accounts Clubbed | **3** (incl. spouse account) | L1 |
| Other Account Vintage | **≥ 12 months** | L1 |
| Min Monthly Activity | **≥ 5 credits + 3 debits per month** | L1 (min 3C+2D) |
| Max Inward Bounces (L12M) | **≤ 4** per account | L2 |
| Max Outward Bounces (L12M) | **≤ 4** per account | L1 |
| Loan Eligibility | EMI ≤ 1.5× ABB; Min ABB ₹10,000 pm | — |
| CC/OD Accounts | **Not eligible** for this program | — |
| RCU | Bank statement RCU mandatory | — |

### Surrogate Program: Low LTV

| Criterion | Value |
|---|---|
| Target Segment | All profiles |
| LTV (HL) | 50% incl. insurance |
| LTV (LAP) | 45% incl. insurance |
| EMI / ABB Ratio | ≥ 0.5 |
| ITR Required | Not required ≤ ₹20L; Mandatory > ₹20L |
| Income Assessment | Mandatory |
| RCU | Bank statement RCU mandatory |

---

## TABLE 8 — Credit Bureau BRE (Section 6.7 + bre.exs)

### Credit Score Decision Table (CIBIL / Equifax / CRIF)

| Score Range | Applicant Status | Co-Applicant Status | Policy Ref |
|---|---|---|---|
| 600 – 900 | 🟢 Pass | 🟢 Pass | Section 6.7 |
| 575 – 599 | 🟡 Deviation (L1A) | 🟡 Deviation | Section 6.7 / Section 13 |
| < 575 (excl. NTC) | 🔴 Fail | 🔴 Fail | Section 6.7 |
| -1 / NTC (New to Credit) | 🟡 Deviation | 🟢 Pass | Section 6.7 |
| No bureau pulled | ⚪ Missing | ⚪ Missing | Section 6.7 |

> **Bureau deviation (Row 26 of deviation matrix):** Minimum score 600 for applicant and co-applicant. Deviation approved at **L1A**.

### DPD / Overdue BRE

| Condition | Status | Action |
|---|---|---|
| Bureau: No 90+ DPD in last 2 years | 🟢 Pass | — |
| Bureau: 90+ DPD present in last 2 years | 🟡 Deviation | L2A approval |
| Bureau: 30+ DPD in last 12 months | 🟡 Deviation | L1A approval |
| Credit overdue > ₹5,000 (active, last 12m) | 🟡 Deviation | Need clearance proof |
| Credit overdue ≤ ₹5,000 | 🟢 Pass | — |
| No existing loan records | 🟢 Pass | No overdue concern |

---

## TABLE 9 — Demographics BRE (bre.exs)

| BRE Check | Pass Condition | Deviation | Fail | Policy Ref |
|---|---|---|---|---|
| **Age Validation** | Applicant 21–60/65; Co-App 18–70 | Outside range | < 18 yrs | Section 6.1/6.2 |
| **Gender & Co-Applicant** | Female applicant/co-app present + immediate family co-app | No female or wrong relationship | No co-applicant | Co-App section |
| **Identity & Address Proof (KYC)** | (PAN + Aadhaar) OR (Form 60 + Voter ID + Aadhaar) + Address | Partial docs | No address proof | Section 9 |
| **Residential Ownership** | Ownership proof verified (utility bill / property tax / cert.) | Proof not available | — | Section 6.5 |
| **Income Documentation** | ITR OR Salary OR Other Income entries present | Missing + loan < ₹3L | Missing + loan ≥ ₹3L | Section 7.5 |
| **Business KYC (BKYC)** | Udhyam cert. verified | Missing | — | Section 9 / KYC |
| **Minimum Income** | HH income ≥ ₹15,000 pm | Income ₹7,500–₹15,000 (L2A) | < ₹7,500 | Section 6.6 |

### KYC Documents Reference

| KYC Category | Required Documents |
|---|---|
| **Identity Proof (Any Two)** | Valid Passport · PAN Card · Driving Licence · Voter ID · Aadhaar/UID · Photo ID (Govt/PSU) |
| **PAN Rule** | Mandatory for financial applicant/co-applicant. Form 60 acceptable for non-financial co-applicant. |
| **Aadhaar** | Mandatory for all applicants and co-applicants |
| **Residence Proof (Any One)** | Passport · Driving Licence · Voter ID · Electricity/Telephone Bill · Registered Sale Deed · Leave & Licence · Bank Passbook (≤3m) · Aadhaar · Notarised Affidavit (co-applicant only) |
| **Age Proof (Any One)** | Passport · PAN · Driving Licence · Voter ID · Birth/School Certificate · Aadhaar |
| **Signature Proof (Any One)** | Passport · PAN · Driving Licence · Bank verification |
| **Business KYC (BKYC)** | Udhyam/Udyam Registration Certificate *(mandatory for LAP cases)* |

---

## TABLE 10 — Loan Requirement Assessment BRE (Section 4 + bre.exs)

### 4-State BRE Matrix

| BRE Check | ⚪ Missing | 🟢 Pass | 🟡 Deviation | 🔴 Fail |
|---|---|---|---|---|
| **Product Type** | Not selected | HL or LAP | — | Any other value |
| **Sub-Product** | Not selected | Valid for chosen product | — | Invalid for product |
| **Loan Amount** | Amount = 0 or blank | Within policy band | Top-up case below minimum | Below min (fresh) · Above max |
| **Tenure** | Blank | HL: 36–240m · LAP: 36–180m | Below 36m (deviation route if policy allows) | Outside allowed range |
| **Interest Rate** | Not selected | Matches pricing grid | Outside pricing grid | No pricing available |
| **Loan Purpose / End Use** | Blank | Valid declared purpose | Unclear but curable purpose | Illegal/speculative (betting, gambling, hawala, money laundering) |

### Loan Amount Matrix (bre.exs — `{min_amount, max_amount}`)

| Product | Sub-Product | Min Amount | Max Amount |
|---|---|---|---|
| HL | Home Improvement | ₹75,000 | ₹75,00,000 |
| HL | Self-Construction · Home Extension | ₹2,00,000 | ₹75,00,000 |
| HL | All other sub-products | ₹3,00,000 | ₹75,00,000 |
| LAP | All sub-products | ₹3,00,000 | ₹50,00,000 |

> **Below minimum:** Top-up cases → 🟡 Deviation. Fresh cases → 🔴 Fail. Deviation approved at **L1A**.

---

## TABLE 11 — Income Assessment Methods (Section 7.5)

### Segment Classification & Assessment Method

| Segment | Profile | Income Calculation Method | Key Documents |
|---|---|---|---|
| **Formal Salaried** | Govt/PSU/reputed private | Avg 3-month net salary + 50% consistent non-fixed (last 6m) | Salary slips (6m) · Form 16/ITR (2 yrs) · Bank statements (6m) · Employment letter |
| **Formal SEP/SENP** | Documented self-employed | ITR-based assessed net income | ITR (2 yrs) · GST returns · Bank statements · Business proof · Vintage proof |
| **Cash Salaried (Informal)** | Cash wage earner | PD-assessed; salary certificate | Bank statements · Salary certificate · Attendance register |
| **Informal SENP** | Small business, cash economy | PD + kachha/pakka bills + banking credits | Bank statements · Kaccha/Pakka bills · Business proof · Vintage proof · ITR if available |

### Income Assessment Priority (bre.exs — stream selection for FOIR)
1. **Business Credits** (banking channel avg) → factored by industry margin
2. **Kachha Bills** (3-month avg revenue) → factored by min(net margin × factor, industry margin)
3. **PD Income** (field-assessed; per month sale × sale price) → factored by industry margin
4. **Salary** (net salary; 100% — no haircut)

---

## TABLE 12 — Technical Policy: Property Appraisal Decision Table

### Property Age Rules (Section 4.1.12)

| Property Age | Requirement | Notes |
|---|---|---|
| < 30 years | Standard appraisal | Normal process |
| ≥ 30 years | Structural stability certificate from licensed structural engineer **mandatory** | Unless otherwise specified |
| ≥ 50 years | **No lending** (unless pre-ratified) | Deviation to L3 |
| Residual life at loan maturity | **Minimum 10 years** remaining | Applies to all products |

### Property Age BRE

| Condition | Status | Authority |
|---|---|---|
| Residual age ≥ loan tenure + 10 yrs | 🟢 Pass | — |
| Residual age < loan tenure + 10 yrs by ≤ 5 yrs | 🟡 Deviation | L2A / L2D |
| Property ≥ 50 yrs | 🔴 Fail / Pre-ratified deviation | L3 |
| Structural cert. missing (>30 yr property) | ⚪ Missing | — |

### Property Type — Acceptance

| Property Type | HL | LAP |
|---|---|---|
| Residential apartment | ✅ | ✅ |
| Individual house / bungalow / row house | ✅ | ✅ |
| Group housing | ✅ | ✅ |
| Plot + Construction | ✅ | ❌ |
| Residential-cum-commercial | ❌ | ✅ |
| Agricultural land | ❌ | ❌ |
| Under litigation / disputed title | ❌ | ❌ |

### Technical Appraisal Checklist

| Appraisal Item | Verifying Officer | Status |
|---|---|---|
| Physical existence & location | BTM / Empaneled Valuer | Mandatory |
| Building plans & authority approvals | BTM | Mandatory |
| Land status (NA vs Agricultural) | BTM | Mandatory |
| Specifications vs. actual construction | BTM | Mandatory |
| Estimated cost of construction | BTM | Mandatory |
| NDMA compliance (seismic zone, structure type) | BTM | Mandatory |
| Sanctioning authority certificates | BTM | Mandatory |
| Water, sewage, electricity availability | BTM | Mandatory |
| Builder reputation | BTM | Mandatory (APS cases) |
| Work progress (construction cases) | BTM | Before each disbursement |
| Owner's contribution confirmed | BTM | Before disbursement |
| Existing structure age & durability | BTM | Resale / LAP / Extension |
| Occupation of property | BTM | Verify who is occupying |
| Local development rules compliance | BTM | Area-specific |

### Negative Properties — Auto Reject Triggers

| Category | Examples |
|---|---|
| **Legal** | Litigation / disputed title · Already mortgaged / encumbered · Defective title deeds · Govt acquisition / public project notification |
| **Structural** | Dilapidated / structurally unsafe · Flood/landslide/seismic zone · No basic infrastructure · No municipal approvals / OC |
| **Marketability** | Low-demand markets · Resale restrictions (tribal land, agri land in urban zone) |
| **Environmental** | Near hazardous industry / waste site · High crime area · CRZ / forest / coastal zone |
| **Financial** | Pending property tax / stamp duty · Unclear or overvalued property |

---

## TABLE 13 — Disbursement Schedule (Technical Policy Section 4.4)

### Multi-Storied Building / Apartment

| Stage | % Completion | % Disbursable |
|---|---|---|
| Basement / Plinth Completion | 20% | 20% |
| RCC Work Completion | 50% | 50% |
| Brick Work Completion | 65% | 65% |
| Plaster Work Completion | 80% | 80% |
| Flooring Work Completion | 90% | 90% |
| Finishing (Electric Meter + Water connection) | 100% | 100% |

> **Applicable to:** RERA approved / APF / Competent Authority approved projects. Min SOC 70% at time of first disbursement. Gram Panchayat excluded.

### Self-Construction / Plot + Construction (Ground + 2 Floors)

| Stage | % Completion | % Disbursable |
|---|---|---|
| Digging / Excavation (New Stage) | 0% | 10% |
| Plinth / Basement Completion | 20% | 40% |
| RCC Work Completion | 50% | 60% |
| Brick Work Completion | 65% | 75% |
| Plaster Work Completion | 80% | 90% |
| Flooring & Wood Work Completion | 90% | 100% |

> Remaining finishing work to be completed within 30 days of final disbursement.

### LAP Disbursement

| Condition | Disbursement |
|---|---|
| Property SOC = 100% | Single disbursement |
| Property SOC < 100% | Part 1: as per current SOC · Part 2: after 100% completion (BTM confirmed) |

### Purchase Cases (Complete Properties)

| Scenario | Disbursement |
|---|---|
| Builder case (100% complete) | Single · Paid to builder on demand letter |
| Resale / Mortgage / Takeover | Single |
| Own construction | Paid to borrower directly in stages |

---

## TABLE 14 — Technical Deviation Matrix (Technical Policy Section 5)

| Sr | Deviation Type | Recommending | Approving |
|---|---|---|---|
| 1 | Residual age / property age not as per norms; land value only considered | L1 (BTM) | L1 (RTM) |
| 2 | Sanction MAP not available (property < 10 yrs, independent house) | L1 | L1 |
| 3 | Horizontal & vertical deviation | L1 | **L2** |
| 4 | Boundary mismatch | L1 | L1 |
| 5 | Property projections beyond plot limit (balcony, etc.) within plot | L1 | L1 |
| 6 | Coverage of setback / open margins incl. 60% front setback | L1 | **L2** |
| 7 | Amalgamation & subdivision; higher of two valuations considered | L1 | L1 |
| 8 | Physically amalgamated flats | L1 | **L3** |
| 9 | Funding incomplete / under-construction in non-APF project | L1 | L1 |
| 10 | Property/project in negative area / beside religious/community dominant area | L1 | **L2** |
| 11 | — | — | — |
| 12 | Road access < 8 ft | L1 | **L2** |
| 13 | Layout / floor plan not available | L1 | L1 |
| 14 | Min area/value: Plot <350 sqft · House <350 sqft · Apartment <200 sqft · Land <₹3L | L1 | **L2** |
| 15 | Max land area > 5,000 sqft | L1 | **L2** |
| 16 | Usage deviation in collateral | L1 | **L2** |
| 17 | Collateral in demolition list / road widening | L1 | **L2** |
| 18 | Collateral near waterbody / railway / HT line (setback not met) | L1 | **L2** |
| 19 | Less development / habitation (15–30%) | L1 | **L2** |
| 20 | CRZ — within 400–500m from sea / high tide line | L1 | **L2** |
| 21 | Up to 10% accelerator disbursement above policy | — | L1 |
| 22 | Non-risk-impacting technical waiver (not covered above) | L1 | L1 |
| 23 | Risk/business-impacting waiver (not covered above) | L2 | **L3** |

> Where RTM not available: BTM (L1) sends directly to L2 for approval.

---

## TABLE 15 — Credit Deviation Matrix (Section 13)

| Sr | Deviation | Min Authority | Notes / Limits |
|---|---|---|---|
| 1 | Pricing grid deviation (ROI) | L1A–L2C | As per pricing grid defined from time to time |
| 2 | Minimum loan amount (top-up only, not fresh) | **L1A** | Amount < policy minimum |
| 3 | Minimum loan tenure | **L2A** | Must be ≥ 36 months |
| 4 | Processing fee charges | L2A / L2B / L2C | — |
| 5 | Min age (Applicant / Co-App / Guarantor) | **L1A** | Only if another applicant > 21 yrs; no approval < 18 yrs |
| 6 | Max age (Applicant / Co-App / Guarantor) — ≤5 yrs excess | **L1A** | — |
| 6 | Max age > 5 yrs excess | **L2A** | EOT age up to 75 yrs |
| 7 | Max age non-financial co-applicant | **L2A** | — |
| 8 | Non-recurring income > 50% of income | **L1A** | Up to 100% consideration |
| 9 | Min income < ₹15,000 pm (down to ₹7,500) | **L2A** | Both salaried and self-employed |
| 10 | >6 EMI balance tenure not in FOIR | **L2A** | Up to additional 6 months |
| 11 | Cash salary > ₹20,000 pm | **L2A** | — |
| 12 | Residence stability < 3 yrs | **L1A** | — |
| 13 | City stability < 5 yrs | **L1A** | — |
| 14 | Employment stability < norms | **L1A** | — |
| 15 | Total work experience < norms | **L1A** | — |
| 16 | Current business stability < 2 yrs | **L1A** | — |
| 17 | Total business stability < 5 yrs | **L1A** | — |
| 18 | RCU referred cases | **L1A** | — |
| 19 | RCU failed cases | **L1A** | — |
| 20 | RCU negative cases | **L2A** | — |
| 21 | RCU discrepant cases | **L2A** | — |
| 22 | Negative area | **L1A** | — |
| 23 | FOIR deviation ≤5% above ceiling | **L1A** | — |
| 23 | FOIR deviation >5% above ceiling | **L2A** | — |
| 24 | Bureau: 90+ DPD in last 2 yrs (term loans) | **L2A** | Auto, Business, Consumer, HL, LAP |
| 25 | Bureau: 30+ DPD in last 12 months (term loans) | **L1A** | Same |
| 26 | Bureau score < 600 | **L1A** | Applies to both applicant and co-applicant |
| 27 | Caution profile | **L1A** | — |
| 28 | Restricted profile | **L2A** | — |
| 29 | Gap between 2 ITR filings < 9 months | **L1A** | — |
| 30 | LTV deviation ≤5% | **L1A** | Subject to regulatory norms for HL |
| 30 | LTV deviation >5% | **L2A** | — |
| 31 | Property age / residual value < stipulated by ≤5 yrs | **L2A / L2D** | — |
| 32 | Geo limit ≤ 60 km | **L1A** | — |
| 32 | Geo limit > 60 km | **L2A / L2B / L2C** | — |
| 33 | Foreclosure charges < stipulated | **L3** | — |
| 34 | Insurance premium > 4.5% | **L1A** | — |
| 34 | Insurance premium < 4.5% | **L2A / L2B / L2C** | — |

---

## TABLE 16 — Delegation of Authority (DOA) Matrix (Section 12)

| Level | Sanction Limit | Positions |
|---|---|---|
| **L1A** | ₹30.00L | Zonal / Regional / Deputy Regional / Area Credit Manager |
| **L1B** | — | Zonal / Regional / Deputy Regional / Operations Manager |
| **L1C** | — | Regional Business Head |
| **L1D** | — | Regional Technical Manager |
| **L2A** | ₹75.00L | Head Credit / National Credit Manager (NCM) |
| **L2B** | ₹75.00L | Head Operations |
| **L2C** | ₹75.00L | Head Sales / CBO |
| **L2D** | ₹75.00L | National Technical Manager (NTM) |
| **L2E** | — | National RCU Head |
| **L3** | ₹75.00L+ | CEO / Executive Director |

> Level L1 deviations apply to all L1 authorities unless specifically stated. Level L2 deviations apply to all L2 authorities unless stated.

---

## TABLE 17 — Caution & Restricted Profiles (Sections 10–11)

### Caution Profiles (L1A deviation approval required)

| Profile |
|---|
| Media (editorial connected) · Bar owners · Actors/musicians (no stable income) · Pawn brokers & money lenders |
| STD/PCO operators · Lottery vendors · Freelance photographers |
| Civil/Labour/Interior/Painting contractors · Rubber tapping · Coconut climbers · Fishermen |
| Diamond workers · Builders · Building material suppliers |
| Police officers · Real estate agents/brokers · Stock/Commodities/MF brokers |

### Restricted Profiles (L2A deviation approval required)

| Profile |
|---|
| Daily wage earners · Collection/Recovery agency owners · Collection/Recovery agency employees |
| Politicians · Seasonal occupation workers · Need-based temporary employment |
| Legal counsels (practicing advocates) |

### Negative Area Triggers (L1A escalation)

Per credit deviation matrix Row 22 — "Negative Area" approval at L1A.  
Technical policy: Property near religious/community dominant area → L2 technical deviation.

---

## TABLE 18 — BRE Section → Policy Cross-Reference Map

| BRE Section (bre.exs summary) | Policy Reference | Key Metric / Rule |
|---|---|---|
| DEMOGRAPHICS-OVERALL | Sections 6.1–6.5, 9 | Age, KYC, gender/co-app, residence |
| CREDIT BUREAU-OVERALL | Section 6.7, 13 (rows 24–26) | Score ≥600; DPD/overdue |
| BANKING-OVERALL | Section 7.4, 8.1 | Statement coverage; bounces; ABC ≥2×EMI; ABB ≥0.5×EMI |
| BUSINESS AND REFERENCES | Sections 7.5, 9 | Income docs; BKYC; loan purpose |
| LOAN REQUIREMENT ASSESSMENT | Section 4.1/4.2, 5.1 | Product, amount, tenure, ROI, end-use |
| INCOME ASSESSMENT / FOIR | Sections 7.1, 7.2, 7.5 | FOIR ceiling; DIR 90%; industry margin factoring |
| PROPERTY / TECHNICAL | Tech Policy 4.1–4.4, Credit 7.3 | LTV; 2 valuations; age ≥30 yrs cert; disbursement stages |
| Pre-Sanction Deviations | Sections 12–13, Tech Policy 5 | Deviation capture on `deviations`; level L1/L2/L3 |

---

## TABLE 19 — Pre-Sanction Deviation Capture (bre.exs / udc.exs)

Deviations raised via the **Pre-Sanction Deviations** table (`deviations` association) with these core fields:

| Field | Type | Description |
|---|---|---|
| **type** | Options | “Deviation Type” — summary header bucket (e.g., DEMOGRAPHICS-OVERALL, BANKING-OVERALL, TECHNICAL APPRAISAL) |
| **reason** | Options | “Deviation Related to” — BRE/Action text from CAM summary (normalized match to first column) |
| **comments** | Text | “Deviation[Description]” — description of the deviation |
| **level** | Options | L1 – Branch/Sales Manager · L2 – Region/Credit Manager · L3 – Central/Credit Head |
| **review_status** | Options | “Deviation Status” — Pending · Approved · Denied |
| **reviewer_comments** | Text | “Comments” — supporting rationale (max 80 chars in CAM display) |

> Maker capture uses `type` to scope `reason` choices to the selected summary bucket, reducing the long global reason list.
> Each deviation is a separate `deviations` row. The BRE table auto-joins on `reason` to display deviation status alongside each BRE row.

---

## TABLE 20 — Fees, Charges & Insurance Quick Reference

| Item | Value |
|---|---|
| Processing / Admin / Operational fee | As per circulars (non-refundable) |
| Valuation & legal charges | At actuals or as notified |
| Swap PDC charges | ₹500 + GST |
| Cheque bounce charges | ₹500 + GST |
| Prepayment — HL floating (individual, non-business) | **NIL** (own source or any source) |
| Prepayment — LAP / business purpose / fixed rate | 5% if foreclosed < 12m · 3% if > 12m |
| Foreclosure / part payment cut-off | Before 25th of month; after 25th → next month |
| Credit life / property insurance | Recommended; RBI-compliant inclusion in LTV |
| Insurance premium deviation >4.5% | L1A |
| Insurance premium deviation <4.5% | L2A / L2B / L2C |

---

*Document generated: 2026-05-04 | Based on: Credit Policy dated 3rd Feb 2026 (mods: 06.11.2025) + Technical Policy Board-approved Aug 2024 + bre.exs + udc.exs*
