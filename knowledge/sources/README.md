# Shared knowledge sources

Use these files from `/home/mannjal/Mannjal-Knowledge`; both models access the
same files through the shared skill links and project instructions.

| Path | Use |
| --- | --- |
| `sources/odyssey/master_schema.json` | Controlled core-schema evidence for fields, entities, types, and relationships. |
| `sources/odyssey/mapping fields.ex` | Candidate mapping expressions; verify against schema, template, and target runtime. |
| `sources/odyssey/PROVENANCE.json` | Original repository commit, copy time, and SHA-256 hashes. |
| `sources/system-capabilities/` | Original Mannjal platform capability document. |
| `skills/mannjal-program-builder/references/` | Standards, proven lessons, evidence policy, and validation guidance. |
| `sources/snapshots/odyssey/` | Historical setup-time backup, retained for recovery rather than working reference. |

The schema and mapping are independent copies, not links into organization
source. The skill's `references/mapping fields.ex` links only to the copy
inside this knowledge folder. The organization repository is never a writable
workspace or a source to edit. Its old `sources/odyssey-live` link was removed.

The source copies are authoritative only for the recorded source/version.
Verify target Dash runtime separately. They do not update automatically when
Odyssey changes. If they become stale, record the gap and ask the human to
supply refreshed evidence. Do not pull, checkout, generate files, change Git
state, or write into Odyssey to obtain it. A human can refresh these copies
and update provenance without modifying organization source.

The old capability-document location still points to `sources/system-capabilities/`
for compatibility. All active skill instructions use this knowledge path.
