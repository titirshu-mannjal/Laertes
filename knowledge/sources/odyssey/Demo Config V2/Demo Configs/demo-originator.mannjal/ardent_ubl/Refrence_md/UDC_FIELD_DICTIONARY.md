# UDC Field Dictionary — Ardent UBL (STEP 1)

**Scope:** Field reconciliation only. No rules, formulas, or BRE output wiring.
**Sources searched:**
- `config/master_schema.json` (authoritative native catalogue)
- `Demo Configs/demo-originator.mannjal/ardent_ubl/UBL_udc.exs` (capture surface + Band D UDFs)
- Cross-checks: `bre.exs`, `fos.exs`, `events/deviations_handling_event.exs`, `events/sister_concern_handling_event.exs` (retained unused this pass — capture is form stubs)

**Workbook note:** `ACPL UBL BREs_3Tier_v2.xlsx` was **not found** under the workspace / Desktop / home. Any “Required Input / Validation” wording that depends only on that workbook is marked **VERIFY**.

**Stage convention used here (reconcile before wiring):**

| Label | Dash stage in `UBL_udc.exs` `stages` | Typical tasks |
|---|---|---|
| S1 | Application Creation (shell; no tasks) | — |
| S2 | Application Capture and KYC | create_application**, create_borrower_entities**, complete_kyc_kyb**, capture_business_info**, sister_concern_businfo** |
| S3 | Credit Assessment | bureau_pull**, banking_analysis**, financials_income**, verification_pd** |
| S4 | Eligibility and Recommendation | run_eligibility_bre, deviation_entry** |
| S5 | Sanction Decision | credit_review**, sanction_decision** |

Config uses **P2–P7** vocabulary comments and BRE **S2–S4** fail-message hints; these are not the same ID system. Stage labels below are the best evidence-backed mapping and remain **VERIFY** until you confirm.

**Money note:** Money cores store paise; `÷100 = ₹`.

**Constitution branches:** entity trees differ. Where a path exists only on one constitution, that is flagged.

---

## Field dictionary

