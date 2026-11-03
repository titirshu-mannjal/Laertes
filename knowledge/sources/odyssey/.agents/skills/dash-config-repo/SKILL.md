---
name: dash-config-repo
description: Keep Odyssey-v2 and other Dash configuration repositories clean, minimal, reviewable, and aligned with the connected Dash MCP. Use for any repository organization, configuration-file maintenance, cross-family cleanup, duplication reduction, or Dash MCP authoring task that must preserve deployment and program boundaries.
---

# Dash Configuration Repository

Read the root `AGENT.md` before changing files.

Read [references/repository-shape.md](references/repository-shape.md) when creating or reorganizing a configuration repository. Adapt the names to the real deployment and product; do not copy the example tree as mandatory structure.

## Work in the right place

1. Identify the exact deployment, program, configuration family, and existing file.
2. Inspect neighboring files and the current Dash record before choosing a shape.
3. Preserve established directories and filenames unless the request is a migration.
4. Treat local source and connected Dash state as separate. Never claim a local edit was uploaded.
5. Use `dash_tool_catalog` → `dash_tool_search` with `include_schema=true` → `dash_tool_call`. Never guess tools or arguments.

## Keep configuration maintainable

- Make the smallest change that expresses the requested behavior.
- Prefer one readable source file for one stored record. Split only when the Dash family supports multiple files and responsibilities are genuinely independent.
- Reuse an existing local pattern when it matches the current live specification.
- Do not add frameworks, generators, helper libraries, schemas, or abstraction layers to avoid writing a few clear configuration entries.
- Do not create forwarding files, speculative options, unused bindings, generic utilities, or “future-proof” extension points.
- Use exact product terms in names: stage, task, action, event, role, workflow, dashboard, or MetaFlow.
- Keep data declarations near the source that consumes them. Extract a shared value only after real duplication exists and the format supports safe reuse.
- Comment business reasons and non-obvious constraints, not syntax.
- Preserve stable ordering for stages, tasks, workflow steps, dashboard cards, and attachments.
- Keep secrets, tokens, decrypted files, customer data, and generated runtime output out of Git.

## Change and verify

1. For policy thresholds, fields, extraction mappings, task/stage changes, or any request likely to span files, use `$dash-change-impact-tracer` before editing. It identifies which family skills apply; do not assume every nearby file changes.
2. Read current state and retain `id` and `updated_at`.
3. Edit only the requested deployment/program files.
4. Inspect the focused diff and unrelated worktree changes.
5. If upload was requested, use the exact write schema and optimistic lock once.
6. Read back without repeating the mutation.
7. Exercise the narrow runtime path available for that family.
8. Report local edit, MCP write, ingestion result, runtime evidence, and blockers separately.

Do not introduce a repository-wide test harness for configuration. Use existing Dash evaluators, MCP validation/execution tools, application testing operations, and focused source inspection. Add a reusable script only when the same deterministic check is repeatedly needed across real files.

## Stop conditions

Stop when the requested behavior is represented clearly and verified proportionally. Do not broaden a one-file change into a cleanup campaign. Ask before changing environment, product, record, actor, permission model, or destructive scope.
