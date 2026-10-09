# Program handoff: DA demo on Dash

## Fix 2 — 9 Oct 2026 10:35 (forms still wiped records)
- The 09:50 fix did not hold: on DA-ORGY-012 the criteria save left the deal with 3 fields and the DD saves left LN00104
  and LN00121 with 4. Dash applies `udv` before casting the form fields, so a direct merge is overwritten.
- Fix: `merge_udv` now uses `Ecto.Changeset.prepare_changes` (merge inside the repo update). Server test with real saves on
  DA-ORGY-011-LN00121: plain cast kept 1 of 4 fields; new merge kept 4 of 4 in both orders. Both UDCs uploaded; 198 DA
  tasks refreshed. Still to prove: one save through the real UI (user test on DA-ORGY-013, step 1 and step 4).
- LN00121 "Added at refresh" was recorded by the refresh run (bd04fb15…); it left the change review because the DD save
  wiped its deal link. To be confirmed by rendering button 2 on DA-ORGY-013.
- New demo deal DA-ORGY-013 (5c6f7121-ea02-4157-8554-56683fcafcda), auto-moved to Pool Intake, in both dropdowns.
  DA-ORGY-011 and DA-ORGY-012 are damaged test data.

## Fix — 9 Oct 2026 09:50 (DD form wiped LN00121)
- DA-ORGY-011-LN00121 (Hitesh Patel): saving the DD form with override Include left only 4 fields (dd_outcome, dd_remarks,
  pool_override, pool_override_reason), so the loan dropped out of the deal and both proposal lists. The task had the merge
  code; the form's copy of udfd arrived empty. Same code kept LN00104 at 09:28.
- Fix: every `merge_udv` (3 deal forms, DD form) now reads the saved record from the database as the base. Both UDCs
  uploaded; 177 DA task actions refreshed; dry run on LN00104 with an empty form copy kept 68 of 68 fields.
- Proposal buttons 4 and 5 now warn when a loan's override changed after the last preview.
- Not restored: LN00121 in DA-ORGY-011 (no history in Dash; the original tape was replaced). Demo moves to DA-ORGY-012.

## Dash test session — 8 Oct 2026 (dash.mannjal.com, user-approved writes to DA products only)

Release status: **SYSTEM ACCEPTED** (Dash accepted every upload). Runtime business tests are **BLOCKED**: titirshu@mannjal.com has no DA role assigned, and Dash MCP has no tool to assign roles to users.

Uploaded and accepted:
- UDC: DA Deal (4 stages, 6 tasks, 48 fields), DA Pool Loan (1 stage, 1 task, 44 fields).
- Roles: Deal da_buyer_ops, da_credit_analyst, da_credit_head, **da_task_manager** (3a87e639-…); Loan da_buyer_ops, da_credit_analyst, da_credit_head, da_dd_reviewer, da_originator, **da_task_manager** (a5ee007a-…).
- At the user's request, every task maker and checker in both UDCs and in MF2's approval tasks is now `da_task_manager` (program/ and export/ copies). The old roles stay uploaded but are no longer referenced by any task.
- Actions (stored, compiled only at run time): Pool Review, Final Cut, Executed (Deal), Loan Review (Loan).
- MetaFlows (compiled on write): DA Tape and Documents Intake 79e08e87-…, DA Pool Decision da7b7b11-….

Results:
- Dashboards: all three FAILED `validate_dashboard` (`visualization_config.chart_type is unsupported` on table cards). Fixed by setting table cards to `visualization_config: null`; validation passes and all 13 queries execute (0 rows, no DA data).
- MF1 run with an unknown Deal ID: refused correctly and listed the open deals. PASS.
- MF2 Preview shortlist on old deal DA-ORGY-001: refused correctly (terms task not approved). PASS.
- `list_applications` filters on branch_name, lender_unique_id and status are valid; page_size 1000 is accepted.
- create_application on DA Deal: denied ("not authorized") for this user, with and without the da_task_manager role id.

