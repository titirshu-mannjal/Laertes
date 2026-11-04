# DA process coverage: what was asked, what is built

Sources: `requirements/DA Demo Commented.docx` (body and comments C0-C8), `requirements/DA Program Map.html`, the team decisions recorded in `CHANGES-from-build-plan.md`. Status is "built" (files exist and pass the local checks), not "tested on Dash".

| Asked | Built as | Note |
|---|---|---|
| Originator information and originator limits (C0) | Not built | Team decision 6-7 Oct: originator validation and the Originator Evaluation stage are not required. The DA Originator product of the map is not built |
| Pool details / ledger upload (Excel or CSV) | `DA Tape and Documents Intake`: tape CSV with declared totals, one loan record per row | One-time balances come from the tape's principal outstanding |
| Documents for selected cases, one folder per loan (C1) | Documents ZIP in the same run, matched by the tape's case folder, stored by category | Documents are attached to every loan in the tape, not only shortlisted ones, because they arrive with the tape (team decision) |
| Limited BRE: holding period, bounces, DPD, LTV (C2, C3) | 14 screening rules, blocking or waivable, limits set per deal; shown on each loan | Limits in the pack: overdue 0, max DPD 15, 6 months on book, 2 bounces, LTV 65, tenure 84, 6 months from CERSAI. Bounces apply to all collection modes (the pack's rule), not only NACH and cheque |
| Bureau as a criterion | Not a rule. The bureau score is loaded as data | The pack's rule set has no bureau rule; the Loan DD Pack lists bureau rules B1 and B2 as off in the demo |
| Review and audit with queries to the originator | Dash queries on each loan; Query Register dashboard | |
| Selected loans approved; not selected kept (C4) | Shortlist and final pool each need an approval task for that exact list; loans not taken become "Not selected" and stay | Retention period: open question to the bank |
| DA agreement signed and executed | Task "Executed DA agreement" in Final Cut | |
| Accounting basis (day count, appropriation, charges split) | Fields on the agreement form; carried to the LMS export | |
| Loan booking in the LMS | LMS export CSV, built from the Assigned loans, attached to the Deal | The bank's upload template is an open question |
| Disbursal reconciled to the agreement; UTR recorded (C6) | Consideration = 90% of principal outstanding at cut-off, fixed per loan in whole paise; payment, agreement and UTR checked before the export is built | Collections after cut-off are handled in the LMS |
| Daily and monthly reconciliation, collection and repayment reports, demand report, GL and CBS posting | Not built | Outside Dash: Dash ends at the LMS export (decision 5 Oct) |
| Audit support (statutory, internal, RBI, SDG) | Not built as a role or pack | The map has no auditor role; the platform audit ledger records actions, runs and exports. "SDG" is an open question |
| Every loan query tracked over the loan's life | Queries and the Query Register | |
| Maharashtra exposure by state and district (C8) | Exposure dashboard by state and district | The typed district filter is not built (dashboard filters unproven) |
| Per-loan due diligence (map) | One task on each loan: Pass or Fail with remarks; the final pool takes only Pass | Map's three loan stages collapsed to one; the D1-D5 document checks are not defined |
| Map actions A2 (P1-P3), A3 (F1-F4), A5 (D1-D5) | Replaced by the Insights described in `actions/BINDINGS.md` | The map's own rules were never specified |
| Two programs: Deal and Pool Loan, 8 roles | Built | |
| Maker-checker on approvals | Terms, shortlist, final pool, payment; approver must differ from the preparer | Role setup unproven until the Dash tests |
