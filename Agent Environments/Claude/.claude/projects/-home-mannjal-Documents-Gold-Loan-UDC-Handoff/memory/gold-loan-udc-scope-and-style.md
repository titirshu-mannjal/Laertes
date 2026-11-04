---
name: gold-loan-udc-scope-and-style
description: "Titirshu's hard constraints on the Gold Loan UDC — scope, stage/task limits, 3 roles, and the terse code-first style"
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 6422f00b-f70f-42fa-8187-9cd9c3d523f2
  modified: 2026-08-12T10:47:08.218Z
---

Set on 12 Aug 2026 after reviewing v0.2 (15,339 lines) in Dash and rejecting it as
over-built and text-heavy. v0.3 is 2,489 lines.

**Scope:** origination **through disbursement only**, plus ONE lightweight release-of-pledge
review task. No auction, delinquency, renewal, unclaimed, grievance, RCU, insurance
sub-resource, e-sign or export actions unless asked for again.

**Limits:** max 6 stages · max 5–6 tasks per stage. Prefer fewer.

**Roles: exactly three** — `bc_sourcing` (the originator / BC), `lx_ops` (Lender X),
`admin`. Role tokens go in the UDC's `stages`; the RBAC `.exs` files are a SEPARATE
later step and must not be written until he says so.

**Style:** the file is configuration, not a document. No banner comment blocks, no
prose paragraphs, no version/partnership/regulation headers. The only comments he
wants are short provenance markers — notably `# core: <field>` showing a column came
from `master_schema.json`. He greps for `_ast` to find and edit an action, so every
action must be a plainly named top-level `<name>_ast`. Target comment ratio under ~12%.

**Prefer core columns over UDFs.** Data must land on the real resource columns so it
appears in the platform's own left-nav side sections (Borrowers, Loan Requirement,
Sanction Details …) without duplication. A UDF is only for something
`master_schema.json` has no column for.

**Why:** he is the author of the policy and the program — he does not need the
reasoning restated back to him, he needs an editable configuration file.

Related: [[dash-udc-known-platform-bugs]] · [[dash-udc-attested-modules]]
