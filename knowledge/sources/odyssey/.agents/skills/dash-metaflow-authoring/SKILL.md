---
name: dash-metaflow-authoring
description: Design, author, inspect, upload, and diagnose Dash environment-scoped MetaFlow configuration, including direct file placeholders, multipart uploads, materialized file metadata, storage inputs, file-processing extensions, roles, handlers, and workflow_config. Use for MetaFlow source files, put_meta_flow, low-code automation forms, uploaded or remote files, run permissions, run handlers, or MetaFlow DAG orchestration.
---

# Dash MetaFlow Authoring

Read the root `AGENT.md` and use `$dash-config-repo` discipline.

Read [references/minimal-meta-flow.exs](references/minimal-meta-flow.exs) for a complete form, direct-file placeholder, role, handler, and one-step DAG example. Remove optional sections the requested MetaFlow does not use.

Read [references/files-and-extensions.md](references/files-and-extensions.md) whenever a MetaFlow accepts, downloads, inspects, extracts, transforms, or returns files. It documents the submitted-to-materialized lifecycle, multipart paths, metadata shape, current provider support, and installed extension APIs.

## Start from a concrete contract

1. State the input, output, user, decision order, failure behavior, and completion condition.
2. For a new non-trivial MetaFlow, agree on a small readable source shape before implementation.
3. Call `explain_low_code_spec` with `family: "meta_flow"`.
4. Read the existing record with `get_meta_flow` and inspect the local file.
5. Search the exact `put_meta_flow` schema before writing.

Do not jump from a broad automation idea into extension modules, generic runtimes, or a large DAG.

## Use only supported sections

MetaFlow may bind `inputs`, `input_spec`, `workflow_config`, `workflow_spec`, `execution_steps`, `roles`, `role_spec`, and `handlers`.

- Prefer list-shaped low-code configuration.
- Input group: `[kind, id, label, fields]`.
- Field: `[id, label, type]`.
- Use live-supported input kinds and primitive/compound field types.
- Role: `[role_name, permissions]`; use only `view`, `create`, `edit`, `pause`, `resume`, `cancel`, and `retry`.
- Handler: `[operation_id, quote do: fn context -> response end]`.
- Handler responses are `{:response, body}`, `{:pending, body}`, or `{:error, body}`.
- Executable work belongs in `workflow_config`, normally with `Dash.Automation.Workflows.DAGExecutor` and `Dash.MetaFlows.Orchestrator`.
- `execution_steps` is JSON-safe passthrough; it has no defined execution contract. Do not use it as a second workflow system.

Keep file inputs conditional. Do not assume every MetaFlow form has files or storage credentials. Do not embed secrets; use configured integration-secret or credential stubs.

## Treat files as materialized inputs

- Declare a direct upload placeholder only inside a form group: `["attachments", "Attachments", "files"]`.
- In API requests, omit that field from JSON `payload` and send one or more multipart parts named `request.attachments[]`. Use dot paths and indexes for nested fields.
- Read workflow files from the materialized `inputs`, for example `get_in(inputs, ["request", "attachments"]) || []`.
- Treat each item as encrypted Mannjal S3 metadata, not file bytes or a stable local path. Common keys are `s3_path`, `iv`, `client_name`, `client_type`, `client_size`, and `client_last_modified`.
- Use a current extension to download or inspect bytes. Do not decode `iv`, fetch object storage directly, or copy file-decryption code into a MetaFlow source file.
- Use `form` files for direct uploads. Use an `s3` input plus an `integration_secret` field and locator for remote pulls.
- The config parser recognizes `s3`, `gcs`, `azure`, and `sftp`; the current runner implements remote S3 materialization only. Confirm source before promising another provider.
- Do not log file metadata, decrypted content, credentials, or customer data.

## Keep orchestration thin

A MetaFlow should coordinate existing operations, not reimplement their validation, persistence, extraction, or HTTP clients. Reuse current helpers. Prefer one linear step to a generic fanout abstraction until real parallel work is required. Give steps stable, readable IDs and explicit dependencies.

Inspect `lib/dash/metaflows/extensions` before calling an extension. There is no generic extension registry or automatic plugin discovery. Current public helpers cover safe zip packages, CSV or zip-plus-CSV inspection and case creation, CAM/XLSX extraction, and terminal step summaries. Call only the public facade module that matches the real file type. Add a focused Dash module only when no current helper owns a repeated operation; do not build an extension framework inside low-code source.

Keep MetaFlow run roles separate from product RBAC. Keep handlers small and operation-specific. Do not add a generic handler router for one operation.

## Upload and verify

Use `put_meta_flow` with the latest optimistic-lock value. Read it back after writing. Ingestion checks recognized section shapes but not business behavior.

Exercise a representative run and inspect its submitted inputs, materialization state, materialized inputs, files, and workflow state. Confirm direct-upload and remote-input paths separately when both exist. Use existing run controls for pause/resume/cancel/retry. For failures, query `get_recent_logs` with `config_type: "meta_flow"` and the MetaFlow/execution identifiers. Verify API-token ownership before diagnosing an API-created run as missing.
