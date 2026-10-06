# DA on Dash: straight-through workflow specification (v6)

> **For building, use `DA-Build-Plan.md`.** It is the authoritative, step-by-step build plan, with exact names, evidence, proof spikes and fallbacks. This document is the design rationale and review history. Where they differ, the build plan wins. Its differences include: role keys prefixed `da_`; originator figures stored on the `companies` entity; no separate "Bank review" section (originators may read statuses and reasons; Q17); preview proposals stored on loan records, not in files; stage names without "&".

**Document type:** program design specification, first DA program on Dash.
**Deal stage:** pre-demo design.
**Release status:** DRAFT.

**Labels:**
- **PRECEDENT:** a production Dash configuration already uses the mechanism.
- **DOCUMENTED:** the Dash contract documents it; no configuration uses it yet.
- **PROVE:** assembled from documented parts; must pass on the target Dash (§9).
- **OUTSIDE DASH:** marks the program boundary.

**What "100% workable" means here:**
- Every step uses a Dash mechanism that is either used in production or documented.
- Each new combination of mechanisms has a named test in §9.
- The design becomes executable when those tests pass on the target instance.
- This session had no Dash access, so none of the tests has run yet.

**Program boundary (decided 5 Oct 2026):** Dash has no LMS. Dash runs the deal from originator onboarding to payment of the consideration. It ends by producing an **LMS export**: a pool CSV that [Lender X] loads into its own LMS/CBS. Booking, accounting, collections, demand, payouts and GL/CBS posting all happen in the bank's systems after that handoff. Loan records, documents, queries and the audit trail stay in Dash for audit.

**Redaction note:** sensitive or personally identifiable information has been replaced with generic placeholders ([Lender X], [Originator Y], [Loan-00001]).

**Review history:** four adversarial rounds, all fixes applied:
- 19 findings on v1 (F1–F19);
- 20 on v2 (A1–A20);
- 15 on v3 (B1–B15);
- 13 on v4 (C1–C13).

v6 applies the scope decision above (D1–D8, Appendix A).

Appendix A lists all of them.

---

## 1. Design goals

1. **Match the demo document exactly.** Every body line and every comment C0–C8 is covered (§4).
2. **Straight-through by default.**
   - The system screens, proposes and reconciles.
   - People act only on exceptions and approvals.
   - Nobody builds a spreadsheet in the happy path.
3. **The bank decides; Mannjal configures.**
   - Every limit is set by the bank's maker and approved by its checker.
   - Every bulk change applies only a preview that the checker approved on its own task.
   - Mannjal holds no decision role (OSP position).
4. **Buildable on Dash as it is today.** No new platform features are assumed. Gaps are named, and so is the boundary with the LMS/CBS.

## 2. Competitor benchmark

Sources are public pages, read 5 Oct 2026; links are in §12. The Yubi Pools product page blocks automated fetching, so its claims are taken from search-engine extracts of that page and should be rechecked in a browser before external use.

| Capability | Yubi Pools (Yubi, formerly CredAvenue) | Knight Utopia Co-Lend (Knight FinTech) | Mannjal DA on Dash (this design) |
|---|---|---|---|
| DA support | Yes. "₹75,000 Cr+ of DA and PTC" discovered, executed and monitored | Yes. Models: CLM1, CLM2, DA, Pool, Securitisation | Yes, as a configured program: DA Deal + DA Pool Loan |
| Pool selection | Filter by attributes (age, CIBIL, state, location, employment) | — | Rules at intake + Pool Explorer filters (status, rule, state, score) |
| Data sanctity / asset quality | "Asset quality check and sanctity check of data" | — | Data-integrity checks at intake (I1–I6) plus R1–R6 |
| Loan-level KYC for DD | "KYC … verified with a single click" | — | Documents per loan via ZIP. Optional CKYC/PAN modules exist (Decentro, Digitap) but are not in the demo (P-17) |
| MRR / DD route | Product updated for the RBI rule: 10% MRR with one-third loan-level DD, none at 100% DD | — | `dd_route` + retention check before Final |
| Rules engine | — | BRE/CAM integration with pre-defined risk frameworks | Limits are bank-edited fields; the rule logic is fixed configuration |
| Queries / collaboration | Deal tracking on one page | — | Native Dash queries per loan, with a lifetime register |
| Servicing, DPD/NPA | "Daily NPA reporting" | DPD tracking, NPA monitoring, SOA | **Outside Dash**: after handoff, servicing runs in the bank's LMS, fed by the LMS export |
| Escrow, accounting, GL | — | Escrow/virtual accounts, accounting and reconciliation, integration with CBS/LMS | **OUTSIDE DASH**: the LMS/CBS keeps accounting and GL; Dash reconciles. The Allcloud ACE connector exists for later LMS push. |
| Decision boundary | Marketplace and arranger | Middleware between banks and NBFCs | Workflow layer in the bank's own instance; Mannjal has no decision role |

**What we take from them:**
- data sanctity checks at intake (Yubi);
- MRR/DD-route tracking (Yubi);
- daily DPD/NPA view (both);
- a clear accounting boundary with the LMS (Knight, which owns accounting, while we do not).

**Where we are stronger:**
- the bank's own instance, with native maker-checker on every step;
- a native query trail for each loan;
- the bank sets every limit on the record itself;
- the same platform runs the bank's co-lending and origination programs, so the DA setup is reused.

**Where we are weaker:**
- rule logic is configured by Mannjal on the bank's instruction; only the limits are bank-editable;
- no escrow or GL;
- no one-click bulk KYC in the demo.

Say so plainly if asked.

---

## 3. The straight-through journey: who does what

Happy path for one deal of 1,000 loans. Each step is one screen. "Move" means the maker presses Dash's stage-move control. There are 8 moves in all, one per stage boundary.

| # | Actor | What they do | What the system does for them |
|---|---|---|---|
| 1 | Bank maker | Creates the deal (copied from the last approved deal); checks the pre-filled limits; submits the limits task | Limits are pre-filled. Approvals, totals, agreement, payment and deviations are cleared (P-16). |
| 2 | Bank checker | Approves the limits | Limits are locked for this deal (writable only in Deal Setup) |
| 3 | Originator | Fills its form (the 8 figures) and attaches financials, KYC, GST and MIS | Shows which documents are missing |
| 4 | Bank maker | Moves the deal to Originator Review; reads O1–O8. If the originator is unrated, fills a short pre-filled deviation form. | Runs O1–O8 with reasons. A saved deviation creates the checker's approval task. |
| 5 | Bank checker | Approves the deviation (if any) and the originator review | — |
| 6 | Bank maker | Moves the deal to Pool Intake | — |
| 7 | Originator | Uploads the tape CSV in the published template, with row count and POS total | Checks totals and data integrity (I1–I6), screens every loan (R1–R6), and sets each loan to Eligible, Not eligible or Data missing |
| 8 | Bank maker | Moves the deal to Screening and Shortlist; runs **Preview shortlist** | Proposes all Eligible loans. Attaches the list, count and POS, and **creates the approval task for exactly that list** |
| 9 | Bank checker | Approves that task | — |
| 10 | Bank maker | Runs **Apply shortlist**; moves the deal to Document Collection | Rebuilds the list. Applies it only if it is the list the checker approved. Sets Shortlisted / Not selected. |
| 11 | Originator | Uploads ZIP(s), one folder per Loan ID | Files each document on its loan; lists anything unmatched |
| 12 | Bank maker | Moves the deal to Review and Final Approval; reviews loans; raises queries | Each loan shows its documents, screening result and queries together |
| 13 | Originator | Answers queries (and re-uploads a corrected row for a Data missing loan) | MF1 replaces only that loan and links the old and new records |
| 14 | Bank maker | Runs **Preview final** | Proposes Shortlisted loans with documents and no open query. Checks retention, computes the consideration, and creates the approval task. |
| 15 | Bank checker | Approves that task | — |
| 16 | Bank maker | Runs **Apply final**; moves the deal to Agreement | Sets Selected / Not selected; writes deal totals and `applied_final.csv` (the assignment schedule) |
| 17 | Bank ops → checker | Agreement form: amount, date, stamp reference and the originator's accounting basis (day count, appropriation order, charges split). Then the maker moves the deal to Disbursal. | Checks agreement amount = consideration |
| 18 | Bank ops → checker | Payment form with UTR | Checks paid = consideration = agreement amount |
| 19 | Bank maker | Runs **Assign**; moves the deal to LMS Handoff | Re-checks the payment and marks the loans Assigned. Writes the **LMS export CSV** onto the deal: one row per Selected loan, with each loan's share of the consideration. |
| 20 | Bank ops → checker | Downloads the export, loads it into the bank's LMS/CBS, then enters the LMS batch reference, rows loaded and POS loaded | Checks rows and POS loaded = export totals. The deal is complete. |

