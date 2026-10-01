# Mannjal shared knowledge

This repository is the shared knowledge used by local Claude Code and Codex.
The initial Mannjal skill is preserved byte-for-byte in `archive/original-shared-skill`. Both applications'
personal skill paths point to `skills/mannjal-program-builder` in this folder.

Program files belong in `~/Mannjal-Programs`, outside this repository.

## Create and continue a program

```bash
mannjal-work new SBL-Client-A
mannjal-work claude SBL-Client-A
mannjal-work codex SBL-Client-A
```

The first command creates a private folder (mode 700), a starting `STATUS.md`,
and `AGENTS.md`/`CLAUDE.md` links to the shared `WORKFLOW.md`. The other commands
open the chosen model in that folder, explicitly pass the shared knowledge as
an additional accessible directory, and ask it to read the handoff and latest
skill. Normal tool approvals remain enabled. Both models run inside a bubblewrap
namespace that mounts Odyssey read-only; startup fails rather than falling
back if that protection cannot initialize. Codex uses `--no-daemon` so its
local server stays inside that namespace. Existing folders are never
overwritten by the creation command.

You can also open either model directly in a program folder. To permit shared
knowledge edits, include `--add-dir /home/mannjal/Mannjal-Knowledge`. The helper
does this automatically. The additional directory does not grant Dash access.

Place client requirements in the program folder, then tell the model the scope.
Keep `STATUS.md` current when switching models. Knowledge commits and relevant
uncommitted changes are recorded in the handoff; changing a skill mid-build
requires checking its effect on completed work.

## Check installation

```bash
python3 -B ~/Mannjal-Knowledge/scripts/check_setup.py
```

This verifies the archived original skill/source bytes, both app links, bidirectional
writes, source access, validator entry points, and the program helper including
its rejection of existing folders and paths outside the program root. It does
not run paid model requests or live Dash actions. It also verifies the working source provenance and rejects write-open on
Odyssey files without writing any data. Refresh source hashes when copies
are intentionally updated.

## Save and back up knowledge

```bash
cd ~/Mannjal-Knowledge
git status --short
git diff
git add skills WORKFLOW.md templates scripts sources
git commit -m "Describe the verified knowledge update"
git push origin HEAD
```

Review staged changes with `git diff --cached` before committing. The initial
setup uses a local author identity only if no Git identity is configured;
it does not change your global Git settings. Push sends committed changes to
the existing Laertes repository. It is not required for local sharing.

No periodic push or automatic source refresh has been configured. The models
are instructed to record handoffs and proven reusable lessons, but these are
instructions rather than a guarantee that every model response updates files.

See `sources/README.md` for controlled-copy and historical-snapshot boundaries, and
`SETUP-MANIFEST.json` for the original hashes and rollback backup location.

## Roll back installation

Stop active model sessions first. Move the installed skill links aside and
restore `backup/skill` to `~/.codex/skills/mannjal-program-builder`. Remove the
Claude skill link. Restore `backup/capabilities` to its original location after
moving its installed link aside. These backups are pre-installation originals;
preserve any later knowledge edits before restoring them. Remove the launcher
link only if it still points to this repository. Program data is separate and
can be kept.

This setup supports local Claude Code and Codex on this machine. Cloud sessions
need their own checkout and skill registration; absolute local links do not
provide cloud synchronization.

## Protected organization source

All working schema, mapping, and capability references now live in knowledge.
Use `mannjal-work claude NAME` or `mannjal-work codex NAME` to obtain an outer
OS read-only mount for `/home/mannjal/odyssey-v2`, including `.git`. The launcher
and application configuration files are read-only during these sessions too.
The shared skill and workflow prohibit local or remote organization changes.

User-level Codex permission defaults deny Odyssey access. Claude file tools
have Read/Edit deny rules, with corresponding sandbox deny paths ready if its
native sandbox is enabled. Its native sandbox is not enabled by this setup:
the required `socat` package is absent, and the outer launcher already enforces
local filesystem protection without installing another dependency. Start new sessions
for settings to take effect. Do not launch with overridden safety settings or
use external processes/services to change organization source. Existing
sessions and other applications are outside the new launcher's namespace; the
launcher is the enforced route for this workflow. It does not claim to prevent
remote API changes by unrelated services or a human outside this workflow.

[Codex permission profiles](https://learn.chatgpt.com/docs/permissions) and
[Claude sandbox settings](https://code.claude.com/docs/en/sandboxing) document
the application-level protections. The outer read-only mount supplies an
additional independent local filesystem boundary.

Both user-level instruction files, `~/.codex/AGENTS.md` and
`~/.claude/CLAUDE.md`, point to the shared `AGENT-GUIDANCE.md`. This gives new
sessions the protected-repository rule and current shared-reference paths even
when they start outside a program folder.
