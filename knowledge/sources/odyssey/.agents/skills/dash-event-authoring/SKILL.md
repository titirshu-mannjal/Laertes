---
name: dash-event-authoring
description: Author, revise, inspect, upload, trigger, and diagnose Dash product event configuration. Use for event .exs files, put_event, exact event names, Dash.Automation.EventRunner source, application lifecycle reactions, event-created tasks, event retries, or application event-run verification.
---

# Dash Event Authoring

Read the root `AGENT.md` and use `$dash-config-repo` discipline.

Read [references/minimal-event.exs](references/minimal-event.exs) for a focused event-created task. Use it only after confirming the exact emitted event name, stage, and roles.

## Confirm the emitted event

1. Call `explain_low_code_spec` with `family: "event"`.
2. Read the current event with `get_event`.
3. Inspect the product caller or existing configuration that emits the event name.
4. Confirm whether the item action is create or update.
5. Search the exact `put_event` schema.

Never invent an event name. The configured name must exactly match what the caller dispatches.

## Author against EventRunner

Source receives `info = %Dash.Automation.EventRunner{}` with current fields reported by the live spec. Return or rebind `info`.

- Read only fields needed for the reaction.
- Make create/update behavior explicit when both are supported.
- Use `Dash.Applications.AssignmentManager.ensure_event_task_from_config/3` for event-origin tasks.
- Set `task_origin: :events` and preserve current task configuration rules.
- Keep one event focused on its named business occurrence.
- Do not build a generic event bus, dispatch table, retry framework, or cross-event abstraction in configuration source.
- Do not hide external side effects behind misleading variable names.

## Upload and verify

`put_event` stores source without executing it. Read it back, then use a representative application:

1. Call `trigger_application_event` with an existing actor and exact event.
2. Poll `list_application_event_runs`.
3. Read the run with `get_application_event_run`.
4. Confirm application/task changes through their read operations.
5. Use `retry_application_event` only for a real failed run and an explicitly authorized retry.
6. Query `get_recent_logs` with `config_type: "event"`, event name, application, and execution identifiers after reproduction.

Do not treat ingestion as event-runtime proof.