**Effort in the happy path:**

| Actor | Actions | What they type |
|---|---|---|
| Originator | 4 kinds of action | the 8 originator figures; otherwise only uploads and query answers |
| Bank maker | 8 stage moves, 5 MF3 runs, review and queries, limits | nothing in bulk |
| Bank ops | 3 forms + 1 LMS upload | about 15 fields (agreement, accounting basis, payment, LMS reference) |
| Bank checker | 7 approvals (8 with a deviation) | nothing |

**Spreadsheets.** None are built in the happy path. Two things are needed once, before the first deal:
- the originator maps its LOS export to Dash's published tape template;
- Mannjal sets the LMS export columns to the bank's LMS/CBS upload template (Q16).

After that, every file is a straight export.

**Exceptions.** An exceptions file is needed only to shortlist a Not eligible loan or to drop an Eligible one. It has three columns: Loan ID, decision, reason. It is attached to the Preview run. Dash stores it on the deal, and Apply reads it from there, so nothing is uploaded twice.

---

## 4. Demo-document coverage

| Demo item | Step | Mechanism | Label |
|---|---|---|---|
| Buyer's-side demo; the originator only uploads and answers queries | all | `originator_user` role | PRECEDENT |
| Originator information: 3-year financials, directors' KYC, GST, MIS | 3 | Deal `companies` entity, `ownership_info`, `company_kyc_info`, `company_gst`, attachments; MIS as attachment | PRECEDENT (schema) |
| C0: 8 limits, changeable by the bank | 1–2, 4 | `lim_*` Deal UDFs; maker → checker; writable only in Deal Setup; action with reasons | PRECEDENT (check); PROVE (P-07) |
| C0: unrated → deviation sign-off | 4–5 | Short pre-filled deviation form (new row only, status forced to Pending) → event → checker's approval task | PRECEDENT (Ardent event); PROVE (form lock, P-13) |
| Pool / ledger details (Excel) | 7 | MF1 DA Tape Intake. CSV is proven; Excel is claimed (P-15). | PRECEDENT (CSV) |
| Limited BREs: MHP, bounces, DPD, bureau, LTV (C2, C3) | 7 | Integrity checks I1–I6 + rules R1–R6, computed in Elixir in each MF1 row step from the Deal's approved limits; results printed by the template | PROVE (P-01) |
| "Dash / Halo?" | 7 | Dash computes the rules. Halo (AI assistant) can refresh checks and read summaries but never decides. | PRECEDENT |
| Shortlisted / prima-facie cases | 8–10 | MF3 Preview creates an approval task for that exact list → checker approves → MF3 Apply | PROVE (P-03) |
| Document dump. C1: shortlisted loans only, folder per Loan ID, others by hand | 11 | MF2 DA Document Intake | PROVE (P-04) |
| Review/audit with queries resolved by the originator (Dash query flow) | 12–13 | Native queries per loan | PRECEDENT; UI test (P-12) |
| Loans selected approved | 14–16 | MF3 Final, same pattern | PROVE (P-03) |
| Not selected "purged" (C4: keep) | 10, 16 | Status Not selected; never deleted | PRECEDENT |
| DA agreement signed/executed | 17 | Agreement task, maker → checker | PRECEDENT |
| Loan booking (LMS): accounting basis (Act/Act, PIC, charges split); C5 old screens | 17, 19–20 | The basis is captured in the agreement form and written into the LMS export, so the LMS can replicate it. Booking runs in the bank's LMS. | DOCUMENTED (export); OUTSIDE DASH (booking) |
| One-time ledger upload of balances | 19–20 | **The LMS export is this file.** It holds one row per Selected loan with the cut-off POS and the bank's share. The LMS Handoff check confirms that rows and POS loaded match. | PROVE (P-10) |
| Disbursal amount reconciled (C6: 90% × POS at cut-off) | 18–19 | Reconciliation inside the payment task + MF3 Assign recompute | PRECEDENT (check) |
| UTR recorded | 18 | UTR in the payment task form, with a save-time validation | PRECEDENT; PROVE (P-13) |
| Daily collections / repayment reports | — | In the bank's LMS, after handoff | OUTSIDE DASH |
| Demand report by due date (as in co-lending) | — | In the bank's LMS, after handoff | OUTSIDE DASH |
| Loan update from collections | — | In the bank's LMS, after handoff | OUTSIDE DASH |
| GL/CBS posting, daily/weekly/monthly | — | Bank's LMS/CBS, fed by the LMS export | OUTSIDE DASH |
| Audit support: statutory, internal, RBI, SDG | any | Auditor role, audit-log download, ZIP pack task | PRECEDENT |
| Every loan query tracked over the life of the loan or pool | any | DB2 Query Register | DOCUMENTED; PROVE (P-08) |
| BI (Polaris): Maharashtra exposure by state and district, typed districts (C8) | any | DB4 DA Exposure | DOCUMENTED; PROVE (P-09) |

---

## 5. Program structure

Everything runs in [Lender X]'s Dash instance. Each originator's users work in the same instance with a restricted role, scoped to their branch (originator code).

| Product | One application per | Key |
|---|---|---|
| **DA Deal** | deal (one originator, one pool) | `branch_name` = originator code; `deal_code` (UDF) |
| **DA Pool Loan** | loan on the tape, per deal | `lender_unique_id` = `<orig code>-<deal no>-<Loan ID>`; udfd `orig_loan_id` = Loan ID; `branch_name` = originator code |

**Per-originator MetaFlows.** MetaFlows are environment-level and record no run user. MF1 and MF2 are therefore deployed once per originator:
- the originator code is hard-coded;
- the MetaFlow's run role is granted only to that originator's users, through `metaflow_user_roles(user_id, metaflow_role_id)` (DOCUMENTED; PROVE in P-11);
- every step refuses a Deal whose `branch_name` differs;
- run views show no borrower names.

