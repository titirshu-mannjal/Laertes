# Proven Lessons from the DA (Direct Assignment) Program Build

Source: the DA buyer-bank program (two products, DA Deal and DA Pool Loan, with
a bulk tape-and-documents intake MetaFlow), built and tested on
`dash.mannjal.com` on 2026-10-08 through Dash MCP. The program's `STATUS.md`
records every run ID, timestamp and result cited here.

Scope rule: the **experience patterns and Dash runtime facts** below are
reusable. They were proven on one Dash instance, so treat them as
`PROVISIONAL` until a second program confirms them: re-prove each one on the
target runtime before relying on it. The DA rule IDs, thresholds, stages,
fields and roles are program-specific and must not be copied as policy.

The user (program owner) asked for these patterns to be the default in every
program: "super user friendly; everything in front of the user's eyes; the
system does the steps, the user makes the decisions".

## 1. The user-friendly standard (design defaults)

Apply these from the first design pass. Each removes a click, a page hop or a
guess.

1. **Empty system first stage.** Every product starts with
   `["Application Creation", []]`, a system-driven stage with no tasks
   (B SBL convention). A person never works in it.
2. **Applications are born in their working stage.** A MetaFlow that creates
   applications sets the first stage as completed at creation (§3.2), so the
   user never sees stage 1 and never moves a record by hand.
3. **One run does the whole intake.** One MetaFlow run takes the file(s),
   validates, screens every record against the parent's terms, creates the
   children, attaches documents, generates Insights, refreshes the parent's
   Insights and, when the run is clean, moves the parent to the next working
   stage. A run with problems leaves the parent where it is, for correction.
4. **Decision cockpit in the task.** The task where a person decides carries an
   action button whose view shows, top to bottom: a summary table, a checklist
   of the governing terms (term, limit, this record's value, result badge,
   reason), a document checklist by category, then the editable decision form.
   Pattern source: Ardent `UBL_udc.exs` `credit_review_context_ast` /
   `maker_review_ast` (read-only `["table", ...]` blocks above a
   `"table_form"`).
5. **Colour everything that is a result.** Use badge cells:
   `["badge-success", "✓ Met"]`, `["badge-error", "✗ Not met (blocking)"]`,
   `["badge-warning", "✗ Not met (waivable)"]` / `"? Data missing"`,
   `["badge-info", "– Not applicable"]`. The same cells render in Insights
   tables and in task-action `["table", ...]` blocks.
6. **Prefill the decision, keep it editable, gate on completion.** The system
   proposes the outcome (for example Pass/Fail from the screening), stores the
   proposal separately for audit, and lets the reviewer change it. Downstream
   steps require the reviewer's **task completion**, not just the prefilled
   value, so automation never replaces the human decision.
7. **Parent shows the children, grouped and explained.** On the parent (deal,
   batch, pool), both Insights and a task-action preview show the children
   grouped by outcome (for example Approved / Soft rejected / Hard rejected),
   with counts, amounts, the failed term and the exact reason per row.
8. **Every row links to the record.** Add an "Open" cell
   `["button_link", "Open loan", "/products/<product id>/applications/<id>"]`.
   It works across products, because products are pages of one Dash app (the
   server logs a full page reload for the cross-screen jump). The clicking user
   needs a role on the target product.
9. **Insights are the detail layer, not the first stop.** The task view gives
   the decision-ready summary. Insights keep the rule-by-rule analysis, and the
   view tells the user where to look for detail.
