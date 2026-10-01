---
name: dash-workflow-authoring
description: Author, revise, inspect, upload, execute, and diagnose Dash product workflow configuration, especially dependency-ordered DAGExecutor workflows, encoded quoted config functions, step conditions, waiting messages/forms, and workflow run controls. Use for workflow source files, put_workflow, product workflow DAGs, or application workflow runs.
---

# Dash Workflow Authoring

Read the root `AGENT.md` and use `$dash-config-repo` discipline. Use `$dash-render-component-authoring` when a waiting or completed step exposes `result["render_component"]`.

Read [references/minimal-workflow.exs](references/minimal-workflow.exs) for a complete two-step dependency-ordered DAG. Keep one step when the second decision is unnecessary.

## Define the smallest workflow

1. State the workflow input, final result, failure behavior, and genuinely dependent decisions.
2. Call `explain_low_code_spec` with `family: "workflow"`.
3. Read the current workflow using `get_workflow`.
4. Inspect nearby source and current application data.
5. Search the exact `put_workflow` schema.

Use the established contract:

```elixir
config_ast =
  quote do
    fn workflow_inputs, workflow_state, application ->
      steps = [
        ["step_id", "Step name", [[]], fn inputs, results, message, context ->
          {:completed, %{"value" => true}}
        end]
      ]

      [steps, %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  config_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.Automation.Workflows.Orchestrator
```

## Keep the DAG readable

- Use stable lowercase step IDs and human-readable names.
- Express only real dependencies. Prefer a short linear list when work is sequential.
- Add parallel branches only for independent work with a measured need.
- Keep execute functions focused on one result.
- Use the live result tuples; do not invent workflow statuses.
- Model waiting forms/messages only when a user or external response is truly required.
- Read prior results directly; do not create a generic result accessor for one workflow.
- Do not introduce a second executor, orchestrator, scheduler, persistence model, or workflow DSL.

## Upload and verify

Use `put_workflow` with the current optimistic lock. Ingestion proves the encoded config and orchestrator can be derived, not that steps work.

Use application operations to:

1. `start_application_workflow`.
2. Read `list_application_workflow_runs` and `get_application_workflow_run`.
3. `continue_application_workflow` for expected messages/forms.
4. Use `control_application_workflow` for explicitly requested pause/resume/cancel/retry behavior.
5. Inspect final results and application changes.
6. Query `get_recent_logs` with `config_type: "workflow"` and workflow/execution identifiers after reproduction.
