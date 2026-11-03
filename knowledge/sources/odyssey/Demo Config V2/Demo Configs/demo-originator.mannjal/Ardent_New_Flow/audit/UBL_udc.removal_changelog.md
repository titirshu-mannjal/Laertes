# UBL UDC removal changelog

Date: 2026-09-23

## Scope

Removed locally from `UBL_udc.exs` for the Training Platform configuration.

- Original line count: 23,344
- Current line count: 20,475
- Lines removed: 2,869
- Dash upload: not performed
- E2E application run: not performed

## Removed blocks

The removed blocks were statically unreachable from the final `stages`, `udf`, `udl`, and `uds` bindings. Their original source is preserved in [UBL_udc.removed_blocks.exs](UBL_udc.removed_blocks.exs).

- `unified_banking_breakdowns_action_ast` and encoded assignment — approximately 940 LOC
- `unified_salary_action_ast` and encoded assignment — approximately 261 LOC
- `disbursal_esign_ast` and encoded assignment — approximately 110 LOC
- `sanction_details_ast` and encoded assignment — approximately 514 LOC
- `sanction_checklist_form_docgen_ast` and encoded assignment — approximately 203 LOC
- `sanction_letter_fees_ast` and encoded assignment — approximately 178 LOC
- `financials_income_ast` and encoded assignment — approximately 74 LOC
- `application_overview_ast` and encoded assignment — approximately 155 LOC
- `deviation_entry_ast` and encoded assignment — approximately 158 LOC
- `partner_gate_ast` and encoded assignment — approximately 103 LOC
- `post_sanction_docs_ast` and encoded assignment — approximately 147 LOC
- `credit_review_detail_views` — approximately 29 LOC

## Verification

- Elixir `Code.string_to_quoted!` syntax check passed.
- Removed symbols no longer appear as executable definitions or references in `UBL_udc.exs`.
- Active sanction-chain definitions were explicitly rechecked and remain in the source: `sanction_capture_encoded`, `sanction_cif_id_capture_encoded`, and `sanction_bl_finance_ids_capture_encoded`.
- The exact source line delta is 2,869; the archive preserves the removed block contents with their original HEAD line ranges in its headers.
- The archival preservation file is not loaded by Dash.

## Next step

Review the local diff, then upload the reviewed UDC to the Training Platform through Dash MCP and run one representative end-to-end application test before continuing with the next cleanup batch.

## Metaflow removal

Removed the obsolete v1 metaflow from the active `metaflows/` folder:

- Original path: `metaflows/ardent_add_one_applicant_meta_flow.exs`
- Original size: 1,061 lines
- Action: removed from the active metaflow set on 2026-09-23
- Preservation copy: [ardent_add_one_applicant_meta_flow.v1.removed.exs](ardent_add_one_applicant_meta_flow.v1.removed.exs)
- Dash upload: not performed
- E2E run: not performed
