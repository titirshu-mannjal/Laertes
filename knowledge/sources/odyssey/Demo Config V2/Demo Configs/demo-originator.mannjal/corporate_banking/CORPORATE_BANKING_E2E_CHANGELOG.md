# Corporate Banking — C WC (Testing V2) E2E Changelog

Product: C WC (Testing V2)
Dash product: `519ccf17-13b4-43a3-8b29-b50cbb113e63`
Branch: `demo_configs_v2`

## 2026-08-26 — Review and deployment baseline

### REVIEWED

- Reviewed the existing working-tree changes for `company_udc.exs`, `company_stage_summary.ex`, `rbac/tm_maker.exs`, and `rbac/tm_checker.exs`.
- Reviewed the new `bre_summary.exs`, `ndc.exs`, and `corporate_banking_dashboard.json` assets.
- Confirmed the commit `94fc77adedd19603948215fb25e4e8dba114649e` did not contain a corporate-banking changelog. The unrelated Supply Chain Finance changelog was not reused.
- Local changed files pass the initial Elixir syntax checks and `git diff --check`.

### CONFIGURATION REVIEWED

- Dash UDC currently has 10 ordered stages and 20 task definitions.
- Current UDC task assignments use `maker:role:tm_maker` and `checker:role:tm_checker`.
- UDC guidance confirms UDS is pass-through storage with no active runtime consumer; UDF/UDL/stages are the active rendered configuration surfaces.
- Dash currently contains the Corporate Banking BRE action (`bre_summary.exs`) and NDC action (`ndc.exs`).
- Application testing instructions require existing actor users, separate maker/checker users, read-back after mutations, and no borrower/query/message creation.
- Workflows, events, and meta-flows are not referenced by this implementation and remain out of scope.

### ISSUE FOUND — workflow integration reference

- `company_udc.exs` contains an optional e-sign action on `Term Sheet execution`.
- The action calls core `Dash.Integrations.get_workflow_details_by_type_and_stub/2` and renders `DashWeb.Workflows.Esign.ShowComponent`; it is not a low-code workflow/event/meta-flow record.
- This is a genuine runtime dependency of that one task, so it must be inspected during task-form testing. No low-code workflow configuration will be created for it.

### FIX APPLIED

- Rebound the Term Sheet action to a workflow-free readiness panel. It now reports captured attachment count/status and does not invoke e-sign integrations or workflow components.
- The legacy draft remains inert in the source for traceability; the encoded action used by the live stage is the readiness-only implementation.

### DEPLOYED

- UDC source deployed to `dash.mannjal.com` with `put_udc_source`.
- `tm_maker` and `tm_checker` deployed with `put_role`.
- Corporate Banking BRE and NDC actions confirmed on the product.

### TESTED — fresh application

- Product: `C WC( Testing V2 )`
- Application: `4c7c5cfb-6a1e-4509-9267-86cca322df02`
- Created: `2026-08-26T10:10:40Z`
- Creator/test actor: Ayush (`fd345cb3-8c97-4e30-8c0a-13f6407f5f99`), `tm_maker`
- Checker candidate: Vishal (`d15b26f7-46e7-43bb-9ea0-1ac99823de1c`)
- UI stage movement from Application Initialization to Intake Review and Document Collection passed.
- UI displayed all 10 configured stages and all 20 task slots.

### BLOCKING ISSUE — task assignment

- UI assignment modal for `Upload Director and Company KYC` reports no eligible makers/checkers for `tm_maker`/`tm_checker`.
- MCP `update_application_task_assignments` reproduces: `nil given for :id`.
- `perform_application_task_action(start)` returns successfully but the task remains `maker_status: pending`, `maker_id: nil`, and `maker_meta: nil`.
- This prevents opening the real task forms and completing maker/checker lifecycle testing. No forced stage movement will be used.

### TESTED — application/entity UI and persistence

