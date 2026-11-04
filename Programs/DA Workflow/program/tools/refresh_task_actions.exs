# Tool (user-approved internals): set every existing DA task's action buttons to the current UDC's list for its stub.
input_spec = [[:form, "diag", "Diag", [["note", "Note", "string"]]]]
roles = [["buyer_ops", ["view", "create"]]]
config_ast =
  quote do
    fn _wi, _ws, _app ->
      [
        [
          ["repair", "Refresh task actions", [[]], fn _wi, _sr, _m, _ctx ->
            require Ecto.Query
            by_stub = __BY_STUB__  # %{stub => [%{"button_name" => name, "function_binary" => base64}]}, from get_udc_config stages
            stubs = Map.keys(by_stub)
            products = ["03bc0761-cb2a-46b2-9a93-4ddd0b9dfa9b", "34186813-79d8-4e83-a4ae-42492b60f5b6"]
            app_ids = Dash.Repo.all(Ecto.Query.from(a in Dash.Applications.Application, where: a.product_id in ^products, select: a.id))
            tasks = Dash.Repo.all(Ecto.Query.from(t in Dash.Applications.Task, where: t.stub in ^stubs and t.application_id in ^app_ids))
            results = Enum.map(tasks, fn t ->
              case Dash.Repo.update(Ecto.Changeset.change(t, actions: Map.fetch!(by_stub, t.stub))) do
                {:ok, _} -> "ok"
                other -> "failed: " <> (inspect(other) |> String.slice(0, 160))
              end
            end)
            {:completed, %{"tasks" => length(tasks), "results" => Enum.frequencies(results)}}
          end]
        ],
        %{}
      ]
    end
  end
workflow_config = [Dash.Automation.Workflows.DAGExecutor, config_ast |> :erlang.term_to_binary() |> Base.encode64()]
orchestrator = Dash.MetaFlows.Orchestrator