| Field ID | Candidate path (mine) | CONFIRMED path / udfd label | Native / UDF / GAP | Type | Data-source | Stage | Owner | Notes |
|---|---|---|---|---|---|---|---|---|
| channel | `loan_requirement.udfd["Sourcing Channel*"]` | **`application.udfd["Sourcing Channel"]`** | UDF | options: DST / Retail(2-100L) / Kerela | MANUAL | S2 | Maker | Candidate path is **wrong**. Band D on `loan_requirement` does **not** define this. BRE still reads `loan_requirement.udfd["Sourcing Channel*"]` (**VERIFY** drift). Options spelling: `Kerela`. |
| amount | `loan_requirement.applied_loan_amount` (÷100=₹) | **`loan_requirement.applied_loan_amount`** | Native | Money | MANUAL | S2 | Maker | Confirmed. UDL label: Requested Loan Amount*. |
| tenure_months | `loan_requirement.tenure` ? | **`loan_requirement.applied_loan_tenure`** | Native | integer (months) | MANUAL | S2 | Maker | Candidate path is **wrong**. Schema has **no** `loan_requirement.tenure` / `tenure_type`. Those live on `sanction_details`. UDL: Tenure (months)* options 12/15/18/21/24/30/36. |
| end_use | `loan_requirement.udfd["End Use / Loan Purpose"]` ? | **`loan_requirement.end_use`** | Native | options (UDL subset: Working Capital, Machinery Purchase, Capex, Business Expansion, Inventory/Stock, Other Revenue Generation) | MANUAL | S2 | Maker | Candidate UDF is **wrong** — prefer native + UDL relabel. **VERIFY** PD duplicate UDF `loan_requirement.udfd["Loan End Use"]`. |
| programme | `loan_requirement.udfd["Assessment Program*"]` | **`loan_requirement.udfd["Assessment Program*"]`** | UDF | options: ITR / GTP / BKP / GRP-SEP / GST | MANUAL | S4 | Maker | Not on Loan Requirement intake Band D; edited on Eligibility Check Programs tab only. Related: `udfd["GTP Turnover Basis"]` (Banking credit / ITR). |
| constitution | `udfd["Constitution*"]` (which entity?) | **`application.udfd["Constitution"]`** | UDF | options: Proprietorship / Self Employed professional / Partnerships / Limited liability partnerships / One person companies / Private limited companies / Public limited companies | MANUAL | S2 | Maker | **Not** per-entity. Per-entity `Constitution*` removed. Drives entity routing. BRE still has retired `*_business_info` `Constitution*` fallback (**VERIFY**). Native `borrowers.business_info.constitution` exists in schema but is **not** the Ardent routing key. |
| pan | `<kyc entity>.pan` | **KYC row where `document_type == "PAN"` → `document_uid`** | Native | document_type options + Vault.Binary uid | AUTO-FETCH / CUSTOMER-DOC | S2 | Maker / System | No standalone `.pan` field. Paths: `sole_proprietorships.sole_proprietorship_kyc_info`; `partnership_firms.partnership_firm_kyc_info`; `companies.company_kyc_info`; also `borrowers.kyc_info` if used. |
| ovd | `<kyc entity>.ovd_*` | **KYC rows where `document_type` ∈ {Aadhar, Passport, Driving License, Voter ID} → `document_uid`** | Native | options + Vault.Binary | AUTO-FETCH / CUSTOMER-DOC | S2 | Maker / System | Schema spelling is **`Aadhar`** (not Aadhaar). Same constitution-branched KYC entities as PAN. |
| aadhaar_link | aadhaar-seeded/link status | **NOT FOUND** | GAP | propose boolean / options | AUTO-FETCH? | S2 | System? | Policy text exists (“PAN–Aadhaar linkage has NO deviation”) but **no native/UDF status field**. **VERIFY** whether Signzy/DigiLocker response can be persisted. |
| state | `sole_proprietorship_office_address.state` | **Constitution-branched office address `.state`** | Native | string | MANUAL | S2 | Maker | SP: `sole_proprietorships.sole_proprietorship_business_info.sole_proprietorship_office_address.state`. PF: `…partnership_firm_business_info_office_address.state`. Co: `…company_office_address.state`. Used for Kerala routing. |
| nic_code | `business_info.udfd["NIC / Industry Code"]` ? | **No NIC field. Closest: `*_business_info.udfd["Industry Classification"]`** | UDF (proxy) | options (646 CAM labels) | MANUAL | S2/S3 | Maker | Candidate label **not found**. Classification drives Dash-side margin map. Free-text near-matches: `Industry`, `Primary Area`. Native `nature_of_business` is not NIC. **VERIFY** whether Classification is acceptable NIC proxy. |
| negative_activity | `business_info.udfd["Negative-List Activity*"]` | **`*_business_info.udfd["Negative-List Activity*"]` AND `loan_requirement.udfd["Negative-List Activity*"]`** | UDF | options: None / Rubber (Kerala) / Edible Fish / Vegetables Trading / Flowers Trading / Paper Product / FMCG Trading / Garments (Tirupur) / Other Restricted | MANUAL | S2 | Maker | Dual home (intake + business_info). Prefer business_info for entity truth; loan_requirement also present for prescreen. |
| biz_ownership | business-premises ownership flag | **`*_business_info.office_type`** (UDL: Office Type = Rented / Owned / Leased) | Native | string (UDL options) | MANUAL / CUSTOMER-DOC | S2/S3 | Maker | Confirmed native home; UDL relabel. PD path relabels same core as Business Ownership Type with Own Shop / Rented Shop (**VERIFY** dual option sets). |
| res_ownership | residence ownership flag | **Preferred native (SP only): `sole_proprietorships.sole_proprietorship_family_info.accomodation_type`**; **current UDC PD capture: `loan_requirement.udfd["Residence Ownership Type"]`** | Native (SP) / UDF (current capture) | Native options: Rented / Leased / Owned / Shared Accomodation; UDF options: Own House / Rented House | MANUAL / CUSTOMER-DOC | S3 (PD) | Maker | Native residence ownership **does not exist** on partnership/company family trees. UDC PD stores UDF on loan_requirement for all constitutions. Prefer native+UDL for SP if editable; else keep UDF. **VERIFY**. |
| vintage_years | derived from business-registration date | **Primary capture: `*_business_info.years_in_business`** (UDL: Business Vintage (Years)*). Source dates: SP `date_of_incorporation`; also entity `registration_date` | Native | integer years; dates: date | MANUAL / CUSTOMER-DOC | S2 | Maker | Prefer native years field already captured. Derivation from registration date is possible but **not currently the stored BRE input**. SP-only: `date_of_incorporation`. |
| stability_years | derived from current-premises-since date | **Closest native: `*_verification_details.verified_vintage`** (UDL: Known Since/Verified Vintage). Residence near-match: SP `period_of_stay` (months) | Native | integer | MANUAL | S3 | Maker | No exact “current premises since” date field. **VERIFY** whether verified_vintage = stability years or PD “known since”. |
| cibil | `credit_info.credit_score` | **`*_credit_info.credit_score` where `credit_bureau` includes CIBIL** | Native | integer | AUTO-FETCH / MANUAL | S3 | Maker / System | Paths: SP `sole_proprietorship_credit_info`; PF `partnership_firm_credit_info`; Co `company_credit_info`. Consumer CIBIL primarily on SP/individual. |
| cmr | `credit_info.udfd["CMR Rank (1-10)"]` | **`*_credit_info.udfd["CMR Rank (1-10)"]`** | UDF | number (rank 1–10) | AUTO-FETCH / MANUAL | S3 | Maker / System | Confirmed UDF. Do **not** reuse `credit_score` for CMR rank. Commercial bureau option exists natively as `credit_bureau` value, but rank is UDF. |
| dpd_12m | `credit_info.max_dpd / dpd_*` | **No max_dpd. Near natives on existing loans: `dpd_over_30_in_12m` (+ SP also 60/90 in 12m). UDC gate UDFs are risk buckets, not raw DPD counts** | Native (tradeline) + UDF (buckets) | float (native); options High/Medium/Low/Very Low (UDF) | AUTO-FETCH / MANUAL | S3 | Maker / System | UDF labels: `No of times Overdue > 30 dpd < 90 dpd over last 12m[*]`, `No of times >0 DPD over last 6 months[*]`, write-off/>90 dpd. **VERIFY** which BRE needs (raw vs bucket). |
| enquiries_3m | `credit_info.enquiries_3m` | **`*_credit_info.number_of_enquiries`** (UDL: Number of Enquiries (3M)) | Native | integer | AUTO-FETCH / MANUAL | S3 | Maker / System | Candidate name wrong. Schema has **no period attribute**; UDL/BRE treat it as 3M. Master schema lists `number_of_enquiries` under borrowers credit_info; UDC UDL applies it on SP/PF/Co credit layouts — **VERIFY** platform field availability on PF/Co. |
| obligations | existing-EMI / live-liability collection | **`*_credit_info.*_existing_loans.monthly_obligations`** (+ `loan_status`, `outstanding_amount`, FOIR flags) **+ sister-concern FOIR-always** via `sole_proprietorship_business_info.udfd["sister_concerns"][].banking/itr` obligations | Native + UDF | Money/string (branch-dependent) | AUTO-FETCH / MANUAL | S3 | Maker / System | SP: `sole_proprietorship_existing_loans`; PF/Co analogous. FOIR flags: `obligated_for_foir` (SP) / `obligate_for_foir` (borrowers). Active sister concerns always add disclosed monthly obligations regardless of doc completeness. |
| sister_concern | elective additional business concern | **Band D** on `sole_proprietorship_business_info`: Declare / Name / ID (visible only on `sister_concern_businfo**`). **Form stubs:** Sister Concern Banking on `banking_analysis**`; Sister Concern ITR on `financials_income**`. Registry on `sole_proprietorship_business_info.udfd["sister_concerns"]`. Event file retained unused this pass. | UDF (Band D + stub-local Banking/ITR) | boolean + text + nested list | MANUAL / CUSTOMER-DOC | S2 entry; S3 form stubs; S4 BRE | Maker | Form-only capture this pass. Completeness-gated uplift; FOIR-always obligations. |
| bank_txns | `sole_proprietorship_bank_accounts.transactions` | **NOT FOUND line-item transactions. Use banking_analysis aggregates / breakdowns** | Native (aggregates) | integers / Money | CUSTOMER-DOC / SYSTEM | S3 | Maker / System | No `.transactions` collection. Use `*_banking_credit.business_credits` / `total_credits` and monthly breakdowns. Constitution-branched under `*_bank_accounts.*_banking_analysis`. |
| adjusted_abb | `...banking_analysis.average_bank_balance` | **`*_banking_analysis.average_bank_balance`** | Native | Money | SYSTEM / MANUAL | S3 | Maker / System | Confirmed ABB core. No field named `adjusted_abb`. Related UDFs: `ABB Multiplier`, `ABB * Multiplier (Amt)`. **VERIFY** whether “adjusted” is narrative-only or computed into ABB. |
| emi_bounces | `...banking_analysis.no_of_emi_bounces` | **`*_hygiene_check(s).no_of_emi_bounces` under banking_analysis** | Native | integer | SYSTEM / MANUAL | S3 | Maker / System | Naming varies: SP `sole_proprietorship_hygiene_check`; PF `partnership_firm_hygiene_checks`; Co `company_hygiene_check`. |
| banking_turnover | SYSTEM-computed from bank_txns | **No named field. Derived from banking credits (+ turnover UDF for churn)** | SYSTEM-computed (no storage key) | Money (derived) | SYSTEM | S3/S4 | System | Prefer compute from `business_credits` / net credits. Do not invent UDF unless persistence required. |
| private_funding | live private-funding account count (≤4) | **`*_banking_analysis.udfd["Live Private Funding Accounts (count)"]`** | UDF | number | MANUAL | S3 | Maker | Already exists on SP/PF/Co banking_analysis Band D. Not a GAP. |
| audited_turnover | audited-financials capture | **Composite: `*_itr_and_financials` where `finance_type == "Audited"` → P&L `total_revenue` / related turnover proxies** | Native | finance_type options + Money | CUSTOMER-DOC / MANUAL | S3 | Maker | Also checklist vocab “Audited Financials + UDIN (2y)” (FOS/document path — **VERIFY** UDC task absence). Business UDF `Assessed Annual Turnover` is a separate assessed figure. |
| gst_turnover | GSTR 12M | **Preferred UDC: `*_gst_analysis.udfd["GST Turnover 12M"]`. Native fallbacks: SP/PF `*.turnover`; Co `gross_sales`** | UDF (+ native fallback) | number / Money | AUTO-FETCH / MANUAL | S3 | Maker / System | Confirmed. Constitution-branched under `*_gst_returns.*_gst_analysis`. |
| gross_receipts | GRP-SEP receipts capture | **No dedicated “Gross Receipts” UDF. Closest: `*_other_income_and_expenses.average_gross_receipts_per_month` (native) + P&L `total_revenue` + `Cash Sales Validated`** | Native (proxy) | Money | CUSTOMER-DOC / MANUAL | S3 | Maker | Eligibility GRP currently uses latest FY total_revenue + Cash Sales Validated. **VERIFY** intended GRP-SEP capture surface. |
| pat_y1 / pat_y2 | financials PAT (2 yrs) | **`*_itr_and_financials[*].*_profit_and_loss_account.profit_after_tax` keyed by `financial_year`** | Native | Money | CUSTOMER-DOC / MANUAL | S3 | Maker | No y1/y2 fields. Take two FY rows. Judgement UDF also exists: `*_business_info.udfd["Positive PAT last 2 years"]`. |
| depreciation | financials line item | **Native preferred: `*_debits.depreciation_and_amortisation` / SP also `depreciation_and_amortization`. UDF `"Depreciation"` used on Co/PF debits Band D** | Native (+ UDF fill where needed) | Money / number | MANUAL | S3 | Maker | Prefer native. SP has both spellings. Co/PF UDL uses UDF Depreciation for CAM where needed. |
| interest | financials line item | **`*_debits.interest_expense`** | Native | Money | MANUAL | S3 | Maker | Confirmed on SP/PF/Co P&L debits. |
| amortisation | financials line item | **`*_debits.depreciation_and_amortisation`** (UDL often label Amortisation) | Native | Money | MANUAL | S3 | Maker | Combined D&A native field; not a separate amortisation-only core. |
| promoter_salary | DSCR add-back | **SP: `sole_proprietorship_debits.udfd["Salary to promoter"]`. PF/Co native: `director_remuneration` (UDL: Salary to promoter/partner/director)** | UDF (SP) / Native (PF/Co) | number / Money | MANUAL | S3 | Maker | Not a full GAP. Constitution-branch differs. |
| margin | NIC-code industry-margin lookup | **Lookup table in UDC: `eligibility_industry_margin_pct_by_label` keyed by `*_business_info.udfd["Industry Classification"]`; manual core: `udfd["Industry Margin %"]`** | SYSTEM lookup + UDF | map + number | SYSTEM / MANUAL | S3/S4 | System / Maker | CSV source `industry_margin_table.csv` not in repo (embedded in UDC). BRE currently reads only Industry Margin % (**VERIFY**). |
| margin_override | manual “actual” margin lever | **Closest existing: `*_business_info.udfd["Industry Margin %"]` + margin source Manual via `GTP Margin Source` / `GST Margin Source`** | UDF (existing proxy) | number + options Industry/Financial/Manual | MANUAL | S3/S4 | Maker | No separate `Margin Override` label. **VERIFY** if proxy is enough or a dedicated UDF is required. |
| cash_sale_bills | verified cash-sale bills | **Amount: `*_gst_analysis.udfd["Cash Sales Validated"]`. Doc checklist label (FOS/vocab): Cash-Sales Ledger/Bills (DST)** | UDF (amount) + document checklist (presence) | number; checklist boolean/doc | CUSTOMER-DOC / MANUAL | S3 | Maker | Amount UDF exists. Checklist may be FOS-only (**VERIFY** UDC exposure). |
| rent | rental income | **SP/PF: credits UDF `Rental Income`; Co native: `company_credits.other_operating_revenue_income` (UDL: Rental Income)** | UDF / Native | number / Money | MANUAL / CUSTOMER-DOC | S3 | Maker | Constitution-branch split. |
| rent_supported | rental support flag | **NOT FOUND** | GAP | propose boolean | MANUAL / CUSTOMER-DOC | S3 | Maker | Income document_type can be Rental Agreement / Receipts (evidence), but no boolean support flag. |
| dev_item | sanction_details.udfd["Deviation *"] | **`deviations.type`** (native) | Native | string | MANUAL | S4 | Maker | Candidate path wrong. Deviations are root `deviations` entity, not sanction_details UDFs. UDC free-text; BRE pre-sanction uses option UDF on same entity with scope. |
| dev_tier | sanction_details.udfd["Deviation *"] | **`deviations.level`** | Native | string / options L1–AGM / L2–Director / L3–MD | MANUAL | S4 | Maker | Confirmed. |
| dev_justification | sanction_details.udfd["Deviation *"] | **`deviations.comments`** | Native | textarea/string | MANUAL | S4 | Maker | UDL: Deviation[Description]. Event also has `reviewer_comments` (**VERIFY** which is justification). |
| dev_status | sanction_details.udfd["Deviation *"] | **`deviations.review_status`** | Native | string (Pending/Approved/Denied via event) | SYSTEM / MANUAL | S4/S5 | System / Checker | Not on deviation_entry form UI; handled by deviations event / approval workflow. |
| approved_by | `sanction_details.approved_by` | **`sanction_details.approved_by`** | Native | string | MANUAL | S5 | Maker / Checker | Confirmed. |
| approval_level | `sanction_details.approval_level` | **`sanction_details.approval_level`** | Native | string (UDL options: L1 (AGM) / L2 (Director ≤₹20L) / L3 (MD)) | MANUAL | S5 | Maker / Checker | Confirmed. |

