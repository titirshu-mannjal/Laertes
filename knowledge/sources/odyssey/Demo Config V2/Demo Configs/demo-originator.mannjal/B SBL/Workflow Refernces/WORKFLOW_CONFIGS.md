# Workflow Configs — Authoring Guide

How to write workflow config files, how the DAG executor runs them, and how to
surface a workflow's UI inside summary / task action configs.

Everything here is grounded in the actual modules — follow the file references
when in doubt:

| Piece | File |
|---|---|
| DAG executor (GenServer) | `lib/dash/automation/workflows/dag_executor.ex` |
| Orchestrator (public API) | `lib/dash/automation/workflows/orchestrator.ex` |
| Poller (recovery / scheduled delivery) | `lib/dash/automation/workflows/poller.ex` |
| Workflow upload form | `lib/dash_web/live/workflows_live/form_component.ex` |
| Run UI (steps graph + parked forms) | `lib/dash_web/live/workflows_live/dag_executor_component.ex` |
| Content renderer (forms, tabs, tables…) | `lib/dash_web/components/render_component.ex` |
| Step-side save helpers | `lib/dash_web/automation/executor_utils.ex` + `entity_mapper.ex` |
| Summary/task action evaluators | `lib/dash_web/live/product_application_live/summary_component.ex`, `checks_component.ex` |
| Worked examples | `bootstrap/workflows/*.exs` (see §1 scope note for `bootstrap/meta_flows/`) |

## Table of contents