- Borrowers UI rendered the created company and its detail/edit form.
- Company UDFs visible in the live form: Meeting Date, Meeting Time, Meeting Link, Invitees, and Preliminary Observations. Invitees exposed the configured options: RM, Analyst, Credit Manager, Legal, and Operations.
- The initial QA entity used `Private Limited`, which is not one of the live Applicant Type options. Updated it through the supported MCP entity-update path to `Applicant` and read it back successfully.
- Persisted entity id: `68c33e8a-51c6-4aae-ad1c-99577fc89bee`; `updated_at` advanced to `2026-08-26T10:16:39Z`.
- This is a core company-form option mismatch, not a low-code error; the current test record now uses a supported option.

### TESTED — checks, summaries, and logs

- `rerun_application_checks_and_summaries` accepted for `Intake Review and Document Collection`.
- Read-back checks and summaries for Application Initialization and Intake remained `{all: []}`.
- Product/application low-code logs remained clean: `count: 0`, including after entity update and check/summary rerun.

### CONFIRMED BLOCKER — full lifecycle cannot proceed

- The actual DASH assignment dialog still shows no eligible makers or checkers for the role-based task configuration.
- Direct assignment still fails with the Dash-side `nil given for :id` error, and starting the task does not change it from `maker_status: pending`.
- Because no task actor can be assigned, the real task forms, UDS/UDL task records, maker submission, checker review, BRE/NDC execution at their configured stages, and later stage transitions cannot be honestly marked as tested. No direct database/status bypass was used.

### PENDING

- Full backend and real DASH UI stage/task/form coverage after Dash repairs task eligibility/assignment.
- Maker/checker testing and stage progression after assignment is repaired.
- BRE runtime result inspection at the configured Intake execution point; the rerun endpoint accepted but produced no check/summary rows.
- NDC runtime validation at Documentation stage, which was not reached because of the assignment blocker.

## 2026-08-26 — Dual-environment RBAC hygiene and synchronization

### REVIEWED

- Confirmed the logical C WC product has different product IDs by environment:
  - `dash.mannjal.com`: `519ccf17-13b4-43a3-8b29-b50cbb113e63`
  - `develnw.mannjal.com`: `1723b230-b42e-46df-906b-5079ed9cc16b`
- Local Corporate Banking source contains only `rbac/tm_maker.exs` and `rbac/tm_checker.exs`.
- All configured UDC task assignments reference only `tm_maker` and `tm_checker`.

### ISSUE FOUND

- `develnw.mannjal.com` had an obsolete `maker_role`; it was not referenced by the current C WC UDC.
- `dash.mannjal.com` had an obsolete `task_manager`; it was not referenced by the current C WC UDC, but users are still linked to it through the `user_roles_role_id_fkey` relationship.

### FIX APPLIED / DEPLOYED

- Deleted obsolete `maker_role` from develnw using its latest `updated_at` concurrency value.
- Re-deployed the complete UDC source to both environments using read-before-write timestamps.
- Re-deployed `tm_maker` and `tm_checker` to both environments.
- Re-deployed BRE and NDC actions to both environments. Develnw now contains both actions; Dash action records were refreshed.

### VERIFIED

- Both environments now report matching C WC UDC structure: 10 stages, identical application UDL, and empty UDS.
- Develnw now reports exactly two roles: `tm_maker`, `tm_checker`.
- Dash reports the two intended roles plus the undeletable legacy `task_manager`.
- Both environments report BRE and NDC actions and zero low-code logs after deployment.

### BLOCKED — Dash legacy role cleanup

- Dash `delete_role` for `task_manager` was rejected by the database foreign-key constraint because existing `user_roles` rows still point to that role.
- No supported Dash MCP tool exists to remove or migrate those user-role bindings, and direct database deletion would bypass safety controls.
- The role is therefore not removed from Dash yet; user-role migration/cleanup in Dash administration is required before the role record can be deleted safely.
- User explicitly approved deleting `task_manager`; a fresh read followed by `delete_role` was attempted with `updated_at=2026-08-26T08:49:06Z`.
- Dash rejected the deletion again with `user_roles_role_id_fkey`; no role record was deleted.

## 2026-08-26 — E2E retest after RBAC synchronization

### TESTED

