# Mannjal shared knowledge

Use this for every Mannjal/Dash lending program: gold, LAP, SBL, UBL, and other
products. It applies from workflow/specification design through implementation,
review, validation, and testing. Client policy stays in the selected program.

| Need | Read |
| --- | --- |
| Task-specific document selection and citations | [SOURCE-MAP.md](SOURCE-MAP.md) |
| Program method and evidence gates | `skills/mannjal-program-builder/SKILL.md` |
| Core schema, mapping, live code and backup provenance | `sources/README.md` |
| Current organization source inspection | `sources/odyssey-live/`, read-only in protected launches |
| Portable source backup | `sources/odyssey/` |
| Platform capabilities | `sources/system-capabilities/` and the skill's capability playbook |
| Dash runtime documentation | `sources/dash-mcp/README.md` |
| Cross-model handoff | `WORKFLOW.md` and the selected project's `STATUS.md` |

Read the index and skill first, then `SOURCE-MAP.md` to select documents and
specific sections for the task. Cite the exact sources actually read in the
project workflow/specification and implementation evidence. The entire folder is available; do not inject the whole codebase or
all references into context at once. Compare evidence against the target Dash
runtime and client requirements before implementation.

Before using program evidence, refresh the source backup with `mannjal-work refresh`
if a live Odyssey checkout is available. The model launch commands do this
automatically. Refresh copies source into Laertes; it never pulls, writes,
commits, or changes Git state in the organization repository.

Study material, application recovery backups, and completed program backups
are separate top-level folders in Laertes, not part of the active knowledge pack.

For program/workflow design, read
`skills/mannjal-program-builder/references/dash-capability-design-guide.md`.
Start with each actor's job, reduce navigation and repeated entry, make the next
action clear, and design missing-data, rejection and recovery paths. Consider
useful capability combinations, with target proof and measurable user benefit.
