# Shared Mannjal work

Applies to every Mannjal product, including Gold, LAP, SBL, UBL, and other
programs, from workflow design through implementation and testing. Shared knowledge is at
`/home/titirshu/Mannjal-Knowledge`; client work stays under
`/home/titirshu/Mannjal-Programs` and must not be added to the knowledge repository.

At the start of work:

1. Read this project's `STATUS.md`, requirements, specification/workflow, and
   recorded decisions. Continue from evidence in those files; do not assume a
   previous conversation's contents are available.
2. Read the shared `INDEX.md`. Load the latest `mannjal-program-builder` skill from the shared folder and
   only the references needed for the current task. Use the same skill for
   design, implementation, review, and validation.
3. Record the knowledge Git commit and any relevant uncommitted changes in
   `STATUS.md`. If knowledge changed since the preceding phase, assess its
   effect on completed work and rerun affected checks before proceeding.
4. Read `sources/README.md` in shared knowledge. Use its read-only live source or refreshed backup, schema,
   mapping reference, capability documents, and provenance. Confirm required
   Dash tool access and applicability to the target runtime.
5. The organization repository `/home/titirshu/odyssey-v2` is protected.
   Never modify its files, permissions, Git state, or remote source through
   any tool. Never bypass protection or request write access. All required
   shared evidence is indexed inside knowledge. The live symlink is read-only
   during protected launches; refreshed source copies supply offline backup.
   Run `mannjal-work refresh` before using source evidence if launching
   directly; never pull Odyssey yourself. Record missing evidence as a blocker. Run model sessions through `mannjal-work` for OS write protection.

During work:

- Keep client policy, thresholds, roles, applications, and outputs in this
  program folder. Follow the existing skill's evidence and approval gates.
- After meaningful progress and before handing off or ending a turn, update
  `STATUS.md` with completed files, exact validation evidence, decisions,
  uncertainties, and the next concrete action. Create `DECISIONS.md` only when
  decisions need more space; link it from the status file.
- Default to one active writer per project. When parallel work is explicitly
  requested, use separate files or branches and reconcile changes before handoff.
- When a lesson is demonstrably reusable, update the relevant shared reference
  with evidence, prerequisites, and scope. Do not promote a single client's
  policy or unverified model inference into a shared system rule.
- For changed scripts, run an appropriate deterministic check. Review the Git
  diff before recording a checkpoint. Do not claim Dash or production testing
  passed unless it actually ran.
- Commit only reviewed knowledge changes. Push only on an explicit backup
  request; never include program folders, credentials, or unrelated changes.

The user may choose either model for any phase. These files are the handoff,
not a requirement to copy conversation histories between models.

For program/workflow design, read
`skills/mannjal-program-builder/references/dash-capability-design-guide.md`.
Start with each actor's job, reduce navigation and repeated entry, make the next
action clear, and design missing-data, rejection and recovery paths. Consider
useful capability combinations, with target proof and measurable user benefit.

Use shared `SOURCE-MAP.md` to select task-specific documents/sections. Cite
actual source paths and headings or JSON keys in the project specification and
implementation evidence. Keep source citations separate from runtime test proof.