- Fresh retest application created: `1a9b0655-1d25-418d-bff8-8ec6aaac69c1`.
- Application Initialization moved successfully to Intake Review and Document Collection.
- All 10 stage definitions and 20 task definitions were present in the new application.
- First task tested: `Upload Director and Company KYC` (`7ce2e128-8237-4b2b-96d6-3c829135d94b`).
- Maker assignment to Ayush succeeded on this retest, and the maker task started with `maker_status=in_progress`.

### FAILED — checker assignment remains broken

- Checker assignment to Vishal returned `:unauthorized`.
- Read-back showed `checker_id=nil`; no checker lifecycle could begin.
- The task form could not be completed honestly because maker/checker workflow and form submission require the checker path to be valid.
- Application remains at `completed_stage=Application Initialization`; no stage was forced forward.
- Checks and summaries for the first two stages remain `{all: []}`.
- Dash low-code logs remain clean with `count=0`; this is an authorization/assignment-path issue rather than a low-code execution error.

### FINAL STATUS

- Full task-form and complete stage-lifecycle retest remains blocked by checker authorization. Every task form and later stage cannot be marked tested until Dash makes an eligible checker available to the configured `tm_checker` role.

## 2026-08-26 — Maker-only lifecycle retest

### TESTED

- Testing instructions were called again before the run.
- Fresh maker-only application: `17ef1faa-5382-4f72-a144-242de3d7c9d3`.
- Actor: Ayush, `tm_maker`.
- Application Initialization moved to Intake Review and Document Collection.
- All 20 tasks across all 10 stages were assigned to the maker, started where pending, completed, and read back as `maker_status=done`.
- All configured stage transitions completed through `Documentation and Compliance`.
- Final read-back: 20/20 tasks done; 0 checker assignments; application status active.
- Checks and summaries were read at each stage boundary. Persisted results remained `{all: []}`.
- Dash low-code logs remained clean: `count=0`.

### LIMITATION

- This validates the maker-only task-action and stage-movement path, not real field-entry behavior. `perform_application_task_action` accepts only the action enum and does not accept form values; therefore no task form data was entered by this run.
- Full UI form field validation, data persistence from every form, conditional validation, UDV outputs, BRE result values, and NDC result values remain unverified.

## 2026-08-26 — Dummy data population correction

### ISSUE FOUND

- The earlier maker-only retest moved stages and completed tasks but did not populate the configured company/application records. This was a test-coverage gap, not a successful form-data validation.
- A direct application update did not persist `loan_requirement`; read-back returned `null`.
- `company_bank_account` initially failed because the callback requires `company_financial_info_id`.
- `company_gst_return` initially failed because the callback requires `company_gst_id`.
- `company_office_address` initially failed because the callback also requires `company_business_info_id` and `company_business_info_name`.

### FIX APPLIED

- Updated application `17ef1faa-5382-4f72-a144-242de3d7c9d3` with dummy branch, lender reference, priority, borrower display name/phone, and `Application Type=Working Capital [CC/OD]`.
- Created company `a8dff5c2-e93d-4d61-a504-7090634ca4d5`: `C WC Maker-Only E2E QA Industries Pvt Ltd`, including contact, incorporation date, meeting details, and preliminary observations.
- Created/verified company business, credit, KYC, ownership, bank-account, GST-return, and registered-office records. Important created records include bank account `baac75e2-4e45-4d9f-9e24-7cab768f53c0`, GST return `d24c7430-54da-47ee-b959-419c6342eeac`, and office address `120bbd94-9d97-4e77-9e3d-d6c8d8ba788c`.
- Created loan requirement `b6af36d3-b0e7-4a54-a1c1-b08de4ddd90d` and updated it with INR 5,000,000 requested amount, 12.5% interest, 60-month tenure, end use, and UDF values for facility type/purpose.
- Re-read the application after each successful mutation and confirmed the new values persisted.

### VERIFIED

- Re-ran configured checks/summaries for all 10 stages. All rerun calls were accepted; persisted check/summary payloads remain `{all: []}` because the configured actions did not emit result rows.
- Final low-code log read for the application returned `count=0`.

