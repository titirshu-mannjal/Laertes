# BRE actions: three scripts

Each script starts with the preamble copied unchanged from `B SBL/actions/bre.exs` (attachment cleanup, `return_amount`, `reference_check`, file collection map), then DA sections. Upload each with `put_action` and bind it to the exact stage name.

| Product | Stage | Script | Shows | Checks |
|---|---|---|---|---|
| DA Deal | Pool Intake | `deal/da_deal_pool_results.exs` | Pool screening results: approved, soft rejected, hard rejected with reasons | - |
| DA Deal | Pool Review | `deal/da_deal_pool_review.exs` (includes the pool screening results) | Pool reconciliation (terms approved, loans and principal outstanding against what was declared, documents); screening funnel; shortlist and final-pool proposals with their approvals | POOL, DECISION APPROVALS |
| DA Deal | Final Cut (the Executed stage was removed on 8 Oct 2026) | `deal/da_deal_final_cut.exs` | Consideration and final approval; agreement and payment; LMS export with download | CONSIDERATION, AGREEMENT AND PAYMENT, LMS EXPORT |
| DA Pool Loan | Loan Review (the only stage) | `pool_loan/da_loan_review.exs` | Screening result (and the waiver reason when a waivable rule was overridden); blocking rules; waivable rules; data integrity; due-diligence outcome; documents by category with download | BLOCKING RULES, WAIVABLE RULES, DATA INTEGRITY, DUE DILIGENCE, DOCUMENT COMPLETENESS |

Why these and no more
- Pool Intake has no script: its only content was the terms (a form on the task) and the reconciliation, now in Pool Review.
- The Pool Loan has one stage, so the screening result, the due-diligence task and the Insights are available the moment the loan is created and no one has to move loans between stages.
- The funnel, terms, snapshot and decision-trail tables were removed as repeats of data already on the pages or in another script.
- The Deal scripts read only totals that MF1 and MF2 write onto the Deal (an action reads one application). The loan scripts read the loan's own fields and the deal limits MF1 copied onto it.
- The loan rules also run in MF1 (the status must exist when MF2 runs). That is the one deliberate duplicate; test that both agree on the 20 sample loans.

Proposals for the client to confirm (no client document): required document categories (from the sample pack's folders; PROPERTY only for secured loans), the wording of next steps, and that the payment is required before the LMS export is built.
A check is **failed** only when a row is Fail (B SBL `reference_check`, which shows reason and next step). Rows that are only waivable (Deviation) or not done yet (Incomplete Data) make it a **warning**, written with the documented `check/4`.
Unverified until S2: `table/3`, `section/4`, task and entity reads inside an action, the stored file name used for document categories.
