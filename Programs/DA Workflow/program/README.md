# DA program build (DRAFT, not run on Dash)

| Folder | Contents |
|---|---|
| `deal/config/` | DA Deal `udc.exs` and 3 role files (`rbac_<role>.exs`; upload under the role name without `rbac_`) |
| `pool_loan/config/` | DA Pool Loan `udc.exs` and 5 role files |
| `deal/specification/`, `pool_loan/specification/` | copy of `DA-Build-Plan.md` (older than the changes file) and the traceability matrix |
| `metaflows/` | `mf1_da_tape_intake.exs`, `mf2_da_document_intake.exs`, `mf3_da_pool_decision.exs`; MF1 and MF2 need the originator code (`__ORIG__`) per originator |
| `actions/` | Deal checks (Agreement, Disbursal Reconciliation) and Pool Summary |
| `dashboards/` | DB1 Pool Explorer, DB2 Query Register, DB4 Exposure (no filters yet) |
| `reference/precedents/` | unmodified copies of the two Odyssey MetaFlows MF1 and MF2 were based on |
| `reference/not_in_program_map/` | LMS Handoff check and Pool Loan export, parked because the DA Program Map has neither |

Read `CHANGES-from-build-plan.md` first: it lists every difference from the plan, the sample-pack and program-map alignment, and what is unverified. Current state is in `../STATUS.md`.