### LIMITATIONS / PENDING

- Dash testing instructions explicitly prohibit creating borrower records and borrower descendants, so no borrower entity was created; the company record is the supported non-borrower test record.
- The company callback produced duplicate business/credit/KYC/ownership rows during earlier attempts; no further duplicate rows were added after discovery.
- This data population used the supported application/entity callback tools. It does not by itself prove that every browser form rendered and saved each field; that remains a separate UI coverage item.

## 2026-08-26 — Fresh task-form retest after GST action fix

### ISSUE FOUND / ROOT CAUSE

- Fresh application `71af9630-7000-4853-9d6e-648ff43e41d3` reached `Appraisal and Credit Review` with company, business, bureau, bank, and GST data entered in the actual task forms.
- `GST Analysis` initially failed with `textAction function AST is corrupted or invalid`; Dash logs recorded repeated `AST evaluation error while decoding action GST Analysis-1` compile errors.
- Local review found `financial_info_id` was used in `company_gst_analysis_action_ast` without being bound.

### FIX / DEPLOYED

- Added the missing `financial_info_id` binding in `company_udc.exs`.
- Deployed the updated UDC to both `dash.mannjal.com` and `develnw.mannjal.com`.
- Local Elixir quoted-syntax validation passed.

### VERIFIED THROUGH ACTUAL UI

- Fresh application `e4ce9758-8bb8-4e03-820a-322493c5a04e` was created and activated for a second retest.
- Product: `C WC( Testing V2 )`; maker: Ayush / `tm_maker`; checker intentionally left unassigned.
- Through the actual task forms, saved a company record and operational business record.
- Opened all four financial-statement actions. Each rendered its configured empty-state message requiring company ITR records; no financial-statement form is exposed by this task.
- Entered a complete GST return through `GST Returns`, including analysis fields.
- Reopened `GST Analysis` in the fresh task snapshot. It rendered the populated row: ₹42,000,000 gross sales, ₹33,500,000 purchases, ₹7,560,000 GST liability, and 18.57% profit after GST. The AST corruption error did not recur.
- Intake BRE rerun passed and generated `Corporate Banking BRE Summary` with `2/5 checks passed` review coverage.

### PENDING

- The earlier application still has historical GST compile errors because its task snapshot was created before the repair; the fresh application proves the redeployed configuration works for newly created tasks.
- Full 20-task maker-only UI journey, NDC execution, and later-stage summaries remain pending. No attachments were uploaded because the current confirmation covers synthetic form data, not file uploads.

### NDC REVIEW

- The deployed NDC action is configured for `Documentation and Compliance`, not Intake or Appraisal. Its source emits `Corporate Banking NDC Checklist` only when that stage action is executed.
- The current fresh application has not reached that stage because the earlier appraisal tasks still require completion. Therefore an empty NDC result at this point is expected and is not evidence that the NDC source was ignored.
- Current fresh-app low-code logs are clean (`count=0`). The prior GST compile errors belong to the pre-fix application/task snapshot; the new task snapshot rendered GST Analysis successfully.

### CURRENT COVERAGE

- Fresh app `e4ce9758-8bb8-4e03-820a-322493c5a04e`: 3 Intake tasks and 3 Appraisal task forms/action surfaces opened; company, business information, and GST return/analysis data entered through the real UI.
- Remaining blocking coverage gap: the two earlier Appraisal tasks (bureau and bank/BSA) still need their records entered through their forms before this application can progress to the NDC stage. Attachments and ITR-dependent financial statements remain unavailable without file uploads or a separate ITR entry action.

### RETEST CONTINUED — SYNTHETIC DATA ONLY

