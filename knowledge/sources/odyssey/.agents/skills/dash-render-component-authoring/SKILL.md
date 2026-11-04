---
name: dash-render-component-authoring
description: Author Dash RenderComponent payloads shared by task buttons, FOS actions, action summaries, summary-action modals, and workflow results. Use when choosing or configuring text, lists, tables, layouts, rows, columns, tabs, steps, split panes, action forms, table forms, compound forms, or existing LiveComponents.
---

# Dash Render Component Authoring

Read the root `AGENT.md` and use `$dash-config-repo`. This skill owns the shared render payload shape; the calling task, action, summary, workflow, or FOS skill still owns its surrounding configuration.

Read [references/render-component-examples.exs](references/render-component-examples.exs) for all 17 named payload types. Read [references/form-components.md](references/form-components.md) before using `action_form`, `table_form`, or `CompoundFormComponent`.

## Choose the smallest component

- Plain value or sentence: `text`.
- Label/value facts: `list`; matrix data: `table`.
- Several independent payloads: `multi`.
- Structure only when it improves comprehension: `layout`, `rows`, or `column`.
- A short alternate view: `tabs`; a genuinely ordered sequence: `steps`.
- Side-by-side work that must remain visible together: `split_pane`.
- One existing edit/create component: `action_form`.
- A record collection plus one existing edit/create component: `table_form`.
- Several Ecto changesets saved together: `CompoundFormComponent` through `live_component`.
- Arbitrary `live_component` only when the exact module and assign API already exist and have been inspected.

Do not build a wrapper DSL, generic component registry, new LiveComponent, or layout abstraction for one configuration. Reuse a current component payload literally.

## Follow the renderer contract

The common shape is `[type, content]` or `[type, content, attrs]`. Nested content may itself be a render payload. Content functions used by current configuration should accept exactly `(application, current_user)` and return a payload or supported content.

The named types are `badge`, `visualization`, `list`, `text`, `button_link`, `layout`, `rows`, `column`, `multi`, `action_button`, `split_pane`, `live_component`, `action_form`, `table_form`, `steps`, `tabs`, and `table`.

- `list` rows are `[label, value]`.
- `table` data is `[headers | rows]`, and every row should match the header width.
- `steps` and `tabs` entries are `[stable_stub, title_payload, content_payload]`.
- `multi` recursively renders each payload in order.
- `table_form.records` may be a list or an arity-1/2 function; use a stable record ID and the existing target form module.
- `CompoundFormComponent` has no `"compound_form"` payload type. Embed it through `live_component`.
- Attribute maps and keyword lists are presentation options, not a place for business behavior.

## Keep behavior with its owner

- Task buttons return a list of action triples; their content may use these payloads.
- FOS actions use `[stub, title_payload, content_payload]` and may use the same renderer.
- Action summaries should use `summary/4` and the fixed summary helpers; do not substitute arbitrary renderer visualizations for summary chart helpers.
- Workflow UI may return `result["render_component"]`; keep step execution and result status in the workflow skill.

## Verify

1. Check the payload against the examples and the current `DashWeb.Components.Actions.RenderComponent` source when module access is available.
2. Evaluate source syntax and the enclosing function with representative-shaped data.
3. Exercise the owning task, FOS action, summary, or workflow runtime.
4. Confirm nested content, record actions, and empty states render without errors.

Syntax or ingestion alone does not prove a referenced LiveComponent accepts the supplied assigns.
