# DA Deal - Pool screening results (Insights). Bound to Pool Intake and Pool Review.
# Shows every live loan of this deal in three groups (approved, soft rejected, hard rejected) with coloured result badges and the
# reason taken from the loan's own screening (failed_rules / fail_reasons written by the intake MetaFlow). MF1 runs this action at the
# end of every intake run, so the Deal shows the result as soon as the run finishes.

# Since protocol implementation isn't working in this context,
# we'll ensure no ApplicationAttachment structs exist in the data that gets JSON encoded.
# Apply comprehensive cleanup RIGHT AT THE BEGINNING to prevent any JSON encoding issues.
comprehensive_cleanup = fn cleanup_fn, value ->
  cond do
    is_struct(value) and value.__struct__ == Dash.Applications.ApplicationAttachment ->
      %{
        id: Map.get(value, :id, ""),
        key: Map.get(value, :key, ""),
        attachment: Map.get(value, :attachment, %{}),
        marked_for_deletion: Map.get(value, :marked_for_deletion, false),
        local_deleted: Map.get(value, :local_deleted, false),
        source: Map.get(value, :source, ""),
        local_sync_status: Map.get(value, :local_sync_status, nil),
        application_id: Map.get(value, :application_id, ""),
        inserted_at: Map.get(value, :inserted_at, nil),
        updated_at: Map.get(value, :updated_at, nil)
      }

    is_struct(value) ->
      cleaned_struct =
        value
        |> Map.from_struct()
        |> Enum.reduce(%{}, fn {k, v}, acc ->
          Map.put(acc, k, cleanup_fn.(cleanup_fn, v))
        end)

      Map.merge(value, cleaned_struct)

    is_list(value) ->
      Enum.map(value, fn item -> cleanup_fn.(cleanup_fn, item) end)

    is_map(value) ->
      Enum.reduce(value, %{}, fn {k, v}, acc ->
        Map.put(acc, k, cleanup_fn.(cleanup_fn, v))
      end)

    true ->
      value
  end
end

# Final comprehensive cleanup before finishing to ensure no ApplicationAttachment structs remain
final_cleanup = fn cleanup_fn, value ->
  cond do
    is_struct(value) and value.__struct__ == Dash.Applications.ApplicationAttachment ->
      %{
        id: Map.get(value, :id, ""),
        key: Map.get(value, :key, ""),
        attachment: Map.get(value, :attachment, %{}),
        marked_for_deletion: Map.get(value, :marked_for_deletion, false),
        local_deleted: Map.get(value, :local_deleted, false),
        source: Map.get(value, :source, ""),
        local_sync_status: Map.get(value, :local_sync_status, nil),
        application_id: Map.get(value, :application_id, ""),
        inserted_at: Map.get(value, :inserted_at, nil),
        updated_at: Map.get(value, :updated_at, nil)
      }

    is_list(value) ->
      Enum.map(value, fn item -> cleanup_fn.(cleanup_fn, item) end)

    is_map(value) and not is_struct(value) ->
      Enum.reduce(value, %{}, fn {k, v}, acc ->
        Map.put(acc, k, cleanup_fn.(cleanup_fn, v))
      end)

    true ->
      value
  end
end

info = comprehensive_cleanup.(comprehensive_cleanup, info)
# Drop list field; attachment payloads for downloads come from info.application.attachments + nested maps
info = Map.delete(info, :application_attachments)

pool_product_id = "34186813-79d8-4e83-a4ae-42492b60f5b6"
deal = info.application
deal_code = to_string(deal.lender_unique_id)
originator = to_string(deal.branch_name)

text = fn u, k -> case Map.get(u || %{}, k) do nil -> ""; v -> v |> to_string() |> String.trim() end end
rupees = fn n ->
  n = round(n)
  digits = Integer.to_string(abs(n))
  {head, tail} = if String.length(digits) > 3, do: String.split_at(digits, -3), else: {"", digits}
  head = head |> String.reverse() |> String.replace(~r/(\d{2})(?=\d)/, "\\1,") |> String.reverse()
  "Rs " <> (if n < 0, do: "-", else: "") <> (if head == "", do: tail, else: head <> "," <> tail)
end
pos_of = fn u ->
  case Float.parse(text.(u, "pos_paise")) do
    {p, _} -> p / 100
    :error -> case Float.parse(text.(u, "pos_at_cutoff")) do {r, _} -> r; :error -> 0.0 end
  end
