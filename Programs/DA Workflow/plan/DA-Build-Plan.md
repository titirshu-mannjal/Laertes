> **Superseded in part.** The originator checks and stages in this plan (Originator Review / Originator Evaluation, O1-O8, the rating deviation) are no longer required. The current build is described in `../program/CHANGES-from-build-plan.md`, which wins where it differs from this file.

# DA Program on Dash: Build Plan v2 (for the builder)

**What this is.** The executable build plan for the first Direct Assignment (DA) program on Dash. It is written for the person or LLM who configures the program. Follow it **in order**.

**Which file wins.**
- This file is authoritative for building.
- `DA-Workflow-Spec-and-Evidence.md` holds the background and review history.
- `DA-Program-on-Dash.html` is the visual explanation.
- `DA-Traceability-Matrix.csv` is the requirement matrix.
- If any of them differ from this file, **this file wins**. Record the difference in `STATUS.md`.

**Status: DRAFT.**
- The plan has been verified claim by claim in four rounds of independent review plus a final gate. Every finding is applied here; see Appendices B–G.
- Nothing has run on a live Dash instance yet.
- Spikes S0–S6 (§4) must pass before the parts that depend on them are built.

**Redaction note:** Sensitive or personally identifiable information has been replaced with generic placeholders ([Lender X], [Originator Y], [Loan-00001]).

**Paths used throughout:**
- **KB** = `/home/mannjal/Mannjal-Knowledge`
- **MCP** = `KB/sources/dash-mcp`
- **DC** = `KB/sources/odyssey/Demo Config V2/Demo Configs/demo-originator.mannjal`

Line numbers refer to those files as captured on 2026-10-01 (knowledge commit 6332af7, Odyssey f4e15c8b).

---

## 0. Rules for the builder (read first)

1. **Invent nothing.**
   - This covers helpers, modules, entity paths, UDF names and labels, stage names, role names, permission strings, event names and file formats.
   - Every one you use must come from this plan, the cited MCP contract, the cited DC precedent, or live Dash MCP guidance (`dash_tool_search`, `search_low_code_examples`, `explain_low_code_spec`; see `MCP/usage.json` `minimal_input_workflow`).
2. **Before each artifact**, run `search_low_code_examples` and `explain_low_code_spec` for its family, then open the cited precedent lines. Copy the structure and change only what this plan says.
3. **Syntax comes from the MCP spec and the target runtime.** Repository stage and task shapes can conflict with MCP (`skills/mannjal-program-builder/references/approved-patterns.md`: "No approved shared task or action execution shape is registered").
   - Where this plan cites a production precedent for syntax, the spike in §4 decides which shape works.
   - Record the result in STATUS.
4. **An accepted upload proves nothing.**
   - Sources for udc, role, workflow and meta_flow are evaluated on write.
   - Sources for action, event, cron, fos and export_template are only stored on write (`MCP/usage.json` `ingestion_truth`).
   - Test everything at runtime.
5. **Labels used in this plan:**
   - **PRECEDENT:** a production config uses this exact mechanism (path given).
   - **DOCUMENTED:** an MCP contract documents it, but no production config uses it.
   - **PROVE:** it must pass its spike or test before anything depends on it. If it fails, use the stated **fallback**, never an improvised one.
6. **Exact strings.**
   - UDF names are storage keys (KF-013).
   - Stage names are compared exactly (AP-WORKFLOW-001).
   - Role identifiers are cross-file keys (`lessons-from-gold-loan.md`, "Separate capability from workflow responsibility").
   - Copy every string from this plan character for character.
7. **Elixir rules inside MetaFlows and workflows** (`MCP/workflow-source.json` `rules`):
   - fully qualify every module (e.g. `Dash.Repo`, `Dash.Applications.Task`, `Dash.MetaFlows.Extensions.CSVExtractor`);
   - do not use `Ecto.Query` macros;
   - keep run state JSON-safe with **string keys** (no tuples, no atoms as values).
8. **udfd writes always merge:** `Map.merge(app.udfd || %{}, changes)`. Never overwrite the whole map (precedent `DC/B SBL/Sarvam Workflow/cam_pdf_extraction_workflow.exs` l.7270–7276).
9. **Never write production configuration without explicit authorization.** Build in the agreed test instance. Never modify `/home/mannjal/odyssey-v2`.
10. **Admin-only setup.** Some things have no MCP tool and must be done by [Lender X]'s instance admin in the Dash admin UI:
    - creating the two products;
    - users, user–role bindings, `dash_product_branches`, `dashboard_access_list`;
    - MetaFlow role bindings (`metaflow_user_roles`).

    The Corporate Banking changelog l.118 records that no MCP tool exists for user–role bindings.
11. **Gate order** (`skills/mannjal-program-builder/references/program-build-workflow.md` "Mandatory sequence"; do not skip, reorder or combine):
    1. Policy (§10 answers; sample values are allowed for the demo)
    2. Program spec (this file)
    3. Traceability (`DA-Traceability-Matrix.csv`)
    4. Spikes S0–S6
    5. UDC
    6. UDC validation
    7. Dash UDC test (uses the S0 throwaway roles; seed `lms_export_rows` with `update_application` to test that scoped saves keep other keys)
    8. RBAC
    9. RBAC validation
    10. Template output definition (the LMS export, §7.7)
    11. CAM steps: not applicable
    12. BRE rule registry (O1–O8, I1–I7, R1–R7, D1, the retention rule, and the Agreement, Disbursal and LMS Handoff checks; §7.1, §7.3, §7.6)
    13. BRE implementation (actions, E1, MF1–MF3)
    14. BRE tests
    15. Dashboards
    16. Cross-file validation
    17. Adversarial review
    18. Dash integration test (§9)
    19. Regression suite (§9 fixtures)
    20. Release status

    Steps 4 (spikes) and 15 (dashboards) are additions to the house sequence (`program-build-workflow.md` l.127–148). Record this deviation in STATUS.
12. **Output layout and validators.** Each product is validated separately.
    - Layout per product, under `<out>/deal/` and `<out>/pool_loan/`:
      - `config/udc.exs`
      - `config/rbac_<role>.exs` (5 files)
      - `specification/program_specification.md` (copy of this file)
      - `specification/requirement_traceability_matrix.csv`
      - `templates/`
    - Scripts live in `/home/mannjal/.claude/skills/mannjal-program-builder/scripts/`.
    - Commands (a non-zero exit is a failure unless waived):

      ```text
      python3 validate_traceability.py <out>/<p>/specification/requirement_traceability_matrix.csv
      python3 validate_udc.py <out>/<p>/config/udc.exs
      python3 validate_rbac.py <out>/<p>/config --expected-count 5
      python3 cross_file_validate.py <out>/<p> --expected-rbac-count 5
      ```

    - **Waiver.** This program has no CAM, and its rules live in actions and MetaFlows. The only acceptable `cross_file_validate.py` errors are `MISSING_ARTIFACT` for `config/cam_extraction.exs` and `config/bre.exs` (the script requires them at l.71–80). Record the waiver in STATUS. Any other error fails the gate.
13. **MCP tools for testing** (confirm each schema with `dash_tool_search` first):
    - MetaFlows: `put_meta_flow`, `run_meta_flow`, `list_meta_flow_runs`, `get_meta_flow_run_debug`.
    - Applications: `create_application`, `update_application`, `list_application_checks`, `rerun_application_checks_and_summaries`.
    - Tasks: `move_application_to_next_stage`, `list_application_tasks`, `update_application_task_assignments`, `get_application_task`. `perform_application_task_action` is not in the captured catalog; use it only if `dash_tool_search` returns it, otherwise complete tasks in the UI.
    - Dashboards: `validate_dashboard`, `execute_dashboard_definition`; the latter is also how to read the `application_audit_logs` and `audit_events` tables.
    - Queries and visual checks are UI-only (`MCP/application-testing.json` `excluded`).

---

## 1. Scope and boundary

- **In Dash:**
  1. Originator onboarding and limit checks
  2. Pool tape intake and screening
  3. Shortlist
  4. Loan documents
  5. Review with queries
  6. Final selection
  7. DA agreement record
  8. Payment with UTR
  9. **LMS export CSV**: the end product
  10. Audit access
- **Not in Dash.** These run in the bank's LMS/CBS after the export: daily and monthly accounting reconciliation; ingesting the originator's collection and repayment reports; the post-cut-off collections payout (C6); booking, interest and appropriation, collections, demand, payouts, NPA, GL/CBS posting. Dash has no LMS.
- **Decision authority.**
  - [Lender X]'s checker approves every limit and every pool decision.
  - Mannjal configures only and holds no decision role (OSP position).
  - The Mannjal admin role gets **no role map** on DA Deal or DA Pool Loan, so it cannot be assigned lender tasks.
- **Instance.** Everything runs in [Lender X]'s instance. [Originator Y] users log in with role `da_originator`, scoped to their branch (PROVE, P-11).
- **Requirements source.** `DA Demo Commented.docx`, body and comments C0–C8. The sample thresholds come from the comments and await client confirmation (§10).

---

## 2. Objects and how they connect

| Object | Kind | One per | Identity |
|---|---|---|---|
| DA Deal | Product | deal | `lender_unique_id` = deal code `DA-<ORIG>-<seq>` (e.g. `DA-ORGY-001`); `seq` is 3 digits, issued per originator from 001 upwards, **never reset (not even across years), never reused, never skipped**; `branch_name` = originator code |
| DA Pool Loan | Product | tape row per deal | `lender_unique_id` = `<ORIG>-<seq>-<loan_id>` (e.g. `ORGY-001-LN00042`); `branch_name` = originator code; udfd `deal_code`, `orig_loan_id` |
| MF1 DA Tape Intake – `<ORIG>` | MetaFlow | originator | originator code and product IDs hard-coded |
| MF2 DA Document Intake – `<ORIG>` | MetaFlow | originator | as above |
| MF3 DA Pool Decision | MetaFlow | instance | — |
| DB1 Pool Explorer, DB2 Query Register, DB4 DA Exposure | Dashboards | instance | — |

**udfd is flat.** UDF values are stored under the exact field name in the record's `udfd` map (`MCP/spec-udc.json` `udf_field.value_storage`; read as `Map.get(udfd, "PSL Status")` at `DC/gold_loans/udc.exs` l.759). UDF sections only group form fields. Wherever this plan writes `da_system.<field>`, it means the flat key `udfd["<field>"]`.

**How the pieces connect:**
- Actions, events and export templates each work on **one** application (`MCP/spec-action.json` `ingestion`; `MCP/spec-export_template.json` `bindings.runtime` = `["application","current_user"]`).
- Only the MetaFlows and dashboards read across both products.
- They join on `deal_code`, and on the `lender_unique_id` prefix.

---

## 3. Roles

There are exactly **5 program roles per product**, the same names in both products, so 10 role files in total. Roles are product-owned (`MCP/format-role.json` `ownership`).

| Role key (exact) | Who | Purpose |
|---|---|---|
| `da_originator` | [Originator Y] staff | Originator information; tape and document uploads (through its own MF1/MF2); query replies |
| `da_buyer_maker` | Bank credit maker | Proposes limits; reviews; raises queries; runs MF3; moves Deal stages |
| `da_buyer_checker` | Bank credit checker | Approves tasks; decides deviations |
| `da_buyer_ops` | Bank ops / finance | Agreement, payment and LMS-handoff forms; runs MF3; downloads the export |
| `da_auditor` | Auditors, compliance | Reads everything; audit-log download; ZIP export |

**MetaFlow run roles are separate.** They are defined inside each MetaFlow (`MCP/spec-meta_flow.json` `run_permissions`) and are not counted as product roles.

---

## 4. Proof spikes (run before building what depends on them)

Build throwaway minimal configs in the test instance, run each spike, and record the result and evidence in STATUS.

**Why spikes come first.** Corporate Banking (`DC/corporate_banking/CORPORATE_BANKING_E2E_CHANGELOG.md`) ran into:
- "no eligible makers/checkers" and `nil given for :id` (l.52–84);
- on retest, maker assignment worked, but checker assignment returned `:unauthorized`, and the maker was offered as checker (l.123–144, l.282–300);
- stage reruns produced checks only once the action emitted them (l.185, l.374).