1. [Big picture](#1-big-picture) — lifecycle, domain objects, run statuses, scope
2. [Quickstart: your first workflow end-to-end](#2-quickstart-your-first-workflow-end-to-end)
3. [Step semantics (reference)](#3-step-semantics-reference) — returns, crashes, ctx, serialization
4. [Wait types](#4-wait-types) — message / form / scheduled wakeup
5. [Form fns (the interactive wait)](#5-form-fns-the-interactive-wait)
6. [Rendering reference](#6-rendering-reference-render_config-grammar) — the `render_config` grammar
7. [Helper functions available to steps](#7-helper-functions-available-to-steps)
8. [Dynamic DAGs](#8-dynamic-dags-the-config-function-superpower) — input- and state-driven step lists
9. [Embedding the run UI in summaries & tasks](#9-embedding-the-run-ui-in-summaries--tasks)
10. [Testing, debugging & run ops](#10-testing-debugging--run-ops)

**Four terms used everywhere:**

- **workflow stub** — the human-chosen key of an *uploaded workflow* (e.g.
  `"kyc-verification"`). Runs reference their workflow by it.
- **run stub** — the idempotency key of *one run* of a workflow (e.g.
  `"kyc-verif-<record_id>"`). Resolve-or-create logic keys on it (§2.5).
- **drain / pass** — one executor cycle: run every currently-eligible step until
  nothing more can run, persist, stop.
- **park / waiting** — a step returned `{:waiting, …}` and now sits idle until a
  message or form save wakes it.

---

## 1. Big picture

```
create_workflow_run ─► Orchestrator ─► spawns DAGExecutor (restart: :temporary)
                                         │  drains every eligible step, then stops
                                         │
        user saves a form ◄── DagExecutorComponent renders parked forms
                    │                     ▲
                    └── Orchestrator.send_message(run_id, %{"step_id" => …})
                                          │ respawns the executor, routes the
                                          ▼ message to the waiting step
                                    run: completed / failed / waiting
```

Key mental model: **the executor is stateless between passes**. It is spawned,
drains everything currently runnable, persists results into
`workflow_state.state["steps"]`, reports a run status, and stops. Every external
event (a message, a form save, a scheduled wakeup) respawns it. All durable
state lives in the DB (`workflow_state`), never in the process.

Within a single pass, **every eligible step is spawned concurrently** in its own
task — steps that must be ordered need a `depends_on` edge, not their position
in the step list.

The `Poller` reconciles DB against memory per instance (`PHX_HOST`): it starts
`not_started` runs and (re)delivers pending messages — including scheduled ones —
covering node restarts and cross-instance handoff.

### The domain objects

| Object | What it is | Key fields |
|---|---|---|
| **Workflow** | An *uploaded config* — one row per workflow, product-scoped | `name`, `stub`, `orchestrator`, `config`, the config `.exs` stored as an attachment |
| **WorkflowRun** | One *execution* of a workflow against an application | `workflow` ref, `application_id`, `stub` (run stub), `inputs`, `instance`, `status` |
| **WorkflowState** | The run's single durable state record | `state["steps"]` (`%{id => %{"status", "result", "parents", "wait_spec"}}`), `attachments` |
| **WorkflowMessage** | A durable message addressed to a run | `payload` (must carry `"step_id"`), `status` (`pending`/`consumed`), `deliver_at`, `type` |

### Run lifecycle

A run's `status` is one of:
`not_started → in_progress → waiting ⇄ in_progress → completed | failed`,
plus two operator-driven states: **`paused`** and **`cancelled`**.

- `Orchestrator.pause(run_id, opts)` — writes `"paused"` *first*, then stops the
  executor (any in-flight step finishes and persists). **Messages sent to a
  paused run stay `pending`** — they are not delivered, and the executor is not
  respawned.
- `Orchestrator.resume(run_id, opts)` — sets `"in_progress"` and redelivers the
  pending messages one-by-one; the respawned executor picks up from the last
  saved state.
- `Orchestrator.cancel(run_id, opts)` — sets `"cancelled"`. `completed` and
  `cancelled` are **terminal**; a cancelled run cannot be resumed.

`bootstrap/workflows/run_lifecycle_sample.exs` demonstrates all three commands
end-to-end; the run UI shows `paused` / `cancelled` badges.

### Scope: product workflows vs meta-flows

This guide covers **standalone product workflows**: uploaded through the
workflow form and run by `Dash.Automation.Workflows.Orchestrator`.

The **MetaFlows** subsystem (`/meta-flows` in the UI) reuses the *same*
`DAGExecutor` and step grammar, but its configs are uploaded as MetaFlow configs
(`MetaFlowConfig.eval_file/1`), bind an **extra `inputs` spec variable**, and
bind `orchestrator = Dash.MetaFlows.Orchestrator` — a second named instance of
the same orchestrator module with its own storage and Poller. When this doc
cites a `bootstrap/meta_flows/*.exs` example, the step-building techniques
transfer; the top-level bindings and upload path do **not**.

---

## 2. Quickstart: your first workflow end-to-end

### 2.1 The config file contract

A workflow config is a **script** (`.exs`, not a compiled module — top-level
bindings are how the uploader reads it). It must bind exactly two variables:

```elixir
workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,   # executor module
  encoded_executor_config                   # a Base64 binary — see below
]

orchestrator = Dash.Automation.Workflows.Orchestrator
```

The second element is the **encoded AST of a 3-arity config function**:

```elixir
dag_executor_config_fn_ast =
  quote do
    fn workflow_inputs, workflow_state, application ->
      # build steps here — re-evaluated on EVERY executor spawn
      [step_definitions, %{}]        # opts %{} may override :storage
    end
  end

encoded_executor_config =
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
```

> **The upload form only accepts a binary here.** A raw
> `[step_definitions, opts]` list is rejected at upload
> (`valid_config?/1`, `workflows_live/form_component.ex`) — a "static" workflow
> is simply the encoding of a quoted `[steps, opts]` literal, and in practice
> every example in `bootstrap/workflows/` uses the config-fn form above.
> (A raw list only works when the workflow row is seeded programmatically.)

The function form is what makes **dynamic DAGs** possible (§8): the executor
re-resolves it on every spawn (`ensure_resolved -> resolve_config`,
`dag_executor.ex`), passing the run's live `inputs`, the current
`workflow_state.state` map, and the application.

### 2.2 Step essentials

```elixir
step_definition = [step_id, step_name, run_condition, execute_fn]

run_condition  = [depends_on]                    # list of step ids; [[]] = root step
               | [depends_on, eligibility_fn]

eligibility_fn = fn workflow_inputs, step_results, ctx -> boolean end
execute_fn     = fn workflow_inputs, step_results, message, ctx -> return end
```

- `step_id` — string, unique in the DAG. Also the routing key for messages.
- `depends_on` — the step runs only after every listed step is **done**
  (`completed`, `failed`, or `skipped` — note: a *failed* dependency still
  satisfies the dependency; use an `eligibility_fn` if you need success-only).
- `eligibility_fn` — optional extra gate, must return exactly `true` to run.
  **It receives `step_results` (id → result map), not step statuses** — so any
  success/failure discriminator you want to gate on must live *inside* the
  result map a step returns (e.g. `%{"status" => "ok"}`).
- `step_results` — `%{step_id => result}` for every step that has produced a
  result. Waiting steps included, so a re-parked step can read its own prior
  state back (see the multi-wait pattern, §4).
- The three returns you need on day one: `{:ok, result}` (step done, drain
  continues), `{:error, result}` (step failed, drain continues), and
  `{:completed, result}` (**ends the whole run**). Full reference incl. waits
  and attachment deltas: §3.

### 2.3 A minimal workflow

```elixir
dag_executor_config_fn_ast =
  quote do
    fn _workflow_inputs, _workflow_state, _application ->
      steps = [
        ["fetch", "Fetch Data", [[]],              # [[]] — no deps, a root step
         fn _wi, _sr, _msg, _ctx -> {:ok, %{"value" => 42}} end],

        ["double", "Double It", [["fetch"]],
         fn _wi, step_results, _msg, _ctx ->
           v = get_in(step_results, ["fetch", "value"])
           {:ok, %{"value" => v * 2}}
         end],

        ["finish", "Finish", [["double"]],
         fn _wi, step_results, _msg, _ctx ->
           {:completed, %{"final" => get_in(step_results, ["double", "value"])}}
         end]
      ]

      [steps, %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.Automation.Workflows.Orchestrator
```

Runnable references: `dag_linear_workflow.exs` (linear drain),
`dag_message_workflow.exs` (message wait), `dag_scheduled_workflow.exs`
(scheduled wakeup), `dag_multiwait_workflow.exs` (all-of wait) — all four driven
end-to-end by `run_dag_sample.exs`.

### 2.4 Upload it

The workflow form lives on the **Product page** (nav view `workflows/new`;
mounted from `product_live/show_component.html.heex`,
`DashWeb.WorkflowsLive.FormComponent`). It asks for:

- **Name** — display name,
- **Stub** — the *workflow stub* runs will reference (e.g. `"my-flow"`),
- **the config `.exs` file** as an attachment (required — upload fails with
  "A workflow config attachment is required" without it).

Workflows are **product-scoped** (`product_id` is set from the page). On save
the uploader evals the script, validates the two bindings (binary executor
config — see §2.1), and stores `orchestrator` in `workflows.orchestrator` and
`workflow_config` in `workflows.config`.

### 2.5 Create a run and watch it

```elixir
{:ok, run} =
  Orchestrator.create_workflow_run(
    %{
      workflow_stub: "my-flow",                  # the uploaded workflow's stub
      application_id: application.id,
      stub: "my-flow-" <> application.id,        # run stub — UNIQUE PER LOGICAL RUN
      inputs: %{},                               # plain map → workflow_inputs everywhere
      instance: Orchestrator.local_instance_id() # PHX_HOST; nil in dev
    },
    orchestrator: Orchestrator
  )
```

`inputs` is handed to the config fn and every step as `workflow_inputs` — seed
record ids here. The **run stub** is the idempotency key:
`Orchestrator.get_latest_run(workflow_stub, application_id, run_stub, opts)`
lets UI code *resolve-or-create*, so re-renders follow the same run instead of
spawning duplicates. (Note it may return a `paused`/`cancelled` run — check
`run.status` if that matters to you; see §1 Run lifecycle.)

**Where do I see it running?** The run UI is `DagExecutorComponent` (step graph
+ parked forms + inline step results). It renders wherever you mount it:

- embedded in a **summary/task action** on the application page — the usual
  production home; §9 shows the full recipe;
- the **meta-flow run viewer** (`/meta-flows` → a flow → its runs) for
  meta-flow-driven runs;
- headless, from IEx: `Orchestrator.get_status(run_id, opts)` and
  `Workflows.get_workflow_state_by_run_id(run_id).state["steps"]` — this is
  what `run_dag_sample.exs` does, and is the fastest feedback loop while
  developing.

For a first end-to-end sanity run: upload the four `dag_*` samples with the
stubs `run_dag_sample.exs` expects (`dag-linear`, `dag-message`,
`dag-scheduled`, `dag-multiwait`), then
`mix run bootstrap/workflows/run_dag_sample.exs` — it creates runs, sends
messages, and prints ✅/❌ assertions (any missing stub is skipped with a ⏭
line rather than failing).

### 2.6 Smoke-test before uploading

```bash
# 1. Syntax — prints nothing on success, raises with a line number on failure
elixir -e 'File.read!("bootstrap/workflows/my_workflow.exs") |> Code.string_to_quoted!()'

# 2. Both quoted ASTs build + encode (evals the script top to bottom).
#    Success = exits quietly (unused-variable warnings for workflow_config /
#    orchestrator are expected — the uploader reads them, the script doesn't).
mix run --no-start bootstrap/workflows/my_workflow.exs
```

Deeper structural testing (decode the config fn and assert the DAG): §10.

---

## 3. Step semantics (reference)

### `execute_fn` return values

| Return | Step status | Run effect |
|---|---|---|
| `{:ok, result}` | `completed` | drain continues |
| `{:error, result}` | `failed` | drain continues (dependents may still run) |
| `{:completed, result}` | `completed` | **run completed**, executor stops |
| `{:failed, reason}` | `failed` | **run failed**, executor stops |
| `{:waiting, wait_spec}` | `waiting` | step parks (§4) |
| `{:waiting, wait_spec, state}` | `waiting` | parks; `state` stored as the step's result |

Any of these may carry a **trailing attachment delta** as one extra element —
`{:ok, result, atts}`, `{:completed, result, atts}`, `{:waiting, spec, state, atts}`… —
where `atts = %{add: %{s3_path => file_info}, delete: [s3_path]}` (both keys
optional). `file_info` is what
`Dash.Integrations.Utils.FileUtils.upload_response_attachment/2` returns. The
delta merges into the durable, network-replicated `workflow_state.attachments`.

### Crash behavior

Each step runs in an isolated `Task.Supervisor.async_nolink` task (all eligible
steps of a pass run **concurrently**). If a step raises, the executor records
`{:failed, %{"crashed" => …}}` for it — the step *status* is `failed`, but the
stored *result* carries no keys you control. If downstream gates read the
result map (they usually do), **wrap risky code in `try/rescue` and return a
proper `{:error, %{"status" => "failed", …}}`** so your discriminator is
present. `kyc_verification_workflow.exs` treats this as a hard rule for its
api/validate/save steps.

### Run status after a pass (`final_status/2`)

When a drain pass finds nothing left to run:
- any step `waiting` → run reports `waiting` (parked, resumable),
- all defined steps done → `completed`,
- otherwise → `{:failed, %{"stalled" => true}}` — you built a DAG where nothing
  can proceed. Dynamic configs must always keep a reachable `waiting` step (see
  the headroom pattern, §8).

A `{:completed, …}` / `{:failed, …}` from any step short-circuits immediately —
pre-staged, never-run steps are harmless as long as completion comes from an
explicit `{:completed, …}`.

### The `ctx` map

Every `eligibility_fn` / `execute_fn` receives:

```elixir
%{
  application: application,   # the run's application (loaded by the Orchestrator)
  run_id: run_id,
  run_stub: run_stub,
  workflow_name: name, workflow_stub: stub,
  orchestrator: orchestrator,
  step_id: step_id, step_name: step_name   # execute_fn only
}
```

`ctx` is what `ExecutorUtils.create/update` need (audit logs + outbound routing
derive from it). **Do not rely on `ctx.application` inside *form* fns** — see §5.

### Everything must survive serialization

These rules apply to **all** step results and **all** quoted fns — not just
forms:

- Step **results** persist into an Ecto `:map` column: use **string keys**,
  JSON-safe values only (no atoms/tuples/structs/PIDs). They round-trip as
  string-keyed maps into `step_results`.
- Quoted fns are `term_to_binary`'d: **no `Ecto.Query` macros or imports** —
  the decoded code evals where those aren't in scope. Plain function calls only
  (`Dash.Repo.preload` + `Enum` instead of `from(...)`).
- Fully qualify every module (`Dash.SoleProprietorships.get_kyc_info!`, not an
  alias).

---

## 4. Wait types

A step parks by returning `{:waiting, wait_spec}` or
`{:waiting, wait_spec, state}`. Two wait specs exist (`park_wait/3`,
`dag_executor.ex`); anything else fails the step with `unknown_wait_spec`.

### a) `"message"` — wait for an external message

```elixir
fn _wi, _sr, message, _ctx ->
  case message do
    nil -> {:waiting, "message"}                       # first run: park
    msg -> {:ok, %{"approved_by" => msg["by"]}}        # message arrived
  end
end
```

Deliver with:

```elixir
Orchestrator.send_message(run_id, %{"step_id" => "approval", "by" => "arjun"},
  orchestrator: Orchestrator)
```

Routing rules (`route_message/4`):
- the payload **must** carry `"step_id"`;
- the target step must currently be `waiting` *and* its `eligibility_fn` must
  still hold — otherwise the message is consumed and dropped (stale-safe; the
  step status is the guard, there are no tokens);
- a message to a **paused** run is persisted but stays `pending`; it is
  redelivered on `resume` (§1 Run lifecycle);
- the `execute_fn` re-runs with `message` = payload merged with
  `%{"type" => …, "deliver_at" => …}`.

**All-of / accumulating waits:** a step may *re-park* after each message,
accumulating in its own result — it reads itself back via
`step_results[step_id]`:

```elixir
fn _wi, step_results, message, _ctx ->
  received = step_results["collect"] || []
  case message do
    nil -> {:waiting, "message", []}
    msg ->
      received = Enum.uniq([msg["ref"] | received])
      if Enum.sort(received) == ["a", "b", "c"],
        do: {:completed, %{"received" => Enum.sort(received)}},
        else: {:waiting, "message", received}
  end
end
```

### b) `["form", encoded_form_fn]` — wait for a user to fill a form

```elixir
fn _wi, _sr, message, _ctx ->
  case message do
    nil -> {:waiting, ["form", unquote(my_form_encoded)], %{}}
    msg -> {:ok, msg["form_result"]}
  end
end
```

The full form contract is §5. Note the wait_spec (including the encoded fn) is
**persisted** in the step entry — re-uploading a fixed workflow does *not* fix an
already-parked step; the step must re-run (send it a message / save the form)
or start a fresh run.

### c) Scheduled wakeup — a message with `deliver_at`

There is no separate "timer" wait: schedule a **message to yourself** and park
on `"message"`. Create the message *inside* the step **before** returning the
wait (so it's durable with no after-save gap):

```elixir
fn _wi, _sr, message, ctx ->
  case message do
    nil ->
      Dash.Automation.Workflows.DAGExecutor.create_message(
        ctx.run_id,
        %{"step_id" => ctx.step_id, "wakeup" => true},
        type: "scheduled_message",
        deliver_at: DateTime.add(DateTime.utc_now(), 6, :second),
        orchestrator: ctx.orchestrator
      )

      {:waiting, "message"}

    _msg ->
      {:ok, %{"woke_at" => "now"}}
  end
end
```

The **Poller** (owned by the instance whose `PHX_HOST` matches the run's
`instance`) delivers due messages — this survives node restarts.

---

## 5. Form fns (the interactive wait)

A form fn is a quoted **5-arity** function, encoded with
`term_to_binary |> Base.encode64`, evaluated by `DagExecutorComponent` at render
time:

```elixir
fn workflow_inputs, step_results, current_user, saved_item, ctx ->
  # returns:
  #   {:waiting, render_config}          — show this UI
  #   {:waiting, render_config, state}   — same, with step state
  #   {:completed, result}               — form satisfied; result goes back to the step
end
```

Lifecycle:

1. Step parks with `["form", encoded]`. The component finds all parked form
   steps in the run state (`form_waits/1`) and evaluates each form fn with
   `saved_item = nil` → your `{:waiting, render_config}` UI renders next to the
   step graph.
2. The component injects `executor_form_save` into `live_component` configs so
   the entity FormComponent reports back after save.
3. On save, the form fn is **re-evaluated with `saved_item` = the saved struct**.
   Return `{:waiting, …}` again to re-show (e.g. validation not yet satisfied),
   or `{:completed, result}`.
4. On `{:completed, result}` the component sends
   `%{"step_id" => step_id, "form_result" => result}` to the run — your step's
   `execute_fn` re-runs with that message.

`render_config` uses the render grammar (§6) — most commonly:

```elixir
["live_component", %{module: SomeEntityLive.FormComponent, id: …, action: :new | :edit, …assigns}]
# or stacked:
["multi", [["text", "instructions…"], ["live_component", %{…}]]]
```

### Form-fn gotchas (each of these has bitten a real workflow)

- **`ctx.application` may be `nil` at render time** (the meta-flow run viewer
  passes `application: nil`). Self-load what you need from ids in
  `workflow_inputs` and `Dash.Repo.preload` it; prefer a real `ctx.application`
  only when `is_struct/1`.
- **Edit mode = pass the persisted struct** (e.g. `kyc_info:` /
  `sole_proprietorship:`); most FormComponents infer new-vs-edit from the
  struct's id.
- **Preload associations the FormComponent touches.** Edit-mode changesets
  **raise** on a `NotLoaded` association for a persisted struct (a fresh
  `%Entity{}` in `:new` flows is tolerated as empty). Example:
  `SoleProprietorshipLive.FormComponent` always reads
  `:sole_proprietorship_family_info` — so preload it.
- `user_layout: nil` is usually fine — FormComponents fall back to the schema's
  `default_layout()`. You can also *filter* `default_layout()` to show only
  specific fields (the KYC identity form shows only `name` + `dob`).
- Render-context assigns (`current_user`, `act_permissions`, `outbound_*`,
  `user_role_*`) are injected by RenderComponent — only pass form-specific
  assigns.

---

## 6. Rendering reference (`render_config` grammar)

One grammar — `DashWeb.Components.Actions.RenderComponent`
(`render_component.ex`) — is consumed in **three places**:

1. a form fn's `{:waiting, render_config}` (§5),
2. a step result's `"render_component"` key, rendered inline under the step's
   node in the run UI (§7 "Failure UX"),
3. a summary/task action's returned `content` (§9).

The shapes you'll actually use:

| Shape | Renders as |
|---|---|
| `["text", "hello"]` | plain text |
| `["badge", "success" \| "error" \| "warning" \| "info" \| "neutral", content]` | colored pill (legacy `["badge-success", content]` also works) |
| `["list", [title, [[label, value], …]]]` | titled label/value list |
| `["table", [title, [headers \| rows]]]` | table; **cells recurse** — a cell may be a badge, text, etc. |
| `["live_component", %{module: …, id: …, …assigns}]` | any LiveComponent (entity forms, the run UI itself) |
| `["multi", [child, …]]` | vertical stack of children |
| `["rows", [[col, …], …]]` + `["column", title, content]` | grid layout |
| `["tabs", [[stub, title, content], …]]` | tab strip; each triple is one tab |
| `["steps", [[stub, title, content], …]]` | prev/next wizard over the triples |
| `["action_button", label, data, fun]` | inline button; runs `fun.(data, application, current_user)` in the LiveView process and shows the return as feedback text. `data["id"]` fixes the component id, `data["confirm"]` adds a confirm dialog. Optional trailing `attrs` (default `[class: "btn btn-outline btn-xs"]`) land on the `<button>`; `:feedback_class` in attrs styles the feedback span |
| `["split_pane", [pane_id, left, right]]` | left/right panes; right hidden while empty (`right` optional/`nil`). The pane id lives in the config, so any code in the LiveView process (e.g. an `action_button` fun) can drive it: `SplitPaneComponent.show_right(pane_id, config)` / `clear_right(pane_id)` — last-writer-wins. Optional trailing `attrs` style the wrapper div; pane internals via `container_class`/`left_class`/`right_class` assigns when rendered through `["live_component", …]` |

Also available: `["layout", title, body]`, `["action_form", …]`,
`["table_form", …]` — see `render_component.ex` for their heads.

> **The `multi` vs `tabs` trap:** `multi` renders children through a function
> component that does **not** forward the `step_index` assign — so a
> `["tabs", …]` (or `["steps", …]`) placed directly inside a `multi` silently
> fails to render as tabs. To stack content above tabs use
> `["rows", [[["column", nil, table]], [["column", nil, tabs]]]]`. Nested tabs
> are safe when the inner `tabs` is an outer tab's *content* (separate
> live_components). Two tab strips must never share one live_component scope.

---

## 7. Helper functions available to steps

### Executor helpers (`Dash.Automation.Workflows.DAGExecutor`)

- `create_message(run_id, payload, opts)` — schedule a wakeup
  (`type:, deliver_at:, orchestrator:` opts) or message another run, from inside
  a step. `send_message_to_run_id/3` is an alias.
- `save_state(run_id, step_id, result, application: app)` — persist an
  intermediate result mid-step (the primary checkpoint is the
  `{:waiting, spec, result}` return; use this for explicit long-step saves).

### Entity saves (`Dash.Automation.ExecutorUtils`)

The step-side equivalent of the LiveView save path — carries the workflow audit
log (run/step identity as the "user") and routes outbound/network storage (when
the application's product is outbound-configured, saves forward to the remote
instance instead of writing locally):

- `create(ctx, entity_name, attrs, log_values \\ %{}, files \\ nil)`
- `update(ctx, entity_name, data, attrs, log_values \\ %{}, files \\ nil)`
- `get_application_details(application_id)` — `{:ok, application} | {:error, msg}`

`entity_name` keys into `Dash.Automation.EntityMapper` (struct + changeset +
create/update fns + audit event names per entity — e.g.
`"sole_proprietorship_kyc_info"`, `"company_kyc_info"`). Add new entities there.

`files` is `%{"new_files" => %{s3_path => file_info}, "delete_files" => [s3_path]}`;
in `:edit` mode new files **merge onto** the record's existing `attachments`.

### Attachments (`Dash.Integrations.Utils.FileUtils`)

- `upload_response_attachment(%Finch.Response{} | {:ok, resp}, client_name \\ nil)` —
  encrypts + uploads a response body to S3 and returns the string-keyed
  `%{s3_path => file_info}` map that both `ExecutorUtils`' `files` arg and the
  step attachment delta expect. To store an already-decoded API body, rebuild a
  `%Finch.Response{}` from `Jason.encode!(body)` — and set `"content-length"` as
  a **string** header (its parser runs `String.to_integer/1`).
- `get_file_urls_with_file_name(attachments_map)` — token-based public download
  URLs for handing files to external services.

### Failure UX: `render_component` in results

Any step result map may include `"render_component" => render_config` (grammar:
§6) — the run UI renders it inline under that step's node **regardless of
status**. Use it to show success summaries *and* failure reasons/verdict tables
instead of a bare "failed" badge:

```elixir
{:error, %{"status" => "failed", "reason" => reason,
           "render_component" => ["list", ["ID Extraction Failed",
             [["Status", "Failed"], ["Reason", reason]]]]}}
```

---

## 8. Dynamic DAGs (the config-function superpower)

Because the config fn re-runs on **every spawn**, the step list can depend on:

**a) Run inputs** — one step per requested unit of work.
`bootstrap/meta_flows/factorial_recursive_workflow.exs` builds one
`multiply_#{n}` step per requested factor from
`workflow_inputs["factorial_request"]["n"]`. *(Meta-flow example — the
step-building technique transfers, but its top-level bindings/upload path
differ; see the §1 scope note.)*

**b) Live workflow state** — `bootstrap/workflows/kyc_verification_workflow.exs`
implements *unbounded retry*: it scans `workflow_state["steps"]` for the highest
failed round and emits rounds `0 .. last_failed + 2`. The skeleton:

```elixir
fn workflow_inputs, workflow_state, _application ->
  steps = Map.get(workflow_state, "steps", %{})

  # highest round whose api step failed (-1 if none) — parsed from REAL step keys
  last_failed =
    Enum.reduce(steps, -1, fn {id, entry}, acc ->
      with "api_" <> num <- id,
           {n, ""} <- Integer.parse(num),
           "failed" <- Map.get(entry, "status") do
        max(acc, n)
      else
        _ -> acc
      end
    end)

  round_steps =
    Enum.flat_map(0..(last_failed + 2), fn i ->        # +2 = one round of headroom
      [
        ["form_#{i}", "Form (attempt #{i + 1})",
         (if i == 0, do: [[]], else: [["api_#{i - 1}"],
            fn _wi, sr, _ctx -> get_in(sr, ["api_#{i - 1}", "status"]) == "failed" end]),
         form_execute_fn],
        ["api_#{i}", "API (attempt #{i + 1})", [["form_#{i}"]], api_execute_fn]
      ]
    end)

  [round_steps, %{}]
end
```

Rules of thumb for state-driven DAGs:

1. **Read state defensively** — `steps = Map.get(workflow_state, "steps", %{})`;
   entries have `"status"`, `"result"`, `"parents"`, and (when parked)
   `"wait_spec"`.
2. **Keep one round of headroom.** In the pass where a step first fails, the
   *next* retry step must already exist in the current generation (gated on that
   failure) so the run parks `waiting` instead of stalling. Hence `+ 2`, not `+ 1`.
3. **Derive counters from actual step keys** (parse `"api_" <> n`), never a
   fixed range — that's what makes retries truly unbounded.
4. **Discriminators live in result maps** (`"status" => "ok" | "failed"`,
   `"valid" => true | false`) because eligibility fns can't see step statuses.
5. **Only one step ever returns `{:completed, …}`** (the terminal save/finalize),
   so extra pre-staged steps can't accidentally end the run.

Structure the config fn *parts-first* for readability (helpers → checks →
render builders → step builders → assembly) — `kyc_verification_workflow.exs`
is the reference layout.

---

## 9. Embedding the run UI in summaries & tasks

*(You created and watched a run in §2.5 — this section is about giving users a
place to drive it from the application page.)*

Product context in one paragraph: an application's page is organized into
**stages**; each stage can render a **summary** (rows of typed entries) and
**tasks**. Both support *action* entries — a button that opens a modal whose
content is produced by an **encoded action function** evaluated at render time
(`summary_component.ex` `render_content/1`, same evaluators in
`checks_component.ex`; task rows carry `actions: [%{…}]` on
`Dash.Applications.Task`). That modal is where a workflow's run UI lives.

The action grammar: an entry whose `"value"` is `["form", label, encoded_action]`.
The evaluator Base64-decodes and evals the action — source string or binary
AST — and calls it as a **2-arity fn**. Convention: encode action fns as
**source** (`Macro.to_string() |> Base.encode64()`), unlike step/form fns
(`term_to_binary`).

```elixir
action_fn_ast =
  quote do
    fn application, user ->
      orchestrator = Dash.Automation.Workflows.Orchestrator
      opts = [orchestrator: orchestrator]
      run_stub = "my-flow-" <> application.id

      # resolve-or-create, exactly as in §2.5
      resolved =
        case orchestrator.get_latest_run("my-workflow-stub", application.id, run_stub, opts) do
          {:ok, run} -> {:ok, run}
          _ ->
            orchestrator.create_workflow_run(
              %{workflow_stub: "my-workflow-stub", application_id: application.id,
                stub: run_stub, inputs: %{}, instance: orchestrator.local_instance_id()},
              opts)
        end

      content =
        case resolved do
          {:ok, run} ->
            {:ok, ui_module} = orchestrator.ui_component(run.id, opts)   # DagExecutorComponent

            ["live_component",
             %{module: ui_module,
               id: "my-flow-" <> application.id <> "-" <> run.id,
               workflow_run_id: run.id,
               orchestrator: orchestrator,
               application: application,
               current_user: user}]

          {:error, reason} ->
            ["text", "Workflow unavailable: " <> inspect(reason)]
        end

      [["my-flow", ["text", "My Flow"], content]]
    end
  end

encoded_action = action_fn_ast |> Macro.to_string() |> Base.encode64()

summary_entry = %{
  "type" => "list",
  "title" => "My Flow",
  "data" => [%{"key" => "FLOW", "value" => ["form", "My Flow", encoded_action]}]
}
```

The action fn returns a list of `[stub, title_content, body_content]` triples —
**but `SummaryActions` renders only `List.first/1`'s content** in its modal. So:

- one workflow → return a single triple whose content is the `live_component`;
- multiple things (per-applicant, per-document…) → return a **single** triple
  whose content is `["tabs", [[stub, title, content], …]]` — see the §6 grammar
  and the `multi`-vs-`tabs` trap there for stacking a table above the tabs.

Because the action fn runs at **render time**, it can query live data (one tab
per current record — new records appear automatically) and resolve-or-create one
run per record via per-record run stubs. Installer script references:
`bootstrap/workflows/create_dag_summary.exs` (single tab) and
`create_kyc_verification_summary.exs` (live per-applicant tabs + status table).
Both upsert the summary entry idempotently for a stage the summary panel
actually renders. For task actions, follow `docs/CUSTOM_TASKS.md`'s contract:
pass **ids** in the config and lazy-load records inside the action/form fns.

---

## 10. Testing, debugging & run ops

**Before uploading** — the §2.6 smoke tests, plus a structural test of the real
artifact: eval the file, decode the config fn, resolve it against fake states,
and assert the DAG:

```elixir
{_, bindings} = Code.eval_file("bootstrap/workflows/my_workflow.exs")
[_executor, encoded] = bindings[:workflow_config]
config_fn = encoded |> Base.decode64!() |> :erlang.binary_to_term()
            |> Code.eval_quoted() |> elem(0)

[steps, _opts] = config_fn.(%{"some_input" => "id"}, %{}, nil)
# assert ids/names/run_conditions; call the eligibility closures directly with
# probe step_results maps; for dynamic configs, resolve with fake
# workflow_states (%{"steps" => %{"api_0" => %{"status" => "failed"}}}) and
# assert the generated round count.
```

(DB-touching code in the config fn should be wrapped in `try/rescue` with a safe
fallback so resolution works without a running Repo — good practice anyway.)

**End to end** — `run_dag_sample.exs` shows the pattern: create runs through
the public API, `Process.sleep`, then assert `WorkflowRun.status` and
`workflow_state.state["steps"]`. It prints ✅/❌ per assertion.

**Run operations** — from IEx (or code):
`Orchestrator.pause(run_id, opts)` / `resume(run_id, opts)` /
`cancel(run_id, opts)` — semantics in §1 Run lifecycle;
`run_lifecycle_sample.exs` exercises all three.

**Common failure modes:**

| Symptom | Likely cause |
|---|---|
| Run `failed` with `"stalled" => true` | No eligible or waiting step left — a gate reads a key your results don't carry, or a dynamic config lacks headroom (§8). |
| Step `failed` with `%{"crashed" => …}` | `execute_fn` raised — add `try/rescue`, return a result with your discriminator keys (§3). |
| Form shows "Could not load the form for this step." | The form fn raised during render-eval (component rescues to `{:error, nil}`) — usually `ctx.application == nil` or a missing preload (§5). |
| Message seemingly ignored | Run is **paused** (message stays pending until resume, §1) — or the target step is not `waiting`, its eligibility no longer holds, or the payload lacks `"step_id"`; stale messages are consumed silently (§4). |
| Upload rejected: "invalid executor config" | The executor config isn't a Base64 binary — encode the quoted config fn (§2.1); raw `[steps, opts]` lists don't pass the form. |
| Old buggy form still renders after re-upload | Parked wait_specs are persisted per run; re-run the step or start a fresh run (§4b). |
| Scheduled wakeup never fires | Run's `instance` doesn't match a live node's `PHX_HOST`, so no Poller owns it. |
| `BadMapError`/atom-vs-string surprises after a pass | Non-JSON-safe values in a result map — results round-trip through a `:map` column as string-keyed JSON (§3). |
