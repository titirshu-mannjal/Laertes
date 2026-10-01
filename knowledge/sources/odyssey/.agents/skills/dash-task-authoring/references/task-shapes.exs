eight_item_task = [
  1,
  "collect_documents",
  "Collect documents",
  "Confirm the required documents are present",
  "review",
  ["maker:role:reviewer"],
  [],
  []
]

nine_item_task = [
  2,
  "review_application**",
  "Review application",
  "Check the submitted details and record a decision",
  "review",
  ["maker:role:reviewer", "checker:role:approver"],
  [],
  ["collect_documents"],
  "1d"
]

ten_item_event_task = [
  1,
  "resolve_exception",
  "Resolve exception",
  "Review the raised exception",
  "exceptions",
  ["maker:role:operations", "checker:role:supervisor"],
  [],
  [],
  nil,
  %{task_origin: :events, disable_user_actions: true}
]

button_source =
  quote do
    fn _application, _user -> [] end
  end
  |> :erlang.term_to_binary()
  |> Base.encode64()

task_with_button =
  List.replace_at(
    eight_item_task,
    6,
    [["Open review", button_source]]
  )
