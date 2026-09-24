# Laertes — personal recovery backup

This private repository is a snapshot of the local Mannjal agent setup and
program artifacts. Keep the repository private: conversations, program data,
and personal configuration are included.

## Layout

| Path | Contents |
| --- | --- |
| `Agent Environments/Codex/.codex/` | Codex configuration, rules, **all local skills**, installed plugin files, session history, and consistent SQLite state/memory snapshots. |
| `Agent Environments/Claude/.claude/` and `.claude.json` | Claude configuration, skills, installed plugin files, project conversations/memory, and user preferences. |
| `Programs/Gold Loan Program/` | Complete Gold Loan design folder, including masked documents, exports, CAM/BRE/UDC/RBAC/events, and its `.backup` folder. The Desktop and Mannjal Zenden copies were identical when backed up. |
| `References/` | Odyssey mapping-expression reference, core schema, and Mannjal platform-capability document. |

Live sign-in credentials (`.codex/auth.json` and
`.claude/.credentials.json`), temporary files, lock files, SQLite journal
sidecars, and regenerable catalog caches are intentionally not backed up.
They should not be restored or committed. The installed plugin *files* and
all skill files are included. Token-shaped strings found in two copied Codex
conversation logs were redacted; the originals were not changed. This is a
recovery snapshot, not an automatic sync of future local changes.

## On a new laptop

1. Install Codex and Claude Code, clone this private repository, and sign in
   to GitHub and each app separately. Do not copy old authentication tokens.
2. Ask Codex to compare this snapshot with the new machine before restoring.
   Restore `skills/`, rules, and needed configuration from the agent folders;
   review absolute paths and plugin compatibility before using them.
3. To recover conversations or Codex memory, close the app first and restore
   the relevant session/project files and SQLite databases only to a
   compatible version. Do not overwrite a live database.
4. Copy desired program folders from `Programs/`. Reconnect external services
   and verify program exports/actions in the new runtime.

OpenAI's [Codex configuration guide](https://learn.chatgpt.com/docs/config-file/config-basic)
documents the user-level `~/.codex/config.toml` location; the backup preserves
that relative layout.