The run-role binding is the only control that stops originator A starting B's flow. The branch check stops any cross-deal write even if that binding fails.

**Bank-only data is kept in a separate section.** Dash RBAC grants access by stage and section, and all of an entity's UDFs share one `udfd` map, so single fields cannot be hidden. Bank-only fields therefore go into the `udfd` of a child section that originator_user has no grant on, called "Bank review":
- on the Deal: `lim_*`, deal totals;
- on the loan: `failed_rules`, `fail_reasons`, `decision_*`.

originator_user is also denied `automated_checks` and `summary`. Proved in P-11.

### 5.1 DA Deal: stages and tasks (exact names)

Task row: `[order, stub, name, description, group, ["maker:role:<r>", "checker:role:<r>"], actions, dependencies, deadline]`.
- A stub ending `**` marks the task mandatory.
- Only the first two assignments are read.

| # | Stage | Task stub · name | Maker → checker | Task action (form/button) |
|---|---|---|---|---|
| 1 | Deal Setup | `policy_limits**` · Set policy limits | buyer_maker → buyer_checker | Form: `lim_*`, `cut_off_date`, `assigned_share_pct`, `dd_route` |
| | | `originator_information**` · Originator information | originator_user | Form: originator figures; attachments |
| 2 | Originator Review | `originator_review**` · Review originator | buyer_maker → buyer_checker | Short pre-filled form "Raise rating deviation": new rows only (`records: []`, no edit). A UDV forces `review_status` = Pending, `level` = L1, `reason` = "Unrated originator". |
| | | (event) `rating_deviation_<id>` · Approve rating deviation | buyer_checker | Form: `review_status` (Approved / Denied), comments |
| 3 | Pool Intake | `pool_tape_upload**` · Upload pool tape | originator_user | Link to that originator's MF1 |
| 4 | Screening and Shortlist | (created by MF3 Preview) `shortlist_approval_<code>` · Approve shortlist <count> loans, ₹<POS> | buyer_maker → buyer_checker | Shows the attached preview list; the checker approves or leaves it unchecked |
| 5 | Document Collection | `loan_documents_upload**` · Upload loan documents | originator_user | Link to MF2 |
| 6 | Review and Final Approval | (created by MF3 Preview) `final_approval_<code>` · Approve final pool <count> loans, ₹<POS> | buyer_maker → buyer_checker | Same |
| 7 | Agreement | `da_agreement_executed**` · DA agreement executed | buyer_ops → buyer_checker | Form: amount, date, stamp reference, executed copy; originator accounting basis (day count, appropriation order, charges split) |
| 8 | Disbursal | `consideration_payment**` · Pay consideration and record UTR | buyer_ops → buyer_checker | Form: `disbursal_amount`, `disbursal_date`, `UTR Number`, debit account. A UDV requires the UTR. |
| 9 | LMS Handoff | `lms_handoff**` · Load pool into LMS/CBS | buyer_ops → buyer_checker | Download link to the LMS export. Form: `lms_batch_reference`, `lms_rows_loaded`, `lms_pos_loaded`, `lms_load_date` |
| any | any | `deal_pack_export` · Export deal pack | auditor | ZIP export button |

The forms sit inside task actions, following the Muthoot pattern (`fn application, user`, table form with UDV). Application-field forms use `ProductApplicationLive.FormComponent`, as in gold_loans. This way each entry belongs to a task with a maker and a checker.

Write access works like this:
- **Preferred:** sections are read-only outside their task form.
- **Problem:** every precedent grants write on the section a task form saves to.
- **Fallback (P-13):** grant write on each section only in the stage that owns its task, and rely on the audit log. RBAC is keyed by stage, so this is possible.

MF3 tasks are created with `AssignmentManager.create_task_from_config` (Ardent precedent, used here from a MetaFlow: PROVE in P-03). Each Preview creates a fresh task, which gives the recovery path: if Apply refuses, the maker previews again and the checker approves the new task.

The UTR UDV uses `if Map.get(udfd, "UTR Number") in [nil, "", []], do: add_error(...)`. Muthoot's `Map.fetch` version lets a missing key pass, so it is not copied.

