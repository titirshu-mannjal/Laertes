---
name: dash-dashboard-authoring
description: Design, author, validate, execute, create, update, preview, import, export, and diagnose portable Dash dashboards. Use for dash_dashboard JSON, dashboard queries, query cards, filters, visualization_config, chart selection, geographic dashboards, dashboard layout, or the complete visualization gallery.
---

# Dash Dashboard Authoring

Read the root `AGENT.md` and use `$dash-config-repo` discipline.

Read [references/minimal-dashboard.json](references/minimal-dashboard.json) for a complete synthetic portable dashboard. For all dashboard chart types, use the live `get_dashboard_visualization_gallery` result instead of storing a stale 91-card copy.

## Discover before authoring

1. Call `describe_dashboard_format`.
2. Call `list_queryable_tables`.
3. Read existing dashboards only when relevant; validate them before reuse.
4. Use `recommend_visualization` for a genuine data/intent choice.
5. Use `get_dashboard_visualization_gallery` only when an all-types reference is needed.

The live format/catalog overrides local or saved examples.

## Use portable version 1 JSON

Set `format: "dash_dashboard"` and `version: 1`. Use string keys. Keep queries, cards, filters, and mappings explicit.

- Use only configured data sources and queryable tables.
- Return native/ISO dates and datetimes, not display-formatted month strings.
- Use the chart catalog's required fields and field types.
- Choose the simplest chart that answers the question; a table is correct when exact comparison is the main job.
- Keep KPI, text, heading, and link cards only when they establish a real reading order.
- Cards render in definition order. `layout.w` and `layout.h` set initial size; x/y are ignored.
- Do not hand-position a dense grid, create a dashboard DSL, or wrap one query per helper module.
- Reuse one query for several cards only when it avoids duplicated SQL without obscuring meaning.
- Keep SQL readable and bounded. Do not embed secrets or customer identifiers in sample definitions.
- Use filters only when users need them; do not add speculative filter controls.

The complete 91-type gallery is dashboard-only. Never copy dashboard configuration into action summaries.

## Required execution sequence

1. `validate_dashboard` on the unsaved definition.
2. `execute_dashboard_definition` and require every intended card to succeed.
3. `create_dashboard`, or read then `update_dashboard` with current `expected_updated_at`.
4. Read the saved dashboard.
5. `execute_dashboard` on the saved record.
6. Obtain `get_dashboard_preview` when browser review is requested.
7. Use `export_dashboard` for a portable artifact.

Validation alone does not prove query result types or chart runtime constraints. For gallery coverage, compare expected/configured/missing/extra types and require no drift. Keep sample data synthetic and non-sensitive.

## Diagnose narrowly

Read card errors from execution first. Fix one query/type mismatch at a time. Use ISO temporal values, quantitative measures, and valid geographic coordinates. Browser rendering is separate evidence from successful MCP execution.