Later the same session:
- The "Execution failed" runs seen in the UI were the two deliberate refusal tests above, not defects.
- The first create_application denial came from branch "ORGT" (the user is not in that branch), not from the role. Test Deal **DA-ORGY-002** (868a2eda-…, branch ORGY) created; a stray copy with no branch (cae5f9e2-…) still carries the ID DA-ORGT-001 and should be ignored.
- titirshu@mannjal.com now holds da_task_manager (user record updated 09:22).
- Terms on DA-ORGY-002 set from the sample pack: cut-off 2026-09-30, share 90, MOB 6, overdue 0, DPD 15, bounces 2, MHP 6, tenure 84, LTV 65.
- **TEST ONLY `allow_self_approval = true`** added (user decision) to MF1, MF2 and the three action scripts, and uploaded. Set it to false before any demo or client use.
- Dash MCP cannot complete or approve tasks, and cannot upload MetaFlow input files: the terms approval and the MF1 run are done in the UI. Upload files: `sample-data/mf1_upload/` (tape = the pack's 41-column CSV; docs = the original ZIP).

- **RBAC rewritten (user request, 8 Oct 2026)** in the B SBL structure, copied from odyssey-v2 `B SBL/rbac/admin_role.exs`: one named role map, `"summary" => ["read"]`, an `application` write list, `tasks` write groups, and a `permissions` map pointing every stage at the role. `da_task_manager` (both products) has full access plus `TASK_MANAGER`; the other 8 roles keep their earlier scope with no task assignment. All 10 uploaded at 10:44-10:45; `validate_rbac.py` PASS (Deal 4 roles, Loan 6).
- `update_application_task_assignments` still fails inside Dash ("nil given for :id"); assign the checker in the UI.

- **Empty first stage (user request):** both UDCs now start with `["Application Creation", []]` (B SBL pattern); all 10 roles list it. Deal: the user moves it to Pool Intake. Pool Loan: new action `actions/pool_loan/da_loan_auto_move.exs` on Application Creation calls `move_application_to_stage(info, "Loan Review")` (e904afd6-…); whether it fires for MetaFlow-created loans is proven only on the first MF1 run.
- **Use test Deal DA-ORGY-003** (1f607cc3-…, branch ORGY, status Active, terms set, now in Pool Intake). DA-ORGY-002 was moved in the UI and is now past Pool Review; do not use it.
- Dash findings: applications created through MCP get status nil, and stage moves are refused until status is Active. `update_application` without `udf_data` clears `udfd`; always send the terms with any update. `completed_stage` is the last completed stage, not the current one.

- **MF1 stall fixed (8 Oct, 11:23):** run daab0398 stopped after `inspect_csv`; its generated row steps were never scheduled. Every MetaFlow that completes on this instance (EPL bulk application, DemoV2 bulk creation, CRM imports; reference: odyssey-v2 `.agents/skills/dash-metaflow-authoring` and the EPL source) uses `Dash.Automation.Workflows.DAGExecutor`; MF1 and MF2 used `Executors.DAG`. Both switched and uploaded. Confirmed only by the next MF1 run.
- **MF1 first load:** a deal with no loans is a first load whatever its stage (DA-ORGY-003 was moved to Pool Review right after the terms approval, and every row would have been rejected as a correction). Pool Review is a correction run only when the deal already has loans; the ZIP is required on a first load.
- `update_application` `udf_data` **replaces** `udfd` (it does not merge); always send the full terms. Run daab0398 cancelled and its lock cleared; terms restored on DA-ORGY-003.

- **Executor theory disproved:** run 22cdea76 (11:41, DAGExecutor, first_load true, stage Pool Intake) stalled the same way after `inspect_csv`; no loans created, no logs. A temporary diagnostic MetaFlow (deleted afterwards) showed generated steps run on Dash with both plain and eligibility-function dependencies, so the step-generation design works. The row steps start but never finish.
- **MF1 row steps now report instead of stalling (11:52):** each row step is wrapped in try/rescue/catch, and `CSVExtractor.create_case` runs in a monitored process with a 2-minute limit. The next run shows the real cause per row. Runs 22cdea76 and daab0398 cancelled; lock cleared; terms restored on DA-ORGY-003.

- **Run 4c1f314c (11:59) stalled the same way:** the workflow record stopped updating the second `inspect_csv` finished; the new 2-minute create limit never fired, so the executor made no further pass. **DIAGNOSTIC log probes** (`:logger.warning("DA MF1 ...")`, read with `get_recent_logs` query "DA MF1") added to MF1 at each executor pass, row start, and before/after create_case (uploaded 12:07). Remove them once loans load.
- **Upload files checked** (`check_upload.py` in the session scratchpad): tape 20 rows, all 32 required columns present and filled, dates ISO, numbers numeric, no duplicate loan_id/case_folder, cut-off 2026-09-30 on every row, POS total 23,112,789; ZIP passes CRC, 20 case folders all matching the tape, 25 attachable files each, PROPERTY present for every secured loan. No issues.

- **Root cause found (12:10):** run 5094dd8e brought the Dash node down (502; the log buffer restarted with `dash` starting at 12:10:30, and the poller re-picked the pending run). The earlier "stalled" runs fit the same pattern. Most likely cause: MF1 bound 23 helper fns in the executor pass; each eval-created fn carries every earlier fn in its environment, and copying the 20 parallel row steps into processes duplicated that chain (no sharing across processes) until memory ran out. EPL (12 helpers) and the DemoV2 precedent (11) work. Run cancelled at once.
- **Fix (uploaded 12:14):** helpers moved to `mf1_helpers_ast` and spliced into each step body (EPL pattern `unquote(workbook_xml_helpers_ast)`); `deal_ok` inlined; the spawn_monitor guard removed (it copied the chain again); try/rescue and the DA MF1 log probes kept. Static check: no helper used outside a step body. MF2 has one step and ran fine, so it is unchanged. Test first with `sample-data/mf1_upload/pool_tape_3_test.csv` (LN00001 clean, LN00017 hard, LN00018 soft; 3 rows, POS 3,820,642).

- **Crash fix confirmed (run d6edea13, 12:17, 3-row tape):** all steps ran in about 2 s; the node stayed up; probes show load_deal → inspect (3 rows) → 3 parallel row steps → attach → summary. Each row failed in `create_case` with `primary_borrower_phone_number is required`. Fixed (12:20): the application template stores the placeholder `0000000000` (the DA tape carries no borrower contact data; the buyer does not need it). Replace it if the bank wants real numbers in a tape column.

- **Loans created (run d6edea13, retried 12:48, 3-row tape):** LN00001 Eligible/ELIGIBLE, LN00017 Not eligible/REJECTED_HARD, LN00018 Not eligible/REJECTED_SOFT, 25 documents each (75 attached). Matches the sample pack.
- **New loans stay in Application Creation:** `move_application_to_stage` in the Application Creation action has no effect (rerunning that stage's actions did not move LN00001), and `TaskWorkflow.check_stage_progression/1` rejects an application struct. The MCP `move_application_to_next_stage` works; the 3 test loans were moved with it, and entering Loan Review runs the Loan Review action (5 checks, 3 summary sections). Undocumented candidate not tried (the classifier blocked further probing): `Dash.Applications.TaskWorkflow.progress_to_next_stage/2`. Proven but raw alternative on this instance: the "stage movement EPL" MetaFlow writes `completed_stage`/`stages_meta` directly (does not run the stage action).
- **Payload `disbursal_details` is not imported** by the bulk import (sanction, property and borrower are). The Loan Review action now falls back to MF1's `mob_months` when no disbursal record exists (L3A showed "data missing" on LN00001 before; fixed 13:12; Insights and MF1 agree on all 3 loans).

- **Automatic move to Loan Review (user-approved, uploaded 13:20):** Application Creation is a system stage. MF1's summary step now moves every loan the run created into Loan Review after the documents are attached, using the update from the working "stage movement EPL" MetaFlow (`NetworkUtils.update_version` + `completed_stage`/`stages_meta`); on that MetaFlow's moves Dash created the next stage's check record within a second. A loan that does not reach Loan Review is named in `loans_not_moved` and fails the run. The no-op auto-move action was deleted (file in `program/reference/superseded/`). Unproven until the next run.

- **Full 20-loan intake PASSED (run e1c85936, 13:22-13:24):** 19 loans created plus 1 skipped, 425 documents, all 20 moved to Loan Review automatically, screening 20/20 equal to `expected_screening_results.csv`. The direct stage update does **not** run the Loan Review action, so the Insights were generated with MCP `rerun_application_checks_and_summaries` (20/20, 5 checks each). A MetaFlow-callable way to run stage actions is still missing; the classifier blocked further introspection.
- Re-running a tape replaces "Not eligible" loans even when the row is unchanged (LN00017/18 were re-created; the old copies archived). Should replace only when the row changed.
- **DD review task action (13:48, Pool Loan UDC):** Ardent-style read-only tables (Loan summary; Deal terms and limits with deal limit, loan value, ✓/✗/?, reason; Documents by category), then the editable outcome form. MF1 now stores summary fields (secured, tenure, POS, amounts, rate, EMI, type, state, district, bureau) and prefills `dd_outcome` from the screening (`dd_suggested` is kept for audit). MF2's final pool now also requires the `dd_checklist` task to be completed by the reviewer. Tasks keep the action they were created with, so only new loans show it. Rendering is not yet seen in the UI.
- **Mixed test pack:** `sample-data/mixed_pack/` (tape, ZIP, expected results; built by `build_mixed_pack.py` in the session scratchpad, whose rule replay matches the original pack 20/20). 10 eligible, 4 hard (L1, L7, L8, L9), 6 soft (L2, L3A, S2, BN, L4, L6); total POS 24,600,889. **Deal DA-ORGY-004** (f666eb34-…) created, terms set, in Pool Intake.

- **Mixed pack on DA-ORGY-004 (run 464a22c9, 13:54-13:57):** 20/20 created and moved, screening 20/20 equal to `expected_results_mixed_20.csv`, `dd_outcome` prefilled (Pass for eligible, Fail otherwise). The user still saw the loans in Application Creation: the direct stage update leaves no Loan Review check/summary records. A loan moved with the MCP tool has them, plus `application_status` in `stages_meta`. Loan Review Insights then generated for all 20 with the MCP tool.
- **Fix (user-approved, 14:14):** a read-only lookup found `Dash.Automation.Runner.run/2`. Tested once on LN00120: `run(application_id, "Loan Review")` returned `{:ok, :skipped}` and refreshed its Loan Review checks (14:08:12 → 14:13:22). MF1's `advance_loan` now calls it after the move and records `application_status` in `stages_meta`; a failure names the loan and fails the run. Temporary MetaFlows deleted.
- **DD review colours (14:10):** results use the Insights badge cells (`badge-success` ✓ met / present, `badge-error` ✗ blocking or missing document, `badge-warning` waivable or data missing, `badge-info` not applicable). A task keeps the action stored when it was created, so only loans created after 14:10 show the colours.
- **Next test:** Deal **DA-ORGY-005** (2a104aea-…) is in Pool Intake with terms set. Run the mixed pack on it to prove that loans open on Loan Review with coloured DD tables and no manual step.

- **DA-ORGY-005 run (4f1119f1, 14:18-14:20):** 20/20 created; the Loan Review checks ran (5 each, 14:20:31). But the loans sat in Application Creation for about 2 minutes, because the move and the checks ran only in the final summary step. The user requires loans to be born in Loan Review.
- **Fix (14:24):** the application template now sets `completed_stage: "Application Creation"` plus `stages_meta` at creation. Dash accepted this on a direct create (test loan `DA-TEST-STAGE-001`, created archived; it got the Loan Review task and a check record). Each row step runs `Runner.run(id, "Loan Review")` right after creation; the summary step still moves (safety net) and re-runs the checks after the documents. Unproven: whether `CSVExtractor.create_case` passes `completed_stage` through. Test Deal **DA-ORGY-006** in Pool Intake.

- **CONFIRMED (DA-ORGY-006, 14:27):** all 20 loans were born in Loan Review: `stages_meta["Application Creation"]` is written by the intake at the creation second, so `create_case` passes `completed_stage` through. Screening 20/20 equal to the expected results. The user confirmed in the UI: loans open on Loan Review, with the coloured DD review.

Still open after this session:
- Revert the TEST ONLY `allow_self_approval = true` (MF1, MF2, three actions) before any demo.
- Remove the `DA MF1` diagnostic log lines from MF1.
- Untested on Dash: MF2 (shortlist, final pool, assign, LMS export), the Deal-stage Insights (Pool Review, Final Cut, Executed), and the dashboards (validated only, not created).
- Re-running a tape re-creates unchanged "Not eligible" loans; the test loans and deals (DA-ORGY-002..006, DA-VOID-001/DA-ORGY-T, DA-TEST-STAGE-001 archived) remain on the instance.
- The phone placeholder `0000000000` needs the bank's confirmation.

- **Deal pool screening results (14:46):** new Deal Insights view: a summary (approved / soft / hard, counts and POS) plus one section each for Approved, Soft rejected and Hard rejected (loan, borrower, POS, coloured result badge, terms not met, reason from `fail_reasons`, DD outcome). It reads the deal's live loans. Pool Intake: `actions/deal/da_deal_pool_results.exs` (action fce2cb2f…). Pool Review: the same code folded into `da_deal_pool_review.exs` as `pool_screening_results`, because Dash chains a stage's scripts and joins their outputs (two scripts on one stage showed every section twice): **one script per stage**. MF1's summary step now runs `Runner.run(deal_id, current_stage)`, so the Deal shows the results when the run ends. Verified: DA-ORGY-006 (Pool Review) 10/6/4 and DA-ORGY-003 (Pool Intake) 16/1/3, totals equal to the tapes.

- **Pool screening preview on "Shortlist and final pool" (15:01):** new Deal task action `pool_preview_ast` (Deal UDC): summary plus Approved / Soft rejected / Hard rejected tables with coloured badges, the term missed, the reason and the DD outcome, read live from the deal's loans, then the next step. Only Deals created after 15:01 carry the button (DA-ORGY-007 ba0bff51-… does).
- **MF1 moves the Deal (user-approved, 15:02):** after a clean run (no failed rows, no document issues, every loan in Loan Review) on a Deal in Pool Intake, MF1 moves the Deal to Pool Review (same update as the loan move), then refreshes the Deal Insights; the run summary reports `deal_moved_to_pool_review`. Unproven until the DA-ORGY-007 run.

- **Executed stage removed (user request, 15:08):** DA Deal stages are now Application Creation, Pool Intake, Pool Review, Final Cut. Removed from the UDC, the 4 Deal roles and the traceability row; the Executed Insights action deleted on Dash; MF2 "Assign" and "Re-export" now run in Final Cut. Validators pass; Dash accepted the UDC, roles and MF2.

- **"Open loan" buttons in the pool screening preview (15:19):** each row of the Approved / Soft rejected / Hard rejected tables has a `button_link` cell to `/products/<pool product>/applications/<loan id>` (the cell type Ardent and MF1's run summary use). Opening in a new browser tab is not configurable in the documented cell. Test Deal **DA-ORGY-008** carries this version; DA-ORGY-007 has the earlier preview without links.

- **Shared skill updated (user request; committed 7c4f76f on main in /home/mannjal/Laertes):** new `references/lessons-from-da-program.md` (user-friendly standard, automation spine, Dash runtime facts 3.1-3.10, debugging habits; PROVISIONAL scope); `SKILL.md` "Default to the user-friendly standard" + routing; `known-failures.md` KF-025..KF-029; design guide §7 with 3 new patterns; `rbac-standard.md` B SBL layout default; `SOURCE-MAP.md` lesson row; `scripts/dash_mcp_call.py` (MCP client, token from env, live read-call OK). DA policy values were not promoted. Unrelated docx changes already in that repo were left untouched.

- **MF2 design proposal (9 Oct 2026):** `plan/MF2-refresh-and-selection-design.md`: refresh run at a new cut-off (update in place, movement labels, supplementary documents), saved shortlist criteria with caps and target size, auto-proposal with a reason per excluded loan, task preview with tabs, three override paths, DD coverage route (100% or one-third + 10% MRR), and §4A validation of the current flow (1,000-loan gaps: lock TTL, branch-listing cap, per-loan DD effort, MF2 untested). Awaiting the user's choice and the bank's answers (§5).

- **Standing user approval (9 Oct 2026):** the DA automation may use undocumented Dash internals where no documented API exists, on four conditions: found by a read-only lookup, tested once on a DA test record, wrapped in one helper with a fallback, and listed here for re-test after Dash upgrades. Internals in use: `CSVExtractor.create_case` with `completed_stage` (born-in-stage), the direct stage update (`NetworkUtils.update_version` + `update_application`), `Dash.Automation.Runner.run/2`.

- **Deal dropdown + automatic Deal start (9 Oct, tested):** MF1/MF2 "Deal" is an options field built from live active DA Deals (newest first) when the file is saved. New Deal action `actions/deal/da_deal_on_create.exs` on Deal "Application Creation" (proven: the first-stage action runs at creation) refreshes both dropdowns via `Dash.MetaFlows.update_meta_flow/2` and moves the Deal to Pool Intake (+ `Runner.run`). DA-ORGY-010 created via MCP: listed first in both dropdowns and in Pool Intake within 10 s. MF1 declared totals are optional now.
- **MF1 refresh in place (uploaded, not yet run):** an existing loan is updated (prev_* kept, `refresh_movement`: Still eligible / Newly rejected / Now eligible / Still rejected / Closed or prepaid; DD outcome refreshed only if the DD task is not done; Insights re-run); new loans are flagged `added_at_refresh`; loans missing from the refreshed tape are marked RT "Not in refreshed tape". ZIP required only on the first load; missing folders are a problem only for loans without documents. The replace/archive logic is removed. 1,000-ready: double-sale lists Deals only (status Active), run lock renewed every 25 rows, and the views read the deal's loans by `loan_keys` (lender_unique_id `in`, chunks of 200) with a "Since refresh" column. Refresh test pack: `sample-data/refresh_pack/` (cut-off 2026-10-31; expected 8 eligible / 7 hard / 6 soft; movements in `expected_results_refresh.csv`).
- **MF2 shortlist selection (tested on DA-ORGY-006):** Deal "Shortlist criteria" (`da_selection`: target Rs, state/district caps, min bureau, max LTV, order) as a second button on "Shortlist and final pool"; per-loan `pool_override` / `pool_override_reason` on the DD form; two-phase selection (eligibility with a reason, then rank and fill within caps; reviewer includes go first); proposal CSV attached to the Deal (re-uploadable as the exceptions file). Results: target Rs 1 crore + 40% state cap gave 7 loans / Rs 94,01,557, with every excluded loan carrying its reason (over target / waivable term / blocking term); an Include on soft-rejected LN00104 gave 8 loans / Rs 90,19,624; an Include on hard-rejected LN00102 was refused; the lock was released. The preview task shows the proposal (KPIs, consideration at the bank share, state mix vs cap, DD route for the final pool, in/out tables with Open links), but only on Deals created after 06:57 (DA-ORGY-010). Each preview leaves an approval task; earlier ones are stale but cannot be applied.

- **MetaFlow forms: every field is required (9 Oct).** Dash rejected a blank number ("must be a number; got \"\"") and then a blank text ("must not be blank"). The declared-totals fields were removed from MF1, which takes the totals from the tape; the originator-declared reconciliation is dropped unless the bank wants it back as a required field. Consequence: the documents ZIP is required on every run, including refreshes. Watch MF2's optional exceptions CSV in the UI (an MCP run with no file worked).

- **Refresh cut-off from the tape (9 Oct):** a verified terms task is locked, so the cut-off cannot be edited for a refresh. MF1 now reads the tape's `cutoff_date` (it must be the same on every row and not in the future). First load: it must equal the approved cut-off. Refresh: it must be on or after the deal's current cut-off. The run screens at that date and records it on the deal (`cut_off_date`, `prev_cut_off_date`). The approved limits are unchanged. The refresh pack was rebuilt at cut-off 2026-10-08 (`sample-data/refresh_pack/pool_tape_refresh_2026-10-08.csv`, `DA_Refresh_Docs_2026-10-08.zip`); expected results are unchanged (8/7/6 and the same four movements).

- **Refresh run PASSED on DA-ORGY-011 (run 429f7775, 9 Oct 07:17):** cut-off taken from the tape (2026-10-08) and recorded on the deal (prev 2026-09-30); 26 documents attached with no issues; all 21 loans equal `refresh_pack/expected_results_refresh.csv` (0 mismatches): LN00101 Newly rejected (L1, L2), LN00103 Closed or prepaid, LN00119 Not in refreshed tape, LN00121 Added at refresh; 17 still eligible or still rejected.
- **Change review on the Deal (9 Oct 07:24):** Insights section "Changes since the first upload" (results script, folded into Pool Review): at a glance by movement with POS before and now; loans whose result changed, with only the figures that changed and the reason now; other loans only if a risk figure changed, plus one line for routine repayments. MF1 now keeps `first_*` figures (set once) so later refreshes still compare with the first upload. Rendered on DA-ORGY-011.

- **Insights review fixes (9 Oct 07:39):** (1) Insights tables print `button_link` as raw text: link cells removed from the Insights change review (it points to the task preview); the change review is also in the "Pool screening preview" task action **with** Open loan buttons (Deals created after 07:38). (2) Pool Intake Insights were stale (built at Deal creation, before loans): MF1 now runs `Runner.run` for Pool Intake and for the current stage at the end of every run. (3) After a refresh the reconciliation compared the frozen first-load totals with all keys ("21 of 20", fail): MF1 now writes loaded = loans of this run's tape and declared = this tape's totals; DA-ORGY-011's figures were corrected once by MCP. (4) "Loans with documents 14 of 13": the denominator is now eligible + soft + data missing. DA-ORGY-011 Pool Review: all 4 reconciliation rows pass.

- **Scoped forms wiped udfd (found 9 Oct 07:47, fixed 07:52):** saving a task-action form built on `ProductApplicationLive.FormComponent` with `layout_key` + `["udfd","udf","udf"]` saved ONLY that form's fields: "Shortlist criteria" reduced DA-ORGY-011 from 25 to 7 fields (bank share, cut-off, limits, loan_keys lost, so MF2 refused with "bank share must be above 0"), and LN00104's DD form reduced the loan from 61 to 4 fields. Fix: a `merge_udv` (`Map.merge(changeset.data.udfd, edited)`) passed as `udv` in every module_assigns of the 4 scoped forms (terms, criteria, agreement, DD; pattern: Ardent fos.exs). Data restored from snapshots (DA-ORGY-011: 31 fields incl. criteria; LN00104: 64 incl. override). Existing tasks got the new code with `program/tools/refresh_task_actions.exs` (a temporary MetaFlow updating `Task.actions` function_binary: 160 DA tasks ok). That tool also fixes the "tasks keep old UI" limitation: re-run it after every UDC change.

- **Workflow polish and logic review (9 Oct 09:30):** (1) test packs rebuilt: 20 distinct borrowers, own documents (rows 17-20 had copied a clean loan's identity and folder, so Kiran Hegde appeared as LN00104 and LN00120); new refresh loan LN00121 "Arjun Mehta". (2) The shortlist task has 5 numbered buttons in work order (1 Pool screening, 2 Changes since first upload, 3 Shortlist criteria, 4 Proposal: loans in, 5 Proposal: loans out) from one view code base; screening and proposals count only the latest tape (removed loans noted; they appear only in the change review). (3) Criteria cut to target amount, largest state share, and order (bureau/LTV duplicated the deal terms). (4) Refresh keeps Shortlisted for still-eligible loans; Selected/Assigned loans refuse a refresh. (5) Insights and the MF1 funnel count the latest tape. (6) All task and form texts rewritten without internal codes; MF2 task name in Indian format; empty run-summary rows hidden. (7) Every task screen rendered on real records in a read-only check (all OK). (8) `tools/refresh_task_actions.exs` now sets whole button lists, and its variant updated the texts: 173 + 197 tasks. Demo deal **DA-ORGY-012** created (auto Pool Intake).

Open:
- An admin must assign `da_task_manager` (both products) to titirshu@mannjal.com in the Dash admin UI.
- With one user as maker and checker, MF1/MF2 refuse because the terms task must be approved by someone other than its preparer. Testing alone needs either a second user or a decision to relax that check for the test.
- Old applications DA-ORGZ-001 and DA-ORGY-001 still exist on DA Deal (no delete operation).

## Build files created — 6 Oct 2026 (second session, no runtime testing)

Release status: **DRAFT**. Nothing was uploaded to Dash and nothing was tested at runtime. Odyssey was not modified.

**Scope change:** originator validation is no longer required. Removed items and plan conflicts are listed in `program/CHANGES-from-build-plan.md`. The Deal now has 8 stages.

Files, all under `program/`, built by editing precedents (B SBL, gold, Muthoot, corporate banking, Ardent, Sarvam):
- `deal/config/udc.exs`, `pool_loan/config/udc.exs`
- `deal/config/rbac_<role>.exs` and `pool_loan/config/rbac_<role>.exs` (Variant A, 5 roles each); `config/variant_b/` holds the S0 fallback (F0)
- `actions/`: `da_agreement_check.exs`, `da_disbursal_reconciliation.exs`, `da_lms_handoff_check.exs`, `da_pool_summary.exs` (bind to both stages), `pool_loan_export_action.exs`
- `metaflows/`: `mf1_da_tape_intake.exs`, `mf2_da_document_intake.exs` (one copy per originator), `mf3_da_pool_decision.exs`
- `dashboards/`: DB1, DB2, DB4 (without filters)
- `deal|pool_loan/specification/`: plan copy and the 27-row traceability matrix

Validators: `validate_udc.py` PASS/WARNING (heuristic UDL warning), `validate_rbac.py --expected-count 5` PASS (both products, both variants), `validate_traceability.py` PASS, `cross_file_validate.py` only the waived `MISSING_ARTIFACT` for `cam_extraction.exs` and `bre.exs`. Bracket balance checked for all `.exs`; **no Elixir compiler was available, so syntax is unproven**.

Product IDs are set in the MetaFlows (DA Deal 03bc0761-cb2a-46b2-9a93-4ddd0b9dfa9b, DA Pool Loan 34186813-79d8-4e83-a4ae-42492b60f5b6). Still a placeholder: `__ORIG__` (originator code, one MF1/MF2 copy per originator). Upload each role under the name `da_*` (file name minus `rbac_` and `.exs`).

Not built (open questions): R7 and `planned_transfer_date` (Q3), one-third DD route and retention (Q15), F2 `Check deal`, dashboard filters (entry format not in captured docs).

Sample pack `DA_Demo_Sample_Cases_20.zip` (Downloads) now drives MF1 (tape columns and rule set L1-S2/BN), MF2 (folder layout) and the UDC fields; see `program/CHANGES-from-build-plan.md`, section 'Sample pack alignment'. Expected result on the 20-case tape: 16 eligible, 4 rejected (17 and 19 and 20 hard, 18 soft).

DA Program Map (Downloads) now sets the stages, tasks and roles: 8 role files, Variant A only, DA Originator not built. See `program/CHANGES-from-build-plan.md`, section 'DA Program Map alignment'.

Originator Evaluation removed on 7 Oct 2026 (team decision): Deal has 4 stages; deal terms and limits are now task `deal_terms_limits**` at the start of Pool Intake. See the last section of `program/CHANGES-from-build-plan.md`.

Tape and documents now come in one MF1 run; the separate document MetaFlow is retired (`program/reference/superseded/`), and the decision MetaFlow is `mf2_da_pool_decision.exs`. See the last section of `program/CHANGES-from-build-plan.md`.

Adversarial review done on 8 Oct 2026 (four read-only reviews); confirmed issues fixed, open items listed in the last section of `program/CHANGES-from-build-plan.md`. Next: the Dash tests.

Sample pack decision: `DA_Demo_Sample_Cases_20` is the contract (secured pool, per-loan documents, expected results); `Loan DD Pack` is the policy reference only. See `program/CHANGES-from-build-plan.md`.

Next: run spikes S0–S6 (plan s4) on a test instance, then the Dash UDC test, then plan s9.

Sources read: knowledge commit 6332af7 (`sources/odyssey-live`, `sources/dash-mcp`: spec-udc, spec-role, spec-action, spec-meta_flow, workflow-dag, workflow-source, dashboard-format, queryable-tables). Target Dash runtime: not verified.

Note: `plan/DA-Traceability-Matrix.csv` was overwritten by mistake during this session and then restored from the printed content; it should have all 30 rows. Check it against your own copy.

---

## Current state — 6 Oct 2026

**Fresh start requested.** Assistant-generated local build artifacts and fixtures have been removed. Both DA products remain; their UDC configurations were reset to blank. DA actions, deviation events, and MetaFlows created during the discarded build were deleted. The two DA Task Manager assignments were removed from `titirshu@mannjal.com`; other roles were left intact.

The ORGZ demo application (`5152b58a-fd89-4230-b485-d74827e25e31`) remains because Dash exposes no supported delete or archive operation for applications. Historical test-run records may also remain. Both DA Task Manager role records were deleted after removing their assignments. No product records were deleted.

The user-provided plan, traceability matrix, workflow specification, HTML, and demo document are retained. Odyssey remains untouched. Start any new build from `plan/DA-Build-Plan.md` and the relevant Mannjal Knowledge references.

## Objective

Make the DA workflow page match `requirements/DA Demo Commented.docx` exactly, using only mechanisms that Dash supports. The demo is shown from the buyer bank's side.

## Approved requirements and decisions

- The requirements are the demo document's body and comments C0–C8. The comment sample values (C0 originator limits; C2 MOB ≥ 6, 0 overdue, ≤ 15 days late; C3 ≤ 2 bounces; C6 90% × POS at cut-off) are **proposals awaiting client confirmation**, not approvals.
- Design decisions made in this session are recorded in `background/DA-Workflow-Spec-and-Evidence.md` §3–§6:
  - two products;
  - status as the bucket;
  - Dash previews each decision and creates an approval task for that exact list; MF3 Apply rebuilds the list and applies it only if a matching task was approved by a different user;
  - **Scope (decided 5 Oct 2026):** Dash has no LMS. Dash ends at payment of the consideration plus an LMS export CSV that the bank loads into its LMS/CBS. Booking, servicing, collections, demand, payouts and GL are all in the bank's systems.

## Relevant files

- `plan/DA-Build-Plan.md`: **authoritative build plan for the builder (human or LLM)**. It has proof spikes S0–S6, exact UDC/RBAC/MetaFlow content with a precedent for each item, fallbacks, tests and business inputs. Verified across four adversarial rounds plus a final gate (Appendices B–G). Final gate verdict: READY for a builder, with the explicit PROVE spikes S0–S6.
- `plan/DA-Traceability-Matrix.csv`: 30 requirements; passes `validate_traceability.py`.
- `requirements/DA Demo Commented.docx`: requirements (unchanged).
- `background/DA-Program-on-Dash.html`: workflow page (v6, straight-through, first DA program on Dash).
- `background/DA-Program-on-Dash.v1-original.html`: earlier page, unchanged, kept for comparison.
- `background/DA-Workflow-Spec-and-Evidence.md` (v6): STP journey, competitor benchmark, coverage matrix, fields, rules, blocks, proof register, open questions, citations.

## Completed work and validation

- v1 adversarially reviewed against the demo document and the knowledge pack. 19 findings.
- Five parallel evidence checks were run: UDC/RBAC/schema; MetaFlow/workflow; action/event/cron/export; dashboard; adversarial review of v2.
- v2 page and spec written. HTML tag balance checked. Rendered in headless Firefox and diagrams inspected.
- v2 → v3: 20 adversarial findings (A1–A20) fixed. v3 → v4: 15 findings (B1–B15) fixed.
- v5 → v6: scope change D1–D8 (Servicing stage, MF4, MF5 and DB3 removed; LMS Handoff stage and LMS export added).
- v4 → v5: 13 findings (C1–C13) fixed (preview-created approval tasks, Bank review section, UTR/deviation form locks, monthly payout rows, servicer DPD/POS, corrected effort counts, competitor wording).
- v4 added the straight-through design (system preview + approval), a Yubi Pools / Knight FinTech benchmark, data-integrity checks I1–I6, a due-diligence route and retention check, and per-originator MetaFlows.
- **Runtime validation: none.** No Dash MCP or target access in this session. Release status: DRAFT. Proof items P-01–P-17 (minus P-05/P-06, removed in v6) are pending.

## Open questions or blockers

- Q1–Q16 in the spec §10 (Q16: the bank's LMS/CBS upload template): client limits, 15 vs 6 days late, transfer-date MHP check, retention period, which LMS screens, audit checklist and "SDG", DD approach, districts, bureau and LTV limits.
- Blocker for the demo build: target Dash access to run P-01–P-17.

## Build-plan verification

- Round 1: 3 reviewers, about 50 findings, giving v2.
- Round 2: 2 reviewers, giving Appendices C and D.
- Round 3: 2 reviewers, giving Appendix E.
- Round 4: gate review, giving Appendix F.
- Final gate: 7 small fixes, giving Appendix G. Verdict: READY.
- Every finding is applied. The remaining unknowns are explicit PROVE items with spikes and fallbacks; none is assumed.

## Next action

1. Send Q1–Q16 to the client, especially Q16, the LMS upload template.
2. With test-instance access, follow `plan/DA-Build-Plan.md` §0.11 in order. Run spikes S0–S6 first, then build, then run §9 tests on a 1,000-loan synthetic tape.
3. Ask the instance admin to create the two products, users, branches and MetaFlow role bindings (§0.10).

## Shared knowledge version used

- Knowledge commit 6332af7 (2026-10-01), read-only.
- Odyssey source snapshot f4e15c8b, copied 2026-10-01T11:30Z. Worktree had ` M .gitignore` only.
- Target Dash runtime: not verified.