Stage movement: buyer_maker moves the Deal (stage names in the RBAC `actions` list); 8 moves per deal. The Deal actions run on stage entry and are refreshed after edits. Automatic moves are a later improvement (`move_application_to_stage` once a stage's tasks are checked) and are not relied on.

### 5.2 DA Pool Loan: one stage, status as the bucket

The loan has one stage, **Pool**. Status options are set in the `application` UDL (B SBL precedent, 18 statuses). They are mirrored in the `application_listing` UDL (DOCUMENTED).

| Status | Set by | Allowed from |
|---|---|---|
| Eligible / Not eligible / Data missing | MF1 | creation |
| Shortlisted / Not selected | MF3 Apply shortlist | Eligible, Not eligible, Data missing (an exception needs a reason) |
| Selected / Not selected | MF3 Apply final | Shortlisted |
| Assigned | MF3 Assign | Selected |

- Assigned is the last status in Dash. Later loan events (closure, repurchase, NPA) are tracked in the bank's LMS.
- Loan data is never edited by hand. Buyer_maker has write access only to the loan documents section, for manual mapping.
- `branch_name`, `status` and `priority` are list-filterable.
- A loan shows "under review" when it has any query whose status is not Closed.

### 5.3 Fields

UDF types are:
- `number`, `textarea`, `boolean`, `text`, `date`, `time`, `datetime`;
- `options` (single, or multi-select with `"many" => true`).

There is no toggle type: a yes/no field is `boolean`. There is no file UDF: files attach through the UDL `files` type.

Core money fields are Money values in paise. Writes from the template use rupee strings, which is proven in P-01. Reads use ÷ 100 with Muthoot's integer and float branches.

**DA Deal UDFs**

| Section | Field | Type | Unit / default / options |
|---|---|---|---|
| Deal | `deal_code` | text | DA-[Orig Y]-2026-01 |
| | `cut_off_date` | date | |
| | `assigned_share_pct` | number | % (90) |
| | `dd_route` | options | Loan-level all loans; Loan-level ≥ one-third + portfolio |
| Originator limits | `lim_min_years_operation` | number | 3 years |
| | `lim_min_net_worth_cr` | number | ₹10 Cr |
| | `lim_min_crar_pct` | number | 15% |
| | `lim_max_gnpa_pct` | number | 5% |
| | `lim_max_par30_pct` | number | 8% |
| | `lim_min_collection_eff_pct` | number | 95% |
| | `lim_profitable_years` | number | 2 |
| Loan limits | `lim_min_mob_months` | number | 6 |
| | `lim_max_overdue_rs` | number | 0 |
| | `lim_max_dpd_history` | number | 15 days (Q2) |
| | `lim_max_bounces_12m` | number | 2 |
| | `lim_min_bureau_score` | number | 650 (sample, Q9) |
| | `lim_max_ltv_pct` | number | 75 (sample, Q9) |
| Originator figures | `originator_years_of_operation` | number | years |
| | `net_worth_cr` | number | ₹ Cr |
| | `crar_pct`, `gnpa_pct`, `par30_pct`, `collection_efficiency_pct` | number | % |
| | `pat_fy_minus_1_cr`, `pat_fy_minus_2_cr` | number | ₹ Cr |
| | `credit_rating_status` | options | Rated, Unrated |
| | `credit_rating`, `rating_agency` | text | |
| Pool | `pool_rows_declared` | number | count |
| | `pool_pos_declared` | number | ₹ |
| | `preview_shortlist_code`, `preview_final_code` | text | 6 characters, written by MF3 Preview; also in the approval task stub |
| | `selected_count`, `selected_pos_at_cutoff`, `consideration_amount`, `retained_pct` | number | MF3 |
| Agreement | `agreement_amount` | number | ₹ |
| | `agreement_execution_date` | date | |
| | `stamp_reference` | text | |
| Accounting basis (agreement form) | `day_count_basis` | options | Act/Act, Act/365, 30/360 |
| | `appropriation_order` | options | PIC, IPC, CIP |
| | `charges_split_note` | textarea | |
| LMS handoff | `lms_export_file` | attachment | written by MF3 Assign |
| | `lms_export_rows`, `lms_export_pos_rs`, `lms_export_sha256` | number, number, text | MF3 |
| | `lms_batch_reference` | text | entered by ops |
| | `lms_rows_loaded`, `lms_pos_loaded` | number | entered by ops |
| | `lms_load_date` | date | |
| Disbursal (`disbursal_details`) | core `disbursal_amount`, `disbursal_date` | Money, date | |
| | `UTR Number` | text | required by UDV |
| | `debit_account_ref` | text | masked |
| Bank review section (no originator grant) | `lim_*`, pool totals, preview codes | — | see §5 "Bank-only data" |

**DA Pool Loan** (MF1 template; `[0]` = first item of a has_many list)

| Tape column | Target | Label |
|---|---|---|
| Loan ID | `lender_unique_id` (prefixed) + udfd `orig_loan_id` | PRECEDENT |
| Borrower name (masked in the demo) | `primary_borrower`, `sole_proprietorships[0].name` | PRECEDENT |
| Sanctioned amount, ROI, tenure, EMI | `sanction_details.loan_amount / rate_of_interest / tenure / installment` | PRECEDENT |
| Secured (Y/N) | `sanction_details.secured` (boolean) | DOCUMENTED |
| Disbursal date, POS at cut-off | `disbursal_details[0].disbursal_date / principal_outstanding` | PROVE (P-01) |
| Collateral value | `property_info[0].final_collateral_value` | PROVE (P-01) |
| State, district, pincode | `sole_proprietorships[0].current_address` and `…sole_proprietorship_business_info[0].sole_proprietorship_office_address[0]` | PRECEDENT |
| Bureau score, bureau name | `sole_proprietorship_credit_info[0].credit_score / credit_bureau` | PRECEDENT |
| `overdue_at_cutoff_rs`, `max_dpd_since_inception`, `bounces_last_12m` | udfd number | |
| `collection_mode` | udfd options: NACH, Cheque, Cash | used because core `repayment_instrument` has no Cash value |
| `cersai_registration_date`, `first_repayment_date` | udfd date | for R7 |
| `deal_code`, `cut_off_date`, `assigned_share_pct`, `lim_*` applied | udfd | copied from the Deal by MF1 |
| `integrity_issues`, `failed_rules`, `fail_reasons` | udfd text/textarea | MF1 |
| `decision_batch`, `decision_reason`, `failed_rules`, `fail_reasons` | Bank review section udfd | MF1/MF3; originator has no grant |
| `replaces`, `superseded_by` | udfd text | links a recreated Data missing loan to its archived record |
| `next_due_date`, `repayment_frequency`, `residual_tenure_months` | udfd date / options (Monthly, Quarterly, Bullet) / number | from the tape, needed by the LMS |
| `bank_share_pos_rs`, `consideration_rs` | udfd number | written by MF3 Assign; per-loan share of the consideration |

PAN, Aadhaar, phone and email are never mapped from the tape.

---

## 6. Rules

### 6.1 Originator limits (C0). Deal action on entry into Originator Review.

`check(info, title, status, required: true, failure_reason:, next_step:)`. Limits come from the Deal's own approved `lim_*` fields.

| Code | Rule | Status |
|---|---|---|
| O1 | years of operation ≥ 3 | failed if lower |
| O2 | net worth ≥ ₹10 Cr | |
| O3 | CRAR ≥ 15% (RBI minimum) | |
| O4 | GNPA ≤ 5% | |
| O5 | PAR30 ≤ 8% | |
| O6 | collection efficiency ≥ 95% | |
| O7 | PAT > 0 in each of the last 2 FYs | |
| O8 | Rated, or Unrated with a deviation `review_status` = Approved | **failed** until approved; next step "Raise rating deviation" |
| — | any figure missing | warning "Data missing: <field>" |

The checker's approval of `originator_review**` is the gate. This is a human control, with the checks shown on the task.

### 6.2 Data integrity (Yubi-style sanity checks). MF1 at intake.

| Code | Check | Effect |
|---|---|---|
| I1 | Loan ID present; not repeated in the file | Row refused |
| I2 | Loan not Shortlisted, Selected or Assigned in another deal of this originator | Row refused ("Already in DA-…-01") |
| I3 | POS at cut-off > 0 and ≤ sanctioned amount | Data missing: "POS > sanctioned" |
| I4 | Disbursal date ≤ cut-off date | Data missing |
| I5 | Tenure > months on book | Data missing |
| I6 | State is a valid Indian state/UT name | Data missing |

### 6.3 Loan rules (C2, C3). MF1 at intake, using the Deal's approved loan limits.

| Code | Rule (demo value) | Reviewer reads |
|---|---|---|
| R1 | months on book ≥ 6 at cut-off | "4 months on book < 6" |
| R2 | overdue on cut-off date ≤ ₹0 | "₹3,450 overdue at cut-off" |
| R3 | max DPD since inception ≤ 15 (CAM says 6; Q2) | "Max DPD 22 > 15" |
| R4 | bounces in last 12 m ≤ 2, NACH/Cheque only | Cash: "Not applicable: R2/R3 cover it" |
| R5 | bureau score ≥ 650 | "Score 642 < 650" |
| R6 | LTV ≤ 75%, secured only; LTV = POS at cut-off ÷ collateral value | "LTV 81% > 75%" |
| D1 | all inputs present | Data missing: "Bureau score missing". The bank maker raises the query. |

**Resulting status:**
- any R1–R6 failure → **Not eligible**;
- otherwise, any I3–I6 issue or missing input → **Data missing**;
- otherwise → **Eligible**.

**Re-run for the same deal:**
- Corrections for Data missing loans are accepted while the deal is in Pool Intake **or** Screening and Shortlist. They are refused once a shortlist has been applied.
- MF1 archives each Data missing loan and recreates it from the corrected row. It writes `superseded_by` on the old record and `replaces` on the new one, so queries raised on the old record stay linked. DB2 includes archived loans through `orig_loan_id`. The Ardent lookup ignores archived records. Covered by P-01.
- Every other existing key is refused.
- Limits changed later apply to the next tranche.

**R7 (optional; Q3).** MF3 Preview final checks the RBI minimum holding period on `planned_transfer_date`:
- tenor ≤ 24 months: 3 months;
- tenor > 24 months: 6 months;
- counted from CERSAI registration, or from first repayment where no security is registrable.

---

## 7. Consideration (C6): inputs, rule, calculation, output

| Item | Value (illustrative) |
|---|---|
| Input: Σ POS at cut-off, Selected loans (paise ÷ 100) | ₹11,00,00,000 |
| Input: `assigned_share_pct` | 90% |
| Rule | consideration = share × Σ POS at cut-off |
| **Output** | **₹9,90,00,000**, paid by [Lender X] with UTR |
| Retained by [Originator Y] | ₹1,10,00,000 (10%), `retained_pct` = 10 |
| Retention check (`dd_route`) | one-third route → retained ≥ 10% required. All-loans route → no minimum. Preview final refuses otherwise. |
| Per-loan split | `bank_share_pos_rs` = round(share × POS at cut-off, 2). Any rounding difference (paise) goes to the loan with the largest POS, so the per-loan figures add up to the paid consideration exactly. |
| Collections after cut-off (C6) | Not netted from the consideration. They are settled in the bank's first payout, which is handled in the LMS after handoff (Q10). |
| Checks (whole rupees, ± ₹1) | paid = consideration = agreement amount; Σ `consideration_rs` in the export = paid amount; LMS rows and POS loaded = export totals |

These are lender-level figures only; borrower terms do not change.

---

## 8. Dash building blocks

### 8.1 MetaFlows

Rules that apply to all three:
- Executor `Dash.Automation.Workflows.Executors.DAG`.
- Every step that must follow a *successful* step carries explicit eligibility. A failed step still satisfies `depends_on`.
- Run roles are set per MetaFlow.
- Run renders show the Loan ID and result, never the borrower name.

**MF1 DA Tape Intake** (one per originator)
- Run roles: that originator's users, and buyer_ops.
- Input: `deal_code`, declared rows, declared POS, CSV.
- Step 0 loads the Deal. It refuses unless all of these hold:
  - the Deal's branch = this originator;
  - the Deal is in Pool Intake (or Screening and Shortlist for Data missing corrections only);
  - `policy_limits**` is checked.

  It returns the Deal's limits, cut-off and share as its step result.
- Each row step computes I3–I6 and R1–R6 in Elixir: month counts, LTV division and numeric comparisons. It then calls `CSVExtractor.create_case(row_entry, Map.put(wi, "deal", deal_with_results), csv_config)`, and the template prints the results through `@input.(["deal", …])`. The precedent passes `wi` the same way; the merge is PROVE (P-01).
- Step 1 `inspect_csv`:
  - headers;
  - rows and Σ POS against the declared totals;
  - I1 in-file duplicates;
  - one listing of this originator's loans, building a map of `orig_loan_id` → status and deal for I2.
- Row steps (eligible only if step 1 passed): refuse I2; refuse an existing key (a lookup error also refuses); archive and recreate if Data missing; create with I3–I6 and R1–R6 results.
- Summary.

**MF2 DA Document Intake** (one per originator)
- Run roles: that originator's users.
- Input: `deal_code`, a ZIP of ≤ 200 MB. Re-runnable.
- Steps:
  1. `ZipPackage.inspect`.
  2. For each folder, find the loan by key and require status Shortlisted.
  3. For each file, type it by filename (CAM, AGREEMENT, PROPERTY, LOS, else "DA Loan Document").
  4. Skip a file if one with the same name and size is already on the loan.
  5. Upload through `MaterializedFileUploader` and attach through `FileUtils.make_attachments_map` and the attachment delta.
  6. Report matched, skipped, unmatched and errored files.

**MF3 DA Pool Decision**
- Run roles: buyer_maker, buyer_ops.
- Input: `deal_code`, mode (options: Preview shortlist, Apply shortlist, Preview final, Apply final, Assign, Re-export), optional exceptions CSV (Preview only), optional `planned_transfer_date`, optional borrower-master CSV (Assign, if the bank's LMS template needs identity fields; Q16).
- Every mode checks the Deal stage. Shortlist modes need Screening and Shortlist. Final modes need Review and Final Approval. Assign needs Disbursal. Re-export needs LMS Handoff.
- **Preview:**
  - Builds the proposal.
    - Shortlist: all Eligible, plus or minus exceptions.
    - Final: Shortlisted loans that have ≥ 1 document and no query whose status is not Closed, plus or minus exceptions. Then R7 if asked, and the retention check.
  - Re-checks I2 across deals.
  - Computes the preview code: the first 6 hex characters of a SHA-256 over the sorted lines `LoanID|decision|reason|pos_paise`.
  - Writes the count, Σ POS (and consideration for Final) and the code onto the Deal.
  - Stores the exceptions file on the Deal as `exceptions_<mode>_<code>.csv` and attaches `preview_<mode>_<code>.csv`.
  - Creates the approval task `<mode>_approval_<code>` (maker: buyer_maker; checker: buyer_checker) titled with the count and POS, using `AssignmentManager.create_task_from_config` (Ardent precedent; called from a MetaFlow, so PROVE).
- **Apply:**
  - Takes no file. It recomputes the list from current data and the stored `exceptions_<mode>_<code>.csv` of the latest preview.
  - Refuses unless the task with stub `<mode>_approval_<recomputed code>` exists, `checked = true` and `checker_id ≠ maker_id`. A change to loan data or to the exceptions changes the code, so no approved task matches.
  - Recovery: the maker previews again, which creates a new task, and the checker approves it.
  - Then sets status, batch and reason on each loan, writes the Deal totals, and attaches `applied_<mode>.csv`.
- **Assign:**
  - Refuses unless `consideration_payment**` is checked.
  - Recomputes paid = consideration = agreement amount (± ₹1) itself.
  - Re-checks I2.
  - Sets Selected → Assigned. Writes `bank_share_pos_rs` and `consideration_rs` per loan, using the rounding rule in §7.
  - Builds the **LMS export**:
    - one row per Assigned loan;
    - columns in the order of the bank's LMS/CBS template (§8.5);
    - written with `FileUtils.upload_content_attachment/3` (DOCUMENTED) and attached to the Deal through the attachment delta as `lms_export_<deal_code>_v1.csv`;
    - row count, POS total and SHA-256 recorded on the Deal.
- **Re-export:** rebuilds the same file from the same loans as `_v2`, `_v3` and so on, for example after the bank changes its template. It never changes loan data. The earlier versions stay attached.
- Reports applied, not found and refused.

Precedents used:

| Need | Precedent |
|---|---|
| CSV intake | `CSVExtractor.inspect_csv / create_case / summarize_cases` |
| Template inputs and logic | `@input`, `@column`, `<%= if %>` |
| Loan lookup | `Dash.Applications.list_applications` filter (Ardent l.1515–1538) |
| UDF write | `Repo.update` of `udfd` (Sarvam l.7276) |
| Task read | `Repo.get_by(Task, …)` (Ardent event) |
| File helpers | `ZipPackage.inspect`, `MaterializedFileUploader.upload`, `FileUtils.make_attachments_map`, `download_s3_file`, `upload_content_attachment/3` (export) |

Setting core `status` from a MetaFlow and the code-in-note binding are part of P-03.

### 8.2 Deal actions (run on stage entry; refreshed after edits)

| Action | Stage | Output |
|---|---|---|
| Originator Limits | Originator Review | O1–O8 and a summary |
| Pool Summary | Screening and Shortlist, Review and Final Approval | Counts by status and failed rule; latest preview figures, code and approval status; retention |
| Agreement Check | Agreement | agreement amount = consideration |
| Disbursal Reconciliation | Disbursal | paid = consideration = agreement; UTR present |
| LMS Handoff Check | LMS Handoff | export present; Σ per-loan consideration = paid; LMS rows and POS loaded = export totals ± ₹1 |

### 8.3 Event E1 (PRECEDENT: Ardent)

- Triggers: `DEVIATIONS_CREATED` and `DEVIATIONS_UPDATED` on the Deal.
- When `level` is set and `review_status` is not final, it creates `rating_deviation_<deviation id>` in stage **Originator Review** for `maker:role:buyer_checker`.
- Helpers: `AssignmentManager.create_task_from_config/4` with `force_task_origin: :events`; dedupe with `Repo.get_by(Task, application_id, stage_name, stub)`.
- Because the stub carries the deviation ID, a new deviation after a Denied one gets a fresh task.
- The maker raises the deviation through the pre-filled form in `originator_review**`. The form allows new rows only, and its UDV forces `review_status` = Pending, `level` = L1 and `reason` = "Unrated originator". The maker cannot save it as Approved, so the event's `already_resolved` skip (Ardent l.56–57) can't be used to bypass the checker.
- The checker decides in the task form. Access to the `deviations` section otherwise follows §5.1 (P-13).
- O8 passes only for a deviation with `reason` = "Unrated originator" **and** `review_status` = Approved.

### 8.4 Dashboards (read-only; base tables; `data_source: "dash"`; `archived = false`; paise ÷ 100)

| ID | Name | Shows | Who |
|---|---|---|---|
| DB1 | Pool Explorer | per deal: count and POS by status; failures by rule; loan table with drill-down; CSV | buyer roles, auditor |
| DB2 | Query Register | queries by deal and loan, status, age, owner | buyer roles, auditor |
| DB4 | DA Exposure | state select + typed district list; loans and POS at cut-off (bank share); POS by district (`click_to_filter`); table | buyer roles, auditor |

DB4 shows exposure as at the cut-off date. Live POS after handoff sits in the bank's LMS. Originators get no dashboards. They see their own loans in the native list, scoped by branch.

### 8.5 Exports

`deal_pack_export` and `loan_pack_export` are task actions returning `["download_link", [["zip","application.zip",[]]]]` (Muthoot `bre.exs:1716–1727`), assigned to the auditor. The assignment schedule (list of Selected loans) is `applied_final.csv` on the Deal, written by MF3 Apply final.

**LMS export** (the end product of the program). File: `lms_export_<deal_code>_v<n>.csv`, UTF-8, one header row, one row per Assigned loan.

Default columns, reordered and renamed to the bank's LMS/CBS upload template (Q16):

| Group | Columns |
|---|---|
| Deal | `deal_code`, `originator_code`, `cut_off_date`, `assignment_date`, `assigned_share_pct`, `utr`, `agreement_reference` |
| Loan | `orig_loan_id`, `borrower_name`, `loan_type`, `secured`, `sanctioned_amount`, `disbursal_date`, `rate_of_interest`, `tenure_months`, `residual_tenure_months`, `emi`, `repayment_frequency`, `next_due_date`, `collection_mode` |
| Balances | `pos_at_cutoff`, `bank_share_pos`, `originator_share_pos`, `consideration` |
| Accounting basis | `day_count_basis`, `appropriation_order`, `charges_split_note` |
| Location and risk | `state`, `district`, `pincode`, `bureau_score`, `collateral_value` |
| Identity (only if the bank's template requires it) | from the optional borrower-master CSV, merged for Assigned loans only |

Format rules:
- amounts in rupees with 2 decimals (paise ÷ 100);
- dates as YYYY-MM-DD unless the template says otherwise;
- no formulas or merged cells;
- `bank_share_pos` and `consideration` add up exactly to the Deal totals.

The file is downloaded from the Deal's documents by buyer_ops through a tokenized file link (`get_file_urls_with_file_name/2`, DOCUMENTED).

### 8.6 Roles

| Role | Can | Cannot |
|---|---|---|
| originator_user (per originator) | Originator form and attachments; run its own MF1/MF2; answer queries; see its branch's loans and statuses | See limits, failed rules or decision reasons; run MF3; close a query (P-12); open dashboards |
| buyer_maker | Propose limits; raise deviation; move stages; run MF3; raise/close queries; attach unmatched documents | Check own task; edit loan data |
| buyer_checker | Check every task; decide deviations | Run MF3; check a task they made |
| buyer_ops | Agreement, payment and LMS handoff forms; run MF3; download the LMS export | Check own task |
| auditor | Read all; `audit_logs_download`; ZIP export tasks; all dashboards | Change data |
| Mannjal admin | Configuration | Any decision role or credit limit |

**Copy Application for the next tranche.** These are cleared, and the Deal Setup check fails if `copied_from` is set and any of them is not reset (P-16):
- deal code, cut-off, preview codes and totals;
- agreement, accounting basis, disbursal and LMS handoff fields, and the LMS export;
- deviations;
- tasks.

Originator figures, limits and attachments are kept as the starting point and must be approved again.

---

## 9. Proof register (target Dash, 1,000-loan synthetic tape)

| ID | Claim | Test |
|---|---|---|
| P-01 | MF1 step 0 loads the Deal; row steps compute the rules in Elixir and pass the results through `Map.put(wi, "deal", …)`. Data missing corrections are accepted in Screening and Shortlist and keep the `replaces` / `superseded_by` links. Core lists `disbursal_details[0]` and `property_info[0]` are created. Money write: ₹1,00,000 reads back as 1,00,00,000 paise. I1–I6 and R1–R6 are correct. Data missing loans are archived and recreated. Lookup errors refuse the row. | Known-answer tape incl. duplicates and an I2 case |
| P-02 | A maker cannot check their own task | same-user attempt |
| P-03 | MF3 Preview creates its approval task from a MetaFlow. Apply refuses: no matching approved task, checker = maker, changed exceptions, changed loan POS, wrong stage. Apply sets core status, writes rupee totals and `applied_<mode>.csv`. Re-preview creates a fresh task. | one run per refusal + clean run |
| P-04 | MF2 attaches to existing Shortlisted loans; skips repeats; continues past bad files | match, unknown folder, bad file, re-run |
| P-05 | (removed in v6: no schedule load; servicing is in the LMS) | — |
| P-06 | (removed in v6: no collections intake; servicing is in the LMS) | — |
| P-07 | Deal actions run on stage entry and refresh after edits | move, edit, refresh |
| P-08 | Dashboard SQL reads `udfd`, `queries`, addresses; paise converted | `validate_dashboard` + `execute_dashboard_definition` |
| P-09 | Typed district list filters DB4 | fallback: click-to-filter |
| P-10 | MF3 Assign writes the LMS export: one row per Assigned loan, template column order, amounts in rupees, Σ consideration = paid amount exactly. The file downloads through the tokenized link and loads into the bank's LMS/CBS test environment without manual editing. Re-export makes `_v2` and leaves loans unchanged. | 209-loan pool; bank's LMS test upload |
| P-11 | `metaflow_user_roles` binds originator users to their own MF1/MF2. Originator A cannot see B's loans or runs, run B's flows, read the Bank review sections, checks or summaries, or open dashboards. | two originators |
| P-12 | Originator answers a query but cannot close it | UI test |
| P-13 | Task forms: the UTR UDV rejects missing and empty values; the deviation form allows new rows only with Pending status; sections are read-only outside their task, or (fallback) writable only in the owning stage | UI test |
| P-14 | MetaFlow writes appear in `application_audit_logs` / `audit_events` with the run user | after P-01 and P-03 |
| P-15 | Excel tape accepted | one XLSX; else CSV only |
| P-16 | Copy Application clearing check | copy an executed deal |
| P-17 | (optional) CKYC/PAN check on Shortlisted loans via the Decentro/Digitap module | 5 loans, sandbox credentials |

---

## 10. Open questions

| # | Question | From |
|---|---|---|
| Q1 | Client's own originator limits? | C0 |
| Q2 | Max days late: 15 (pool file) or 6 (CAM)? | C2 |
| Q3 | Add the RBI MHP check on the transfer date (R7)? | RBI rule |
| Q4 | Retention period for Not selected loans? | C4 |
| Q5 | Is the "old screen" a Mannjal screen or the bank's LMS; which is the system of record? | C5 |
| Q6 | Audit checklist; meaning of "SDG"? | C7 |
| Q7 | DD route: all loans, or ≥ one-third with ≥ 10% retention? | RBI rule |
| Q8 | Districts for the Maharashtra example? | C8 |
| Q9 | Bureau and LTV limits? | demo BRE line |
| Q10 | Confirm 90% × POS at cut-off, and that post-cut-off collections are settled in the first payout in the LMS | C6 |
| Q11 | Confirm bounces ≤ 2 in 12 months, NACH/cheque only | C3 |
| Q12 | Confirm "keep as Not selected" rather than "purge" | C4 |
| Q13 | BI: a Dash dashboard, or the Polaris layer (which lacks the DA fields)? | C8 |
| Q14 | For the demo: should the post-handoff part (collections, demand, GL) be shown on the bank's or the old LMS screens, or only described? | demo "Accounting/Reconciliation" |
| Q16 | Send the bank's LMS/CBS bulk-upload template: columns, order, date and amount formats, whether borrower identity fields are needed | LMS export |
| Q15 | On the one-third route, how should the bank's loan-level DD evidence be recorded (by which staff, and on which loans), so that coverage by value and count can be shown? | RBI rule |

---

## 11. Friction & Compliance Audit

| Area | Concern | Design answer |
|---|---|---|
| Decision boundary | Bulk changes or limits could look like Mannjal deciding | The bank's maker sets the limits and its checker approves them. Bulk changes apply only a system preview whose own approval task the checker approved. Mannjal holds no decision role. |
| Segregation | Several originators in one instance | Branch scoping; per-originator MetaFlows; decision reasons hidden from originators |
| Accounting / system of record | Dash has no LMS | Boundary is explicit: Dash ends at payment and the LMS export. The bank's LMS/CBS is the system of record from booking onwards. The accounting basis travels in the export. |
| Handoff integrity | The LMS could be loaded with a different pool than the one approved | The export is built only from Assigned loans; its SHA-256, rows and POS are recorded; the handoff check matches LMS rows and POS loaded to the export; maker-checker on the handoff task |
| PII | Tapes can carry identity data | Not mapped; identity comes only from shortlisted loans' documents; no borrower names in run views |
| Manual dependency | Unmatched documents | Listed by MF2; maker attaches |
| Audit evidence | Automated changes must be traceable | P-14 |
| Due diligence | Cannot be outsourced | Bank staff in the bank's instance |
| Regulation | 2021 TLE Directions consolidated into the 2025 entity-wise *Transfer and Distribution of Credit Risk* Directions | Cite by rule name; quote and map paragraphs for the bank (commercial bank Directions) and originator (NBFC Directions) before go-live |

**Out of Dash scope (bank LMS/CBS):** booking, interest and appropriation, collections, demand report, payouts, NPA tracking, GL/CBS posting.

**Deliberately out of the demo:**
- re-cut on a second tape;
- pool concentration limits;
- criteria versioning;
- cross-instance portal;
- SFTP/API intake;
- escrow;
- repurchase;
- one-third DD coverage gauge (Q15).
- **Gap to close before go-live:** the design checks retention but does not yet record loan-level DD evidence by value and count.

---

## 12. Evidence read

Paths are relative to `/home/mannjal/Mannjal-Knowledge/`, which was read-only and not modified. DC = `sources/odyssey/Demo Config V2/Demo Configs/demo-originator.mannjal`.

- **Capability original:** `sources/system-capabilities/…Key Capabilities_310826.docx` §2.1, §2.5–2.8a, §2.12, §2.13, §3.1, §3.3.
- **UDC:**
  - `sources/dash-mcp/spec-udc.json`: `udf_types`, `value_storage`, `task_config`, `task_action`, `mandatory_task`, `assignment_rules`, `application_listing_behavior`.
  - `DC/B SBL/udc.exs` l.16151–16159, 16235.
- **Role:**
  - `spec-role.json`: `syntax.permissions`.
  - `DC/gold_loans/rbac/maker_role.exs` l.14, 15, 241.
- **Schema:**
  - `sources/odyssey/master_schema.json`: `sanction_details`, `disbursal_details`, `property_info`, `repayment_info`, `queries.status`, `deviations`, `sole_proprietorship_office_address`.
  - `sources/dash-mcp/queryable-tables.json`: `tasks` (incl. `check_notes`, `checked_at`), `application_attachments` (`inserted_at`), `meta_flow_runs`, `users.dash_product_branches`, `application_audit_logs`, `audit_events`, `polaris_*`.
- **Action:**
  - `spec-action.json` (`check`, `movement`), `format-action.json` (`runtime`).
  - `application-testing.json` `instructions`, `entity_write.udv`.
  - `DC/Muthoot HF/bre1.exs:59`.
  - `DC/Muthoot HF/udc.exs` l.10036–10046, 12903–12927, 15576.
  - `DC/Muthoot HF/bre.exs` l.1716–1727.
- **Event:**
  - `spec-event.json` (`task_helper`).
  - `DC/ardent_ubl/events/deviations_handling_event.exs` l.1–12, 84, 106–112, 388–407.
- **MetaFlow:**
  - `spec-meta_flow.json`.
  - `DC/meta-flows/csv_application_creation/demo_v2_test_secured_bulk_application_creation.exs` l.1–125, 220–235, 287–358.
  - `DC/meta-flows/ardent_crm_import_workflow.updated.exs` l.13–17, 1515–1586, 1940–1965.
  - `DC/B SBL/Sarvam Workflow/cam_pdf_extraction_workflow.exs:7276`.
- **Workflow and files:** `workflow-dag.json`, `workflow-interactions.json`, `workflow-components.json`, `file-handling.json`.
- **Dashboard:**
  - `dashboard-format.json`.
  - `DC/Dashboards/Lender/01 Credit Risk and BRE Decision Cockpit.json`.
- **Integrations:** `INTEGRATIONS.md` (Allcloud ACE; Decentro CKYC; Digitap PAN/KYB; Signzy and Protean e-sign; Protean e-stamp).
- **Halo:** `DC/secured_product_investor_demo/docs/Muthoot_HF_Halo_Operating_Guidelines.md` l.3, 103–115.
- **Skill references:** `dash-capability-design-guide.md` §1–§9; `lessons-from-gold-loan.md`; `approved-patterns.md` (Numbers).
- **Regulation (web):**
  - [Vinod Kothari, TLE 2021](https://vinodkothari.com/2021/09/rbi-norms-on-transfer-of-loan-exposures/)
  - [SCC Online](https://www.scconline.com/blog/post/2021/09/28/rbi-issues-master-directions-rbi-transfer-of-loan-exposures-directions-2021/)
  - [RBI Commercial Banks TDCR Directions 2025](https://website.rbi.org.in/documents/d/rbi/commercial-banks-transfer-and-distribution-of-credit-risk)
  - [RBI NBFC TDCR Directions 2025](https://www.website.rbi.org.in/documents/d/rbi/non-banking-financial-companiestransfer-and-distribution-of-credit-risk)
- **Competitors (web, 5 Oct 2026):**
  - [Yubi Pools](https://www.go-yubi.com/yubipools/)
  - [Yubi Pools compliance update](https://www.go-yubi.com/blog/credpool-product-updates-compliance/)
  - [Yubi Securitisation](https://www.go-yubi.com/securitisation/)
  - [Knight Utopia Co-Lend](https://platform.softwareone.com/product/knight-utopia-co-lend/PCP-6208-8292)
  - [Knight FinTech, 3one4 Capital](https://www.3one4capital.com/blogs/knight-fintech-raises-23-6m-building-the-operating-layer-for-indias-collaborative-lending-ecosystem)
  - [Elets BFSI](https://bfsi.eletsonline.com/tackling-co-lending-head-on-night-fintechs-solution-for-a-dynamic-industry/)

---

## Appendix A: review findings and where they were fixed

**v1 → v2 (F1–F19).**
- Missing demo sections: originator onboarding, document dump, queries, booking, UTR, servicing, audit, BI.
- Wrong rules, labels and consideration.
- Non-buildable mechanisms:
  - dashboard buttons;
  - MetaFlow checker wait;
  - actions writing UDFs;
  - cross-application actions;
  - update modes;
  - XLSX/SFTP/API intake.
- Unverifiable test claims and unverified clause numbers.

**v2 → v3 (A1–A20).**
- Task files.
- Screening trigger, moved to intake.
- Read-only lock.
- Re-offer key.
- "Under review" status.
- Originator visibility.
- Bank-set limits.
- Polaris path.
- Paise.
- MF5 idempotency.
- MF2 precedent.
- UTR enforcement.
- Template entity lists.
- Loan share field.
- "Old screen".
- Missing questions.
- MHP wording.
- Excel.
- Audit trail.
- Contradictions.

**v3 → v4 (B1–B15).**

| # | Finding | v4 fix |
|---|---|---|
| B1 | Originator could type the limits | Limits now on the Deal, approved; MF1 step 0 loads them |
| B2 | MetaFlows not originator-scoped | Per-originator MF1/MF2/MF5; branch check; no names in renders |
| B3 | Sold-twice check couldn't match across deals | `orig_loan_id` map in the inspect step; in-file duplicates; repeated in MF3 |
| B4 | MF3 file timing unverifiable | Replaced by a system preview + code typed by the checker in `check_notes` |
| B5 | MF5 lost updates | One step per loan; totals in summary; run lock; registries on Deal/loan |
| B6 | Post-cut-off collections dropped | Accept all in-deal loans from cut-off; payout 1 computed at Assign |
| B7 | UTR UDV bypass | Forms inside task actions; sections read-only |
| B8 | E1 precedent and controls | Ardent helper; stage name; stub with deviation ID; checker form; read-only section |
| B9 | Copy Application carried approvals | Clearing list + check (P-16) |
| B10 | Booking basis | `lms_booking_basis` |
| B11 | MF4 mapping | `repayment_date`, `amount`, string `installment_no` |
| B12 | Loan export needs a task | Export tasks on Deal and loan |
| B13 | Money write unit | P-01 read-back |
| B14 | GL entries | Q14 |
| B15 | Smaller items | Limits lock; maker → checker wording; Repurchased removed; listing options DOCUMENTED; maker document write; manual queries; office address `[0]`; name+size skip; archive + create; originator cannot close queries; Assign recomputes; HTML labels |

**v4 → v5 (C1–C13).**

| # | Finding | v5 fix |
|---|---|---|
| C1 | Code typed into `check_notes` had no evidence; wrong schedule file | Each Preview creates its own approval task (`<mode>_approval_<code>`). Apply matches that task. Exceptions are stored on the Deal. The schedule is `applied_final.csv`. The hash includes POS. |
| C2 | Field-level hiding and read-only task forms do not fit section RBAC | A "Bank review" section with no originator grant; stage-scoped write as the fallback; P-11 and P-13 widened |
| C3 | Muthoot UTR UDV passes a missing key | `Map.get(...) in [nil, "", []]` |
| C4 | Maker could self-approve the deviation; "one click" overclaimed | New-row-only form; UDV forces Pending/L1/reason; O8 checks the reason; "short pre-filled form" |
| C5 | Data missing re-runs blocked; archive breaks the query trail | MF1 allowed in Screening and Shortlist for corrections; `replaces` / `superseded_by`; DB2 includes archived records |
| C6 | MF5 had no DPD/POS source | `dpd` and `pos_after` columns; mismatch flag; "schedule not loaded" |
| C7 | Single-month payout | Month rows in the Deal's `repayment_info` plus a `payout_<YYYY-MM>` task via MF3 Record payout |
| C8 | Effort counts wrong; stage moves and MF4 missing; hidden spreadsheet mapping | Journey corrected (22 steps, 9 moves, ops row); one-time template mapping stated |
| C9 | Template merge described wrongly; rule logic overclaimed | Elixir in the row step; `Map.put(wi, "deal", …)`; relabelled PROVE |
| C10 | MetaFlow user binding undocumented | `metaflow_user_roles` named; PROVE in P-11 |
| C11 | Competitor claims beyond the cited pages | Knight: pre-defined risk frameworks, reconciliation, middleware. Yubi: product updated for the MRR rule; Pools page extracts flagged for recheck |
| C12 | One-third DD evidence missing | Q15; listed as a gap |
| C13 | Minor items | Line count dropped; capability doc dated 31 Aug 2026; MF3 checks the Deal stage |

**v5 → v6 (D1–D8): program-boundary decision, Dash has no LMS**

| # | Change |
|---|---|
| D1 | Dash scope ends at payment of the consideration and the LMS export. The Servicing stage is removed. |
| D2 | MF4 (schedule load) and MF5 (collections) are removed, along with P-05 and P-06. MF3 Record payout is removed. |
| D3 | The Loan Booking stage is replaced by **LMS Handoff** (stage 9), with a maker-checker task and the LMS Handoff Check. |
| D4 | The accounting basis is captured in the agreement form and carried in the export. |
| D5 | MF3 Assign writes the LMS export (`upload_content_attachment/3`), with the per-loan consideration split and its rounding rule. Re-export versions the file. |
| D6 | DB3 is removed; DB4 shows exposure at cut-off. |
| D7 | Q16 added (bank LMS template); Q10 and Q14 revised. |
| D8 | Demo items for collections, demand, loan updates and GL are marked OUTSIDE DASH (bank LMS). The one-time ledger upload becomes the LMS export. |
