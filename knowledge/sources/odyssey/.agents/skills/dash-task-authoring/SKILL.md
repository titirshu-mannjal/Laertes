---
name: dash-task-authoring
description: Configure maintainable Dash stage tasks inside product UDC, including order, stubs, names, descriptions, groups, maker/checker assignments, button actions, same-stage dependencies, deadlines, mandatory tasks, and task options. Use whenever a UDC task is added, changed, reordered, assigned, made dependent, or given a task button.
---

# Dash Task Authoring

Tasks are part of UDC; there is no independent task-configuration write. Read the root `AGENT.md`, then use `$dash-udc-authoring`. Use `$dash-render-component-authoring` when a task button returns rendered actions, especially `action_form` or `table_form`.

Read [references/task-shapes.exs](references/task-shapes.exs) for minimal 8-, 9-, and 10-item tasks plus a task-button encoding pattern. Copy only the shape needed by the current task.

## Read before editing

1. Call `explain_low_code_spec` for `udc`.
2. Read `get_udc_config` and the local UDC.
3. Identify the exact owning stage and every same-stage stub.
4. Confirm existing role names, emails, action behavior, and deadline semantics instead of inventing them.

## Use the exact task tuple

A task has exactly 8, 9, or 10 entries:

```elixir
[
  order,
  stub,
  name,
  description,
  group,
  assignments,
  actions,
  dependencies,
  optional_deadline,
  optional_options
]
```

- Keep `order` explicit and stable.
- Give `stub` a short stable identifier. Append `**` only for a genuinely mandatory task.
- Make name and description describe the human decision.
- Use at most the first two assignments; maker is required and checker is optional.
- Assignment strings are `maker:role:<name>`, `maker:email:<email>`, `checker:role:<name>`, or `checker:email:<email>`.
- Dependencies are same-stage task stubs. Ingestion does not reject missing stubs, so inspect them manually.
- Deadlines use ordered duration groups such as `1d`, `13h`, or `2d12h30m`.
- Use options only for current `task_origin` and `disable_user_actions` behavior.
- A button action is `[button_name, encoded_source]`; source must evaluate to `fn application, user -> actions end` before Base64 encoding.

## Avoid over-engineering

Do not create a task DSL, builder, dependency graph file, or assignment abstraction. A readable literal task entry is the maintainable representation. Do not split a task merely to model internal implementation steps; split only when users make separate decisions or permissions/dependencies require separate work.

## Verify

Upload through `put_udc_source`, read the UDC back, then use application testing operations to list generated tasks. For interaction changes, call `get_application_task` and `perform_application_task_action` with an existing actor. Use different actors for maker/checker behavior. Never write task status directly.
