# Full agent history migration

This archive preserves the current **Codex and Claude histories and local conversation/session data**, and active project working files, alongside the
readable settings/skills/plugin snapshot in `../Current/`. It was added specifically so moving to another laptop
retains the work history rather than restoring preferences alone.

## What is inside

- Codex conversation/session files, prompt history, session index, UI/global state, imported-session metadata,
  memories, goals, queue, state/thread databases, stored visualisations and persistent local history data.
- Claude project conversations, file-history snapshots, sessions, state/jobs/tasks/plans where present, and prompt history.
- An internal inventory with a hash for every preserved file.
- Seven SQLite databases were copied with SQLite's online backup API, including committed WAL data, and passed quick_check.
- Snapshot totals and capture time are in MANIFEST.json. The source applications were left running;
  conversations added after this capture belong to a later backup.

The archive uses **OpenPGP AES-256 encryption**, because chat history can contain private business information or secrets typed in past conversations.
The live `auth.json`/`.credentials.json`, cookies/browser profiles, transient bridge/socket/lock files and sign-in tokens are not the migration method.
Fresh client sign-in may be required on the new machine. The encrypted history itself must still be treated as private.

## Save the recovery key before leaving this laptop

The recovery key is deliberately **outside Git**, in the source account's:

`~/.local/state/laertes-migration-recovery/`

MANIFEST.json identifies its exact filename. Copy that key file to a trusted USB drive or private password manager,
then transfer it to the new laptop separately from the repository. Keep its permissions private (`chmod 600`).
**Without this recovery key, the encrypted history cannot be recovered from the repo alone.**
Do not paste it in chat, add it to Laertes, or store it beside the encrypted files in Git.

## On the new laptop

1. Clone Laertes and transfer the recovery key separately.
2. Install GnuPG, zstd, tar and Python if needed: `sudo pacman -S --needed gnupg zstd tar python`.
3. Restore to a NEW staging directory outside the repo:

```bash
python3 'Agent Environments/Migration Backup/restore-history.py' \
  --key-file "$HOME/.local/state/laertes-migration-recovery/KEY-FILENAME-FROM-MANIFEST.key" \
  --output "$HOME/.local/state/restored-agent-history"
```

The tool verifies every encrypted chunk, decrypts into a private temporary area, checks the archive hash,
extracts it with private permissions, and verifies every history file. It never overwrites the target account's live history.

4. Read `../Current/README.md` and install/sign in to the appropriate Codex/Claude clients.
5. Close BOTH target applications and stop their background processes before replacing their databases.
   Back up the target's existing profiles, including any new conversations created there.
6. With the applying AI, restore `Codex/.codex/` and `Claude/.claude/` history contents from the decrypted staging area
   into the corresponding target folders, keeping fresh sign-in files untouched. Restore the reviewed preferences/skills from Current separately.
7. If username/home or project paths differ, update the clients' structured workspace/index records carefully.
   Preserve original conversation transcripts and keep the decrypted staging copy as recovery evidence.
   Client schema versions may require a supported import/migration; do not blindly replace a newer live database.
8. Reopen the clients and verify old conversations, skills, agents, project links and preferences before deleting any backups.

The original `Codex/` and `Claude/` folders under Agent Environments remain older archives.
The **projects** dataset contains home-relative working folders: Mannjal-Programs, Mannjal Zenden, Documents/Codex,
Projects, linux-lab, web-lab, taskapp, zmq-labs, mystuff, the study folders referenced by agent sessions,
Claude scratch workspaces and the Chrome build recipe workspace. PROJECTS-MANIFEST.json lists the selected roots.
The protected odyssey-v2 checkout and recursive Laertes clone are excluded. Source .git data is retained for working repositories;
node_modules, virtual environments, cloud/SSH credential stores, live .env files, runtime locks and downloaded package archives are excluded.
Reinstall dependencies and supply fresh environment secrets on the target.

Restore working files separately, using the **same recovery key**:

```bash
python3 'Agent Environments/Migration Backup/restore-history.py' \
  --dataset projects \
  --key-file "$HOME/.local/state/laertes-migration-recovery/KEY-FILENAME-FROM-MANIFEST.key" \
  --output "$HOME/.local/state/restored-project-files"
```

Working folders appear under `UserHome/` using their original home-relative layout. Inspect and copy them into the target home
with backups; review absolute symlinks, project paths, local Git remotes and client/schema versions first.
Both datasets are snapshots, not a whole-disk image. Live service databases, browser sign-ins and files outside the listed roots
must be handled separately if they are also needed. The existing Laertes clone contains the other committed materials and Arch setup.