- On `e4ce9758-8bb8-4e03-820a-322493c5a04e`, entered bureau data (`Cibil Commercial (CMR)`, score `742`) and bank-account/BSA analysis data through the actual task forms. No documents were uploaded.
- Completed all five Appraisal tasks and progressed through CMA, Credit Note, Deviation Review, Credit Sanction, Deviation Approval, Committee Sanction, and Documentation and Compliance.
- Opened every remaining task action. Later-stage action surfaces exposed no editable UDF form fields; they rendered the generic company review surface. The sanction-document action was not used for uploads.
- At `Documentation and Compliance`, reran configured results. NDC check passed: `NDC company context`. `Corporate Banking NDC Checklist` populated with all seven configured rows marked `ready`.
- Current low-code logs for the application are clean (`count=0`).

## 2026-08-26 — ITR form added to financial-statements task

### ISSUE FOUND

- The `Upload Financial Statements` task instructed the user to create company ITR records first, but no ITR-entry action/form was present in that task. As a result, the dependent Profit and Loss, Balance Sheet, Assets, and Liabilities actions displayed their empty-state prerequisite instead of allowing financial data entry.

### FIX APPLIED

- Added an `ITR & Financials` action before the dependent financial-statement actions.
- The action renders the existing `DashWeb.Company.CompanyITRAndFinancialsLive.FormComponent` with the `company_itr_and_financials` layout, company context, financial-year options, and finance-type options (`Audited`, `Provisional`, `ITR only`).
- Updated the task description to make the required order explicit: create the ITR/financial-period record first, then enter the statements.
- Local source locations: `company_udc.exs:1365` (action), `company_udc.exs:3480` (task wiring).

### DEPLOYED

- `dash.mannjal.com`, product `519ccf17-13b4-43a3-8b29-b50cbb113e63`: deployed at `2026-08-26T12:17:55Z`.
- `develnw.mannjal.com`, product `1723b230-b42e-46df-906b-5079ed9cc16b`: deployed at `2026-08-26T12:18:01Z`.
- Both remote reads confirm the `Upload Financial Statements` task now contains actions in this order: `ITR & Financials`, `Profit and Loss Account`, `Balance Sheet`, `Assets`, `Liabilities`.

### VALIDATION

- Elixir quoted-syntax check: passed (`syntax-ok`).
- `git diff --check`: passed.
- Post-deployment Develnw low-code logs: `count=0`.
- Dash recent low-code logs contain only historical GST/Bureau AST errors from older applications; no new ITR deployment error was recorded. Runtime form entry still requires a newly created application because task action snapshots are created with the application.

### STATUS

- Configuration change: DEPLOYED.
- Fresh application/UI verification of saving an ITR record: PENDING.
- No documents were uploaded.

### SAME-CASE RETEST

- Retested existing application `e4ce9758-8bb8-4e03-820a-322493c5a04e` as maker `Ayush` (`tm_maker`). The case was already at `Documentation and Compliance`.
- Read the stored `Upload Financial Statements` task before attempting the retest. Its action list remained `Profit and Loss Account`, `Balance Sheet`, `Assets`, and `Liabilities`; `ITR & Financials` was absent.
- Used the supported previous-stage operation once as a reversible regeneration check. The application remained on the existing task snapshot, confirming that deploying UDC does not retroactively change task actions/config hashes for an application that was created earlier.
- Therefore the ITR form cannot be opened inside this exact existing case. A fresh application created after the deployment is required for runtime/UI verification of the new form.
- No documents were uploaded and no ITR record was fabricated through backend shortcuts.

## 2026-08-26 — Checker-flow validation

### TESTED

- Opened application `e4ce9758-8bb8-4e03-820a-322493c5a04e` in the DASH UI with the `tm_checker` role context.
- The UI exposed all 20 maker-completed tasks as `To verify`, across all configured stages. The financial task definition now contains `ITR & Financials`, `Profit and Loss Account`, `Balance Sheet`, `Assets`, and `Liabilities`.
- Read back all 20 task records. All 20 had `maker_status=done` and were assigned to a checker, but `checked=0` after invoking the supported checker `check` operation. No application-specific low-code errors were emitted (`get_recent_logs`: `count=0`).

### BLOCKER / ROOT CAUSE

