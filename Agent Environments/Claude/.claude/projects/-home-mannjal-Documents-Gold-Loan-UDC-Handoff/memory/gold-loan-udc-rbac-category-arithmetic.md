---
name: gold-loan-udc-rbac-category-arithmetic
description: "Hard constraint on how many tasks a Gold Loan UDC stage can hold, because RBAC grants by (stage x category)"
metadata: 
  node_type: memory
  type: project
  originSessionId: 6422f00b-f70f-42fa-8187-9cd9c3d523f2
  modified: 2026-08-12T06:13:20.691Z
---

Dash grants task rights by **(stage × category)**, never by task key. In the
Gold Loan UDC that produces two constraints that bound the whole journey design:

1. **Each task in a stage must have a DISTINCT category**, otherwise two tasks
   collapse into one grant and `tests/rbac_tests.exs` §6 reports a privilege
   leak. There are only nine categories (`data_capture` `processing`
   `validation` `documentation` `assessment` `verification` `approval`
   `generation` `technical`), so **a stage holds at most 9 tasks**.

2. **`data_capture` may appear on exactly one task in the entire file** — the
   BC sourcing task. `tests/run_tests.exs` §3 asserts that the set of tasks
   reachable through any BC-held category equals exactly the set of BC tasks.
   Giving a second task `data_capture` silently hands the Business
   Correspondent reach into it and breaks the compliance partition.

**Why:** RBI named BC custody, BC appraisal and fintech KYC as irregular
practices on 30 Sep 2024, so the partition is the regulatory core of the
design, not a nicety.

**How to apply:** before adding a task, list the categories already used in
that stage and pick a free one; if the stage is full, the work belongs in a
different stage or a new one. Never reach for `data_capture`.

Related: [[dash-udc-attested-modules]]
