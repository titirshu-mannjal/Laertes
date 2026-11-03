# Current Codex and Claude environment

Captured on **2026-11-04** from the current source account. This refresh changes only the Laertes backup.

For conversations, history and databases, also restore the encrypted [Migration Backup](<../Migration Backup/README.md>). The key must be transferred separately.

## Contents

- **Codex/.codex/**: current parsed/validated config.toml, global AGENTS.md, rules, system/custom skills and plugin source bundles.
- **Claude/.claude/**: current settings.json/settings.local.json, global CLAUDE.md, custom agents and skills,
  installed plugin/marketplace metadata and plugin sources.
- **Claude/.claude.json**: selected installation/update preferences and project MCP definitions, with authorization removed.
  Account identity, onboarding/trust records, experiments, usage statistics and conversation state are excluded.
- **Tools/mannjal-work**: a source copy of the workspace launcher. Its authoritative maintained version is
  `knowledge/scripts/workspace.py` in Laertes; restore the launcher as a link to that file.
- **MANIFEST.json**: exact CLI versions, file hashes, source-link information, redacted field names and exclusions.
- **SCAN-NOTES.json**: any explicit changes/exclusions needed to keep public example strings and generated runtime code out of credential backups.

The original active authorization headers are replaced with **SET_LOCALLY**. No password, OAuth login file,
API header value, live environment, browser profile, chat history or SQLite session database is refreshed into this snapshot.
Original live settings are not altered. Dependencies and generated Git history/node_modules are omitted;
large app-server executables are supplied by a fresh vendor installation.

## Restore with an AI

Tell the AI:

> Read `Agent Environments/Current/README.md` and MANIFEST.json. Restore these agent preferences, custom skills,
> agents and protected-workspace setup for this account. Inspect installed versions and current settings first,
> back up replacements, adapt local paths, and obtain fresh sign-ins. Never copy runtime credentials or enable
> a placeholder MCP authorization value as if it were a valid credential. Keep the organization repository protected.

1. Install current official Codex and Claude clients for the target machine. Compare the captured versions with the target's
   supported settings schema. Source-machine permissions and sandbox choices are recorded as preferences; review them before activation.
2. Back up the target's existing agent configuration. Merge reviewed settings and custom instructions rather than overwriting
   an active account's sign-in files. Adapt `/home/mannjal`, project paths and package/cache versions to the target.
3. Recreate the shared Mannjal knowledge aliases and instruction/skill links using the existing `knowledge/` setup guidance.
   AGENTS.md and CLAUDE.md originally linked to `~/Mannjal-Knowledge/AGENT-GUIDANCE.md`; the snapshots are materialized for recovery.
   Both custom Mannjal skill links originally pointed to `~/Mannjal-Knowledge/skills/mannjal-program-builder`.
4. Link `~/.local/bin/mannjal-work` to the target clone's `knowledge/scripts/workspace.py`. Follow the knowledge workspace protection
   guidance before any lending-program work. Never modify the protected Odyssey checkout, its permissions, Git state or remote.
5. Restore custom Claude agents and the Impeccable skill resources. Respect executable architecture and license requirements;
   native tools may need the original supported build for another OS/CPU. Saved plugins retain their license/source files.
6. Reinstall plugins from the recorded marketplaces/plugin IDs with the target client's supported plugin manager.
   The source caches are recovery/reference material, not a reason to force old vendor runtime bundles into a newer app.
   Codex curated app connectors and browser bridges must be recreated by the current app and authenticated by the user.
7. Review Codex's desktop-generated `node_repl` MCP entry and its runtime paths against the new app installation.
   Let the app regenerate its bridge configuration instead of blindly restoring old package paths.
8. Sign in locally. Re-enter MCP authorization through the user's chosen secure local setup;
   `SET_LOCALLY` is a redaction marker and will not authenticate. Do not put real credentials back into Git.
9. Start fresh sessions and confirm model/preferences, skills, hook commands, plugin availability and workspace protection.
   Check that custom hook/tool paths resolve. A snapshot integrity check does not prove account access or target runtime behaviour.

Historical conversations remain in the older archive folders. Current account sessions, cookies, token stores and runtime databases
are intentionally managed by each client's own installation rather than synchronized through Git.