- The existing application has the same user, Ayush (`ayush@mannjal.com`), as both maker and checker. The checker-assignment dialog offered only Ayush as the available checker. This violates the testing instruction to use different existing users for maker and checker and prevents a valid segregation-of-duties checker test.
- The existing case also has no `company_itr_and_financials` record (`itr_count=0`), so the newly added ITR form cannot be meaningfully saved in this old task snapshot.

### STATUS

- Checker UI visibility: PASSED.
- All-stage/task assignment visibility: PASSED (20/20 assigned for verification).
- Checker completion flow: BLOCKED by lack of a distinct checker user; no task was falsely marked checked.
- ITR form runtime save: PENDING on a fresh application with a distinct maker/checker setup.

## 2026-08-26 — BRE replaced with company-based UCIC-style rules

### ISSUE FOUND

- The previous corporate-banking `bre_summary.exs` was only a 38-line presence checker covering five records: KYC, business, financial, banking, and GST.
- The UCIC demo BRE in `config/corporate_banking/ucic_demo/bre.exs` is materially richer: it includes applicant/ownership rules, bureau thresholds, loan-purpose and loan-term validation, banking analysis, FOIR, leverage, cash-flow, and detailed policy-result tables. It is written for sole-proprietorship records, so it could not be copied into this programme unchanged.

### FIX APPLIED

- Reworked the corporate BRE to apply the UCIC-style policy depth to the current company model: `companies → company_financial_info → company_itr_and_financials/company_bank_accounts/company_gst`.
- Added company identity, KYC, business profile, ownership, ITR/financial-period, bank-account, GST, bureau, credit-score, operating-history, loan requirement, amount, rate, tenure, purpose, BSA-analysis, and average-balance checks.
- Added three readable summaries: Company Eligibility, Loan Requirement, and Banking Readiness. Missing optional data produces review/deviation rows rather than crashing the action.

### VALIDATED / DEPLOYED

- Local Elixir quoted-syntax check passed: `bre-syntax-ok`.
- `dash.mannjal.com`: updated existing BRE action `be95cba5-50ff-4dea-9199-1214fe5af494` at `2026-08-26T12:44:18Z`; source size `7914` bytes.
- `develnw.mannjal.com`: updated existing BRE action `77f2b820-c407-4a69-92a0-f4afbf330559` at `2026-08-26T12:44:18Z`; source size `7914` bytes.
- Both remote reads confirm the new description and `bre_summary.exs` source.
- Develnw recent low-code logs are empty. Dash recent logs contain only historical GST AST errors from the earlier pre-fix application; no new BRE deployment error was recorded.

### PENDING

- Runtime execution against a newly created company-based application is still required to verify the full BRE output values. The current QA case is already past Intake, and its stored task/action snapshot predates this BRE deployment.

## 2026-08-26 — Full UCIC-derived BRE port and runtime hardening

### CONFIG CHANGE
The corporate BRE was expanded from the prior short placeholder into the UCIC-derived policy engine. The source is now 9,185 lines / approximately 281 KB and includes the UCIC eligibility, FOIR/EMI, banking, cash-flow, unsecured-leverage, bureau, loan-policy, APR and summary logic adapted to the corporate `company_*` records.

### FIX APPLIED
The imported UCIC source was hardened for the DASH runtime: active legacy `check/3` calls were moved to the current `check/4` contract, table builders were made explicit, and DASH Ecto/Money runtime structs are normalized to plain maps/lists at the action boundary. No persisted company records were changed.

### DEPLOYED
- Dash action: `be95cba5-50ff-4dea-9199-1214fe5af494`, source uploaded at `2026-08-26T13:00:44Z`.
- Develnw action: `77f2b820-c407-4a69-92a0-f4afbf330559`, source uploaded at `2026-08-26T13:00:44Z`.
- Both actions use `bre_summary.exs` and the same source payload.

### TESTED
`get_application_testing_instructions` was called before runtime testing. The existing synthetic application `e4ce9758-8bb8-4e03-820a-322493c5a04e` was used only for non-destructive rerun testing. The rerun was accepted and the action produced updated business checks; the latest persisted result included `BUSINESS INFO: passed` and a credit-bureau result based on the entered company data.

