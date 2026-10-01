# Laertes — shared Mannjal knowledge and recovery archive

This repository is private. It contains internal references, historical
conversations, configuration snapshots, and existing program backups.

| Folder | Purpose |
| --- | --- |
| `knowledge/skills/mannjal-program-builder/` | Active shared skill; both local models use these exact files. |
| `knowledge/sources/` | Capability originals, controlled Odyssey copies, provenance, and historical backup snapshots. |
| `knowledge/WORKFLOW.md` | Shared handoff and evidence instructions for program projects. |
| `knowledge/scripts/` and `knowledge/templates/` | Project creation, model launch, verification, and handoff template. |
| `knowledge/skill-library/claude-account/` | Preserved account-downloaded skill packages; organized for reference/recovery, not automatically installed. |
| `knowledge/study-material/` | Existing credit and computing study material, preserved unchanged. |
| `program-backups/` | Previously committed program artifacts, preserved unchanged. New active client work stays outside this checkout. |
| `archive/agent-environments/` | Historical Claude/Codex configuration, sessions, memory, system skills, and plugin snapshots. Not active knowledge or a live sync. |
| `archive/RECOVERY-BACKUP-README.md` | Original recovery README, retained as historical documentation; its old folder names predate this reorganization. |

Read [the working guide](knowledge/README.md) to create a program, switch models,
check installation, and back up updates. Read [the source index](knowledge/sources/README.md)
for current-source and snapshot boundaries.

Local installation: this checkout lives at `~/Laertes`, and
`~/Mannjal-Knowledge` points to its `knowledge/` folder. Active projects live at
`~/Mannjal-Programs`, outside this Git checkout. Only the Mannjal Program Builder
skill is connected to both applications; account/system/plugin skills are kept
as recovery material and are not silently activated.

The initial skill is retained in `archive/original-shared-skill`; working instructions now reference knowledge copies and protect Odyssey. Original source bytes were verified. `knowledge/SETUP-MANIFEST.json`
records the initial hashes and local rollback backup location.
`archive/REORGANIZATION.json` maps every pre-existing tracked file to its new
location and verifies that its contents were preserved. Existing files are
moved, not discarded. This migration does not rewrite Git history.

The account-synced manifest in the archive describes the old downloaded skill
paths. Recover its skill packages from `knowledge/skill-library/claude-account/`
rather than copying that cache directly into a live account sync directory.

Live sign-in credentials are excluded. Configure authentication and Dash MCP
separately on each machine; archived settings are not automatically restored.
