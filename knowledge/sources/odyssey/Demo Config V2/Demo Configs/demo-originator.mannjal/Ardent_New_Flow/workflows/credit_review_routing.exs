# Ardent UBL dynamic credit-review routing draft.
#
# The workflow is intentionally small. It coordinates the human review loop;
# BRE calculations and the deviation matrix remain in the UDC/action layer.
# The caller must provide workflow_inputs with the current recommendation,
# deviation state, and recommendation level. This workflow does not grant or
# enforce approval authority; it only routes the recommendation conversation.

config_ast =
  quote do
    fn workflow_inputs, _workflow_state, _application ->
      route = fn inputs ->
        recommendation_level =
          Map.get(inputs, "recommendation_level") ||
            Map.get(inputs, :recommendation_level) ||
            "L1 - Manager"

        %{
          "recommendation_level" => to_string(recommendation_level),
          "has_deviations" => Map.get(inputs, "has_deviations", false),
          "recommendation" => Map.get(inputs, "recommendation", "Pending")
        }
      end

      steps = [
        [
          "determine_route",
          "Determine review route",
          [[]],
          fn _inputs, _results, _message, _context ->
            {:ok, route.(workflow_inputs)}
          end
        ],
        [
          "human_review",
          "Wait for credit review",
          [["determine_route"]],
          fn _inputs, results, message, _context ->
            if message do
              {:ok,
               %{
                 "review_response" =>
                   Map.get(message, "review_response") || Map.get(message, :review_response),
                 "next_approval_level" =>
                   Map.get(message, "next_approval_level") ||
                     Map.get(message, :next_approval_level) ||
                     get_in(results, ["determine_route", "recommendation_level"]),
                 "recommendation_level" =>
                   get_in(results, ["determine_route", "recommendation_level"])
               }}
            else
              {:waiting, "message", %{
                "recommendation_level" =>
                  get_in(results, ["determine_route", "recommendation_level"])
              }}
            end
          end
        ],
        [
          "complete_route",
          "Complete review route",
          [["human_review"]],
          fn _inputs, results, _message, _context ->
            response = get_in(results, ["human_review", "review_response"])
            next_level = get_in(results, ["human_review", "next_approval_level"]) || "L1 - Manager"

            case response do
              response when response in ["pass", "Approve", "Approve with Conditions", "Proceed to Sanction"] ->
                {:completed, %{"next" => "sanction_review"}}
              response when response in ["Escalate to L2", "escalate_to_l2"] ->
                {:completed, %{"next" => "senior_manager_approval", "approval_level" => "L2"}}
              response when response in ["Escalate to L3", "escalate_to_l3"] ->
                {:completed, %{"next" => "operations_approval", "approval_level" => "L3"}}
              "Escalate" ->
                if String.contains?(to_string(next_level), "L3"), do: {:completed, %{"next" => "operations_approval", "approval_level" => "L3"}}, else: {:completed, %{"next" => "senior_manager_approval", "approval_level" => "L2"}}
              "deviation" -> {:completed, %{"next" => "deviation_review"}}
              "query" -> {:completed, %{"next" => "query_response"}}
              response when response in ["return", "Return for Clarification"] -> {:completed, %{"next" => "l1_return"}}
              response when response in ["reject", "Reject"] -> {:completed, %{"next" => "rejected"}}
              _ -> {:failed, "Unsupported review response"}
            end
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
