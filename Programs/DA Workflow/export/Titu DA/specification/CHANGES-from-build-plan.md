# Changes from DA-Build-Plan.md (decision 6 Oct 2026: originator validation is no longer required)

The plan files in `deal/specification/` and `pool_loan/specification/` are unedited copies of `plan/DA-Build-Plan.md`. Where they differ from this file, this file wins.

## Removed (originator validation)
| Plan item | Removed |
|---|---|
| Stage `Originator Review` | whole stage; Deal now has 8 stages |
| Tasks `originator_information**`, `originator_review**`, event task `rating_deviation_<id>` | removed |
| Forms `originator_company_encoded`, `deviation_raise_encoded`, deviation decision form | removed |
| `companies` UDF section and `companies` entity | removed; no attachments for KYC/financials/GST/MIS on the deal |
| Policy limits `lim_min_years_operation`, `lim_min_net_worth_cr`, `lim_min_crar_pct`, `lim_max_gnpa_pct`, `lim_max_par30_pct`, `lim_min_collection_eff_pct`, `lim_profitable_years` | removed from Deal `da_policy_limits` and from loan `da_system` |
| Action `Originator Limits` (O1-O8) | removed |
| Event E1 and spike/test P-07b | removed (no event files) |
| RBAC `COMPANIES_W`, `DEV_W` | removed; `da_originator` has no Deal Setup grants |
| MF1/MF2 refusal "`originator_review` task not checked" | removed |
| REQ-002, REQ-004, REQ-005 | out of scope; rows removed only from `program/*/specification/requirement_traceability_matrix.csv` (27 rows). `plan/DA-Traceability-Matrix.csv` keeps all 30. |

## Kept (loan-level screening is not originator validation)
R1-R6, I1-I7, D1; limits `lim_min_mob_months`, `lim_max_overdue_rs`, `lim_max_dpd_history`, `lim_max_bounces_12m`, `lim_min_bureau_score`, `lim_max_ltv_pct`.

## Plan conflicts resolved here (record in STATUS)
- `planned_transfer_date` input: plan s7.6 lists it in the "exact" input group but also says build it only if Q3 = yes. Q3 is unanswered, so MF3 has no such input and no R7.
- Plan source line ranges that were off by one against the captured files: Muthoot payment form starts at l.12902 (plan: 12903); corporate export AST is l.4029-4057 (plan: 4028); gold `maker_role.exs` application list items are l.22-242 (plan: "l.22-242" read as the list including its opener); B SBL export permission lookup is l.734-742.
- Final-approval candidates: plan lists Selected/Not selected decisions and also "refused: open query". MF3 Preview final proposes `Not selected` with an automatic reason for a Shortlisted loan that has an open query or no documents; Apply final refuses if a loan proposed as Selected has an open query or no documents at apply time. Confirm with the client.

## Unverified in this repository (each is a PROVE item in the plan)
- Shape of a CSV `row_entry` (MF1, MF3 exceptions). Read only through the `col` accessor.
- Dashboard `filters` / `filter_mappings` / query `variables` entry shapes: no captured example. DB1/DB2/DB4 are built **without filters**; plan filters (`deal_code`, `status`, `proposed_code`, `state`, `districts`, click-to-filter) are pending live `describe_dashboard_format`.
- Table cards use an empty `visualization_config` (P-08).
- RBAC Variant A entries (`"read"`, `["overview","write"]` form-write candidate): S0.
- No Elixir compiler was available; bracket balance only was checked.

