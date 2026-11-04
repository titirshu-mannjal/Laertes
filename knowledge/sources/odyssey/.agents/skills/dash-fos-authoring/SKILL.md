---
name: dash-fos-authoring
description: Author, inspect, upload, and verify Dash FOS configuration, including environment-delivered source, product and document bindings, application actions, shared render payloads, table forms, and compound forms. Use for fos.ex/fos.exs files, put_fos_config, FOS action screens, or FOS form behavior.
---

# Dash FOS Authoring

Read the root `AGENT.md`, use `$dash-config-repo`, and use `$dash-render-component-authoring` for action titles/content and forms.

Read [references/minimal-fos.exs](references/minimal-fos.exs) for a complete small configuration. Read the render skill's form reference before adding `table_form` or `CompoundFormComponent`.

## Understand the two stages

FOS is one environment-scoped UTF-8 source file. The MCP write stores/delivers its text as `file_content`; a successful `put_fos_config` does not execute a user journey.

Dash's FOS runtime later evaluates that source and reads bindings such as `product_id`, `document_tags`, `udf`, `udl`, `actions`, and `custom_messages`. Therefore:

- keep one self-contained `.exs` file unless the current MCP schema says otherwise;
- define the bindings the current FOS consumer reads; do not rely on a final return value;
- keep product-specific Ecto modules, fields, and save functions grounded in current Dash source;
- do not treat generic JSON delivery examples as the executable FOS action format.

## Author the smallest FOS

1. Call `explain_low_code_spec` and `describe_configuration_format` for `fos`.
2. Read the current FOS record and its single source attachment.
3. Identify the exact product ID, document tags, UDF/UDL requirements, visible actions, and existing form-template modules.
4. Preserve current action stubs because routes select actions by their `view` value.
5. Add only current actions and bindings; omit empty mechanisms unless the consumer expects the binding.

An FOS action source is normally `fn application, current_user -> actions end`, where each action is:

```elixir
[stable_stub, title_payload, content_payload]
```

Both title and content use the shared renderer. Prefer `text`, `list`, `table`, and `multi`; use `steps` or `tabs` only for real sequence or alternate views. Use `action_form`, `table_form`, or an existing `CompoundFormComponent` only after inspecting the target modules and save callbacks.

FOS currently runs in a mobile full-height application shell. Do not encode viewport heights, fixed navigation, or duplicate scrolling into payload classes. Let the FOS shell own page scrolling; use existing form templates for sticky save behavior.

## Avoid unsafe or brittle configuration

- Do not put secrets, tokens, or customer data in FOS source.
- Do not create a generic form builder or duplicate an existing FOS template.
- Do not invent Ecto schemas, associations, changesets, event names, upload callbacks, or permissions.
- Do not embed full records in cross-task payloads when stable IDs suffice.
- Do not add a compound form when the records do not need one coordinated save.
- Do not copy legacy styling classes as a product contract; preserve behavior and use the current component API.

## Upload and verify

1. Search the exact read/write tool schemas and retain the current `id` and `updated_at`.
2. Evaluate the local source syntax and confirm expected bindings are present.
3. If explicitly requested, write once with `put_fos_config` and the current optimistic lock.
4. Read back the record and attachment without repeating the mutation.
5. Exercise the FOS action with a representative non-production application and actor.
6. Confirm action routing, nested rendering, form validation/save, uploads when present, and post-save refresh.
7. Inspect focused runtime logs after reproducing an error.

Report stored-file evidence separately from evaluated-binding and user-journey evidence.
