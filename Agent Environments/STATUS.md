# Agent environment and migration backup — 2026-11-04

User intent: move to another laptop without losing current agent preferences, skills, custom agents,
conversation history or active work. The user explicitly confirmed inclusion of project folders outside Laertes.

## Saved

- Current/: current Codex/Claude configs, global instructions, custom agents/skills/rules, installed-plugin metadata,
  plugin source bundles and workspace launcher source. Codex CLI 0.166.0; Claude Code 2.1.304.
- Three live MCP authorization values replaced with SET_LOCALLY. Shared instruction/skill symlinks materialized for recovery.
- Migration Backup/: encrypted history dataset, 248 files and 7 consistent SQLite backups.
- Migration Backup/: encrypted active-project dataset, 4,353 files, 1 SQLite backup and 6 symlinks.
- Selected project roots and exact capture times are recorded in PROJECTS-MANIFEST.json.
- Both datasets use the same separately stored recovery key. Thirteen encrypted chunks are below GitHub's per-file size limit.
- The original historical Claude/ and Codex/ archives remain available. No source project or active client configuration was changed.
- Protected odyssey-v2 and recursive Laertes data were excluded from project traversal. Reinstallable dependencies and live credentials are excluded as documented.

## Validation

- Current config.toml reserialized and parsed with TOML round-trip equality after redaction; current JSON settings parse successfully.
- The current snapshot has no live auth.json, .credentials.json, conversation-history JSONL or SQLite files.
- Source/private history databases were captured with SQLite's online backup API and passed quick_check.
- Encryption/decryption round-trip hashes matched for BOTH datasets.
- The published restore tool successfully restored BOTH datasets to private temporary directories and verified every preserved file/symlink.
- Every archive chunk and readable-snapshot file has a recorded SHA256.
- Gitleaks identified only two reviewed vendor false positives after live-header and public-example redaction:
  bundled JavaScript chained export initialization, recorded with file hashes in Current/SCAN-NOTES.json.
- No native client/application or project-runtime tests were performed; this task preserves backup bytes and migration data.

## Restore on the new machine

Read Current/README.md and Migration Backup/README.md. Transfer the recovery key separately, clone Laertes,
verify/decrypt both datasets, install/sign in to clients, close target apps before restoring databases,
and adapt local workspace paths while preserving transcripts. Keep target backups until the migrated clients and project files are verified.

The key lives outside Git at ~/.local/state/laertes-migration-recovery/; its filename is in the migration manifests.
Losing that key prevents decrypting these archives. This covers the named agent/project datasets, not an entire disk image.

## Target restoration — 2026-11-04, /home/titirshu

Verified all 2,391 Current snapshot files before adaptation. Restored personal Claude agents/skills, merged compatible Codex preferences, adapted home paths and rules, and linked both clients to the same Mannjal guidance/skill. Retained current system skills, account authentication and app-managed connectors. Reinstalled Ponytail 5.3.3 in both clients and ui-ux-pro-max/frontend-design through Claude's supported plugin manager. Installed Claude Code 2.1.304; Codex CLI is 0.166.0. The Impeccable engine handshake and workspace-helper tests pass. Playwright MCP is configured for Claude; redacted Dash/develnw authorization placeholders are not enabled.

Transferred the recovery key outside the repo with mode 600 and staged both decrypted datasets privately (mode 700). Every encrypted chunk, decrypted archive and internal manifest entry verified. Restored 4,359 project files/links with no existing-file conflicts and adapted six symlinks. Protected odyssey-v2 was not created or modified; use the verified saved source. All 385 source and 198 Dash documentation hashes verify. The legacy overall checker expects a capability document absent from this ZIP, so its historical all-pass claim cannot be reproduced.

A reviewed offline importer is installed at ~/.local/state/laertes-install/finish-history.py. A dry run matches all seven database schemas/migrations and produces 56 Codex threads while preserving current sessions. Original transcript text remains unchanged; only structured workspace/index paths are adapted. The user service laertes-history-import waits until Codex and Claude clients close before stopping the idle daemon and applying the merge. It snapshots target databases first, retains staging/backups, and records completion in ~/.local/state/laertes-install/history-import.done.json. This final live-history import and fresh-session verification are pending until the clients close. The service is enabled for subsequent logins too.

Current/new sign-ins are not overwritten. Claude and private MCP sign-ins still require local authentication. Logs, source archives, migration staging and target backups are retained. See ~/.local/state/laertes-install/audit.json for target evidence and remaining attended checks.

Later preference update: at the user's request for latest versions, Claude Code was updated to 2.1.318 and the latest update channel enabled. The source CLI version was 2.1.304. Codex 0.166.0 remains the vendor's latest stable version, preserving the validated history schema. Final history installation still waits for both clients to close.
