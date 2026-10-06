# Program handoff: DA demo on Dash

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