| Spike | Proves | Setup | Pass | If it fails |
|---|---|---|---|---|
| **S0 RBAC shape** | Five things:<br>1. which entry gives **read without write**;<br>2. which entry lets a **scoped application-UDF form** (`psl_declaration` pattern) save;<br>3. whether **per-stage different maps** work;<br>4. what an **omitted** application entry does;<br>5. **which grant permits stage movement**.<br>No production role grants entity-level `"read"`; every one writes the whole tree and reuses one map for all stages. | One product, 3 stages, one scoped form (copied from gold l.725–815).<br>**Role A:** `%{<stage> => %{"application"=>["read"],"summary"=>["read"],"actions"=>[<all stage names>]}}`. MCP shape per `MCP/examples-role.json` `role-read-only`, with stage names added as every precedent does.<br>**Role B:** as A, plus `["companies","read",[["company_kyc_info","read"]]]`.<br>**Role C:** as A, plus one candidate write entry for the scoped form. First candidate: `["overview","write"]`, the first application entry in every precedent tree (gold `maker_role.exs` l.22). This is a hypothesis; try further entries from the gold tree until the form saves.<br>Each role also gets one stage with a **different** map and one stage key **omitted**. | In the UI, logged in as each user:<br>• Role A can view but not edit, and its scoped form does **not** save;<br>• Role C's scoped form saves;<br>• Role B can see the company children;<br>• the per-stage map difference takes effect;<br>• record what the omitted stage key does;<br>• record which role can move stages;<br>• Role A plus `"Create Application"` can create a Deal and set `lender_unique_id`, `branch_name` and `primary_borrower`. If not, record the minimum extra entry needed and add it to `da_buyer_maker` in `Deal Setup` only. | **F0:** RBAC Variant B (§6.4). |
| **S1 Task assignment** | A role-based task `["maker:role:da_buyer_maker","checker:role:da_buyer_checker"]` can be assigned, completed, and checked by a *different* user. | Product using S0's result. Grants: first `ASSIGN(stage, maker/checker)` (§6.2; DOCUMENTED, never used in production); if users are still not eligible, `"TASK_MANAGER"` (PRECEDENT gold `task_manager_role.exs` l.20). Also `TASKS(...)` (§6.2). Optionally record whether a role **without** `TASKS(g)` is refused on a group-g task; this tells you whether the grant is necessary. One task with `[]` actions (`MCP/examples-udc.json` id `udc-task-stage`). Users with product and branch access. | **UI:** the assignment dialog lists at least one eligible maker and at least one **different** eligible checker; the maker completes and the other user checks.<br>**MCP:** `get_application_task` shows the maker done, `checked = true`, `checker_id ≠ maker_id`.<br>`perform_application_task_action` is not in the captured catalog; use it only if `dash_tool_search` returns it.<br>Record whether the same user is refused as checker. | If no grant makes users eligible: **blocker**; raise with the Dash team, citing Corporate Banking. If the same user is not refused, MF3 enforces `checker_id ≠ maker_id` (§7.6). This is not a blocker. |
| **S2 Stage action** | An action bound to a stage runs on entry, writes checks, refreshes on rerun, and can read `info.application.companies` and `info.application.deviations`, **and** `Dash.Repo.get_by(Dash.Applications.Task, application_id: id, stage_name: s, stub: st)` returns `checked`, `maker_status` and `maker_id`. The only task-read precedents run in events (`sister_concern_handling_event.exs` l.500, `deviations_handling_event.exs` l.106–112). | `put_action` with `when` = exact stage name (`MCP/format-action.json` `when`: "caller-defined"; binding is PROVE). Body: `info = check(info, "S2", :passed, required: true, failure_reason: "x", next_step: "y")` plus reads of `companies` and `deviations`. | After `move_application_to_next_stage`, `list_application_checks` shows the check. The `failure_reason` and `next_step` render in the UI. After `rerun_application_checks_and_summaries` the timestamp changes. The entity reads return data. | If `failure_reason`/`next_step` don't render: copy `func_check` from `DC/Muthoot HF/bre1.exs` l.55–59. If the action doesn't run or the entities aren't loaded: **F2**. |
| **S3 MF1 core** | The four things MF1 needs:<br>(a) load the Deal and pass its values to each row;<br>(b) compute the rules;<br>(c) create a loan in a different product with core entities, `status` and `udfd`, where the template reads computed values from a modified `wi` through `@input`;<br>(d) run 1,000 rows. | Copy `DC/meta-flows/csv_application_creation/demo_v2_test_secured_bulk_application_creation.exs`. Use the executor `Dash.Automation.Workflows.Executors.DAG` (the precedent uses the old `DAGExecutor` wrapper at l.367; `MCP/workflow-dag.json` `compatibility`). **Keep** `orchestrator = Dash.MetaFlows.Orchestrator` (CSV l.371; `MCP/spec-meta_flow.json` `possible_values.orchestrator`; `MCP/examples-meta_flow.json` `meta-flow-workflow`). | Created loans read back as expected. The Money unit check passes: write sanctioned 100000, read it back, record the stored unit. A borrower name containing `"` and `,` is stored intact. 1,000 rows finish, and a failed row doesn't stop the others. Also record:<br>• whether creating a second application with an existing `lender_unique_id` in the same product is allowed;<br>• whether `Dash.Applications.get_current_stage/1` works on an application returned by `list_applications` and returns the stage-name string. | (a/b) **F3a**. (c) `disbursal_details[0]` or `property_info[0]` fail: **F3c**. (d) too slow: **F3d**. Duplicate `lender_unique_id` refused: **F3e**. |
| **S4 MF3 writes** | From a MetaFlow:<br>(a) `Dash.Repo.update(Ecto.Changeset.change(app, %{status: ..., archived: ..., udfd: merged}))` on another application;<br>(b) task creation on the Deal;<br>(c) `Dash.Repo.get_by(Dash.Applications.Task, application_id: id, stage_name: s, stub: "policy_limits")` returns `checked`, `maker_id`, `checker_id`. Mandatory stubs are stored without `**` (`MCP/spec-udc.json` `mandatory_task`). Also record whether `get_by` raises when more than one task matches, e.g. after a stage is re-entered, and whether adding `is_active: true` (a `tasks` column) avoids it;<br>(d) writes appear in `application_audit_logs` / `audit_events` under the run user;<br>(e) `Dash.Repo.preload(loan, :queries)` returns the loan's queries with `status`. The preload pattern is at `DC/B SBL/Workflow Refernces/gstr_ocr_workflow.exs` l.79; the `:queries` association name is PROVE. | Two dummy loans and one Deal.<br>For (b), first use the PRECEDENT call `Dash.Applications.AssignmentManager.create_task_from_config(task_config, deal, stage_name, force_task_origin: :events)` with the 10-item Ardent config (`DC/ardent_ubl/events/deviations_handling_event.exs` l.390–408): `[9999, stub, name, desc, "documentation", assignments, actions, [], "1d", %{task_origin: :events, disable_user_actions: false}]`.<br>Then try the DOCUMENTED `Dash.Applications.AssignmentManager.ensure_event_task_from_config/3` with the 10-item MCP config (`MCP/spec-event.json` `syntax.task_helper`; `MCP/examples-event.json`).<br>Record which works. | All five observed. | (a) status fails: **F4a**. (b) both helpers fail: **F4b**. (c) fails: **blocker** for MF3; raise with Dash. (d) fails: **F4d**. (e) fails: **F4e**. |
| **S5 Attach a generated file** | A CSV built in a MetaFlow can be attached to an **existing** application (the Deal) and downloaded unchanged. | Build `content` (3 rows).<br>`new = Dash.Integrations.Utils.FileUtils.upload_content_attachment(content, "s5.csv", "text/csv")` returns the keyed attachment map directly (`MCP/file-handling.json` `functions`; DOCUMENTED).<br>Then merge into the Deal following Sarvam's `publish_application_attachments`:<br>• reload with `Dash.Applications.get_application!(id)`;<br>• `merged = Map.merge(deal.attachments \|\| %{}, new)`;<br>• `Dash.Repo.update(Ecto.Changeset.change(deal, %{attachments: merged}))`.<br>Precedent: `DC/B SBL/Sarvam Workflow/cam_pdf_extraction_workflow.exs` l.1419–1490, including its key-conflict handling. **Not** the step attachment delta, which belongs to the run (`MCP/workflow-dag.json` `returns`). | The file appears in the Deal's documents. Downloaded in the UI, its SHA-256 equals the one computed in the MetaFlow. | Retry with `encrypt_content/1` → `write_to_file/1` → `upload_to_s3/1` → `make_attachments_map/1`. Encrypt first; `make_attachments_map/1` needs the `iv` that `encrypt_content/1` returns (`MCP/file-handling.json`). Then **F5**. |
| **S6 Queries** | A buyer raises a query on a loan; `da_originator` can reply. Whether the originator can **close** it. Statuses: `Open`, `InProgress`, `Request Review`, `Closed` (`KB/sources/odyssey/master_schema.json` `queries.status`). | One loan, in the UI. | Reply works. Record whether close is possible: `["queries","write"]` is the only query grant in any precedent. | If the originator can close queries, MF3's open-query gate is advisory. The maker reopens any query the originator closed. This is a recorded control. |

---

## 5. UDC

**Contracts:** `MCP/spec-udc.json` (`syntax.task_config`, `syntax.udf_field`, `possible_values.udf_types`, `application_listing_behavior`), `MCP/format-udc.json`, `MCP/examples-udc.json`. Patterns AP-UDF-001, AP-UDF-002, AP-UDL-001.

**UDF types:** `number, textarea, boolean, text, date, time, datetime, options`.
- Options syntax: `"options" => [...]`, plus `"many" => true` for multi-select (example `udc-application-fields`).
- The only optional keys are `label`, `options`, `prompt` and `many`. There is no masking, toggle type or file type.

### 5.1 DA Deal stages (exact strings, in order)

1. `Deal Setup`
2. `Originator Review`
3. `Pool Intake`
4. `Screening and Shortlist`
5. `Document Collection`
6. `Review and Final Approval`
7. `Agreement`
8. `Disbursal`
9. `LMS Handoff`

### 5.2 DA Deal tasks

**Row shape:** `[order, stub, name, description, group, assignments, actions, dependencies, deadline]`. The deadline is optional; 8, 9 or 10 items are valid.
- `dependencies` is `[]` in every row.
- A stub ending `**` marks a mandatory task; the runtime strips the `**`.
- Precedents:
  - maker plus checker row: `DC/corporate_banking/company_udc.exs` l.4100;
  - encoded actions: `DC/B SBL/udc.exs` l.15338;
  - encoding: `ast |> Macro.to_string() |> Base.encode64()` (`DC/B SBL/udc.exs` l.724).

| Stage | Row (exact) |
|---|---|
| Deal Setup | `[1, "policy_limits**", "Set policy limits", "Bank maker enters the deal terms and the originator and loan limits; bank checker approves.", "data_capture", ["maker:role:da_buyer_maker","checker:role:da_buyer_checker"], [["Policy limits", policy_limits_encoded]], [], "1d"]` |
| Deal Setup | `[2, "originator_information**", "Originator information", "Originator enters its eight figures and attaches 3-year financials, directors' KYC, GST and MIS.", "data_capture", ["maker:role:da_originator"], [["Originator", originator_company_encoded]], [], "3d"]` |
| Originator Review | `[1, "originator_review**", "Review originator", "Bank maker reviews O1–O8; raises a rating deviation if unrated; bank checker approves.", "assessment", ["maker:role:da_buyer_maker","checker:role:da_buyer_checker"], [["Raise rating deviation", deviation_raise_encoded]], [], "2d"]` |
| Pool Intake | `[1, "pool_tape_upload", "Upload pool tape", "Run your originator's 'MF1 DA Tape Intake' from MetaFlows with the pool CSV and its declared totals.", "data_capture", ["maker:role:da_originator"], [], [], "2d"]` |
| Document Collection | `[1, "loan_documents_upload", "Upload loan documents", "Run your originator's 'MF2 DA Document Intake' with ZIP files, one folder per Loan ID.", "data_capture", ["maker:role:da_originator"], [], [], "5d"]` |
| Agreement | `[1, "da_agreement_executed**", "DA agreement executed", "Bank ops records the executed DA agreement and the originator's accounting basis; bank checker approves.", "documentation", ["maker:role:da_buyer_ops","checker:role:da_buyer_checker"], [["Agreement and accounting basis", agreement_encoded]], [], "3d"]` |
| Disbursal | `[1, "consideration_payment**", "Pay consideration and record UTR", "Bank ops records the payment and UTR; bank checker approves.", "documentation", ["maker:role:da_buyer_ops","checker:role:da_buyer_checker"], [["Payment", payment_encoded]], [], "1d"]` |
| LMS Handoff | `[1, "lms_handoff**", "Load pool into LMS/CBS", "Bank ops downloads the LMS export from Documents, loads it into the LMS/CBS and records what was loaded; bank checker approves.", "documentation", ["maker:role:da_buyer_ops","checker:role:da_buyer_checker"], [["LMS handoff", lms_handoff_encoded]], [], "2d"]` |
| LMS Handoff | `[2, "deal_pack_export", "Export deal pack", "Download the deal ZIP pack.", "documentation", ["maker:role:da_auditor"], [["Download deal pack", zip_export_encoded]], []]` |

**Tasks created at runtime** (not in the UDC):
- by MF3: `shortlist_approval_<code>` and `final_approval_<code>`;
- by E1: `rating_deviation_<deviation id>`.

**Auditor export on the Deal.** The auditor exports the Deal only through `deal_pack_export` (stage `LMS Handoff`). The `EXPORT` grant on the Deal gates a button only where a summary row renders one, and no Deal action does; it is kept for consistency.

### 5.3 DA Pool Loan

