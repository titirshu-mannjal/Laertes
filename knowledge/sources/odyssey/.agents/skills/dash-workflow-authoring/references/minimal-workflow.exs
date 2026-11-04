config_ast =
  quote do
    fn _workflow_inputs, _workflow_state, _application ->
      steps = [
        [
          "prepare",
          "Prepare review",
          [[]],
          fn _inputs, _results, _message, _context ->
            {:ok, %{"ready" => true}}
          end
        ],
        [
          "finish",
          "Finish review",
          [["prepare"]],
          fn _inputs, results, _message, _context ->
            {:completed, %{"prepared" => get_in(results, ["prepare", "ready"])}}
          end
        ]
      ]

      [steps, %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  config_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.Automation.Workflows.Orchestrator