---

## Constitution-branch path card

Use these exact trees when a field is entity-scoped:

### Sole proprietorship
- KYC: `sole_proprietorships.sole_proprietorship_kyc_info`
- Business: `sole_proprietorships.sole_proprietorship_business_info`
- Sister concern (v1): Band D election trio (Declare / Name / ID) on `sole_proprietorship_business_info` — UI only on `sister_concern_businfo**` (hidden on main Business Details). Form stubs: Sister Concern Banking / ITR. Registry: `…sole_proprietorship_business_info.udfd["sister_concerns"]`. Event handler retained unused this pass.
- Office state: `…sole_proprietorship_office_address.state`
- Credit: `sole_proprietorships.sole_proprietorship_credit_info`
- Loans: `…sole_proprietorship_existing_loans`
- Banking: `…sole_proprietorship_bank_accounts.sole_proprietorship_banking_analysis`
- EMI bounces: `…sole_proprietorship_hygiene_check.no_of_emi_bounces`
- GST: `…sole_proprietorship_gst.sole_proprietorship_gst_returns.sole_proprietorship_gst_analysis`
- P&L: `…sole_proprietorship_itr_and_financials.sole_proprietorship_profit_and_loss_account`
- Family/residence native: `sole_proprietorship_family_info.accomodation_type`, `period_of_stay`
- Gross receipts native: `sole_proprietorship_other_income_and_expenses.average_gross_receipts_per_month`

