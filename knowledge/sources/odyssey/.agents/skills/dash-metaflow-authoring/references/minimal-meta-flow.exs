input_spec = [
  [
    :form,
    "request",
    "Request",
    [
      ["reference", "Reference", "string"],
      ["priority", "Priority", ["options", ["normal", "urgent"]]],
      ["attachments", "Attachments", "files"]
    ]
  ]
]

roles = [
  ["viewer", ["view"]],
  ["operator", ["view", "create", "pause", "resume", "cancel", "retry"]]
]

handlers = [
  [
    "status",
    quote do
      fn %{"meta_flow_run" => run, "workflow_state" => state} ->
        {:response, %{"run" => run["status"], "workflow" => state["status"]}}
      end
    end
  ]
]

config_ast =
  quote do
    fn inputs, _workflow_state, _application ->
      steps = [
        [
          "process",
          "Process request",
          [[]],
          fn _inputs, _results, _message, _context ->
            files =
              case get_in(inputs, ["request", "attachments"]) do
                files when is_list(files) -> files
                files when is_map(files) -> Map.values(files)
                _other -> []
              end

            {:completed,
             %{
               "reference" => get_in(inputs, ["request", "reference"]),
               "file_count" => length(files),
               "filenames" => Enum.map(files, &Map.get(&1, "client_name", "unknown"))
             }}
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

orchestrator = Dash.MetaFlows.Orchestrator