end
rule_names = %{
  "L1" => "Overdue at cut-off", "L2" => "Max DPD since inception", "L3" => "Holding period from CERSAI", "L3A" => "Seasoning (months on book)",
  "L4" => "Original tenure", "L6" => "Monthly repayment", "L7" => "Restructured", "L8" => "Standard asset", "L9" => "KYC verified",
  "L11" => "Fully disbursed", "L13" => "Live loan (POS above zero)", "S1" => "CERSAI registration", "S2" => "LTV at sanction", "BN" => "Bounces in 12 months"
}
reason_text = fn u ->
  text.(u, "fail_reasons")
  |> String.split(";", trim: true)
  |> Enum.map(&String.trim/1)
  |> Enum.reject(&String.starts_with?(&1, "S1/S2: N/A"))
  |> Enum.map(fn r -> r |> String.replace(~r/^([A-Z0-9]+) \((HARD|SOFT)\) /, "\\1: ") end)
  |> Enum.join("; ")
end

loans =
  case Dash.Applications.list_applications(%{filters: [%{field: :branch_name, op: :==, value: originator}], page_size: 1000}) do
    {:ok, {apps, _meta}} ->
      apps
      |> Enum.filter(fn a -> to_string(a.product_id) == pool_product_id and a.archived != true and text.(a.udfd, "deal_code") == deal_code end)
      |> Enum.sort_by(fn a -> text.(a.udfd, "orig_loan_id") end)
    _ -> []
  end

group_of = fn a ->
  case text.(a.udfd, "screening_result") do
    "ELIGIBLE" -> :approved
    "REJECTED_SOFT" -> :soft
    "REJECTED_HARD" -> :hard
    _ -> :missing
  end
end
groups = Enum.group_by(loans, group_of)
badge = %{approved: ["badge-success", "✓ Approved"], soft: ["badge-warning", "Soft rejected"], hard: ["badge-error", "✗ Hard rejected"], missing: ["badge-warning", "? Data missing"]}

row = fn a ->
  u = a.udfd || %{}
  failed = text.(u, "failed_rules") |> String.split(";", trim: true) |> Enum.map(&String.trim/1)
  terms = if failed == [], do: "-", else: failed |> Enum.map(fn r -> r <> " " <> Map.get(rule_names, r, "") end) |> Enum.join(", ")
  dd = case text.(u, "dd_outcome") do "Pass" -> ["badge-success", "Pass"]; "Fail" -> ["badge-error", "Fail"]; _ -> "Not recorded" end
  reason = case reason_text.(u) do "" -> "-"; r -> r end
  [text.(u, "orig_loan_id"), to_string(a.primary_borrower || "-"), rupees.(pos_of.(u)), Map.get(badge, group_of.(a)), terms, reason, dd]
end
header = ["Loan ID", "Borrower", "Principal outstanding", "Result", "Terms not met", "Reason", "DD outcome"]
group_table = fn key, title ->
  rows = Enum.map(Map.get(groups, key, []), row)
  rows = if rows == [], do: [["No loans", "", "", "", "", "", ""]], else: rows
  table(title, :table, [header | rows])
end
count = fn key -> length(Map.get(groups, key, [])) end
pos_sum = fn key -> Map.get(groups, key, []) |> Enum.map(fn a -> pos_of.(a.udfd) end) |> Enum.sum() end

summary_rows =
  ([{:approved, "Approved"}, {:soft, "Soft rejected (waivable: can be included with a reason)"}, {:hard, "Hard rejected (blocking: cannot be bought)"}] ++
    (if count.(:missing) > 0, do: [{:missing, "Data missing"}], else: []))
  |> Enum.map(fn {k, label} -> [Map.get(badge, k), label, Integer.to_string(count.(k)), rupees.(pos_sum.(k))] end)
summary_rows = summary_rows ++ [["", "Total", Integer.to_string(length(loans)), rupees.(Enum.sum(Enum.map(loans, fn a -> pos_of.(a.udfd) end)))]]

info = section(info, "Pool screening results", :section, [table("POOL SCREENING SUMMARY", :table, [["", "Group", "Loans", "Principal outstanding"] | summary_rows])])
info = section(info, "Approved (#{count.(:approved)})", :section, [group_table.(:approved, "APPROVED LOANS")])
info = section(info, "Soft rejected (#{count.(:soft)})", :section, [group_table.(:soft, "SOFT REJECTED LOANS")])
info = section(info, "Hard rejected (#{count.(:hard)})", :section, [group_table.(:hard, "HARD REJECTED LOANS")])
info = if count.(:missing) > 0, do: section(info, "Data missing (#{count.(:missing)})", :section, [group_table.(:missing, "LOANS WITH MISSING DATA")]), else: info

info