- **Stage:** exactly one, `Pool`.
- **Tasks:** none.
- **Loan export:** add one stage action on `Pool` whose summary row is `["Export Full Application", "Full application export", ["badge-info", "Action"], ["form", "Full Application Download", full_application_export_encoded], "Export"]`. The precedent summary row is `DC/B SBL/actions/bre.exs` l.3373. The action is named "Loan Export". The grant alone may not gate the button:
  - the B SBL precedent checks permission **inside the form**: `has_full_export_permission = "Full Application Export" in act_permissions` (`DC/B SBL/actions/bre.exs` l.736–742), otherwise it renders "No permission" (l.921–926);
  - so build `full_application_export_ast` as `quote do fn application, user -> … end end`:
    - copy B SBL l.736–741 (the role and stage permission lookup; l.735 is the `fn` header you are already writing);
    - then `if "Export Full Application" in act_permissions`, return the body of the corporate export AST (`DC/corporate_banking/company_udc.exs` l.4028–4057);
    - otherwise return B SBL l.922–927 (the "No permission" block);
    - encode with `Macro.to_string() |> Base.encode64()` as `full_application_export_encoded`.
    An encoded string can't be wrapped; this has to be done at the AST level;
  - emit the row with `summary(...)` as at l.3382; the exact `summary/4` arguments are PROVE.

  This is PROVE (P-14), and P-14 also checks that a `da_originator` user **cannot** export. If it fails, there is no per-loan ZIP, which is recorded. `da_auditor` holds the grant (§6.3). A per-loan export task would create 1,000 auditor tasks, so it is not used.

### 5.4 Fields

UDF sections are keyed by section (AP-UDF-002). Form-scoped sections follow the gold `psl_declaration` pattern:
- the UDFs sit under their own section key (`DC/gold_loans/udc.exs` l.14389);
- a form shows only that section (l.725–815);
- the values are stored in `application.udfd`.

**UDF names must be unique across all sections.** Section keys only group fields in the UDC; every value is stored **flat** as `application.udfd[<name>]` (`MCP/spec-udc.json` `udf_field.value_storage`; gold l.758–759). The Dash UDC test must prove that saving a scoped form leaves other udfd keys intact, e.g. the MetaFlow-written `lms_export_rows`. For every field below, give the stated `label`.

**DA Deal: section `"da_policy_limits"`** (form `policy_limits_encoded`)

| name | type | label | notes |
|---|---|---|---|
| `deal_code` | text | Deal code | must equal `lender_unique_id` |
| `cut_off_date` | date | Cut-off date | |
| `assigned_share_pct` | number | Bank share % | 90 in the demo |
| `dd_route` | options `["All loans loan-level","One-third loan-level"]` | Due-diligence route | |
| `lim_min_years_operation` | number | Min years of operation | 3 |
| `lim_min_net_worth_cr` | number | Min net worth (₹ Cr) | 10 |
| `lim_min_crar_pct` | number | Min CRAR % | 15 |
| `lim_max_gnpa_pct` | number | Max GNPA % | 5 |
| `lim_max_par30_pct` | number | Max PAR30 % | 8 |
| `lim_min_collection_eff_pct` | number | Min collection efficiency % | 95 |
| `lim_profitable_years` | number | Profitable years required | 2 |
| `lim_min_mob_months` | number | Min months on book | 6 |
| `lim_max_overdue_rs` | number | Max overdue at cut-off (₹) | 0 |
| `lim_max_dpd_history` | number | Max days past due in history | 15 (Q2) |
| `lim_max_bounces_12m` | number | Max bounces in 12 months | 2 |
| `lim_min_bureau_score` | number | Min bureau score | 650 sample (Q9) |
| `lim_max_ltv_pct` | number | Max LTV % | 75 sample (Q9) |

**DA Deal: section `"da_agreement"`** (form `agreement_encoded`)

| name | type | label |
|---|---|---|
| `agreement_amount_rs` | number | Agreement amount (₹) |
| `agreement_execution_date` | date | Execution date |
| `stamp_reference` | text | Stamp reference |
| `day_count_basis` | options `["Act/Act","Act/365","30/360"]` | Day-count basis |
| `appropriation_order` | options `["PIC","IPC","CIP"]` | Appropriation order |
| `charges_split_note` | textarea | Charges split |

**DA Deal: section `"da_lms_handoff"`** (form `lms_handoff_encoded`)

| name | type | label |
|---|---|---|
| `lms_batch_reference` | text | LMS batch reference |
| `lms_rows_loaded` | number | Rows loaded in LMS |
| `lms_pos_loaded_rs` | number | POS loaded in LMS (₹) |
| `lms_load_date` | date | LMS load date |

**DA Deal: section `"da_system"`** (written only by MetaFlows; **no form uses this section**). Where a row lists several names, define each as its own UDF of the stated type; `label` = name unless one is given.

| name | type | label |
|---|---|---|
| `pool_rows_declared`, `pool_pos_declared_rs` | number | Declared rows / POS (₹) |
| `shortlist_preview_code`, `final_preview_code` | text | Preview code |
| `shortlist_preview_count` | number | shortlist_preview_count |
| `final_preview_count` | number | final_preview_count |
| `shortlist_preview_pos_paise` | number | shortlist_preview_pos_paise |
| `final_preview_pos_paise` | number | final_preview_pos_paise |
| `selected_count` | number | Selected loans |
| `selected_pos_paise`, `consideration_paise` | number | Selected POS / consideration (paise) |
| `retained_pct` | number | Originator retained % |
| `lms_export_rows`, `lms_export_version` | number | Export rows / version |
| `lms_export_pos_paise` | number | Export POS (paise) |
| `lms_export_sha256` | text | Export SHA-256 |
| `mf_run_lock` | text | Active MetaFlow run |
| `loan_keys` | textarea | Loan keys created for this deal, newline-separated (written by MF1) |

The Dash UDC test must prove that no default form shows `da_system`.

**DA Deal: `disbursal_details` entity** (UDF section key `disbursal_details`, as at `DC/Muthoot HF/udc.exs` l.15575; the database table is `disbursals_details`)
- Core fields: `disbursal_amount` (Money), `disbursal_date` (date).
- UDFs:
  - `UTR Number*`: text. This exact **name** is the storage key (Muthoot l.15576).
  - `debit_account_last4`: text, label "Debit account (last 4)". Enter the last 4 digits only.

**DA Deal: `companies` entity** (UDF section key `companies`, PRECEDENT `DC/corporate_banking/company_udc.exs` l.4278). One row is the originator.
- Core fields: `name`, `registration_date`.
- Directors' KYC, 3-year financials, GST and MIS are **attachments** on this row. Structured `ownership_info` and `company_kyc_info` forms are not used.

| name | type | label |
|---|---|---|
| `years_of_operation` | number | Years of operation |
| `net_worth_cr` | number | Net worth (₹ Cr) |
| `crar_pct` | number | CRAR % |
| `gnpa_pct` | number | Gross NPA % |
| `par30_pct` | number | PAR30 % |
| `collection_efficiency_pct` | number | Collection efficiency % |
| `pat_fy_minus_1_cr` | number | PAT last FY (₹ Cr) |
| `pat_fy_minus_2_cr` | number | PAT FY before (₹ Cr) |
| `credit_rating_status` | options `["Rated","Unrated"]` | Rated? |
| `credit_rating` | text | Rating |
| `rating_agency` | text | Rating agency |

**DA Pool Loan: from the tape (MF1 template).**
- CSV line numbers below refer to `DC/meta-flows/csv_application_creation/demo_v2_test_secured_bulk_application_creation.exs`.
- `[0]` means the first item of a has_many list; handle nil and empty values (KF-001/005/007, KF-015).

| CSV header (exact) | Target | Type | Basis |
|---|---|---|---|
| `loan_id` | `lender_unique_id` = `"<ORIG>-<seq>-" <> loan_id`; udfd `orig_loan_id` | text | PRECEDENT (l.12) |
| `borrower_name` | `primary_borrower` (l.15); `sole_proprietorships[0].name` (l.44) | text | PRECEDENT |
| `sanctioned_amount` | `sanction_details.loan_amount` (l.37) | ₹ string into Money; unit proved in S3 | PRECEDENT |
| `roi_pct` | `sanction_details.rate_of_interest` (l.38) | float | PRECEDENT |
| `tenure_months` | `sanction_details.tenure` (l.39) plus `"tenure_type": "Months"` | integer | PRECEDENT; `tenure_type` DOCUMENTED (`master_schema.json`) |
| `emi` | `sanction_details.installment` (l.40) | ₹ into Money | PRECEDENT |
| `secured` | `sanction_details.secured` | `true`/`false` | DOCUMENTED |
| `loan_type` | `sanction_details.loan_type`, one of `Home`, `LAP`, `BL`, `PL` (`master_schema.json`); anything else → blank + integrity issue | options | DOCUMENTED |
| `disbursal_date` | `disbursal_details[0].disbursal_date` | date | PROVE (S3c) |
| `pos_at_cutoff` | `disbursal_details[0].principal_outstanding` | ₹ into Money | PROVE (S3c) |
| `collateral_value` | `property_info[0].final_collateral_value` | ₹ into Money | PROVE (S3c) |
| `state`, `district`, `pincode` | `sole_proprietorships[0].current_address.{state,district,pincode}` (l.60–64) | text, text, integer | PRECEDENT (template only; not in `master_schema.json`) |
| `bureau_name`, `bureau_score` | `sole_proprietorships[0].sole_proprietorship_credit_info[0].credit_bureau / credit_score` (l.92–93) | `credit_bureau` is **options**: MF1 maps the input to exactly `CIBIL`, `Equifax`, `CRIF` or `Experian` (`master_schema.json`), else blank + integrity issue. `credit_score` is integer. | PRECEDENT |
| `overdue_at_cutoff`, `max_dpd_since_inception`, `bounces_last_12m` | loan udfd (section `"da_tape"`; for every `da_tape` field, `label` = name) | number | PRECEDENT for writing udfd from the template (l.18–24); these fields are program-specific |
| `collection_mode` | udfd (`"da_tape"`) | options `["NACH","Cheque","Cash"]` | as above |
| `first_repayment_date`, `cersai_registration_date`, `next_due_date` | udfd (`"da_tape"`) | date | as above |
| `repayment_frequency` | udfd (`"da_tape"`) | options `["Monthly","Quarterly","Bullet"]` | as above |

**DA Pool Loan: section `"da_system"`** (MetaFlow-written; no form; for every field, `label` = name)

| name | type |
|---|---|
| `deal_code`, `orig_loan_id` | text |
| `cut_off_date` | date |
| `assigned_share_pct` | number |
| `lim_*` (each limit applied, copied from the Deal) | number |
| `mob_months`, `ltv_pct` | number |
| `integrity_issues`, `failed_rules`, `fail_reasons` | textarea |
| `replaces`, `superseded_by` | text |
| `proposed_mode`, `proposed_decision`, `proposed_code` | text |
| `proposed_reason` | textarea |
| `decision_batch` | text |
| `decision_reason` | textarea |
| `bank_share_paise`, `consideration_paise` | number |

**Rebuilding the template.** Rebuild both templates (application and payload) from the precedent, keeping **only** these lines:
- the §5.4 mappings;
- `product_id` (l.11, a literal);
- `status` (l.13, as `@input.(["computed","status"])`);
- `priority` (l.14);
- `branch_name` (l.17, the literal originator code);
- from `current_address`, only l.60 and l.62–64.

