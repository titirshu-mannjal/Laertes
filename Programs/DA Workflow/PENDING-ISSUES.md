# DA Workflow – Pending Issues

Issues reported by the user, logged for later. **Do not fix until the user says to execute this file.**
On execution: work top to bottom, fix, test on Dash, then mark each item Done with the date and evidence.

| # | Logged | Issue | Status |
|---|---|---|---|
| 1 | 2026-10-09 | Pool decision override wipes the loan (still happening) | Open |

---

## 1. Pool decision override wipes the loan (still happening)

**Reported:** 2026-10-09, after the 10:35 fix.

**What the user saw:**
- The user set the pool decision override on a loan in DA Pool Loan and saved.
- The loan then disappeared from the deal's pool preview: **19 loans instead of 20**.
- Deal: most likely DA-ORGY-013 (check which deal and which loan).

**What we know so far:**
- The DD form (and the 3 deal forms) save only their own fields, so they replace the whole udfd. A wiped loan loses `deal_code` and drops out of every deal view.
- Fix 1 (09:50) did not work: a direct merge in `udv` that read the saved record.
- Fix 2 (10:35) also did not work in the UI:
  - it uses `Ecto.Changeset.prepare_changes`, so the merge runs at write time;
  - a server test with real saves kept every field;
  - all 198 tasks were refreshed.
- Conclusion: a real UI save through `table_form` → `action_form` → `ProductApplicationLive.FormComponent` most likely **does not apply our `udv` at all**.
- See STATUS.md ("Fix 2") and KF-030 in known-failures.md.

**Next steps when executing:**
1. Read the affected loan (field count, `updated_at`) and confirm it was wiped. Restore it, and check the deal too.
2. Stop depending on `udv`. Options:
   - **a.** Pass `udv` the Ardent way: a `live_component` with `application`, `udf` defs and `user_layout`, not `module_assigns` inside `action_form`.
   - **b.** Use `CompoundFormComponent` with our own `update_with_audit_log_func`, which merges udfd itself (contract found: `data`, `layout`, `udf_schema`, `generate_changeset/3`, `update_with_audit_log_func/2`, `struct_module`).
   - **c.** As a safety net, have the views and MF2 repair a wiped record from a backup.
3. Prove it with **one real UI save**, checking the field count before and after, before telling the user it is fixed.
4. Apply the same fix to the deal forms: terms, shortlist criteria, agreement, payment.
5. Refresh the stored task actions (`program/tools/refresh_task_actions.exs`) and update STATUS.md and KF-030.