### Partnership firm
- Replace prefix with `partnership_firms.partnership_firm_*`
- Office address key: `partnership_firm_business_info_office_address`
- Hygiene key plural: `partnership_firm_hygiene_checks`
- No native family `accomodation_type`

### Company
- Replace prefix with `companies.company_*` (ownership_info is `companies.ownership_info`)
- GST analysis native turnover proxy: `gross_sales` (not `turnover`)
- Hygiene key: `company_hygiene_check`
- No native family `accomodation_type`
- Rental income native: `company_credits.other_operating_revenue_income`

---

## UDC GAPS — create before wiring

Only true gaps / proposed new UDFs. Existing fields that already cover the concept are **not** listed here.

| # | Proposed UDF label | Type | Entity / layout_key | Options / notes | Mandatory? | Why GAP |
|---|---|---|---|---|---|---|
| 1 | `PAN–Aadhaar Link Status` | options | `sole_proprietorship_kyc_info` (and any individual KYC entity used) | Linked / Not Linked / Not Checked | Yes (policy: no deviation) | No native/UDF status field today; only policy text. **VERIFY** if auto-fetch can populate. |
| 2 | `Rental Income Supported` | boolean | `sole_proprietorship_credits` / `partnership_firm_credits` / `company_credits` (or income_sources) | true/false | No unless rent counted | Income amount exists; support flag does not. |
| 3 | `Gross Receipts (GRP-SEP)` *(optional)* | number | `sole_proprietorship_other_income_and_expenses` (and PF if SEP path applies) | ₹ | Yes for GRP-SEP | Only if native `average_gross_receipts_per_month` + cash-sales combo is rejected as the GRP input. **VERIFY** before creating. |
| 4 | `Margin Override %` *(optional)* | number | `*_business_info` | 0–100 | No | Only if `Industry Margin %` + Manual margin-source is rejected as the override lever. **VERIFY** before creating. |
| 5 | `Current Premises Since` *(optional)* | date | `*_business_info` | date | No | Only if `verified_vintage` / `period_of_stay` are rejected as stability source. **VERIFY**. |