Delete every other line, and set `required_columns` (l.174–183) to the §5.4 headers.
- Keep every kept object's opening and closing braces and brackets (e.g. l.42–43, l.71, l.168–169).
- Remove the trailing comma after the last kept key in each object.
- Set l.194 (the run links' `product_id`) to the same literal.
- S3 renders one row and parses the JSON.

**Never map from the tape.** In particular, **delete**:
- l.16 `primary_borrower_phone_number`;
- l.48 `mobile_number`;
- l.49 `email`;
- l.55 udfd `pan`;
- l.78–89, the whole `sole_proprietorship_kyc_info` block (it carries PAN at l.81 and l.86).

Also delete:
- l.53 and l.61 (address);
- l.65–70 (residence attributes);
- l.72–77 (`permanent_address`).

### 5.5 UDL (one `udl` map per product; `validate_udc.py` rejects a duplicate assignment)

- **`"application"`:**

  ```elixir
  DashWeb.ProductApplicationLive.Utils.default_layout()
  |> Enum.map(fn
    ["status", l, _] -> ["status", l, ["options", <values>]]
    x -> x
  end)
  ```

  PRECEDENT `DC/B SBL/udc.exs` l.16149–16155.
  - DA Pool Loan `<values>`: `["Eligible","Not eligible","Data missing","Shortlisted","Selected","Not selected","Assigned"]`
  - DA Deal `<values>`: `["Active","Completed","Cancelled"]`
- **`"application_listing"`:** the same status options. DOCUMENTED (`MCP/examples-udc.json` id `udc-application-listing`); no production use. Verify the list filter in the Dash UDC test.
- **`"query"`:** `DashWeb.QueryLive.Utils.default_layout() ++ [["notification_group","Notification Group",["options",["[Originator Y] Ops","[Lender X] Credit","[Lender X] Ops"]]]]`. PRECEDENT `DC/B SBL/udc.exs` l.16157–16159, registered at l.16235.
- **Native list filters** are limited to `lender_unique_id, primary_borrower, branch_name, completed_stage, current_stage, status, priority`, and `current_stage` has no filter (`MCP/spec-udc.json` `application_listing_behavior`).

### 5.6 Forms (copy these precedents; change only what is listed)

| Form | Copy | Change |
|---|---|---|
| `policy_limits_encoded`, `agreement_encoded`, `lms_handoff_encoded` | `DC/gold_loans/udc.exs` l.724–815 (`psl_declaration`: `DashWeb.ProductApplicationLive.FormComponent`, own `layout_key`, layout `[["udfd","udf","udf"],["attachments","Attachments","files"]]`) | 1. Set `layout_key` and section to `"da_policy_limits"`, `"da_agreement"` or `"da_lms_handoff"`.<br>2. Titles: "Policy limits", "Agreement and accounting basis", "LMS handoff". `inner_id` = `"<section>-" <> to_string(application.id)`. At l.801–802, block id = the section key and block title = the form title.<br>3. Delete the "PSL Status" summary column (l.755–761).<br>4. Text at l.806: "Bank maker enters these values; bank checker approves the task." For the agreement form: "Bank ops enters the agreement and accounting basis and attaches the executed agreement; bank checker approves." For the LMS handoff form: "Bank ops records what was loaded into the LMS/CBS; bank checker approves."<br>5. Keep the attachments row on `agreement_encoded` only (the executed agreement).<br>The write permission is `FORM_W` from S0. |
| `originator_company_encoded` | `DC/corporate_banking/company_udc.exs` l.83–203 (`DashWeb.Company.CompanyLive.FormComponent`, `layout_key: "companies"`). The closer precedent for passing UDFs is `DC/ardent_ubl/UBL_udc.exs` l.300–307 (`udf:` in `module_assigns`). | 1. Set the layout to `[["name","Name","string"],["registration_date","Registration date","date"],["udfd","Additional fields","udf"],["attachments","Attachments","files"]]`. The udfd row pattern is gold l.733.<br>2. Pass the companies UDFs through `module_assigns.udf`.<br>3. Do **not** copy UBL's company UDV (l.228–234), which requires `applicant_type`, `mobile_number` and `email`. Those fields are not in this layout.<br>4. Delete the Applicant Type column (corporate l.131–135), the Mobile/Email columns (l.144–153) and the demo banner (l.194).<br>**PROVE** in the Dash UDC test. |
| `deviation_raise_encoded` | `DC/ardent_ubl/UBL_udc.exs` l.18454–18635 (`deviation_entry_ast`: `DashWeb.DeviationsLive.FormComponent`, `layout_key: "deviations"`; task row example l.20608) | 1. Delete the `on_edit` key, so the form only creates new rows.<br>2. Set the layout to `[["comments","Deviation description","text"],["attachments","Attachments","files"]]`.<br>3. Set `deviation_entry_field_names` (l.18455–18460) to `[:comments]`.<br>4. In the UDV, after the existing reduce, `Ecto.Changeset.put_change` these values. `:level` must be exactly `"L1 – AGM"` (with an en dash, as in the decision form's options at `deviations_handling_event.exs` l.143), so the checker's form keeps it.<br>• `:review_status` → `"Pending"`<br>• `:level` → `"L1 – AGM"`<br>• `:type` → `"Originator rating"`<br>• `:reason` → `"Unrated originator"`<br>Also rename `_user` to `user` in `fn application, _user` (l.18479), and merge `"raised_by" => to_string(user.id)` into the udfd map built at l.18502–18504.<br>5. Keep the `udfd` `"scope" => "general"` change at l.18502–18504.<br>6. Set `deviation_entry_udf_defs` (l.18462–18476) to `[%{"name" => "comments", "type" => "text"}]`. The precedent declares `level` with hyphen options ("L1 - AGM"), which would conflict with the en-dash value.<br>7. Replace the UBL-specific texts: l.18621 → "Raise one deviation for an unrated originator. The bank checker decides it."; l.18625 → "Use New to add the deviation and attach evidence."<br>8. Delete the Type, Related and Level display columns.<br>UDV behaviour is PROVE (P-13). |
| Deviation **decision** form (checker) | Generated inside event E1, from `DC/ardent_ubl/events/deviations_handling_event.exs` l.115–388 | 1. Copy the range whole, so the escapes and option lists (l.115–146) come with it.<br>2. **Delete `on_new`** (l.349–358), so the checker cannot create a new deviation. No precedent table form omits `on_new`, so this is PROVE (P-13).<br>3. Change routing only as in §7.2. |
| `payment_encoded` | `DC/Muthoot HF/udc.exs` l.12903–13075 | 1. l.12912–12916: `validate_required(changeset, [:disbursal_date, :disbursal_amount], message: "This field is required!")`.<br>2. Replace l.12920–12926 (l.12926 is the reduce's closing `end)`) with `Enum.reduce(udf_required_fields, cs, fn field_name, acc -> if Map.get(udfd, field_name) in [nil, "", []], do: Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required"), else: acc end)`. The precedent uses `Map.fetch`, which lets a missing key pass.<br>3. `udf_required_fields = ["UTR Number*"]`. It must not be empty (KF-023).<br>4. The UDF defs are `[%{"name" => "UTR Number*", "type" => "text"}, %{"name" => "debit_account_last4", "type" => "text", "label" => "Debit account (last 4)"}]`, passed through `module_assigns.udf` and the layout row `["udfd", l, ["map", disbursal_udf_map]]`, as the precedent does.<br>5. At l.12973, set the layout field filter to `["disbursal_date","disbursal_amount","udfd","attachments"]`.<br>6. At l.13018, use `AttachmentHelpers.column("disbursal_details")`.<br>7. At l.12941, build layout rows as `[name, Map.get(defn, "label", name), type]`, so labels render.<br>UDVs have no approved shared pattern (`approved-patterns.md` UDV), so this form is **PROVE** (P-13). |
| `zip_export_encoded` | `DC/corporate_banking/company_udc.exs` l.4028–4057 (task row l.4168). It is `fn application, user`, rendering `live_component` `DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent` with `export_documents_config: Dash.Automation.Helpers.DocumentExportHelper.export_documents_config(application, user, [])`. | None. Optional nil fallback as in `DC/Muthoot HF/bre.exs` l.1719–1730. PRECEDENT. |

### 5.7 Creating a Deal

`da_buyer_maker` uses the native **Create Application** on DA Deal (`CREATE` grant, §6.2) and sets:

| Field | Value |
|---|---|
| `lender_unique_id` | `DA-<ORIG>-<seq>`, where seq = the highest existing seq for that originator + 1, as 3 digits |
| `branch_name` | `<ORIG>` |
| `primary_borrower` | the originator's legal name |
| `status` | `Active` |

Then, in `policy_limits`, the maker types the same code into `deal_code`. MF1 refuses a Deal where they differ, or where the previous seq does not exist (§7.4).

Which of these fields the native create form shows is **PROVE** in the Dash UDC test. If a field can't be set at creation, the instance admin sets it, and that step is recorded.

`status` changes from `Active` to `Completed` or `Cancelled` are made by the **instance admin**; no DA role writes Deal status.

---

## 6. RBAC

### 6.1 Shape

A role file looks like this:

```elixir
permissions = %{<exact stage> => %{"actions" => [...], "summary" => [...], "application" => [...]}, ...}
```

- Contract: `MCP/spec-role.json` `syntax.permissions`; example in `MCP/format-role.json`.
- **Every stage of the product must be a key.**
- **How production builds it.** Production files define one role map, then key it by every stage, reusing the same map (`DC/gold_loans/rbac/maker_role.exs`: map at l.1 onward, stage keys at the end of the file).
- **Per-stage maps are untested.** This plan uses **different maps per stage** (Variant A). That is valid syntax but has no production precedent, so S0 tests it.
- **Role names come from the file name.** Dash uses the file name minus `.exs` as the role name (`DC/ardent_ubl/rbacs/ubl_maker.exs` l.2–5).
  - Name each file exactly `<role>.exs`, e.g. `da_buyer_maker.exs`, or pass that exact name to `put_role`.
  - A name like `rbac_da_buyer_maker` would break `maker:role:da_buyer_maker`.
  - For the validator only, copy the files to `config/rbac_<role>.exs` (§0.12).

### 6.2 Building blocks (exact strings, with precedents)

**Strings in `"actions"`:** (In these tables, `\|` inside code means a plain `|`. The real string is `ASSIGN_TASK|<stage>|maker`.)

| Block | Exact string(s) | Precedent |
|---|---|---|
| `STAGES` | all 9 Deal stage names (§5.1), or `"Pool"` for the loan product | every precedent role lists all stage names in `"actions"`, e.g. `DC/ardent_ubl/rbacs/ubl_checker.exs` l.10–15 |
| `ASSIGN(stage, side)` | `"ASSIGN_TASK\|<stage>\|maker"` or `"ASSIGN_TASK\|<stage>\|checker"`; or `"TASK_MANAGER"` if S1 shows that is what works | `MCP/spec-role.json` `task_assignment` (DOCUMENTED); `DC/gold_loans/rbac/task_manager_role.exs` l.20 |
| `CREATE` | `"Create Application"` | `DC/ardent_ubl/rbacs/ubl_maker.exs` l.9 |
| `COPY` | `"Copy Application"` | gold `maker_role.exs` l.15 |
| `AUDIT` | `"audit_logs_download"` | gold `maker_role.exs` l.14 |
| `EXPORT` | `"Export Full Application"` | `DC/ardent_ubl/rbacs/ubl_maker.exs` l.40–41 |

**Entries in `"application"`:**

| Block | Exact entry | Precedent |
|---|---|---|
| `TASKS(groups)` | `["tasks","write",[[g,"write"] for each group]]`, where the groups are `data_capture`, `assessment`, `documentation` | gold `maker_role.exs` l.228–238 |
| `CHECKS` | `["automated_checks","read"]` and `["summary","read"]` | gold `maker_role.exs` l.239–240 |
| `QUERIES` | `["queries","write"]` | gold `maker_role.exs` l.241 |
| `COMPANIES_W` | the companies write tree | gold `maker_role.exs` l.57–89 |
| `DISB_W` | `["disbursal_details","write"]` | gold `maker_role.exs` l.226 |
| `DEV_W` | `["deviations","write"]` | `DC/ardent_ubl/rbacs/ubl_maker.exs` l.206 |
| `READ` | the read-only entry S0 proves (`"read"` in the MCP shape) | `MCP/examples-role.json` `role-read-only`; S0 |
| `FORM_W(section)` | the entry S0 Role C proves lets a scoped `psl_declaration`-style form save. It is probably the same entry for every section; the scoping comes from **which stage maps include it**, not from the section name. | S0 |

`"summary" => ["read"]` sits at the top level of every stage map (MCP shape).

### 6.3 Variant A: used when S0 proves both read-only access and the scoped-form write

**DA Deal.**
- Every role's `"actions"` starts with `STAGES`. In addition:

  | Role | Extra `"actions"` |
  |---|---|
  | `da_buyer_maker` | `CREATE`, `COPY`, the `ASSIGN` grants below |
  | `da_auditor` | `AUDIT`, `EXPORT` |
  | all other roles | their `ASSIGN` grants |

- Every `"application"` list also contains `READ`, `CHECKS` and `QUERIES`.

The table gives the **additional** `"application"` entries and `ASSIGN` grants for each stage:

| Stage | da_originator | da_buyer_maker | da_buyer_checker | da_buyer_ops | da_auditor |
|---|---|---|---|---|---|
| Deal Setup | `COMPANIES_W`; `TASKS(data_capture)`; `ASSIGN(Deal Setup, maker)` | `FORM_W("da_policy_limits")`; `TASKS(data_capture)`; `ASSIGN(Deal Setup, maker)` | `TASKS(data_capture)`; `ASSIGN(Deal Setup, checker)` | — | — |
| Originator Review | — | `DEV_W`; `TASKS(assessment)`; `ASSIGN(Originator Review, maker)` | `DEV_W`; `TASKS(assessment, documentation)`; `ASSIGN(Originator Review, checker)`; `ASSIGN(Originator Review, maker)` (E1 task) | — | — |
| Pool Intake | `TASKS(data_capture)`; `ASSIGN(Pool Intake, maker)` | — | — | — | — |
| Screening and Shortlist | — | `TASKS(assessment)`; `ASSIGN(Screening and Shortlist, maker)` | `TASKS(assessment)`; `ASSIGN(Screening and Shortlist, checker)` | — | — |
| Document Collection | `TASKS(data_capture)`; `ASSIGN(Document Collection, maker)` | — | — | — | — |
| Review and Final Approval | — | `TASKS(assessment)`; `ASSIGN(Review and Final Approval, maker)` | `TASKS(assessment)`; `ASSIGN(Review and Final Approval, checker)` | — | — |
| Agreement | — | — | `TASKS(documentation)`; `ASSIGN(Agreement, checker)` | `FORM_W("da_agreement")`; `TASKS(documentation)`; `ASSIGN(Agreement, maker)` | — |
| Disbursal | — | — | `TASKS(documentation)`; `ASSIGN(Disbursal, checker)` | `DISB_W`; `TASKS(documentation)`; `ASSIGN(Disbursal, maker)` | — |
| LMS Handoff | — | — | `TASKS(documentation)`; `ASSIGN(LMS Handoff, checker)` | `FORM_W("da_lms_handoff")`; `TASKS(documentation)`; `ASSIGN(LMS Handoff, maker)` | `TASKS(documentation)`; `ASSIGN(LMS Handoff, maker)` (`deal_pack_export`) |

**DA Pool Loan** (one stage, `Pool`):
- Every role gets `"actions" => ["Pool"]` plus the extras below, and `"application" => [READ, CHECKS, QUERIES]`.
- `da_auditor` also gets `AUDIT` and `EXPORT` in `"actions"`.
- No role gets an application-data write entry (`QUERIES` excepted). Only MetaFlows change loan data.

### 6.4 Variant B (fallback F0): used when S0 shows read-only or scoped-form write is impossible

**Bank roles** (`da_buyer_maker`, `da_buyer_checker`, `da_buyer_ops`):
- `"application"`: copy the full application tree from `DC/gold_loans/rbac/maker_role.exs` l.22–242, with the DA task groups in `TASKS`.
- `"actions"`: `STAGES`, plus each role's Variant A action extras.
- Use the **same map for every stage**, as production does.
- Control comes only from:
  - the UDC task assignments;
  - the task forms (§5.6);
  - the stage gates in MF3 and in the checks (§7.1).

**`da_originator`:**
- If S0 shows that an **omitted** application entry denies access: `"application" => [COMPANIES_W, TASKS(data_capture), QUERIES]` in every Deal stage, and `[QUERIES]` on `Pool`.
- Otherwise the originator gets no DA role. [Lender X] `da_buyer_ops` users run the originator's uploads (MF1, MF2, the originator form) on its behalf for the demo.

**`da_auditor`:** as in Variant A if `READ` works. Otherwise the auditor gets no role and receives exported ZIPs from `da_buyer_ops`.

Record the accepted risk in STATUS.

### 6.5 Stage movement

- Every role holds `STAGES`, so any role may be able to move the Deal. S0 records **which grant actually permits stage movement**.
- **System control, regardless of S0:**
  - the **Agreement Check** (§7.1) fails unless `selected_count > 0` and the task `final_approval_<final_preview_code>` is checked;
  - MF3's stage gates refuse to act on a Deal in the wrong stage.
- Moving past an approval without it therefore produces a failed check and blocks MF3.

### 6.6 Users and admin setup (admin UI, not MCP)

- **Branches.** Set `dash_product_branches` so each originator's users see only their own branch. The value format, and the fact that it filters on `branch_name`, are PROVE (P-11).
- **Dashboards.** `dashboard_access_list` is a per-user field (`users.dashboard_access_list`), not a role setting. Set it on each bank and auditor user to the DA dashboard IDs, and leave originator users without them. The value format is PROVE (P-11).
- **MetaFlow run roles.** Bind them through `metaflow_user_roles`.
- **Mannjal admin.** It has no role map on either DA product.

---

## 7. Logic

### 7.1 Deal actions (S2)

**Writing a check:**
- Form: `info = check(info, title, :passed | :failed | :warning, required: true, failure_reason: r, next_step: n)` (`MCP/spec-action.json` `syntax.check`).
- `failure_reason` and `next_step` come from the `func_check` precedent. If S2 shows they don't render with `check`, copy `DC/Muthoot HF/bre1.exs` l.30–60 (`details` plus `func_check`), and map `:warning` to `"warning"`. The precedent maps every non-failed status to "passed".

**Binding and reading:**
- Bind each action with `when` = the exact stage name (S2).
- Read UDFs with AP-UDF-READ-001 and AP-MAP-001.
- Read Money with the helper in `DC/Muthoot HF/udc.exs` l.10036–10046: an integer is divided by 100; a float is used as is. The helper returns **rupees**.
- Convert rupees to paise as `paise = round(money_to_rupees(m) * 100)`.
- `paid_paise` = the paise of the **single** `disbursal_details` row; refuse if there isn't exactly one row.
- `pos_paise_i` = the paise of `principal_outstanding`, or of the `da_tape` udfd value under F3c.
- `agreement_amount_rs` is a number UDF in rupees: × 100 for paise.
- Every comparison is made in paise.
- Check titles are exact and stable, so reruns refresh rather than duplicate: `"O1"` … `"O8"`, `"Agreement Check"`, `"Disbursal Reconciliation"`, `"LMS Handoff Check"`.

| Action | Stage | Checks |
|---|---|---|
| Originator Limits | `Originator Review` | O1 `companies[0].udfd["years_of_operation"] ≥ lim_min_years_operation` · O2 net worth · O3 CRAR · O4 GNPA ≤ · O5 PAR30 ≤ · O6 collection efficiency · O7 both PAT > 0 · O8 Rated, or a `deviations` row with `reason == "Unrated originator"` and `review_status == "Approved"` **and** its task `rating_deviation_<id>` in `Originator Review` has `maker_status == "done"` with `to_string(maker_id) != udfd["raised_by"]` of that deviation. A missing `raised_by` makes O8 `:failed`. The maker holds a deviations write, so a direct edit alone must not pass O8. Otherwise O8 is `:failed`, with next step "Raise rating deviation". A missing input gives `:warning` "Data missing: <field>". Summary: a table of rule, limit, value and result. |
| Pool Summary | `Screening and Shortlist`, `Review and Final Approval` (one `put_action` per stage, same script) | Informational. In Screening it shows the shortlist preview code, count and POS (paise ÷ 100); in Review, the final ones. |
| Agreement Check | `Agreement` | `agreement_amount_rs` × 100 = `consideration_paise` ± 100; **and** `selected_count > 0`; **and** the task `final_approval_<final_preview_code>` in `Review and Final Approval` is checked. This stage-gate control (§6.5) stops a Deal moved past approval. |
| Disbursal Reconciliation | `Disbursal` | `disbursal_amount` (paise) = `consideration_paise` ± 100; `agreement_amount_rs` × 100 = the same ± 100; `UTR Number*` present |
| LMS Handoff Check | `LMS Handoff` | `lms_export_rows` > 0; `lms_rows_loaded == lms_export_rows`; `lms_pos_loaded_rs` × 100 = `lms_export_pos_paise` ± 100 |

### 7.2 Event E1: rating deviation (PRECEDENT `DC/ardent_ubl/events/deviations_handling_event.exs`)

**Registration.** Two `put_event` records with the same script, one for `DEVIATIONS_CREATED` and one for `DEVIATIONS_UPDATED`.
- These names come only from the precedent's comment at l.1–3. Event names are product-specific (`MCP/format-event.json`), so confirm them on the DA Deal product in P-07b.

**Changes to the precedent:**
1. **Routing.** Replace l.38–54 with `maker_role_for_level = if is_nil(level) or level == "", do: nil, else: "maker:role:da_buyer_checker"`. This keeps the level guard, which the precedent enforces through `is_nil(maker_role_for_level)` at l.84.
2. **Guards.** Keep `already_resolved` (l.56–57), the scope guard (defined l.59–71) and the combined guard at l.84.
3. **Stage.** Replace `stage_name = "Credit Decisioning"` at **l.73** with `"Originator Review"`.
4. **Stub and dedupe.** The stub `"rating_deviation_#{deviation_id_str}"` replaces l.104. Dedupe stays at l.106–112.
5. **Decision form.** Copy l.115–388, changing only the deletion of `on_new` (l.349–358, §5.6). It covers the escapes, option lists, AST and encoding; l.141–385 alone breaks.
6. **Task creation.** Use the call at l.403–408, `create_task_from_config(task_config, application, stage_name, force_task_origin: :events)`, with the **10-item** config (precedent l.390–401):
   `[9999, stub, "Approve rating deviation", "Bank checker decides the originator rating deviation.", "documentation", ["maker:role:da_buyer_checker"], [["Rating deviation decision", deviation_handling_encoded]], [], "1d", %{task_origin: :events, disable_user_actions: false}]`
   The precedent discards the return value, so S4b records it.
7. **Level.** The raise form stores `"L1 – AGM"` (§5.6), which is one of the decision form's options (l.142–146). P-07b confirms that saving a decision keeps `level` = `"L1 – AGM"`.
8. **Rejected deviation.** A Denied deviation leaves O8 failed. The maker either raises a new deviation with new evidence, or the instance admin sets the Deal to `Cancelled`.

### 7.3 Screening (computed in MF1 row steps; S3b)

**Dates.** Parse strictly as `YYYY-MM-DD`. A date that doesn't parse is an integrity issue (KF-019). Never crash on it.

**Integrity checks:**

| Code | Check | Effect |
|---|---|---|
| I1 | `loan_id` present and unique in the file | the run refuses (in inspect) |
| I2 | not Shortlisted, Selected or Assigned in **any other** deal of this originator. For every other seq of this originator, lower **and** higher, look up `"#{orig}-#{seq}-#{loan_id}"` (non-archived) by `lender_unique_id`. The seq range runs from 001 up to the highest seq with an existing Deal: check `DA-<ORIG>-<seq>` upwards until one is not found. MF3 repeats this immediately before writing statuses in Apply shortlist, Apply final and Assign. | row refused |
| I3 | 0 < `pos_at_cutoff` ≤ `sanctioned_amount` | Data missing |
| I4 | `disbursal_date` ≤ `cut_off_date` | Data missing |
| I5 | `tenure_months` > months on book | Data missing |
| I6 | `state` in the Indian states/UT list | Data missing |
| I7 | all dates parse; `loan_type` and `bureau_name` map to allowed options | Data missing |

**Rules:**

| Code | Rule | Notes |
|---|---|---|
| R1 | MOB (whole months, `disbursal_date` → `cut_off_date`) ≥ `lim_min_mob_months` | |
| R2 | `overdue_at_cutoff` ≤ `lim_max_overdue_rs` | |
| R3 | `max_dpd_since_inception` ≤ `lim_max_dpd_history` | |
| R4 | if `collection_mode` ∈ {NACH, Cheque}: `bounces_last_12m` ≤ `lim_max_bounces_12m` | Cash → passed, with "N/A: cash; R2/R3 cover it" |
| R5 | `bureau_score` ≥ `lim_min_bureau_score` | |
| R6 | if `secured`: `pos_at_cutoff` ÷ `collateral_value` × 100 ≤ `lim_max_ltv_pct` | otherwise N/A |
| D1 | any rule input missing | Data missing |

**Status:**
- any R failed → `Not eligible`;
- else any integrity issue or missing input → `Data missing`;
- else → `Eligible`.

Write `failed_rules` (e.g. `"R3; R5"`) and `fail_reasons` (plain text).

**Escaping (KF-011).** No precedent escapes EEx values, so this is PROVE (S3).
- In the row step, build a map `computed` of **strings only**, keyed by the exact §5.4 CSV header for tape values and by the `da_system` field name for computed values, each value as `v |> to_string() |> Jason.encode!() |> String.slice(1..-2//1)`. `Jason.encode/1` is used in a workflow at Sarvam l.7269; the bang form `Jason.encode!/1` appears in UDCs (`DC/HSBC - Mannjal/Lender Catch-all/udc.exs` l.12042). Use either, handling `{:error, _}` for the non-bang form.
- The same map holds every loan `da_system` value:
  - `deal_code`, `orig_loan_id`, `cut_off_date`, `assigned_share_pct`;
  - each `lim_*`;
  - `mob_months`, `ltv_pct`;
  - `integrity_issues`, `failed_rules`, `fail_reasons`;
  - `status`.
- Call `create_case(row_entry, Map.put(wi, "computed", computed), csv_config)`.
- In the template, print **every** tape-derived string and computed value with `@input.(["computed", "<field>"])`, inside the template's existing quotes. Do not print them with `@column`.
- The key is `"computed"`, not `"deal"`: `"deal"` is MF1's input group, so `Map.put(wi, "deal", …)` would overwrite it.
- The product ID is a literal in the template. The precedent's `@input.(["application","product_id"])` (l.11) does not exist here.

**Correcting a wrong `Not eligible`.** This happens when a tape value was wrong. The fix is an MF3 `include` exception with a reason. Re-runs replace only `Data missing` loans.

### 7.4 MF1 DA Tape Intake – `<ORIG>` (one per originator)

Copy the CSV precedent (steps l.287–358). Use only fully qualified modules:
- `Dash.MetaFlows.Extensions.CSVExtractor.inspect_csv(wi, csv_config, %{run_id: ctx.run_id})`
- `.create_case(row_entry, wi, csv_config)`
- `.summarize_cases(inspect_result, results)`

**Inputs:**
- `[:form, "deal", "Deal", [["deal_code","Deal code","string"],["declared_rows","Declared rows","number"],["declared_pos","Declared total POS (₹)","number"]]]`
- `[:form, "tape", "Tape", [["files","Pool tape CSV","files"]]]`

The two product IDs and the originator code are constants in the source.

**Run roles:** `roles = [["orig_uploader", ["view","create"]], ["buyer_ops", ["view","create","retry"]]]`.

**Refusing a run.** Return `{:failed, %{"reason" => ...}}` (precedent CSV l.326). This ends the run (`MCP/workflow-dag.json` `run_failed`). Every step that others depend on puts `"ok" => true/false` in its result.

**Eligibility.** Write it as `[["load_deal"], fn _wi, sr, _ctx -> get_in(sr, ["load_deal","ok"]) == true end]` (`MCP/workflow-source.json` `callbacks.eligibility`). A failed dependency still satisfies `depends_on`, so eligibility is required.

**Step `load_deal`:**
1. `{:ok, {apps, _}} = Dash.Applications.list_applications(%{filters: [%{field: :lender_unique_id, op: :==, value: deal_code}], page_size: 100})`. This is the precedent shape at `DC/meta-flows/ardent_crm_import_workflow.updated.exs` l.1516–1529, which filters by product in Elixir.
2. Keep the matches with `Enum.filter(&(&1.product_id == deal_product_id and &1.archived == false))`.
3. Refuse the run if any of these is true:
   - the call returns anything other than `{:ok, ...}`;
   - the filtered count is not exactly 1;
   - `branch_name` is not this originator's code;
   - `Dash.Applications.get_current_stage(deal)` (`DC/B SBL/actions/bre.exs` l.738) is neither `Pool Intake` nor `Screening and Shortlist` (the latter is for Data-missing corrections only);
   - the task `Dash.Repo.get_by(Dash.Applications.Task, application_id: deal.id, stage_name: "Deal Setup", stub: "policy_limits")` is missing or not `checked`;
   - the task `originator_review` in `Originator Review` is missing or not `checked`;
   - `udfd["deal_code"] != deal.lender_unique_id`;
   - seq > 001 and `DA-<ORIG>-<seq−1>` does not exist (no gaps).
4. **Run lock** (MF1, MF2 and MF3 use the same rule):
   - `mf_run_lock` holds `"<run_id>|<ISO-8601 UTC>"`;
   - refuse if it holds a different `run_id` set less than the TTL ago. TTL = max(30 minutes, 2 × the 1,000-row run time measured in P-01b). Until P-01b has run, TTL = 30 minutes;
   - treat an older lock as stale: overwrite it and report it in the summary;
   - otherwise set it to this run.

   The final step clears it, and so does every refusal path this run owns. The read-then-write is not atomic; that residual race is recorded.
5. Otherwise return `%{"ok" => true, "deal_id" => ..., "limits" => %{...}, "cut_off_date" => "...", "share" => ...}`.

**Step `inspect_csv`** (eligible if `load_deal` is ok):
- `inspect_csv`, with `csv_config.required_columns` = every CSV header in §5.4;
- check row count = `declared_rows` and Σ `pos_at_cutoff` = `declared_pos` ± 1. For a correction run (Deal in `Screening and Shortlist`), the file contains only the corrected rows and is checked against its own declared totals;
- I1.

**Row steps `create_case_<n>`** (eligible if `inspect_csv` is ok):
1. Run the I2 lookups.
2. Compute I3–I7 and R1–R6.
3. If the key exists **and** its status is `Data missing`:
   - **create the new loan first**, with `replaces` = the old id;
   - only if that succeeds, merge `superseded_by` into the old loan and set it `archived: true` (S4a).
4. If the key exists with any other status, refuse the row. If the lookup errors, refuse the row. Every key lookup in MF1, MF2 and MF3 expects **exactly one** non-archived match. With two or more (possible between create and archive), refuse that loan and report it.
5. Otherwise call `create_case(row_entry, Map.put(wi, "computed", computed), csv_config)` (§7.3). The template prints every computed value and `status` through `@input.(["computed", "<field>"])`.

**Summary.**
- Run `summarize_cases`.
- Merge `pool_rows_declared` and `pool_pos_declared_rs` into the Deal **only when `pool_rows_declared` is still empty**.
- Merge into `loan_keys` the key of **every** row in the file whose non-archived loan now exists with this `deal_code`: created now, corrected now, or refused because it already exists. De-duplicate the union.
- This means a re-run after a crash records every loan.
- Clear `mf_run_lock`.

**Renders.** Remove the Borrower row from `case_row_render` (CSV l.250–270, Borrower at l.258). Show the Loan ID and the result only.

**Executor.** `Dash.Automation.Workflows.Executors.DAG`. Keep the precedent's `:erlang.term_to_binary |> Base.encode64` encoding (`MCP/examples-meta_flow.json`).

### 7.5 MF2 DA Document Intake – `<ORIG>` (one per originator)

**Inputs:** `[:form, "deal", "Deal", [["deal_code","Deal code","string"]]]` and `[:form, "docs", "Documents", [["files","Loan documents ZIP","files"]]]`. The step may be run several times.

**Run roles:** `roles = [["orig_uploader", ["view","create"]], ["buyer_ops", ["view","create","retry"]]]`.
- The maximum file size for MetaFlow file inputs is not documented. P-04 tests a 200 MB ZIP. The capability document (`KB/sources/system-capabilities/Copy of Mannjal Platform_ Tech Stack & Key Capabilities_310826.docx`, §2.1) cites 200 MB for app uploads.

**Steps:**
0. Load the Deal as in MF1 `load_deal`: the same refusals **except the stage rule**, plus the run lock. Require stage `Document Collection` or `Review and Final Approval`.
1. `{:ok, %{"files" => files}} = Dash.MetaFlows.Extensions.ZipPackage.inspect(wi, run_id: ..., zip_path: ["docs","files"], extract_dir: ...)` (Ardent l.12–16).
   - Skip `__MACOSX` and dotfiles (Ardent l.65–72).
   - The folder is the first segment of `Path.split(filename)`.
2. For each folder:
   - key = `"#{orig}-#{seq}-#{folder}"`;
   - look the loan up as in `load_deal`;
   - require status `Shortlisted`;
   - otherwise list the folder as unmatched.
3. For each file:
   - type it: split the base name on non-alphanumeric characters, upper-case the tokens, and take the first token that equals `CAM`, `AGREEMENT`, `PROPERTY` or `LOS` (checked in that order); else `DOC`. Whole-token matching prevents "Camera" matching `CAM` or "Closure" matching `LOS`;
   - name it `"<TYPE>__<original name>"` (attachment metadata has no type field);
   - skip it if the loan already has an attachment with the same `client_name` and `client_size`. P-04 proves the uploader stores `"name"` as `client_name`; this check depends on it;
   - upload with `{:ok, a} = Dash.MetaFlows.MaterializedFileUploader.upload(%{"path" => p, "name" => n})`, then `new = %{a["s3_path"] => a}` (Ardent l.1566–1570, 1786–1789);
   - attach by reloading the loan and merging into `attachments` (Sarvam pattern, S5).
   - **Do not** use `Dash.Extractor.Attachments.register/2` (Ardent l.1548): it runs inside the GPT-extraction state.
4. Collect per-file errors and continue. **Do not** halt on the first error (Ardent's l.1578 halts).
5. Clean up the extracted workspace as Ardent does (l.1982–2000, called at l.27/39/47).
6. Summary: matched, skipped, unmatched, errored. Clear the run lock.

**Unmatched documents.** No role writes to loans (§6.3), so unmatched documents are always fixed by renaming the folders and re-running MF2.

### 7.6 MF3 DA Pool Decision

**Inputs:**
- Input groups, exact: `[:form, "deal", "Deal", [["deal_code","Deal code","string"],["mode","Mode",["options",[...modes below...]]],["planned_transfer_date","Planned transfer date (YYYY-MM-DD)","string"]]]` and `[:form, "exceptions", "Exceptions", [["files","Exceptions CSV","files"]]]`.
- `deal_code` (string)
- `mode`: `["options", ["Preview shortlist","Apply shortlist","Preview final","Apply final","Assign","Re-export"]]` (`MCP/examples-meta_flow.json` `meta-flow-inputs`)
- `exceptions`: files, optional, Preview only. CSV `loan_id,decision,reason`, where `decision` is `include` or `exclude`.
- `planned_transfer_date`: string `YYYY-MM-DD`, optional, Preview final.

**Run roles:** `roles = [["buyer_maker", ["view","create"]], ["buyer_ops", ["view","create","retry"]]]`, bound to `da_buyer_maker` and `da_buyer_ops` users.

**Every mode, in order.** If `get_current_stage` or a task `get_by` fails, reload the Deal with `Dash.Applications.get_application!/1` and retry once; otherwise refuse. Never move Deals backwards.
1. **Load the Deal** as in MF1 `load_deal` steps 1–3, **except the stage rule** (step 2 below replaces it) and **without the run lock** (step 3 below takes it). For `Check deal` (F2), also skip the `policy_limits` and `originator_review` task refusals.
2. **Stage gate** via `Dash.Applications.get_current_stage(deal)`. Every mode except `Check deal` is also refused if `dd_route` ≠ `"All loans loan-level"` ("One-third route not built; Q15"):

   | Mode | Required stage |
   |---|---|
   | Shortlist modes | `Screening and Shortlist` |
   | Final modes | `Review and Final Approval` |
   | Assign | `Disbursal` or `LMS Handoff` |
   | Re-export | `LMS Handoff` |
   | Check deal (F2 only) | any stage |

3. **Run lock:** same rule as MF1 (§7.4 step 4). Run MF3's writes in one step wrapped in `try … after`, so the lock is cleared even if the step crashes.
4. **Loading loans.** Read the Deal's `da_system.loan_keys`. Load each loan with the `list_applications` lookup by `lender_unique_id`, keeping only the DA Pool Loan product and `archived == false`. A key that is not found is reported, never skipped silently.

**Preview shortlist:**
0. Refuse if any loan of the Deal already holds `Shortlisted` (shortlist modes) or `Selected` (final modes). Previews stop once Apply has run.
1. Every loan in `loan_keys` gets a proposal: `Shortlisted` if it is `Eligible` (or `include`d), otherwise `Not selected`. Apply shortlist refuses while any `Data missing` loan has no `include`/`exclude` exception. Preview sets `proposed_reason` to the exception's reason for an `include` or `exclude` loan, and to `""` otherwise. Preview shortlist refuses, and Apply shortlist re-checks, if any `Data missing` loan has an empty `proposed_reason`.
2. Exceptions:
   - `include` may add a `Not eligible` or `Data missing` loan, with a reason;
   - `exclude` may remove a loan, with a reason.
3. Re-check I2.
4. Merge `proposed_mode`, `proposed_decision` (`Shortlisted` or `Not selected`), `proposed_reason` and `proposed_code` into each loan's `da_system`. Clear stale proposals.
5. `code` = the first 6 hex characters of SHA-256 over the sorted lines `orig_loan_id|proposed_decision|proposed_reason|pos_paise`.
6. Merge the code, count and POS into the Deal.
7. **Task:**
   - If `Dash.Repo.get_by(Dash.Applications.Task, application_id: deal.id, stage_name: "Screening and Shortlist", stub: "shortlist_approval_#{code}")` exists, **reuse it**: an identical re-preview creates no task.
   - Otherwise create it with the helper that passed S4b.
     - 10-item config (precedent Ardent l.390–401): `[9999, "shortlist_approval_#{code}", "Approve shortlist: #{count} loans, ₹#{pos}", "Review the proposed list in DB1 (filter: proposed code = #{code}) and approve.", "assessment", ["maker:role:da_buyer_maker","checker:role:da_buyer_checker"], [], [], "2d", %{task_origin: :events, disable_user_actions: false}]`.
     - Final uses the same shape, with `final_approval_#{code}` and the name "Approve final pool: …".

**Apply shortlist:**
1. Recompute `code` from the loans' current proposal fields and POS.
2. Refuse unless all of these hold:
   - the task `shortlist_approval_<code>` in `Screening and Shortlist` exists;
   - it has `checked == true`;
   - `checker_id != maker_id`;
   - the Deal's `shortlist_preview_code == code`.
3. For each proposed loan:
   - **skip it if it already has the target status** (this makes the step safe to re-run);
   - otherwise `Dash.Repo.update(Ecto.Changeset.change(loan, %{status: decision, udfd: merged}))`, with `decision_batch = code` and `decision_reason`.
4. Report applied, skipped, refused and not found.

**Preview final / Apply final.** Same pattern as the shortlist, except:

- **Candidates:** `Shortlisted` loans with no query whose status ≠ `Closed`, **and** (when `dd_route == "All loans loan-level"`) `map_size(loan.attachments || %{}) ≥ 1`. Queries come from `Dash.Repo.preload(loan, :queries)` (S4e; fallback F4e). The One-third route is **not built** until Q15 is answered; the demo uses All loans.
- **Decisions:** `Selected` / `Not selected`.
- **Task:** `final_approval_#{code}` in `Review and Final Approval`, with `["maker:role:da_buyer_maker","checker:role:da_buyer_checker"]`.
- **Optional R7** (Q3): build R7 and the `planned_transfer_date` input **only if Q3 = yes**. R7 is the RBI minimum holding period (MHP), checked at `planned_transfer_date`.
  - Required holding: 3 months if tenor ≤ 24 months, otherwise 6.
  - Counted from `cersai_registration_date`, or from `first_repayment_date` if that is blank.
- **Retention** (built only after Q15 is answered): if `dd_route == "One-third loan-level"`, require 100 − `assigned_share_pct` ≥ 10.
- **Totals.** Apply final computes the money in integer paise. Integers are JSON-safe; Decimal structs are not, and Decimal rejects floats.
  - `share_bp = round(assigned_share_pct * 100)`. Read `assigned_share_pct` with AP-UDF-READ-001 and convert it to a number first, because UDF numbers may be stored as strings.
  - Per Selected loan: `bank_share_paise_i = div(share_bp * pos_paise_i + 5_000, 10_000)`, rounded half-up; all values are non-negative integers. Merge it into the loan.
  - Merge into the Deal:
    - `selected_count`;
    - `selected_pos_paise` = Σ `pos_paise_i`;
    - `consideration_paise` = Σ `bank_share_paise_i`;
    - `retained_pct` = 100 − `assigned_share_pct`.

**Assign:**
1. Refuse unless all of these hold:
   - `consideration_payment` in `Disbursal` is checked, with `checker_id != maker_id`;
   - recomputed now: `disbursal_amount` (paise) = `consideration_paise` ± 100, and `agreement_amount_rs` × 100 = `consideration_paise` ± 100;
   - `UTR Number*` is present;
   - the I2 re-check passes.
2. **Money, in integer paise only:**
   - `residual = paid_paise − consideration_paise`. The gate above already limits `|residual|` to 100.
   - Each loan's `consideration_paise` = its `bank_share_paise`, plus `residual` on the largest-POS loan (tie: lowest `orig_loan_id`).
   - Export Σ `consideration` = `paid_paise` exactly.
   - Rupees = paise / 100, for display only.
3. Set each `Selected` loan to `Assigned`, skipping loans already `Assigned`. Merge each loan's `consideration_paise` (step 2) in the **same** update.
4. Build the LMS export (§7.7) from **every** `Assigned` loan in `loan_keys`, including any assigned by an earlier, interrupted run. Compute each loan's consideration in memory as `bank_share_paise` plus the residual on the largest-POS loan. Attach it to the Deal by the S5 method. SHA-256: `:crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)` (Sarvam l.1178).
5. Merge `lms_export_rows`, `lms_export_pos_paise`, `lms_export_sha256` and `lms_export_version = 1`.

Assign refuses if `lms_export_version` is already set; use Re-export instead. Assign is allowed in `Disbursal` or `LMS Handoff`, so a Deal moved early can still recover.

**Re-export.** Rebuild from the `Assigned` loans as version n + 1, then merge `lms_export_rows`, `lms_export_pos_paise`, `lms_export_sha256` and `lms_export_version`. Never change loan data.

### 7.7 LMS export file

- **Name:** `lms_export_<deal_code>_v<n>.csv`.
- **Format:**
  - UTF-8, comma-separated, one header row;
  - values escaped per RFC 4180 (quote any field containing a comma, quote or newline; double inner quotes).
- **Dates:** `YYYY-MM-DD`.
- **Amounts:** rupees with 2 decimals, from paise.
- **Default columns, in order** (replaced by the bank's template when Q16 is answered; that is a format change only):

  ```text
  deal_code, originator_code, cut_off_date, assignment_date, assigned_share_pct,
  utr, agreement_reference, orig_loan_id, borrower_name, loan_type, secured,
  sanctioned_amount, disbursal_date, rate_of_interest, tenure_months,
  residual_tenure_months, emi, repayment_frequency, next_due_date,
  collection_mode, pos_at_cutoff, bank_share_pos, originator_share_pos,
  consideration, day_count_basis, appropriation_order, charges_split_note,
  state, district, pincode, bureau_score, collateral_value
  ```

- **Totals:** Σ `consideration` = the paid amount, exactly.
- **Column sources** (confirm with the bank in Q18):
  - `assignment_date` = the date the Assign run finished (IST);
  - `agreement_reference` = `stamp_reference`;
  - `residual_tenure_months` = `tenure_months` − MOB at `cut_off_date`;
  - `utr` = `UTR Number*`;
  - `borrower_name` = `primary_borrower`;
  - `bank_share_pos` = `bank_share_paise` / 100;
  - `originator_share_pos` = `pos_at_cutoff` − `bank_share_pos`;
  - `consideration` = the loan's `consideration_paise` / 100.
- **Identity fields** (PAN, address and so on) are added only if Q16 requires them. They would come from a separate originator file for Assigned loans only. **Not built** unless Q16 requires it.

### 7.8 Dashboards

- **Contract:** `MCP/dashboard-format.json` (`card_types`, `filter_types`, `query_keys`, `viewer_variables`, `limits`, `visualization_options.interaction`, `visualization_options.click_to_filter`, `limits.chart_data_policies`).
- **Queries:**
  - query base tables with `data_source: "dash"`, and filter `applications.archived = false`. `archived` exists only on `applications`;
  - convert paise ÷ 100.
  - Do **not** use `polaris_*`: those views drop `udfd` and `current_address_id` (`MCP/queryable-tables.json`).
- **Precedent:** `DC/Dashboards/Lender/01 Credit Risk and BRE Decision Cockpit.json`.
- **Limits:**
  - KPI cards reject more than 2 rows;
  - tables show 25 rows per page;
  - bar charts are capped at the top 500 values;
  - there are no buttons or tabs.
- **Tables.** A "table" is not a listed chart type. The precedent renders a table as a query with `visualizations: []` (e.g. `review_queue` in `DC/Dashboards/Lender/01 …json`). Prove it with `validate_dashboard` and `execute_dashboard_definition` (P-08).

| ID | Cards | Filters |
|---|---|---|
| DB1 Pool Explorer | KPIs: count and POS by status. Bar: loans by failed rule, via `unnest(string_to_array(applications.udfd->>'failed_rules', '; '))` (udfd is flat). Table: loan key, status, score, POS, state, failed rules, proposed code; drill-down to the loan. | `deal_code` (text), `status` (select), `proposed_code` (text), `state` (select) |
| DB2 Query Register | Table: title, status, age (days), owner, loan key, deal. Join `queries.application_id = applications.id`, including archived loans. Show `applications.udfd->>'orig_loan_id'`. | `deal_code`, `status` |
| DB4 DA Exposure | KPIs: loans, and POS at cut-off (bank share). Horizontal bar: POS by district, with `click_to_filter`. Table. | `state` (select); `districts` (text; comma list via `string_to_array`; PROVE P-09; fallback: click the district bar) |

---

## 8. Fallbacks (use only these)

| ID | Trigger | Fallback |
|---|---|---|
| F0 | S0: no read-only shape works | RBAC Variant B (§6) |
| F2 | S2: actions don't run, or can't read `companies`/`deviations`/tasks | Add MF3 mode `Check deal` to the `mode` options (allowed in any stage). It loads the Deal with `Dash.Applications.get_application!/1` and `Dash.Repo.preload(deal, [:companies, :deviations])` (association names PROVE). It computes O1–O8 plus the Agreement, Disbursal and LMS Handoff checks, and merges the plain-text results into `deal_check_results` (textarea, add it to Deal `da_system`). Checkers read that field. |
| F3a | S3a/b fail | Add `mob_months` and `ltv_pct` to the §5.4 CSV headers; the originator precomputes them. Hard-code the limits in MF1. A limit change then becomes a configuration change approved by the bank. **Tell the client:** limits are no longer edited on the Deal. |
| F3c | S3c fails | `disbursal_date`, `pos_at_cutoff` and `collateral_value` go into `da_tape` udfd. Dashboards read the udfd. |
| F3d | S3d is too slow | Batch steps: 100 rows per step, processed in sequence inside the step, returning per-row results. |
| F3e | S3 shows Dash refuses a duplicate `lender_unique_id` | A corrected loan's key gets the suffix `-r<n>` (e.g. `ORGY-001-LN00042-r1`), and `orig_loan_id` stays unchanged. Every key lookup then matches on `orig_loan_id` plus `deal_code`, using the keys listed in `loan_keys`. I2 looks up the base key and every `-r<n>` variant recorded in `loan_keys`. |
| F4a | S4a: `status` can't be set | Add UDF `da_status` (options: the §5.5 loan statuses) to loan `da_system`. Every status read and write in MF1 (I2, corrections), MF2 and MF3 then uses udfd `da_status`. The native list filter is lost; DB1 filters on `da_status`. |
| F4b | S4b: neither task helper works | Static UDC tasks `shortlist_approval**` (stage `Screening and Shortlist`) and `final_approval**` (stage `Review and Final Approval`). Preview merges `shortlist_preview_at` / `final_preview_at` (datetime; add them to Deal `da_system`). `tasks.checked_at` exists (`MCP/queryable-tables.json`). Apply requires the task's `checked_at` to be later than `*_preview_at`, and the code to be unchanged. A re-approval after approval has no documented reset, so the Deal is re-created by Copy Application (P-16). Under F4b, the Agreement Check (§7.1) and §6.5 require the static `final_approval` task to be checked, with `checked_at > final_preview_at` and `final_preview_code` unchanged. |
| F4d | S4d: audit-trail gap | Every MF run merges a line into `decision_log` (textarea; add it to Deal `da_system`) (run id, mode, code, counts). `meta_flow_runs` keeps the run. Tell the auditors. |
| F4e | S4e: queries can't be read | The final-approval task description tells the maker to confirm in DB2 that the code's loans have 0 non-Closed queries. This is a manual control. |
| F5 | S5 and its retry fail | DB1 "LMS export" query card with the §7.7 columns, exported as CSV. First prove that it returns every row (P-10). If it doesn't: **blocker**; raise with Dash. |

---

## 9. Integration and regression tests (test instance, synthetic data)

**Fixtures:**
- a 1,000-row tape with known answers, including:
  - 10 rows per rule failure;
  - 20 Data-missing rows;
  - 2 rows repeated in the file;
  - 1 loan Assigned in an earlier deal;
  - a name containing a quote and a comma;
  - nil and empty values;
  - a bad date format;
  - a Cash loan with 5 bounces;
  - an unsecured loan without collateral;
  - an unknown `loan_type` and an unknown `bureau_name`;
  - `sanctioned_amount` 100000 for the unit check;
  - a POS tie for the rounding check.
- ZIPs: 640 folders across 4 ZIPs, one unknown folder, one bad file, one 200 MB ZIP.
- Two originators, each with users for every role, plus a second maker.

| Test | Pass when |
|---|---|
| (P-05 and P-06 were removed with servicing in v6.) | |
| P-01 MF1 | Every status and reason matches the fixtures. Totals mismatch refuses the run. I1 and I2 refusals happen. A Data-missing re-run replaces only those loans, keeping the links, and the old loan is kept if the create fails. Money and the quoted name round-trip. |
| P-01b Concurrency | A second MF1 or MF3 run on the same Deal, started while the first is running, is refused. Measure the 1,000-row MF1 run time and set the TTL to max(30 min, 2 × measured). After a forced failure of run 1, run 2 succeeds once the lock is older than the TTL. |
| P-03b Double sale | Two open deals of one originator contain the same loan. Apply shortlist in deal A, then in deal B (and in the reverse order): the second is refused for that loan. |
| P-03c Key collision and crash recovery | Deal seq is never reused. A run killed after creating some loans and then re-run records **every** key in `loan_keys`, and MF3 finds all of them. |
| P-02 Maker-checker | The same user cannot check their own task (or MF3 enforces it, per S1). |
| P-03 MF3 | Each of these is refused: no task, unchecked task, same user, changed exceptions, changed POS, wrong stage, open query, retention short (only after Q15 is answered; until then a One-third `dd_route` is refused). A clean run sets the status and the paise totals. An identical re-preview creates **no** new task; a changed proposal creates a new one. Re-running Apply or Assign after a partial failure completes without double-applying. |
| P-04 MF2 | Files land on the right loans. Repeats are skipped. Bad files are listed and the run continues. Folders for Not selected loans are refused. A file called "Camera_report.pdf" is typed `DOC`. **Record** the uploaded `client_name` and whether a 200 MB ZIP is accepted (an outcome, not a pass/fail). |
| P-07 Deal actions | O1–O8 (including the reads of `companies` and `deviations`), Agreement, Disbursal and LMS Handoff checks are correct on stage entry and after a rerun. |
| P-07b E1 | Two update events create exactly one task. An Approved deviation creates none. The event names fire on DA Deal. |
| P-08 Dashboards | DB1, DB2 and DB4 totals equal independently computed SQL totals, in rupees. Tables render. |
| P-09 Typed districts | **Record** whether the typed list filters DB4. If it doesn't, P-09 passes only when click-to-filter on the district bar narrows the table correctly. |
| P-10 LMS export | Every Assigned loan appears once, columns are in order, Σ consideration = the paid amount in paise, the residual sits on the largest-POS loan (tie: lowest `orig_loan_id`), and the file opens unchanged. Loading into the bank's LMS test environment is part of P-10 once Q16 is answered. |
| P-11 Segregation | Originator A cannot see B's loans, runs or dashboards, and cannot run B's MetaFlows. Run views show no borrower names. `dash_product_branches` works as set. |
| P-12 Queries | Same as S6. |
| P-13 Forms | A missing or empty UTR is refused. A new deviation stores `raised_by`. The deviation raise form cannot save `Approved`, and the maker cannot change `review_status` of an existing deviation through any UI; if they can, O8 still fails without the checker's task. Writes outside the owning stage are refused (Variant A), or the risk is recorded (Variant B). The `da_system` section is not editable anywhere. |
| P-14 Audit and export | MF writes are in the audit trail (or F4d applies). The loan export works for the auditor and is refused for `da_originator`; the Deal is exported through `deal_pack_export`. |
| P-15 Excel | **Record** whether an XLSX tape is accepted. If it isn't, the CSV-only instruction is given to the originator, and that counts as the pass. |
| P-16 Copy Application | A copied Deal clears `da_system`, `da_agreement`, `da_lms_handoff`, `disbursal_details`, deviations and tasks. If it doesn't, create new Deals instead of copying. |

**Release lifecycle:**
1. DRAFT
2. LOCALLY VALIDATED: validators pass, with the §0 waiver.
3. PROVISIONALLY VALIDATED: all P-tests pass in the test instance.
4. SYSTEM ACCEPTED
5. PRODUCTION VALIDATED: only with authorized production evidence.

---

## 10. Business inputs still needed

| # | Question | Blocks |
|---|---|---|
| Q1 | Client's own originator limits | `da_policy_limits` values; the demo can use the samples |
| Q2 | Max days late: 15 or 6 | `lim_max_dpd_history` |
| Q3 | Add R7 (RBI MHP at transfer)? | MF3 R7 |
| Q4 | Retention period for Not selected loans | retention setting |
| Q5 | What the "old screen" is; system of record | demo script |
| Q6 | Audit checklist; meaning of "SDG" | auditor scope |
| Q7 | DD route: all loans or one-third | `dd_route`; Q15 |
| Q8 | Districts for the Maharashtra example | demo data |
| Q9 | Bureau and LTV limits | `lim_min_bureau_score`, `lim_max_ltv_pct` |
| Q10 | Confirm 90% × POS at cut-off; post-cut-off collections settled in the LMS | consideration |
| Q11 | Confirm the bounce rule | R4 |
| Q12 | Confirm keep, not purge | statuses |
| Q13 | BI: Dash dashboard or Polaris | DB4 |
| Q14 | How to show the post-handoff steps in the demo | demo script |
| Q15 | How loan-level DD evidence is recorded on the one-third route | possible per-loan review task |
| Q16 | The bank's LMS/CBS upload template | §7.7 |
| Q17 | Should originators be prevented from reading failed rules and reasons? | If yes: a separate section plus a new S0-style proof |
| Q18 | Confirm the LMS export column sources (assignment date, agreement reference, residual tenure) | §7.7 |

---

## 11. Known traps (`skills/mannjal-program-builder/references/known-failures.md`)

| KF | Trap | Where it bites here |
|---|---|---|
| 001/002/005/006/007 | map vs list vs nil, first element, empty list | `[0]` reads; `companies[0]`; `deviations` |
| 003/004 | atom vs string keys | udfd reads (use AP-MAP-001) |
| 010/011/012 | EEx and JSON corruption | MF1 template (§7.3 escaping) |
| 013 | exact UDF names | §5.4, especially `UTR Number*` |
| 014 | wrong entity path | `companies`, `deviations`; template `disbursal_details` vs table `disbursals_details` |
| 015 | fixed-row assumption | `sole_proprietorships[0]`, `credit_info[0]`, `disbursal_details[0]` |
| 018 | undefined helper | every helper in §7 is cited; anything uncited is spiked |
| 019 | dates and money units | Money in paise; strict dates; integer-paise arithmetic |
| 023 | empty UDV list | UTR UDV |

---

## Appendix B: changes from Build Plan v1 (three-way verification, 6 Oct 2026)

**Precedents and citations corrected** (some ranges below were superseded again by Appendices C and D):
- CSV line numbers;
- the PII deletion lines, which had pointed at the borrower-name line;
- the deviation raise form now copies `UBL_udc.exs`, not the event;
- the ZIP export now copies the corporate banking UDC task;
- the full UTR form range (l.12903–13075), with explicit edits;
- event stage l.70–71 and routing l.38–53;
- `case_row_render` l.250–270;
- dashboard key paths;
- the Corporate Banking changelog, now cited in full.

**New spike S0 (RBAC):**
- no production role grants entity read, so S0 decides between Variant A and Variant B;
- task assignment through `ASSIGN_TASK`, or `TASK_MANAGER` as fallback;
- every stage key is present in every role;
- stage names stay in all roles;
- `"Export Full Application"` for the auditor;
- the Mannjal admin role gets no role map on DA products.

**Scoped forms:**
- per-form UDF sections, so makers cannot edit system fields (gold `psl_declaration` pattern);
- the `da_system` section is never rendered;
- task groups, descriptions and dependencies are given exactly;
- unique export stubs;
- no per-loan export tasks;
- labels are specified.

**Fields:**
- `credit_bureau` is an options field with a mapping;
- `tenure_type` set to "Months";
- `loan_type` mapping;
- `debit_account_last4` replaces "masked";
- originator documents are attachments, not structured child forms.

**Validation and gates:**
- per-product layout;
- `cross_file_validate.py` waiver for the CAM and BRE files;
- the full mandatory gate order, including template, BRE registry and regression;
- MCP test tools named;
- admin-only setup named.

**MetaFlow mechanics:**
- fully qualified modules;
- JSON-safe state;
- udfd merge;
- `{:failed, ...}` refusals with `"ok"` flags and the exact eligibility syntax;
- the `list_applications` return shape, with the product filtered in Elixir;
- I2 by per-deal-seq lookups;
- current stage from `get_current_stage`;
- task lookups with `stage_name` and the stub without `**`;
- task creation via the precedent **10-item** config (corrected in Appendix C), with the MCP helper as an alternative;
- task reuse on an identical preview;
- final-approval task specified;
- queries read via preload (S4e), with fallback F4e;
- attachments via the Sarvam reload/merge/update pattern, **not** the step attachment delta;
- the `upload_content_attachment` return shape;
- MF2 document typing via the file-name prefix;
- integer-paise money with deterministic tie-breaks;
- idempotent Apply and Assign;
- a run lock;
- create-before-archive on corrections;
- escaping without double quotes;
- a correction path for wrong `Not eligible` results.

**Tests:**
- P-01b concurrency;
- P-07b event;
- re-preview and partial-failure cases;
- the 200 MB ZIP;
- rounding ties;
- entity reads.

## Appendix C: changes after round-2 verification of v2

**Task configuration and event E1**
- The task config has **10 items**, including the group (Ardent l.390–401), both in E1 and in MF3. The earlier "9-item" description was wrong.
- E1 line numbers are corrected: stage l.73; scope guard l.59–71 and l.84; stub l.104; dedupe l.106–112; decision form l.115–388. The level guard is kept.

**Loan keys and duplicates**
- Deal seq is per originator, 3 digits, and never reset or reused. This removes cross-year key collisions.
- I2 checks **all** other deals of the originator, lower and higher, and MF3 repeats it before every write. This closes the double sale between two open deals; a residual race between simultaneous Apply runs is recorded.
- `loan_keys` is rebuilt from every row of the file on each run, so a re-run after a crash records every loan.
- Every key lookup expects exactly one non-archived match; any other count is refused and reported.

**Run state and locking**
- udfd is flat. "`da_system.x`" means `udfd["x"]`, and DB1 SQL is corrected to match.
- The run lock covers MF1, MF2 and MF3, and holds a run id plus timestamp. A lock older than 30 minutes is stale, the lock is cleared on every exit path, and MF3 clears it with `try … after`.

**Escaping and template inputs**
- The template now prints from a strings-only `computed` map passed as `@input.(["computed", …])`.
- Every value is converted with `to_string` before `Jason.encode!`.
- The product ID is a template literal.

**Money**
- All arithmetic is in integer paise (`div`, half-up). No Decimal is used.
- Per-loan bank share is stored at Apply final.
- The residual is applied at Assign, so the export total equals the amount paid.

**Documents (MF2)**
- MF2 gains a Deal load, a stage gate, explicit run roles, whole-token file typing, workspace cleanup and a record of the stored `client_name`.

**Other changes**
- Pool totals are written only on the first intake run.
- Every LMS export column has a defined source (Q18).
- DB2 joins on `application_id`.
- Dashboard tables use the `visualizations: []` precedent.
- The `func_check` fallback now copies l.30–60 and maps warnings correctly.
- F2 covers all Deal checks. F3a, F4a and F4b now name the fields they need.
- New tests: P-03b (double sale), P-03c (crash recovery). Stale-lock recovery is added to P-01b and rounding ties to P-10. P-04, P-09 and P-15 are restated as recorded outcomes.

## Appendix D: changes after round-2 verification of §0–§6

**RBAC (§6 rewritten)**
- The role shape is explained: production builds one role map and keys it by every stage.
- Role names come from the file name.
- Every grant is given as an exact building block with a precedent: stage names, `ASSIGN_TASK`/`TASK_MANAGER`, `Create Application`, `Copy Application`, `audit_logs_download`, `Export Full Application`, the `tasks` group tree, checks, queries, and the companies, disbursal and deviation write entries.
- Variant A is now specified for **every role × every stage** of both products.
- Variant B names the tree to copy, the originator's options and the auditor's.
- Stage movement is recorded in S0 and controlled by the Agreement Check plus MF3's stage gates.

**Spikes S0 and S1**
- S0 now tests five things:
  - read-only access;
  - the scoped-form write path (Role C);
  - per-stage maps;
  - an omitted stage key;
  - the stage-movement grant.
- Role A is cited correctly, and Role B is no longer described as a role precedent.
- S1 no longer relies on `perform_application_task_action`, which is not in the captured catalog. Tasks are completed in the UI, and `get_application_task` confirms the result.

**Task configuration and MetaFlows**
- The 10-item task config is corrected in S4b.
- `Dash.MetaFlows.Orchestrator` is kept.
- The S5 retry chain gains `encrypt_content/1`.

**Templates and stored values**
- The udfd flat-storage rule is stated in §5.4, with a Dash UDC test that scoped saves leave other keys intact.
- The CSV template rebuild instruction is exact: what to keep, the full delete list with corrected ranges, and `required_columns`.

**Forms**
- **Payment form:** the reduce range is l.12920–12926, and labels render through l.12941.
- **Deviation raise form:** the scope lines are l.18502–18504; `deviation_entry_field_names` is set to `[:comments]`; the level is `"L1 – AGM"`, matching the decision form's options.
- **Decision form:**
  - it copies l.115–388;
  - it deletes `on_new`.
- **Scoped forms:** the `psl_declaration` remnants are listed for change.
- **Company form:** it passes the UDFs through `module_assigns`, and the UBL company UDV is not copied.

**Loan export**
- The loan ZIP export uses a `Pool` summary action, following the B SBL row at l.3373.

**Gate order**
- The gate-order additions (spikes and dashboards) are recorded as a deviation from the house sequence.

## Appendix E: changes after round-3 verification

Round 3 had two parts: a whole-plan consistency review and a source re-verification.

**Contradictions removed**
- MF1 row step 5 now uses `"computed"`.
- The E1 level note now matches `"L1 – AGM"`.
- The Not in Dash list is complete.
- `*_preview_pos_rs` is renamed `*_pos_paise`.
- The traceability matrix's stale cells are corrected.

**New sections**
- §5.7 Creating a Deal: identity fields, seq rule, admin-owned status. MF1 refuses a code mismatch or a seq gap.
- F3e: fallback for a refused duplicate key.
- S0 proves Deal creation.

**Controls**
- O8 requires the checker's deviation task, closing the self-approval path.
- MF1 requires `originator_review` to be checked.
- The loan export is gated inside the form, per B SBL l.736–742, and the originator cannot export.
- Previews refuse after Apply.
- Assign refuses a second time.
- Under F4b, the Agreement Check uses the static task.

**Mechanics**
- S5 retry order: encrypt, then write, then upload.
- CSV template: keep braces, drop trailing commas, parse in S3, and keep `status` and `branch_name`.
- Money unit conversions are exact at every read, and `paid_paise` comes from a single row.
- Lock TTL = max(30 min, 2 × measured run time).
- Data missing loans need an explicit exception before Apply shortlist.
- The one-third route is deferred to Q15.
- Unmatched documents always go through a folder rename and an MF2 re-run.

**Forms**
- Deviation raise form: UDF defs reduced and UBL texts removed; `on_new` deletion is now PROVE.
- Company form: Mobile/Email columns and the banner removed.

**Smaller items**
- `dashboard_access_list` is set per user.
- Citations: Jason, gold l.22–242, event l.115–146, Ardent l.65–72.
- F4a covers MF1, MF2 and MF3; F2 has a stage gate.
- `is_active` is recorded in S4c.
- The maker-side tasks are noted as Optional in S1.

## Appendix F: changes after the round-4 gate review

**Defects fixed**
- **MF3 Deal load.** MF3 loads the Deal without MF1's stage rule or lock. `Check deal` skips the task refusals.
- **O8 self-approval.** The raise form stores `raised_by`, and O8 compares it with the checker task's maker.
- **S2 task reads.** S2 now proves that actions can read tasks, and F2 covers the case where they can't.
- **Decision form copy.** It deletes `on_new`, consistently in §5.6 and §7.2.
- **Loan export gate.** It is built at the AST level: B SBL permission lookup → corporate export body → B SBL "No permission".
- **One-third DD route.** It is refused explicitly until Q15 is answered. The P-03 retention case waits for Q15.

**Strings now given exactly**
- Scoped-form titles, ids and texts.
- Deviation raise form texts.
- MF2 and MF3 input groups and labels.
- Check titles.
- Pool Summary binding.
- The Loan Export action name.
- `computed` keys.
- The `decision_log` field.

**Small fixes**
- S3 now lists F3e as a fallback.
- The run lock applies to MF1, MF2 and MF3.
- Default TTL of 30 minutes until P-01b has run.
- Cosmetic corrections.

## Appendix G: final gate fixes

- **Exception marker.** `proposed_reason` is the marker that a loan has an exception. A `Data missing` loan without one blocks Preview and Apply shortlist.
- **Assign re-run.** Assign writes each loan's consideration in the same update as its status change. The export is built from every Assigned loan in `loan_keys`, so a re-run after a crash still produces a complete file.
- **Smaller fixes:**
  - B SBL ranges corrected to l.736–741 and l.922–927;
  - help text added for the LMS handoff form;
  - Preview's target status made explicit;
  - the retention rule marked as built after Q15;
  - header updated.

The final gate reviewer stated that, with these applied, the plan is READY: no further full review is needed.
