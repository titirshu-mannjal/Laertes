task_config = [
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

{:ok, _task} =
  Dash.Applications.AssignmentManager.ensure_event_task_from_config(
    task_config,
    info.application,
    "Exception Review"
  )

info = info