### FAILED / PENDING
The old application still retains historical pre-fix log records from `12:54:01Z`, `12:55:04Z`, `12:57:00Z` and `12:59:52Z`. Those records document the earlier struct/function failures and are not evidence of a new failure after the `13:00:44Z` deployment. A fresh application or a stage transition is still required to produce a clean post-deployment BRE summary containing every expanded UCIC-derived table. Full runtime validation is therefore not yet marked PASS.

## 2026-08-26 — BRE synchronized to both instances

### DEPLOYED

- Updated the current local `bre_summary.exs` source (9,185 lines / 281,444 bytes) in both target instances.
- `dash.mannjal.com`: action `be95cba5-50ff-4dea-9199-1214fe5af494`, deployed at `2026-08-26T13:03:31Z`.
- `develnw.mannjal.com`: action `77f2b820-c407-4a69-92a0-f4afbf330559`, deployed at `2026-08-26T13:03:41Z`.
- Both post-deployment reads confirm filename `bre_summary.exs` and remote source size `281,544` bytes.

### DIAGNOSTICS

- The first simultaneous write attempt returned HTTP 502 from both endpoints; no write was treated as successful from that attempt.
- The actions were re-read, then updated individually using their latest `updated_at` values for optimistic locking.
- Post-deployment recent-log reads returned `count=0` for both products.
- This records deployment/readback only; a fresh application runtime execution is still required to certify the expanded BRE output.

## 2026-08-26 — Fresh BRE test case

### TESTED

- Created fresh application `1b77ff9c-f9eb-4a8d-a3f6-cf9a6c3adc0b` for product `C WC( Testing V2 )` using the approved `tm_maker` actor.
- Application reference: `184-903-6799`.
- Initial task set was generated with the configured corporate-banking stages and maker/checker role assignments.
- Created dummy company record `8c61ee55-6f97-4845-84a6-907911416072` (`Acme Manufacturing Pvt Ltd`) through the supported `create_application_entity` operation.
- Reran the `Intake Review and Document Collection` action using `rerun_application_checks_and_summaries`.

### RESULT

- BRE execution completed and persisted a new check record at `2026-08-26T13:09:09Z`.
- Checks returned: `CREDIT BUREAU - Acme Manufacturing Pvt Ltd` = failed and `BUSINESS INFO` = failed because those related records have not yet been entered.
- A new stage summary was persisted at `2026-08-26T13:09:09Z`, including the meeting-date/business-info action output and credit-analysis section.
- Recent product logs returned `count=0`; no runtime exception was emitted.

### PENDING

- This confirms the BRE runs and generates persisted output on a fresh case. Full positive-path validation still requires entering the remaining business, bureau, banking, financial, GST and loan records, then rerunning the action.

## 2026-08-26 — Insights rendering defect fixed

### ISSUE FOUND

- The new case generated BRE checks and summaries, but opening Insights crashed with `BadMapError` in `DashWeb.ProductApplicationLive.SummaryComponent` because the Credit Analysis section contained a raw `['table', ...]` list.

### ROOT CAUSE

- The local compatibility helper `table/3` returned the low-code tuple form `['table', [title, data]]`. `section/4` content is read by the Insights renderer as maps and the renderer calls `Map.get(item, :title, ...)`.

### FIX / DEPLOYMENT

- Changed `table/3` to return `%{title: title, type: type, data: data}`.
- Local Elixir syntax validation passed.
- Redeployed the corrected `bre_summary.exs` to both instances using the latest remote timestamps:
  - Dash action `be95cba5-50ff-4dea-9199-1214fe5af494`, updated `2026-08-26T13:14:39Z`, size `281,762` bytes.
  - Develnw action `77f2b820-c407-4a69-92a0-f4afbf330559`, updated `2026-08-26T13:14:39Z`, size `281,762` bytes.

### RETESTED