10. **Plain words on every screen.** Next steps say who does what ("Credit
    analyst may include it, with a reason, in the shortlist step"), never
    internal codes or plan IDs.

## 2. The automation spine (how the pieces connect)

    MetaFlow run (one form: parent ID + file(s) + declared totals)
      load_parent      -> read terms/limits from the parent; refuse with a plain reason
      inspect_csv      -> CSVExtractor.inspect_csv; declared rows/totals reconcile
      create_case_<n>  -> one step per row, in parallel:
                          screen rules -> CSVExtractor.create_case (born in stage 2)
                          -> Runner.run(child, "<working stage>")   (Insights now)
      attach_docs      -> ZipPackage.inspect; files by category onto each child
      summarize        -> re-run child Insights after documents; write parent totals;
                          clean run? move parent to next stage; Runner.run(parent, stage)

Parent Insights read the children live (list by an indexed field such as
`branch_name`, then filter by product, `archived`, and the parent code in
udfd). Child screening results are stored on the child (`screening_result`,
`failed_rules`, `fail_reasons`), so the screening, the Insights, the cockpit
and the parent preview all read one source and cannot disagree.

## 3. Dash runtime facts proven on dash.mannjal.com (PROVISIONAL)

3.1 **MetaFlow helper closures crash the node when copied.** Functions bound
once in the DAG configuration function are eval-created; each carries the
whole environment, including every earlier function. Parallel steps are copied
into their own processes without shared structure, so the copy grows
exponentially. With 23 chained helpers, the run crashed the Dash node (HTTP
502, application restart, stuck runs and no logs). Precedents with 11-12
helpers worked. **Rule:** put helpers in `helpers_ast = quote do ... end` and
`unquote(helpers_ast)` at the top of each step body (the EPL pattern
`unquote(workbook_xml_helpers_ast)`). Never `spawn`/`spawn_monitor` a closure
inside a step: that copies the chain again. A single-step MetaFlow is not
affected.

3.2 **Create an application directly in a later stage.** Put
`"completed_stage": "<first stage>"` and
`"stages_meta": {"<first stage>": {"user", "timestamp", "application_status"}}`
in the CSVExtractor `application_template`. The application starts in stage 2
and gets that stage's tasks. Confirmed for both MCP `create_application` and
`CSVExtractor.create_case`.

3.3 **A direct stage update does not run stage actions.** Writing
`completed_stage`/`stages_meta` through `Dash.NetworkUtils.update_version` +
`Dash.Applications.update_application` (the "stage movement EPL" MetaFlow
pattern) moves the record but creates no Insights. Run them with
`Dash.Automation.Runner.run(application_id, "<stage name>")`. It returned
`{:ok, :skipped}` and refreshed the checks and summaries. A record opens on
the stage that has check/summary records, so without the run it still looked
like stage 1.

3.4 **Stage actions defined in a first-stage action do not move records.**
`move_application_to_stage/2` inside an Application Creation action had no
effect for MetaFlow-created records or on re-run.
`TaskWorkflow.check_stage_progression/1` rejects an application struct.

3.5 **One action script per stage.** Dash chains a stage's scripts (each
receives the previous `info`) and joins their outputs. With two scripts on one
stage, the first script's sections appeared twice. Fold extra views into the
stage's single script, wrapped in a function
(`view = fn info -> ... info end; info = view.(info)`) so names stay local.

3.6 **A task stores its action code when it is created.** A UDC upload changes
only applications created afterwards; existing tasks keep the old action
binary. Test UI changes on a freshly created parent or child.

3.7 **MCP application writes.** `update_application` with `udf_data`
*replaces* the whole `udfd` (send every field), and without `udf_data` it
cleared `udfd` once. Applications created through MCP have status nil, and
stage moves are refused until the status is set (for example "Active").
Creation can be refused because of the branch (the user is not in that
branch), not the role.

3.8 **Bulk create_case limits.** A `disbursal_details` payload section is not
imported, while sanction, property and borrower sections are; store such
values in udfd as well. `primary_borrower_phone_number` is required. If the
source has no contact data, use a documented placeholder and get the lender's
confirmation.

3.9 **Dash MCP cannot attach MetaFlow input files.** Uploads go through the
UI, so a run with files must be started by the user. A cancelled run cannot be
retried, while a failed one can (retry picks up the newest MetaFlow source).
`update_application_task_assignments` failed with "nil given for :id", and no
MCP tool approves a task.

3.10 **Dashboards.** Table cards need `visualization_config: null`; an empty
map fails `validate_dashboard` with `chart_type is unsupported`.

3.11 **Scoped forms must merge.** A task-action form over part of `udfd` replaces the whole map unless it passes a
merging `udv` (KF-030). Count fields before and after the first save of every form.

3.12 **Existing tasks can be refreshed.** A temporary MetaFlow can rewrite `Task.actions` `function_binary` from the
current UDC (`get_udc_config` stages) for every task of a product, so a UI fix reaches existing records (DA:
`program/tools/refresh_task_actions.exs`, 160 tasks). Same standing-approval rules as other internals.

## 4. Engineering habits that made the debugging fast

- **One MCP HTTP client script**, `scripts/dash_mcp_call.py` (initialize →
  `tools/call dash_tool_call`; `@source=file` or `--files file`), uploads large
  `.exs` files from disk instead of copying them by hand. The token comes from
  `DASH_MCP_TOKEN`.
- **Read-only temporary MetaFlows for introspection** (for example list
  `__info__(:functions)` of loaded `Dash.*` modules), deleted right after.
  Calling undocumented functions on a shared server needs the user's explicit
  approval; get it first.
- **Log probes** `:logger.warning("<PROGRAM> MF pass: rows=..")` per executor
  pass and step; read them with `get_recent_logs` `query`. The in-memory tier
  is lost when the node restarts, and an empty buffer that starts with
  `application started` means a crash. Remove probes before release.
- **Wrap each row step** in `try/rescue/catch` so one bad row becomes a failed
  row with its message, not a stalled run.
- **Small test first** (3 rows) on a shared instance; full pack after.
- **Rule replay:** a stdlib Python copy of the screening rules, proven against
  the sample pack's expected results, then used to state the expected result
  of every new test pack before upload. Build a mixed pack where about half
  the records fail, one reason each.
- **Cancel stuck runs immediately**; the poller re-picks pending runs after a
  restart.

## 5. What remains program-specific

DA rule IDs (L1-L13, S1, S2, BN), limits, stage names, the 4-stage deal flow,
the paise convention, the self-approval test switch, the placeholder phone and
all client wording. Re-derive these from each program's policy.
