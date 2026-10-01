---
name: dash-udc-known-platform-bugs
description: "Three Dash UDC defects observed in production and their fixes — dead udv, options prompt rendering as an option, and email capturing the signed-in operator"
metadata: 
  node_type: memory
  type: reference
  originSessionId: 6422f00b-f70f-42fa-8187-9cd9c3d523f2
  modified: 2026-08-12T10:47:21.035Z
---

All three were reported from a live Dash upload on 12 Aug 2026 and are confirmed
against the reference files.

**1 · Validation does nothing if `udv:` is commented out.** Counted with
`grep -c '^\s*udv:'` vs `grep -c '^\s*#\s*udv:'`:

| file | live | commented |
|---|---|---|
| `UBL_udc.exs` | 97 | 0 |
| `UDV_udc - Copy1.exs` | 59 | 0 |
| `udc.exs` (the gold-loan draft) | **0** | **41** |

So `udc.exs` saves anything. UBL is the correct wiring: `udv: <closure>` inside
`module_assigns` on **all three** paths — `action_form`, `on_new`, `on_edit`.
Passing one shared `assigns` map to all three satisfies this in one line.
The reduce must also handle `:error` from `Map.fetch/2`, not just
`{:ok, blank}` — `udc.exs` omits that branch, so a field nobody ever touched
passes even when the closure is live.

**2 · `prompt` on an `options` UDF is the dropdown PLACEHOLDER, not a label.**
UBL uses `"Select Status"` 29 times, `"Select Option"` 10 times. Writing a
question there ("How was this customer sourced?") renders the question as a
selectable option row.

**3 · An exposed `email` field on the borrower layout captures the signed-in
operator.** The platform stamps the current user into `assigned_to_meta` (read at
`UBL_udc.exs:7726`), and the operator's own name and work address end up on the
borrower record. Fix: filter `email` out of the `sole_proprietorships` UDL.

Related: [[gold-loan-udc-scope-and-style]]
