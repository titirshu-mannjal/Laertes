# DA Deal action "Agreement Check", bound to stage `Final Cut` (DA-Build-Plan.md s7.1, s6.5). Status DRAFT.
# Syntax: MCP spec-action.json syntax.check. Reads: AP-MAP-001, AP-UDF-READ-001 (approved-patterns.md).
# PROVE (S2): action binding by exact stage name; failure_reason/next_step render; Repo.get_by on Task works in an action.
# Fallback if S2 fails: F2 (MF3 mode "Check deal"). If failure_reason/next_step do not render: Muthoot HF/bre1.exs l.30-60.

udfd = Map.get(info.application, :udfd) || Map.get(info.application, "udfd") || %{}

to_num = fn
  n when is_integer(n) -> n
  n when is_float(n) -> n
  s when is_binary(s) ->
    case Float.parse(String.trim(s)) do
      {f, ""} -> f
      _ -> nil
    end
  _ -> nil
end

agreement_rs = to_num.(Map.get(udfd, "agreement_amount_rs"))
consideration_paise = to_num.(Map.get(udfd, "consideration_paise"))
selected_count = to_num.(Map.get(udfd, "selected_count")) || 0
final_code = Map.get(udfd, "final_preview_code")

final_task =
  if final_code in [nil, ""] do
    nil
  else
    Dash.Repo.get_by(Dash.Applications.Task,
      application_id: info.application.id,
      stage_name: "Pool Review",
      stub: "final_approval_#{final_code}"
    )
  end

amount_ok =
  not is_nil(agreement_rs) and not is_nil(consideration_paise) and
    abs(round(agreement_rs * 100) - round(consideration_paise)) <= 100

task_ok = not is_nil(final_task) and final_task.checked == true

{status, reason, next_step} =
  cond do
    selected_count <= 0 ->
      {:failed, "No loans are selected for this deal", "Run MF3 Preview final and Apply final"}

    not task_ok ->
      {:failed, "The final approval task for code #{final_code} is missing or not checked", "Bank checker approves the final approval task"}

    is_nil(agreement_rs) or is_nil(consideration_paise) ->
      {:failed, "Data missing: agreement_amount_rs or consideration_paise", "Enter the agreement amount; run MF3 Apply final"}

    not amount_ok ->
      {:failed, "Agreement amount differs from the consideration by more than 1 rupee", "Correct the agreement amount"}

    true ->
      {:passed, nil, nil}
  end

info =
  if status == :passed do
    check(info, "Agreement Check", :passed, required: true)
  else
    check(info, "Agreement Check", status, required: true, failure_reason: reason, next_step: next_step)
  end

info