### Explicit non-gaps (do not recreate)

| Concept | Why not a GAP |
|---|---|
| channel | Exists as `application.udfd["Sourcing Channel"]` — fix BRE path, don’t recreate on loan_requirement |
| tenure_months | Native `applied_loan_tenure` |
| end_use | Native `loan_requirement.end_use` |
| private_funding | Existing UDF `Live Private Funding Accounts (count)` |
| cmr | Existing UDF `CMR Rank (1-10)` |
| cash_sale amount | Existing UDF `Cash Sales Validated` |
| promoter_salary | Existing SP UDF / PF-Co native director_remuneration |
| deviations | Native `deviations.*` — not sanction_details UDFs |
| margin lookup | Existing Classification + embedded map |
| sister concern | Band D election UDFs (visible only on `sister_concern_businfo**`) + Banking/ITR form stubs; registry on BI udfd; event create-task path unused this pass |

---

## High-priority VERIFY list (confirm before STEP 2)

1. Confirm stage map S1–S5 ↔ Dash stages above.
2. Channel storage: keep `application.udfd["Sourcing Channel"]` and repair BRE, or deliberately move to loan_requirement (candidate path)?
3. Accept `Industry Classification` as NIC proxy?
4. Accept `applied_loan_tenure` months-only (no Years unit)?
5. DPD input: raw tradeline floats vs credit_info risk-bucket UDFs?
6. Stability: `verified_vintage` vs new `Current Premises Since` date?
7. Residence ownership: native SP family field vs current PD UDF on loan_requirement?
8. GRP receipts: native gross-receipts + cash sales vs new Gross Receipts UDF?
9. Margin override: existing Industry Margin % + Manual source vs new Margin Override %?
10. Provide / attach `ACPL UBL BREs_3Tier_v2.xlsx` if workbook-specific Required Input names must override this dictionary.

---

**STOP.** Awaiting confirmation of every CONFIRMED path and every proposed UDF before any rule wiring.
