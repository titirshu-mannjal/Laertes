---
name: dash-cron-authoring
description: Author, inspect, upload, schedule, and diagnose Dash environment-scoped cron jobs and their Elixir source attachments. Use for cron .exs files, put_cron, UTC crontab expressions, scheduled jobs, missed-run behavior, consecutive cron failures, or cron execution logs.
---

# Dash Cron Authoring

Read the root `AGENT.md` and use `$dash-config-repo` discipline.

Read [references/minimal-cron.exs](references/minimal-cron.exs) for the smallest source shape. Replace the log-only body with one explicit owning-context call when the job must change data.

## Define the scheduled outcome

1. State what must happen, in which connected environment, and why a schedule is required.
2. Call `explain_low_code_spec` with `family: "cron"` and `describe_configuration_format` for `cron`.
3. Read current jobs with `list_crons`; use `get_cron` when updating and retain `updated_at`.
4. Search the exact `put_cron` schema before writing.
5. Confirm the schedule in UTC with the operator. Do not silently translate an unstated local timezone.

Prefer an existing event, workflow continuation, or external scheduler when it already owns the trigger. Add a Dash cron only for environment-wide recurring work that must run inside Dash.

## Author one independent job

- Each attachment evaluates with `input = %{}`. Rebind `input` when using it, but understand the scheduler ignores the final value; persistent behavior must come from explicit Dash context calls.
- Use one source attachment unless there are genuinely independent jobs. Attachment map order is not stable, and every attachment receives a fresh empty `input`; never use one attachment to initialize another.
- Call public Dash context functions. Do not write Ecto rows directly, call a LiveView module, or create a second scheduler.
- Make repeated execution safe. A delayed poll or operator retry can cause the same logical period to be considered again, so use existing uniqueness, status, or timestamp checks before mutation.
- Keep queries bounded and work proportional. Do not enumerate an unbounded table or launch unmanaged processes from cron source.
- Use `Task.async_stream/3` only for real independent work and keep the owning context operation idempotent.
- Log identifiers and counts, not payloads, tokens, file metadata, or customer data.
- Do not embed credentials. Resolve existing integration secrets through the owning context.

## Choose and validate the schedule

Schedules are Crontab-compatible and interpreted in UTC:

```text
0 6 * * *    every day at 06:00 UTC
0 * * * *    at the start of every UTC hour
*/15 * * * * every 15 minutes
```

Before upload, parse the exact expression with the current `Crontab.CronExpression.Parser`. Ingestion stores the string and does not execute the job. Avoid minute-level polling unless the business need justifies it.

The scheduler polls about once per minute. A newly created job can run immediately when its most recent scheduled time predates creation. Do not assume creation always waits for the next future occurrence.

## Upload and verify

Use `put_cron` with `name`, `description`, `cron`, and the complete `source_files` set. For an update, supply `id` and the latest `expected_updated_at`. Omitting `source_files` retains attachments; supplying it replaces the complete set.

After writing:

1. Read the cron back and confirm schedule, metadata, and attachment count.
2. Wait for or deliberately choose a near non-production schedule when runtime proof is required.
3. Read `get_recent_logs` with `low_code_only: true`, `config_type: "cron"`, and the cron ID.
4. Read the cron again to confirm `last_run`, `consecutive_failures`, `last_failure_at`, and `last_failure_reason`.
5. Verify the owning record changes separately from the cron log.

The scheduler skips a cron after three consecutive failures. Updating source through `put_cron` does not currently reset that counter. Diagnose and fix the source first, then request operator direction before deleting/recreating or otherwise resetting a stopped job.

Do not claim runtime success from a saved record or parsed schedule alone.
