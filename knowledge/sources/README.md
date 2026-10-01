# Knowledge sources

`sources/system-capabilities/` holds the original capability documents. The old
`/home/mannjal/Mannjal Zenden/System Capability` location points here, so either
path edits the same documents. These files are included in the knowledge backup.

`sources/odyssey-live` points to `/home/mannjal/odyssey-v2`. This link is ignored
by Git: Odyssey remains the authoritative live repository, unchanged by setup.
The original skill's absolute schema reference still works.

`sources/snapshots/odyssey/master_schema.json` is the setup-time backup snapshot.
Its source, date, and hash are in `SETUP-MANIFEST.json`. Treat it as historical
evidence, not as proof that the running Dash system uses the same schema.

To refresh the schema backup deliberately:

```bash
cp /home/mannjal/odyssey-v2/master_schema.json ~/Mannjal-Knowledge/sources/snapshots/odyssey/master_schema.json
```

Record the new source date/version in this file and review the diff before
committing. The initial-baseline verification will then correctly report that
the snapshot has changed.
