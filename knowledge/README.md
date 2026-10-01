# Shared Mannjal knowledge

The canonical folder is `~/Laertes/knowledge`. `~/Mannjal-Knowledge` is only a
convenient symlink to it. Both models' installed Mannjal skill and global
instructions point here, so edits from either model reach the same files.
Study Material, Agent Environments and Programs remain separate repo folders.

## Install and use

Installation on this machine is already complete. To reinstall the links:

```bash
python3 ~/Laertes/knowledge/scripts/workspace.py install
mannjal-work new My-Program
mannjal-work claude My-Program
mannjal-work codex My-Program
```

Installation requires Python 3, Git, bubblewrap and the model CLIs. It refuses
to overwrite conflicting files. On another machine, configure model sign-in
and Dash MCP separately; archived credentials/settings are not restored.

The workflow supports Gold, LAP, SBL, UBL and any other lending product.
Creation makes a private folder under `~/Mannjal-Programs` with linked
`AGENTS.md`/`CLAUDE.md` instructions and `STATUS.md`. Put requirements and
outputs there. Both launch commands pass access to shared knowledge, supply a
startup instruction to load its index and skill, and read the same handoff.
Update `STATUS.md` before switching models. Completed program backups remain
in `~/Laertes/Programs`; active program folders are not automatically committed.

The models' global instruction files route any Mannjal task to the same index
and skill, including workflow-only requests. The index routes relevant source,
capabilities, standards and stored Dash docs. The full folder is available;
relevant files are loaded progressively rather than consuming the whole context.
Restart existing sessions after installation or guidance changes.

## Read-only source and backup

The local `sources/odyssey-live` link follows human updates to `~/odyssey-v2`.
A symlink itself has no independent read-only permission. The launcher runs
both models inside bubblewrap with Odyssey, including `.git`, mounted read-only.
This also blocks writes through the symlink. It fails if protection cannot
initialize; Codex's server stays inside the namespace using `--no-daemon`.
The launcher and model configuration files are read-only during the session.
Application restrictions allow source reads and prohibit edits. Shared
instructions prohibit Git or remote organization changes as well.

Always use `mannjal-work` for the enforced local protection. Bare launches and
already-running sessions do not gain its OS boundary. Other applications and
humans outside the session remain able to maintain the original checkout.

```bash
mannjal-work refresh
mannjal-work backup
python3 -B ~/Mannjal-Knowledge/scripts/check_setup.py
python3 -B ~/Mannjal-Knowledge/scripts/test_workspace.py
```

Protected launches refresh the tracked source copy automatically. `refresh`
only copies local evidence into knowledge; it never pulls or edits Odyssey.
`backup` refreshes, commits current knowledge changes and pushes to Laertes;
it refuses unrelated staged files. Review knowledge changes before running it.
It does not commit Study Material, program backups or agent environment backups.
Local sharing needs no push; push provides off-machine recovery. No background
push timer is installed. See `sources/README.md` for provenance and Dash scope.

Checks verify original archived bytes, links, shared edits, source/doc hashes,
project creation, refresh consistency and local read-only protection. They do
not make paid model requests or perform Dash application mutations.

The original skill is preserved in `../archive/original-shared-skill` and initial
installation hashes/backups are recorded in `SETUP-MANIFEST.json`. Local links
are for this machine; cloud sessions need their own checkout and installation.
