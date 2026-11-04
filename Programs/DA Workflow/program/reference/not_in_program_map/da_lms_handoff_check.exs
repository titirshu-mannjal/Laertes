# DA Deal action "LMS Handoff Check", bound to stage `LMS Handoff` (DA-Build-Plan.md s7.1). Status DRAFT.
# PROVE (S2): action binding and check rendering.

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

export_rows = to_num.(Map.get(udfd, "lms_export_rows"))
export_pos_paise = to_num.(Map.get(udfd, "lms_export_pos_paise"))
rows_loaded = to_num.(Map.get(udfd, "lms_rows_loaded"))
pos_loaded_rs = to_num.(Map.get(udfd, "lms_pos_loaded_rs"))

{status, reason, next_step} =
  cond do
    is_nil(export_rows) or export_rows <= 0 ->
      {:failed, "No LMS export exists for this deal", "Run MF3 Assign"}

    is_nil(rows_loaded) or is_nil(pos_loaded_rs) ->
      {:failed, "Data missing: rows loaded or POS loaded in LMS", "Record what was loaded into the LMS/CBS"}

    rows_loaded != export_rows ->
      {:failed, "Rows loaded (#{round(rows_loaded)}) differ from export rows (#{round(export_rows)})", "Reload the export or correct the count"}

    is_nil(export_pos_paise) or abs(round(pos_loaded_rs * 100) - round(export_pos_paise)) > 100 ->
      {:failed, "POS loaded differs from export POS by more than 1 rupee", "Reload the export or correct the POS"}

    true ->
      {:passed, nil, nil}
  end

info =
  if status == :passed do
    check(info, "LMS Handoff Check", :passed, required: true)
  else
    check(info, "LMS Handoff Check", status, required: true, failure_reason: reason, next_step: next_step)
  end

info