- Reran the BRE for application `1b77ff9c-f9eb-4a8d-a3f6-cf9a6c3adc0b`.
- The persisted check and summary timestamps advanced to `2026-08-26T13:14:52Z`.
- Opened the actual DASH Insights UI for the new application. The Credit Analysis section and `CREDIT BUREAU - Acme Manufacturing Pvt Ltd` table rendered successfully; no supervisor crash occurred.
- Recent product logs returned `count=0`.

### STATUS

- Insights rendering crash: FIXED / RETESTED.
- BRE policy results remain deviations because the dummy case still lacks business and bureau detail records; this is expected data validation behaviour, not an execution crash.

## 2026-08-26 — Corporate Banking dashboard refresh

### CONFIG CHANGE

- Reworked `corporate_banking_dashboard.json` into a more polished Corporate Banking Control Tower.
- Added an applications-opened-today KPI, active-task filtering, workload-by-stage analysis, richer card descriptions, clearer C WC (Testing V2) naming, and a dedicated BRE/NDC operating-view note.
- Corrected the stage query fallback so applications with no completed stage appear under `Application Initialization`.

### VALIDATED

- Local JSON validation passed with `jq`.
- DASH `validate_dashboard` passed: `valid=true`, definition size `6,027` bytes.
- No dashboard was deployed or created remotely in this step; this change updates the local portable dashboard definition only.

### DEPLOYED

- Uploaded the validated dashboard definition to `dash.mannjal.com` dashboard `f68ecd6d-f003-4afe-ad47-5d893a283a2d`.
- Remote dashboard name: `Corporate Banking — Control Tower`.
- Deployment/readback timestamp: `2026-08-26T13:27:15Z`.
- Readback confirmed five query keys and six cards: active applications, applications opened today, stage pipeline, maker task health, workload by stage, and BRE/NDC operating view.

## 2026-08-26 — Dashboard rebuilt from portfolio reference

### CONFIG CHANGE

- Rebuilt the dashboard to follow the cleaner portfolio layout shown by the Supply Chain Finance reference: three top-level KPIs, status distribution, completed-stage distribution, monthly intake trend, and a BRE/NDC readiness note.
- Removed the overloaded workload-by-stage card that was displaying the 14-category warning and leaving a blank chart area.
- Added explicit active-portfolio filters and an `Application Initialization` fallback for applications without a completed stage.

### DEPLOYED / VERIFIED

- Local JSON validation and DASH `validate_dashboard` passed: `valid=true`, definition size `6,816` bytes.
- Updated dashboard `f68ecd6d-f003-4afe-ad47-5d893a283a2d` on `dash.mannjal.com` using the latest remote timestamp.
- Remote readback at `2026-08-26T13:42:40Z` confirmed six queries and seven cards: three KPIs, donut, bar, line, and readiness note.

### SYNCHRONIZED TO BOTH INSTANCES

- `dash.mannjal.com`: dashboard `f68ecd6d-f003-4afe-ad47-5d893a283a2d`, readback updated `2026-08-26T13:42:40Z`.
- `develnw.mannjal.com`: corresponding dashboard `8a24ae9e-4c41-4b76-9ddf-3480f7a4da8a`, deployed/read back at `2026-08-26T13:43:51Z`.
- Both instances now contain the same six queries and seven cards.

## 2026-08-26 — Removed BRE/NDC readiness dashboard card

### CONFIG CHANGE

- Removed the `readiness_note` text card titled `BRE & NDC readiness` from the local dashboard definition at `corporate_banking_dashboard.json`.
- Kept BRE/NDC runtime checks and application Insights unchanged; only the dashboard text card was removed.

### DEPLOYED / VERIFIED

- Updated `dash.mannjal.com` dashboard `f68ecd6d-f003-4afe-ad47-5d893a283a2d` using expected timestamp `2026-08-26T13:42:40Z`; readback timestamp `2026-08-26T13:46:08Z`.
- Updated `develnw.mannjal.com` dashboard `8a24ae9e-4c41-4b76-9ddf-3480f7a4da8a` using expected timestamp `2026-08-26T13:43:51Z`; readback timestamp `2026-08-26T13:46:08Z`.
- Both readbacks confirm six cards remain and `readiness_note` is absent.
