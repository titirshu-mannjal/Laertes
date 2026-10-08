# DA Deal action "Pool Summary" (informational). One put_action per stage with this same script:
# `Pool Review` (DA-Build-Plan.md s7.1). Status DRAFT.
# Row shape follows B SBL actions/bre.exs summary_title and rows.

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

rupees = fn paise ->
  case to_num.(paise) do
    nil -> "-"
    p ->
      paise = round(p)
      "#{div(paise, 100)}.#{paise |> rem(100) |> Integer.to_string() |> String.pad_leading(2, "0")}"
  end
end

show = fn v -> if v in [nil, ""], do: "-", else: to_string(v) end

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"]

rows = [
  ["Shortlist preview code", show.(Map.get(udfd, "shortlist_preview_code")), ["badge-info", "Info"], "Approve the shortlist task for this code", "MF2 Preview shortlist"],
  ["Shortlist preview loans", show.(Map.get(udfd, "shortlist_preview_count")), ["badge-info", "Info"], "", "MF2 Preview shortlist"],
  ["Shortlist preview POS (₹)", rupees.(Map.get(udfd, "shortlist_preview_pos_paise")), ["badge-info", "Info"], "", "MF2 Preview shortlist"],
  ["Final preview code", show.(Map.get(udfd, "final_preview_code")), ["badge-info", "Info"], "Approve the final approval task for this code", "MF2 Preview final"],
  ["Final preview loans", show.(Map.get(udfd, "final_preview_count")), ["badge-info", "Info"], "", "MF2 Preview final"],
  ["Final preview POS (₹)", rupees.(Map.get(udfd, "final_preview_pos_paise")), ["badge-info", "Info"], "", "MF2 Preview final"]
]

info = summary(info, "Pool Summary", :table, [summary_title | rows])

info
