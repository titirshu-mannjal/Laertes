# Titu DA (DRAFT, not run on Dash)

Direct Assignment program: DA Deal and DA Pool Loan products. Role files are named exactly as the role keys (`da_*.exs`); Dash uses the file name as the role name.

| Folder | Contents |
|---|---|
| `DA Deal/` | `udc.exs`, `rbac/` (3 roles), `actions/` (Agreement Check, Disbursal Reconciliation, Pool Summary) |
| `DA Pool Loan/` | `udc.exs`, `rbac/` (5 roles) |
| `meta-flows/` | MF1 tape intake, MF2 document intake (replace `__ORIG__` per originator), MF3 pool decision |
| `Dashboards/` | DB1 Pool Explorer, DB2 Query Register, DB4 Exposure |
| `specification/` | build plan, traceability matrix, program map, and `CHANGES-from-build-plan.md` (read first) |

Product ids are set inside the MetaFlows (DA Deal `03bc0761-cb2a-46b2-9a93-4ddd0b9dfa9b`, DA Pool Loan `34186813-79d8-4e83-a4ae-42492b60f5b6`). Open items and unverified mechanisms are listed in `specification/CHANGES-from-build-plan.md`.