## Review pass 2 (two independent read-only reviews of the Elixir files, then fixes)
Fixed: MF1 `Float.round` crash on an empty tape; MF1 archive-failure now fails the row; MF1/MF2/MF3 lock parse failure treated as stale; MF1 row accessor guards non-map rows; MF1 numeric tape values that do not parse are blanked (Data missing) and collection_mode / repayment_frequency are normalised and validated (I7); MF1 enforces "Screening and Shortlist accepts Data-missing corrections only"; MF1 `secured_bool` blank when unknown; R4/R6 "N/A" notes written to `fail_reasons`; MF1 `inspect_csv` wrapped in try/rescue with lock release; I2 higher-seq probe stops only at "not found" and is bounded; MF2 attachment-map guard, in-folder duplicate names skipped, empty/loose-only ZIP fails, one-folder-wrapper hint, lock release cannot mask the result; MF3 Assign refuses on loans without POS, zero loans, residual above 1 rupee, selected loans differing from Apply final totals, and failed status writes; MF3 exceptions CSV validated (decision, unknown loan, duplicate, empty reason); MF3 approval-task creation verified by reading it back; MF3 export keeps boolean `false`, handles Decimal, falls back to F3c udfd values; `retained_pct` computed without float drift; Agreement/Disbursal/LMS checks fail (not warn) on missing gate data and use strict number parsing.
Open, not changed (need a decision or runtime proof): `assignment_date` is recomputed on Re-export (persisting it needs a new Deal UDF not in plan s5.4); stale-lock report in the summary is not built; MF3 does not re-run MF1's previous-deal check; `check(..., failure_reason:, next_step:)`, `summary/4` title shape and `application_template: "{}"` for the exceptions CSV are unverified (S2/P-14/S3).
`reference/precedents/` holds unmodified copies of the two Odyssey MetaFlows used as bases, for diffing. MF1 keeps 108 of the CSV precedent's 372 lines (skeleton, render helpers, step layout); MF2 and MF3 have no single base file.

## Sample pack alignment (DA_Demo_Sample_Cases_20.zip, from /home/mannjal/Downloads)
Read: `00_README.pdf`, `00_POOL_FILES/pool_tape_20.csv` (20 rows, 41 columns), `expected_screening_results.csv`, `Case_Index.xlsx` (tabs Pool tape, Expected results, Rule set, Repayments, Document checklist) and the folder tree of the 20 cases.
- **Rule set replaced.** The pack's rules L1, L2, L3, L3A, L4, L6, L7, L8, L9, L11, L13, S1, S2, BN (each HARD or SOFT) replace plan R1-R6. MF1 stores `screening_result` = ELIGIBLE / REJECTED_SOFT / REJECTED_HARD / DATA_MISSING and the loan status (`Eligible`, `Not eligible`, `Data missing`). MF3 refuses to include a REJECTED_HARD loan; SOFT and DATA_MISSING loans can be included with a reason. Replay of the 20-row tape in Python: 0 mismatches against `expected_screening_results.csv`.
- **Bureau rule dropped.** The pack's rule set has no bureau-score rule; plan R5 and `lim_min_bureau_score` are removed. `bureau_score` is still loaded as data. Tell the client if a bureau limit is wanted back.
- **Limits** (Deal `da_policy_limits`; values the pack assumes): `lim_max_overdue_rs` 0, `lim_max_dpd_history` 15, `lim_min_mob_months` 6, `lim_max_bounces_12m` 2, `lim_min_mhp_months` 6 (new; applies when tenure > 24 months), `lim_max_tenure_months` 84 (new), `lim_max_ltv_pct` 65 (now LTV at sanction, from the tape column). The README says the MHP reading and the 84-month tenure are to be confirmed.
- **Tape.** Required columns are the plan's 24 plus `cutoff_date`, `current_dpd`, `restructured`, `asset_classification`, `kyc_status`, `fully_disbursed`, `ltv_at_sanction_pct`, `case_folder`. Loan UDFs added to match. Not loaded (not needed, and names are personal data): `co_borrower_name`, `current_emi`, `balance_tenure_months`, `emis_paid`, `months_on_book`, `mhp_months_from_cersai`, `psl_eligible`, `nature_of_business`, `end_use`. MOB and MHP months are recomputed from dates. New integrity check I8: tape `cutoff_date` must equal the deal cut-off date. I3 no longer requires POS > 0 (that is hard rule L13). `CRIF High Mark` maps to `CRIF`.
- **Documents ZIP (MF2).** Layout is `<wrapper>/CASE_nn_LNxxxxx_<tag>/<CATEGORY>/<file>` plus `00_POOL_FILES/` and `00_README.pdf`. MF2 now detects the wrapper, ignores `00_*`, matches a loan folder by the tape's `case_folder` (else by loan id), and names each attachment `<CATEGORY>__<file>` (APPLICATION, BORROWER_KYC, BUSINESS_KYC, CREDIT, DISBURSAL, FINANCIALS, PROPERTY, REPAYMENT, CASE for files at the loan-folder root). This replaces the plan's CAM/AGREEMENT/PROPERTY/LOS/DOC name typing. Replay on the real ZIP: 20 of 20 loan folders matched, 26 files each, no duplicate attachment names. The 4 rejected loans' folders will be listed as unmatched (status not Shortlisted) and the run will show failed; that is the plan's intended refusal.
- Matrix: REQ-011 removed from `program/*/specification/`; REQ-007, 008, 009, 010, 012 reworded to L3A, L1, L2, BN, S2; REQ-031 added for the other rules.
- Not used from the pack: the repayment CSVs, the Eligibility_Sheet workbooks and the PDFs' contents (no MetaFlow reads them).

