# DA program build (DRAFT, not run on Dash)

| Folder | Contents |
|---|---|
| `deal/config/` | DA Deal `udc.exs` and 3 role files (`rbac_<role>.exs`; upload under the role name without `rbac_`) |
| `pool_loan/config/` | DA Pool Loan `udc.exs` and 5 role files |
| `deal/specification/`, `pool_loan/specification/` | copy of `DA-Build-Plan.md` (older than the changes file) and the traceability matrix |
| `metaflows/` | `mf1_da_tape_intake.exs` (tape and documents in one run; needs the originator code `__ORIG__` per originator) and `mf2_da_pool_decision.exs` (preview, apply, assign) |
| `actions/deal/` | Deal Insights: Pool Intake (pool screening results), Pool Review (A2, with the results) and Final Cut (A3) |
| `actions/pool_loan/` | Pool Loan BRE: one script, Loan Review (screening and due diligence). Bindings in `actions/BINDINGS.md` |
| `dashboards/` | DB1 Pool Explorer, DB2 Query Register, DB4 Exposure (no filters yet) |
| `reference/precedents/` | unmodified copies of the two Odyssey MetaFlows the build was based on |
| `reference/superseded/` | the separate document MetaFlow, no longer used because documents arrive with the tape |
| `reference/not_in_program_map/` | LMS Handoff check and Pool Loan export, parked because the DA Program Map has neither |

Read `CHANGES-from-build-plan.md` first: it lists every difference from the plan, the sample-pack and program-map alignment, and what is unverified. Current state is in `../STATUS.md`.

`PROCESS-COVERAGE.md` maps the demo document and program map to what is built.
`CAPABILITY-CHECK.md` compares the build with the platform capability documents.
