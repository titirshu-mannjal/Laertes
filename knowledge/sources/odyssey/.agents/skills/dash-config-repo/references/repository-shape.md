# Minimal repository shape

Use the existing repository layout when one exists. For a new repository, begin with only the records that are actually maintained:

```text
deployment-name/
└── product-name/
    ├── udc.exs
    ├── actions/
    │   └── review.exs
    ├── events/
    │   └── application-created.exs
    ├── roles/
    │   └── reviewer.exs
    └── workflows/
        └── review.exs
```

Environment-scoped dashboards and MetaFlows may sit beside product directories only when this repository manages them:

```text
deployment-name/
├── cron/
│   └── daily-maintenance.exs
├── dashboards/
│   └── operations.json
└── meta-flows/
    └── intake.exs
```

Do not create empty directories, index files, generators, shared helper modules, or a second schema. Add a directory when its first real stored record is added. Keep deployment-specific source separate when the connected environments genuinely differ.