## DA Program Map alignment (Downloads/DA Program Map.html; decision: structure and roles)
- **Roles cut from 20 files to 8.** Variant B and the auditor role are gone. DA Deal: `da_buyer_ops` (BO), `da_credit_analyst` (CA), `da_credit_head` (CH). DA Pool Loan: `da_buyer_ops`, `da_credit_analyst`, `da_credit_head`, `da_dd_reviewer` (DDR), `da_originator` (OU). Roles `da_buyer_maker`, `da_buyer_checker`, `da_auditor` no longer exist. The Originator Data Maker role needs a DA Originator product, which is not built (see below).
- **DA Deal stages (5):** Originator Evaluation, Pool Intake, Pool Review, Final Cut, Executed. Tasks: D-T3 `originator_evaluation**` (CA maker, CH checker; forms: originator link with the OA1 label recorded by hand, and the deal terms and limits), D-T4 `pool_tape_upload` (BO), D-T5 `pool_exceptions` (CA), D-T6 `final_pool_approval**` (CA, CH), D-T7 `freeze_pool**` (BO), D-T8 `da_agreement_executed**` (BO, no checker), D-T9 `consideration_payment` (BO, CH; optional). Approval tasks created by MF3 are now CA maker, CH checker.
- **DA Pool Loan stages (3):** Screening, Due Diligence (task L-T1 `dd_checklist`, DDR, form with outcome Pass/Fail and remarks), Approved for Purchase.
- **Moved to `reference/not_in_program_map/`:** the LMS Handoff Check and the Pool Loan export action (the map has no LMS Handoff stage and no auditor to hold the export grant). Removed: Deal Setup, Agreement, Disbursal, LMS Handoff, Document Collection stages; `deal_pack_export`; the LMS handoff form. REQ-025 (audit pack) is not covered by the map.
- **Map items kept in the old shape, to be reworked if you choose "everything in the map":** loan statuses (map: Selected, Rejected, Review, DD failed, Approved, Not selected); MF decision modes (map MF2: waive, to_dd, finalise; here: preview/apply shortlist and final, assign, re-export) and the file names (map MF3 = documents; here `mf2_da_document_intake.exs`, and map MF2 = `mf3_da_pool_decision.exs`); the LMS export, which the map does not mention; the Pool Summary stands in for A2 (P1-P3 and the funnel are not defined).
- **Not built, not specified in the map:** DA Originator product (forms F1-F10, OA1 rules R01-R22, Halo), actions A2 (P1-P3), A5 (D1-D5), A3 rules F1-F4 (Agreement Check and Disbursal Reconciliation stand in), funnel.
- **Open points from the map:** (1) the map shows no place for the deal limits; they sit in D-T3 as a second form. (2) The role table gives OU "Tape upload" on the Deal, but D-T4 is BO's; MF1 is BO-only. (3) Who creates a Deal is not stated; `Create Application` is on `da_credit_analyst`. (4) Whether the Originator Data Maker is a buyer user or an originator user. (5) D-T3 reads OA1 from another application, which the map marks unproven; the label is recorded by hand.
