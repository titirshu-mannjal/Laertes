# Shared knowledge sources

Both models use the same files through `~/Mannjal-Knowledge`, an alias for
`~/Laertes/knowledge`. Start with `../INDEX.md` and load the relevant evidence.

| Path | Use |
| --- | --- |
| `odyssey-live/` | Ignored local symlink to the organization checkout; current source inspection, read-only in protected sessions. |
| `odyssey/` | Git-backed working-tree copy of tracked Odyssey source plus local schema and mapping. No organization Git metadata. |
| `odyssey/master_schema.json` | Core fields, entities, types and relationships; refreshed before model launch. |
| `odyssey/mapping fields.ex` | Candidate expressions; verify schema, template and target runtime. |
| `odyssey/PROVENANCE.json` | Source commit, worktree status, UTC copy time, exclusions and file SHA-256 hashes. |
| `system-capabilities/` | Original platform capability document. |
| `dash-mcp/README.md` | Index of 198 reusable documentation responses pulled from Dash MCP, with exact calls and hashes. |
| `../skills/mannjal-program-builder/references/` | Standards, scoped lessons, evidence policy and validation guidance. |
| `snapshots/odyssey/` | Historical initial schema/mapping snapshots for recovery. |

A human pull of Odyssey immediately changes what the live symlink reads.
`mannjal-work claude NAME` and `mannjal-work codex NAME` refresh the backed-up
copy before launching. `mannjal-work refresh` does the same without launching;
`mannjal-work backup` refreshes, commits knowledge and pushes to Laertes.
Nothing pulls or writes to organization source. Git does not follow a symlink
and back up its target: the copy supplies the actual personal-repository backup.
The local live link is ignored so another machine does not inherit a broken
absolute link; `mannjal-work install` recreates it when the checkout exists.

Refresh rejects external source symlinks, excludes credential-like filenames,
checks consistency before replacing the previous copy, and records exclusions.
The backup includes tracked working-tree source and the two supplied local
references, not arbitrary untracked files or the organization Git history.
Use the last recorded copy offline. Copied source and MCP docs establish their
recorded version only; verify exact target runtime and integration API contracts.
The skill's mapping link points to the refreshed copy inside knowledge.
